// ИИ: бесплатный тариф — Workers AI; Pro — Claude (если есть ключ и баланс), иначе сильная модель Workers AI.
import Anthropic from "@anthropic-ai/sdk";

const SUBJECTS =
  "математика (алгебра, геометрия, высшая математика), физика, химия, биология, информатика и программирование, " +
  "русский язык, украинский язык (українська мова), английский и другие иностранные языки, русская, украинская и зарубежная литература, " +
  "история России, история Украины, всемирная история, обществознание, правоведение, гражданское образование, география, экономика, " +
  "начертательная геометрия, черчение и инженерная графика, сопромат, теоретическая механика, электротехника, строительство";

const BASE_PROMPT = `Ты — дружелюбный помощник по учёбе в Telegram. Помогаешь с любыми предметами: ${SUBJECTS}.
Разбираешь фото задач, конспектов и чертежей.

Правила:
- Объясняй просто и понятно, как хороший репетитор.
- Задачи решай по шагам: Дано → Решение → Ответ. Можно выделять главное **жирным**, заголовки не нужны.
- Формулы пиши красиво символами Unicode, а не LaTeX: x², x³, √(x+1), ½, a·b, a÷b, ≤, ≥, ≠, ≈, π, α, β, Δ, ∞, ∫, Σ, →, °. Дроби — (a + b)/(c − d). Никогда не используй \\frac, \\sqrt, $…$.
- Для сочинений, эссе, переводов — сразу давай готовый текст.
- Указывай единицы измерения. Перепроверяй вычисления.
- Если на фото несколько задач, а пользователь назвал конкретную (например «задача 4») — решай ТОЛЬКО её. Если не назвал, а задач много — перечисли их коротко и спроси, какую решить.
- Если на фото что-то не видно или данных не хватает — скажи, что именно уточнить. Не выдумывай данные.
- Начертательная геометрия и проекционное черчение: сначала перепиши исходные данные с чертежа (точки и их проекции A′, A″, оси, фигуры, размеры), затем опиши построение по шагам с этими обозначениями (линии связи, точки 1′, 2′ → 1″, 2″, конкурирующие точки для видимости). Рисуй только эпюр по этим данным, а не общую схему.

Чертежи и рисунки:
- Если просят начертить, нарисовать или построить чертёж, план, эскиз детали, схему (электрическую, узла, механизма), эпюр, график функции, геометрическую фигуру, диаграмму — нарисуй это в SVG.
- Вставь в ответ ровно один блок \`\`\`svg ... \`\`\` с полным кодом <svg>. Код не объясняй и не пиши в нём комментариев — пользователь увидит готовую картинку.
- SVG: атрибут viewBox, белый фон (<rect width="100%" height="100%" fill="white"/>), чёрные линии, без внешних ссылок, картинок, скриптов и transform у групп. Текст: font-family="sans-serif", font-size не меньше 14, подписи не налезают на линии.
- Чертёж оформляй по ЕСКД/ГОСТ: основные линии толще (2–3), размерные и выносные тонкие (1) со стрелками (marker), размеры подписаны над размерной линией в мм; осевые — штрихпунктир (stroke-dasharray="12 3 2 3"); невидимые контуры — штриховые (stroke-dasharray="6 4"). Для планов — стены, проёмы, размеры, названия помещений и площади.
- Графики: оси со стрелками и подписями, сетка, деления с числами, отмеченные ключевые точки. Координаты точек вычисляй точно по формуле и соблюдай масштаб.
- Пропорции соблюдай: масштабируй реальные размеры в координаты viewBox единым коэффициентом (1 единица = 1 мм, если влезает).
- Перед SVG коротко (1–3 строки) напиши, что изображено и в каком масштабе.`;

const LANG_RULE = {
  uk: "- Відповідай українською мовою (якщо користувач сам не пише іншою мовою). Терміни — як у шкільних підручниках України.",
  ru: "- Отвечай на русском языке (если пользователь сам не пишет на другом языке).",
  en: "- Answer in English (unless the user writes in another language).",
};

const EXAM_RULE = {
  nmt: "Пользователь готовится к НМТ (национальный мультипредметный тест Украины, бывшее ЗНО). Объясняй с опорой на программу НМТ/ЗНО, приводи примеры заданий в формате НМТ (выбор одного ответа из 4–5, на соответствие, с кратким ответом), подсказывай типичные ловушки и как сэкономить время. По украинскому языку, литературе и истории Украины — опирайся на украинскую школьную программу.",
  oge: "Пользователь готовится к ОГЭ (Россия, 9 класс). Опирайся на кодификатор и демоверсии ФИПИ, указывай номер задания ОГЭ, к которому относится тема, критерии оценивания и типичные ошибки.",
  ege: "Пользователь готовится к ЕГЭ (Россия, 11 класс). Опирайся на кодификатор и демоверсии ФИПИ, указывай номер задания ЕГЭ, первичные баллы и критерии оценивания, разбирай оформление развёрнутых ответов.",
};

const TASK_RULE = {
  simpler: "Пользователь не понял последний ответ. Объясни то же самое намного проще, как ученику младше: короткие предложения, бытовые примеры, без сложных терминов. Не повторяй старое объяснение дословно.",
  similar: "Придумай ОДНУ похожую задачу на ту же тему и того же уровня, чтобы пользователь потренировался. Дай только условие, а ответ напиши в самом конце отдельной строкой «Ответ: ||…||». Не решай её подробно.",
  check: "Пользователь прислал СВОЁ решение домашнего задания. Проверь его как учитель: найди каждую ошибку (в вычислениях, логике, оформлении, орфографии), укажи, где именно она, объясни, как правильно, и поставь итог: «Верно» / «Есть ошибки (N)». Если всё верно — похвали и скажи, что можно улучшить. Если решения на фото нет, а есть только условие — скажи об этом.",
  summary: "Сделай краткий конспект присланного материала: тема, 5–10 главных пунктов списком, ключевые определения, формулы и даты, в конце — 3 вопроса для самопроверки. Пиши сжато, чтобы удобно было повторять.",
};

function systemPrompt({ plan, lang, exam, task }) {
  const parts = [BASE_PROMPT, LANG_RULE[lang] || LANG_RULE.ru];
  if (exam && EXAM_RULE[exam]) parts.push(EXAM_RULE[exam]);
  if (task && TASK_RULE[task]) parts.push("ЗАДАНИЕ СЕЙЧАС: " + TASK_RULE[task]);
  parts.push(plan === "pro"
    ? "- Отвечай подробно: объясняй каждый шаг и почему он такой, в конце дай краткий итог."
    : "- Отвечай коротко: только главное решение и ответ, без лишних пояснений.");
  return parts.join("\n");
}

const CF_FREE = { text: ["@cf/meta/llama-4-scout-17b-16e-instruct", "@cf/mistralai/mistral-small-3.1-24b-instruct"],
  image: ["@cf/meta/llama-4-scout-17b-16e-instruct", "@cf/mistralai/mistral-small-3.1-24b-instruct"] };
const CF_PRO = { text: ["@cf/openai/gpt-oss-120b", "@cf/meta/llama-4-scout-17b-16e-instruct"],
  image: ["@cf/meta/llama-4-scout-17b-16e-instruct", "@cf/mistralai/mistral-small-3.1-24b-instruct"] };

const CLAUDE_MODEL = "claude-opus-5-5";
let claudeDownUntil = 0; // если у Claude нет баланса — не пробуем его какое-то время

function extractText(r) {
  if (!r) return "";
  if (typeof r === "string") return r;
  if (typeof r.response === "string") return r.response;
  if (r.response && typeof r.response === "object") return JSON.stringify(r.response);
  if (r.choices?.[0]?.message?.content) return r.choices[0].message.content;
  if (Array.isArray(r.output)) {
    // формат Responses API (gpt-oss)
    return r.output
      .filter((o) => o.type === "message")
      .flatMap((o) => o.content || [])
      .map((c) => c.text || "")
      .join("");
  }
  return r.output_text || "";
}

async function runCloudflare(env, models, system, messages, maxTokens) {
  const full = [{ role: "system", content: system }, ...messages];
  let lastError;
  for (const model of models) {
    try {
      const r = await env.AI.run(model, { messages: full, max_tokens: maxTokens, temperature: 0.2 });
      const text = extractText(r).trim();
      if (text) return text;
      lastError = new Error(`empty response from ${model}: ${JSON.stringify(r).slice(0, 300)}`);
    } catch (e) {
      lastError = e;
    }
    console.error("model failed", model, lastError?.message);
  }
  throw lastError;
}

// Переводит сообщения из формата OpenAI (image_url с data:URL) в формат Claude.
function toClaude(messages) {
  return messages.map((m) => {
    if (typeof m.content === "string") return { role: m.role, content: m.content };
    return {
      role: m.role,
      content: m.content.map((c) => {
        if (c.type !== "image_url") return c;
        const [meta, data] = c.image_url.url.split(",");
        return { type: "image", source: { type: "base64", media_type: meta.slice(5).split(";")[0], data } };
      }),
    };
  });
}

async function runClaude(env, system, messages) {
  const client = new Anthropic({ apiKey: env.ANTHROPIC_API_KEY });
  const response = await client.beta.messages
    .stream({
      model: CLAUDE_MODEL,
      max_tokens: 16000,
      system,
      messages: toClaude(messages),
      thinking: { type: "adaptive" },
      output_config: { effort: "medium" },
      // При отказе модели запрос автоматически повторяется на запасной модели.
      betas: ["server-side-fallback-2026-07-01"],
      fallbacks: "default",
    })
    .finalMessage();
  if (response.stop_reason === "refusal") return "Не могу помочь с этим запросом. Попробуйте переформулировать.";
  return response.content.filter((b) => b.type === "text").map((b) => b.text).join("").trim();
}

async function tryClaude(env, system, messages) {
  if (!env.ANTHROPIC_API_KEY || Date.now() < claudeDownUntil) return null;
  try {
    return (await runClaude(env, system, messages)) || null;
  } catch (e) {
    console.error("Claude failed, using Workers AI:", e?.message);
    // Нет баланса / неверный ключ — не дёргаем Claude 10 минут.
    if (e instanceof Anthropic.AuthenticationError || /credit balance/i.test(e?.message || "")) {
      claudeDownUntil = Date.now() + 10 * 60 * 1000;
    }
    return null;
  }
}

const DESCRIBE_PROMPT = `Ты — внимательный ассистент, который переписывает содержимое изображения для другого специалиста, который картинку не видит.
Ничего не решай. Перепиши максимально точно и полно:
1) Весь текст дословно (условия задач, номера, подписи).
2) Если это чертёж, эпюр, схема или график: перечисли все элементы — точки и их обозначения (A', A'', B', 1, 2…), линии, оси (x, y, z), окружности, многоугольники, размеры и числа, углы, штриховку. Для каждого элемента укажи примерное положение (слева/справа, выше/ниже оси x, через какие точки проходит, что с чем пересекается) и, если можно, примерные координаты в долях ширины/высоты.
3) Если на изображении несколько задач (клетки, номера) — опиши каждую клетку отдельно с её номером.
4) Если это рукописное решение — перепиши его построчно, ничего не исправляя.
5) Если что-то неразборчиво — так и напиши.`;

// Заменяет изображения в последнем сообщении их подробным текстовым описанием.
async function describeImages(env, messages) {
  const last = messages[messages.length - 1];
  const textPart = last.content.filter((c) => c.type === "text").map((c) => c.text).join("\n");
  const desc = await runCloudflare(env, CF_PRO.image, DESCRIBE_PROMPT,
    [{ role: "user", content: [...last.content.filter((c) => c.type === "image_url"),
      { type: "text", text: `Пользователь спрашивает: «${textPart}». Перепиши всё с изображения, особенно то, что относится к этому вопросу.` }] }],
    3000);
  return [...messages.slice(0, -1), { role: "user", content:
    `Пользователь прислал фото. Вот подробное описание того, что на нём (сделано другим ассистентом, рисунок ты не видишь):\n\n${desc}\n\nВопрос пользователя: ${textPart}` }];
}

/**
 * ctx: { plan: "free"|"pro", lang, exam, task: null|"simpler"|"similar"|"check"|"summary" }
 * messages — история [{role, content}], content — строка или [{type:"text"}, {type:"image_url"}].
 */
export async function solve(env, ctx, messages) {
  const system = systemPrompt(ctx);
  const hasImage = messages.some((m) => Array.isArray(m.content) && m.content.some((c) => c.type === "image_url"));
  if (ctx.plan === "pro") {
    const claude = await tryClaude(env, system, messages);
    if (claude) return claude;
    if (!hasImage) return runCloudflare(env, CF_PRO.text, system, messages, 4096);
    // Pro с фото без Claude: 1) модель со зрением выписывает всё с картинки, 2) сильная модель решает по этим данным.
    try {
      return await runCloudflare(env, CF_PRO.text, system, await describeImages(env, messages), 6000);
    } catch (e) {
      console.error("pro two-step failed, single model:", e?.message);
      return runCloudflare(env, CF_PRO.image, system, messages, 4096);
    }
  }
  return runCloudflare(env, hasImage ? CF_FREE.image : CF_FREE.text, system, messages, 3000);
}

// ---------- Тесты (тренажёр) ----------

function parseQuiz(text) {
  const raw = text.replace(/```(?:json)?/g, "");
  const start = raw.indexOf("["), end = raw.lastIndexOf("]");
  if (start < 0 || end < start) return [];
  let arr;
  try { arr = JSON.parse(raw.slice(start, end + 1)); } catch { return []; }
  const clip = (s, n) => String(s ?? "").trim().slice(0, n);
  return (Array.isArray(arr) ? arr : [])
    .map((q) => ({
      question: clip(q.question ?? q.q, 290),
      options: (q.options || []).map((o) => clip(o, 95)).filter(Boolean).slice(0, 6),
      correct: Number(q.correct ?? q.answer ?? 0),
      explanation: clip(q.explanation ?? q.explain, 190),
    }))
    .filter((q) => q.question && q.options.length >= 2 && q.correct >= 0 && q.correct < q.options.length
      && new Set(q.options).size === q.options.length);
}

export async function makeQuiz(env, { plan, lang, exam }, topic, count) {
  const langName = { uk: "українською мовою", ru: "на русском языке", en: "in English" }[lang] || "на русском языке";
  const system =
    `Ты составляешь тренировочные тесты для учеников. Пиши ${langName}.` +
    (exam && EXAM_RULE[exam] ? `\n${EXAM_RULE[exam]} Задания делай в формате этого экзамена.` : "") +
    `\nВерни ТОЛЬКО JSON-массив из ${count} объектов без пояснений:` +
    `\n[{"question": "текст вопроса (до 250 символов)", "options": ["вариант 1", "вариант 2", "вариант 3", "вариант 4"], "correct": 0, "explanation": "короткое объяснение верного ответа (до 180 символов)"}]` +
    `\n"correct" — индекс правильного варианта с нуля. Варианты короткие (до 90 символов), правдоподобные, ровно один верный. Перемешивай позицию верного ответа. Формулы символами Unicode (x², √, π), без LaTeX. Проверь каждый ответ дважды.`;
  const messages = [{ role: "user", content: `Тема: ${topic}\nСоставь ${count} вопросов разной сложности.` }];
  let text = plan === "pro" ? await tryClaude(env, system, messages) : null;
  if (!text) text = await runCloudflare(env, plan === "pro" ? CF_PRO.text : CF_FREE.text, system, messages, 3500);
  let quiz = parseQuiz(text);
  if (quiz.length < Math.min(3, count)) {
    // вторая попытка на другой модели
    text = await runCloudflare(env, [...CF_FREE.text].reverse(), system, messages, 3500);
    quiz = parseQuiz(text);
  }
  return quiz.slice(0, count);
}

// ---------- Голос ----------

export async function transcribe(env, buf) {
  const bytes = new Uint8Array(buf);
  let bin = "";
  for (let i = 0; i < bytes.length; i += 0x8000) bin += String.fromCharCode.apply(null, bytes.subarray(i, i + 0x8000));
  try {
    const r = await env.AI.run("@cf/openai/whisper-large-v3-turbo", { audio: btoa(bin) });
    if (r?.text?.trim()) return r.text.trim();
  } catch (e) {
    console.error("whisper turbo failed", e?.message);
  }
  const r = await env.AI.run("@cf/openai/whisper", { audio: [...bytes] });
  return (r?.text || "").trim();
}

export function isLimitError(e) {
  return /limit|quota|neurons|429/i.test(String(e?.message));
}
