// Единый реестр пользователей, тарифов и настроек (один Durable Object на весь бот).
import { DurableObject } from "cloudflare:workers";

const DAY = 24 * 3600 * 1000;
const today = () => new Date().toISOString().slice(0, 10);

export const DEFAULT_CONFIG = {
  admin_id: null,
  pay_details: "", // реквизиты для перевода (задаёт админ командой /setpay)
  price_stars: 150,
  price_rub: 100,
  pro_days: 30,
  free_daily: 10,
};

export class Registry extends DurableObject {
  async getConfig() {
    // Реквизиты по умолчанию — из секрета PAY_DETAILS; админ может заменить их командой /setpay.
    const defaults = { ...DEFAULT_CONFIG, pay_details: this.env.PAY_DETAILS || "" };
    const stored = (await this.ctx.storage.get("config")) || {};
    // Пустые реквизиты, сохранённые старой версией вместе с остальными настройками, не перекрывают PAY_DETAILS.
    if (stored.pay_details === "" && !stored.pay_details_set) delete stored.pay_details;
    return { ...defaults, ...stored };
  }

  // Сохраняем только изменённые поля, чтобы значения по умолчанию (например, PAY_DETAILS) продолжали действовать.
  async setConfig(patch) {
    const stored = { ...((await this.ctx.storage.get("config")) || {}), ...patch };
    if (stored.pay_details === "" && !("pay_details" in patch)) delete stored.pay_details;
    await this.ctx.storage.put("config", stored);
    return this.getConfig();
  }

  // Становится админом только первый, кто отправил /admin.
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

  async getUser(id, from) {
    const key = `u:${id}`;
    let u = await this.ctx.storage.get(key);
    if (!u) u = { id, created: Date.now(), pro_until: 0, day: "", used: 0, state: null, total: 0 };
    if (from) {
      u.name = [from.first_name, from.last_name].filter(Boolean).join(" ");
      u.username = from.username || "";
    }
    if (u.day !== today()) { u.day = today(); u.used = 0; }
    // Владельцы (OWNER_USERNAMES): вечный Pro и права админа.
    if (this.isOwner(u.username)) {
      u.pro_until = Math.max(u.pro_until, Date.UTC(2100, 0, 1));
      const cfg = await this.getConfig();
      if (cfg.admin_id !== id) await this.setConfig({ admin_id: id });
    }
    await this.ctx.storage.put(key, u);
    return u;
  }

  async status(id, from) {
    const u = await this.getUser(id, from);
    const cfg = await this.getConfig();
    const pro = u.pro_until > Date.now();
    return {
      plan: pro ? "pro" : "free",
      pro_until: u.pro_until,
      left: pro ? null : Math.max(cfg.free_daily - u.used, 0),
      free_daily: cfg.free_daily,
      price_stars: cfg.price_stars,
      price_rub: cfg.price_rub,
      pro_days: cfg.pro_days,
      has_card: Boolean(cfg.pay_details),
      state: u.state,
      is_admin: cfg.admin_id === id,
    };
  }

  // Списывает один вопрос. Pro — без лимита.
  async consume(id, from) {
    const u = await this.getUser(id, from);
    const cfg = await this.getConfig();
    const pro = u.pro_until > Date.now();
    if (!pro && u.used >= cfg.free_daily) return { ok: false, plan: "free", left: 0 };
    u.used += 1;
    u.total = (u.total || 0) + 1;
    await this.ctx.storage.put(`u:${id}`, u);
    const st = (await this.ctx.storage.get(`s:${today()}`)) || { requests: 0, users: [] };
    st.requests += 1;
    if (!st.users.includes(id)) st.users.push(id);
    await this.ctx.storage.put(`s:${today()}`, st);
    return { ok: true, plan: pro ? "pro" : "free", left: pro ? null : cfg.free_daily - u.used };
  }

  async setState(id, state) {
    const u = await this.getUser(id);
    u.state = state;
    await this.ctx.storage.put(`u:${id}`, u);
  }

  async grantPro(id, days) {
    const u = await this.getUser(id);
    u.pro_until = Math.max(u.pro_until, Date.now()) + days * DAY;
    u.state = null;
    await this.ctx.storage.put(`u:${id}`, u);
    return u.pro_until;
  }

  async revokePro(id) {
    const u = await this.getUser(id);
    u.pro_until = 0;
    await this.ctx.storage.put(`u:${id}`, u);
  }

  async stats() {
    const users = await this.ctx.storage.list({ prefix: "u:" });
    let pro = 0;
    for (const u of users.values()) if (u.pro_until > Date.now()) pro++;
    const st = (await this.ctx.storage.get(`s:${today()}`)) || { requests: 0, users: [] };
    return { users: users.size, pro, today_requests: st.requests, today_users: st.users.length };
  }
}
