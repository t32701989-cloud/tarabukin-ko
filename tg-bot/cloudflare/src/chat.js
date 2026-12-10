// Один Durable Object на чат: очередь вопросов и история диалога.
import { DurableObject } from "cloudflare:workers";
import { solve, isLimitError } from "./ai.js";
import { tg, sendLong, downloadFile, sendBytes } from "./telegram.js";
import { extractSvgs, svgToPng } from "./svg.js";

const MAX_HISTORY = 20;
const MAX_IMAGE_BYTES = 8 * 1024 * 1024;
const IMAGE_TYPES = new Set(["image/jpeg", "image/png", "image/gif", "image/webp"]);

class UserError extends Error {}

export class ChatSession extends DurableObject {
  async reset() {
    await this.ctx.storage.put("history", []);
  }

  async enqueue(msg, plan) {
    const queue = (await this.ctx.storage.get("queue")) || [];
    queue.push({ msg, plan });
    await this.ctx.storage.put("queue", queue);
    if (queue.length > 1) {
      await tg(this.env, "sendMessage", { chat_id: msg.chat.id, text: "⏳ Принято! Отвечу сразу после предыдущего вопроса." });
    }
    if ((await this.ctx.storage.getAlarm()) === null) await this.ctx.storage.setAlarm(Date.now());
  }

  async alarm() {
    let queue = (await this.ctx.storage.get("queue")) || [];
    while (queue.length > 0) {
      const { msg, plan } = queue[0];
      try {
        await this.process(msg, plan);
      } catch (e) {
        console.error("process failed", e?.stack || e);
        await tg(this.env, "sendMessage", { chat_id: msg.chat.id, text: "😕 Что-то пошло не так. Попробуйте ещё раз." });
      }
      queue = (await this.ctx.storage.get("queue")) || [];
      queue.shift();
      await this.ctx.storage.put("queue", queue);
    }
  }

  parseMessage(msg) {
    const caption = msg.caption || "Реши задание на фото.";
    if (msg.photo?.length) {
      const p = msg.photo[msg.photo.length - 1];
      return { entry: { role: "user", text: caption, file: { id: p.file_id, mime: "image/jpeg" } } };
    }
    if (msg.document) {
      const d = msg.document;
      if (d.file_size > 20 * 1024 * 1024) return { error: "Файл больше 20 МБ — слишком большой." };
      if (IMAGE_TYPES.has(d.mime_type) || d.mime_type === "application/pdf") {
        return { entry: { role: "user", text: caption, file: { id: d.file_id, mime: d.mime_type, name: d.file_name || "file.pdf" } } };
      }
      return { error: "Я понимаю фото (JPG, PNG) и PDF. Пришлите задание в одном из этих форматов." };
    }
    if (msg.text) return { entry: { role: "user", text: msg.text } };
    return { error: "Пришлите вопрос текстом или фото задания." };
  }

  async pdfToText(file) {
    const { buf } = await downloadFile(this.env, file.id);
    const [res] = await this.env.AI.toMarkdown([{ name: file.name, blob: new Blob([buf], { type: "application/pdf" }) }]);
    const text = (res?.data || "").trim();
    if (!text) throw new UserError("Не получилось прочитать PDF. Пришлите задание фотографией.");
    return text.slice(0, 30000);
  }

  // История текстом; изображение — только из последнего сообщения.
  async buildMessages(history) {
    const messages = [];
    for (let i = 0; i < history.length; i++) {
      const h = history[i];
      if (h.role === "assistant") {
        messages.push({ role: "assistant", content: h.text });
        continue;
      }
      let text = h.text;
      if (h.pdfText) text = `Содержимое PDF «${h.file.name}»:\n${h.pdfText}\n\n${h.text}`;
      if (h.file && !h.pdfText && i === history.length - 1) {
        const { data, size } = await downloadFile(this.env, h.file.id);
        if (size > MAX_IMAGE_BYTES) throw new UserError("Фото слишком большое. Уменьшите его и пришлите снова.");
        messages.push({ role: "user", content: [
          { type: "text", text },
          { type: "image_url", image_url: { url: `data:${h.file.mime};base64,${data}` } },
        ] });
        continue;
      }
      if (h.file && !h.pdfText) text = `[ранее присланное фото]\n${text}`;
      messages.push({ role: "user", content: text });
    }
    return messages;
  }

  async process(msg, plan) {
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
      answer = await solve(this.env, plan, await this.buildMessages(history));
      history.push({ role: "assistant", text: answer });
      while (history.length > MAX_HISTORY || (history.length && history[0].role !== "user")) history.shift();
      await this.ctx.storage.put("history", history);
    } catch (e) {
      if (e instanceof UserError) answer = e.message;
      else if (isLimitError(e)) answer = "😴 ИИ перегружен, попробуйте немного позже.";
      else {
        console.error("AI error", e?.stack || e);
        answer = "😕 Сервис временно недоступен, попробуйте ещё раз.";
      }
    } finally {
      clearInterval(typing);
    }

    const { text, svgs } = extractSvgs(answer);
    if (text) await sendLong(this.env, chatId, text);
    for (let i = 0; i < svgs.length; i++) await this.sendDrawing(chatId, svgs[i], i + 1);
  }

  // Чертёж: PNG-картинка + исходный SVG-файл для редактирования.
  async sendDrawing(chatId, svg, n) {
    await tg(this.env, "sendChatAction", { chat_id: chatId, action: "upload_photo" });
    try {
      const png = await svgToPng(svg);
      await sendBytes(this.env, "sendPhoto", "photo", chatId, png, `chertezh-${n}.png`, "image/png", "📐 Чертёж");
    } catch (e) {
      console.error("svg render failed", e?.message);
      await tg(this.env, "sendMessage", { chat_id: chatId, text: "😕 Не получилось нарисовать картинку — вот файл чертежа (откройте в браузере)." });
    }
    await sendBytes(this.env, "sendDocument", "document", chatId, new TextEncoder().encode(svg), `chertezh-${n}.svg`, "image/svg+xml",
      "Файл SVG — можно открыть в браузере, Inkscape или импортировать в AutoCAD/Компас");
  }
}
