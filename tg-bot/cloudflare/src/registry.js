// Единый реестр: пользователи, тарифы, язык, экзамен, промокоды, тесты, рассылки (один Durable Object на весь бот).
import { DurableObject } from "cloudflare:workers";
import { tg } from "./telegram.js";
import { detectLang } from "./i18n.js";

const DAY = 24 * 3600 * 1000;
const today = () => new Date().toISOString().slice(0, 10);

export const DEFAULT_CONFIG = {
  admin_id: null,
  pay_details: "", // реквизиты для перевода (секрет PAY_DETAILS или команда /setpay)
  price_stars: 150,
  price_rub: 100,
  pro_days: 30,
  free_daily: 10,
  trial_days: 1, // пробный Pro новым пользователям
  ref_days: 3, // бонус за приглашённого друга
};

export class Registry extends DurableObject {
  // ---------- настройки ----------

  async getConfig() {
    const defaults = { ...DEFAULT_CONFIG, pay_details: this.env.PAY_DETAILS || "" };
    const stored = (await this.ctx.storage.get("config")) || {};
    // Пустые реквизиты, сохранённые старой версией вместе с остальными настройками, не перекрывают PAY_DETAILS.
    if (stored.pay_details === "" && !stored.pay_details_set) delete stored.pay_details;
    return { ...defaults, ...stored };
  }

  // Сохраняем только изменённые поля, чтобы значения по умолчанию продолжали действовать.
  async setConfig(patch) {
    const stored = { ...((await this.ctx.storage.get("config")) || {}), ...patch };
    if (stored.pay_details === "" && !stored.pay_details_set) delete stored.pay_details;
    await this.ctx.storage.put("config", stored);
    return this.getConfig();
  }

  async claimAdmin(userId) {
    const cfg = await this.getConfig();
    if (cfg.admin_id === null) {
      await this.setConfig({ admin_id: userId });
      return { isAdmin: true, justClaimed: true };
    }
    return { isAdmin: cfg.admin_id === userId, justClaimed: false };
  }

  isOwner(username) {
    const owners = (this.env.OWNER_USERNAMES || "").toLowerCase().split(",").map((x) => x.trim().replace(/^@/, "")).filter(Boolean);
    return Boolean(username) && owners.includes(username.toLowerCase());
  }

  // ---------- пользователи ----------

  async getUser(id, from) {
    const key = `u:${id}`;
    let u = await this.ctx.storage.get(key);
    let isNew = false;
    if (!u) {
      isNew = true;
      const cfg = await this.getConfig();
      u = { id, created: Date.now(), pro_until: 0, day: "", used: 0, state: null, total: 0, refs: 0, lang: null, exam: null };
      if (cfg.trial_days > 0) { u.pro_until = Date.now() + cfg.trial_days * DAY; u.trial = true; }
    }
    if (from) {
      u.name = [from.first_name, from.last_name].filter(Boolean).join(" ");
      u.username = from.username || "";
      if (!u.lang_code) u.lang_code = from.language_code || "";
    }
    if (u.day !== today()) { u.day = today(); u.used = 0; }
    // Владельцы (OWNER_USERNAMES): вечный Pro и права админа.
    if (this.isOwner(u.username)) {
      u.pro_until = Math.max(u.pro_until, Date.UTC(2100, 0, 1));
      const cfg = await this.getConfig();
      if (cfg.admin_id !== id) await this.setConfig({ admin_id: id });
    }
    await this.ctx.storage.put(key, u);
    return { ...u, isNew };
  }

  async saveUser(u) {
    const { isNew, ...rest } = u;
    await this.ctx.storage.put(`u:${u.id}`, rest);
  }

  async status(id, from) {
    const u = await this.getUser(id, from);
    const cfg = await this.getConfig();
    const pro = u.pro_until > Date.now();
    return {
      id,
      plan: pro ? "pro" : "free",
      pro_until: u.pro_until,
      trial: Boolean(u.trial && pro),
      left: pro ? null : Math.max(cfg.free_daily - u.used, 0),
      free_daily: cfg.free_daily,
      price_stars: cfg.price_stars,
      price_rub: cfg.price_rub,
      pro_days: cfg.pro_days,
      has_card: Boolean(cfg.pay_details),
      state: u.state,
      lang: u.lang,
      lang_code: u.lang_code,
      exam: u.exam,
      refs: u.refs || 0,
      is_admin: cfg.admin_id === id,
      is_new: u.isNew,
    };
  }

  async update(id, patch) {
    const u = await this.getUser(id);
    Object.assign(u, patch);
    await this.saveUser(u);
  }

  // Списывает один вопрос. Pro — без лимита.
  async consume(id, from) {
    const u = await this.getUser(id, from);
    const cfg = await this.getConfig();
    const pro = u.pro_until > Date.now();
    if (!pro && u.used >= cfg.free_daily) return { ok: false, plan: "free", left: 0 };
    u.used += 1;
    u.total = (u.total || 0) + 1;
    await this.saveUser(u);
    const st = (await this.ctx.storage.get(`s:${today()}`)) || { requests: 0, users: [] };
    st.requests += 1;
    if (!st.users.includes(id)) st.users.push(id);
    await this.ctx.storage.put(`s:${today()}`, st);
    return { ok: true, plan: pro ? "pro" : "free", left: pro ? null : cfg.free_daily - u.used, lang: u.lang, exam: u.exam };
  }

  async grantPro(id, days) {
    const u = await this.getUser(id);
    u.pro_until = Math.max(u.pro_until, Date.now()) + days * DAY;
    u.state = null;
    u.trial = false;
    await this.saveUser(u);
    return u.pro_until;
  }

  async revokePro(id) {
    await this.update(id, { pro_until: 0 });
  }

  // Новый пользователь пришёл по ссылке друга: другу +ref_days Pro.
  async applyReferral(newId, refId) {
    if (!refId || refId === newId) return null;
    const ref = await this.ctx.storage.get(`u:${refId}`);
    if (!ref) return null;
    const u = await this.getUser(newId);
    if (u.ref_by) return null;
    u.ref_by = refId;
    await this.saveUser(u);
    const cfg = await this.getConfig();
    ref.refs = (ref.refs || 0) + 1;
    ref.pro_until = Math.max(ref.pro_until, Date.now()) + cfg.ref_days * DAY;
    ref.trial = false;
    await this.ctx.storage.put(`u:${refId}`, ref);
    return { refId, until: ref.pro_until, lang: ref.lang || detectLang(ref.lang_code) };
  }

  // ---------- промокоды ----------

  async addPromo(code, days, uses) {
    await this.ctx.storage.put(`p:${code.toUpperCase()}`, { days, uses, used_by: [] });
  }

  async delPromo(code) {
    await this.ctx.storage.delete(`p:${code.toUpperCase()}`);
  }

  async listPromos() {
    const list = await this.ctx.storage.list({ prefix: "p:" });
    return [...list.entries()].map(([k, p]) => `${k.slice(2)} — ${p.days} дн., осталось ${p.uses - p.used_by.length} из ${p.uses}`);
  }

  async redeemPromo(id, code) {
    const key = `p:${String(code).trim().toUpperCase()}`;
    const p = await this.ctx.storage.get(key);
    if (!p || p.used_by.length >= p.uses) return { ok: false, reason: "bad" };
    if (p.used_by.includes(id)) return { ok: false, reason: "used" };
    p.used_by.push(id);
    await this.ctx.storage.put(key, p);
    return { ok: true, until: await this.grantPro(id, p.days) };
  }

  // ---------- тесты (quiz-опросы Telegram) ----------

  async startQuiz(userId, chatId, polls) {
    const u = await this.getUser(userId);
    u.quiz = { total: polls.length, answered: 0, correct: 0, chat: chatId };
    await this.saveUser(u);
    for (const p of polls) await this.ctx.storage.put(`q:${p.id}`, { user: userId, correct: p.correct });
  }

  async quizAnswer(pollId, userId, options) {
    const q = await this.ctx.storage.get(`q:${pollId}`);
    if (!q || q.user !== userId) return null;
    await this.ctx.storage.delete(`q:${pollId}`);
    const u = await this.getUser(userId);
    if (!u.quiz) return null;
    u.quiz.answered += 1;
    if (options?.[0] === q.correct) u.quiz.correct += 1;
    const done = u.quiz.answered >= u.quiz.total;
    const res = { done, correct: u.quiz.correct, total: u.quiz.total, chat: u.quiz.chat, lang: u.lang || detectLang(u.lang_code) };
    if (done) u.quiz = null;
    await this.saveUser(u);
    return res;
  }

  // ---------- статистика и рассылка ----------

  async stats() {
    const users = await this.ctx.storage.list({ prefix: "u:" });
    let pro = 0, trial = 0;
    const langs = {};
    for (const u of users.values()) {
      if (u.pro_until > Date.now()) (u.trial ? trial++ : pro++);
      langs[u.lang || "?"] = (langs[u.lang || "?"] || 0) + 1;
    }
    const st = (await this.ctx.storage.get(`s:${today()}`)) || { requests: 0, users: [] };
    return { users: users.size, pro, trial, langs, today_requests: st.requests, today_users: st.users.length };
  }

  async startBroadcast(text, adminChat) {
    const users = await this.ctx.storage.list({ prefix: "u:" });
    const ids = [...users.values()].map((u) => u.id);
    await this.ctx.storage.put("broadcast", { text, ids, idx: 0, ok: 0, fail: 0, adminChat });
    await this.ctx.storage.setAlarm(Date.now() + 500);
    return ids.length;
  }

  // Рассылаем пачками по 40 (лимит запросов на один вызов), между пачками — пауза.
  async alarm() {
    const b = await this.ctx.storage.get("broadcast");
    if (!b) return;
    const end = Math.min(b.idx + 40, b.ids.length);
    for (; b.idx < end; b.idx++) {
      const r = await tg(this.env, "sendMessage", { chat_id: b.ids[b.idx], text: b.text });
      r.ok ? b.ok++ : b.fail++;
    }
    if (b.idx < b.ids.length) {
      await this.ctx.storage.put("broadcast", b);
      await this.ctx.storage.setAlarm(Date.now() + 2000);
    } else {
      await this.ctx.storage.delete("broadcast");
      await tg(this.env, "sendMessage", { chat_id: b.adminChat, text: `📣 Рассылка завершена: доставлено ${b.ok}, не доставлено ${b.fail}.` });
    }
  }
}
