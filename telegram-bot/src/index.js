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

// ---------- database ----------
let schemaReady = false;
async function ensureSchema(env) {
  if (schemaReady) return;
  await env.DB.batch([
    env.DB.prepare(`CREATE TABLE IF NOT EXISTS users (
      id INTEGER PRIMARY KEY, username TEXT, first_name TEXT, last_name TEXT,
      level INTEGER NOT NULL DEFAULT 0, started_at INTEGER NOT NULL, finished_at INTEGER)`),
    env.DB.prepare(`CREATE TABLE IF NOT EXISTS sessions (
      user_id INTEGER PRIMARY KEY, level INTEGER NOT NULL, state TEXT NOT NULL,
      ver INTEGER NOT NULL DEFAULT 0, created_at INTEGER NOT NULL)`),
    env.DB.prepare(`CREATE TABLE IF NOT EXISTS winner (
      id INTEGER PRIMARY KEY CHECK (id = 1), user_id INTEGER NOT NULL, at INTEGER NOT NULL)`),
  ]);
  schemaReady = true;
}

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
async function api(req, env, url) {
  const u = await authUser(req, env);
  if (!u) return json({ error: 'Откройте игру через бота в Telegram' }, 401);
  await ensureSchema(env);
  const now = Date.now();

  await env.DB.prepare(
    `INSERT INTO users (id, username, first_name, last_name, level, started_at) VALUES (?, ?, ?, ?, 0, ?)
     ON CONFLICT(id) DO UPDATE SET username = excluded.username, first_name = excluded.first_name, last_name = excluded.last_name`
  ).bind(u.id, u.username ?? null, u.first_name ?? null, u.last_name ?? null, now).run();
  const user = await env.DB.prepare('SELECT * FROM users WHERE id = ?').bind(u.id).first();

  const route = url.pathname.slice('/api/'.length);

  if (route === 'state' && req.method === 'GET') {
    const w = await env.DB.prepare('SELECT user_id FROM winner WHERE id = 1').first();
    return json({
      name: u.first_name,
      level: user.level,
      finished: !!user.finished_at,
      prizeTaken: !!w,
      iAmWinner: w?.user_id === u.id,
      levels: LEVELS.map(({ id, title, desc }) => ({ id, title, desc })),
    });
  }

  if (req.method !== 'POST') return json({ error: 'Not found' }, 404);
  const body = await req.json().catch(() => ({}));
  const level = body.level;
  if (!Number.isInteger(level) || level !== user.level || level >= LEVELS.length) {
    return json({ error: 'Этот уровень сейчас недоступен' }, 400);
  }
  const game = GAMES[LEVELS[level].id];

  if (route === 'start') {
    const { state, pub } = game.start(now);
    await env.DB.prepare(
      `INSERT INTO sessions (user_id, level, state, ver, created_at) VALUES (?, ?, ?, 0, ?)
       ON CONFLICT(user_id) DO UPDATE SET level = excluded.level, state = excluded.state, ver = sessions.ver + 1, created_at = excluded.created_at`
    ).bind(u.id, level, JSON.stringify(state), now).run();
    return json({ pub });
  }

  if (route === 'act') {
    const sess = await env.DB.prepare('SELECT * FROM sessions WHERE user_id = ?').bind(u.id).first();
    if (!sess || sess.level !== level) return json({ error: 'Игра не начата, начните уровень заново', restart: true }, 409);
    let out;
    try {
      out = game.act(JSON.parse(sess.state), body.input, now);
    } catch (e) {
      if (e instanceof BadInput) return json({ error: e.message }, 400);
      throw e;
    }

    if (out.solved || out.failed) {
      const del = await env.DB.prepare('DELETE FROM sessions WHERE user_id = ? AND ver = ?').bind(u.id, sess.ver).run();
      if (!del.meta.changes) return json({ error: 'Ход уже обработан', restart: true }, 409);
    } else {
      const upd = await env.DB.prepare('UPDATE sessions SET state = ?, ver = ver + 1 WHERE user_id = ? AND ver = ?')
        .bind(JSON.stringify(out.state), u.id, sess.ver).run();
      if (!upd.meta.changes) return json({ error: 'Слишком быстро, повторите ход' }, 409);
    }

    const resp = { res: out.res };
    if (out.failed) resp.failed = out.failed;
    if (out.solved) {
      resp.solved = true;
      const next = level + 1;
      const isFinal = next === LEVELS.length;
      const upd = await env.DB.prepare(
        'UPDATE users SET level = ?, finished_at = CASE WHEN ? THEN ? ELSE finished_at END WHERE id = ? AND level = ?'
      ).bind(next, isFinal ? 1 : 0, now, u.id, level).run();
      if (upd.meta.changes && isFinal) {
        resp.final = await onFinish(env, u, user.started_at, now);
      }
    }
    return json(resp);
  }

  return json({ error: 'Not found' }, 404);
}

async function onFinish(env, u, startedAt, now) {
  const ins = await env.DB.prepare('INSERT OR IGNORE INTO winner (id, user_id, at) VALUES (1, ?, ?)').bind(u.id, now).run();
  const first = ins.meta.changes === 1;
  const place = (await env.DB.prepare('SELECT COUNT(*) AS c FROM users WHERE finished_at IS NOT NULL AND finished_at <= ?')
    .bind(now).first()).c;

  const text = [
    first ? '🏆 <b>ПОБЕДИТЕЛЬ! Первым прошёл все уровни</b>' : `🎉 Ещё один игрок прошёл все уровни (место №${place})`,
    '',
    `Имя: <a href="tg://user?id=${u.id}">${esc(displayName(u))}</a>`,
    `Ник: ${u.username ? '@' + esc(u.username) : 'нет ника'}`,
    `ID: <code>${u.id}</code>`,
    `Время прохождения: ${fmtDuration(now - startedAt)}`,
  ].join('\n');

  if (env.ADMIN_ID) {
    await tg(env, 'sendMessage', { chat_id: env.ADMIN_ID, text, parse_mode: 'HTML' }).catch((e) => console.error(e));
  } else {
    console.error('ADMIN_ID не задан, уведомление не отправлено:', text);
  }
  await tg(env, 'sendMessage', {
    chat_id: u.id,
    text: first
      ? '🏆 Поздравляем! Ты первым прошёл все уровни. Организатор уже получил уведомление и свяжется с тобой.'
      : `🎉 Поздравляем! Ты прошёл все уровни (место №${place}).`,
  }).catch(() => {});
  return { first, place };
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
    await ensureSchema(env);
    const total = (await env.DB.prepare('SELECT COUNT(*) AS c FROM users').first()).c;
    const byLevel = (await env.DB.prepare('SELECT level, COUNT(*) AS c FROM users GROUP BY level ORDER BY level').all()).results;
    const w = await env.DB.prepare(
      'SELECT u.* FROM winner w JOIN users u ON u.id = w.user_id WHERE w.id = 1').first();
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
  async fetch(req, env) {
    const url = new URL(req.url);
    try {
      if (url.pathname === '/' || url.pathname === '/app') {
        return new Response(APP_HTML, { headers: { 'content-type': 'text/html; charset=utf-8' } });
      }
      if (url.pathname === '/setup') return await setup(env, url);
      if (url.pathname === '/webhook' && req.method === 'POST') return await webhook(req, env, url);
      if (url.pathname.startsWith('/api/')) return await api(req, env, url);
      return new Response('Not found', { status: 404 });
    } catch (e) {
      console.error(e);
      return json({ error: 'Ошибка сервера, попробуйте ещё раз' }, 500);
    }
  },
};
