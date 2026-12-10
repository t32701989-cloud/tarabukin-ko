/**
 * Telegram-бот для решения задач и разбора чертежей на Cloudflare Workers + Claude.
 *
 * Как это работает:
 *   Telegram -> POST /webhook -> Worker сразу отвечает 200 и передаёт сообщение
 *   в Durable Object этого чата. Durable Object ставит сообщение в очередь и
 *   обрабатывает его в alarm() (до 15 минут на задачу), спрашивает Claude и
 *   отправляет ответ. Там же хранится история диалога.
 *
 * Секреты (Settings -> Variables and Secrets в панели Cloudflare):
 *   TELEGRAM_BOT_TOKEN  — токен от @BotFather
 *   ANTHROPIC_API_KEY   — ключ Claude API
 * Необязательная переменная:
 *   ALLOWED_USERS       — Telegram ID через запятую (пусто = доступ у всех)
 *
 * После добавления секретов один раз откройте https://<worker>.workers.dev/setup
 */

import Anthropic from "@anthropic-ai/sdk";
import { DurableObject } from "cloudflare:workers";

const MODEL = "claude-opus-5-5";
const MAX_HISTORY = 20; // сообщений в памяти
const FILES_IN_CONTEXT = 2; // сколько последних вложений (чертежей) показывать модели повторно
const TG_LIMIT = 4000;
const MAX_IMAGE_BYTES = 5 * 1024 * 1024; // лимит API на одно изображение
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
  const bytes = new Uint8Array(await res.arrayBuffer());
  let binary = "";
  for (let i = 0; i < bytes.length; i += 0x8000) {
    binary += String.fromCharCode.apply(null, bytes.subarray(i, i + 0x8000));
  }
  return { data: btoa(binary), size: bytes.length };
}

// Секрет для заголовка вебхука выводим из токена бота — отдельный секрет не нужен.
async function webhookSecret(env) {
  const hash = await crypto.subtle.digest("SHA-256", new TextEncoder().encode("webhook:" + env.TELEGRAM_BOT_TOKEN));
  return [...new Uint8Array(hash)].map((b) => b.toString(16).padStart(2, "0")).join("").slice(0, 48);
}

// ---------- Worker ----------

export default {
  async fetch(request, env) {
    const url = new URL(request.url);

    if (!env.TELEGRAM_BOT_TOKEN || !env.ANTHROPIC_API_KEY) {
      return new Response("Добавьте секреты TELEGRAM_BOT_TOKEN и ANTHROPIC_API_KEY в настройках Worker.", { status: 500 });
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
      const me = await tg(env, "getMe", {});
      return Response.json({ webhook, bot: me.result?.username });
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
    this.client = new Anthropic({ apiKey: env.ANTHROPIC_API_KEY });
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
        console.error("process failed", e);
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
        return { entry: { role: "user", text: caption, file: { id: d.file_id, mime: d.mime_type } } };
      }
      return { error: "Поддерживаются изображения (JPG, PNG, WEBP, GIF) и PDF. Чертёж из DWG/DXF сохраните в PDF или PNG." };
    }
    if (msg.text) return { entry: { role: "user", text: msg.text } };
    return { error: "Пришлите текст задачи, фото или PDF." };
  }

  // Собирает messages для Claude; последние вложения скачиваются заново по file_id.
  async buildMessages(history) {
    const withFiles = history.map((h, i) => (h.file ? i : -1)).filter((i) => i >= 0).slice(-FILES_IN_CONTEXT);
    const messages = [];
    for (let i = 0; i < history.length; i++) {
      const h = history[i];
      if (h.role === "assistant") {
        messages.push({ role: "assistant", content: h.text });
        continue;
      }
      const content = [];
      if (h.file && withFiles.includes(i)) {
        const { data, size } = await downloadBase64(this.env, h.file.id);
        if (h.file.mime === "application/pdf") {
          content.push({ type: "document", source: { type: "base64", media_type: "application/pdf", data } });
        } else if (size > MAX_IMAGE_BYTES) {
          throw new UserError("Изображение больше 5 МБ. Уменьшите его или сохраните в PDF.");
        } else {
          content.push({ type: "image", source: { type: "base64", media_type: h.file.mime, data } });
        }
      } else if (h.file) {
        content.push({ type: "text", text: "[ранее присланный файл — уже не показан]" });
      }
      content.push({ type: "text", text: h.text });
      messages.push({ role: "user", content });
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

    const history = (await this.ctx.storage.get("history")) || [];
    history.push(entry);

    await tg(this.env, "sendChatAction", { chat_id: chatId, action: "typing" });
    const typing = setInterval(() => tg(this.env, "sendChatAction", { chat_id: chatId, action: "typing" }), 4500);

    let answer;
    try {
      const messages = await this.buildMessages(history);
      const response = await this.client.beta.messages
        .stream({
          model: MODEL,
          max_tokens: 32000,
          system: SYSTEM_PROMPT,
          messages,
          thinking: { type: "adaptive" },
          output_config: { effort: "high" },
          // При отказе модели запрос автоматически повторяется на запасной модели.
          betas: ["server-side-fallback-2026-07-01"],
          fallbacks: "default",
        })
        .finalMessage();

      if (response.stop_reason === "refusal") {
        answer = "Не могу помочь с этим запросом. Попробуйте переформулировать.";
      } else {
        answer = response.content.filter((b) => b.type === "text").map((b) => b.text).join("").trim();
        if (response.stop_reason === "max_tokens") answer += "\n\n(Ответ обрезан — напишите «продолжи».)";
        if (!answer) answer = "Пустой ответ, попробуйте ещё раз.";
        history.push({ role: "assistant", text: answer });
        while (history.length > MAX_HISTORY || (history.length && history[0].role !== "user")) history.shift();
        await this.ctx.storage.put("history", history);
      }
    } catch (e) {
      if (e instanceof UserError) answer = e.message;
      else if (e instanceof Anthropic.RateLimitError) answer = "Слишком много запросов. Попробуйте через минуту.";
      else if (e instanceof Anthropic.AuthenticationError) answer = "Неверный ключ Claude API — проверьте секрет ANTHROPIC_API_KEY.";
      else if (e instanceof Anthropic.BadRequestError && /credit balance/i.test(e.message)) {
        answer = "На балансе Claude API закончились деньги. Пополните его: console.anthropic.com → Billing.";
      } else if (e instanceof Anthropic.BadRequestError) {
        console.error(e);
        answer = "Не удалось обработать запрос (возможно, файл слишком большой).";
      } else {
        console.error(e);
        answer = "Сервис временно недоступен, попробуйте ещё раз.";
      }
    } finally {
      clearInterval(typing);
    }

    await sendLong(this.env, chatId, answer);
  }
}

class UserError extends Error {}
