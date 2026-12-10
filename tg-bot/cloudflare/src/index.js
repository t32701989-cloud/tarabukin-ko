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
import { solve, makeQuiz, quizCount, makeMock, makeCards, makePlan, isLimitError } from "./ai.js";
import { extractSvgs, sanitize } from "./svg.js";
import { expandPlots } from "./plot.js";
import { t, date, detectLang, menuAction, mainKeyboard, EXAMS, LANGS } from "./i18n.js";
import { answerPdf, planList } from "./chat.js";
import { sendBytes } from "./telegram.js";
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
  [{ text: t(lang, "promo_btn"), callback_data: "promo" }, { text: t(lang, "gift_btn"), callback_data: "gift" }],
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

function invoiceParams(st, userId, gift = false) {
  return {
    title: gift ? `🎁 Pro gift — ${st.pro_days} days` : `Pro — ${st.pro_days} days`,
    description: gift ? "Подарок: Pro для друга. После оплаты придёт ссылка-подарок / Gift link for a friend."
      : "Pro: без лимита, самый умный ИИ, подробные объяснения / unlimited, smartest AI.",
    payload: `${gift ? "gift" : "pro"}:${userId}`,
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
// В режиме «по шагам» обычные вопросы получают задание tutor.
async function enqueueJob(env, chatId, from, lang, job, { group = false } = {}) {
  const reg = registry(env);
  const c = await reg.consume(from.id, from);
  if (!c.ok) {
    const st = await reg.status(from.id);
    if (group) await send(env, chatId, t(lang, "group_limit", st.free_daily));
    else await send(env, chatId, t(lang, "limit", st.free_daily), { reply_markup: { inline_keyboard: [[{ text: t(lang, "btn_buy"), callback_data: "buy" }]] } });
    return false;
  }
  const task = job.task ?? (c.tutor && job.type === "ask" && !group ? "tutor" : null);
  const ctx = { plan: c.plan, lang, exam: c.exam, task, group };
  await chat(env, chatId).enqueue({ ...job, ctx });
  if (c.milestone) await send(env, chatId, t(lang, "streak_up", c.milestone));
  if (c.plan === "free" && c.left === 2 && !group) await send(env, chatId, t(lang, "left2"));
  return true;
}

// Задание без списания лимита (PDF, озвучка, повтор ошибок, график).
async function enqueueFree(env, chatId, st, job, group = false) {
  await chat(env, chatId).enqueue({ ...job, ctx: { plan: st.plan, lang: langOf(st), exam: st.exam, task: null, group } });
}

async function showProfile(env, chatId, userId, lang) {
  const p = await registry(env).profile(userId);
  return send(env, chatId, t(lang, "profile", p) + t(lang, "points_rules"), { parse_mode: "HTML" });
}

async function showPlan(env, chatId, userId, lang) {
  const reg = registry(env);
  const u = await reg.getUser(userId);
  if (!u.plan) {
    await reg.update(userId, { state: "plan_input" });
    return send(env, chatId, t(lang, "plan_ask"));
  }
  return send(env, chatId, t(lang, "plan_text", u.plan, planList({ ...u.plan, days: u.plan.days.filter((x) => x.d >= new Date().toISOString().slice(0, 10)) }, lang)), {
    parse_mode: "HTML",
    reply_markup: { inline_keyboard: [[{ text: t(lang, "btn_plan_quiz"), callback_data: "plan:quiz" }, { text: t(lang, "btn_plan_explain"), callback_data: "plan:explain" }],
      [{ text: t(lang, "btn_plan_delete"), callback_data: "plan:delete" }]] },
  });
}

// Тема дня из плана: тест, объяснение, пробник или повтор.
async function planAction(env, chatId, from, st, kind, origin) {
  const lang = langOf(st);
  const item = await registry(env).planToday(from.id);
  if (!item) return send(env, chatId, t(lang, "plan_nothing"));
  if (item.topic === "🔁 review") return enqueueFree(env, chatId, st, { type: "review", chatId, userId: from.id });
  if (item.topic === "🎯 mock") return mockButton(env, chatId, st, origin);
  const u = await registry(env).getUser(from.id);
  const topic = `${u.plan?.subject ? u.plan.subject + ": " : ""}${item.topic}`;
  if (kind === "quiz") return enqueueJob(env, chatId, from, lang, { type: "quiz", chatId, userId: from.id, topic, count: st.plan === "pro" ? 10 : 5 });
  return enqueueJob(env, chatId, from, lang, { type: "ask", msg: { chat: { id: chatId }, from, text: t(lang, "plan_explain_q", topic) } });
}

function mockButton(env, chatId, st, origin) {
  const lang = langOf(st);
  return send(env, chatId, t(lang, "mock_text", st.exam ? EXAMS[st.exam]?.[lang] : ""),
    { reply_markup: { inline_keyboard: [[{ text: t(lang, "btn_mock"), web_app: { url: `${origin}/app#mock` } }]] } });
}

async function sendGift(env, chatId, userId, lang) {
  const g = await registry(env).createGift(userId);
  const link = `https://t.me/${await getBotUsername(env)}?start=gift_${g.code}`;
  const share = `https://t.me/share/url?url=${encodeURIComponent(link)}&text=${encodeURIComponent(t(lang, "gift_share_text"))}`;
  return send(env, chatId, t(lang, "gift_ready", link, g.code, g.days), { parse_mode: "HTML", reply_markup: { inline_keyboard: [[{ text: t(lang, "gift_share"), url: share }]] } });
}

async function redeem(env, reg, chatId, userId, lang, code, from) {
  const r = await reg.redeemPromo(userId, code);
  if (!r.ok) return send(env, chatId, t(lang, r.reason === "used" ? "promo_used" : "promo_bad"));
  if (r.gift_from) {
    await send(env, chatId, t(lang, "gift_got", date(r.until, lang)));
    const gst = await reg.status(r.gift_from);
    const name = [from?.first_name, from?.last_name].filter(Boolean).join(" ") || "🙂";
    return send(env, r.gift_from, t(langOf(gst), "gift_used", name));
  }
  return send(env, chatId, t(lang, "promo_ok", date(r.until, lang)));
}

// ---------- предметы и «Мои тесты» ----------

// Кнопки предметов по 2 в ряд (без «Любой»), prefix — тип callback.
function subjectRows(lang, prefix) {
  const rows = [];
  t(lang, "subjects").forEach((name, i) => {
    if (i === 0) return;
    const b = { text: name, callback_data: `${prefix}:${i}` };
    if (!rows.length || rows[rows.length - 1].length >= 3) rows.push([b]); else rows[rows.length - 1].push(b);
  });
  return rows;
}

async function showSubjects(env, chatId, lang) {
  const cur = await chat(env, chatId).getSubject();
  const list = t(lang, "subjects");
  const rows = [];
  list.forEach((name, i) => {
    const on = i === 0 ? !cur : cur === name;
    const b = { text: (on ? "✅ " : "") + name, callback_data: `subj:${i}` };
    if (!rows.length || rows[rows.length - 1].length >= 2) rows.push([b]); else rows[rows.length - 1].push(b);
  });
  return send(env, chatId, t(lang, "subj_pick", cur || t(lang, "subj_any")), { parse_mode: "HTML", reply_markup: { inline_keyboard: rows } });
}

async function showMyTests(env, chatId, userId, lang) {
  const list = await registry(env).listTests(userId);
  if (!list.length) return send(env, chatId, t(lang, "mytests_none"), { parse_mode: "HTML" });
  const rows = list.map((x) => [{ text: `▶️ ${x.topic.slice(0, 48)} (${x.n})`, callback_data: `mt:${x.id}` }]);
  rows.push([{ text: t(lang, "btn_mt_del"), callback_data: "mtdel" }]);
  return send(env, chatId, t(lang, "mytests_list"), { parse_mode: "HTML", reply_markup: { inline_keyboard: rows } });
}

// «Сделай тест по …», «тест на тему …» — сразу составляем тест.
const QUIZ_RE = /^(?:сделай|составь|создай|дай|зроби|склади|створи|дай|make|create|give me)?\s*(?:мне\s+|мені\s+|me\s+)?(?:тест|тести|тесты|test|quiz)\s+(?:по|на тему|на|з|із|про|on|about)\s+(.{3,})/i;

// ---------- кнопки (callback) ----------

async function handleCallback(env, cq) {
  const userId = cq.from.id;
  const chatId = cq.message?.chat?.id;
  const reg = registry(env);
  const data = cq.data || "";
  await tg(env, "answerCallbackQuery", { callback_query_id: cq.id });
  const st = await reg.status(userId, cq.from);
  const lang = langOf(st);
  const group = cq.message?.chat?.type !== "private";
  const origin = env.__origin;

  if (data === "act:pdf" || data === "act:tts") {
    if (data === "act:tts" && lang !== "en") return send(env, chatId, t(lang, "tts_only_en"));
    return enqueueFree(env, chatId, st, { type: "action", chatId, action: data.slice(4) }, group);
  }
  if (data.startsWith("subj:")) {
    const i = +data.slice(5);
    const name = i > 0 ? t(lang, "subjects")[i] : null;
    const n = await chat(env, chatId).setSubject(name || null);
    return send(env, chatId, t(lang, "subj_set", name || t(lang, "subj_any"), n), { parse_mode: "HTML" });
  }
  if (data.startsWith("mt:")) return enqueueFree(env, chatId, st, { type: "quiz", chatId, userId, testId: data.slice(3) }, group);
  if (data.startsWith("qs:")) {
    const name = t(lang, "subjects")[+data.slice(3)];
    if (!name) return;
    await reg.update(userId, { state: "quiz_topic", quiz_subj: name });
    return send(env, chatId, t(lang, "quiz_subj_set", name), { parse_mode: "HTML", reply_markup: { inline_keyboard: [[{ text: t(lang, "btn_any_topic"), callback_data: "qsany" }]] } });
  }
  if (data === "qsany") {
    if (!st.quiz_subj) return;
    await reg.update(userId, { state: null, quiz_subj: null });
    const topic = `${st.quiz_subj}: разные основные темы школьной программы`;
    return enqueueJob(env, chatId, cq.from, lang, { type: "quiz", chatId, userId, topic, count: quizCount(topic, st.plan) }, { group });
  }
  if (data === "mtlist") return showMyTests(env, chatId, userId, lang);
  if (data === "mtdel") { await reg.deleteTests(userId); return send(env, chatId, t(lang, "mytests_cleared")); }
  if (data === "act:cards") return enqueueJob(env, chatId, cq.from, lang, { type: "action", chatId, action: "cards" }, { group });
  if (data === "review") return enqueueFree(env, chatId, st, { type: "review", chatId, userId });
  if (data === "plan:quiz" || data === "plan:explain") return planAction(env, chatId, cq.from, st, data.slice(5), origin);
  if (data === "plan:delete") { await reg.setPlan(userId, null); return send(env, chatId, t(lang, "plan_deleted")); }
  if (data === "gift") {
    await send(env, chatId, t(lang, "gift_text", st));
    return tg(env, "sendInvoice", { chat_id: chatId, ...invoiceParams(st, userId, true) });
  }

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
    return enqueueJob(env, chatId, cq.from, lang, { type: "action", chatId, action: data.slice(4) }, { group });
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
  if (!from) return;
  if (msg.chat.type === "group" || msg.chat.type === "supergroup") return handleGroup(env, msg);
  if (msg.chat.type !== "private") return;
  const reg = registry(env);
  const text = (msg.text || "").trim();
  const st = await reg.status(from.id, from);
  const lang = langOf(st);

  if (msg.successful_payment) {
    if (String(msg.successful_payment.invoice_payload || "").startsWith("gift:")) return sendGift(env, chatId, from.id, lang);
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
    if (payload.startsWith("gift_")) await redeem(env, reg, chatId, from.id, lang, payload.slice(5), from);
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
    invite: "invite", ref: "invite", lang: "lang", language: "lang", help: "help", menu: "ask", me: "progress", profile: "progress",
    progress: "progress", plan: "plan", top: "top", review: "review", mock: "mock", essay: "essay", cards: "cards", steps: "steps",
    tutor: "steps", gift: "gift", remind: "remind", plot: "plot", subject: "subject", subjects: "subject", mytests: "mytests", tests: "mytests" }[cmd] || null;
  const arg = cmd ? text.replace(/^\/\S+\s*/, "").trim() : "";

  if (action) await reg.update(from.id, { state: null });
  switch (action) {
    case "ask": return send(env, chatId, t(lang, "ask_hint"));
    case "help": return send(env, chatId, t(lang, "help"));
    case "quiz":
      if (arg) return enqueueJob(env, chatId, from, lang, { type: "quiz", chatId, userId: from.id, topic: arg.slice(0, 300), count: quizCount(arg, st.plan) });
      await reg.update(from.id, { state: "quiz_topic", quiz_subj: null });
      return send(env, chatId, t(lang, "quiz_pick"), { parse_mode: "HTML", reply_markup: { inline_keyboard: [...subjectRows(lang, "qs"), [{ text: t(lang, "btn_mytests"), callback_data: "mtlist" }]] } });
    case "subject": return showSubjects(env, chatId, lang);
    case "mytests": return showMyTests(env, chatId, from.id, lang);
    case "check": await reg.update(from.id, { state: "check" }); return send(env, chatId, t(lang, "check_ask"));
    case "summary": await reg.update(from.id, { state: "summary" }); return send(env, chatId, t(lang, "summary_ask"));
    case "exam": return send(env, chatId, t(lang, "exam_choose", st.exam ? EXAMS[st.exam]?.[lang] : ""), { reply_markup: examKeyboard(lang) });
    case "pro": return send(env, chatId, t(lang, "pro_text", st), { reply_markup: proKeyboard(lang, st) });
    case "invite": return send(env, chatId, t(lang, "invite", await refLink(env, from.id), st.refs));
    case "lang": return send(env, chatId, t(lang, "lang_choose"), { reply_markup: langKeyboard });
    case "progress": return showProfile(env, chatId, from.id, lang);
    case "top": return send(env, chatId, t(lang, "top", await reg.leaderboard(from.id)), { parse_mode: "HTML" });
    case "plan": return showPlan(env, chatId, from.id, lang);
    case "review": return enqueueFree(env, chatId, st, { type: "review", chatId, userId: from.id });
    case "mock": return mockButton(env, chatId, st, origin);
    case "essay": await reg.update(from.id, { state: "essay" }); return send(env, chatId, t(lang, "essay_ask"));
    case "cards":
      if (arg) return enqueueJob(env, chatId, from, lang, { type: "cards", chatId, text: arg });
      await reg.update(from.id, { state: "cards_topic" }); return send(env, chatId, t(lang, "cards_ask"));
    case "steps": await reg.update(from.id, { tutor: !st.tutor }); return send(env, chatId, t(lang, st.tutor ? "tutor_off" : "tutor_on"));
    case "gift": return send(env, chatId, t(lang, "gift_text", st), { reply_markup: { inline_keyboard: [[{ text: t(lang, "gift_btn"), callback_data: "gift" }]] } });
    case "remind": await reg.update(from.id, { muted: !st.muted }); return send(env, chatId, t(lang, st.muted ? "remind_on" : "remind_off"));
    case "plot": return arg ? enqueueFree(env, chatId, st, { type: "plot", chatId, text: arg }) : send(env, chatId, t(lang, "plot_help"));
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
    return redeem(env, reg, chatId, from.id, lang, code, from);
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
    return redeem(env, reg, chatId, from.id, lang, text, from);
  }
  if (st.state === "plan_input" && text && !text.startsWith("/")) {
    await reg.update(from.id, { state: null });
    return enqueueJob(env, chatId, from, lang, { type: "plan", chatId, userId: from.id, text: text.slice(0, 2000) });
  }
  if (st.state === "cards_topic" && text && !text.startsWith("/")) {
    await reg.update(from.id, { state: null });
    return enqueueJob(env, chatId, from, lang, { type: "cards", chatId, text: text.slice(0, 2000) });
  }
  if (st.state === "quiz_topic" && (text || msg.voice)) {
    if (!text) return send(env, chatId, t(lang, "quiz_ask"));
    await reg.update(from.id, { state: null, quiz_subj: null });
    const topic = (st.quiz_subj && !text.toLowerCase().includes(st.quiz_subj.toLowerCase()) ? `${st.quiz_subj}: ` : "") + text.slice(0, 300);
    return enqueueJob(env, chatId, from, lang, { type: "quiz", chatId, userId: from.id, topic, count: quizCount(text, st.plan) });
  }
  const qm = !text.startsWith("/") && !msg.photo && text.length < 300 && text.match(QUIZ_RE);
  if (qm) return enqueueJob(env, chatId, from, lang, { type: "quiz", chatId, userId: from.id, topic: qm[1].slice(0, 300), count: quizCount(qm[1], st.plan) });
  if ((st.state === "check" || st.state === "summary" || st.state === "essay") && !text.startsWith("/")) {
    await reg.update(from.id, { state: null });
    return enqueueJob(env, chatId, from, lang, { type: "ask", msg, task: st.state });
  }

  if (cmd === "solve" && arg) return enqueueJob(env, chatId, from, lang, { type: "ask", msg: { ...msg, text: arg } });
  if (text.startsWith("/")) return send(env, chatId, t(lang, "help"));

  // Обычный вопрос (текст, фото, PDF, голосовое)
  return enqueueJob(env, chatId, from, lang, { type: "ask", msg });
}

async function handlePollAnswer(env, pa) {
  const userId = pa.user?.id;
  if (!userId) return;
  const r = await registry(env).quizAnswer(pa.poll_id, userId, pa.option_ids);
  if (!r) return;
  if (r.milestone) await send(env, r.chat, t(r.lang, "streak_up", r.milestone));
  if (r.done) {
    const extra = t(r.lang, "quiz_points", r.points) + (r.correct < r.total && r.mistakes ? t(r.lang, "quiz_mistakes", r.mistakes) : "");
    await send(env, r.chat, t(r.lang, "quiz_result", r.correct, r.total) + extra);
  }
}

// ---------- группы ----------
// Бот отвечает, только когда к нему обращаются: /solve (в ответ на фото/текст задания), упоминание или ответ на его сообщение.
async function handleGroup(env, msg) {
  const me = (await getBotUsername(env)).toLowerCase();
  const chatId = msg.chat.id, from = msg.from;
  const reg = registry(env);
  if (msg.new_chat_members?.some((u) => u.username?.toLowerCase() === me)) {
    return send(env, chatId, t(detectLang(from.language_code), "group_hi"));
  }
  const text = (msg.text || msg.caption || "").trim();
  const cmd = text.match(/^\/(\w+)(?:@(\w+))?/);
  if (cmd && cmd[2] && cmd[2].toLowerCase() !== me) return; // команда другому боту
  const reply = msg.reply_to_message;
  const replyToBot = reply?.from?.username?.toLowerCase() === me;
  const mention = text.toLowerCase().includes("@" + me);
  const isSolve = cmd && ["solve", "s", "reshi", "help", "start"].includes(cmd[1].toLowerCase());
  if (!isSolve && !mention && !replyToBot) return;
  const st = await reg.status(from.id, from);
  const lang = langOf(st);
  if (cmd && ["help", "start"].includes(cmd[1].toLowerCase())) return send(env, chatId, t(lang, "group_hi"));

  let body = text.replace(/^\/\w+(@\w+)?/, "").replace(new RegExp("@" + me, "ig"), "").trim();
  const other = reply && !replyToBot ? reply : null; // задание в сообщении, на которое ответили
  const synthetic = { chat: msg.chat, from, message_id: msg.message_id };
  const media = ["photo", "document", "voice", "audio", "video_note"].find((k) => msg[k]) ? msg : other;
  if (media) for (const k of ["photo", "document", "voice", "audio", "video_note"]) if (media[k]) { synthetic[k] = media[k]; break; }
  const context = other && (other.text || other.caption) ? (other.text || other.caption) : "";
  body = [context, body].filter(Boolean).join("\n\n");
  if (synthetic.photo || synthetic.document) synthetic.caption = body;
  else if (!synthetic.voice && !synthetic.audio && !synthetic.video_note) synthetic.text = body;
  if (!body && !synthetic.photo && !synthetic.document && !synthetic.voice && !synthetic.audio && !synthetic.video_note) return send(env, chatId, t(lang, "group_empty"));
  return enqueueJob(env, chatId, from, lang, { type: "ask", msg: synthetic }, { group: true });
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

  if (path === "/api/profile") {
    const [profile, board] = await Promise.all([reg.profile(user.id), reg.leaderboard(user.id)]);
    return Response.json({ profile, board });
  }

  if (path === "/api/quizresult") {
    const r = await reg.recordQuiz(user.id, {
      correct: body.correct, total: body.total, mock: Boolean(body.mock),
      wrong: Array.isArray(body.wrong) ? body.wrong : [], review_ok: body.review_ok || [], review_bad: body.review_bad || [],
    });
    if (r.milestone) await send(env, user.id, t(lang, "streak_up", r.milestone));
    return Response.json(r);
  }

  if (path === "/api/review") return Response.json(await reg.getReview(user.id, 15));

  if (path === "/api/pdf") {
    const answer = String(body.text || "").slice(0, 40000);
    if (!answer) return Response.json({ error: t(lang, "nothing_yet") }, { status: 400 });
    try {
      const pdf = await answerPdf(answer, String(body.question || ""), lang);
      const r = await sendBytes(env, "sendDocument", "document", user.id, pdf, "konspekt.pdf", "application/pdf", t(lang, "pdf_caption"));
      return r.ok ? Response.json({ ok: true, text: t(lang, "pdf_sent") }) : Response.json({ error: t(lang, "pdf_fail") }, { status: 500 });
    } catch (e) {
      console.error("miniapp pdf", e?.stack || e);
      return Response.json({ error: t(lang, "pdf_fail") }, { status: 500 });
    }
  }

  if (path === "/api/plan") {
    if (body.delete) { await reg.setPlan(user.id, null); return Response.json({ ok: true }); }
    if (body.text) {
      const c = await reg.consume(user.id, user);
      if (!c.ok) return Response.json({ error: "limit" }, { status: 402 });
      try {
        const p = await makePlan(env, { plan: c.plan, lang, exam: c.exam }, String(body.text).slice(0, 2000));
        if (!p) return Response.json({ error: t(lang, "plan_fail") }, { status: 400 });
        await reg.setPlan(user.id, p);
      } catch (e) {
        console.error("miniapp plan", e?.message);
        return Response.json({ error: t(lang, isLimitError(e) ? "ai_busy" : "plan_fail") }, { status: 503 });
      }
    }
    const u = await reg.getUser(user.id);
    return Response.json({ plan: u.plan || null });
  }

  if (path === "/api/cards" || path === "/api/mock") {
    const topic = String(body.topic || "").trim().slice(0, 8000);
    if (!topic) return Response.json({ error: t(lang, "error") }, { status: 400 });
    const c = await reg.consume(user.id, user);
    if (!c.ok) return Response.json({ error: "limit" }, { status: 402 });
    const ctx = { plan: c.plan, lang, exam: c.exam };
    try {
      if (path === "/api/cards") {
        const cards = await makeCards(env, ctx, topic, c.plan === "pro" ? 15 : 8);
        return cards.length ? Response.json({ cards, plan: c.plan, left: c.left }) : Response.json({ error: t(lang, "cards_fail") }, { status: 500 });
      }
      const quiz = await makeMock(env, ctx, topic);
      return quiz.length ? Response.json({ quiz, exam: c.exam, plan: c.plan, left: c.left }) : Response.json({ error: t(lang, "quiz_fail") }, { status: 500 });
    } catch (e) {
      console.error("miniapp gen", path, e?.message);
      return Response.json({ error: t(lang, isLimitError(e) ? "ai_busy" : "error") }, { status: 503 });
    }
  }

  if (path === "/api/settings") {
    const patch = {};
    if (LANGS.includes(body.lang)) patch.lang = body.lang;
    if (body.exam === null || EXAMS[body.exam]) patch.exam = body.exam;
    if (typeof body.tutor === "boolean") patch.tutor = body.tutor;
    await reg.update(user.id, patch);
    return Response.json({ ok: true });
  }

  if (path === "/api/invoice") {
    const r = await tg(env, "createInvoiceLink", invoiceParams(st, user.id, Boolean(body.gift)));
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

  if (path === "/api/mytests") {
    if (body.delete) await reg.deleteTests(user.id, body.delete === "all" ? null : String(body.delete));
    if (body.id) {
      const test = await reg.getTest(user.id, String(body.id));
      return test ? Response.json({ test }) : Response.json({ error: "not found" }, { status: 404 });
    }
    return Response.json({ tests: await reg.listTests(user.id) });
  }
  if (path === "/api/quiz") {
    const topic = String(body.topic || "").trim().slice(0, 300);
    if (!topic) return Response.json({ error: t(lang, "quiz_fail") }, { status: 400 });
    const c = await reg.consume(user.id, user);
    if (!c.ok) return Response.json({ error: "limit" }, { status: 402 });
    try {
      const quiz = await makeQuiz(env, { plan: c.plan, lang, exam: c.exam }, topic, quizCount(topic, c.plan));
      const testId = quiz.length ? await reg.saveTest(user.id, topic, quiz) : null;
      return quiz.length ? Response.json({ quiz, testId, plan: c.plan, left: c.left }) : Response.json({ error: t(lang, "quiz_fail") }, { status: 500 });
    } catch (e) {
      console.error("miniapp quiz error", e?.stack || e);
      return Response.json({ error: t(lang, isLimitError(e) ? "ai_busy" : "quiz_fail") }, { status: 503 });
    }
  }

  if (path === "/api/solve") {
    const history = (Array.isArray(body.messages) ? body.messages : []).slice(-20);
    if (!history.length || history[history.length - 1].role !== "user") return Response.json({ error: t(lang, "error") }, { status: 400 });
    const task = ["simpler", "similar", "check", "summary", "tutor", "essay"].includes(body.task) ? body.task : null;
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
      const { text, svgs } = extractSvgs(expandPlots(full, lang));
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
  ru: [["start", "Главное меню"], ["subject", "📚 Выбрать предмет (свой чат)"], ["quiz", "🧠 Тест на любую тему"], ["mytests", "🗂 Мои тесты"], ["review", "🔁 Повторить ошибки"], ["mock", "🎯 Пробный вариант"], ["plan", "📅 План подготовки"],
    ["steps", "🪜 Режим «по шагам»"], ["check", "✅ Проверить ДЗ"], ["essay", "✍️ Проверить сочинение"], ["summary", "📝 Конспект по фото"],
    ["cards", "🃏 Карточки"], ["plot", "📈 График по формуле"], ["me", "🏆 Мой прогресс"], ["top", "🥇 Рейтинг недели"], ["exam", "🎓 Экзамены"],
    ["pro", "⭐ Pro"], ["gift", "🎁 Подарить Pro"], ["promo", "🎟 Промокод"], ["invite", "🤝 Пригласить друга"], ["lang", "🌐 Язык"],
    ["remind", "🔔 Напоминания"], ["new", "Новый вопрос"], ["status", "Мой тариф"], ["help", "Помощь"]],
  uk: [["start", "Головне меню"], ["subject", "📚 Обрати предмет (свій чат)"], ["quiz", "🧠 Тест на будь-яку тему"], ["mytests", "🗂 Мої тести"], ["review", "🔁 Повторити помилки"], ["mock", "🎯 Пробний варіант"], ["plan", "📅 План підготовки"],
    ["steps", "🪜 Режим «по кроках»"], ["check", "✅ Перевірити ДЗ"], ["essay", "✍️ Перевірити твір"], ["summary", "📝 Конспект з фото"],
    ["cards", "🃏 Картки"], ["plot", "📈 Графік за формулою"], ["me", "🏆 Мій прогрес"], ["top", "🥇 Рейтинг тижня"], ["exam", "🎓 Іспити"],
    ["pro", "⭐ Pro"], ["gift", "🎁 Подарувати Pro"], ["promo", "🎟 Промокод"], ["invite", "🤝 Запросити друга"], ["lang", "🌐 Мова"],
    ["remind", "🔔 Нагадування"], ["new", "Нове питання"], ["status", "Мій тариф"], ["help", "Допомога"]],
  en: [["start", "Main menu"], ["subject", "📚 Pick a subject (own chat)"], ["quiz", "🧠 Test on any topic"], ["mytests", "🗂 My tests"], ["review", "🔁 Review mistakes"], ["mock", "🎯 Mock exam"], ["plan", "📅 Study plan"],
    ["steps", "🪜 Step-by-step mode"], ["check", "✅ Check homework"], ["essay", "✍️ Check an essay"], ["summary", "📝 Notes from photo"],
    ["cards", "🃏 Flashcards"], ["plot", "📈 Plot a function"], ["me", "🏆 My progress"], ["top", "🥇 Weekly leaderboard"], ["exam", "🎓 Exams"],
    ["pro", "⭐ Pro"], ["gift", "🎁 Gift Pro"], ["promo", "🎟 Promo code"], ["invite", "🤝 Invite a friend"], ["lang", "🌐 Language"],
    ["remind", "🔔 Reminders"], ["new", "New question"], ["status", "My plan"], ["help", "Help"]],
};

const GROUP_COMMANDS = {
  ru: [["solve", "Решить задание (ответьте на фото или текст)"], ["help", "Как пользоваться"]],
  uk: [["solve", "Розв'язати завдання (відповідь на фото чи текст)"], ["help", "Як користуватися"]],
  en: [["solve", "Solve a task (reply to a photo or text)"], ["help", "How to use"]],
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
  for (const [l, list] of Object.entries(GROUP_COMMANDS)) {
    await tg(env, "setMyCommands", { commands: list.map(([command, description]) => ({ command, description })), scope: { type: "all_group_chats" }, ...(l === "ru" ? {} : { language_code: l }) });
  }
  await tg(env, "setChatMenuButton", { menu_button: { type: "web_app", text: "📱 App", web_app: { url: `${origin}/app` } } });
  return webhook;
}

export default {
  // Раз в день (wrangler.jsonc → triggers.crons): напоминания о плане, ошибках и серии.
  async scheduled(event, env, ctx) {
    ctx.waitUntil(registry(env).daily().then((n) => console.log("daily reminders queued:", n)));
  },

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

    env.__origin = url.origin;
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
