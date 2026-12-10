/**
 * Telegram-бот для решения задач и разбора чертежей на Cloudflare Workers + Workers AI (бесплатно).
 *
 * Как это работает:
 *   Telegram -> POST /webhook -> Worker сразу отвечает 200 и передаёт сообщение
 *   в Durable Object этого чата. Durable Object ставит сообщение в очередь и
 *   обрабатывает его в alarm() (до 15 минут на задачу), спрашивает модель Workers AI и
 *   отправляет ответ. Там же хранится история диалога.
 *
 * Секреты (Settings -> Variables and Secrets в панели Cloudflare):
 *   TELEGRAM_BOT_TOKEN  — токен от @BotFather
 * Необязательная переменная:
 *   ALLOWED_USERS       — Telegram ID через запятую (пусто = доступ у всех)
 *
 * После добавления секретов один раз откройте https://<worker>.workers.dev/setup
 */

import { DurableObject } from "cloudflare:workers";
import APP_HTML from "./app.html";

// Модели Workers AI: основная понимает изображения; запасная — если основная недоступна.
const MODELS = ["@cf/meta/llama-4-scout-17b-16e-instruct", "@cf/mistralai/mistral-small-3.1-24b-instruct"];
const MAX_HISTORY = 20; // сообщений в памяти
const MAX_TOKENS = 4096;
const TG_LIMIT = 4000;
const MAX_IMAGE_BYTES = 8 * 1024 * 1024;
const IMAGE_TYPES = new Set(["image/jpeg", "image/png", "image/gif", "image/webp"]);

const SYSTEM_PROMPT = `Ты — помощник-инженер в Telegram. Решаешь задачи и разбираешь чертежи.

Что ты делаешь:
- Решаешь задачи по математике, физике, теоретической механике, сопромату, строительной механике, начертательной геометрии, инженерной графике, электротехнике.
- Читаешь чертежи (строительные, машиностроительные, планы, разрезы, узлы, схемы): определяешь размеры, масштаб, обозначения, материалы; находишь ошибки и несоответствия ГОСТ/ДСТУ/СНиП/ЕСКД; считаешь площади, объёмы, количество материалов.
- Если на изображении задача — переписываешь условие, затем решаешь.

Как отвечаешь:
- На языке пользователя (русский или украинский).
- Решение пошагово: Дано → Найти → Решение → Ответ. Формулы пиши простым текстом (например: S = a * b = 3 * 4 = 12 м²), без LaTeX, без markdown-таблиц, без ** и #.
- Указывай единицы измерения и проверяй размерность.
- Если что-то на чертеже не читается или данных не хватает — прямо скажи, какие допущения ты сделал или что нужно уточнить.
- Считай аккуратно и перепроверяй арифметику в конце.
- Будь кратким: Telegram — не место для длинных эссе.`;

const HELP_TEXT =
  "Привет! Я решаю задачи и разбираю чертежи.\n\n" +
  "• Напишите условие задачи текстом\n" +
  "• Или пришлите фото / скан чертежа или задачи (можно с подписью — что нужно сделать)\n" +
  "• PDF тоже подойдёт — отправьте как файл\n" +
  "• Лучше качество: отправляйте чертёж «как файл», без сжатия\n\n" +
  "Я помню диалог — можно задавать уточняющие вопросы.\n" +
  "/new — начать новую задачу";

// ---------- Telegram API ----------

async function tg(env, method, body) {
  const res = await fetch(`https://api.telegram.org/bot${env.TELEGRAM_BOT_TOKEN}/${method}`, {
    method: "POST",
    headers: { "content-type": "application/json" },
    body: JSON.stringify(body),
  });
  const data = await res.json();
  if (!data.ok) console.error(`Telegram ${method} failed:`, data.description);
  return data;
}

async function sendLong(env, chatId, text) {
  while (text.length > 0) {
    let cut = text.length;
    if (text.length > TG_LIMIT) {
      cut = text.lastIndexOf("\n", TG_LIMIT);
      if (cut < TG_LIMIT / 2) cut = TG_LIMIT;
    }
    await tg(env, "sendMessage", { chat_id: chatId, text: text.slice(0, cut) });
    text = text.slice(cut).replace(/^\n+/, "");
  }
}

async function downloadBase64(env, fileId) {
  const info = await tg(env, "getFile", { file_id: fileId });
  if (!info.ok) throw new Error("getFile failed");
  const res = await fetch(`https://api.telegram.org/file/bot${env.TELEGRAM_BOT_TOKEN}/${info.result.file_path}`);
  const buf = await res.arrayBuffer();
  const bytes = new Uint8Array(buf);
  let binary = "";
  for (let i = 0; i < bytes.length; i += 0x8000) {
    binary += String.fromCharCode.apply(null, bytes.subarray(i, i + 0x8000));
  }
  return { data: btoa(binary), size: bytes.length, buf };
}

// Секрет для заголовка вебхука выводим из токена бота — отдельный секрет не нужен.
async function webhookSecret(env) {
  const hash = await crypto.subtle.digest("SHA-256", new TextEncoder().encode("webhook:" + env.TELEGRAM_BOT_TOKEN));
  return [...new Uint8Array(hash)].map((b) => b.toString(16).padStart(2, "0")).join("").slice(0, 48);
}

// ---------- ИИ ----------

async function runModel(env, messages) {
  let lastError;
  for (const model of MODELS) {
    try {
      const r = await env.AI.run(model, { messages, max_tokens: MAX_TOKENS, temperature: 0.2 });
      const text = (r?.response ?? r?.choices?.[0]?.message?.content ?? "").toString().trim();
      if (text) return text;
      lastError = new Error(`empty response from ${model}: ${JSON.stringify(r).slice(0, 300)}`);
    } catch (e) {
      lastError = e;
    }
    console.error("model failed", model, lastError?.message);
  }
  throw lastError;
}

// ---------- Мини-приложение ----------

async function hmac(key, data) {
  const k = await crypto.subtle.importKey("raw", typeof key === "string" ? new TextEncoder().encode(key) : key,
    { name: "HMAC", hash: "SHA-256" }, false, ["sign"]);
  return new Uint8Array(await crypto.subtle.sign("HMAC", k, new TextEncoder().encode(data)));
}

// Проверка подписи initData от Telegram: https://core.telegram.org/bots/webapps#validating-data-received-via-the-mini-app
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

function allowedUser(env, userId) {
  const list = (env.ALLOWED_USERS || "").split(",").map((s) => s.trim()).filter(Boolean);
  return list.length === 0 || list.includes(String(userId));
}

async function apiSolve(request, env) {
  const body = await request.json().catch(() => ({}));
  const user = await verifyInitData(env, body.initData);
  if (!user) return Response.json({ error: "Откройте приложение из Telegram." }, { status: 401 });
  if (!allowedUser(env, user.id)) return Response.json({ error: "Доступ закрыт." }, { status: 403 });

  const history = (Array.isArray(body.messages) ? body.messages : []).slice(-MAX_HISTORY);
  if (!history.length || history[history.length - 1].role !== "user") {
    return Response.json({ error: "Пустой запрос." }, { status: 400 });
  }
  const messages = [{ role: "system", content: SYSTEM_PROMPT }];
  history.forEach((m, i) => {
    const text = String(m.text || "").slice(0, 20000);
    const role = m.role === "assistant" ? "assistant" : "user";
    const isLast = i === history.length - 1;
    if (isLast && typeof body.image === "string" && body.image.startsWith("data:image/")) {
      if (body.image.length > MAX_IMAGE_BYTES * 1.4) throw new UserError("Изображение слишком большое.");
      messages.push({ role, content: [{ type: "text", text }, { type: "image_url", image_url: { url: body.image } }] });
    } else {
      messages.push({ role, content: text });
    }
  });
  try {
    return Response.json({ answer: await runModel(env, messages) });
  } catch (e) {
    console.error("miniapp AI error", e?.stack || e);
    const limit = /limit|quota|neurons|429/i.test(String(e?.message));
    return Response.json({ error: limit ? "Дневной бесплатный лимит ИИ исчерпан. Попробуйте завтра." : "Сервис временно недоступен, попробуйте ещё раз." }, { status: 503 });
  }
}

// ---------- Worker ----------

export default {
  async fetch(request, env) {
    const url = new URL(request.url);

    if (!env.TELEGRAM_BOT_TOKEN) {
      return new Response("Добавьте секрет TELEGRAM_BOT_TOKEN в настройках Worker.", { status: 500 });
    }

    if (url.pathname === "/setup") {
      const webhook = await tg(env, "setWebhook", {
        url: `${url.origin}/webhook`,
        secret_token: await webhookSecret(env),
        allowed_updates: ["message"],
        drop_pending_updates: true,
      });
      await tg(env, "setMyCommands", {
        commands: [
          { command: "new", description: "Начать новую задачу" },
          { command: "help", description: "Как пользоваться ботом" },
        ],
      });
      await tg(env, "setChatMenuButton", {
        menu_button: { type: "web_app", text: "📐 Открыть", web_app: { url: `${url.origin}/app` } },
      });
      const me = await tg(env, "getMe", {});
      return Response.json({ webhook, bot: me.result?.username });
    }

    if (url.pathname === "/app") {
      return new Response(APP_HTML, { headers: { "content-type": "text/html; charset=utf-8" } });
    }

    if (url.pathname === "/api/solve" && request.method === "POST") {
      try {
        return await apiSolve(request, env);
      } catch (e) {
        return Response.json({ error: e instanceof UserError ? e.message : "Ошибка запроса." }, { status: 400 });
      }
    }

    if (url.pathname === "/webhook" && request.method === "POST") {
      if (request.headers.get("X-Telegram-Bot-Api-Secret-Token") !== (await webhookSecret(env))) {
        return new Response("forbidden", { status: 403 });
      }
      const update = await request.json();
      const msg = update.message;
      if (msg?.chat?.id) {
        const stub = env.CHATS.get(env.CHATS.idFromName(String(msg.chat.id)));
        await stub.enqueue(msg);
      }
      return new Response("ok");
    }

    return new Response("Бот работает.");
  },
};

// ---------- Durable Object: один на чат ----------

export class ChatSession extends DurableObject {
  constructor(ctx, env) {
    super(ctx, env);
    this.env = env;
  }

  allowed(msg) {
    const list = (this.env.ALLOWED_USERS || "").split(",").map((s) => s.trim()).filter(Boolean);
    return list.length === 0 || list.includes(String(msg.from?.id));
  }

  async enqueue(msg) {
    const chatId = msg.chat.id;
    if (!this.allowed(msg)) {
      await tg(this.env, "sendMessage", { chat_id: chatId, text: "Доступ закрыт." });
      return;
    }
    const text = (msg.text || "").trim();
    if (/^\/(start|help)\b/.test(text)) {
      await tg(this.env, "sendMessage", { chat_id: chatId, text: HELP_TEXT });
      return;
    }
    if (/^\/(new|reset)\b/.test(text)) {
      await this.ctx.storage.put("history", []);
      await tg(this.env, "sendMessage", { chat_id: chatId, text: "🆕 Начинаем заново. Присылайте задачу." });
      return;
    }

    const queue = (await this.ctx.storage.get("queue")) || [];
    queue.push(msg);
    await this.ctx.storage.put("queue", queue);
    if (queue.length > 1) {
      await tg(this.env, "sendMessage", { chat_id: chatId, text: "⏳ Принято, отвечу после предыдущей задачи." });
    }
    if ((await this.ctx.storage.getAlarm()) === null) {
      await this.ctx.storage.setAlarm(Date.now());
    }
  }

  async alarm() {
    let queue = (await this.ctx.storage.get("queue")) || [];
    while (queue.length > 0) {
      const msg = queue[0];
      try {
        await this.process(msg);
      } catch (e) {
        console.error("process failed", e?.stack || e);
        await tg(this.env, "sendMessage", { chat_id: msg.chat.id, text: "Произошла ошибка, попробуйте ещё раз." });
      }
      queue = (await this.ctx.storage.get("queue")) || [];
      queue.shift();
      await this.ctx.storage.put("queue", queue);
    }
  }

  // Превращает входящее сообщение Telegram в запись истории (или текст ошибки).
  parseMessage(msg) {
    const caption = msg.caption || "Разбери это и реши задачу / проанализируй чертёж.";
    if (msg.photo?.length) {
      const p = msg.photo[msg.photo.length - 1];
      return { entry: { role: "user", text: caption, file: { id: p.file_id, mime: "image/jpeg" } } };
    }
    if (msg.document) {
      const d = msg.document;
      if (d.file_size > 20 * 1024 * 1024) return { error: "Файл больше 20 МБ — Telegram не даёт боту его скачать." };
      if (IMAGE_TYPES.has(d.mime_type) || d.mime_type === "application/pdf") {
        return { entry: { role: "user", text: caption, file: { id: d.file_id, mime: d.mime_type, name: d.file_name || "file.pdf" } } };
      }
      return { error: "Поддерживаются изображения (JPG, PNG, WEBP, GIF) и PDF. Чертёж из DWG/DXF сохраните в PNG." };
    }
    if (msg.text) return { entry: { role: "user", text: msg.text } };
    return { error: "Пришлите текст задачи, фото или PDF." };
  }

  // PDF превращаем в текст (Workers AI toMarkdown). Графику из PDF модель не увидит.
  async pdfToText(file) {
    const { buf } = await downloadBase64(this.env, file.id);
    const [res] = await this.env.AI.toMarkdown([{ name: file.name, blob: new Blob([buf], { type: "application/pdf" }) }]);
    const text = (res?.data || "").trim();
    if (!text) throw new UserError("Не удалось прочитать текст из PDF. Если это чертёж — пришлите его картинкой (PNG/JPG).");
    return text.slice(0, 30000);
  }

  // Собирает messages: вся история текстом, изображение — только из последнего сообщения.
  async buildMessages(history) {
    const messages = [{ role: "system", content: SYSTEM_PROMPT }];
    for (let i = 0; i < history.length; i++) {
      const h = history[i];
      const isLast = i === history.length - 1;
      if (h.role === "assistant") {
        messages.push({ role: "assistant", content: h.text });
        continue;
      }
      let text = h.text;
      if (h.pdfText) text = `Содержимое PDF «${h.file.name}»:\n${h.pdfText}\n\n${h.text}`;
      if (h.file && !h.pdfText && isLast) {
        const { data, size } = await downloadBase64(this.env, h.file.id);
        if (size > MAX_IMAGE_BYTES) throw new UserError("Изображение слишком большое. Уменьшите его и пришлите снова.");
        messages.push({
          role: "user",
          content: [
            { type: "text", text },
            { type: "image_url", image_url: { url: `data:${h.file.mime};base64,${data}` } },
          ],
        });
        continue;
      }
      if (h.file && !h.pdfText) text = `[ранее присланное изображение — уже не показано]\n${text}`;
      messages.push({ role: "user", content: text });
    }
    return messages;
  }


  async process(msg) {
    const chatId = msg.chat.id;
    const { entry, error } = this.parseMessage(msg);
    if (error) {
      await tg(this.env, "sendMessage", { chat_id: chatId, text: error });
      return;
    }

    await tg(this.env, "sendChatAction", { chat_id: chatId, action: "typing" });
    const typing = setInterval(() => tg(this.env, "sendChatAction", { chat_id: chatId, action: "typing" }), 4500);

    let answer;
    try {
      if (entry.file?.mime === "application/pdf") entry.pdfText = await this.pdfToText(entry.file);
      const history = (await this.ctx.storage.get("history")) || [];
      history.push(entry);
      answer = await runModel(this.env, await this.buildMessages(history));
      history.push({ role: "assistant", text: answer });
      while (history.length > MAX_HISTORY || (history.length && history[0].role !== "user")) history.shift();
      await this.ctx.storage.put("history", history);
    } catch (e) {
      if (e instanceof UserError) answer = e.message;
      else if (/limit|quota|neurons|429/i.test(String(e?.message))) {
        answer = "Дневной бесплатный лимит ИИ исчерпан. Попробуйте завтра.";
      } else {
        console.error("AI error", e?.stack || e);
        answer = "Сервис временно недоступен, попробуйте ещё раз.";
      }
    } finally {
      clearInterval(typing);
    }

    await sendLong(this.env, chatId, answer);
  }
}

class UserError extends Error {}
