// Один Durable Object на чат: очередь заданий и история диалога.
// Каждое задание обрабатывается в отдельном вызове alarm() — так не упираемся в лимит 50 запросов на вызов.
import { DurableObject } from "cloudflare:workers";
import { solve, makeQuiz, makeCards, makePlan, speak, transcribe, isLimitError, listTasks, quizFromText } from "./ai.js";
import { makeDocx } from "./docx.js";
import { tg, sendLong, downloadFile, sendBytes, sendDocGroup } from "./telegram.js";
import { extractSvgs, svgToPng, svgToDxf, sanitize, darkSvg } from "./svg.js";
import { expandPlots, parseSpec, plotSvg } from "./plot.js";
import { makePdf } from "./pdf.js";
import { t, date } from "./i18n.js";

const escHtml = (s) => String(s).replace(/&/g, "&amp;").replace(/</g, "&lt;").replace(/>/g, "&gt;");
const registry = (env) => env.REGISTRY.get(env.REGISTRY.idFromName("global"));

const MAX_HISTORY = 20;
const MAX_IMAGE_BYTES = 8 * 1024 * 1024;
const IMAGE_TYPES = new Set(["image/jpeg", "image/png", "image/gif", "image/webp"]);
const ACTION_TEXT = { simpler: "Объясни проще, пожалуйста.", similar: "Дай похожую задачу для тренировки.",
  kid: "Объясни это как для 5 класса.", uni: "Объясни это на уровне студента." };
// В подписи уже указано, какую задачу решать, — список задач не нужен.
const NAMES_TASK = /\d|№|#|задач|завдан|упр|вправ|task|exercise|все|всі|all/i;

let botName = null;
async function botUsername(env) {
  if (!botName) botName = (await tg(env, "getMe", {})).result?.username || "qarek_bot";
  return botName;
}

class UserError extends Error {}

export class ChatSession extends DurableObject {
  // У каждого предмета своя история: ключ history:<предмет>; без предмета — "history".
  async histKey() {
    const subj = await this.ctx.storage.get("subject");
    return subj ? `history:${subj}` : "history";
  }

  async reset() {
    await this.ctx.storage.put(await this.histKey(), []);
    await this.clearQueue();
  }

  async getSubject() {
    return (await this.ctx.storage.get("subject")) || null;
  }

  // Переключить предмет; вернуть, сколько сообщений уже есть в этом чате.
  async setSubject(subject) {
    if (subject) await this.ctx.storage.put("subject", subject);
    else await this.ctx.storage.delete("subject");
    return ((await this.ctx.storage.get(await this.histKey())) || []).length;
  }

  // job: { type: "ask", msg, ctx } | { type: "action", chatId, action, ctx } | { type: "quiz", chatId, userId, topic, count, ctx }
  //    | { type: "review" | "plan" | "cards" | "plot", chatId, userId, text?, ctx }
  async enqueue(job) {
    let queue = ((await this.ctx.storage.get("queue")) || []).filter((j) => j && j.ctx && (!j.ts || Date.now() - j.ts < 15 * 60 * 1000));
    job.ts = Date.now();
    queue.push(job);
    await this.ctx.storage.put("queue", queue);
    if (queue.length > 1) {
      const chatId = job.chatId ?? job.msg?.chat?.id;
      await tg(this.env, "sendMessage", { chat_id: chatId, text: t(job.ctx.lang, "busy_queue") });
    }
    if ((await this.ctx.storage.getAlarm()) === null) await this.ctx.storage.setAlarm(Date.now());
  }

  async alarm() {
    let queue = (await this.ctx.storage.get("queue")) || [];
    // Старые или битые задания (без ctx, старше 15 минут) выбрасываем, чтобы очередь не застревала.
    const fresh = queue.filter((j) => j && j.ctx && (!j.ts || Date.now() - j.ts < 15 * 60 * 1000));
    if (fresh.length !== queue.length) { queue = fresh; await this.ctx.storage.put("queue", queue); }
    if (!queue.length) return;
    const job = queue[0];
    const chatId = job.chatId ?? job.msg?.chat?.id;
    try {
      if (job.type === "quiz") await this.runQuiz(job);
      else if (job.type === "challenge") await this.runChallenge(job);
      else if (job.type === "review") await this.runReview(job);
      else if (job.type === "plan") await this.runPlan(job);
      else if (job.type === "cards") await this.runCards(job, job.text);
      else if (job.type === "plot") await this.runPlot(job);
      else if (job.type === "words") await this.runWords(job);
      else if (job.type === "action" && ["pdf", "cards", "tts", "docx", "aquiz"].includes(job.action)) await this.runAnswerTool(job);
      else await this.process(job);
    } catch (e) {
      console.error("job failed", e?.stack || e);
      try { await tg(this.env, "sendMessage", { chat_id: chatId, text: t(job.ctx?.lang || "ru", "error") }); } catch {}
    } finally {
      // Задание снимается с очереди всегда, даже если упало.
      const rest = ((await this.ctx.storage.get("queue")) || []).slice(1);
      await this.ctx.storage.put("queue", rest);
      if (rest.length) await this.ctx.storage.setAlarm(Date.now());
    }
  }

  // Сброс очереди (команда /new и смена предмета).
  async clearQueue() {
    await this.ctx.storage.put("queue", []);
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

  answerButtons(lang, group) {
    const rows = [[{ text: t(lang, "btn_simpler"), callback_data: "act:simpler" }, { text: t(lang, "btn_similar"), callback_data: "act:similar" }]];
    if (group) return { inline_keyboard: rows };
    rows.push([{ text: t(lang, "btn_kid"), callback_data: "act:kid" }, { text: t(lang, "btn_uni"), callback_data: "act:uni" }]);
    rows.push([{ text: t(lang, "btn_aquiz"), callback_data: "act:aquiz" }, { text: t(lang, "btn_check"), callback_data: "act:check" }]);
    rows.push([{ text: t(lang, "btn_pdf"), callback_data: "act:pdf" }, { text: t(lang, "btn_docx"), callback_data: "act:docx" }]);
    rows.push(lang === "en"
      ? [{ text: t(lang, "btn_cards"), callback_data: "act:cards" }, { text: t(lang, "btn_tts"), callback_data: "act:tts" }]
      : [{ text: t(lang, "btn_cards"), callback_data: "act:cards" }]);
    return { inline_keyboard: rows };
  }

  async process(job) {
    const { ctx } = job;
    const lang = ctx.lang;
    const chatId = job.chatId ?? job.msg.chat.id;
    let entry;
    if (job.type === "action") {
      entry = { role: "user", text: ACTION_TEXT[job.action] };
    } else if (job.type === "page") {
      // выбрана задача со страницы
      const page = await this.ctx.storage.get("page");
      if (!page || Date.now() - page.ts > 24 * 3600 * 1000) { await tg(this.env, "sendMessage", { chat_id: chatId, text: t(lang, "page_gone") }); return; }
      const item = job.n === "all" ? null : page.tasks[Number(job.n)];
      const what = item ? `Реши ТОЛЬКО задание ${item.n}${item.text ? ` («${item.text}»)` : ""} с этого фото. Остальные не решай.`
        : `Реши по порядку все задания с этого фото: ${page.tasks.map((x) => x.n).join(", ")}. Каждое — с заголовком «Задание N».`;
      entry = { role: "user", text: `${page.caption ? page.caption + "\n" : ""}${what}`, file: page.file };
    } else {
      const parsed = await this.parseMessage(job.msg, lang);
      if (parsed.error) {
        await tg(this.env, "sendMessage", { chat_id: chatId, text: parsed.error });
        return;
      }
      entry = parsed.entry;
      // Фото страницы без номера задачи — сначала спрашиваем, какую решать.
      if (entry.file && entry.file.mime !== "application/pdf" && !ctx.group && !ctx.task && !NAMES_TASK.test(job.msg.caption || "")) {
        if (await this.offerPageTasks(chatId, entry, job.msg.caption || "", lang)) return;
      }
    }

    const stopTyping = this.startTyping(chatId);
    let answer;
    try {
      if (entry.file?.mime === "application/pdf") entry.pdfText = await this.pdfToText(entry.file, lang);
      const hk = await this.histKey();
      const subject = (await this.getSubject()) || undefined;
      const history = (await this.ctx.storage.get(hk)) || [];
      history.push(entry);
      const task = job.type === "action" ? job.action : ctx.task;
      const notes = ctx.uid && !ctx.group ? await registry(this.env).getNotes(ctx.uid, subject).catch(() => []) : [];
      answer = await solve(this.env, { ...ctx, task, subject, notes }, await this.buildMessages(history, lang));
      history.push({ role: "assistant", text: answer.slice(0, 20000) });
      while (history.length > MAX_HISTORY || (history.length && history[0].role !== "user")) history.shift();
      await this.ctx.storage.put(hk, history);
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

    const { text, svgs } = extractSvgs(expandPlots(answer, lang));
    const task = job.type === "action" ? job.action : ctx.task;
    const buttons = task === "oral" ? { inline_keyboard: [[{ text: t(lang, "btn_oral_stop"), callback_data: "oraloff" }]] } : this.answerButtons(lang, ctx.group);
    if (text) await sendLong(this.env, chatId, text, svgs.length ? {} : { reply_markup: buttons });
    for (let i = 0; i < Math.min(svgs.length, 2); i++) await this.sendDrawing(chatId, svgs[i], i + 1, lang, ctx.dark);
    if (svgs.length) await tg(this.env, "sendMessage", { chat_id: chatId, text: "👇", reply_markup: buttons });
    // параграф — сразу тест по конспекту
    if (task === "learn") {
      await tg(this.env, "sendMessage", { chat_id: chatId, text: t(lang, "learn_quiz") });
      await this.quizFromAnswer(chatId, ctx, answer, job.msg?.caption || job.msg?.text || t(lang, "learn_topic"));
    }
    // справочник формул — сразу и PDF
    if (ctx.task === "formulas") {
      try {
        const pdf = await answerPdf(answer, job.msg?.text || "", lang);
        await sendBytes(this.env, "sendDocument", "document", chatId, pdf, "formuly.pdf", "application/pdf", t(lang, "pdf_caption"));
      } catch (e) { console.error("formulas pdf", e?.message); }
    }
  }

  // Ищем задачи на фото; если их несколько — кнопки «какую решить». true — если спросили.
  async offerPageTasks(chatId, entry, caption, lang) {
    try {
      const { data, size } = await downloadFile(this.env, entry.file.id);
      if (size > MAX_IMAGE_BYTES) return false;
      const tasks = await listTasks(this.env, `data:${entry.file.mime};base64,${data}`);
      if (tasks.length < 2) return false;
      await this.ctx.storage.put("page", { file: entry.file, caption, tasks, ts: Date.now() });
      const rows = [];
      tasks.forEach((x, i) => {
        const b = { text: `№${x.n}${x.text ? " · " + x.text : ""}`.slice(0, 40), callback_data: `pg:${i}` };
        if (!rows.length || rows[rows.length - 1].length >= 2) rows.push([b]); else rows[rows.length - 1].push(b);
      });
      rows.push([{ text: t(lang, "btn_page_all"), callback_data: "pg:all" }]);
      await tg(this.env, "sendMessage", { chat_id: chatId, text: t(lang, "page_found", tasks.length), reply_markup: { inline_keyboard: rows } });
      return true;
    } catch (e) {
      console.error("page tasks", e?.message);
      return false;
    }
  }

  // Чертёж: PNG-картинка + файлы SVG и DXF одним альбомом. График функции — только картинка.
  async sendDrawing(chatId, svgRaw, n, lang, dark = false) {
    const svg = sanitize(svgRaw);
    const view = dark ? darkSvg(svg) : svg;
    if (svg.includes('data-plot="1"')) {
      try {
        const r = await sendBytes(this.env, "sendPhoto", "photo", chatId, await svgToPng(view), `grafik-${n}.png`, "image/png", t(lang, "plot_caption"));
        if (r.ok) return;
      } catch (e) {
        console.error("plot render failed", e?.message);
      }
    }
    let rendered = false;
    try {
      const png = await svgToPng(view);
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

  // Тест из 5 вопросов строго по тексту ответа (конспекта).
  async quizFromAnswer(chatId, ctx, answer, question) {
    const stop = this.startTyping(chatId);
    let quiz = [];
    try { quiz = await quizFromText(this.env, ctx, answer, 5); } catch (e) { console.error("answer quiz", e?.message); }
    stop();
    if (!quiz.length) { await tg(this.env, "sendMessage", { chat_id: chatId, text: t(ctx.lang, "quiz_fail") }); return; }
    const topic = String(question).split("\n").find((l) => l.trim() && !/^\[/.test(l))?.trim().slice(0, 70) || t(ctx.lang, "learn_topic");
    const reg = registry(this.env);
    if (ctx.uid) await reg.saveTest(ctx.uid, topic, quiz);
    const polls = await this.sendPolls(chatId, quiz);
    if (ctx.uid) await reg.startQuiz(ctx.uid, chatId, polls, "quiz", { topic });
  }

  // Повтор слов: викторины с вариантами перевода.
  async runWords(job) {
    const { chatId, userId, ctx } = job;
    const reg = registry(this.env);
    const r = await reg.wordQuiz(userId, 10);
    if (!r.items.length) {
      await tg(this.env, "sendMessage", { chat_id: chatId, text: r.total < 4 ? t(ctx.lang, "words_few") : t(ctx.lang, "words_none_due") });
      return;
    }
    await tg(this.env, "sendMessage", { chat_id: chatId, text: t(ctx.lang, "words_start", r.items.length) });
    const polls = [];
    for (let i = 0; i < r.items.length; i++) {
      const x = r.items[i];
      const res = await tg(this.env, "sendPoll", {
        chat_id: chatId, question: `🔤 ${i + 1}/${r.items.length}. ${x.question}`.slice(0, 300),
        options: x.options.map((o) => ({ text: String(o).slice(0, 100) })), type: "quiz", correct_option_id: x.correct, is_anonymous: false,
      });
      if (res.ok) polls.push({ id: res.result.poll.id, correct: x.correct, word: x.word });
    }
    await reg.startQuiz(userId, chatId, polls, "words");
  }

  // Тренажёр: составляем тест и отправляем его опросами-викторинами Telegram.
  async runQuiz(job) {
    const { chatId, userId, topic, count, ctx, testId } = job;
    let quiz = [];
    let saved = false;
    if (testId) {
      quiz = (await registry(this.env).getTest(userId, testId))?.quiz || [];
    } else {
      await tg(this.env, "sendMessage", { chat_id: chatId, text: t(ctx.lang, "quiz_wait") });
      const stopTyping = this.startTyping(chatId);
      try {
        quiz = await makeQuiz(this.env, ctx, topic, count);
      } catch (e) {
        console.error("quiz failed", e?.message);
      }
      stopTyping();
      if (quiz.length) saved = !!(await registry(this.env).saveTest(userId, topic, quiz));
    }
    if (!quiz.length) {
      await tg(this.env, "sendMessage", { chat_id: chatId, text: t(ctx.lang, "quiz_fail") });
      return;
    }
    const polls = await this.sendPolls(chatId, quiz);
    await registry(this.env).startQuiz(userId, chatId, polls, "quiz", { topic: topic || (testId ? (await registry(this.env).getTest(userId, testId))?.topic : "") });
    if (saved && !ctx.group) await tg(this.env, "sendMessage", { chat_id: chatId, text: t(ctx.lang, "mytests_saved") });
  }

  async sendPolls(chatId, quiz) {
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
      if (r.ok) polls.push({ id: r.result.poll.id, correct: q.correct, q });
    }
    return polls;
  }

  // Дуэль / тест для класса: создать (job.create) или пройти по ссылке (job.cid).
  async runChallenge(job) {
    const { chatId, userId, ctx } = job;
    const reg = registry(this.env);
    const lang = ctx.lang;
    let c;
    if (job.create) {
      await tg(this.env, "sendMessage", { chat_id: chatId, text: t(lang, "quiz_wait") });
      const stop = this.startTyping(chatId);
      let quiz = [];
      try { quiz = await makeQuiz(this.env, ctx, job.topic, job.count); } catch (e) { console.error("challenge quiz", e?.message); }
      stop();
      if (!quiz.length) { await tg(this.env, "sendMessage", { chat_id: chatId, text: t(lang, "quiz_fail") }); return; }
      const title = String(job.topic).split("\n")[0].slice(0, 80);
      const cid = await reg.createChallenge(job.kind, userId, job.name || "🙂", title, quiz);
      const link = `https://t.me/${await botUsername(this.env)}?start=${job.kind === "class" ? "ct" : "duel"}_${cid}`;
      const shareText = t(lang, job.kind === "class" ? "class_share_text" : "duel_share_text");
      const share = `https://t.me/share/url?url=${encodeURIComponent(link)}&text=${encodeURIComponent(shareText)}`;
      if (job.kind === "class") {
        await tg(this.env, "sendMessage", { chat_id: chatId, text: t(lang, "class_ready", link, title, quiz.length), parse_mode: "HTML",
          reply_markup: { inline_keyboard: [[{ text: t(lang, "btn_share_class"), url: share }], [{ text: t(lang, "btn_results"), callback_data: `cres:${cid}` }]] } });
        return;
      }
      await tg(this.env, "sendMessage", { chat_id: chatId, text: t(lang, "duel_ready", link, title), parse_mode: "HTML",
        reply_markup: { inline_keyboard: [[{ text: t(lang, "btn_duel_share"), url: share }]] } });
      c = await reg.getChallenge(cid);
    } else {
      c = await reg.getChallenge(job.cid);
      if (!c) { await tg(this.env, "sendMessage", { chat_id: chatId, text: t(lang, "duel_gone") }); return; }
      if (c.results.some((r) => r.id === userId)) {
        await tg(this.env, "sendMessage", { chat_id: chatId, parse_mode: "HTML",
          text: c.kind === "duel" ? t(lang, "duel_board", c.topic, c.results) : t(lang, "duel_again") });
        return;
      }
      await tg(this.env, "sendMessage", { chat_id: chatId, text: c.kind === "class" ? t(lang, "class_join", c.topic) : t(lang, "duel_join", c.owner_name, c.topic), parse_mode: "HTML" });
    }
    const polls = await this.sendPolls(chatId, c.quiz);
    await reg.startQuiz(userId, chatId, polls, c.kind, { topic: c.topic, cid: c.id });
  }

  // Повтор ошибок: вопросы, в которых ошибся раньше, снова приходят викторинами.
  async runReview(job) {
    const { chatId, userId, ctx } = job;
    const reg = registry(this.env);
    const r = await reg.getReview(userId, 10);
    if (!r.items.length) {
      await tg(this.env, "sendMessage", { chat_id: chatId, text: t(ctx.lang, "review_none", r.next ? date(r.next, ctx.lang) : null) });
      return;
    }
    await tg(this.env, "sendMessage", { chat_id: chatId, text: t(ctx.lang, "review_start", r.items.length) });
    const polls = [];
    for (let i = 0; i < r.items.length; i++) {
      const m = r.items[i];
      const res = await tg(this.env, "sendPoll", {
        chat_id: chatId, question: `🔁 ${i + 1}/${r.items.length}. ${m.question}`.slice(0, 300),
        options: m.options.map((o) => ({ text: o })), type: "quiz", correct_option_id: m.correct,
        explanation: m.explanation || undefined, is_anonymous: false,
      });
      if (res.ok) polls.push({ id: res.result.poll.id, correct: m.correct, mid: m.id });
    }
    await reg.startQuiz(userId, chatId, polls, "review");
  }

  // План подготовки: ИИ выделяет дату, предмет и темы, реестр раскладывает их по дням.
  async runPlan(job) {
    const { chatId, userId, ctx, text } = job;
    await tg(this.env, "sendMessage", { chat_id: chatId, text: t(ctx.lang, "plan_wait") });
    const stop = this.startTyping(chatId);
    let plan = null;
    try {
      const p = await makePlan(this.env, ctx, text);
      if (p) plan = await registry(this.env).setPlan(userId, p);
    } catch (e) {
      console.error("plan failed", e?.message);
    }
    stop();
    if (!plan) { await tg(this.env, "sendMessage", { chat_id: chatId, text: t(ctx.lang, "plan_fail") }); return; }
    await tg(this.env, "sendMessage", {
      chat_id: chatId, parse_mode: "HTML", text: t(ctx.lang, "plan_text", plan, planList(plan, ctx.lang)),
      reply_markup: { inline_keyboard: [[{ text: t(ctx.lang, "btn_plan_delete"), callback_data: "plan:delete" }]] },
    });
  }

  // Карточки: из темы или из последнего ответа бота.
  async runCards(job, source) {
    const { chatId, ctx } = job;
    const stop = this.startTyping(chatId);
    let cards = [];
    try { cards = await makeCards(this.env, ctx, source, ctx.plan === "pro" ? 15 : 8); } catch (e) { console.error("cards failed", e?.message); }
    stop();
    if (!cards.length) { await tg(this.env, "sendMessage", { chat_id: chatId, text: t(ctx.lang, "cards_fail") }); return; }
    const blocks = cards.map((c, i) => `${i + 1}. ❓ <b>${escHtml(c.q)}</b>\n💡 <tg-spoiler>${escHtml(c.a)}</tg-spoiler>`);
    let msg = t(ctx.lang, "cards_head", cards.length);
    for (const b of blocks) {
      if (msg.length + b.length > 3800) { await tg(this.env, "sendMessage", { chat_id: chatId, text: msg, parse_mode: "HTML" }); msg = ""; }
      msg += (msg ? "\n\n" : "") + b;
    }
    if (msg) await tg(this.env, "sendMessage", { chat_id: chatId, text: msg, parse_mode: "HTML" });
  }

  // Точный график по команде /plot.
  async runPlot(job) {
    const { chatId, ctx, text } = job;
    let svg;
    try { svg = plotSvg(parseSpec(text), { sep: ctx.lang === "en" ? "," : ";" }); } catch (e) {
      await tg(this.env, "sendMessage", { chat_id: chatId, text: t(ctx.lang, "plot_fail", e.message) });
      return;
    }
    const r = await sendBytes(this.env, "sendPhoto", "photo", chatId, await svgToPng(ctx.dark ? darkSvg(svg) : svg), "grafik.png", "image/png", t(ctx.lang, "plot_caption"));
    if (!r.ok) await tg(this.env, "sendMessage", { chat_id: chatId, text: t(ctx.lang, "error") });
  }

  // Кнопки под ответом: PDF, карточки, озвучка — по последнему ответу.
  async runAnswerTool(job) {
    const { chatId, ctx, action } = job;
    const lang = ctx.lang;
    const history = (await this.ctx.storage.get(await this.histKey())) || [];
    const lastA = [...history].reverse().find((h) => h.role === "assistant");
    const lastQ = [...history].reverse().find((h) => h.role === "user");
    if (!lastA) { await tg(this.env, "sendMessage", { chat_id: chatId, text: t(lang, "nothing_yet") }); return; }
    if (action === "cards") return this.runCards(job, lastA.text);
    if (action === "aquiz") return this.quizFromAnswer(chatId, ctx, lastA.text, lastQ?.text || "");
    if (action === "docx") {
      try {
        const topic = String(lastQ?.text || "").split("\n").find((l) => l.trim() && !/^\[/.test(l))?.trim().slice(0, 70) || "";
        const doc = makeDocx({ title: topic ? `${t(lang, "pdf_title")}: ${topic}` : t(lang, "pdf_title"), subtitle: date(Date.now(), lang), text: extractSvgs(expandPlots(lastA.text, lang)).text });
        const r = await sendBytes(this.env, "sendDocument", "document", chatId, doc, "reshenie.docx",
          "application/vnd.openxmlformats-officedocument.wordprocessingml.document", t(lang, "docx_caption"));
        if (r.ok) return;
      } catch (e) { console.error("docx failed", e?.stack || e); }
      await tg(this.env, "sendMessage", { chat_id: chatId, text: t(lang, "pdf_fail") });
      return;
    }
    if (action === "tts") {
      try {
        const mp3 = await speak(this.env, extractSvgs(lastA.text).text);
        const r = await sendBytes(this.env, "sendAudio", "audio", chatId, mp3, "answer.mp3", "audio/mpeg");
        if (r.ok) return;
      } catch (e) { console.error("tts failed", e?.message); }
      await tg(this.env, "sendMessage", { chat_id: chatId, text: t(lang, "tts_fail") });
      return;
    }
    // PDF
    const stop = this.startTyping(chatId, "upload_document");
    try {
      const pdf = await answerPdf(lastA.text, lastQ?.text || "", lang);
      stop();
      const r = await sendBytes(this.env, "sendDocument", "document", chatId, pdf, "konspekt.pdf", "application/pdf", t(lang, "pdf_caption"));
      if (r.ok) return;
    } catch (e) {
      stop();
      console.error("pdf failed", e?.stack || e);
    }
    await tg(this.env, "sendMessage", { chat_id: chatId, text: t(lang, "pdf_fail") });
  }

}

export async function answerPdf(answer, question, lang) {
  const { text, svgs } = extractSvgs(expandPlots(answer, lang));
  const images = [];
  for (const svg of svgs.slice(0, 3)) { try { images.push(await svgToPng(svg)); } catch (e) { console.error("pdf svg", e?.message); } }
  const topic = String(question).split("\n").find((l) => l.trim() && !/^\[/.test(l))?.trim().slice(0, 70) || "";
  return makePdf({ title: topic ? `${t(lang, "pdf_title")}: ${topic}` : t(lang, "pdf_title"), subtitle: `${date(Date.now(), lang)} · @qarek_bot`, text, images });
}

export function planList(plan, lang) {
  const label = (x) => (x.topic === "🎯 mock" ? t(lang, "plan_mock") : x.topic === "🔁 review" ? t(lang, "plan_review") : x.topic);
  const fmt = (d) => new Date(d).toLocaleDateString({ uk: "uk-UA", ru: "ru-RU", en: "en-GB" }[lang] || "ru-RU", { day: "numeric", month: "short" });
  const items = plan.days.slice(0, 14).map((x) => `• ${fmt(x.d)} — ${escHtml(label(x))}`);
  if (plan.days.length > 14) items.push(`… +${plan.days.length - 14}`);
  return items.join("\n");
}
