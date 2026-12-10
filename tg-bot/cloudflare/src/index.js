/**
 * Telegram-бот «помощник по учёбе» на Cloudflare Workers.
 *
 *  Telegram -> POST /webhook -> команды, меню, кнопки, оплаты и тесты обрабатываются сразу;
 *  вопросы уходят в ChatSession (очередь + история), ответ — через Workers AI / Claude.
 *  Пользователи, тарифы, язык, экзамены, промокоды — в Registry (один на весь бот).
 *  Мини-приложение: GET /app, API: /api/*.
 *
 * Секреты: TELEGRAM_BOT_TOKEN (обязательно), ANTHROPIC_API_KEY (Pro на Claude), PAY_DETAILS (реквизиты).
 * Переменная OWNER_USERNAMES — владельцы (вечный Pro + админ). Иначе админом становится первый, кто отправит /admin.
 */

import APP_HTML from "./app.html";
import { tg, sendPhotoDataUrl } from "./telegram.js";
import { solve, makeQuiz, isLimitError } from "./ai.js";
import { extractSvgs, sanitize } from "./svg.js";
import { t, date, detectLang, menuAction, mainKeyboard, EXAMS, LANGS } from "./i18n.js";
export { ChatSession } from "./chat.js";
export { Registry } from "./registry.js";

const registry = (env) => env.REGISTRY.get(env.REGISTRY.idFromName("global"));
const chat = (env, chatId) => env.CHATS.get(env.CHATS.idFromName(String(chatId)));
const langOf = (st) => (LANGS.includes(st.lang) ? st.lang : detectLang(st.lang_code));
const send = (env, chatId, text, extra = {}) => tg(env, "sendMessage", { chat_id: chatId, text, ...extra });

let botUsername = null;
async function getBotUsername(env) {
  if (!botUsername) botUsername = (await tg(env, "getMe", {})).result?.username || "qarek_bot";
  return botUsername;
}
const refLink = async (env, id) => `https://t.me/${await getBotUsername(env)}?start=ref_${id}`;

// ---------- клавиатуры ----------

const welcomeKeyboard = (lang, origin) => ({ inline_keyboard: [
  [{ text: t(lang, "btn_buy"), callback_data: "buy" }],
  [{ text: t(lang, "btn_free"), callback_data: "free" }],
  [{ text: t(lang, "btn_app"), web_app: { url: `${origin}/app` } }],
] });

const proKeyboard = (lang, st) => ({ inline_keyboard: [
  [{ text: t(lang, "pay_stars", st.price_stars), callback_data: "pay_stars" }],
  ...(st.has_card ? [[{ text: t(lang, "pay_card", st.price_rub), callback_data: "pay_card" }]] : []),
  [{ text: t(lang, "promo_btn"), callback_data: "promo" }],
] });

const examKeyboard = (lang) => ({ inline_keyboard: [
  [{ text: "🇺🇦 " + EXAMS.nmt[lang], callback_data: "exam:nmt" }],
  [{ text: "🇷🇺 " + EXAMS.oge[lang], callback_data: "exam:oge" }, { text: "🇷🇺 " + EXAMS.ege[lang], callback_data: "exam:ege" }],
  [{ text: t(lang, "exam_none"), callback_data: "exam:none" }],
] });

const langKeyboard = { inline_keyboard: [[
  { text: "🇺🇦 Українська", callback_data: "lang:uk" },
  { text: "🇷🇺 Русский", callback_data: "lang:ru" },
  { text: "🇬🇧 English", callback_data: "lang:en" },
]] };

function invoiceParams(st, userId) {
  return {
    title: `Pro — ${st.pro_days} days`,
    description: "Pro: без лимита, самый умный ИИ, подробные объяснения / unlimited, smartest AI.",
    payload: `pro:${userId}`,
    currency: "XTR",
    prices: [{ label: `Pro ${st.pro_days}d`, amount: st.price_stars }],
    provider_token: "",
  };
}

async function notifyAdminReceipt(env, cfg, from, sendFn) {
  const who = `${from.first_name || ""} ${from.last_name || ""}`.trim() + (from.username ? ` @${from.username}` : "");
  const caption = `💳 Скриншот оплаты Pro\nОт: ${who}\nID: ${from.id}\n\nПроверьте поступление ${cfg.price_rub} ₽.`;
  const markup = { inline_keyboard: [[
    { text: "✅ Одобрить", callback_data: `ok:${from.id}` },
    { text: "❌ Отклонить", callback_data: `no:${from.id}` },
  ]] };
  return sendFn(caption, markup);
}

// Ставит задание в очередь чата, списав лимит. Возвращает false, если лимит исчерпан.
async function enqueueJob(env, chatId, from, lang, job) {
  const reg = registry(env);
  const c = await reg.consume(from.id, from);
  if (!c.ok) {
    const st = await reg.status(from.id);
    await send(env, chatId, t(lang, "limit", st.free_daily), { reply_markup: { inline_keyboard: [[{ text: t(lang, "btn_buy"), callback_data: "buy" }]] } });
    return false;
  }
  const ctx = { plan: c.plan, lang, exam: c.exam, task: job.task || null };
  await chat(env, chatId).enqueue({ ...job, ctx });
  if (c.plan === "free" && c.left === 2) await send(env, chatId, t(lang, "left2"));
  return true;
}

// ---------- кнопки (callback) ----------

async function handleCallback(env, cq) {
  const userId = cq.from.id;
  const chatId = cq.message?.chat?.id;
  const reg = registry(env);
  const data = cq.data || "";
  await tg(env, "answerCallbackQuery", { callback_query_id: cq.id });
  const st = await reg.status(userId, cq.from);
  const lang = langOf(st);

  if (data === "free") return send(env, chatId, t(lang, "free_ok"), { reply_markup: mainKeyboard(lang) });
  if (data === "buy") return send(env, chatId, t(lang, "pro_text", st), { reply_markup: proKeyboard(lang, st) });
  if (data === "pay_stars") return tg(env, "sendInvoice", { chat_id: chatId, ...invoiceParams(st, userId) });
  if (data === "promo") {
    await reg.update(userId, { state: "promo" });
    return send(env, chatId, t(lang, "promo_ask"));
  }
  if (data === "pay_card") {
    const cfg = await reg.getConfig();
    if (!cfg.pay_details) return send(env, chatId, t(lang, "card_unavailable"));
    await reg.update(userId, { state: "awaiting_receipt" });
    return send(env, chatId, t(lang, "card_text", cfg.price_rub, cfg.pay_details),
      { reply_markup: { inline_keyboard: [[{ text: t(lang, "cancel"), callback_data: "cancel_state" }]] } });
  }
  if (data === "cancel_state") {
    await reg.update(userId, { state: null });
    return send(env, chatId, t(lang, "canceled"));
  }
  if (data.startsWith("exam:")) {
    const exam = data.slice(5);
    await reg.update(userId, { exam: EXAMS[exam] ? exam : null });
    return send(env, chatId, EXAMS[exam] ? t(lang, "exam_set", EXAMS[exam][lang]) : t(lang, "exam_off"));
  }
  if (data.startsWith("lang:")) {
    const l = data.slice(5);
    if (!LANGS.includes(l)) return;
    await reg.update(userId, { lang: l });
    return send(env, chatId, t(l, "lang_set"), { reply_markup: mainKeyboard(l) });
  }
  if (data === "act:check") {
    await reg.update(userId, { state: "check" });
    return send(env, chatId, t(lang, "check_ask"));
  }
  if (data === "act:simpler" || data === "act:similar") {
    return enqueueJob(env, chatId, cq.from, lang, { type: "action", chatId, action: data.slice(4) });
  }
  if (data.startsWith("ok:") || data.startsWith("no:")) {
    const cfg = await reg.getConfig();
    if (cfg.admin_id !== userId) return;
    const target = Number(data.slice(3));
    const tst = await reg.status(target);
    const tl = langOf(tst);
    const caption = cq.message?.caption || "";
    if (data.startsWith("ok:")) {
      const until = await reg.grantPro(target, cfg.pro_days);
      await send(env, target, t(tl, "approved", date(until, tl)));
      await tg(env, "editMessageCaption", { chat_id: chatId, message_id: cq.message.message_id, caption: `${caption}\n\n✅ Одобрено, Pro до ${date(until, "ru")}` });
    } else {
      await reg.update(target, { state: null });
      await send(env, target, t(tl, "rejected"));
      await tg(env, "editMessageCaption", { chat_id: chatId, message_id: cq.message.message_id, caption: `${caption}\n\n❌ Отклонено` });
    }
  }
}

// ---------- админ ----------

async function handleAdminCommand(env, msg, text) {
  const reg = registry(env);
  const userId = msg.from.id;
  const chatId = msg.chat.id;
  const [cmd0, ...args] = text.split(/\s+/);
  const cmd = cmd0.split("@")[0];
  const rest = text.slice(cmd0.length).trim();

  if (cmd === "/admin") {
    const { isAdmin, justClaimed } = await reg.claimAdmin(userId);
    if (!isAdmin) return send(env, chatId, t("ru", "access_denied"));
    const s = await reg.stats();
    const cfg = await reg.getConfig();
    return send(env, chatId,
      (justClaimed ? "👑 Теперь вы админ бота!\n\n" : "👑 Админ-панель\n\n") +
      `👥 Пользователей: ${s.users}\n⭐ Pro: ${s.pro}, пробный: ${s.trial}\n🌐 Языки: ${Object.entries(s.langs).map(([k, v]) => `${k} ${v}`).join(", ")}\n` +
      `📊 Сегодня: ${s.today_requests} вопросов от ${s.today_users} чел.\n\n` +
      `Цена: ${cfg.price_stars} ⭐ / ${cfg.price_rub} ₽ за ${cfg.pro_days} дн.\nБесплатно в день: ${cfg.free_daily}\n` +
      `Пробный Pro: ${cfg.trial_days} дн. · За друга: ${cfg.ref_days} дн.\n` +
      `Реквизиты: ${cfg.pay_details || "не заданы — оплата переводом скрыта"}\n\n` +
      "Команды:\n" +
      "/setpay текст — реквизиты для перевода\n" +
      "/setprice 150 100 — цена в звёздах и рублях\n" +
      "/setdays 30 — срок Pro\n/setfree 10 — бесплатных вопросов в день\n" +
      "/settrial 1 — пробный Pro новым (0 — выкл.)\n/setref 3 — дней Pro за друга\n" +
      "/givepro ID 30 — выдать Pro\n/takepro ID — забрать Pro\n" +
      "/addpromo КОД 7 100 — промокод на 7 дней, 100 активаций\n/delpromo КОД · /promos — список\n" +
      "/broadcast текст — рассылка всем");
  }

  const cfg = await reg.getConfig();
  if (cfg.admin_id !== userId) return send(env, chatId, t("ru", "access_denied"));
  const ok = (x) => send(env, chatId, "✅ " + x);
  const int = (v) => parseInt(v, 10);

  if (cmd === "/setpay") {
    await reg.setConfig({ pay_details: rest, pay_details_set: true });
    return ok(rest ? `Реквизиты сохранены:\n${rest}` : "Реквизиты удалены, оплата переводом скрыта.");
  }
  if (cmd === "/setprice" && int(args[0]) > 0 && int(args[1]) > 0) {
    await reg.setConfig({ price_stars: int(args[0]), price_rub: int(args[1]) });
    return ok(`Цена: ${int(args[0])} ⭐ / ${int(args[1])} ₽`);
  }
  if (cmd === "/setdays" && int(args[0]) > 0) { await reg.setConfig({ pro_days: int(args[0]) }); return ok(`Срок Pro: ${int(args[0])} дн.`); }
  if (cmd === "/setfree" && int(args[0]) >= 0) { await reg.setConfig({ free_daily: int(args[0]) }); return ok(`Бесплатных вопросов в день: ${int(args[0])}`); }
  if (cmd === "/settrial" && int(args[0]) >= 0) { await reg.setConfig({ trial_days: int(args[0]) }); return ok(`Пробный Pro: ${int(args[0])} дн.`); }
  if (cmd === "/setref" && int(args[0]) >= 0) { await reg.setConfig({ ref_days: int(args[0]) }); return ok(`За друга: ${int(args[0])} дн. Pro`); }
  if (cmd === "/givepro" && Number(args[0])) {
    const until = await reg.grantPro(Number(args[0]), int(args[1]) || cfg.pro_days);
    const tst = await reg.status(Number(args[0]));
    await send(env, Number(args[0]), t(langOf(tst), "promo_ok", date(until, langOf(tst))));
    return ok(`Pro выдан до ${date(until, "ru")}`);
  }
  if (cmd === "/takepro" && Number(args[0])) { await reg.revokePro(Number(args[0])); return ok("Pro отключён"); }
  if (cmd === "/addpromo" && args[0] && int(args[1]) > 0) {
    await reg.addPromo(args[0], int(args[1]), int(args[2]) || 1);
    return ok(`Промокод ${args[0].toUpperCase()}: ${int(args[1])} дн. Pro, активаций: ${int(args[2]) || 1}.\nПользователь вводит: /promo ${args[0].toUpperCase()}`);
  }
  if (cmd === "/delpromo" && args[0]) { await reg.delPromo(args[0]); return ok("Промокод удалён"); }
  if (cmd === "/promos") {
    const list = await reg.listPromos();
    return send(env, chatId, list.length ? "🎟 Промокоды:\n" + list.join("\n") : "Промокодов нет.");
  }
  if (cmd === "/broadcast" && rest) {
    const n = await reg.startBroadcast(rest, chatId);
    return ok(`Рассылка запущена на ${n} пользователей. Пришлю итог.`);
  }
  return send(env, chatId, "Не понял команду. Отправьте /admin, чтобы увидеть список.");
}

// ---------- сообщения ----------

const ADMIN_CMDS = /^\/(admin|setpay|setprice|setdays|setfree|settrial|setref|givepro|takepro|addpromo|delpromo|promos|broadcast)(@\w+)?\b/;

async function handleMessage(env, msg, origin) {
  const chatId = msg.chat.id;
  const from = msg.from;
  if (!from || msg.chat.type !== "private") return;
  const reg = registry(env);
  const text = (msg.text || "").trim();
  const st = await reg.status(from.id, from);
  const lang = langOf(st);

  if (msg.successful_payment) {
    const until = await reg.grantPro(from.id, st.pro_days);
    return send(env, chatId, t(lang, "paid", date(until, lang)), { reply_markup: mainKeyboard(lang) });
  }

  // /start [ref_ID]
  if (/^\/start\b/.test(text)) {
    const payload = text.split(/\s+/)[1] || "";
    if (st.is_new && payload.startsWith("ref_")) {
      const r = await reg.applyReferral(from.id, Number(payload.slice(4)));
      if (r) await send(env, r.refId, t(r.lang, "ref_bonus", date(r.until, r.lang)));
    }
    if (!st.lang) await reg.update(from.id, { lang });
    if (st.plan === "pro" && !st.trial) {
      await send(env, chatId, t(lang, "welcome_back", date(st.pro_until, lang)),
        { reply_markup: { inline_keyboard: [[{ text: t(lang, "btn_app"), web_app: { url: `${origin}/app` } }]] } });
    } else {
      await send(env, chatId, t(lang, "welcome", st), { reply_markup: welcomeKeyboard(lang, origin) });
      if (st.trial) await send(env, chatId, t(lang, "trial", date(st.pro_until, lang)));
    }
    return send(env, chatId, t(lang, "menu_hint"), { reply_markup: mainKeyboard(lang) });
  }

  if (ADMIN_CMDS.test(text)) return handleAdminCommand(env, msg, text);

  // Кнопки нижнего меню и команды
  const cmd = text.startsWith("/") ? text.slice(1).split(/[\s@]/)[0] : null;
  const action = menuAction(text) || { quiz: "quiz", check: "check", summary: "summary", exam: "exam", pro: "pro", buy: "pro",
    invite: "invite", ref: "invite", lang: "lang", language: "lang", help: "help", menu: "ask" }[cmd] || null;

  if (action) await reg.update(from.id, { state: null });
  switch (action) {
    case "ask": return send(env, chatId, t(lang, "ask_hint"));
    case "help": return send(env, chatId, t(lang, "help"));
    case "quiz": await reg.update(from.id, { state: "quiz_topic" }); return send(env, chatId, t(lang, "quiz_ask"));
    case "check": await reg.update(from.id, { state: "check" }); return send(env, chatId, t(lang, "check_ask"));
    case "summary": await reg.update(from.id, { state: "summary" }); return send(env, chatId, t(lang, "summary_ask"));
    case "exam": return send(env, chatId, t(lang, "exam_choose", st.exam ? EXAMS[st.exam]?.[lang] : ""), { reply_markup: examKeyboard(lang) });
    case "pro": return send(env, chatId, t(lang, "pro_text", st), { reply_markup: proKeyboard(lang, st) });
    case "invite": return send(env, chatId, t(lang, "invite", await refLink(env, from.id), st.refs));
    case "lang": return send(env, chatId, t(lang, "lang_choose"), { reply_markup: langKeyboard });
  }

  if (cmd === "status") {
    return send(env, chatId, st.plan === "pro" ? t(lang, "status_pro", date(st.pro_until, lang)) : t(lang, "status_free", st.left, st.free_daily));
  }
  if (cmd === "new" || cmd === "reset") {
    await chat(env, chatId).reset();
    await reg.update(from.id, { state: null });
    return send(env, chatId, t(lang, "new_chat"));
  }
  if (cmd === "promo") {
    const code = text.split(/\s+/)[1];
    if (!code) { await reg.update(from.id, { state: "promo" }); return send(env, chatId, t(lang, "promo_ask")); }
    return redeem(env, reg, chatId, from.id, lang, code);
  }

  // Состояния (ждём скриншот, промокод, тему теста, решение для проверки, материал для конспекта)
  if (st.state === "awaiting_receipt" && (msg.photo || msg.document)) {
    const cfg = await reg.getConfig();
    if (!cfg.admin_id) return send(env, chatId, t(lang, "no_admin"));
    const fileId = msg.photo ? msg.photo[msg.photo.length - 1].file_id : msg.document.file_id;
    const r = await notifyAdminReceipt(env, cfg, from, (caption, reply_markup) =>
      msg.photo
        ? tg(env, "sendPhoto", { chat_id: cfg.admin_id, photo: fileId, caption, reply_markup })
        : tg(env, "sendDocument", { chat_id: cfg.admin_id, document: fileId, caption, reply_markup }));
    if (!r.ok) return send(env, chatId, t(lang, "receipt_fail"));
    await reg.update(from.id, { state: "receipt_sent" });
    return send(env, chatId, t(lang, "receipt_ok"));
  }
  if (st.state === "promo" && text && !text.startsWith("/")) {
    await reg.update(from.id, { state: null });
    return redeem(env, reg, chatId, from.id, lang, text);
  }
  if (st.state === "quiz_topic" && (text || msg.voice)) {
    if (!text) return send(env, chatId, t(lang, "quiz_ask"));
    await reg.update(from.id, { state: null });
    return enqueueJob(env, chatId, from, lang, { type: "quiz", chatId, userId: from.id, topic: text.slice(0, 300), count: st.plan === "pro" ? 10 : 5 });
  }
  if ((st.state === "check" || st.state === "summary") && !text.startsWith("/")) {
    await reg.update(from.id, { state: null });
    return enqueueJob(env, chatId, from, lang, { type: "ask", msg, task: st.state });
  }

  if (text.startsWith("/")) return send(env, chatId, t(lang, "help"));

  // Обычный вопрос (текст, фото, PDF, голосовое)
  return enqueueJob(env, chatId, from, lang, { type: "ask", msg });
}

async function redeem(env, reg, chatId, userId, lang, code) {
  const r = await reg.redeemPromo(userId, code);
  if (r.ok) return send(env, chatId, t(lang, "promo_ok", date(r.until, lang)));
  return send(env, chatId, t(lang, r.reason === "used" ? "promo_used" : "promo_bad"));
}

async function handlePollAnswer(env, pa) {
  const userId = pa.user?.id;
  if (!userId) return;
  const r = await registry(env).quizAnswer(pa.poll_id, userId, pa.option_ids);
  if (r?.done) await send(env, r.chat, t(r.lang, "quiz_result", r.correct, r.total));
}

// ---------- мини-приложение ----------

async function hmac(key, data) {
  const k = await crypto.subtle.importKey("raw", typeof key === "string" ? new TextEncoder().encode(key) : key,
    { name: "HMAC", hash: "SHA-256" }, false, ["sign"]);
  return new Uint8Array(await crypto.subtle.sign("HMAC", k, new TextEncoder().encode(data)));
}

// https://core.telegram.org/bots/webapps#validating-data-received-via-the-mini-app
async function verifyInitData(env, initData) {
  const params = new URLSearchParams(initData || "");
  const hash = params.get("hash");
  if (!hash) return null;
  params.delete("hash");
  const dataCheck = [...params.entries()].sort(([a], [b]) => a.localeCompare(b)).map(([k, v]) => `${k}=${v}`).join("\n");
  const secret = await hmac("WebAppData", env.TELEGRAM_BOT_TOKEN);
  const calc = [...(await hmac(secret, dataCheck))].map((b) => b.toString(16).padStart(2, "0")).join("");
  if (calc !== hash) return null;
  if (Date.now() / 1000 - Number(params.get("auth_date")) > 24 * 3600) return null;
  try { return JSON.parse(params.get("user")); } catch { return null; }
}

async function api(request, env, path) {
  const body = await request.json().catch(() => ({}));
  const user = await verifyInitData(env, body.initData);
  if (!user) return Response.json({ error: "Откройте приложение из Telegram." }, { status: 401 });
  const reg = registry(env);
  const st = await reg.status(user.id, user);
  const lang = langOf(st);

  if (path === "/api/me") return Response.json({ ...st, lang, ref_link: await refLink(env, user.id) });

  if (path === "/api/settings") {
    const patch = {};
    if (LANGS.includes(body.lang)) patch.lang = body.lang;
    if (body.exam === null || EXAMS[body.exam]) patch.exam = body.exam;
    await reg.update(user.id, patch);
    return Response.json({ ok: true });
  }

  if (path === "/api/invoice") {
    const r = await tg(env, "createInvoiceLink", invoiceParams(st, user.id));
    return r.ok ? Response.json({ link: r.result }) : Response.json({ error: t(lang, "error") }, { status: 500 });
  }

  if (path === "/api/card") {
    const cfg = await reg.getConfig();
    if (!cfg.pay_details) return Response.json({ error: t(lang, "card_unavailable") }, { status: 400 });
    return Response.json({ details: cfg.pay_details, price_rub: cfg.price_rub });
  }

  if (path === "/api/receipt") {
    const cfg = await reg.getConfig();
    if (!cfg.admin_id) return Response.json({ error: t(lang, "no_admin") }, { status: 400 });
    if (typeof body.image !== "string" || !body.image.startsWith("data:image/") || body.image.length > 12e6) {
      return Response.json({ error: t(lang, "receipt_fail") }, { status: 400 });
    }
    const r = await notifyAdminReceipt(env, cfg, user, (caption, markup) => sendPhotoDataUrl(env, cfg.admin_id, body.image, caption, markup));
    if (!r.ok) return Response.json({ error: t(lang, "receipt_fail") }, { status: 500 });
    await reg.update(user.id, { state: "receipt_sent" });
    return Response.json({ ok: true });
  }

  if (path === "/api/promo") {
    const r = await reg.redeemPromo(user.id, String(body.code || ""));
    return r.ok ? Response.json({ ok: true, text: t(lang, "promo_ok", date(r.until, lang)) })
      : Response.json({ error: t(lang, r.reason === "used" ? "promo_used" : "promo_bad") }, { status: 400 });
  }

  if (path === "/api/quiz") {
    const topic = String(body.topic || "").trim().slice(0, 300);
    if (!topic) return Response.json({ error: t(lang, "quiz_fail") }, { status: 400 });
    const c = await reg.consume(user.id, user);
    if (!c.ok) return Response.json({ error: "limit" }, { status: 402 });
    try {
      const quiz = await makeQuiz(env, { plan: c.plan, lang, exam: c.exam }, topic, c.plan === "pro" ? 10 : 5);
      return quiz.length ? Response.json({ quiz, plan: c.plan, left: c.left }) : Response.json({ error: t(lang, "quiz_fail") }, { status: 500 });
    } catch (e) {
      console.error("miniapp quiz error", e?.stack || e);
      return Response.json({ error: t(lang, isLimitError(e) ? "ai_busy" : "quiz_fail") }, { status: 503 });
    }
  }

  if (path === "/api/solve") {
    const history = (Array.isArray(body.messages) ? body.messages : []).slice(-20);
    if (!history.length || history[history.length - 1].role !== "user") return Response.json({ error: t(lang, "error") }, { status: 400 });
    const task = ["simpler", "similar", "check", "summary"].includes(body.task) ? body.task : null;
    const c = await reg.consume(user.id, user);
    if (!c.ok) return Response.json({ error: "limit" }, { status: 402 });
    const messages = history.map((m, i) => {
      const text = String(m.text || "").slice(0, 20000);
      const role = m.role === "assistant" ? "assistant" : "user";
      const img = i === history.length - 1 && typeof body.image === "string" && body.image.startsWith("data:image/") && body.image.length < 12e6;
      return img ? { role, content: [{ type: "text", text }, { type: "image_url", image_url: { url: body.image } }] } : { role, content: text };
    });
    try {
      const full = await solve(env, { plan: c.plan, lang, exam: c.exam, task }, messages);
      const { text, svgs } = extractSvgs(full);
      return Response.json({ answer: text, full, svgs: svgs.map(sanitize), plan: c.plan, left: c.left });
    } catch (e) {
      console.error("miniapp AI error", e?.stack || e);
      return Response.json({ error: t(lang, isLimitError(e) ? "ai_busy" : "error") }, { status: 503 });
    }
  }

  return Response.json({ error: "not found" }, { status: 404 });
}

// ---------- webhook ----------

async function webhookSecret(env) {
  const hash = await crypto.subtle.digest("SHA-256", new TextEncoder().encode("webhook:" + env.TELEGRAM_BOT_TOKEN));
  return [...new Uint8Array(hash)].map((b) => b.toString(16).padStart(2, "0")).join("").slice(0, 48);
}

const COMMANDS = {
  ru: [["start", "Главное меню"], ["quiz", "🧠 Тренажёр"], ["check", "✅ Проверить ДЗ"], ["summary", "📝 Конспект по фото"], ["exam", "🎓 Экзамены"],
    ["pro", "⭐ Pro"], ["promo", "🎟 Промокод"], ["invite", "🎁 Пригласить друга"], ["lang", "🌐 Язык"], ["new", "Новый вопрос"], ["status", "Мой тариф"], ["help", "Помощь"]],
  uk: [["start", "Головне меню"], ["quiz", "🧠 Тренажер"], ["check", "✅ Перевірити ДЗ"], ["summary", "📝 Конспект з фото"], ["exam", "🎓 Іспити"],
    ["pro", "⭐ Pro"], ["promo", "🎟 Промокод"], ["invite", "🎁 Запросити друга"], ["lang", "🌐 Мова"], ["new", "Нове питання"], ["status", "Мій тариф"], ["help", "Допомога"]],
  en: [["start", "Main menu"], ["quiz", "🧠 Practice"], ["check", "✅ Check homework"], ["summary", "📝 Notes from photo"], ["exam", "🎓 Exams"],
    ["pro", "⭐ Pro"], ["promo", "🎟 Promo code"], ["invite", "🎁 Invite a friend"], ["lang", "🌐 Language"], ["new", "New question"], ["status", "My plan"], ["help", "Help"]],
};

async function setup(env, origin) {
  const webhook = await tg(env, "setWebhook", {
    url: `${origin}/webhook`,
    secret_token: await webhookSecret(env),
    allowed_updates: ["message", "callback_query", "pre_checkout_query", "poll_answer"],
  });
  for (const [l, list] of Object.entries(COMMANDS)) {
    const commands = list.map(([command, description]) => ({ command, description }));
    await tg(env, "setMyCommands", { commands, ...(l === "ru" ? {} : { language_code: l }) });
  }
  await tg(env, "setChatMenuButton", { menu_button: { type: "web_app", text: "📱 App", web_app: { url: `${origin}/app` } } });
  return webhook;
}

export default {
  async fetch(request, env) {
    const url = new URL(request.url);
    if (!env.TELEGRAM_BOT_TOKEN) return new Response("Добавьте секрет TELEGRAM_BOT_TOKEN.", { status: 500 });

    if (url.pathname === "/setup") return Response.json(await setup(env, url.origin));

    if (url.pathname === "/app") {
      return new Response(APP_HTML, { headers: { "content-type": "text/html; charset=utf-8", "cache-control": "no-cache" } });
    }

    if (url.pathname.startsWith("/api/") && request.method === "POST") {
      try {
        return await api(request, env, url.pathname);
      } catch (e) {
        console.error("api error", e?.stack || e);
        return Response.json({ error: "Server error" }, { status: 500 });
      }
    }

    if (url.pathname === "/webhook" && request.method === "POST") {
      if (request.headers.get("X-Telegram-Bot-Api-Secret-Token") !== (await webhookSecret(env))) {
        return new Response("forbidden", { status: 403 });
      }
      const update = await request.json();
      try {
        if (update.pre_checkout_query) {
          await tg(env, "answerPreCheckoutQuery", { pre_checkout_query_id: update.pre_checkout_query.id, ok: true });
        } else if (update.callback_query) {
          await handleCallback(env, update.callback_query);
        } else if (update.poll_answer) {
          await handlePollAnswer(env, update.poll_answer);
        } else if (update.message) {
          await handleMessage(env, update.message, url.origin);
        }
      } catch (e) {
        console.error("update failed", e?.stack || e);
      }
      return new Response("ok");
    }

    return new Response("Бот работает.");
  },
};
