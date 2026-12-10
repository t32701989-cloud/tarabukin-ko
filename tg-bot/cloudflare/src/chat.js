// Один Durable Object на чат: очередь заданий и история диалога.
// Каждое задание обрабатывается в отдельном вызове alarm() — так не упираемся в лимит 50 запросов на вызов.
import { DurableObject } from "cloudflare:workers";
import { solve, makeQuiz, transcribe, isLimitError } from "./ai.js";
import { tg, sendLong, downloadFile, sendBytes, sendDocGroup } from "./telegram.js";
import { extractSvgs, svgToPng, svgToDxf, sanitize } from "./svg.js";
import { t } from "./i18n.js";

const MAX_HISTORY = 20;
const MAX_IMAGE_BYTES = 8 * 1024 * 1024;
const IMAGE_TYPES = new Set(["image/jpeg", "image/png", "image/gif", "image/webp"]);
const ACTION_TEXT = { simpler: "Объясни проще, пожалуйста.", similar: "Дай похожую задачу для тренировки." };

class UserError extends Error {}

export class ChatSession extends DurableObject {
  async reset() {
    await this.ctx.storage.put("history", []);
  }

  // job: { type: "ask", msg, ctx } | { type: "action", chatId, action, ctx } | { type: "quiz", chatId, userId, topic, count, ctx }
  async enqueue(job) {
    const queue = (await this.ctx.storage.get("queue")) || [];
    queue.push(job);
    await this.ctx.storage.put("queue", queue);
    if (queue.length > 1) {
      const chatId = job.chatId ?? job.msg?.chat?.id;
      await tg(this.env, "sendMessage", { chat_id: chatId, text: t(job.ctx.lang, "busy_queue") });
    }
    if ((await this.ctx.storage.getAlarm()) === null) await this.ctx.storage.setAlarm(Date.now());
  }

  async alarm() {
    const queue = (await this.ctx.storage.get("queue")) || [];
    if (!queue.length) return;
    const job = queue[0];
    const chatId = job.chatId ?? job.msg?.chat?.id;
    try {
      if (job.type === "quiz") await this.runQuiz(job);
      else await this.process(job);
    } catch (e) {
      console.error("job failed", e?.stack || e);
      await tg(this.env, "sendMessage", { chat_id: chatId, text: t(job.ctx.lang, "error") });
    }
    const rest = ((await this.ctx.storage.get("queue")) || []).slice(1);
    await this.ctx.storage.put("queue", rest);
    if (rest.length) await this.ctx.storage.setAlarm(Date.now());
  }

  // «Печатает…» — не чаще раза в 6 с и не больше 8 раз (экономим лимит запросов).
  startTyping(chatId, action = "typing") {
    let n = 0;
    tg(this.env, "sendChatAction", { chat_id: chatId, action });
    const timer = setInterval(() => {
      if (++n >= 8) return clearInterval(timer);
      tg(this.env, "sendChatAction", { chat_id: chatId, action });
    }, 6000);
    return () => clearInterval(timer);
  }

  async parseMessage(msg, lang) {
    const caption = msg.caption || "";
    if (msg.voice || msg.audio || msg.video_note) {
      const f = msg.voice || msg.audio || msg.video_note;
      if (f.file_size > 20 * 1024 * 1024) return { error: t(lang, "file_big") };
      const { buf } = await downloadFile(this.env, f.file_id);
      const text = await transcribe(this.env, buf).catch((e) => { console.error("transcribe", e?.message); return ""; });
      if (!text) return { error: t(lang, "voice_fail") };
      await tg(this.env, "sendMessage", { chat_id: msg.chat.id, text: t(lang, "voice_heard", text) });
      return { entry: { role: "user", text } };
    }
    if (msg.photo?.length) {
      const p = msg.photo[msg.photo.length - 1];
      return { entry: { role: "user", text: caption || "Посмотри на фото и помоги с заданием.", file: { id: p.file_id, mime: "image/jpeg" } } };
    }
    if (msg.document) {
      const d = msg.document;
      if (d.file_size > 20 * 1024 * 1024) return { error: t(lang, "file_big") };
      if (IMAGE_TYPES.has(d.mime_type) || d.mime_type === "application/pdf") {
        return { entry: { role: "user", text: caption || "Посмотри на файл и помоги с заданием.", file: { id: d.file_id, mime: d.mime_type, name: d.file_name || "file.pdf" } } };
      }
      return { error: t(lang, "unsupported") };
    }
    if (msg.text) return { entry: { role: "user", text: msg.text } };
    return { error: t(lang, "unsupported") };
  }

  async pdfToText(file, lang) {
    const { buf } = await downloadFile(this.env, file.id);
    const [res] = await this.env.AI.toMarkdown([{ name: file.name, blob: new Blob([buf], { type: "application/pdf" }) }]);
    const text = (res?.data || "").trim();
    if (!text) throw new UserError(t(lang, "pdf_fail"));
    return text.slice(0, 30000);
  }

  // История текстом; изображение — только из последнего сообщения.
  async buildMessages(history, lang) {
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
        if (size > MAX_IMAGE_BYTES) throw new UserError(t(lang, "img_big"));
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

  answerButtons(lang) {
    return { inline_keyboard: [
      [{ text: t(lang, "btn_simpler"), callback_data: "act:simpler" }, { text: t(lang, "btn_similar"), callback_data: "act:similar" }],
      [{ text: t(lang, "btn_check"), callback_data: "act:check" }],
    ] };
  }

  async process(job) {
    const { ctx } = job;
    const lang = ctx.lang;
    const chatId = job.chatId ?? job.msg.chat.id;
    let entry;
    if (job.type === "action") {
      entry = { role: "user", text: ACTION_TEXT[job.action] };
    } else {
      const parsed = await this.parseMessage(job.msg, lang);
      if (parsed.error) {
        await tg(this.env, "sendMessage", { chat_id: chatId, text: parsed.error });
        return;
      }
      entry = parsed.entry;
    }

    const stopTyping = this.startTyping(chatId);
    let answer;
    try {
      if (entry.file?.mime === "application/pdf") entry.pdfText = await this.pdfToText(entry.file, lang);
      const history = (await this.ctx.storage.get("history")) || [];
      history.push(entry);
      const task = job.type === "action" ? job.action : ctx.task;
      answer = await solve(this.env, { ...ctx, task }, await this.buildMessages(history, lang));
      history.push({ role: "assistant", text: answer.slice(0, 20000) });
      while (history.length > MAX_HISTORY || (history.length && history[0].role !== "user")) history.shift();
      await this.ctx.storage.put("history", history);
    } catch (e) {
      if (e instanceof UserError) answer = e.message;
      else if (isLimitError(e)) answer = t(lang, "ai_busy");
      else {
        console.error("AI error", e?.stack || e);
        answer = t(lang, "error");
      }
      stopTyping();
      await tg(this.env, "sendMessage", { chat_id: chatId, text: answer });
      return;
    }
    stopTyping();

    const { text, svgs } = extractSvgs(answer);
    const buttons = this.answerButtons(lang);
    if (text) await sendLong(this.env, chatId, text, svgs.length ? {} : { reply_markup: buttons });
    for (let i = 0; i < Math.min(svgs.length, 2); i++) await this.sendDrawing(chatId, svgs[i], i + 1, lang);
    if (svgs.length) await tg(this.env, "sendMessage", { chat_id: chatId, text: "👇", reply_markup: buttons });
  }

  // Чертёж: PNG-картинка + файлы SVG и DXF одним альбомом.
  async sendDrawing(chatId, svgRaw, n, lang) {
    const svg = sanitize(svgRaw);
    let rendered = false;
    try {
      const png = await svgToPng(svg);
      const r = await sendBytes(this.env, "sendPhoto", "photo", chatId, png, `chertezh-${n}.png`, "image/png", t(lang, "drawing"));
      rendered = r.ok;
    } catch (e) {
      console.error("svg render failed", e?.message);
    }
    if (!rendered) await tg(this.env, "sendMessage", { chat_id: chatId, text: t(lang, "drawing_fail") });
    const files = [{ name: `chertezh-${n}.svg`, mime: "image/svg+xml", bytes: new TextEncoder().encode(svg) }];
    try {
      files.push({ name: `chertezh-${n}.dxf`, mime: "application/dxf", bytes: new TextEncoder().encode(svgToDxf(svg)) });
    } catch (e) {
      console.error("dxf failed", e?.message);
    }
    await sendDocGroup(this.env, chatId, files, t(lang, "drawing_file"));
  }

  // Тренажёр: составляем тест и отправляем его опросами-викторинами Telegram.
  async runQuiz(job) {
    const { chatId, userId, topic, count, ctx } = job;
    await tg(this.env, "sendMessage", { chat_id: chatId, text: t(ctx.lang, "quiz_wait") });
    const stopTyping = this.startTyping(chatId);
    let quiz = [];
    try {
      quiz = await makeQuiz(this.env, ctx, topic, count);
    } catch (e) {
      console.error("quiz failed", e?.message);
    }
    stopTyping();
    if (!quiz.length) {
      await tg(this.env, "sendMessage", { chat_id: chatId, text: t(ctx.lang, "quiz_fail") });
      return;
    }
    const polls = [];
    for (let i = 0; i < quiz.length; i++) {
      const q = quiz[i];
      const r = await tg(this.env, "sendPoll", {
        chat_id: chatId,
        question: `${i + 1}/${quiz.length}. ${q.question}`.slice(0, 300),
        options: q.options.map((o) => ({ text: o })),
        type: "quiz",
        correct_option_id: q.correct,
        explanation: q.explanation || undefined,
        is_anonymous: false,
      });
      if (r.ok) polls.push({ id: r.result.poll.id, correct: q.correct });
    }
    const reg = this.env.REGISTRY.get(this.env.REGISTRY.idFromName("global"));
    await reg.startQuiz(userId, chatId, polls);
  }
}
