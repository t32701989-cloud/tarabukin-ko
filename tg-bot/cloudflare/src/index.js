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
import { tg, sendPhotoDataUrl, downloadFile } from "./telegram.js";
import { solve, makeQuiz, quizCount, makeMock, makeCards, makePlan, isLimitError, listTasks, makeHomework,
  quizFromText, makeWords, parseSchedule, describeTemplate, imageText } from "./ai.js";
import { makeDocx } from "./docx.js";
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
  [{ text: t(lang, "btn_p_month", st.price_stars), callback_data: "pay_stars" }],
  [{ text: t(lang, "btn_p_week", st.week_stars), callback_data: "pay_week" }, { text: t(lang, "btn_p_fam", st.fam_stars), callback_data: "pay_fam" }],
  [{ text: t(lang, "btn_p_pack", st.pack_stars, st.pack_n), callback_data: "pay_pack" }, { text: t(lang, "btn_p_exam", st.exam_stars), callback_data: "pay_exam" }],
  ...(st.has_card ? [[{ text: t(lang, "btn_c_month", st.price_rub), callback_data: "pay_card" }],
    [{ text: t(lang, "btn_c_week", st.week_rub), callback_data: "pay_card_week" }, { text: t(lang, "btn_c_fam", st.fam_rub), callback_data: "pay_card_fam" }],
    [{ text: t(lang, "btn_c_pack", st.pack_rub, st.pack_n), callback_data: "pay_card_pack" }, { text: t(lang, "btn_c_exam", st.exam_rub), callback_data: "pay_card_exam" }]] : []),
  [{ text: t(lang, "promo_btn"), callback_data: "promo" }, { text: t(lang, "gift_btn"), callback_data: "gift" }],
] });

// Тарифы: месяц (со скидкой за серию), неделя, семья, подарок.
const KIND = {
  month: (st) => ({ days: st.pro_days, stars: st.price_stars, rub: st.price_rub, title: `Pro — ${st.pro_days} days` }),
  week: (st) => ({ days: 7, stars: st.week_stars, rub: st.week_rub, title: "Pro — 7 days" }),
  fam: (st) => ({ days: st.pro_days, stars: st.fam_stars, rub: st.fam_rub, title: `Family Pro — ${st.fam_size} people, ${st.pro_days} days` }),
  gift: (st) => ({ days: st.pro_days, stars: st.base_stars ?? st.price_stars, rub: st.base_rub ?? st.price_rub, title: `🎁 Pro gift — ${st.pro_days} days` }),
  pack: (st) => ({ days: 0, stars: st.pack_stars, rub: st.pack_rub, title: `+${st.pack_n} questions` }),
  exam: (st) => ({ days: 0, stars: st.exam_stars, rub: st.exam_rub, title: `Pro until ${new Date(st.exam_until).toISOString().slice(0, 10)}` }),
};
const kindOf = (k) => (KIND[k] ? k : "month");
const proText = (lang, st) => {
  const base = t(lang, "pro_text2", st);
  const hint = base.lastIndexOf("\n\n🔥");
  const i = hint > 0 ? hint : base.lastIndexOf("\n\n");
  return base.slice(0, i) + t(lang, "pro_more", st, date(st.exam_until, lang)) + base.slice(i);
};
const helpText = (lang) => t(lang, "help") + t(lang, "help_more");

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

function invoiceParams(st, userId, kind = "month") {
  if (kind === true) kind = "gift";
  const k = KIND[kindOf(kind)](st);
  return {
    title: k.title,
    description: kind === "gift" ? "Подарок: Pro для друга. После оплаты придёт ссылка-подарок / Gift link for a friend."
      : kind === "fam" ? `Pro для ${st.fam_size} человек: вам и ещё ${st.fam_size - 1} по ссылке / Pro for ${st.fam_size} people.`
      : kind === "pack" ? `${st.pack_n} дополнительных вопросов, без срока / ${st.pack_n} extra questions, no expiry.`
      : kind === "exam" ? "Pro до конца экзаменов + план подготовки и пробник каждую неделю / Pro until the exams end."
      : "Pro: без лимита, самый умный ИИ, подробные объяснения / unlimited, smartest AI.",
    payload: `${kindOf(kind) === "month" ? "pro" : kindOf(kind)}:${userId}`,
    currency: "XTR",
    prices: [{ label: k.days ? `Pro ${k.days}d` : k.title, amount: k.stars }],
    provider_token: "",
  };
}

// Выдать оплаченный тариф: месяц / неделя / семья (+ ссылка на семейный Pro).
async function grantKind(env, chatId, userId, lang, kind, st, msgKey = "paid") {
  const reg = registry(env);
  const k = KIND[kindOf(kind)](st);
  if (kind === "pack") {
    const n = await reg.addCredits(userId, st.pack_n);
    await send(env, chatId, t(lang, "pack_paid", st.pack_n, n), { reply_markup: mainKeyboard(lang) });
    return null;
  }
  if (kind === "exam") {
    const until = await reg.grantUntil(userId, st.exam_until);
    await send(env, chatId, t(lang, "exam_paid", date(until, lang)), { reply_markup: mainKeyboard(lang) });
    return until;
  }
  const until = await reg.grantPro(userId, k.days);
  await send(env, chatId, t(lang, msgKey, date(until, lang)), { reply_markup: mainKeyboard(lang) });
  if (kind === "fam") {
    const f = await reg.createFamily(userId);
    const link = `https://t.me/${await getBotUsername(env)}?start=gift_${f.code}`;
    const share = `https://t.me/share/url?url=${encodeURIComponent(link)}&text=${encodeURIComponent(t(lang, "fam_share_text"))}`;
    await send(env, chatId, t(lang, "fam_ready", link, f.code, f.size), { parse_mode: "HTML", reply_markup: { inline_keyboard: [[{ text: t(lang, "btn_fam_share"), url: share }]] } });
  }
  return until;
}

async function notifyAdminReceipt(env, cfg, from, sendFn, kind = "month", rub = cfg.price_rub) {
  const who = `${from.first_name || ""} ${from.last_name || ""}`.trim() + (from.username ? ` @${from.username}` : "");
  const what = { month: "Pro на месяц", week: "Pro на неделю", fam: "Семейный Pro", pack: `${cfg.pack_n} вопросов`, exam: "Pro до экзамена" }[kindOf(kind)];
  const caption = `💳 Скриншот оплаты: ${what}\nОт: ${who}\nID: ${from.id}\n\nПроверьте поступление ${rub} ₽.`;
  const markup = { inline_keyboard: [[
    { text: "✅ Одобрить", callback_data: `ok:${from.id}:${kindOf(kind)}` },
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
    else await send(env, chatId, t(lang, "limit", st.free_daily), { reply_markup: { inline_keyboard: [[{ text: t(lang, "btn_buy"), callback_data: "buy" }],
      [{ text: t(lang, "btn_p_pack", st.pack_stars, st.pack_n), callback_data: "pay_pack" }]] } });
    return false;
  }
  const task = job.task ?? (c.oral && job.type === "ask" && !group ? "oral" : c.tutor && job.type === "ask" && !group ? "tutor" : null);
  const ctx = { plan: c.plan, lang, exam: c.exam, task, group, uid: from.id, dark: Boolean(c.dark) };
  await chat(env, chatId).enqueue({ ...job, ctx });
  if (c.milestone) await send(env, chatId, t(lang, "streak_up", c.milestone));
  if (c.plan === "free" && c.left === 2 && !group) await send(env, chatId, t(lang, "left2"));
  return true;
}

// Задание без списания лимита (PDF, озвучка, повтор ошибок, график).
async function enqueueFree(env, chatId, st, job, group = false) {
  await chat(env, chatId).enqueue({ ...job, ctx: { plan: st.plan, lang: langOf(st), exam: st.exam, task: null, group, uid: st.id, dark: Boolean(st.dark) } });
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

async function payCard(env, chatId, userId, lang, st, kind) {
  const reg = registry(env);
  const cfg = await reg.getConfig();
  if (!cfg.pay_details) return send(env, chatId, t(lang, "card_unavailable"));
  await reg.update(userId, { state: "awaiting_receipt", pay_kind: kindOf(kind) });
  return send(env, chatId, t(lang, "card_text", KIND[kindOf(kind)](st).rub, cfg.pay_details),
    { reply_markup: { inline_keyboard: [[{ text: t(lang, "cancel"), callback_data: "cancel_state" }]] } });
}

const hwLine = (x) => `• ${x.subject ? x.subject + ": " : ""}${x.task}`;
async function showHw(env, chatId, userId, lang) {
  const list = await registry(env).getHw(userId);
  if (!list.length) {
    await registry(env).update(userId, { state: "hw_input" });
    return send(env, chatId, t(lang, "hw_ask"));
  }
  const fmt = (d) => new Date(d).toLocaleDateString({ uk: "uk-UA", ru: "ru-RU", en: "en-GB" }[lang], { day: "numeric", month: "short" });
  const text = list.map((x) => `${hwLine(x)} (${fmt(x.due)})`).join("\n");
  const rows = list.slice(0, 10).map((x, i) => [{ text: `🆘 ${x.subject}: ${x.task}`.slice(0, 50), callback_data: `hw:${i}` }, { text: "✅", callback_data: `hwd:${i}` }]);
  rows.push([{ text: t(lang, "btn_hw_add"), callback_data: "hwadd" }, { text: t(lang, "btn_hw_clear"), callback_data: "hwclr" }]);
  return send(env, chatId, t(lang, "hw_list", text.replace(/&/g, "&amp;").replace(/</g, "&lt;")), { parse_mode: "HTML", reply_markup: { inline_keyboard: rows } });
}

async function showReport(env, chatId, userId, lang) {
  const r = await registry(env).report(userId);
  if (!r.q && !r.tests) return send(env, chatId, t(lang, "report_empty"));
  const markup = r.weak.length ? { inline_keyboard: [[{ text: t(lang, "btn_weak_quiz", r.weak[0].topic), callback_data: "wq" }]] } : undefined;
  return send(env, chatId, t(lang, "report", r) + (r.weak.length ? t(lang, "report_tip") : ""), { parse_mode: "HTML", ...(markup ? { reply_markup: markup } : {}) });
}

// Задача дня по запросу: викторина Telegram.
async function sendDayTask(env, chatId, userId, lang) {
  const reg = registry(env);
  if (await reg.dayTaskDone(userId)) return send(env, chatId, t(lang, "daytask_done"));
  const dt = await reg.getDayTask(lang);
  if (!dt) return send(env, chatId, t(lang, "daytask_none"));
  const q = dt.q;
  const r = await tg(env, "sendPoll", { chat_id: chatId, question: `${t(lang, "daytask_head", dt.subject)}\n\n${q.question}`.slice(0, 300),
    options: q.options.map((o) => ({ text: o })), type: "quiz", correct_option_id: q.correct, explanation: q.explanation || undefined, is_anonymous: false });
  if (r.ok) await reg.registerPoll(r.result.poll.id, { user: userId, correct: q.correct, q, daytask: dt.date });
}

async function showClasses(env, chatId, userId, lang) {
  const list = await registry(env).listChallenges(userId);
  if (!list.length) return send(env, chatId, t(lang, "classes_none"));
  const rows = list.map((c) => [{ text: `${c.kind === "class" ? "👩‍🏫" : "⚔️"} ${c.topic.slice(0, 40)} · ${c.done}`, callback_data: `cres:${c.id}` }]);
  return send(env, chatId, t(lang, "classes_list"), { parse_mode: "HTML", reply_markup: { inline_keyboard: rows } });
}

async function showNotes(env, chatId, userId, lang) {
  const subj = await chat(env, chatId).getSubject();
  const list = await registry(env).getNotes(userId, subj);
  if (!list.length) return send(env, chatId, t(lang, "notes_none", subj), { parse_mode: "HTML" });
  return send(env, chatId, t(lang, "notes_list", subj, list), { parse_mode: "HTML", reply_markup: { inline_keyboard: [[{ text: t(lang, "btn_notes_clear"), callback_data: "nclr" }]] } });
}

async function saveHw(env, chatId, from, lang, st, text) {
  const reg = registry(env);
  await tg(env, "sendChatAction", { chat_id: chatId, action: "typing" });
  let items = [];
  const sched = (await reg.getUser(from.id)).schedule || null;
  try { items = await makeHomework(env, { plan: st.plan, lang, schedule: sched }, text); } catch (e) { console.error("hw parse", e?.message); }
  if (!items.length) return send(env, chatId, t(lang, "hw_fail"));
  await reg.addHw(from.id, items);
  const list = await reg.getHw(from.id);
  const rows = list.slice(0, 10).map((x, i) => [{ text: `🆘 ${x.subject}: ${x.task}`.slice(0, 50), callback_data: `hw:${i}` }, { text: "✅", callback_data: `hwd:${i}` }]);
  return send(env, chatId, t(lang, "hw_saved", items.map(hwLine).join("\n")), { reply_markup: { inline_keyboard: rows } });
}

// Устный опрос: включаем режим и просим первый вопрос.
async function startOral(env, chatId, from, lang, msg, topic) {
  const reg = registry(env);
  const x = String(topic).slice(0, 200);
  await reg.update(from.id, { oral: x, tutor: false });
  await send(env, chatId, t(lang, "oral_on", x));
  return enqueueJob(env, chatId, from, lang, { type: "ask", msg: { chat: { id: chatId }, from, text: t(lang, "oral_start_q", x) }, task: "oral" });
}

// Дуэль или тест для класса: тема (или вопросы учителя) → тест → ссылка.
async function startChallenge(env, chatId, from, lang, st, kind, text) {
  const topic = String(text).slice(0, kind === "class" ? 4000 : 300);
  const count = quizCount(topic, st.plan);
  return enqueueJob(env, chatId, from, lang, { type: "challenge", create: true, kind, chatId, userId: from.id, name: fullName(from), topic, count });
}

const fullName = (from) => [from?.first_name, from?.last_name].filter(Boolean).join(" ") || "🙂";
// «Запомни, что …» / «запам'ятай …» / «remember that …» — заметка.
const NOTE_RE = /^(?:запомни|запам['’]?ятай|remember)[,:\s]+(?:что|що|that)?\s*(.{3,300})$/i;

async function showWords(env, chatId, userId, lang) {
  const s = await registry(env).wordStats(userId);
  if (!s.total) { await registry(env).update(userId, { state: "words_input" }); return send(env, chatId, t(lang, "words_ask"), { parse_mode: "HTML" }); }
  return send(env, chatId, t(lang, "words_stats", s), { parse_mode: "HTML", reply_markup: { inline_keyboard: [
    [{ text: `${t(lang, "btn_words_go")} (${s.due})`, callback_data: "wgo" }],
    [{ text: t(lang, "btn_words_add"), callback_data: "wadd" }, { text: t(lang, "btn_words_clear"), callback_data: "wclr" }]] } });
}

async function saveWords(env, chatId, from, lang, st, text) {
  await tg(env, "sendChatAction", { chat_id: chatId, action: "typing" });
  let list = [];
  try { list = await makeWords(env, { plan: st.plan, lang }, text); } catch (e) { console.error("words", e?.message); }
  if (!list.length) return send(env, chatId, t(lang, "words_fail"));
  const r = await registry(env).addWords(from.id, list);
  const preview = list.slice(0, 15).map((x) => `• ${x.w} — ${x.t}`).join("\n");
  return send(env, chatId, `${t(lang, "words_added", r.added, r.total)}\n\n${preview}`, { reply_markup: { inline_keyboard: [[{ text: t(lang, "btn_words_go"), callback_data: "wgo" }]] } });
}

async function showSchedule(env, chatId, userId, lang) {
  const u = await registry(env).getUser(userId);
  if (!u.schedule) { await registry(env).update(userId, { state: "sched_input" }); return send(env, chatId, t(lang, "sched_ask"), { parse_mode: "HTML" }); }
  return send(env, chatId, t(lang, "sched_show", u.schedule), { parse_mode: "HTML", reply_markup: { inline_keyboard: [[
    { text: t(lang, "btn_sched_edit"), callback_data: "sched:edit" }, { text: t(lang, "btn_sched_clear"), callback_data: "sched:clear" }]] } });
}

async function saveSchedule(env, chatId, from, lang, st, msg) {
  await tg(env, "sendChatAction", { chat_id: chatId, action: "typing" });
  let text = msg.text || msg.caption || "";
  try {
    if (msg.photo) {
      const { data } = await downloadFile(env, msg.photo[msg.photo.length - 1].file_id);
      text = (await imageText(env, `data:image/jpeg;base64,${data}`)) + "\n" + text;
    }
    const sch = await parseSchedule(env, { plan: st.plan, lang }, text);
    if (!sch) return send(env, chatId, t(lang, "sched_fail"));
    await registry(env).setSchedule(from.id, sch);
    return send(env, chatId, t(lang, "sched_saved", sch), { parse_mode: "HTML" });
  } catch (e) {
    console.error("schedule", e?.message);
    return send(env, chatId, t(lang, isLimitError(e) ? "ai_busy" : "sched_fail"));
  }
}

async function saveTemplate(env, chatId, from, lang, msg) {
  const fileId = msg.photo ? msg.photo[msg.photo.length - 1].file_id : msg.document?.mime_type?.startsWith("image/") ? msg.document.file_id : null;
  if (!fileId) return send(env, chatId, t(lang, "tpl_ask"));
  await tg(env, "sendChatAction", { chat_id: chatId, action: "typing" });
  try {
    const { data } = await downloadFile(env, fileId);
    const rules = await describeTemplate(env, `data:image/jpeg;base64,${data}`);
    if (!rules) return send(env, chatId, t(lang, "tpl_fail"));
    const subj = await chat(env, chatId).getSubject();
    await registry(env).addNote(from.id, subj, t(lang, "tpl_note", rules).slice(0, 300));
    return send(env, chatId, t(lang, "tpl_saved", subj, rules), { parse_mode: "HTML" });
  } catch (e) {
    console.error("template", e?.message);
    return send(env, chatId, t(lang, "tpl_fail"));
  }
}

// Разбор ошибок последнего теста.
async function explainWrong(env, chatId, from, lang) {
  const list = await registry(env).lastWrong(from.id);
  if (!list.length) return send(env, chatId, t(lang, "why_none"));
  const items = list.map((x) => ({ question: x.question, chosen: x.options?.[x.chosen] ?? "—", right: x.options?.[x.correct] ?? "" }));
  return enqueueJob(env, chatId, from, lang, { type: "ask", msg: { chat: { id: chatId }, from, text: t(lang, "why_q", items) }, task: "why" });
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
  const group = cq.message?.chat?.type !== "private";
  const origin = env.__origin;

  if (data === "act:pdf" || data === "act:tts") {
    if (data === "act:tts" && lang !== "en") return send(env, chatId, t(lang, "tts_only_en"));
    return enqueueFree(env, chatId, st, { type: "action", chatId, action: data.slice(4) }, group);
  }
  if (data === "act:docx") return enqueueFree(env, chatId, st, { type: "action", chatId, action: "docx" }, group);
  if (data === "act:aquiz") return enqueueJob(env, chatId, cq.from, lang, { type: "action", chatId, action: "aquiz" }, { group });
  if (data === "oraloff") { await reg.update(userId, { oral: null }); return send(env, chatId, t(lang, "oral_off")); }
  if (data === "why") return explainWrong(env, chatId, cq.from, lang);
  if (data === "wgo") return enqueueFree(env, chatId, st, { type: "words", chatId, userId });
  if (data === "wadd") { await reg.update(userId, { state: "words_input" }); return send(env, chatId, t(lang, "words_ask"), { parse_mode: "HTML" }); }
  if (data === "wclr") { await reg.clearWords(userId); return send(env, chatId, t(lang, "words_cleared")); }
  if (data === "sched:edit") { await reg.update(userId, { state: "sched_input" }); return send(env, chatId, t(lang, "sched_ask"), { parse_mode: "HTML" }); }
  if (data === "sched:clear") { await reg.setSchedule(userId, null); return send(env, chatId, t(lang, "sched_cleared")); }
  if (data.startsWith("ss:")) {
    const [, d, i] = data.split(":");
    const name = (await reg.getUser(userId)).schedule?.[d]?.[Number(i)];
    if (!name) return;
    await chat(env, chatId).setSubject(name);
    return send(env, chatId, t(lang, "subj_set_short", name), { parse_mode: "HTML" });
  }
  if (data === "mockw") return mockButton(env, chatId, st, origin);
  if (data === "act:kid" || data === "act:uni") return enqueueJob(env, chatId, cq.from, lang, { type: "action", chatId, action: data.slice(4) }, { group });
  if (data.startsWith("pg:")) return enqueueFree(env, chatId, st, { type: "page", chatId, n: data.slice(3) }, group);
  if (data.startsWith("hw:")) {
    const item = (await reg.getHw(userId))[Number(data.slice(3))];
    if (!item) return showHw(env, chatId, userId, lang);
    return enqueueJob(env, chatId, cq.from, lang, { type: "ask", msg: { chat: { id: chatId }, from: cq.from, text: t(lang, "hw_help_q", item.subject, item.task) } });
  }
  if (data.startsWith("hwd:")) { await reg.hwDone(userId, Number(data.slice(4))); await send(env, chatId, t(lang, "hw_done")); return showHw(env, chatId, userId, lang); }
  if (data === "hwclr") { await reg.hwDone(userId, 0, true); return send(env, chatId, t(lang, "hw_cleared")); }
  if (data === "hwadd") { await reg.update(userId, { state: "hw_input" }); return send(env, chatId, t(lang, "hw_ask")); }
  if (data.startsWith("cres:")) {
    const c = await reg.getChallenge(data.slice(5));
    if (!c || c.owner !== userId) return send(env, chatId, t(lang, "duel_gone"));
    return send(env, chatId, c.kind === "class" ? t(lang, "class_results", c.topic, c.results) : t(lang, "duel_board", c.topic, c.results), { parse_mode: "HTML" });
  }
  if (data === "wq") {
    const topic = await reg.weakTopic(userId);
    if (!topic) return send(env, chatId, t(lang, "report_empty"));
    return enqueueJob(env, chatId, cq.from, lang, { type: "quiz", chatId, userId, topic, count: quizCount(topic, st.plan) });
  }
  if (data === "nclr") { await reg.clearNotes(userId, await chat(env, chatId).getSubject()); return send(env, chatId, t(lang, "notes_cleared")); }
  if (/^pay_(week|fam|pack|exam)$/.test(data)) return tg(env, "sendInvoice", { chat_id: chatId, ...invoiceParams(st, userId, data.slice(4)) });
  if (/^pay_card_(week|fam|pack|exam)$/.test(data)) return payCard(env, chatId, userId, lang, st, data.slice(9));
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
    return tg(env, "sendInvoice", { chat_id: chatId, ...invoiceParams(st, userId, "gift") });
  }

  if (data === "free") return send(env, chatId, t(lang, "free_ok"), { reply_markup: mainKeyboard(lang) });
  if (data === "buy") return send(env, chatId, proText(lang, st), { parse_mode: "HTML", reply_markup: proKeyboard(lang, st) });
  if (data === "pay_stars") return tg(env, "sendInvoice", { chat_id: chatId, ...invoiceParams(st, userId, "month") });
  if (data === "promo") {
    await reg.update(userId, { state: "promo" });
    return send(env, chatId, t(lang, "promo_ask"));
  }
  if (data === "pay_card") return payCard(env, chatId, userId, lang, st, "month");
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
    const [, tid, kind = "month"] = data.split(":");
    const target = Number(tid);
    const tst = await reg.status(target);
    const tl = langOf(tst);
    const caption = cq.message?.caption || "";
    if (data.startsWith("ok:")) {
      const until = await grantKind(env, target, target, tl, kindOf(kind), tst, "approved");
      await tg(env, "editMessageCaption", { chat_id: chatId, message_id: cq.message.message_id, caption: `${caption}\n\n✅ Одобрено${until ? `, Pro до ${date(until, "ru")}` : ""}` });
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
      `Неделя: ${cfg.week_stars} ⭐ / ${cfg.week_rub} ₽ · Семья (${cfg.fam_size} чел.): ${cfg.fam_stars} ⭐ / ${cfg.fam_rub} ₽\n` +
      `Скидка за серию: ${cfg.disc_pct}% от ${cfg.disc_streak} дней\n` +
      `Пакет: ${cfg.pack_n} вопросов за ${cfg.pack_stars} ⭐ / ${cfg.pack_rub} ₽ · До экзамена (${cfg.exam_end}): ${cfg.exam_stars} ⭐ / ${cfg.exam_rub} ₽\n` +
      `Реквизиты: ${cfg.pay_details || "не заданы — оплата переводом скрыта"}\n\n` +
      "Команды:\n" +
      "/setpay текст — реквизиты для перевода\n" +
      "/setprice 150 100 — цена в звёздах и рублях\n" +
      "/setdays 30 — срок Pro\n/setfree 10 — бесплатных вопросов в день\n" +
      "/settrial 1 — пробный Pro новым (0 — выкл.)\n/setref 3 — дней Pro за друга\n" +
      "/setweek 50 50 — неделя: звёзды и рубли\n/setfam 400 300 5 — семья: звёзды, рубли, человек\n/setdisc 20 7 — скидка % за серию N дней (0 — выкл.)\n" +
      "/setpack 30 30 20 — пакет вопросов: звёзды, рубли, сколько\n/setexam 500 400 06-30 — Pro до экзамена: звёзды, рубли, дата ММ-ДД\n" +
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
  if (cmd === "/setweek" && int(args[0]) > 0 && int(args[1]) > 0) {
    await reg.setConfig({ week_stars: int(args[0]), week_rub: int(args[1]) });
    return ok(`Неделя: ${int(args[0])} ⭐ / ${int(args[1])} ₽`);
  }
  if (cmd === "/setfam" && int(args[0]) > 0 && int(args[1]) > 0) {
    const size = Math.min(Math.max(int(args[2]) || 5, 2), 50);
    await reg.setConfig({ fam_stars: int(args[0]), fam_rub: int(args[1]), fam_size: size });
    return ok(`Семья: ${int(args[0])} ⭐ / ${int(args[1])} ₽ на ${size} чел.`);
  }
  if (cmd === "/setdisc" && int(args[0]) >= 0) {
    await reg.setConfig({ disc_pct: Math.min(int(args[0]), 90), disc_streak: int(args[1]) || 7 });
    return ok(`Скидка ${int(args[0])}% за серию от ${int(args[1]) || 7} дней`);
  }
  if (cmd === "/setpack" && int(args[0]) > 0 && int(args[1]) > 0) {
    const n = Math.min(Math.max(int(args[2]) || 20, 1), 1000);
    await reg.setConfig({ pack_stars: int(args[0]), pack_rub: int(args[1]), pack_n: n });
    return ok(`Пакет: ${n} вопросов за ${int(args[0])} ⭐ / ${int(args[1])} ₽`);
  }
  if (cmd === "/setexam" && int(args[0]) > 0 && int(args[1]) > 0) {
    const end = /^\d{2}-\d{2}$/.test(args[2] || "") ? args[2] : cfg.exam_end;
    await reg.setConfig({ exam_stars: int(args[0]), exam_rub: int(args[1]), exam_end: end });
    return ok(`Pro до экзамена: ${int(args[0])} ⭐ / ${int(args[1])} ₽, до ${end}`);
  }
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

const ADMIN_CMDS = /^\/(admin|setpay|setprice|setdays|setfree|settrial|setref|setweek|setfam|setdisc|setpack|setexam|givepro|takepro|addpromo|delpromo|promos|broadcast)(@\w+)?\b/;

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
    const kind = String(msg.successful_payment.invoice_payload || "").split(":")[0];
    if (kind === "gift") return sendGift(env, chatId, from.id, lang);
    return grantKind(env, chatId, from.id, lang, kind === "pro" ? "month" : kindOf(kind), st);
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
    if (payload.startsWith("duel_") || payload.startsWith("ct_")) {
      await send(env, chatId, t(lang, "menu_hint"), { reply_markup: mainKeyboard(lang) });
      return enqueueFree(env, chatId, st, { type: "challenge", chatId, userId: from.id, cid: payload.split("_")[1] });
    }
    if (payload.startsWith("par_")) {
      const r = await reg.linkParent(payload.slice(4), from.id);
      if (!r) return send(env, chatId, t(lang, "parent_bad"));
      await send(env, r.childId, t(r.lang, "parent_child", fullName(from)));
      await send(env, chatId, t(lang, "parent_linked", r.name));
      const rep = await reg.report(r.childId);
      return send(env, chatId, t(lang, "report", rep), { parse_mode: "HTML", reply_markup: mainKeyboard(lang) });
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
    invite: "invite", ref: "invite", lang: "lang", language: "lang", help: "help", menu: "ask", me: "progress", profile: "progress",
    progress: "progress", plan: "plan", top: "top", review: "review", mock: "mock", essay: "essay", cards: "cards", steps: "steps",
    tutor: "steps", gift: "gift", remind: "remind", plot: "plot", subject: "subject", subjects: "subject", mytests: "mytests", tests: "mytests",
    formulas: "formulas", f: "formulas", hw: "hw", homework: "hw", dz: "hw", duel: "duel", daily: "daily", day: "daily", report: "report",
    teacher: "teacher", classtest: "teacher", classes: "classes", results: "classes", parent: "parent", parents: "parent",
    note: "note", notes: "notes", dark: "dark", learn: "learn", paragraph: "learn", oral: "oral", words: "words", vocab: "words", w: "words",
    book: "book", template: "template", tpl: "template", schedule: "schedule", timetable: "schedule", why: "why" }[cmd] || null;
  const arg = cmd ? text.replace(/^\/\S+\s*/, "").trim() : "";

  if (action) await reg.update(from.id, { state: null });
  switch (action) {
    case "ask": return send(env, chatId, t(lang, "ask_hint"));
    case "help": return send(env, chatId, helpText(lang));
    case "learn":
      if (arg) return enqueueJob(env, chatId, from, lang, { type: "ask", msg: { ...msg, text: arg }, task: "learn" });
      await reg.update(from.id, { state: "learn_input" }); return send(env, chatId, t(lang, "learn_ask"));
    case "oral":
      if (st.oral && !arg) { await reg.update(from.id, { oral: null }); return send(env, chatId, t(lang, "oral_off")); }
      if (arg) return startOral(env, chatId, from, lang, msg, arg);
      await reg.update(from.id, { state: "oral_topic" }); return send(env, chatId, t(lang, "oral_ask"));
    case "words":
      if (arg) return saveWords(env, chatId, from, lang, st, arg);
      return showWords(env, chatId, from.id, lang);
    case "book":
      if (arg) return enqueueJob(env, chatId, from, lang, { type: "ask", msg: { ...msg, text: arg }, task: "book" });
      await reg.update(from.id, { state: "book_input" }); return send(env, chatId, t(lang, "book_ask"));
    case "template": await reg.update(from.id, { state: "template_input" }); return send(env, chatId, t(lang, "tpl_ask"));
    case "schedule":
      if (arg) return saveSchedule(env, chatId, from, lang, st, { text: arg });
      return showSchedule(env, chatId, from.id, lang);
    case "why": return explainWrong(env, chatId, from, lang);
    case "quiz":
      if (arg) return enqueueJob(env, chatId, from, lang, { type: "quiz", chatId, userId: from.id, topic: arg.slice(0, 300), count: quizCount(arg, st.plan) });
      await reg.update(from.id, { state: "quiz_topic", quiz_subj: null });
      return send(env, chatId, t(lang, "quiz_pick"), { parse_mode: "HTML", reply_markup: { inline_keyboard: [...subjectRows(lang, "qs"), [{ text: t(lang, "btn_mytests"), callback_data: "mtlist" }]] } });
    case "subject": return showSubjects(env, chatId, lang);
    case "mytests": return showMyTests(env, chatId, from.id, lang);
    case "check": await reg.update(from.id, { state: "check" }); return send(env, chatId, t(lang, "check_ask"));
    case "summary": await reg.update(from.id, { state: "summary" }); return send(env, chatId, t(lang, "summary_ask"));
    case "exam": return send(env, chatId, t(lang, "exam_choose", st.exam ? EXAMS[st.exam]?.[lang] : ""), { reply_markup: examKeyboard(lang) });
    case "pro": return send(env, chatId, proText(lang, st), { parse_mode: "HTML", reply_markup: proKeyboard(lang, st) });
    case "formulas":
      if (arg) return enqueueJob(env, chatId, from, lang, { type: "ask", msg: { ...msg, text: arg }, task: "formulas" });
      await reg.update(from.id, { state: "formulas_input" }); return send(env, chatId, t(lang, "formulas_ask"));
    case "hw":
      if (arg) return saveHw(env, chatId, from, lang, st, arg);
      return showHw(env, chatId, from.id, lang);
    case "duel":
      if (arg) return startChallenge(env, chatId, from, lang, st, "duel", arg);
      await reg.update(from.id, { state: "duel_topic" }); return send(env, chatId, t(lang, "duel_ask"));
    case "teacher":
      if (arg) return startChallenge(env, chatId, from, lang, st, "class", arg);
      await reg.update(from.id, { state: "class_topic" }); return send(env, chatId, t(lang, "teacher_ask"));
    case "classes": return showClasses(env, chatId, from.id, lang);
    case "daily": return sendDayTask(env, chatId, from.id, lang);
    case "report": return showReport(env, chatId, from.id, lang);
    case "parent":
      if (/^(off|выкл|вимк|stop)/i.test(arg)) { await reg.unlinkParents(from.id); return send(env, chatId, t(lang, "parent_off")); }
      return send(env, chatId, t(lang, "parent_link", `https://t.me/${await getBotUsername(env)}?start=par_${await reg.parentLink(from.id)}`));
    case "note":
      if (!arg) return send(env, chatId, t(lang, "note_help"));
      { const subj = await chat(env, chatId).getSubject(); await reg.addNote(from.id, subj, arg); return send(env, chatId, t(lang, "note_saved", subj), { parse_mode: "HTML" }); }
    case "notes": return showNotes(env, chatId, from.id, lang);
    case "dark": return send(env, chatId, t(lang, (await reg.setDark(from.id)) ? "dark_on" : "dark_off"));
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
    const kind = kindOf(st.pay_kind);
    const r = await notifyAdminReceipt(env, cfg, from, (caption, reply_markup) =>
      msg.photo
        ? tg(env, "sendPhoto", { chat_id: cfg.admin_id, photo: fileId, caption, reply_markup })
        : tg(env, "sendDocument", { chat_id: cfg.admin_id, document: fileId, caption, reply_markup }), kind, KIND[kind](st).rub);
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
  if (st.state === "formulas_input" && text && !text.startsWith("/")) {
    await reg.update(from.id, { state: null });
    return enqueueJob(env, chatId, from, lang, { type: "ask", msg, task: "formulas" });
  }
  if (st.state === "learn_input" && !text.startsWith("/")) {
    await reg.update(from.id, { state: null });
    return enqueueJob(env, chatId, from, lang, { type: "ask", msg, task: "learn" });
  }
  if (st.state === "book_input" && text && !text.startsWith("/")) {
    await reg.update(from.id, { state: null });
    return enqueueJob(env, chatId, from, lang, { type: "ask", msg, task: "book" });
  }
  if (st.state === "oral_topic" && text && !text.startsWith("/")) {
    await reg.update(from.id, { state: null });
    return startOral(env, chatId, from, lang, msg, text);
  }
  if (st.state === "words_input" && text && !text.startsWith("/")) {
    await reg.update(from.id, { state: null });
    return saveWords(env, chatId, from, lang, st, text);
  }
  if (st.state === "sched_input" && (text || msg.photo) && !text.startsWith("/")) {
    await reg.update(from.id, { state: null });
    return saveSchedule(env, chatId, from, lang, st, msg);
  }
  if (st.state === "template_input" && (msg.photo || msg.document)) {
    await reg.update(from.id, { state: null });
    return saveTemplate(env, chatId, from, lang, msg);
  }
  if (st.state === "hw_input" && text && !text.startsWith("/")) {
    await reg.update(from.id, { state: null });
    return saveHw(env, chatId, from, lang, st, text);
  }
  if ((st.state === "duel_topic" || st.state === "class_topic") && text && !text.startsWith("/")) {
    await reg.update(from.id, { state: null });
    return startChallenge(env, chatId, from, lang, st, st.state === "duel_topic" ? "duel" : "class", text);
  }
  const nm = text.match(NOTE_RE);
  if (nm && !st.state) {
    const subj = await chat(env, chatId).getSubject();
    await reg.addNote(from.id, subj, nm[1]);
    return send(env, chatId, t(lang, "note_saved", subj), { parse_mode: "HTML" });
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
  if (text.startsWith("/")) return send(env, chatId, helpText(lang));

  // Обычный вопрос (текст, фото, PDF, голосовое)
  return enqueueJob(env, chatId, from, lang, { type: "ask", msg });
}

async function handlePollAnswer(env, pa) {
  const userId = pa.user?.id;
  if (!userId) return;
  const reg = registry(env);
  const r = await reg.quizAnswer(pa.poll_id, userId, pa.option_ids);
  if (!r) return;
  if (r.milestone) await send(env, r.chat, t(r.lang, "streak_up", r.milestone));
  if (r.daytask) return send(env, r.chat, t(r.lang, r.right ? "daytask_right" : "daytask_wrong"));
  if (r.done && r.cid) {
    const c = await reg.finishChallenge(r.cid, userId, r.name, r.correct, r.total);
    if (!c) return;
    if (c.kind === "class") {
      await send(env, r.chat, t(r.lang, "class_done", r.correct, r.total));
      const ost = await reg.status(c.owner);
      return send(env, c.owner, t(langOf(ost), "class_new", r.name, r.correct, r.total, c.topic), { parse_mode: "HTML",
        reply_markup: { inline_keyboard: [[{ text: t(langOf(ost), "btn_results"), callback_data: `cres:${c.id}` }]] } });
    }
    // дуэль: таблица всем участникам
    if (c.results.length < 2) return send(env, r.chat, t(r.lang, "quiz_result", r.correct, r.total) + "\n\n" + t(r.lang, "duel_wait"));
    for (const p of c.results) {
      const pst = await reg.status(p.id);
      await send(env, p.id, t(langOf(pst), "duel_board", c.topic, c.results), { parse_mode: "HTML" });
    }
    return;
  }
  if (r.done) {
    const extra = t(r.lang, "quiz_points", r.points) + (r.correct < r.total && r.mistakes && r.kind !== "words" ? t(r.lang, "quiz_mistakes", r.mistakes) : "");
    const markup = r.wrongN && r.kind !== "words" ? { reply_markup: { inline_keyboard: [[{ text: t(r.lang, "btn_why"), callback_data: "why" }]] } } : {};
    await send(env, r.chat, t(r.lang, "quiz_result", r.correct, r.total) + extra, markup);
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
      correct: body.correct, total: body.total, mock: Boolean(body.mock), topic: typeof body.topic === "string" ? body.topic.slice(0, 80) : "",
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
    if (typeof body.dark === "boolean") patch.dark = body.dark;
    await reg.update(user.id, patch);
    return Response.json({ ok: true });
  }

  if (path === "/api/invoice") {
    const r = await tg(env, "createInvoiceLink", invoiceParams(st, user.id, body.gift ? "gift" : kindOf(body.kind)));
    return r.ok ? Response.json({ link: r.result }) : Response.json({ error: t(lang, "error") }, { status: 500 });
  }

  if (path === "/api/card") {
    const cfg = await reg.getConfig();
    if (!cfg.pay_details) return Response.json({ error: t(lang, "card_unavailable") }, { status: 400 });
    return Response.json({ details: cfg.pay_details, price_rub: KIND[kindOf(body.kind)](st).rub });
  }

  if (path === "/api/receipt") {
    const cfg = await reg.getConfig();
    if (!cfg.admin_id) return Response.json({ error: t(lang, "no_admin") }, { status: 400 });
    if (typeof body.image !== "string" || !body.image.startsWith("data:image/") || body.image.length > 12e6) {
      return Response.json({ error: t(lang, "receipt_fail") }, { status: 400 });
    }
    const kind = kindOf(body.kind);
    const r = await notifyAdminReceipt(env, cfg, user, (caption, markup) => sendPhotoDataUrl(env, cfg.admin_id, body.image, caption, markup), kind, KIND[kind](st).rub);
    if (!r.ok) return Response.json({ error: t(lang, "receipt_fail") }, { status: 500 });
    await reg.update(user.id, { state: "receipt_sent" });
    return Response.json({ ok: true });
  }

  if (path === "/api/promo") {
    const r = await reg.redeemPromo(user.id, String(body.code || ""));
    return r.ok ? Response.json({ ok: true, text: t(lang, "promo_ok", date(r.until, lang)) })
      : Response.json({ error: t(lang, r.reason === "used" ? "promo_used" : "promo_bad") }, { status: 400 });
  }

  // Страница с задачами: список заданий на фото.
  if (path === "/api/tasks") {
    if (typeof body.image !== "string" || !body.image.startsWith("data:image/") || body.image.length > 12e6) return Response.json({ tasks: [] });
    try { return Response.json({ tasks: await listTasks(env, body.image) }); } catch (e) { console.error("api tasks", e?.message); return Response.json({ tasks: [] }); }
  }

  if (path === "/api/hw") {
    if (body.text) {
      const c = await reg.consume(user.id, user);
      if (!c.ok) return Response.json({ error: "limit" }, { status: 402 });
      try {
        const items = await makeHomework(env, { plan: c.plan, lang }, String(body.text));
        if (!items.length) return Response.json({ error: t(lang, "hw_fail") }, { status: 400 });
        await reg.addHw(user.id, items);
      } catch (e) { console.error("api hw", e?.message); return Response.json({ error: t(lang, isLimitError(e) ? "ai_busy" : "hw_fail") }, { status: 503 }); }
    }
    if (Number.isInteger(body.done)) await reg.hwDone(user.id, body.done);
    if (body.clear) await reg.hwDone(user.id, 0, true);
    return Response.json({ hw: await reg.getHw(user.id) });
  }

  // Дуэль / тест для класса из сохранённого теста; результаты; список.
  if (path === "/api/challenge") {
    if (body.testId) {
      const test = await reg.getTest(user.id, String(body.testId));
      if (!test?.quiz?.length) return Response.json({ error: t(lang, "duel_gone") }, { status: 404 });
      const kind = body.kind === "class" ? "class" : "duel";
      const cid = await reg.createChallenge(kind, user.id, fullName(user), test.topic, test.quiz);
      if (kind === "duel" && body.score) await reg.finishChallenge(cid, user.id, fullName(user).split(" ")[0], Number(body.score.correct) || 0, Number(body.score.total) || test.quiz.length);
      return Response.json({ id: cid, link: `https://t.me/${await getBotUsername(env)}?start=${kind === "class" ? "ct" : "duel"}_${cid}`,
        share_text: t(lang, kind === "class" ? "class_share_text" : "duel_share_text") });
    }
    if (body.id) {
      const c = await reg.getChallenge(String(body.id));
      if (!c || c.owner !== user.id) return Response.json({ error: t(lang, "duel_gone") }, { status: 404 });
      return Response.json({ topic: c.topic, kind: c.kind, results: c.results.map(({ name, correct, total, ts }) => ({ name, correct, total, ts })) });
    }
    return Response.json({ list: await reg.listChallenges(user.id) });
  }

  if (path === "/api/daytask") {
    if (Number.isInteger(body.answer)) return Response.json(await reg.answerDayTask(user.id, body.answer, lang));
    const dt = await reg.getDayTask(lang);
    if (!dt) return Response.json({ error: t(lang, "daytask_none") }, { status: 503 });
    const done = await reg.dayTaskDone(user.id);
    return Response.json({ subject: dt.subject, question: dt.q.question, options: dt.q.options, done,
      ...(done ? { correct: dt.q.correct, explanation: dt.q.explanation } : {}) });
  }

  if (path === "/api/report") return Response.json({ report: await reg.report(user.id) });

  if (path === "/api/parent") {
    if (body.off) { await reg.unlinkParents(user.id); return Response.json({ ok: true, text: t(lang, "parent_off") }); }
    return Response.json({ link: `https://t.me/${await getBotUsername(env)}?start=par_${await reg.parentLink(user.id)}` });
  }

  if (path === "/api/notes") {
    const subject = typeof body.subject === "string" && body.subject ? body.subject.slice(0, 40) : null;
    if (body.add) await reg.addNote(user.id, subject, String(body.add).slice(0, 300));
    if (body.clear) await reg.clearNotes(user.id, subject);
    return Response.json({ notes: await reg.getNotes(user.id, subject) });
  }

  // Слова: список/статистика, добавить, повтор, ответы.
  if (path === "/api/words") {
    if (body.add) {
      let list = [];
      try { list = await makeWords(env, { plan: st.plan, lang }, String(body.add).slice(0, 3000)); } catch (e) { console.error("api words", e?.message); }
      if (!list.length) return Response.json({ error: t(lang, "words_fail") }, { status: 400 });
      await reg.addWords(user.id, list);
    }
    if (body.clear) await reg.clearWords(user.id);
    if (Array.isArray(body.results)) await reg.wordAnswers(user.id, body.results.slice(0, 30).map((r) => ({ word: String(r.word), right: Boolean(r.right) })));
    if (body.train) return Response.json(await reg.wordQuiz(user.id, 10));
    return Response.json({ stats: await reg.wordStats(user.id) });
  }

  // Расписание: показать / сохранить из текста или фото / удалить.
  if (path === "/api/schedule") {
    if (body.clear) await reg.setSchedule(user.id, null);
    if (body.text || body.image) {
      try {
        let text = String(body.text || "");
        if (typeof body.image === "string" && body.image.startsWith("data:image/") && body.image.length < 12e6) text = (await imageText(env, body.image)) + "\n" + text;
        const sch = await parseSchedule(env, { plan: st.plan, lang }, text);
        if (!sch) return Response.json({ error: t(lang, "sched_fail") }, { status: 400 });
        await reg.setSchedule(user.id, sch);
      } catch (e) { console.error("api schedule", e?.message); return Response.json({ error: t(lang, isLimitError(e) ? "ai_busy" : "sched_fail") }, { status: 503 }); }
    }
    return Response.json({ schedule: (await reg.getUser(user.id)).schedule || null });
  }

  // Образец оформления от учителя → заметка.
  if (path === "/api/template") {
    if (typeof body.image !== "string" || !body.image.startsWith("data:image/") || body.image.length > 12e6) return Response.json({ error: t(lang, "tpl_fail") }, { status: 400 });
    try {
      const rules = await describeTemplate(env, body.image);
      if (!rules) return Response.json({ error: t(lang, "tpl_fail") }, { status: 400 });
      const subject = typeof body.subject === "string" && body.subject ? body.subject.slice(0, 40) : null;
      await reg.addNote(user.id, subject, t(lang, "tpl_note", rules).slice(0, 300));
      return Response.json({ rules, notes: await reg.getNotes(user.id, subject) });
    } catch (e) { console.error("api template", e?.message); return Response.json({ error: t(lang, "tpl_fail") }, { status: 503 }); }
  }

  // Решение в Word — присылаем файлом в чат.
  if (path === "/api/docx") {
    const answer = String(body.text || "").slice(0, 40000);
    if (!answer) return Response.json({ error: t(lang, "nothing_yet") }, { status: 400 });
    try {
      const q = String(body.question || "").split("\n").find((l) => l.trim() && !/^\[/.test(l))?.trim().slice(0, 70) || "";
      const doc = makeDocx({ title: q ? `${t(lang, "pdf_title")}: ${q}` : t(lang, "pdf_title"), subtitle: date(Date.now(), lang), text: extractSvgs(expandPlots(answer, lang)).text });
      const r = await sendBytes(env, "sendDocument", "document", user.id, doc, "reshenie.docx", "application/vnd.openxmlformats-officedocument.wordprocessingml.document", t(lang, "docx_caption"));
      return r.ok ? Response.json({ ok: true, text: t(lang, "docx_sent") }) : Response.json({ error: t(lang, "pdf_fail") }, { status: 500 });
    } catch (e) { console.error("api docx", e?.stack || e); return Response.json({ error: t(lang, "pdf_fail") }, { status: 500 }); }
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
    const source = typeof body.source === "string" ? body.source.slice(0, 8000) : "";
    if (!topic && !source) return Response.json({ error: t(lang, "quiz_fail") }, { status: 400 });
    const c = await reg.consume(user.id, user);
    if (!c.ok) return Response.json({ error: "limit" }, { status: 402 });
    try {
      const ctx = { plan: c.plan, lang, exam: c.exam };
      const quiz = source ? await quizFromText(env, ctx, source, 5) : await makeQuiz(env, ctx, topic, quizCount(topic, c.plan));
      const testId = quiz.length ? await reg.saveTest(user.id, topic || t(lang, "learn_topic"), quiz) : null;
      return quiz.length ? Response.json({ quiz, testId, plan: c.plan, left: c.left }) : Response.json({ error: t(lang, "quiz_fail") }, { status: 500 });
    } catch (e) {
      console.error("miniapp quiz error", e?.stack || e);
      return Response.json({ error: t(lang, isLimitError(e) ? "ai_busy" : "quiz_fail") }, { status: 503 });
    }
  }

  if (path === "/api/solve") {
    const history = (Array.isArray(body.messages) ? body.messages : []).slice(-20);
    if (!history.length || history[history.length - 1].role !== "user") return Response.json({ error: t(lang, "error") }, { status: 400 });
    const task = ["simpler", "similar", "check", "summary", "tutor", "essay", "kid", "uni", "formulas", "learn", "why", "oral", "book"].includes(body.task) ? body.task : null;
    const subject = typeof body.subject === "string" && body.subject ? body.subject.slice(0, 40) : null;
    const notes = await reg.getNotes(user.id, subject).catch(() => []);
    const c = await reg.consume(user.id, user);
    if (!c.ok) return Response.json({ error: "limit" }, { status: 402 });
    const messages = history.map((m, i) => {
      const text = String(m.text || "").slice(0, 20000);
      const role = m.role === "assistant" ? "assistant" : "user";
      const img = i === history.length - 1 && typeof body.image === "string" && body.image.startsWith("data:image/") && body.image.length < 12e6;
      return img ? { role, content: [{ type: "text", text }, { type: "image_url", image_url: { url: body.image } }] } : { role, content: text };
    });
    try {
      const full = await solve(env, { plan: c.plan, lang, exam: c.exam, task, subject: subject || undefined, notes }, messages);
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
  ru: [["start", "Главное меню"], ["subject", "📚 Выбрать предмет (свой чат)"], ["quiz", "🧠 Тест на любую тему"], ["mytests", "🗂 Мои тесты"],
    ["learn", "📖 Параграф → конспект и тест"], ["oral", "🎤 Устный ответ"], ["words", "🔤 Слова с повторением"], ["book", "📚 Пересказ книги"], ["schedule", "🗓 Расписание уроков"], ["template", "📷 Образец оформления"], ["why", "🤔 Разобрать ошибки теста"], ["hw", "📝 Домашка на завтра"], ["duel", "⚔️ Дуэль с другом"], ["daily", "🌅 Задача дня"], ["formulas", "📐 Справочник формул"], ["report", "📊 Отчёт за неделю"],
    ["teacher", "👩‍🏫 Тест для класса"], ["classes", "📋 Результаты класса и дуэлей"], ["parent", "👨‍👩‍👧 Отчёты родителям"], ["note", "📌 Запомнить заметку"], ["notes", "📌 Мои заметки"], ["dark", "🌙 Тёмные графики"], ["review", "🔁 Повторить ошибки"], ["mock", "🎯 Пробный вариант"], ["plan", "📅 План подготовки"],
    ["steps", "🪜 Режим «по шагам»"], ["check", "✅ Проверить ДЗ"], ["essay", "✍️ Проверить сочинение"], ["summary", "📝 Конспект по фото"],
    ["cards", "🃏 Карточки"], ["plot", "📈 График по формуле"], ["me", "🏆 Мой прогресс"], ["top", "🥇 Рейтинг недели"], ["exam", "🎓 Экзамены"],
    ["pro", "⭐ Pro"], ["gift", "🎁 Подарить Pro"], ["promo", "🎟 Промокод"], ["invite", "🤝 Пригласить друга"], ["lang", "🌐 Язык"],
    ["remind", "🔔 Напоминания"], ["new", "Новый вопрос"], ["status", "Мой тариф"], ["help", "Помощь"]],
  uk: [["start", "Головне меню"], ["subject", "📚 Обрати предмет (свій чат)"], ["quiz", "🧠 Тест на будь-яку тему"], ["mytests", "🗂 Мої тести"],
    ["learn", "📖 Параграф → конспект і тест"], ["oral", "🎤 Усна відповідь"], ["words", "🔤 Слова з повторенням"], ["book", "📚 Переказ книги"], ["schedule", "🗓 Розклад уроків"], ["template", "📷 Зразок оформлення"], ["why", "🤔 Розібрати помилки тесту"], ["hw", "📝 Домашка на завтра"], ["duel", "⚔️ Дуель з другом"], ["daily", "🌅 Задача дня"], ["formulas", "📐 Довідник формул"], ["report", "📊 Звіт за тиждень"],
    ["teacher", "👩‍🏫 Тест для класу"], ["classes", "📋 Результати класу й дуелей"], ["parent", "👨‍👩‍👧 Звіти батькам"], ["note", "📌 Запам'ятати нотатку"], ["notes", "📌 Мої нотатки"], ["dark", "🌙 Темні графіки"], ["review", "🔁 Повторити помилки"], ["mock", "🎯 Пробний варіант"], ["plan", "📅 План підготовки"],
    ["steps", "🪜 Режим «по кроках»"], ["check", "✅ Перевірити ДЗ"], ["essay", "✍️ Перевірити твір"], ["summary", "📝 Конспект з фото"],
    ["cards", "🃏 Картки"], ["plot", "📈 Графік за формулою"], ["me", "🏆 Мій прогрес"], ["top", "🥇 Рейтинг тижня"], ["exam", "🎓 Іспити"],
    ["pro", "⭐ Pro"], ["gift", "🎁 Подарувати Pro"], ["promo", "🎟 Промокод"], ["invite", "🤝 Запросити друга"], ["lang", "🌐 Мова"],
    ["remind", "🔔 Нагадування"], ["new", "Нове питання"], ["status", "Мій тариф"], ["help", "Допомога"]],
  en: [["start", "Main menu"], ["subject", "📚 Pick a subject (own chat)"], ["quiz", "🧠 Test on any topic"], ["mytests", "🗂 My tests"],
    ["learn", "📖 Textbook page → notes & test"], ["oral", "🎤 Oral answer practice"], ["words", "🔤 Vocabulary trainer"], ["book", "📚 Book summary"], ["schedule", "🗓 School timetable"], ["template", "📷 Teacher's layout sample"], ["why", "🤔 Explain test mistakes"], ["hw", "📝 Homework for tomorrow"], ["duel", "⚔️ Duel a friend"], ["daily", "🌅 Problem of the day"], ["formulas", "📐 Formula sheet"], ["report", "📊 Weekly report"],
    ["teacher", "👩‍🏫 Class test"], ["classes", "📋 Class & duel results"], ["parent", "👨‍👩‍👧 Reports to parents"], ["note", "📌 Save a note"], ["notes", "📌 My notes"], ["dark", "🌙 Dark graphs"], ["review", "🔁 Review mistakes"], ["mock", "🎯 Mock exam"], ["plan", "📅 Study plan"],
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
  // Расписание (wrangler.jsonc → triggers.crons): утром — задача дня; вечером — домашка, план, ошибки, серия; в воскресенье — недельный отчёт.
  async scheduled(event, env, ctx) {
    const reg = registry(env);
    if (event.cron === "0 6 * * *") {
      ctx.waitUntil(reg.morning().then((n) => console.log("day task queued:", n)));
      return;
    }
    ctx.waitUntil((async () => {
      console.log("daily reminders queued:", await reg.daily());
      if (new Date().getUTCDay() === 0) console.log("weekly reports queued:", await reg.weekly());
    })());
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
