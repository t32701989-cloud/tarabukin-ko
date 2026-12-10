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

Графики функций:
- Если нужен график функции (y = f(x)), НЕ рисуй его в SVG. Вставь блок \`\`\`plot, сервер сам построит точный график, отметит нули и точки пересечения:
\`\`\`plot
y = x^2 - 4x + 3
y = 2x - 1
x: -2..6
\`\`\`
  По одной функции на строке, до 5 функций. Степень — ^, умножение можно не писать (2x), функции: sqrt, abs, sin, cos, tg, ctg, arcsin, arctg, ln, lg, log2, exp, константы pi и e. Строка x: от..до — интервал, где видно всё важное. Можно y: от..до.
- Исследование функции, вершину параболы, нули и т.д. объясняй текстом, а картинку отдавай блоком plot.

Чертежи и рисунки:
- Если просят начертить, нарисовать или построить чертёж, план, эскиз детали, схему (электрическую, узла, механизма), эпюр, геометрическую фигуру, диаграмму — нарисуй это в SVG.
- Вставь в ответ ровно один блок \`\`\`svg ... \`\`\` с полным кодом <svg>. Код не объясняй и не пиши в нём комментариев — пользователь увидит готовую картинку.
- SVG: атрибут viewBox, белый фон (<rect width="100%" height="100%" fill="white"/>), чёрные линии, без внешних ссылок, картинок, скриптов и transform у групп. Текст: font-family="sans-serif", font-size не меньше 14, подписи не налезают на линии.
- Чертёж оформляй по ЕСКД/ГОСТ: основные линии толще (2–3), размерные и выносные тонкие (1) со стрелками (marker), размеры подписаны над размерной линией в мм; осевые — штрихпунктир (stroke-dasharray="12 3 2 3"); невидимые контуры — штриховые (stroke-dasharray="6 4"). Для планов — стены, проёмы, размеры, названия помещений и площади.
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
  check: "Пользователь прислал СВОЁ решение (часто рукописное, на фото). Проверь его как учитель ПОСТРОЧНО. Сначала перепиши решение ученика по строкам и пронумеруй их: «Строка 1: …». Затем для каждой строки поставь ✅ (верно) или ❌ и коротко объясни ошибку и как надо. Первая строка с ошибкой — самое важное: явно скажи «Ошибка в строке N», объясни, почему, и покажи, как продолжить правильно с этого места. Ошибки, которые тянутся из первой, отмечай как «следствие ошибки в строке N». В конце итог: «Верно» или «Есть ошибки (N)» и правильный ответ. Если всё верно — похвали и подскажи, что можно оформить лучше. Если решения нет, а есть только условие — скажи об этом.",
  tutor: "РЕЖИМ «ПО ШАГАМ». Не давай полное решение сразу. Объясни, с чего начать, и дай ТОЛЬКО первый шаг или наводящий вопрос, затем остановись и жди ответа ученика. Когда ученик отвечает — проверь его ответ, похвали или мягко поправь и дай следующий шаг. Полное решение показывай, только если ученик прямо попросит («покажи решение») или ошибётся на одном шаге 3 раза. Пиши коротко, 2–6 предложений за раз.",
  essay: "Пользователь прислал СОЧИНЕНИЕ, ЭССЕ, ИЗЛОЖЕНИЕ или письмо. Оцени его как экзаменатор. Если выбран экзамен — по официальным критериям этого экзамена (ЕГЭ по русскому — критерии К1–К10; ОГЭ по русскому — критерии сочинения 13.x/9.x; ЕГЭ/ОГЭ/НМТ по английскому — критерии письменной части; НМТ/ЗНО по украинскому — критерии власного висловлення), назови каждый критерий, поставь баллы и коротко объясни, почему. Если экзамен не выбран — оцени по критериям: содержание и тема, аргументы и примеры, логика и структура, речь и стиль, грамотность (орфография, пунктуация, грамматика) и поставь итоговую оценку (по 12-балльной шкале для украинского пользователя, по 5-балльной для русского, в процентах для английского). Затем выпиши ошибки списком «было → надо» и дай 3 главных совета, как улучшить. В конце — общий балл. Если правила подсчёта баллов точно не знаешь — так и скажи, что оценка примерная.",
  kid: "Объясни последний ответ так, как будто ученику 10–11 лет (5 класс): очень простые слова, короткие предложения, бытовые сравнения (пицца, деньги, лестница), без терминов или с объяснением каждого. Сохрани правильный ответ.",
  uni: "Объясни последний ответ на уровне студента вуза: строгие определения, общий метод и теория за ним, формулы в общем виде, где применяется, связь с другими темами, типичные подводные камни. Сохрани правильный ответ.",
  formulas: "Составь ШПАРГАЛКУ ФОРМУЛ по указанному предмету и классу (по школьной программе этого класса). Сгруппируй по темам с заголовками-строками (**Тема**), под каждой — список «формула — что означают буквы, единицы измерения». Только самое нужное, без решения задач. В конце 3–5 самых частых ошибок. Формулы символами Unicode.",
  learn: "Ученик прислал параграф учебника (фото или текст), чтобы выучить его. Сделай понятный конспект для запоминания: тема, 5–10 главных пунктов списком, все определения, формулы, даты и имена из текста. Ничего не добавляй от себя сверх материала. Вопросы для самопроверки НЕ пиши — тест будет отдельно.",
  why: "Ученик ошибся в тесте. Для каждого вопроса: коротко объясни, ПОЧЕМУ выбранный им ответ неверен (какую ошибку или путаницу он, скорее всего, допустил), почему правильный ответ верен, и дай простой приём, как не ошибиться в следующий раз. Без упрёков, по-дружески.",
  oral: "РЕЖИМ «УСТНЫЙ ОТВЕТ» — тренировка ответа у доски. Если ученик только назвал тему — задай ОДИН вопрос по ней, как учитель на уроке, и жди ответа. Если ученик ответил (часто это расшифровка голосового, возможны ошибки распознавания — не придирайся к ним): 1) поставь оценку (по 12-балльной шкале для украинского ученика, по 5-балльной для русского, в процентах для английского); 2) что сказано хорошо; 3) что упущено или неверно — списком; 4) образцовый ответ кратко, 4–8 предложений; 5) задай СЛЕДУЮЩИЙ вопрос по той же теме. Пиши компактно.",
  book: "Ученик просит пересказ произведения или его части (глава, том, действие). Дай: 1) краткое содержание по порядку событий (для главы — подробнее, для целой книги — по частям); 2) главные герои и их роль; 3) главная мысль, проблемы, символы; 4) 5 вопросов, которые учитель может задать на уроке, с короткими ответами. Если не уверен в содержании конкретной главы — честно скажи об этом и перескажи то, что знаешь точно. Не выдумывай события.",
  summary: "Сделай краткий конспект присланного материала: тема, 5–10 главных пунктов списком, ключевые определения, формулы и даты, в конце — 3 вопроса для самопроверки. Пиши сжато, чтобы удобно было повторять.",
};

function systemPrompt({ plan, lang, exam, task, subject, notes }) {
  const parts = [BASE_PROMPT, LANG_RULE[lang] || LANG_RULE.ru];
  if (notes?.length) parts.push(`- Что ученик просил учитывать (его заметки): ${notes.map((n) => `«${String(n).slice(0, 200)}»`).join("; ")}. Следуй этим заметкам (учебник, требования учителя, уровень).`);
  if (subject) parts.push(`- Это отдельный чат по предмету «${subject}». Отвечай как учитель этого предмета; если вопрос явно по другому предмету — всё равно помоги.`);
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
  const check = ctx.plan === "pro" && !NO_VERIFY.has(ctx.task);
  if (ctx.plan === "pro") {
    const claude = await tryClaude(env, system, messages);
    if (claude) return claude;
    if (!hasImage) {
      const a = await runCloudflare(env, CF_PRO.text, system, messages, 4096);
      return check ? verify(env, ctx.lang, messages, a) : a;
    }
    // Pro с фото без Claude: 1) модель со зрением выписывает всё с картинки, 2) сильная модель решает по этим данным.
    try {
      const described = await describeImages(env, messages);
      const a = await runCloudflare(env, CF_PRO.text, system, described, 6000);
      return check ? verify(env, ctx.lang, described, a) : a;
    } catch (e) {
      console.error("pro two-step failed, single model:", e?.message);
      return runCloudflare(env, CF_PRO.image, system, messages, 4096);
    }
  }
  return runCloudflare(env, hasImage ? CF_FREE.image : CF_FREE.text, system, messages, 3000);
}

// ---------- Перепроверка решения (Pro) ----------

const VERIFY_NOTE = {
  ok: { ru: "✔️ Ответ перепроверен.", uk: "✔️ Відповідь перевірено ще раз.", en: "✔️ Answer double-checked." },
  fixed: { ru: "🔁 При перепроверке нашлась ошибка — ответ исправлен.", uk: "🔁 Під час перевірки знайшлася помилка — відповідь виправлено.", en: "🔁 A mistake was found on re-check — the answer is corrected." },
};
const NO_VERIFY = new Set(["simpler", "summary", "tutor", "similar", "essay", "kid", "uni", "formulas", "learn", "why", "oral", "book"]);

const VERIFY_PROMPT = `Ты — строгий проверяющий учитель. Тебе дан вопрос ученика и решение, которое написал другой ассистент.
Реши задачу заново сам, независимо, и сравни: пересчитай каждое вычисление, проверь логику, формулы, единицы измерения и то, что решена именно та задача, о которой спрашивали.
Если решение полностью верно — ответь одним словом: OK
Если есть ошибка — первой строкой напиши FIXED, а дальше полностью исправленное решение в том же формате и на том же языке, что и исходное, как будто это твой первый ответ (не упоминай проверку). Блоки \`\`\`svg и \`\`\`plot перенеси без изменений.
Если задача не требует вычислений и решения (вопрос по теории, сочинение, перевод), ответь OK.`;

async function verify(env, lang, messages, answer) {
  const last = messages[messages.length - 1];
  const question = typeof last.content === "string" ? last.content : last.content.filter((c) => c.type === "text").map((c) => c.text).join("\n");
  try {
    const out = (await runCloudflare(env, CF_PRO.text, VERIFY_PROMPT,
      [{ role: "user", content: `ВОПРОС УЧЕНИКА:\n${question.slice(0, 12000)}\n\nРЕШЕНИЕ:\n${answer.slice(0, 12000)}` }], 6000)).trim();
    const l = VERIFY_NOTE.ok[lang] ? lang : "ru";
    if (/^FIXED/i.test(out)) {
      let fixed = out.replace(/^FIXED[:.\s]*/i, "").trim();
      if (fixed.length < Math.min(200, answer.length * 0.3)) return answer;
      // если проверяющий потерял чертёж — возвращаем исходный
      const blocks = answer.match(/```(?:svg|plot)[\s\S]*?```/gi) || [];
      if (blocks.length && !/```(?:svg|plot)/i.test(fixed)) fixed += "\n\n" + blocks.join("\n\n");
      return `${fixed}\n\n${VERIFY_NOTE.fixed[l]}`;
    }
    if (/^OK\b/i.test(out)) return `${answer}\n\n${VERIFY_NOTE.ok[l]}`;
  } catch (e) {
    console.error("verify failed", e?.message);
  }
  return answer;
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

export async function makeQuiz(env, ctx, topic, count) {
  if (count > 12) {
    const half = Math.ceil(count / 2);
    const parts = await Promise.all([
      makeQuizOnce(env, ctx, `${topic} (часть 1: первая половина тем)`, half).catch(() => []),
      makeQuizOnce(env, ctx, `${topic} (часть 2: другие темы, не повторяй часть 1)`, count - half).catch(() => []),
    ]);
    return parts.flat();
  }
  return makeQuizOnce(env, ctx, topic, count);
}

async function makeQuizOnce(env, { plan, lang, exam }, topic, count) {
  const langName = { uk: "українською мовою", ru: "на русском языке", en: "in English" }[lang] || "на русском языке";
  const system =
    `Ты составляешь тренировочные тесты для учеников. Пиши ${langName}.` +
    (exam && EXAM_RULE[exam] ? `\n${EXAM_RULE[exam]} Задания делай в формате этого экзамена.` : "") +
    `\nВерни ТОЛЬКО JSON-массив из ${count} объектов без пояснений:` +
    `\n[{"question": "текст вопроса (до 250 символов)", "options": ["вариант 1", "вариант 2", "вариант 3", "вариант 4"], "correct": 0, "explanation": "короткое объяснение верного ответа (до 180 символов)"}]` +
    `\n"correct" — индекс правильного варианта с нуля. Варианты короткие (до 90 символов), правдоподобные, ровно один верный. Перемешивай позицию верного ответа. Формулы символами Unicode (x², √, π), без LaTeX. Проверь каждый ответ дважды.` +
    `\nЕсли в теме указан класс или курс — строго держись школьной программы этого класса (для украинских предметов — программы МОН Украины, для российских — ФГОС), не бери темы старших классов.` +
    ` Если указано несколько предметов или тем — раздели вопросы между ними поровну. Вопросы не должны повторяться.` +
    ` Если вместо темы прислан готовый список вопросов (например, от учителя) — оформи именно эти вопросы, сохрани их смысл и правильные ответы; если вариантов нет — придумай правдоподобные неверные.`;
  const messages = [{ role: "user", content: `Тема: ${topic}\nСоставь ${count} вопросов разной сложности.` }];
  let text = plan === "pro" ? await tryClaude(env, system, messages) : null;
  if (!text) text = await runCloudflare(env, plan === "pro" ? CF_PRO.text : CF_FREE.text, system, messages, Math.max(3500, count * 420));
  let quiz = parseQuiz(text);
  if (quiz.length < Math.min(3, count)) {
    // вторая попытка на другой модели
    text = await runCloudflare(env, [...CF_FREE.text].reverse(), system, messages, Math.max(3500, count * 420));
    quiz = parseQuiz(text);
  }
  return quiz.slice(0, count);
}

// ---------- Страница с задачами: найти все задания на фото ----------

// Возвращает [{ n: "1" | "№245" | "а)", text: "кратко" }] — пусто, если задача одна или не получилось.
export async function listTasks(env, dataUrl) {
  const system = "Ты смотришь на фото страницы учебника, тетради или контрольной. Найди все ОТДЕЛЬНЫЕ задачи/задания/упражнения. " +
    "Верни ТОЛЬКО JSON-массив: [{\"n\": \"номер как на фото (например 245, 3, 2а, Б1)\", \"text\": \"первые 6–10 слов условия\"}]. " +
    "Подпункты одной задачи (а, б, в) не разделяй. Если задача одна или задач нет — верни [].";
  const text = await runCloudflare(env, CF_FREE.image, system,
    [{ role: "user", content: [{ type: "image_url", image_url: { url: dataUrl } }, { type: "text", text: "Перечисли задачи на фото." }] }], 900);
  return parseJsonArray(text)
    .map((x) => ({ n: String(x.n ?? x.number ?? "").trim().slice(0, 12), text: String(x.text ?? "").trim().slice(0, 80) }))
    .filter((x) => x.n || x.text)
    .slice(0, 12);
}

// ---------- Домашка: разобрать «завтра алгебра №245, физика §12» ----------

export async function makeHomework(env, { plan, lang, schedule }, request) {
  const now = new Date();
  const today = now.toISOString().slice(0, 10);
  const weekday = now.toLocaleDateString("ru-RU", { weekday: "long", timeZone: "Europe/Moscow" });
  const system = `Сегодня ${today} (${weekday}). Ученик пишет, что задали на дом. Разбери на отдельные задания. Пиши ${LANG_NAME[lang] || LANG_NAME.ru}.
Верни ТОЛЬКО JSON-массив: [{"subject": "предмет", "task": "что сделать (номера, параграфы, страницы)", "due": "YYYY-MM-DD"}].
due — к какому дню. «Завтра» или дата не указана — завтрашняя дата; день недели — ближайший такой день в будущем.` +
    (schedule ? `\nРасписание ученика (1 = понедельник): ${Object.entries(schedule).filter(([, l]) => l.length).map(([d, l]) => `${d}: ${l.join(", ")}`).join("; ")}.
Если дата не указана, а предмет есть в расписании — due = ближайший будущий день (не сегодня), когда этот урок есть в расписании.` : "");
  const text = await runCloudflare(env, plan === "pro" ? CF_PRO.text : CF_FREE.text, system, [{ role: "user", content: String(request).slice(0, 2000) }], 1200);
  const tomorrow = new Date(Date.now() + 864e5).toISOString().slice(0, 10);
  return parseJsonArray(text)
    .map((x) => ({ subject: String(x.subject || "").trim().slice(0, 40), task: String(x.task || "").trim().slice(0, 200),
      due: /^\d{4}-\d{2}-\d{2}$/.test(x.due || "") && x.due >= today ? x.due : tomorrow }))
    .filter((x) => x.task)
    .slice(0, 15);
}

// Сколько вопросов просили в теме («…, 15 вопросов»). Бесплатно — до 10, Pro — до 20.
export function quizCount(topic, plan) {
  const m = String(topic).match(/(\d{1,2})\s*(вопрос|питан|завдан|задан|question|q\b)/i);
  const def = plan === "pro" ? 10 : 5;
  if (!m) return def;
  return Math.max(3, Math.min(+m[1], plan === "pro" ? 20 : 10));
}

// Пробный вариант: Pro — 20 заданий (два запроса параллельно), бесплатно — 10.
export async function makeMock(env, ctx, subject) {
  if (ctx.plan !== "pro") return makeQuiz(env, ctx, `${subject}. Пробный вариант экзамена: задания по всем основным темам программы`, 10);
  const parts = await Promise.all([
    makeQuiz(env, ctx, `${subject}. Пробный вариант экзамена, часть 1: базовые задания по разным темам программы`, 10).catch(() => []),
    makeQuiz(env, ctx, `${subject}. Пробный вариант экзамена, часть 2: задания среднего и высокого уровня по другим темам программы`, 10).catch(() => []),
  ]);
  return parts.flat();
}

// ---------- Карточки ----------

function parseJsonArray(text) {
  const raw = String(text).replace(/```(?:json)?/g, "");
  const a = raw.indexOf("["), b = raw.lastIndexOf("]");
  if (a < 0 || b < a) return [];
  try { const v = JSON.parse(raw.slice(a, b + 1)); return Array.isArray(v) ? v : []; } catch { return []; }
}

const LANG_NAME = { uk: "українською мовою", ru: "на русском языке", en: "in English" };

export async function makeCards(env, { plan, lang, exam }, source, count = 12) {
  const system = `Ты делаешь карточки для запоминания (флеш-карточки). Пиши ${LANG_NAME[lang] || LANG_NAME.ru}.` +
    (exam && EXAM_RULE[exam] ? `\n${EXAM_RULE[exam]}` : "") +
    `\nВерни ТОЛЬКО JSON-массив из ${count} объектов: [{"q": "вопрос или термин (до 150 символов)", "a": "короткий ответ или определение (до 250 символов)"}]. ` +
    "Самое важное: определения, формулы, даты, правила. Формулы символами Unicode (x², √, π), без LaTeX.";
  const messages = [{ role: "user", content: `Материал или тема:\n${String(source).slice(0, 15000)}` }];
  const text = await runCloudflare(env, plan === "pro" ? CF_PRO.text : CF_FREE.text, system, messages, 3000);
  return parseJsonArray(text)
    .map((c) => ({ q: String(c.q ?? c.question ?? "").trim().slice(0, 200), a: String(c.a ?? c.answer ?? "").trim().slice(0, 300) }))
    .filter((c) => c.q && c.a)
    .slice(0, count);
}

// ---------- План подготовки ----------

export async function makePlan(env, { plan, lang, exam }, request) {
  const today = new Date().toISOString().slice(0, 10);
  const system = `Ты составляешь план подготовки к экзамену. Сегодня ${today}. Пиши ${LANG_NAME[lang] || LANG_NAME.ru}.` +
    (exam && EXAM_RULE[exam] ? `\n${EXAM_RULE[exam]}` : "") +
    `\nИз сообщения ученика определи дату экзамена, предмет и слабые темы. Верни ТОЛЬКО JSON-объект:
{"date": "YYYY-MM-DD", "subject": "предмет", "topics": ["тема 1", "тема 2", ...]}
topics — от 10 до 40 конкретных тем программы экзамена в порядке изучения: сначала слабые темы ученика, затем остальные важные темы, последние — повторение и решение вариантов. Если дата не указана — "date": "". Если в дате нет года — ближайшая будущая.`;
  const text = await runCloudflare(env, plan === "pro" ? CF_PRO.text : CF_FREE.text, system, [{ role: "user", content: String(request).slice(0, 3000) }], 2500);
  const raw = text.replace(/```(?:json)?/g, "");
  const a = raw.indexOf("{"), b = raw.lastIndexOf("}");
  if (a < 0 || b < a) return null;
  try {
    const v = JSON.parse(raw.slice(a, b + 1));
    const topics = (v.topics || []).map((x) => String(x).trim().slice(0, 120)).filter(Boolean).slice(0, 40);
    return topics.length ? { date: String(v.date || ""), subject: String(v.subject || "").slice(0, 60), topics } : null;
  } catch { return null; }
}

// ---------- Озвучка (Workers AI умеет только английский и несколько других языков, русского и украинского нет) ----------

export async function speak(env, text) {
  const clean = String(text)
    .replace(/```[\s\S]*?```/g, "")
    .replace(/[*_`#|>]/g, "")
    .replace(/\n{2,}/g, ". ")
    .slice(0, 1500);
  const r = await env.AI.run("@cf/myshell-ai/melotts", { prompt: clean, lang: "en" });
  const b64 = typeof r === "string" ? r : r?.audio;
  if (!b64) throw new Error("no audio");
  return Uint8Array.from(atob(b64), (c) => c.charCodeAt(0));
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


// ---------- Тест по готовому тексту (конспект, ответ бота) ----------

export function quizFromText(env, ctx, text, count = 5) {
  const src = String(text).replace(/<svg[\s\S]*?<\/svg>/gi, "").slice(0, 6000);
  return makeQuiz(env, ctx, `Составь вопросы СТРОГО по этому материалу, не выходи за его рамки:\n${src}`, count);
}

// ---------- Слова: «apple - яблоко, dog - собака» или тема ----------

export function parseWordList(text) {
  return String(text).split(/[\n;,]+/)
    .map((l) => l.split(/\s+[-—–=:]\s+|\s*[—–=]\s*|:\s+/))
    .filter((p) => p.length === 2 && p[0].trim() && p[1].trim())
    .map(([w, tr]) => ({ w: w.trim().slice(0, 60), t: tr.trim().slice(0, 80) }))
    .slice(0, 100);
}

export async function makeWords(env, { plan, lang }, request) {
  const own = parseWordList(request);
  if (own.length >= 2) return own;
  const system = `Ты составляешь словарик для заучивания иностранных слов. Перевод — ${LANG_NAME[lang] || LANG_NAME.ru}.
Верни ТОЛЬКО JSON-массив из 15 объектов: [{"w": "слово или выражение на изучаемом языке", "t": "перевод"}].
Изучаемый язык и тему возьми из запроса (по умолчанию английский). Учитывай класс, если он указан. Слова полезные и частые, без повторов.`;
  const text = await runCloudflare(env, plan === "pro" ? CF_PRO.text : CF_FREE.text, system, [{ role: "user", content: String(request).slice(0, 500) }], 1500);
  return parseJsonArray(text)
    .map((x) => ({ w: String(x.w ?? x.word ?? "").trim().slice(0, 60), t: String(x.t ?? x.translation ?? "").trim().slice(0, 80) }))
    .filter((x) => x.w && x.t)
    .slice(0, 30);
}

// ---------- Расписание уроков ----------

// Возвращает { "1": ["Алгебра", ...], ... "7": [] } — 1 = понедельник.
export async function parseSchedule(env, { plan, lang }, text) {
  const system = `Ученик прислал расписание уроков. Разбери его. Названия предметов пиши ${LANG_NAME[lang] || LANG_NAME.ru}, коротко, с большой буквы, как в школьном дневнике.
Верни ТОЛЬКО JSON-объект: {"1": ["предмет", ...], "2": [...], "3": [...], "4": [...], "5": [...], "6": [...], "7": [...]} — 1 = понедельник, 7 = воскресенье, уроки по порядку. Пустые дни — [].`;
  const out = await runCloudflare(env, plan === "pro" ? CF_PRO.text : CF_FREE.text, system, [{ role: "user", content: String(text).slice(0, 3000) }], 1500);
  const raw = String(out).replace(/```(?:json)?/g, "");
  const a = raw.indexOf("{"), b = raw.lastIndexOf("}");
  if (a < 0 || b < a) return null;
  try {
    const v = JSON.parse(raw.slice(a, b + 1));
    const res = {};
    let n = 0;
    for (let d = 1; d <= 7; d++) {
      res[d] = (Array.isArray(v[d]) ? v[d] : []).map((x) => String(x).trim().slice(0, 40)).filter(Boolean).slice(0, 12);
      n += res[d].length;
    }
    return n ? res : null;
  } catch { return null; }
}

// ---------- Образец оформления от учителя (фото) ----------

export async function describeTemplate(env, dataUrl) {
  const system = "На фото — образец того, как учитель требует оформлять решения или работы в тетради. Опиши ПРАВИЛА ОФОРМЛЕНИЯ, а не содержание задачи: " +
    "какие разделы и в каком порядке (например «Дано / Найти / Решение / Ответ», «СИ»), как записываются формулы, единицы, пояснения, чертёж, ответ, поля, нумерация. " +
    "Пиши кратко списком, до 8 пунктов, на языке надписей на фото. Только правила, без вступления.";
  const text = await runCloudflare(env, CF_FREE.image, system,
    [{ role: "user", content: [{ type: "image_url", image_url: { url: dataUrl } }, { type: "text", text: "Какие правила оформления на этом образце?" }] }], 700);
  return String(text || "").trim().slice(0, 700);
}

// Текст с фото (расписание в дневнике и т. п.).
export async function imageText(env, dataUrl) {
  const text = await runCloudflare(env, CF_FREE.image, "Перепиши весь текст с фото дословно, сохраняя строки и порядок. Без комментариев.",
    [{ role: "user", content: [{ type: "image_url", image_url: { url: dataUrl } }, { type: "text", text: "Перепиши текст." }] }], 1200);
  return String(text || "").trim();
}
