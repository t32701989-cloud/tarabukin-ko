import { mdToHtml, mdToPlain } from "./md.js";

// Обёртки над Telegram Bot API.

export async function tg(env, method, body) {
  const res = await fetch(`https://api.telegram.org/bot${env.TELEGRAM_BOT_TOKEN}/${method}`, {
    method: "POST",
    headers: { "content-type": "application/json" },
    body: JSON.stringify(body),
  });
  const data = await res.json().catch(() => ({ ok: false, description: `HTTP ${res.status}` }));
  if (!data.ok) console.error(`Telegram ${method} failed:`, data.description);
  return data;
}

// Отправка фото из data:URL (например, скриншот из мини-приложения).
export async function sendPhotoDataUrl(env, chatId, dataUrl, caption, replyMarkup) {
  const [meta, b64] = dataUrl.split(",");
  const mime = meta.slice(5).split(";")[0] || "image/jpeg";
  const bytes = Uint8Array.from(atob(b64), (c) => c.charCodeAt(0));
  const form = new FormData();
  form.append("chat_id", String(chatId));
  form.append("caption", caption);
  if (replyMarkup) form.append("reply_markup", JSON.stringify(replyMarkup));
  form.append("photo", new Blob([bytes], { type: mime }), "receipt.jpg");
  const res = await fetch(`https://api.telegram.org/bot${env.TELEGRAM_BOT_TOKEN}/sendPhoto`, { method: "POST", body: form });
  return res.json();
}

const TG_LIMIT = 3500;

// Длинный ответ: режем по абзацам, форматируем Markdown -> HTML; если HTML не принят — отправляем простым текстом.
export async function sendLong(env, chatId, text, extra = {}) {
  const parts = [];
  while (text.length > 0) {
    let cut = text.length;
    if (text.length > TG_LIMIT) {
      cut = text.lastIndexOf("\n\n", TG_LIMIT);
      if (cut < TG_LIMIT / 2) cut = text.lastIndexOf("\n", TG_LIMIT);
      if (cut < TG_LIMIT / 2) cut = TG_LIMIT;
    }
    parts.push(text.slice(0, cut));
    text = text.slice(cut).replace(/^\n+/, "");
  }
  for (let i = 0; i < parts.length; i++) {
    const more = i === parts.length - 1 ? extra : {};
    const r = await tg(env, "sendMessage", { chat_id: chatId, text: mdToHtml(parts[i]), parse_mode: "HTML", ...more });
    if (!r.ok) await tg(env, "sendMessage", { chat_id: chatId, text: mdToPlain(parts[i]), ...more });
  }
}

export async function downloadFile(env, fileId) {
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

// Отправка файла из байтов (PNG-чертёж, SVG-файл).
export async function sendBytes(env, method, field, chatId, bytes, filename, mime, caption) {
  const form = new FormData();
  form.append("chat_id", String(chatId));
  if (caption) form.append("caption", caption);
  form.append(field, new Blob([bytes], { type: mime }), filename);
  const res = await fetch(`https://api.telegram.org/bot${env.TELEGRAM_BOT_TOKEN}/${method}`, { method: "POST", body: form });
  const data = await res.json().catch(() => ({ ok: false }));
  if (!data.ok) console.error(`Telegram ${method} failed:`, data.description);
  return data;
}

// Несколько документов одним сообщением-альбомом (SVG + DXF).
export async function sendDocGroup(env, chatId, files, caption) {
  const form = new FormData();
  form.append("chat_id", String(chatId));
  const media = files.map((f, i) => ({ type: "document", media: `attach://f${i}`, ...(i === files.length - 1 && caption ? { caption } : {}) }));
  form.append("media", JSON.stringify(media));
  files.forEach((f, i) => form.append(`f${i}`, new Blob([f.bytes], { type: f.mime }), f.name));
  const res = await fetch(`https://api.telegram.org/bot${env.TELEGRAM_BOT_TOKEN}/sendMediaGroup`, { method: "POST", body: form });
  const data = await res.json().catch(() => ({ ok: false }));
  if (!data.ok) console.error("Telegram sendMediaGroup failed:", data.description);
  return data;
}
