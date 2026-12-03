import { DurableObject } from 'cloudflare:workers';
import APP_HTML from './app.html';
import { LEVELS, GAMES, BadInput } from './games.js';

// ---------- helpers ----------
const json = (data, status = 200) =>
  new Response(JSON.stringify(data), { status, headers: { 'content-type': 'application/json; charset=utf-8' } });

const enc = new TextEncoder();
const hex = (buf) => [...new Uint8Array(buf)].map((b) => b.toString(16).padStart(2, '0')).join('');

async function hmac(key, data) {
  const k = await crypto.subtle.importKey('raw', typeof key === 'string' ? enc.encode(key) : key,
    { name: 'HMAC', hash: 'SHA-256' }, false, ['sign']);
  return crypto.subtle.sign('HMAC', k, enc.encode(data));
}

const esc = (s) => String(s ?? '').replace(/[&<>"]/g, (c) => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;' }[c]));

// Секрет для webhook вычисляется из токена бота, отдельно его хранить не нужно.
async function webhookSecret(env) {
  return hex(await crypto.subtle.digest('SHA-256', enc.encode('webhook:' + env.BOT_TOKEN))).slice(0, 48);
}

async function tg(env, method, body) {
  const r = await fetch(`https://api.telegram.org/bot${env.BOT_TOKEN}/${method}`, {
    method: 'POST',
    headers: { 'content-type': 'application/json' },
    body: JSON.stringify(body),
  });
  const j = await r.json().catch(() => ({ ok: false, description: `HTTP ${r.status}` }));
  if (!j.ok) console.error('Telegram API error', method, j.description);
  return j;
}

// ---------- database: один Durable Object со встроенной SQLite ----------
// Все запросы к нему выполняются строго по очереди, поэтому «первый победитель»
// и переходы между уровнями не могут сломаться от одновременных запросов.
export class GameDB extends DurableObject {
  constructor(ctx, env) {
    super(ctx, env);
    this.sql = ctx.storage.sql;
    this.sql.exec(`CREATE TABLE IF NOT EXISTS users (
      id INTEGER PRIMARY KEY, username TEXT, first_name TEXT, last_name TEXT,
      level INTEGER NOT NULL DEFAULT 0, started_at INTEGER NOT NULL, finished_at INTEGER)`);
    this.sql.exec(`CREATE TABLE IF NOT EXISTS sessions (
      user_id INTEGER PRIMARY KEY, level INTEGER NOT NULL, state TEXT NOT NULL, created_at INTEGER NOT NULL)`);
    this.sql.exec(`CREATE TABLE IF NOT EXISTS winner (
      id INTEGER PRIMARY KEY CHECK (id = 1), user_id INTEGER NOT NULL, at INTEGER NOT NULL)`);
    // used: сколько попыток потрачено на текущем задании.
    try { this.sql.exec('ALTER TABLE users ADD COLUMN used INTEGER NOT NULL DEFAULT 0'); } catch {}
    try { this.sql.exec('ALTER TABLE users ADD COLUMN resets INTEGER NOT NULL DEFAULT 0'); } catch {}
  }
  all(q, ...b) { return this.sql.exec(q, ...b).toArray(); }
  one(q, ...b) { return this.all(q, ...b)[0] ?? null; }

  // Возвращает { status, data, finish? }
  handle(route, method, u, body) {
    const now = Date.now();
    this.sql.exec(
      `INSERT INTO users (id, username, first_name, last_name, level, started_at) VALUES (?, ?, ?, ?, 0, ?)
       ON CONFLICT(id) DO UPDATE SET username = excluded.username, first_name = excluded.first_name, last_name = excluded.last_name`,
      u.id, u.username ?? null, u.first_name ?? null, u.last_name ?? null, now);
    const user = this.one('SELECT * FROM users WHERE id = ?', u.id);
    // Организатор (ADMIN_ID) играет с бесконечными попытками и не участвует в розыгрыше.
    const unlimited = !!this.env.ADMIN_ID && String(u.id) === String(this.env.ADMIN_ID);
    const ok = (data) => ({ status: 200, data });
    const fail = (status, data) => ({ status, data });

    if (route === 'state' && method === 'GET') {
      const w = this.one('SELECT user_id FROM winner WHERE id = 1');
      return ok({
        name: u.first_name,
        level: user.level,
        finished: !!user.finished_at,
        prizeTaken: !!w,
        iAmWinner: w?.user_id === u.id,
        unlimited,
        used: user.used,
        resets: user.resets,
        levels: LEVELS.map(({ id, title, desc, lives }) => ({ id, title, desc, lives })),
      });
    }
    if (method !== 'POST') return fail(404, { error: 'Not found' });
    const level = body?.level;
    if (!Number.isInteger(level) || level !== user.level || level >= LEVELS.length) {
      return fail(400, { error: 'Этот уровень сейчас недоступен' });
    }
    const game = GAMES[LEVELS[level].id];

    const lives = LEVELS[level].lives;
    // Сбросить прогресс до первого задания, если попытки на этом закончились.
    const resetIfOut = (used) => {
      if (used < lives) return false;
      this.sql.exec('UPDATE users SET level = 0, used = 0, resets = resets + 1 WHERE id = ?', u.id);
      this.sql.exec('DELETE FROM sessions WHERE user_id = ?', u.id);
      return true;
    };

    // Пропуск уровня: только для организатора.
    if (route === 'skip') {
      if (!unlimited) return fail(403, { error: 'Недоступно' });
      this.sql.exec('DELETE FROM sessions WHERE user_id = ?', u.id);
      const next = level + 1;
      if (next >= LEVELS.length) {
        this.sql.exec('UPDATE users SET level = 0, used = 0 WHERE id = ?', u.id);
        return ok({ solved: true, final: { test: true } });
      }
      this.sql.exec('UPDATE users SET level = ?, used = 0 WHERE id = ?', next, u.id);
      return ok({ solved: true });
    }

    if (route === 'start') {
      // Каждый старт тратит попытку: выйти из игры, чтобы переиграть, нельзя.
      if (!unlimited) {
        if (resetIfOut(user.used)) return fail(409, { error: 'Все попытки истрачены', reset: true });
        this.sql.exec('UPDATE users SET used = used + 1 WHERE id = ?', u.id);
      }
      const { state, pub } = game.start(now);
      this.sql.exec(
        `INSERT INTO sessions (user_id, level, state, created_at) VALUES (?, ?, ?, ?)
         ON CONFLICT(user_id) DO UPDATE SET level = excluded.level, state = excluded.state, created_at = excluded.created_at`,
        u.id, level, JSON.stringify(state), now);
      return ok({ pub, used: unlimited ? 0 : user.used + 1, lives });
    }

    if (route === 'act') {
      const sess = this.one('SELECT * FROM sessions WHERE user_id = ?', u.id);
      if (!sess || sess.level !== level) return fail(409, { error: 'Игра не начата, начните уровень заново', restart: true });
      let out;
      try {
        out = game.act(JSON.parse(sess.state), body.input, now);
      } catch (e) {
        if (e instanceof BadInput) return fail(400, { error: e.message });
        throw e;
      }
      if (out.solved || out.failed) this.sql.exec('DELETE FROM sessions WHERE user_id = ?', u.id);
      else this.sql.exec('UPDATE sessions SET state = ? WHERE user_id = ?', JSON.stringify(out.state), u.id);

      const data = { res: out.res };
      if (out.failed) {
        data.failed = out.failed;
        data.livesLeft = unlimited ? lives : Math.max(0, lives - user.used);
        data.reset = unlimited ? false : resetIfOut(user.used);
      }
      let finish = null;
      if (out.solved) {
        data.solved = true;
        const next = level + 1;
        if (next === LEVELS.length && unlimited) {
          // Тестовое прохождение организатора: без победы, прогресс начинается заново.
          this.sql.exec('UPDATE users SET level = 0, used = 0 WHERE id = ?', u.id);
          data.final = { test: true };
        } else if (next === LEVELS.length) {
          this.sql.exec('UPDATE users SET level = ?, used = 0, finished_at = ? WHERE id = ?', next, now, u.id);
          const first = !this.one('SELECT 1 AS x FROM winner WHERE id = 1');
          if (first) this.sql.exec('INSERT INTO winner (id, user_id, at) VALUES (1, ?, ?)', u.id, now);
          const place = this.one('SELECT COUNT(*) AS c FROM users WHERE finished_at IS NOT NULL').c;
          data.final = { first, place };
          finish = { first, place, ms: now - user.started_at };
        } else {
          this.sql.exec('UPDATE users SET level = ?, used = 0 WHERE id = ?', next, u.id);
        }
      }
      return { status: 200, data, finish };
    }
    return fail(404, { error: 'Not found' });
  }

  stats() {
    return {
      total: this.one('SELECT COUNT(*) AS c FROM users').c,
      byLevel: this.all('SELECT level, COUNT(*) AS c FROM users GROUP BY level ORDER BY level'),
      winner: this.one('SELECT u.* FROM winner w JOIN users u ON u.id = w.user_id WHERE w.id = 1'),
    };
  }

  // Для тестов и сброса розыгрыша вручную (не доступно из интернета).
  exec(q, ...b) { return this.all(q, ...b); }
}

const db = (env) => env.GAME.get(env.GAME.idFromName('main'));

// ---------- Telegram Mini App auth ----------
// https://core.telegram.org/bots/webapps#validating-data-received-via-the-mini-app
async function authUser(req, env) {
  const initData = req.headers.get('x-init-data') || '';
  const params = new URLSearchParams(initData);
  const hash = params.get('hash');
  if (!hash) return null;
  params.delete('hash');
  const check = [...params.entries()]
    .sort(([a], [b]) => (a < b ? -1 : a > b ? 1 : 0))
    .map(([k, v]) => `${k}=${v}`)
    .join('\n');
  const secret = await hmac('WebAppData', env.BOT_TOKEN);
  if (hex(await hmac(secret, check)) !== hash) return null;
  const authDate = Number(params.get('auth_date')) * 1000;
  if (!authDate || Date.now() - authDate > 24 * 3600 * 1000) return null;
  try {
    const u = JSON.parse(params.get('user'));
    return u && Number.isInteger(u.id) ? u : null;
  } catch {
    return null;
  }
}

const displayName = (u) => [u.first_name, u.last_name].filter(Boolean).join(' ') || 'Без имени';

function fmtDuration(ms) {
  const s = Math.round(ms / 1000);
  const d = Math.floor(s / 86400), h = Math.floor((s % 86400) / 3600), m = Math.floor((s % 3600) / 60), sec = s % 60;
  return [d && `${d} д`, h && `${h} ч`, m && `${m} мин`, `${sec} с`].filter(Boolean).join(' ');
}

// ---------- API for the Mini App ----------
async function api(req, env, url, ctx) {
  const u = await authUser(req, env);
  if (!u) return json({ error: 'Откройте игру через бота в Telegram' }, 401);
  const body = req.method === 'POST' ? await req.json().catch(() => ({})) : null;
  const out = await db(env).handle(url.pathname.slice('/api/'.length), req.method, u, body);
  if (out.finish) ctx.waitUntil(notifyFinish(env, u, out.finish));
  return json(out.data, out.status);
}

async function notifyFinish(env, u, { first, place, ms }) {
  const text = [
    first ? '🏆 <b>ПОБЕДИТЕЛЬ! Первым прошёл все уровни</b>' : `🎉 Ещё один игрок прошёл все уровни (место №${place})`,
    '',
    `Имя: <a href="tg://user?id=${u.id}">${esc(displayName(u))}</a>`,
    `Ник: ${u.username ? '@' + esc(u.username) : 'нет ника'}`,
    `ID: <code>${u.id}</code>`,
    `Время прохождения: ${fmtDuration(ms)}`,
  ].join('\n');
  if (env.ADMIN_ID) await tg(env, 'sendMessage', { chat_id: env.ADMIN_ID, text, parse_mode: 'HTML' }).catch((e) => console.error(e));
  else console.error('ADMIN_ID не задан, уведомление не отправлено:', text);
  await tg(env, 'sendMessage', {
    chat_id: u.id,
    text: first
      ? '🏆 Поздравляем! Ты первым прошёл все уровни. Организатор уже получил уведомление и свяжется с тобой.'
      : `🎉 Поздравляем! Ты прошёл все уровни (место №${place}).`,
  }).catch(() => {});
}

// ---------- Bot webhook ----------
async function webhook(req, env, url) {
  if (req.headers.get('x-telegram-bot-api-secret-token') !== (await webhookSecret(env))) {
    return new Response('forbidden', { status: 403 });
  }
  const update = await req.json().catch(() => null);
  const msg = update?.message;
  if (!msg?.text || msg.chat?.type !== 'private') return new Response('ok');
  const appUrl = `${url.origin}/app`;
  const cmd = msg.text.trim().split(/[\s@]/)[0];
  const isAdmin = env.ADMIN_ID && String(msg.from.id) === String(env.ADMIN_ID);

  if (cmd === '/myid') {
    await tg(env, 'sendMessage', { chat_id: msg.chat.id, text: `Ваш ID: <code>${msg.from.id}</code>`, parse_mode: 'HTML' });
  } else if (cmd === '/stats' && isAdmin) {
    const { total, byLevel, winner: w } = await db(env).stats();
    const lines = [
      `👥 Игроков: ${total}`,
      ...byLevel.map((r) => (r.level >= LEVELS.length ? `✅ Прошли всё: ${r.c}` : `Уровень ${r.level + 1}: ${r.c}`)),
      '',
      w ? `🏆 Победитель: <a href="tg://user?id=${w.id}">${esc(displayName(w))}</a> ${w.username ? '@' + esc(w.username) : ''}`
        : '🏆 Победителя пока нет',
    ];
    await tg(env, 'sendMessage', { chat_id: msg.chat.id, text: lines.join('\n'), parse_mode: 'HTML' });
  } else {
    await tg(env, 'sendMessage', {
      chat_id: msg.chat.id,
      text: `Привет, ${msg.from.first_name || 'игрок'}! 🎮\n\nТебя ждут ${LEVELS.length} мини-игр: от простых к сложным. ` +
        'Тот, кто первым пройдёт все уровни, получит приз 🏆\n\nЖми кнопку ниже, чтобы начать.',
      reply_markup: { inline_keyboard: [[{ text: '🎮 Играть', web_app: { url: appUrl } }]] },
    });
  }
  return new Response('ok');
}

// Один раз открыть https://<worker>/setup после деплоя: подключает webhook и кнопку меню.
async function setup(env, url) {
  if (!env.BOT_TOKEN) return new Response('❌ Не задан секрет BOT_TOKEN в настройках Worker.', { status: 500 });
  const me = await tg(env, 'getMe', {});
  if (!me.ok) return new Response(`❌ Telegram не принял токен: ${me.description}`, { status: 500 });
  const wh = await tg(env, 'setWebhook', {
    url: `${url.origin}/webhook`,
    secret_token: await webhookSecret(env),
    allowed_updates: ['message'],
    drop_pending_updates: true,
  });
  await tg(env, 'setChatMenuButton', { menu_button: { type: 'web_app', text: 'Играть', web_app: { url: `${url.origin}/app` } } });
  await tg(env, 'setMyCommands', { commands: [
    { command: 'start', description: 'Начать игру' },
    { command: 'myid', description: 'Узнать свой Telegram ID' },
  ] });
  const lines = [
    `Бот: @${me.result.username}`,
    wh.ok ? '✅ Webhook подключён' : `❌ Webhook: ${wh.description}`,
    '✅ Кнопка «Играть» в меню',
    env.ADMIN_ID ? `✅ Уведомления придут на ID ${env.ADMIN_ID}` : '⚠️ ADMIN_ID не задан: напишите боту /myid и добавьте этот ID в секрет ADMIN_ID',
  ];
  return new Response(lines.join('\n'), { headers: { 'content-type': 'text/plain; charset=utf-8' } });
}

export default {
  async fetch(req, env, ctx) {
    const url = new URL(req.url);
    try {
      if (url.pathname === '/' || url.pathname === '/app') {
        return new Response(APP_HTML, { headers: { 'content-type': 'text/html; charset=utf-8' } });
      }
      if (url.pathname === '/setup') return await setup(env, url);
      // Только для локальных тестов: включается переменной DEV_TEST=1 в .dev.vars.
      if (url.pathname === '/__test/sql' && env.DEV_TEST === '1') {
        return json(await db(env).exec(await req.text()));
      }
      if (url.pathname === '/webhook' && req.method === 'POST') return await webhook(req, env, url);
      if (url.pathname.startsWith('/api/')) return await api(req, env, url, ctx);
      return new Response('Not found', { status: 404 });
    } catch (e) {
      console.error(e);
      return json({ error: 'Ошибка сервера, попробуйте ещё раз' }, 500);
    }
  },
};
