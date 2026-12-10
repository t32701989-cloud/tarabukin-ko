/**
 * Telegram-бот «помощник по учёбе» на Cloudflare Workers.
 *
 *  Telegram -> POST /webhook -> команды, кнопки и оплаты обрабатываются сразу;
 *  вопросы уходят в ChatSession (очередь + история), ответ — через Workers AI / Claude.
 *  Тарифы, лимиты и настройки хранятся в Registry (один на весь бот).
 *  Мини-приложение: GET /app, API: /api/*.
 *
 * Секреты: TELEGRAM_BOT_TOKEN (обязательно), ANTHROPIC_API_KEY (необязательно, для Pro на Claude).
 * Первый, кто отправит боту /admin, становится админом.
 */

import APP_HTML from "./app.html";
import { tg, sendPhotoDataUrl } from "./telegram.js";
import { solve, isLimitError } from "./ai.js";
import { extractSvgs } from "./svg.js";
export { ChatSession } from "./chat.js";
export { Registry } from "./registry.js";

const registry = (env) => env.REGISTRY.get(env.REGISTRY.idFromName("global"));
const chat = (env, chatId) => env.CHATS.get(env.CHATS.idFromName(String(chatId)));
const fmtDate = (ms) => new Date(ms).toLocaleDateString("ru-RU", { day: "numeric", month: "long", year: "numeric" });

// ---------- Тексты и кнопки ----------

function welcomeText(st) {
  return (
    "👋 Привет! Я помогу с любой учёбой.\n\n" +
    "📚 Математика, физика, химия, биология, история, языки, литература, информатика, черчение — любые предметы.\n" +
    "📸 Можно просто сфотографировать задание.\n\n" +
    "Выберите, как пользоваться:\n\n" +
    `🆓 Бесплатно — ${st.free_daily} вопросов в день, короткие ответы.\n` +
    `⭐ Pro — без ограничений, умный ИИ и подробные объяснения каждого шага. ${st.price_stars} ⭐ или ${st.price_rub} ₽ на ${st.pro_days} дней.`
  );
}

const welcomeKeyboard = (origin) => ({
  inline_keyboard: [
    [{ text: "⭐ Купить Pro", callback_data: "buy" }],
    [{ text: "🆓 Пользоваться бесплатно", callback_data: "free" }],
    [{ text: "📱 Открыть приложение", web_app: { url: `${origin}/app` } }],
  ],
});

function proText(st) {
  return (
    "⭐ Pro-версия\n\n" +
    "✅ Без лимита вопросов\n" +
    "✅ Самый умный ИИ\n" +
    "✅ Подробные объяснения, как у репетитора\n" +
    "✅ Сложные задачи, сочинения, чертежи\n\n" +
    `Цена: ${st.price_stars} ⭐ или ${st.price_rub} ₽ за ${st.pro_days} дней.\n\nКак удобнее оплатить?`
  );
}

const proKeyboard = (st) => ({
  inline_keyboard: [
    [{ text: `⭐ Оплатить ${st.price_stars} звёзд`, callback_data: "pay_stars" }],
    ...(st.has_card ? [[{ text: `💳 Перевод ${st.price_rub} ₽ (по скриншоту)`, callback_data: "pay_card" }]] : []),
  ],
});

const HELP_TEXT =
  "Как пользоваться:\n\n" +
  "✍️ Напишите вопрос или задачу\n" +
  "📸 Или пришлите фото задания\n" +
  "💬 Можно переспросить: «объясни подробнее»\n\n" +
  "Команды:\n/new — новый вопрос (забыть прошлый)\n/pro — Pro-версия\n/status — мой тариф";

function invoiceParams(st, userId) {
  return {
    title: `Pro на ${st.pro_days} дней`,
    description: "Без лимита вопросов, самый умный ИИ и подробные объяснения.",
    payload: `pro:${userId}`,
    currency: "XTR",
    prices: [{ label: `Pro ${st.pro_days} дней`, amount: st.price_stars }],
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

// ---------- Обработка обновлений Telegram ----------

async function handleCallback(env, cq) {
  const userId = cq.from.id;
  const chatId = cq.message?.chat?.id;
  const reg = registry(env);
  const data = cq.data || "";
  await tg(env, "answerCallbackQuery", { callback_query_id: cq.id });

  if (data === "free") {
    await tg(env, "sendMessage", { chat_id: chatId, text: "👍 Отлично! Просто напишите вопрос или пришлите фото задания." });
  } else if (data === "buy") {
    const st = await reg.status(userId, cq.from);
    await tg(env, "sendMessage", { chat_id: chatId, text: proText(st), reply_markup: proKeyboard(st) });
  } else if (data === "pay_stars") {
    const st = await reg.status(userId, cq.from);
    await tg(env, "sendInvoice", { chat_id: chatId, ...invoiceParams(st, userId) });
  } else if (data === "pay_card") {
    const cfg = await reg.getConfig();
    if (!cfg.pay_details) {
      await tg(env, "sendMessage", { chat_id: chatId, text: "Оплата переводом пока недоступна. Используйте ⭐ звёзды." });
      return;
    }
    await reg.setState(userId, "awaiting_receipt");
    await tg(env, "sendMessage", {
      chat_id: chatId,
      text: `💳 Переведите ${cfg.price_rub} ₽:\n\n${cfg.pay_details}\n\n📸 После перевода пришлите сюда скриншот — Pro включится после проверки.`,
      reply_markup: { inline_keyboard: [[{ text: "Отмена", callback_data: "cancel_card" }]] },
    });
  } else if (data === "cancel_card") {
    await reg.setState(userId, null);
    await tg(env, "sendMessage", { chat_id: chatId, text: "Оплата отменена." });
  } else if (data.startsWith("ok:") || data.startsWith("no:")) {
    const cfg = await reg.getConfig();
    if (cfg.admin_id !== userId) return;
    const target = Number(data.slice(3));
    const caption = cq.message?.caption || "";
    if (data.startsWith("ok:")) {
      const until = await reg.grantPro(target, cfg.pro_days);
      await tg(env, "sendMessage", { chat_id: target, text: `🎉 Оплата подтверждена! Pro включён до ${fmtDate(until)}.\n\nЗадавайте любые вопросы 🚀` });
      await tg(env, "editMessageCaption", { chat_id: chatId, message_id: cq.message.message_id, caption: `${caption}\n\n✅ Одобрено, Pro до ${fmtDate(until)}` });
    } else {
      await reg.setState(target, null);
      await tg(env, "sendMessage", { chat_id: target, text: "❌ Оплата не подтверждена. Если это ошибка — пришлите скриншот ещё раз через /pro." });
      await tg(env, "editMessageCaption", { chat_id: chatId, message_id: cq.message.message_id, caption: `${caption}\n\n❌ Отклонено` });
    }
  }
}

async function handleAdminCommand(env, msg, text) {
  const reg = registry(env);
  const userId = msg.from.id;
  const chatId = msg.chat.id;
  const [cmd, ...args] = text.split(/\s+/);
  const rest = text.slice(cmd.length).trim();

  if (cmd === "/admin") {
    const { isAdmin, justClaimed } = await reg.claimAdmin(userId);
    if (!isAdmin) return tg(env, "sendMessage", { chat_id: chatId, text: "Эта команда только для админа." });
    const s = await reg.stats();
    const cfg = await reg.getConfig();
    return tg(env, "sendMessage", { chat_id: chatId, text:
      (justClaimed ? "👑 Теперь вы админ бота!\n\n" : "👑 Админ-панель\n\n") +
      `👥 Пользователей: ${s.users}\n⭐ С Pro сейчас: ${s.pro}\n📊 Сегодня: ${s.today_requests} вопросов от ${s.today_users} чел.\n\n` +
      `Цена: ${cfg.price_stars} ⭐ / ${cfg.price_rub} ₽ за ${cfg.pro_days} дн.\nБесплатно в день: ${cfg.free_daily}\n` +
      `Реквизиты: ${cfg.pay_details || "не заданы — оплата переводом скрыта"}\n\n` +
      "Команды:\n" +
      "/setpay текст — реквизиты для перевода (номер карты, банк, имя)\n" +
      "/setprice 150 100 — цена в звёздах и рублях\n" +
      "/setdays 30 — срок Pro в днях\n" +
      "/setfree 10 — бесплатных вопросов в день\n" +
      "/givepro ID 30 — выдать Pro на N дней\n" +
      "/takepro ID — забрать Pro" });
  }

  const cfg = await reg.getConfig();
  if (cfg.admin_id !== userId) return tg(env, "sendMessage", { chat_id: chatId, text: "Эта команда только для админа." });
  const ok = (t) => tg(env, "sendMessage", { chat_id: chatId, text: "✅ " + t });

  if (cmd === "/setpay") {
    await reg.setConfig({ pay_details: rest, pay_details_set: true });
    return ok(rest ? `Реквизиты сохранены:\n${rest}` : "Реквизиты удалены, оплата переводом скрыта.");
  }
  if (cmd === "/setprice" && args.length >= 2 && parseInt(args[0]) > 0 && parseInt(args[1]) > 0) {
    await reg.setConfig({ price_stars: parseInt(args[0]), price_rub: parseInt(args[1]) });
    return ok(`Цена: ${parseInt(args[0])} ⭐ / ${parseInt(args[1])} ₽`);
  }
  if (cmd === "/setdays" && parseInt(args[0]) > 0) {
    await reg.setConfig({ pro_days: parseInt(args[0]) });
    return ok(`Срок Pro: ${parseInt(args[0])} дней`);
  }
  if (cmd === "/setfree" && parseInt(args[0]) >= 0) {
    await reg.setConfig({ free_daily: parseInt(args[0]) });
    return ok(`Бесплатных вопросов в день: ${parseInt(args[0])}`);
  }
  if (cmd === "/givepro" && Number(args[0])) {
    const until = await reg.grantPro(Number(args[0]), parseInt(args[1]) || cfg.pro_days);
    await tg(env, "sendMessage", { chat_id: Number(args[0]), text: `🎉 Вам включён Pro до ${fmtDate(until)}!` });
    return ok(`Pro выдан до ${fmtDate(until)}`);
  }
  if (cmd === "/takepro" && Number(args[0])) {
    await reg.revokePro(Number(args[0]));
    return ok("Pro отключён");
  }
  return tg(env, "sendMessage", { chat_id: chatId, text: "Не понял команду. Отправьте /admin, чтобы увидеть список." });
}

async function handleMessage(env, msg, origin) {
  const chatId = msg.chat.id;
  const userId = msg.from?.id;
  if (!userId) return;
  const reg = registry(env);
  const text = (msg.text || "").trim();

  // Успешная оплата звёздами
  if (msg.successful_payment) {
    const st = await reg.status(userId, msg.from);
    const until = await reg.grantPro(userId, st.pro_days);
    return tg(env, "sendMessage", { chat_id: chatId, text: `🎉 Спасибо за оплату! Pro включён до ${fmtDate(until)}.\n\nЗадавайте любые вопросы 🚀` });
  }

  if (/^\/(start|menu)\b/.test(text)) {
    const st = await reg.status(userId, msg.from);
    if (st.plan === "pro") {
      return tg(env, "sendMessage", { chat_id: chatId, text: `👋 С возвращением! У вас ⭐ Pro до ${fmtDate(st.pro_until)}.\n\nПишите вопрос или присылайте фото задания.`,
        reply_markup: { inline_keyboard: [[{ text: "📱 Открыть приложение", web_app: { url: `${origin}/app` } }]] } });
    }
    return tg(env, "sendMessage", { chat_id: chatId, text: welcomeText(st), reply_markup: welcomeKeyboard(origin) });
  }
  if (/^\/help\b/.test(text)) return tg(env, "sendMessage", { chat_id: chatId, text: HELP_TEXT });
  if (/^\/(pro|buy)\b/.test(text)) {
    const st = await reg.status(userId, msg.from);
    return tg(env, "sendMessage", { chat_id: chatId, text: proText(st), reply_markup: proKeyboard(st) });
  }
  if (/^\/status\b/.test(text)) {
    const st = await reg.status(userId, msg.from);
    return tg(env, "sendMessage", { chat_id: chatId, text: st.plan === "pro"
      ? `⭐ У вас Pro до ${fmtDate(st.pro_until)}. Без ограничений!`
      : `🆓 Бесплатный тариф. Сегодня осталось вопросов: ${st.left} из ${st.free_daily}.\n\nХотите без ограничений? /pro`,
    });
  }
  if (/^\/(new|reset)\b/.test(text)) {
    await chat(env, chatId).reset();
    return tg(env, "sendMessage", { chat_id: chatId, text: "🆕 Начинаем заново. Какой вопрос?" });
  }
  if (/^\/(admin|setpay|setprice|setdays|setfree|givepro|takepro)\b/.test(text)) {
    return handleAdminCommand(env, msg, text);
  }

  // Ждём скриншот оплаты переводом
  const st = await reg.status(userId, msg.from);
  if (st.state === "awaiting_receipt" && (msg.photo || msg.document)) {
    const cfg = await reg.getConfig();
    if (!cfg.admin_id) {
      return tg(env, "sendMessage", { chat_id: chatId, text: "Админ ещё не настроен, оплату сейчас проверить нельзя." });
    }
    const fileId = msg.photo ? msg.photo[msg.photo.length - 1].file_id : msg.document.file_id;
    const r = await notifyAdminReceipt(env, cfg, msg.from, (caption, reply_markup) =>
      msg.photo
        ? tg(env, "sendPhoto", { chat_id: cfg.admin_id, photo: fileId, caption, reply_markup })
        : tg(env, "sendDocument", { chat_id: cfg.admin_id, document: fileId, caption, reply_markup }));
    if (!r.ok) return tg(env, "sendMessage", { chat_id: chatId, text: "Не удалось отправить скриншот, попробуйте ещё раз." });
    await reg.setState(userId, "receipt_sent");
    return tg(env, "sendMessage", { chat_id: chatId, text: "✅ Скриншот получен! Проверим оплату и включим Pro — обычно это недолго. Пока можно пользоваться бесплатной версией." });
  }

  if (text.startsWith("/")) return tg(env, "sendMessage", { chat_id: chatId, text: HELP_TEXT });

  // Обычный вопрос
  const c = await reg.consume(userId, msg.from);
  if (!c.ok) {
    return tg(env, "sendMessage", { chat_id: chatId,
      text: `😔 Бесплатные вопросы на сегодня закончились (${st.free_daily} в день).\n\nЗавтра снова будут бесплатные — или подключите ⭐ Pro без ограничений.`,
      reply_markup: { inline_keyboard: [[{ text: "⭐ Купить Pro", callback_data: "buy" }]] } });
  }
  await chat(env, chatId).enqueue(msg, c.plan);
  if (c.plan === "free" && c.left === 2) {
    await tg(env, "sendMessage", { chat_id: chatId, text: "ℹ️ Сегодня осталось 2 бесплатных вопроса." });
  }
}

// ---------- Мини-приложение ----------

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

  if (path === "/api/me") {
    return Response.json(await reg.status(user.id, user));
  }

  if (path === "/api/invoice") {
    const st = await reg.status(user.id, user);
    const r = await tg(env, "createInvoiceLink", invoiceParams(st, user.id));
    return r.ok ? Response.json({ link: r.result }) : Response.json({ error: "Не удалось создать счёт." }, { status: 500 });
  }

  if (path === "/api/card") {
    const cfg = await reg.getConfig();
    if (!cfg.pay_details) return Response.json({ error: "Оплата переводом пока недоступна." }, { status: 400 });
    return Response.json({ details: cfg.pay_details, price_rub: cfg.price_rub });
  }

  if (path === "/api/receipt") {
    const cfg = await reg.getConfig();
    if (!cfg.admin_id) return Response.json({ error: "Админ ещё не настроен." }, { status: 400 });
    if (typeof body.image !== "string" || !body.image.startsWith("data:image/") || body.image.length > 12e6) {
      return Response.json({ error: "Прикрепите скриншот." }, { status: 400 });
    }
    const r = await notifyAdminReceipt(env, cfg, user, (caption, markup) => sendPhotoDataUrl(env, cfg.admin_id, body.image, caption, markup));
    if (!r.ok) return Response.json({ error: "Не удалось отправить скриншот." }, { status: 500 });
    await reg.setState(user.id, "receipt_sent");
    return Response.json({ ok: true });
  }

  if (path === "/api/solve") {
    const history = (Array.isArray(body.messages) ? body.messages : []).slice(-20);
    if (!history.length || history[history.length - 1].role !== "user") {
      return Response.json({ error: "Пустой вопрос." }, { status: 400 });
    }
    const c = await reg.consume(user.id, user);
    if (!c.ok) return Response.json({ error: "limit" }, { status: 402 });
    const messages = history.map((m, i) => {
      const text = String(m.text || "").slice(0, 20000);
      const role = m.role === "assistant" ? "assistant" : "user";
      const img = i === history.length - 1 && typeof body.image === "string" && body.image.startsWith("data:image/") && body.image.length < 12e6;
      return img ? { role, content: [{ type: "text", text }, { type: "image_url", image_url: { url: body.image } }] } : { role, content: text };
    });
    try {
      const full = await solve(env, c.plan, messages);
      const { text, svgs } = extractSvgs(full);
      return Response.json({ answer: text, full, svgs, plan: c.plan, left: c.left });
    } catch (e) {
      console.error("miniapp AI error", e?.stack || e);
      return Response.json({ error: isLimitError(e) ? "ИИ перегружен, попробуйте немного позже." : "Сервис временно недоступен, попробуйте ещё раз." }, { status: 503 });
    }
  }

  return Response.json({ error: "not found" }, { status: 404 });
}

// ---------- Webhook ----------

async function webhookSecret(env) {
  const hash = await crypto.subtle.digest("SHA-256", new TextEncoder().encode("webhook:" + env.TELEGRAM_BOT_TOKEN));
  return [...new Uint8Array(hash)].map((b) => b.toString(16).padStart(2, "0")).join("").slice(0, 48);
}

async function setup(env, origin) {
  const webhook = await tg(env, "setWebhook", {
    url: `${origin}/webhook`,
    secret_token: await webhookSecret(env),
    allowed_updates: ["message", "callback_query", "pre_checkout_query"],
  });
  await tg(env, "setMyCommands", { commands: [
    { command: "start", description: "Главное меню" },
    { command: "pro", description: "⭐ Pro-версия" },
    { command: "status", description: "Мой тариф" },
    { command: "new", description: "Новый вопрос" },
    { command: "help", description: "Как пользоваться" },
  ] });
  await tg(env, "setChatMenuButton", { menu_button: { type: "web_app", text: "📱 Открыть", web_app: { url: `${origin}/app` } } });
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
        return Response.json({ error: "Ошибка сервера." }, { status: 500 });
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
