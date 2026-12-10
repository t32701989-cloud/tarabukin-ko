// Тексты бота на трёх языках. Язык выбирается автоматически по Telegram или командой /lang.

import { X } from "./i18n_extra.js";
import { Y } from "./i18n_more.js";
import { Z } from "./i18n_four.js";

export const LANGS = ["uk", "ru", "en"];

export function detectLang(code) {
  const c = String(code || "").toLowerCase();
  if (c.startsWith("uk")) return "uk";
  if (["ru", "be", "kk", "ky", "uz", "tg", "hy", "az", "ka"].some((x) => c.startsWith(x))) return "ru";
  if (c) return c.startsWith("en") ? "en" : "en";
  return "ru";
}

const fmtDate = (ms, lang) =>
  new Date(ms).toLocaleDateString({ uk: "uk-UA", ru: "ru-RU", en: "en-GB" }[lang] || "ru-RU", { day: "numeric", month: "long", year: "numeric" });

export const EXAMS = {
  nmt: { uk: "НМТ / ЗНО", ru: "НМТ / ЗНО", en: "NMT / ZNO (Ukraine)" },
  oge: { uk: "ОГЕ", ru: "ОГЭ", en: "OGE (Russia, grade 9)" },
  ege: { uk: "ЄДІ", ru: "ЕГЭ", en: "EGE (Russia, grade 11)" },
};

const T = {
  ru: {
    welcome: (s) =>
      "👋 Привет! Я помогу с любой учёбой.\n\n" +
      "📚 Любые предметы: математика, физика, химия, биология, история, языки, литература, информатика, черчение…\n" +
      "📸 Можно сфотографировать задание или сказать голосом 🎤\n" +
      "🎓 Подготовка к НМТ/ЗНО, ОГЭ и ЕГЭ\n\n" +
      `🆓 Бесплатно — ${s.free_daily} вопросов в день, короткие ответы\n` +
      `⭐ Pro — без ограничений, умный ИИ и подробные объяснения. ${s.price_stars} ⭐ или ${s.price_rub} ₽ на ${s.pro_days} дней`,
    trial: (d) => `🎁 Дарим вам ⭐ Pro на 1 день, чтобы вы попробовали! Действует до ${d}.`,
    welcome_back: (d) => `👋 С возвращением! У вас ⭐ Pro до ${d}.\n\nПишите вопрос, присылайте фото или голосовое.`,
    menu_hint: "Меню внизу 👇 Или просто напишите вопрос.",
    btn_buy: "⭐ Купить Pro", btn_free: "🆓 Пользоваться бесплатно", btn_app: "📱 Открыть приложение",
    kb: { ask: "📚 Задать вопрос", quiz: "🧠 Тренажёр", check: "✅ Проверить ДЗ", summary: "📝 Конспект по фото",
      exam: "🎓 Экзамены", pro: "⭐ Pro", invite: "🎁 Пригласить друга", lang: "🌐 Язык" },
    free_ok: "👍 Отлично! Пишите вопрос, присылайте фото задания или голосовое сообщение.",
    ask_hint: "✍️ Напишите вопрос, пришлите фото задания или запишите голосовое 🎤",
    help:
      "Как пользоваться:\n\n✍️ Напишите вопрос или задачу\n📸 Пришлите фото задания\n🎤 Или запишите голосовое\n" +
      "💬 Можно переспросить: «объясни подробнее»\n📐 Попросите начертить: «начерти план комнаты 4×5»\n\n" +
      "Команды:\n/new — новый вопрос\n/quiz — тренажёр\n/check — проверить ДЗ\n/exam — экзамены\n/pro — Pro\n/promo КОД — промокод\n/invite — пригласить друга\n/lang — язык\n/status — мой тариф",
    pro_text: (s) =>
      "⭐ Pro-версия\n\n✅ Без лимита вопросов\n✅ Самый умный ИИ\n✅ Подробные объяснения, как у репетитора\n" +
      "✅ Тренажёр на 10 вопросов, проверка ДЗ, конспекты\n✅ Сложные задачи, сочинения, чертежи\n\n" +
      `Цена: ${s.price_stars} ⭐ или ${s.price_rub} ₽ за ${s.pro_days} дней.\n\nКак удобнее оплатить?`,
    pay_stars: (n) => `⭐ Оплатить ${n} звёзд`, pay_card: (n) => `💳 Перевод ${n} ₽ (по скриншоту)`, promo_btn: "🎟 У меня промокод",
    card_text: (rub, d) => `💳 Переведите ${rub} ₽:\n\n${d}\n\n📸 После перевода пришлите сюда скриншот — Pro включится после проверки.`,
    cancel: "Отмена", canceled: "Отменено.", card_unavailable: "Оплата переводом пока недоступна. Используйте ⭐ звёзды.",
    receipt_ok: "✅ Скриншот получен! Проверим оплату и включим Pro — обычно это недолго. Пока можно пользоваться бесплатной версией.",
    receipt_fail: "Не удалось отправить скриншот, попробуйте ещё раз.", no_admin: "Админ ещё не настроен, оплату сейчас проверить нельзя.",
    paid: (d) => `🎉 Спасибо за оплату! Pro включён до ${d}.\n\nЗадавайте любые вопросы 🚀`,
    approved: (d) => `🎉 Оплата подтверждена! Pro включён до ${d}.\n\nЗадавайте любые вопросы 🚀`,
    rejected: "❌ Оплата не подтверждена. Если это ошибка — пришлите скриншот ещё раз через /pro.",
    status_pro: (d) => `⭐ У вас Pro до ${d}. Без ограничений!`,
    status_free: (l, n) => `🆓 Бесплатный тариф. Сегодня осталось вопросов: ${l} из ${n}.\n\nХотите без ограничений? /pro`,
    limit: (n) => `😔 Бесплатные вопросы на сегодня закончились (${n} в день).\n\nЗавтра будут новые — или подключите ⭐ Pro без ограничений.`,
    left2: "ℹ️ Сегодня осталось 2 бесплатных вопроса.",
    new_chat: "🆕 Начинаем заново. Какой вопрос?",
    quiz_ask: "🧠 Тренажёр — тест на любую тему\n\nНапишите тему, класс и, если нужно, число вопросов. Например:\n• «История Украины и всемирная история, 8 класс»\n• «дроби, 5 класс, 15 вопросов»\n• «ЕГЭ физика, механика»\n• «английский Present Perfect»\n\nГотовые тесты сохраняются в /mytests.",
    quiz_wait: "⏳ Составляю тест…",
    quiz_result: (c, t) => `🏁 Тест окончен! Правильно: ${c} из ${t}.\n${c === t ? "🏆 Идеально!" : c >= t * 0.7 ? "👍 Хорошо!" : "💪 Есть над чем поработать."}\n\nЕщё тест? /quiz`,
    quiz_fail: "😕 Не получилось составить тест. Попробуйте другую тему.",
    check_ask: "✅ Проверка домашки\n\nПришлите фото вашего решения (если условие на другом фото — сначала условие, потом решение одним альбомом или подписью). Я найду ошибки и объясню.",
    summary_ask: "📝 Конспект\n\nПришлите фото страницы учебника или текст — сделаю короткий конспект.",
    exam_choose: (cur) => `🎓 К какому экзамену готовимся?${cur ? `\nСейчас: ${cur}` : ""}`,
    exam_set: (n) => `🎓 Режим «${n}» включён. Объясняю в формате экзамена. Попробуйте /quiz — тест в формате ${n}.`,
    exam_off: "Режим экзамена выключен.", exam_none: "Без экзамена",
    lang_choose: "🌐 Выберите язык:", lang_set: "✅ Язык: русский",
    invite: (link, n) => `🎁 Пригласите друга — получите +3 дня ⭐ Pro за каждого!\n\nВаша ссылка:\n${link}\n\nУже пригласили: ${n}`,
    ref_bonus: (d) => `🎉 По вашей ссылке пришёл друг! +3 дня Pro, теперь до ${d}.`,
    promo_ask: "🎟 Отправьте промокод сообщением.",
    promo_ok: (d) => `🎉 Промокод принят! Pro до ${d}.`, promo_bad: "❌ Такого промокода нет или он закончился.", promo_used: "Вы уже использовали этот промокод.",
    voice_heard: (t) => `🎤 Вы сказали: «${t}»`, voice_fail: "😕 Не удалось распознать голосовое. Попробуйте ещё раз или напишите текстом.",
    btn_simpler: "🔍 Объясни проще", btn_similar: "📝 Похожая задача", btn_check: "✅ Проверь моё решение",
    error: "😕 Что-то пошло не так. Попробуйте ещё раз.", busy_queue: "⏳ Принято! Отвечу сразу после предыдущего вопроса.",
    ai_busy: "😴 ИИ перегружен, попробуйте немного позже.", file_big: "Файл больше 20 МБ — слишком большой.",
    unsupported: "Я понимаю текст, фото (JPG, PNG), PDF и голосовые.", pdf_fail: "Не получилось прочитать PDF. Пришлите задание фотографией.",
    img_big: "Фото слишком большое. Уменьшите его и пришлите снова.",
    drawing: "📐 Чертёж", drawing_file: "Файлы чертежа: SVG — открыть в браузере или Inkscape; DXF — открыть в AutoCAD, Компас, LibreCAD.",
    drawing_fail: "😕 Не получилось нарисовать картинку — вот файлы чертежа.",
    access_denied: "Эта команда только для админа.",
  },

  uk: {
    welcome: (s) =>
      "👋 Привіт! Я допоможу з будь-яким навчанням.\n\n" +
      "📚 Будь-які предмети: українська мова й література, математика, фізика, хімія, біологія, історія України, англійська, інформатика, креслення…\n" +
      "📸 Можна сфотографувати завдання або сказати голосом 🎤\n" +
      "🎓 Підготовка до НМТ / ЗНО\n\n" +
      `🆓 Безкоштовно — ${s.free_daily} питань на день, короткі відповіді\n` +
      `⭐ Pro — без обмежень, розумний ШІ та докладні пояснення. ${s.price_stars} ⭐ або ${s.price_rub} ₽ на ${s.pro_days} днів`,
    trial: (d) => `🎁 Даруємо вам ⭐ Pro на 1 день, щоб ви спробували! Діє до ${d}.`,
    welcome_back: (d) => `👋 З поверненням! У вас ⭐ Pro до ${d}.\n\nПишіть питання, надсилайте фото або голосове.`,
    menu_hint: "Меню внизу 👇 Або просто напишіть питання.",
    btn_buy: "⭐ Купити Pro", btn_free: "🆓 Користуватися безкоштовно", btn_app: "📱 Відкрити застосунок",
    kb: { ask: "📚 Поставити питання", quiz: "🧠 Тренажер", check: "✅ Перевірити ДЗ", summary: "📝 Конспект з фото",
      exam: "🎓 Іспити", pro: "⭐ Pro", invite: "🎁 Запросити друга", lang: "🌐 Мова" },
    free_ok: "👍 Чудово! Пишіть питання, надсилайте фото завдання або голосове повідомлення.",
    ask_hint: "✍️ Напишіть питання, надішліть фото завдання або запишіть голосове 🎤",
    help:
      "Як користуватися:\n\n✍️ Напишіть питання або задачу\n📸 Надішліть фото завдання\n🎤 Або запишіть голосове\n" +
      "💬 Можна перепитати: «поясни докладніше»\n📐 Попросіть накреслити: «накресли план кімнати 4×5»\n\n" +
      "Команди:\n/new — нове питання\n/quiz — тренажер\n/check — перевірити ДЗ\n/exam — іспити\n/pro — Pro\n/promo КОД — промокод\n/invite — запросити друга\n/lang — мова\n/status — мій тариф",
    pro_text: (s) =>
      "⭐ Pro-версія\n\n✅ Без ліміту питань\n✅ Найрозумніший ШІ\n✅ Докладні пояснення, як у репетитора\n" +
      "✅ Тренажер на 10 питань, перевірка ДЗ, конспекти\n✅ Складні задачі, твори, креслення\n\n" +
      `Ціна: ${s.price_stars} ⭐ або ${s.price_rub} ₽ за ${s.pro_days} днів.\n\nЯк зручніше оплатити?`,
    pay_stars: (n) => `⭐ Оплатити ${n} зірок`, pay_card: (n) => `💳 Переказ ${n} ₽ (за скриншотом)`, promo_btn: "🎟 У мене промокод",
    card_text: (rub, d) => `💳 Перекажіть ${rub} ₽:\n\n${d}\n\n📸 Після переказу надішліть сюди скриншот — Pro увімкнеться після перевірки.`,
    cancel: "Скасувати", canceled: "Скасовано.", card_unavailable: "Оплата переказом поки недоступна. Використайте ⭐ зірки.",
    receipt_ok: "✅ Скриншот отримано! Перевіримо оплату й увімкнемо Pro — зазвичай це недовго. Поки можна користуватися безкоштовною версією.",
    receipt_fail: "Не вдалося надіслати скриншот, спробуйте ще раз.", no_admin: "Адмін ще не налаштований, оплату зараз перевірити не можна.",
    paid: (d) => `🎉 Дякуємо за оплату! Pro увімкнено до ${d}.\n\nСтавте будь-які питання 🚀`,
    approved: (d) => `🎉 Оплату підтверджено! Pro увімкнено до ${d}.\n\nСтавте будь-які питання 🚀`,
    rejected: "❌ Оплату не підтверджено. Якщо це помилка — надішліть скриншот ще раз через /pro.",
    status_pro: (d) => `⭐ У вас Pro до ${d}. Без обмежень!`,
    status_free: (l, n) => `🆓 Безкоштовний тариф. Сьогодні залишилось питань: ${l} з ${n}.\n\nХочете без обмежень? /pro`,
    limit: (n) => `😔 Безкоштовні питання на сьогодні закінчилися (${n} на день).\n\nЗавтра будуть нові — або підключіть ⭐ Pro без обмежень.`,
    left2: "ℹ️ Сьогодні залишилось 2 безкоштовні питання.",
    new_chat: "🆕 Починаємо заново. Яке питання?",
    quiz_ask: "🧠 Тренажер — тест на будь-яку тему\n\nНапишіть тему, клас і, якщо треба, кількість питань. Наприклад:\n• «Історія України та всесвітня історія, 8 клас»\n• «дроби, 5 клас, 15 питань»\n• «НМТ історія України, Козаччина»\n• «англійська Present Perfect»\n\nГотові тести зберігаються в /mytests.",
    quiz_wait: "⏳ Складаю тест…",
    quiz_result: (c, t) => `🏁 Тест завершено! Правильно: ${c} з ${t}.\n${c === t ? "🏆 Ідеально!" : c >= t * 0.7 ? "👍 Добре!" : "💪 Є над чим попрацювати."}\n\nЩе тест? /quiz`,
    quiz_fail: "😕 Не вдалося скласти тест. Спробуйте іншу тему.",
    check_ask: "✅ Перевірка домашки\n\nНадішліть фото вашого розв'язку (з умовою в підписі або на фото). Я знайду помилки й поясню.",
    summary_ask: "📝 Конспект\n\nНадішліть фото сторінки підручника або текст — зроблю короткий конспект.",
    exam_choose: (cur) => `🎓 До якого іспиту готуємося?${cur ? `\nЗараз: ${cur}` : ""}`,
    exam_set: (n) => `🎓 Режим «${n}» увімкнено. Пояснюю у форматі іспиту. Спробуйте /quiz — тест у форматі ${n}.`,
    exam_off: "Режим іспиту вимкнено.", exam_none: "Без іспиту",
    lang_choose: "🌐 Оберіть мову:", lang_set: "✅ Мова: українська",
    invite: (link, n) => `🎁 Запросіть друга — отримайте +3 дні ⭐ Pro за кожного!\n\nВаше посилання:\n${link}\n\nВже запросили: ${n}`,
    ref_bonus: (d) => `🎉 За вашим посиланням прийшов друг! +3 дні Pro, тепер до ${d}.`,
    promo_ask: "🎟 Надішліть промокод повідомленням.",
    promo_ok: (d) => `🎉 Промокод прийнято! Pro до ${d}.`, promo_bad: "❌ Такого промокоду немає або він закінчився.", promo_used: "Ви вже використали цей промокод.",
    voice_heard: (t) => `🎤 Ви сказали: «${t}»`, voice_fail: "😕 Не вдалося розпізнати голосове. Спробуйте ще раз або напишіть текстом.",
    btn_simpler: "🔍 Поясни простіше", btn_similar: "📝 Схожа задача", btn_check: "✅ Перевір мій розв'язок",
    error: "😕 Щось пішло не так. Спробуйте ще раз.", busy_queue: "⏳ Прийнято! Відповім одразу після попереднього питання.",
    ai_busy: "😴 ШІ перевантажений, спробуйте трохи пізніше.", file_big: "Файл більше 20 МБ — завеликий.",
    unsupported: "Я розумію текст, фото (JPG, PNG), PDF і голосові.", pdf_fail: "Не вдалося прочитати PDF. Надішліть завдання фотографією.",
    img_big: "Фото завелике. Зменште його й надішліть знову.",
    drawing: "📐 Креслення", drawing_file: "Файли креслення: SVG — відкрити в браузері чи Inkscape; DXF — в AutoCAD, Компас, LibreCAD.",
    drawing_fail: "😕 Не вдалося намалювати картинку — ось файли креслення.",
    access_denied: "Ця команда лише для адміна.",
  },

  en: {
    welcome: (s) =>
      "👋 Hi! I'll help you with any school or university subject.\n\n" +
      "📚 Math, physics, chemistry, biology, history, languages, literature, computer science, technical drawing…\n" +
      "📸 Send a photo of the task or a voice message 🎤\n" +
      "🎓 Exam prep: NMT/ZNO, OGE, EGE\n\n" +
      `🆓 Free — ${s.free_daily} questions a day, short answers\n` +
      `⭐ Pro — unlimited, smartest AI and step-by-step explanations. ${s.price_stars} ⭐ for ${s.pro_days} days`,
    trial: (d) => `🎁 Here's ⭐ Pro for 1 day so you can try it! Valid until ${d}.`,
    welcome_back: (d) => `👋 Welcome back! You have ⭐ Pro until ${d}.\n\nSend a question, a photo or a voice message.`,
    menu_hint: "Menu below 👇 Or just type your question.",
    btn_buy: "⭐ Get Pro", btn_free: "🆓 Use for free", btn_app: "📱 Open app",
    kb: { ask: "📚 Ask a question", quiz: "🧠 Practice", check: "✅ Check homework", summary: "📝 Notes from photo",
      exam: "🎓 Exams", pro: "⭐ Pro", invite: "🎁 Invite a friend", lang: "🌐 Language" },
    free_ok: "👍 Great! Type a question, send a photo of the task or a voice message.",
    ask_hint: "✍️ Type a question, send a photo of the task or record a voice message 🎤",
    help:
      "How to use:\n\n✍️ Type a question or problem\n📸 Send a photo of the task\n🎤 Or record a voice message\n" +
      "💬 Ask follow-ups: “explain in more detail”\n📐 Ask for a drawing: “draw a 4×5 m room plan”\n\n" +
      "Commands:\n/new — new question\n/quiz — practice test\n/check — check homework\n/exam — exams\n/pro — Pro\n/promo CODE — promo code\n/invite — invite a friend\n/lang — language\n/status — my plan",
    pro_text: (s) =>
      "⭐ Pro\n\n✅ Unlimited questions\n✅ Smartest AI\n✅ Detailed, tutor-style explanations\n" +
      "✅ 10-question practice tests, homework checks, notes\n✅ Hard problems, essays, drawings\n\n" +
      `Price: ${s.price_stars} ⭐ or ${s.price_rub} ₽ for ${s.pro_days} days.\n\nHow would you like to pay?`,
    pay_stars: (n) => `⭐ Pay ${n} stars`, pay_card: (n) => `💳 Bank transfer ${n} ₽ (screenshot)`, promo_btn: "🎟 I have a promo code",
    card_text: (rub, d) => `💳 Transfer ${rub} ₽:\n\n${d}\n\n📸 Then send the screenshot here — Pro turns on after we check it.`,
    cancel: "Cancel", canceled: "Cancelled.", card_unavailable: "Bank transfer isn't available yet. Please use ⭐ stars.",
    receipt_ok: "✅ Screenshot received! We'll check the payment and turn on Pro soon. Meanwhile you can use the free version.",
    receipt_fail: "Couldn't send the screenshot, please try again.", no_admin: "The admin isn't set up yet, payments can't be checked right now.",
    paid: (d) => `🎉 Thanks for your payment! Pro is on until ${d}.\n\nAsk anything 🚀`,
    approved: (d) => `🎉 Payment confirmed! Pro is on until ${d}.\n\nAsk anything 🚀`,
    rejected: "❌ Payment not confirmed. If this is a mistake, send the screenshot again via /pro.",
    status_pro: (d) => `⭐ You have Pro until ${d}. Unlimited!`,
    status_free: (l, n) => `🆓 Free plan. Questions left today: ${l} of ${n}.\n\nWant unlimited? /pro`,
    limit: (n) => `😔 You've used today's free questions (${n} a day).\n\nNew ones tomorrow — or get ⭐ Pro for unlimited.`,
    left2: "ℹ️ 2 free questions left today.",
    new_chat: "🆕 Starting over. What's your question?",
    quiz_ask: "🧠 Practice — a test on any topic\n\nType a topic, grade and, if you like, number of questions. E.g.:\n• “World history, grade 8”\n• “fractions, grade 5, 15 questions”\n• “photosynthesis”\n• “Present Perfect”\n\nFinished tests are saved in /mytests.",
    quiz_wait: "⏳ Making a test…",
    quiz_result: (c, t) => `🏁 Done! Correct: ${c} of ${t}.\n${c === t ? "🏆 Perfect!" : c >= t * 0.7 ? "👍 Good job!" : "💪 Keep practicing."}\n\nAnother one? /quiz`,
    quiz_fail: "😕 Couldn't make a test. Try another topic.",
    check_ask: "✅ Homework check\n\nSend a photo of your solution (with the task in the caption or the photo). I'll find mistakes and explain them.",
    summary_ask: "📝 Notes\n\nSend a photo of a textbook page or some text — I'll make short notes.",
    exam_choose: (cur) => `🎓 Which exam are you preparing for?${cur ? `\nNow: ${cur}` : ""}`,
    exam_set: (n) => `🎓 “${n}” mode is on. I'll explain in the exam format. Try /quiz for a test in ${n} format.`,
    exam_off: "Exam mode is off.", exam_none: "No exam",
    lang_choose: "🌐 Choose a language:", lang_set: "✅ Language: English",
    invite: (link, n) => `🎁 Invite a friend — get +3 days of ⭐ Pro for each!\n\nYour link:\n${link}\n\nInvited so far: ${n}`,
    ref_bonus: (d) => `🎉 A friend joined with your link! +3 days of Pro, now until ${d}.`,
    promo_ask: "🎟 Send the promo code as a message.",
    promo_ok: (d) => `🎉 Promo code applied! Pro until ${d}.`, promo_bad: "❌ This promo code doesn't exist or has run out.", promo_used: "You've already used this promo code.",
    voice_heard: (t) => `🎤 You said: “${t}”`, voice_fail: "😕 Couldn't recognize the voice message. Try again or type it.",
    btn_simpler: "🔍 Explain simpler", btn_similar: "📝 Similar problem", btn_check: "✅ Check my solution",
    error: "😕 Something went wrong. Please try again.", busy_queue: "⏳ Got it! I'll answer right after the previous question.",
    ai_busy: "😴 The AI is busy, please try again a bit later.", file_big: "The file is over 20 MB — too big.",
    unsupported: "I understand text, photos (JPG, PNG), PDF and voice messages.", pdf_fail: "Couldn't read the PDF. Please send the task as a photo.",
    img_big: "The photo is too big. Please make it smaller and send again.",
    drawing: "📐 Drawing", drawing_file: "Drawing files: SVG — open in a browser or Inkscape; DXF — open in AutoCAD, LibreCAD.",
    drawing_fail: "😕 Couldn't render the picture — here are the drawing files.",
    access_denied: "Admins only.",
  },
};

export function t(lang, key, ...args) {
  const v = (Z[lang] || Z.ru)[key] ?? (Y[lang] || Y.ru)[key] ?? (X[lang] || X.ru)[key] ?? (T[lang] || T.ru)[key] ?? Z.ru[key] ?? Y.ru[key] ?? X.ru[key] ?? T.ru[key];
  return typeof v === "function" ? v(...args) : v;
}

export function date(ms, lang) {
  return fmtDate(ms, lang);
}

// Какое действие у кнопки нижнего меню (на любом языке).
export function menuAction(text) {
  for (const lang of LANGS) {
    for (const [k, label] of Object.entries({ ...T[lang].kb, ...X[lang].kb2, ...Y[lang].kb3 })) if (label === text) return k;
  }
  return null;
}

export function mainKeyboard(lang) {
  const k = { ...T[lang].kb, ...X[lang].kb2, ...Y[lang].kb3 };
  return {
    keyboard: [[{ text: k.ask }, { text: k.subject }], [{ text: k.quiz }, { text: k.duel }], [{ text: k.hw }, { text: k.check }],
      [{ text: k.summary }, { text: k.progress }], [{ text: k.plan }, { text: k.exam }], [{ text: k.pro }, { text: k.invite }, { text: k.lang }]],
    resize_keyboard: true,
    is_persistent: true,
  };
}
