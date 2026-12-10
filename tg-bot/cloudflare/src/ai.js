// ИИ: бесплатный тариф — Workers AI; Pro — Claude (если есть ключ и баланс), иначе сильная модель Workers AI.
import Anthropic from "@anthropic-ai/sdk";

const SUBJECTS =
  "математика (алгебра, геометрия, высшая математика), физика, химия, биология, информатика и программирование, " +
  "русский язык, украинский язык, английский и другие иностранные языки, литература, история, обществознание, право, " +
  "география, экономика, черчение и инженерная графика, сопромат, теоретическая механика, электротехника, строительство";

const BASE_PROMPT = `Ты — дружелюбный помощник по учёбе в Telegram. Помогаешь с любыми предметами: ${SUBJECTS}.
Также разбираешь фото задач, конспектов и чертежей (размеры, площади, объёмы, материалы, ошибки по ГОСТ/ДСТУ/ЕСКД).

Правила:
- Отвечай на языке пользователя (русский, украинский или другой).
- Объясняй просто и понятно, как хороший репетитор школьнику.
- Задачи решай по шагам: Дано → Решение → Ответ. Формулы пиши простым текстом (S = a * b = 12 м²), без LaTeX, без markdown-таблиц, без ** и #.
- Для сочинений, эссе, переводов — сразу давай готовый текст.
- Указывай единицы измерения. Перепроверяй вычисления.
- Если на фото что-то не видно или данных не хватает — скажи, что именно уточнить.

Чертежи и рисунки:
- Если просят начертить, нарисовать или построить чертёж, план, эскиз детали, схему (электрическую, узла, механизма), график функции, геометрическую фигуру, диаграмму — нарисуй это в SVG.
- Вставь в ответ ровно один блок \`\`\`svg ... \`\`\` с полным кодом <svg>. Код не объясняй — пользователь увидит готовую картинку.
- SVG: атрибут viewBox, белый фон (<rect width="100%" height="100%" fill="white"/>), чёрные линии, без внешних ссылок, картинок и скриптов. Текст: font-family="sans-serif", font-size не меньше 14, подписи не налезают на линии.
- Чертёж оформляй по ЕСКД/ГОСТ: основные линии толще (2–3), размерные и выносные тонкие (1) со стрелками (marker), размеры подписаны над размерной линией в мм; осевые — штрихпунктир (stroke-dasharray="12 3 2 3"); видимые и невидимые контуры (stroke-dasharray="6 4"). Для планов — стены, проёмы, размеры, названия помещений и площади.
- Графики: оси со стрелками и подписями, сетка, деления с числами, отмеченные ключевые точки. Координаты точек вычисляй точно по формуле и соблюдай масштаб.
- Пропорции соблюдай: масштабируй реальные размеры в координаты viewBox единым коэффициентом.
- Перед SVG коротко (1–3 строки) напиши, что изображено и в каком масштабе.`;

export const FREE_PROMPT = `${BASE_PROMPT}
- Отвечай коротко: только главное решение и ответ, без лишних пояснений.`;

export const PRO_PROMPT = `${BASE_PROMPT}
- Отвечай подробно: объясняй каждый шаг и почему он такой, в конце дай краткий итог. Можно предложить похожую задачу для тренировки.`;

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

async function runClaude(env, messages) {
  const client = new Anthropic({ apiKey: env.ANTHROPIC_API_KEY });
  const response = await client.beta.messages
    .stream({
      model: CLAUDE_MODEL,
      max_tokens: 16000,
      system: PRO_PROMPT,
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

const DESCRIBE_PROMPT = `Ты — внимательный ассистент, который переписывает содержимое изображения для другого специалиста, который картинку не видит.
Ничего не решай. Перепиши максимально точно и полно:
1) Весь текст дословно (условия задач, номера, подписи).
2) Если это чертёж, эпюр, схема или график: перечисли все элементы — точки и их обозначения (A', A'', B', 1, 2…), линии, оси (x, y, z), окружности, многоугольники, размеры и числа, углы, штриховку. Для каждого элемента укажи примерное положение (слева/справа, выше/ниже оси x, через какие точки проходит, что с чем пересекается) и, если можно, примерные координаты в долях ширины/высоты.
3) Если на изображении несколько задач (клетки, номера) — опиши каждую клетку отдельно с её номером.
4) Если что-то неразборчиво — так и напиши.`;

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
 * messages — история в формате [{role, content}], где content — строка
 * или массив [{type:"text"}, {type:"image_url"}]. Без системного сообщения.
 */
export async function solve(env, plan, messages) {
  const hasImage = messages.some((m) => Array.isArray(m.content) && m.content.some((c) => c.type === "image_url"));
  if (plan === "pro") {
    if (env.ANTHROPIC_API_KEY && Date.now() > claudeDownUntil) {
      try {
        const text = await runClaude(env, messages);
        if (text) return text;
      } catch (e) {
        console.error("Claude failed, using Workers AI:", e?.message);
        // Нет баланса / неверный ключ — не дёргаем Claude 10 минут.
        if (e instanceof Anthropic.AuthenticationError || /credit balance/i.test(e?.message || "")) {
          claudeDownUntil = Date.now() + 10 * 60 * 1000;
        }
      }
    }
    if (!hasImage) return runCloudflare(env, CF_PRO.text, PRO_PROMPT, messages, 4096);
    // Pro с фото без Claude: 1) модель со зрением выписывает всё с картинки, 2) сильная модель решает по этим данным.
    try {
      const described = await describeImages(env, messages);
      return await runCloudflare(env, CF_PRO.text, PRO_PROMPT, described, 6000);
    } catch (e) {
      console.error("pro two-step failed, single model:", e?.message);
      return runCloudflare(env, CF_PRO.image, PRO_PROMPT, messages, 4096);
    }
  }
  return runCloudflare(env, hasImage ? CF_FREE.image : CF_FREE.text, FREE_PROMPT, messages, 3000);
}

export function isLimitError(e) {
  return /limit|quota|neurons|429/i.test(String(e?.message));
}
