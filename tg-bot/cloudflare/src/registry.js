// Единый реестр: пользователи, тарифы, язык, экзамен, промокоды, тесты, рассылки (один Durable Object на весь бот).
import { DurableObject } from "cloudflare:workers";
import { tg } from "./telegram.js";
import { detectLang, t } from "./i18n.js";

const DAY = 24 * 3600 * 1000;
const dayStr = (ms) => new Date(ms).toISOString().slice(0, 10);
const today = () => dayStr(Date.now());
// понедельник текущей недели — ключ недельного рейтинга
const weekKey = () => { const d = new Date(); d.setUTCDate(d.getUTCDate() - ((d.getUTCDay() + 6) % 7)); return dayStr(d.getTime()); };
const STREAK_MILESTONES = [3, 7, 14, 30, 50, 100, 365];
export const POINTS = { question: 1, quiz_right: 2, quiz_perfect: 5, mock: 10, review_right: 3 };

// Значки: ключ → условие (тексты значков — в i18n).
export const BADGES = [
  ["first", (u) => u.total >= 1], ["q50", (u) => u.total >= 50], ["q500", (u) => u.total >= 500],
  ["streak3", (u) => u.best_streak >= 3], ["streak7", (u) => u.best_streak >= 7], ["streak30", (u) => u.best_streak >= 30],
  ["quiz1", (u) => u.quizzes >= 1], ["quiz10", (u) => u.quizzes >= 10], ["perfect", (u) => u.perfect >= 1],
  ["mock", (u) => u.mocks >= 1], ["review", (u) => u.reviewed >= 10], ["friend", (u) => u.refs >= 1], ["friends5", (u) => u.refs >= 5],
];
export const level = (points) => Math.floor(Math.sqrt((points || 0) / 20)) + 1;
const shortName = (u) => { const [a, b] = String(u.name || "").split(" "); return (a || "🙂").slice(0, 16) + (b ? ` ${b[0]}.` : ""); };
const langOfUser = (u) => u.lang || detectLang(u.lang_code);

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
      u = { id, created: Date.now(), pro_until: 0, day: "", used: 0, state: null, total: 0, refs: 0, lang: null, exam: null,
        points: 0, wpts: 0, week: "", streak: 0, best_streak: 0, last_active: "", quizzes: 0, perfect: 0, mocks: 0, reviewed: 0, mistakes: [] };
      if (cfg.trial_days > 0) { u.pro_until = Date.now() + cfg.trial_days * DAY; u.trial = true; }
    }
    if (from) {
      u.name = [from.first_name, from.last_name].filter(Boolean).join(" ");
      u.username = from.username || "";
      if (!u.lang_code) u.lang_code = from.language_code || "";
      u.blocked = false; // пишет боту — значит, не заблокировал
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
      state: u.state, quiz_subj: u.quiz_subj || null,
      lang: u.lang,
      lang_code: u.lang_code,
      exam: u.exam,
      refs: u.refs || 0,
      tutor: Boolean(u.tutor),
      muted: Boolean(u.muted),
      points: u.points || 0,
      streak: u.last_active === today() || u.last_active === dayStr(Date.now() - DAY) ? u.streak || 0 : 0,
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
    const milestone = this.touch(u, POINTS.question);
    await this.saveUser(u);
    const st = (await this.ctx.storage.get(`s:${today()}`)) || { requests: 0, users: [] };
    st.requests += 1;
    if (!st.users.includes(id)) st.users.push(id);
    await this.ctx.storage.put(`s:${today()}`, st);
    return { ok: true, plan: pro ? "pro" : "free", left: pro ? null : cfg.free_daily - u.used, lang: u.lang, exam: u.exam, tutor: Boolean(u.tutor), milestone };
  }

  // ---------- очки и серии ----------

  // Отмечает активность сегодня и начисляет очки. Возвращает длину серии, если это «круглое» число, иначе 0.
  touch(u, pts = 0) {
    let milestone = 0;
    const d = today();
    if (u.last_active !== d) {
      u.streak = u.last_active === dayStr(Date.now() - DAY) ? (u.streak || 0) + 1 : 1;
      u.last_active = d;
      u.best_streak = Math.max(u.best_streak || 0, u.streak);
      if (STREAK_MILESTONES.includes(u.streak)) milestone = u.streak;
    }
    if (u.week !== weekKey()) { u.week = weekKey(); u.wpts = 0; }
    u.points = (u.points || 0) + pts;
    u.wpts = (u.wpts || 0) + pts;
    return milestone;
  }

  async profile(id) {
    const u = await this.getUser(id);
    if (u.week !== weekKey()) { u.week = weekKey(); u.wpts = 0; }
    const z = { total: 0, best_streak: 0, quizzes: 0, perfect: 0, mocks: 0, reviewed: 0, refs: 0, ...u };
    const alive = u.last_active === today() || u.last_active === dayStr(Date.now() - DAY);
    return {
      name: shortName(u), points: u.points || 0, wpts: u.wpts || 0, level: level(u.points), next_level: 20 * level(u.points) ** 2,
      streak: alive ? u.streak || 0 : 0, best_streak: z.best_streak, total: z.total, quizzes: z.quizzes, perfect: z.perfect,
      mocks: z.mocks, refs: z.refs, mistakes: (u.mistakes || []).length,
      due: (u.mistakes || []).filter((m) => m.due <= Date.now()).length,
      badges: BADGES.filter(([, ok]) => ok(z)).map(([k]) => k),
      plan: u.plan ? { date: u.plan.date, subject: u.plan.subject, today: u.plan.days.find((x) => x.d === today())?.topic || null,
        next: u.plan.days.filter((x) => x.d >= today()).slice(0, 7) } : null,
    };
  }

  // Рейтинг недели: топ-10 и место пользователя, плюс рейтинг среди друзей (кого пригласил он и кто пригласил его).
  async leaderboard(id) {
    const wk = weekKey();
    const all = [...(await this.ctx.storage.list({ prefix: "u:" })).values()];
    const me = all.find((u) => u.id === id) || {};
    const row = (u) => ({ name: shortName(u), pts: u.week === wk ? u.wpts || 0 : 0, me: u.id === id, lvl: level(u.points) });
    const sorted = all.map(row).filter((r) => r.pts > 0 || r.me).sort((a, b) => b.pts - a.pts);
    const myRank = sorted.findIndex((r) => r.me) + 1;
    const friends = all.filter((u) => u.id === id || u.ref_by === id || u.id === me.ref_by).map(row).sort((a, b) => b.pts - a.pts);
    return { top: sorted.slice(0, 10), rank: myRank, my: row(me), friends: friends.length > 1 ? friends.slice(0, 20) : [] };
  }

  // ---------- ошибки для повторения ----------

  addMistake(u, q) {
    u.mistakes = (u.mistakes || []).filter((m) => m.question !== q.question);
    u.mistakes.push({ id: `${Date.now().toString(36)}${Math.random().toString(36).slice(2, 6)}`, question: q.question,
      options: q.options, correct: q.correct, explanation: q.explanation || "", due: Date.now() + 2 * DAY });
    if (u.mistakes.length > 40) u.mistakes = u.mistakes.slice(-40);
  }

  async getReview(id, n = 10) {
    const u = await this.getUser(id);
    const all = u.mistakes || [];
    const due = all.filter((m) => m.due <= Date.now()).sort((a, b) => a.due - b.due).slice(0, n);
    const next = all.length ? Math.min(...all.map((m) => m.due)) : null;
    return { items: due, total: all.length, next };
  }

  // Результат теста из мини-приложения: { correct, total, wrong: [вопросы], mock, review_ok: [id], review_bad: [id] }
  async recordQuiz(id, r) {
    const u = await this.getUser(id);
    const right = Math.max(0, Math.min(Number(r.correct) || 0, 50));
    let pts = right * POINTS.quiz_right;
    for (const q of (r.wrong || []).slice(0, 25)) if (q?.question && Array.isArray(q.options)) this.addMistake(u, q);
    const okIds = new Set(r.review_ok || []);
    if (okIds.size) {
      u.mistakes = (u.mistakes || []).filter((m) => !okIds.has(m.id));
      u.reviewed = (u.reviewed || 0) + okIds.size;
      pts += okIds.size * (POINTS.review_right - POINTS.quiz_right);
    }
    for (const m of u.mistakes || []) if ((r.review_bad || []).includes(m.id)) m.due = Date.now() + 2 * DAY;
    if (r.mock) { u.mocks = (u.mocks || 0) + 1; pts += POINTS.mock; } else if (!okIds.size && !(r.review_bad || []).length) u.quizzes = (u.quizzes || 0) + 1;
    if (r.total > 0 && right === Number(r.total)) { u.perfect = (u.perfect || 0) + 1; pts += POINTS.quiz_perfect; }
    const milestone = this.touch(u, pts);
    await this.saveUser(u);
    return { points: u.points, added: pts, milestone };
  }

  // ---------- план подготовки ----------

  async setPlan(id, p) {
    const u = await this.getUser(id);
    if (!p) { u.plan = null; await this.saveUser(u); return null; }
    const start = Date.now() + DAY;
    let end = Date.parse(p.date);
    const topics = p.topics;
    if (!Number.isFinite(end) || end <= start) end = start + (topics.length + 1) * DAY;
    else end -= DAY; // накануне экзамена — отдых
    const nDays = Math.max(1, Math.round((end - start) / DAY));
    const days = [];
    if (nDays >= topics.length + 3) {
      // хватает дней: темы равномерно, каждую 7-ю тренировку и последние 2 дня — пробный вариант
      const studyDays = nDays - 2;
      topics.forEach((topic, i) => days.push({ d: dayStr(start + Math.floor((i * studyDays) / topics.length) * DAY), topic }));
      for (let k = 7; k < studyDays; k += 7) if (!days.some((x) => x.d === dayStr(start + k * DAY))) days.push({ d: dayStr(start + k * DAY), topic: "🎯 mock" });
      days.push({ d: dayStr(start + studyDays * DAY), topic: "🎯 mock" }, { d: dayStr(start + (studyDays + 1) * DAY), topic: "🔁 review" });
    } else {
      // мало дней: по несколько тем в день
      const per = Math.ceil(topics.length / nDays);
      for (let k = 0; k * per < topics.length; k++) days.push({ d: dayStr(start + k * DAY), topic: topics.slice(k * per, k * per + per).join("; ") });
    }
    days.sort((a, b) => a.d.localeCompare(b.d));
    u.plan = { date: p.date, subject: p.subject, days, created: Date.now() };
    await this.saveUser(u);
    return u.plan;
  }

  async planToday(id) {
    const u = await this.getUser(id);
    return u.plan?.days.find((x) => x.d === today()) || null;
  }

  // ---------- подарочный Pro ----------

  async createGift(fromId) {
    const cfg = await this.getConfig();
    const code = "GIFT" + Array.from(crypto.getRandomValues(new Uint8Array(6)), (b) => "ABCDEFGHJKLMNPQRSTUVWXYZ23456789"[b % 32]).join("");
    await this.ctx.storage.put(`p:${code}`, { days: cfg.pro_days, uses: 1, used_by: [], gift_from: fromId });
    return { code, days: cfg.pro_days };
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
    return { ok: true, until: await this.grantPro(id, p.days), gift_from: p.gift_from || null, days: p.days };
  }

  // ---------- тесты (quiz-опросы Telegram) ----------

  // polls: [{ id, correct, q: {question, options, correct, explanation}, mid? }] — mid есть у вопросов на повторение
  // ---------- Мои тесты: сохранённые сгенерированные тесты (до 15 на человека) ----------
  async saveTest(userId, topic, quiz) {
    if (!quiz?.length) return null;
    const list = (await this.ctx.storage.get(`tests:${userId}`)) || [];
    const id = Date.now().toString(36);
    list.unshift({ id, topic: String(topic).slice(0, 120), n: quiz.length, ts: Date.now() });
    for (const old of list.splice(15)) await this.ctx.storage.delete(`test:${userId}:${old.id}`);
    await this.ctx.storage.put(`test:${userId}:${id}`, quiz);
    await this.ctx.storage.put(`tests:${userId}`, list);
    return id;
  }

  async listTests(userId) {
    return (await this.ctx.storage.get(`tests:${userId}`)) || [];
  }

  async getTest(userId, id) {
    const meta = ((await this.ctx.storage.get(`tests:${userId}`)) || []).find((x) => x.id === id);
    if (!meta) return null;
    return { ...meta, quiz: (await this.ctx.storage.get(`test:${userId}:${id}`)) || [] };
  }

  async deleteTests(userId, id = null) {
    const list = (await this.ctx.storage.get(`tests:${userId}`)) || [];
    const gone = id ? list.filter((x) => x.id === id) : list;
    for (const x of gone) await this.ctx.storage.delete(`test:${userId}:${x.id}`);
    await this.ctx.storage.put(`tests:${userId}`, id ? list.filter((x) => x.id !== id) : []);
  }

  async startQuiz(userId, chatId, polls, kind = "quiz") {
    const u = await this.getUser(userId);
    u.quiz = { total: polls.length, answered: 0, correct: 0, chat: chatId, kind };
    await this.saveUser(u);
    for (const p of polls) await this.ctx.storage.put(`q:${p.id}`, { user: userId, correct: p.correct, q: p.q, mid: p.mid || null });
  }

  async quizAnswer(pollId, userId, options) {
    const q = await this.ctx.storage.get(`q:${pollId}`);
    if (!q || q.user !== userId) return null;
    await this.ctx.storage.delete(`q:${pollId}`);
    const u = await this.getUser(userId);
    if (!u.quiz) return null;
    u.quiz.answered += 1;
    const right = options?.[0] === q.correct;
    let pts = 0;
    if (right) {
      u.quiz.correct += 1;
      pts += q.mid ? POINTS.review_right : POINTS.quiz_right;
      if (q.mid) { u.mistakes = (u.mistakes || []).filter((m) => m.id !== q.mid); u.reviewed = (u.reviewed || 0) + 1; }
    } else if (q.mid) {
      const m = (u.mistakes || []).find((x) => x.id === q.mid);
      if (m) m.due = Date.now() + 2 * DAY;
    } else if (q.q) this.addMistake(u, q.q);
    const done = u.quiz.answered >= u.quiz.total;
    const res = { done, correct: u.quiz.correct, total: u.quiz.total, chat: u.quiz.chat, kind: u.quiz.kind, lang: langOfUser(u), mistakes: (u.mistakes || []).length };
    if (done) {
      if (u.quiz.kind === "quiz") u.quizzes = (u.quizzes || 0) + 1;
      if (u.quiz.correct === u.quiz.total) { u.perfect = (u.perfect || 0) + 1; pts += POINTS.quiz_perfect; }
      u.quiz = null;
    }
    res.milestone = this.touch(u, pts);
    res.points = u.points;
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

  // ---------- рассылки и напоминания (очередь сообщений, отправляем пачками) ----------

  async queueMessages(items, report = null) {
    const ob = (await this.ctx.storage.get("outbox")) || { items: [], idx: 0, ok: 0, fail: 0, reports: [] };
    ob.items.push(...items);
    if (report) ob.reports.push({ ...report, end: ob.items.length, ok0: ob.ok, fail0: ob.fail });
    await this.ctx.storage.put("outbox", ob);
    if ((await this.ctx.storage.getAlarm()) === null) await this.ctx.storage.setAlarm(Date.now() + 500);
  }

  async startBroadcast(text, adminChat) {
    const users = await this.ctx.storage.list({ prefix: "u:" });
    const ids = [...users.values()].map((u) => u.id);
    await this.queueMessages(ids.map((chat) => ({ chat, text })), { adminChat });
    return ids.length;
  }

  // Раз в день (cron): одно напоминание на пользователя — тема дня из плана, ошибки на повторение или «не прерви серию».
  async daily() {
    const users = [...(await this.ctx.storage.list({ prefix: "u:" })).values()];
    const d = today(), yesterday = dayStr(Date.now() - DAY), monthAgo = dayStr(Date.now() - 30 * DAY);
    const items = [];
    for (const u of users) {
      if (!u.last_active || u.last_active < monthAgo || u.muted || u.blocked) continue;
      const lang = langOfUser(u);
      const item = u.plan?.days.find((x) => x.d === d);
      const due = (u.mistakes || []).filter((m) => m.due <= Date.now()).length;
      if (item) {
        const topic = item.topic === "🎯 mock" ? t(lang, "plan_mock") : item.topic === "🔁 review" ? t(lang, "plan_review") : item.topic;
        items.push({ chat: u.id, text: t(lang, "plan_today", topic, u.plan.subject), markup: { inline_keyboard: [
          [{ text: t(lang, "btn_plan_quiz"), callback_data: "plan:quiz" }, { text: t(lang, "btn_plan_explain"), callback_data: "plan:explain" }],
        ] } });
      } else if (due >= 3) {
        items.push({ chat: u.id, text: t(lang, "review_due", due), markup: { inline_keyboard: [[{ text: t(lang, "btn_review"), callback_data: "review" }]] } });
      } else if (u.last_active === yesterday && (u.streak || 0) >= 2) {
        items.push({ chat: u.id, text: t(lang, "streak_keep", u.streak) });
      }
    }
    if (items.length) await this.queueMessages(items);
    return items.length;
  }

  async setMuted(id, muted) { await this.update(id, { muted }); }

  // Отправляем пачками по 40 (лимит запросов на один вызов), между пачками — пауза.
  async alarm() {
    // старая рассылка из прошлой версии
    const old = await this.ctx.storage.get("broadcast");
    if (old) {
      await this.ctx.storage.delete("broadcast");
      await this.queueMessages(old.ids.slice(old.idx).map((chat) => ({ chat, text: old.text })), { adminChat: old.adminChat });
      return;
    }
    const ob = await this.ctx.storage.get("outbox");
    if (!ob) return;
    const end = Math.min(ob.idx + 40, ob.items.length);
    for (; ob.idx < end; ob.idx++) {
      const it = ob.items[ob.idx];
      const r = await tg(this.env, "sendMessage", { chat_id: it.chat, text: it.text, ...(it.markup ? { reply_markup: it.markup } : {}) });
      r.ok ? ob.ok++ : ob.fail++;
      // пользователь заблокировал бота — больше не пишем ему напоминания
      if (!r.ok && /blocked|deactivated|chat not found/i.test(r.description || "")) {
        const u = await this.ctx.storage.get(`u:${it.chat}`);
        if (u) { u.blocked = true; await this.ctx.storage.put(`u:${it.chat}`, u); }
      }
    }
    const reports = (ob.reports || []).filter((rp) => rp.end <= ob.idx);
    ob.reports = (ob.reports || []).filter((rp) => rp.end > ob.idx);
    if (ob.idx < ob.items.length) {
      await this.ctx.storage.put("outbox", ob);
      await this.ctx.storage.setAlarm(Date.now() + 2000);
    } else {
      await this.ctx.storage.delete("outbox");
    }
    for (const rp of reports) {
      await tg(this.env, "sendMessage", { chat_id: rp.adminChat, text: `📣 Рассылка завершена: доставлено ${ob.ok - rp.ok0}, не доставлено ${ob.fail - rp.fail0}.` });
    }
  }
}
