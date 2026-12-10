// Тексты новых функций: прогресс, рейтинг, повтор ошибок, план, пробник, сочинения, карточки, PDF, озвучка, подарки, группы.

const BADGES = {
  ru: { first: "🐣 Первый вопрос", q50: "📚 50 вопросов", q500: "🎓 500 вопросов", streak3: "🔥 3 дня подряд", streak7: "🔥 Неделя подряд",
    streak30: "🌋 Месяц подряд", quiz1: "🧠 Первый тест", quiz10: "🧠 10 тестов", perfect: "🏆 Тест без ошибок", mock: "🎯 Пробный вариант",
    review: "🔁 10 исправленных ошибок", friend: "🤝 Пригласил друга", friends5: "👥 5 друзей" },
  uk: { first: "🐣 Перше питання", q50: "📚 50 питань", q500: "🎓 500 питань", streak3: "🔥 3 дні поспіль", streak7: "🔥 Тиждень поспіль",
    streak30: "🌋 Місяць поспіль", quiz1: "🧠 Перший тест", quiz10: "🧠 10 тестів", perfect: "🏆 Тест без помилок", mock: "🎯 Пробний варіант",
    review: "🔁 10 виправлених помилок", friend: "🤝 Запросив друга", friends5: "👥 5 друзів" },
  en: { first: "🐣 First question", q50: "📚 50 questions", q500: "🎓 500 questions", streak3: "🔥 3-day streak", streak7: "🔥 7-day streak",
    streak30: "🌋 30-day streak", quiz1: "🧠 First test", quiz10: "🧠 10 tests", perfect: "🏆 Perfect test", mock: "🎯 Mock exam",
    review: "🔁 10 mistakes fixed", friend: "🤝 Invited a friend", friends5: "👥 5 friends" },
};

const medal = (i) => ["🥇", "🥈", "🥉"][i] || `${i + 1}.`;
const board = (rows) => rows.map((r, i) => `${medal(i)} ${r.me ? "<b>" : ""}${esc(r.name)} — ${r.pts}${r.me ? "</b>" : ""}`).join("\n");
const esc = (s) => String(s).replace(/&/g, "&amp;").replace(/</g, "&lt;").replace(/>/g, "&gt;");

export const X = {
  ru: {
    kb2: { progress: "🏆 Прогресс", plan: "📅 План", subject: "📚 Предмет" },
    subjects: ["Любой", "Математика", "Алгебра", "Геометрия", "Физика", "Химия", "Биология", "Русский язык", "Литература", "Українська мова",
      "История", "Обществознание", "Английский", "География", "Информатика", "Экономика", "Черчение", "Сопромат"],
    subj_pick: (cur) => `📚 <b>Выберите предмет.</b> У каждого предмета свой чат: бот помнит разговор отдельно по каждому.\nСейчас: <b>${esc(cur)}</b>`,
    subj_set: (s, n) => `📚 Чат «<b>${esc(s)}</b>».` + (n ? ` Здесь уже ${n} сообщ. — продолжаем с того же места. /new — начать заново.` : " Пишите вопрос!"),
    subj_any: "Любой",
    mytests_none: "Сохранённых тестов пока нет. Нажмите «🧠 Тренажёр» и напишите тему, например: <i>История Украины, 8 класс, 10 вопросов</i>.",
    mytests_list: "🗂 <b>Мои тесты</b> — нажмите, чтобы пройти ещё раз:",
    mytests_saved: "💾 Тест сохранён в «Мои тесты» (/mytests) — его можно пройти ещё раз.",
    quiz_pick: "🧠 <b>Тест на любую тему</b>\n\nВыберите предмет кнопкой — или сразу напишите тему, класс и число вопросов, например:\n• <i>квадратные уравнения, 8 класс</i>\n• <i>химия: валентность, 15 вопросов</i>\n• <i>Present Perfect</i>",
    quiz_subj_set: (s) => `🧠 Тест: <b>${esc(s)}</b>\n\nНапишите тему и класс (например: <i>${esc(s)}, 7 класс, всё за первую четверть</i>) — или нажмите «Любые темы».`,
    btn_any_topic: "🎲 Любые темы",
    btn_mytests: "🗂 Мои тесты", btn_mt_del: "🗑 Удалить все",
    mytests_cleared: "Список тестов очищен.",
    help:
      "Как пользоваться:\n\n✍️ Напишите вопрос или задачу\n📸 Пришлите фото задания\n🎤 Или запишите голосовое\n📈 Графики: /plot y = x² − 4\n\n" +
      "Команды:\n/new — новый вопрос\n/steps — режим «по шагам» (бот ведёт, а не решает за вас)\n/quiz — тренажёр\n/review — повторить ошибки\n" +
      "/mock — пробный вариант с таймером\n/plan — план подготовки к экзамену\n/check — проверить ДЗ\n/essay — проверить сочинение\n/summary — конспект по фото\n" +
      "/cards — карточки для запоминания\n/me — мой прогресс и значки\n/top — рейтинг недели\n/exam — экзамены\n/pro — Pro\n/gift — подарить Pro\n" +
      "/promo КОД — промокод\n/invite — пригласить друга\n/lang — язык\n/remind — напоминания вкл/выкл\n\n" +
      "👥 В группе: ответьте на фото задания командой /solve",
    btn_pdf: "📄 PDF", btn_tts: "🔊 Озвучить", btn_cards: "🃏 Карточки",
    tts_only_en: "🔊 Озвучка в боте пока работает только для ответов на английском. Ответ на русском можно прослушать в мини-приложении: кнопка 🔊 под ответом.",
    tts_fail: "😕 Не получилось озвучить ответ.",
    nothing_yet: "Сначала задайте вопрос — потом можно будет сделать PDF, карточки или озвучку ответа.",
    pdf_title: "Конспект", pdf_caption: "📄 Ваш конспект в PDF", pdf_fail: "😕 Не получилось сделать PDF.", pdf_sent: "📄 PDF отправлен в чат с ботом.",
    cards_ask: "🃏 Карточки для запоминания\n\nНапишите тему (например «неправильные глаголы» или «формулы площадей») — или нажмите «🃏 Карточки» под любым ответом бота.",
    cards_head: (n) => `🃏 ${n} карточек. Нажмите на скрытый ответ, чтобы проверить себя:`,
    cards_fail: "😕 Не получилось сделать карточки. Попробуйте другую тему.",
    tutor_on: "🪜 Режим «по шагам» включён. Я не буду решать за вас, а буду вести: подсказка → ваш шаг → проверка. Чтобы увидеть всё решение, напишите «покажи решение». Выключить: /steps",
    tutor_off: "Режим «по шагам» выключен — снова даю полные решения.",
    essay_ask: "✍️ Проверка сочинения\n\nПришлите текст сочинения, эссе или письма (можно фото). Если готовитесь к экзамену — выберите его в /exam, тогда проверю по его критериям.",
    plot_help: "📈 Напишите формулы после команды, например:\n/plot y = x² − 4x + 3; y = 2x − 1; x: −2..6\n\nФункции: sqrt, abs, sin, cos, tg, ln, lg, степень ^ или ².",
    plot_fail: (e) => `😕 Не понял формулу: ${e}\n\nПример: /plot y = x^2 - 4; x: -5..5`,
    plot_caption: "📈 График построен точно по формуле",
    streak_up: (n) => `🔥 Серия ${n} дней подряд! Так держать!`,
    streak_keep: (n) => `🔥 У вас серия ${n} дней подряд. Задайте сегодня хотя бы один вопрос или пройдите тест, чтобы её не потерять!`,
    profile: (p, badges) =>
      `🏆 <b>Прогресс: ${esc(p.name)}</b>\n\n⭐ Уровень ${p.level} · ${p.points} очков (до следующего: ${Math.max(p.next_level - p.points, 0)})\n` +
      `📅 На этой неделе: ${p.wpts}\n🔥 Серия: ${p.streak} дн. (рекорд ${p.best_streak})\n\n` +
      `📚 Вопросов: ${p.total}\n🧠 Тестов: ${p.quizzes} (без ошибок: ${p.perfect})\n🎯 Пробных вариантов: ${p.mocks}\n🔁 Ошибок на повторение: ${p.mistakes}` +
      (p.due ? ` (пора повторить: ${p.due} — /review)` : "") +
      `\n\n🎖 Значки (${p.badges.length}/13):\n${p.badges.length ? p.badges.map((b) => BADGES.ru[b]).join("\n") : "пока нет — задайте первый вопрос!"}` +
      (p.plan?.today ? `\n\n📅 Сегодня по плану: ${esc(p.plan.today)}` : ""),
    points_rules: "\n\nОчки: вопрос +1, верный ответ в тесте +2, тест без ошибок +5, исправленная ошибка +3, пробный вариант +10.",
    top: (lb) =>
      `🏆 <b>Рейтинг недели</b>\n\n${lb.top.length ? board(lb.top) : "Пока никого — будьте первым!"}` +
      (lb.rank > 10 ? `\n…\n${lb.rank}. <b>Вы — ${lb.my.pts}</b>` : "") +
      (lb.friends.length ? `\n\n👥 <b>Среди друзей</b>\n${board(lb.friends)}` : "\n\n👥 Пригласите друзей (/invite), чтобы соревноваться с ними.") +
      "\n\nРейтинг обнуляется каждый понедельник.",
    review_none: (next) => next ? `🔁 Сейчас повторять нечего. Следующие вопросы будут готовы ${next}.` : "🔁 Ошибок для повторения нет. Ошибки из тестов попадают сюда и возвращаются через 2 дня.",
    review_start: (n) => `🔁 Повторяем ошибки: ${n} вопросов. Ответите верно — вопрос уйдёт из списка.`,
    review_due: (n) => `🔁 Пора повторить ${n} вопросов, в которых вы ошиблись. Это займёт пару минут!`,
    btn_review: "🔁 Повторить",
    quiz_points: (pts) => `\n⭐ Очков всего: ${pts}`,
    quiz_mistakes: (n) => `\n🔁 Ошибки сохранены — повторим через 2 дня (/review). Всего на повторении: ${n}.`,
    plan_ask: "📅 План подготовки\n\nНапишите одним сообщением: экзамен и предмет, дату экзамена и темы, которые даются тяжело.\n\nНапример: «НМТ математика, 20 мая, плохо с тригонометрией и логарифмами»",
    plan_wait: "⏳ Составляю план…",
    plan_fail: "😕 Не получилось составить план. Напишите подробнее: предмет, дата экзамена, слабые темы.",
    plan_text: (p, list) => `📅 <b>План: ${esc(p.subject)}</b>${p.date ? ` (экзамен ${esc(p.date)})` : ""}\n\nКаждый день пришлю тему дня с тестом.\n\n${list}`,
    plan_mock: "🎯 Пробный вариант (/mock)", plan_review: "🔁 Повторение ошибок (/review)",
    plan_today: (topic, subj) => `📅 Сегодня по плану (${subj}):\n<b>${esc(topic)}</b>\n\nРазберём тему или сразу тест?`,
    btn_plan_quiz: "🧠 Тест по теме", btn_plan_explain: "📚 Объясни тему", btn_plan_delete: "🗑 Удалить план",
    plan_deleted: "План удалён.", plan_nothing: "Сегодня по плану отдых 😌 Можно повторить ошибки: /review",
    plan_explain_q: (topic) => `Объясни тему «${topic}» для подготовки к экзамену: главное, формулы/правила, типичные задания и ошибки.`,
    mock_text: (exam) => `🎯 Пробный вариант${exam ? ` (${exam})` : ""}\n\nЗадания в формате экзамена, таймер и итоговый балл. Откройте его в приложении:`,
    btn_mock: "🎯 Начать пробный вариант",
    gift_btn: "🎁 Подарить Pro",
    gift_text: (s) => `🎁 Подарите другу ⭐ Pro на ${s.pro_days} дней за ${s.price_stars} ⭐.\n\nПосле оплаты пришлю ссылку-подарок — просто перешлите её другу.`,
    gift_ready: (link, code, days) => `🎁 Подарок готов: ⭐ Pro на ${days} дней!\n\nПерешлите другу эту ссылку:\n${link}\n\nИли код: <code>${code}</code> (ввести командой /promo)`,
    gift_share: "📤 Отправить другу", gift_share_text: "🎁 Дарю тебе Pro в боте-помощнике по учёбе!",
    gift_got: (d) => `🎁 Вам подарили ⭐ Pro! Действует до ${d}.`,
    gift_used: (name) => `🎉 ${name} активировал(а) ваш подарок — Pro включён!`,
    remind_on: "🔔 Напоминания включены: план дня, повтор ошибок, серия.", remind_off: "🔕 Напоминания выключены. Включить: /remind",
    group_hi: "👋 Привет! Я помогаю с учёбой.\n\nКак спросить меня в группе:\n• ответьте на фото задания командой /solve\n• или напишите /solve и текст задачи\n• или ответьте на моё сообщение",
    group_empty: "Ответьте командой /solve на сообщение с фото или текстом задания — или напишите задачу после /solve.",
    group_limit: (n) => `😔 У вас закончились бесплатные вопросы на сегодня (${n}). Подключите ⭐ Pro в личке со мной.`,
  },

  uk: {
    kb2: { progress: "🏆 Прогрес", plan: "📅 План", subject: "📚 Предмет" },
    subjects: ["Будь-який", "Математика", "Алгебра", "Геометрія", "Фізика", "Хімія", "Біологія", "Українська мова", "Українська література",
      "Зарубіжна література", "Історія України", "Всесвітня історія", "Англійська мова", "Географія", "Інформатика", "Правознавство", "Економіка", "Креслення", "Опір матеріалів"],
    subj_pick: (cur) => `📚 <b>Оберіть предмет.</b> Для кожного предмета окремий чат: бот пам'ятає розмову окремо по кожному.\nЗараз: <b>${esc(cur)}</b>`,
    subj_set: (s, n) => `📚 Чат «<b>${esc(s)}</b>».` + (n ? ` Тут уже ${n} повідомл. — продовжуємо з того ж місця. /new — почати заново.` : " Пишіть питання!"),
    subj_any: "Будь-який",
    mytests_none: "Збережених тестів поки немає. Натисніть «🧠 Тренажер» і напишіть тему, наприклад: <i>Історія України, 8 клас, 10 питань</i>.",
    mytests_list: "🗂 <b>Мої тести</b> — натисніть, щоб пройти ще раз:",
    mytests_saved: "💾 Тест збережено в «Мої тести» (/mytests) — його можна пройти ще раз.",
    quiz_pick: "🧠 <b>Тест на будь-яку тему</b>\n\nОберіть предмет кнопкою — або одразу напишіть тему, клас і кількість питань, наприклад:\n• <i>квадратні рівняння, 8 клас</i>\n• <i>хімія: валентність, 15 питань</i>\n• <i>Present Perfect</i>",
    quiz_subj_set: (s) => `🧠 Тест: <b>${esc(s)}</b>\n\nНапишіть тему і клас (наприклад: <i>${esc(s)}, 7 клас, усе за першу чверть</i>) — або натисніть «Будь-які теми».`,
    btn_any_topic: "🎲 Будь-які теми",
    btn_mytests: "🗂 Мої тести", btn_mt_del: "🗑 Видалити всі",
    mytests_cleared: "Список тестів очищено.",
    help:
      "Як користуватися:\n\n✍️ Напишіть питання або задачу\n📸 Надішліть фото завдання\n🎤 Або запишіть голосове\n📈 Графіки: /plot y = x² − 4\n\n" +
      "Команди:\n/new — нове питання\n/steps — режим «по кроках» (бот веде, а не розв'язує за вас)\n/quiz — тренажер\n/review — повторити помилки\n" +
      "/mock — пробний варіант з таймером\n/plan — план підготовки до іспиту\n/check — перевірити ДЗ\n/essay — перевірити твір\n/summary — конспект з фото\n" +
      "/cards — картки для запам'ятовування\n/me — мій прогрес і значки\n/top — рейтинг тижня\n/exam — іспити\n/pro — Pro\n/gift — подарувати Pro\n" +
      "/promo КОД — промокод\n/invite — запросити друга\n/lang — мова\n/remind — нагадування увімк/вимк\n\n" +
      "👥 У групі: дайте відповідь на фото завдання командою /solve",
    btn_pdf: "📄 PDF", btn_tts: "🔊 Озвучити", btn_cards: "🃏 Картки",
    tts_only_en: "🔊 Озвучення в боті поки працює лише для відповідей англійською. Українську відповідь можна прослухати в міні-застосунку: кнопка 🔊 під відповіддю.",
    tts_fail: "😕 Не вдалося озвучити відповідь.",
    nothing_yet: "Спершу поставте питання — потім можна буде зробити PDF, картки або озвучення відповіді.",
    pdf_title: "Конспект", pdf_caption: "📄 Ваш конспект у PDF", pdf_fail: "😕 Не вдалося зробити PDF.", pdf_sent: "📄 PDF надіслано в чат з ботом.",
    cards_ask: "🃏 Картки для запам'ятовування\n\nНапишіть тему (наприклад «неправильні дієслова» чи «формули площ») — або натисніть «🃏 Картки» під будь-якою відповіддю бота.",
    cards_head: (n) => `🃏 ${n} карток. Натисніть на приховану відповідь, щоб перевірити себе:`,
    cards_fail: "😕 Не вдалося зробити картки. Спробуйте іншу тему.",
    tutor_on: "🪜 Режим «по кроках» увімкнено. Я не розв'язуватиму за вас, а вестиму: підказка → ваш крок → перевірка. Щоб побачити весь розв'язок, напишіть «покажи розв'язок». Вимкнути: /steps",
    tutor_off: "Режим «по кроках» вимкнено — знову даю повні розв'язки.",
    essay_ask: "✍️ Перевірка твору\n\nНадішліть текст твору, есе або листа (можна фото). Якщо готуєтеся до іспиту — оберіть його в /exam, тоді перевірю за його критеріями.",
    plot_help: "📈 Напишіть формули після команди, наприклад:\n/plot y = x² − 4x + 3; y = 2x − 1; x: −2..6\n\nФункції: sqrt, abs, sin, cos, tg, ln, lg, степінь ^ або ².",
    plot_fail: (e) => `😕 Не зрозумів формулу: ${e}\n\nПриклад: /plot y = x^2 - 4; x: -5..5`,
    plot_caption: "📈 Графік побудовано точно за формулою",
    streak_up: (n) => `🔥 Серія ${n} днів поспіль! Так тримати!`,
    streak_keep: (n) => `🔥 У вас серія ${n} днів поспіль. Поставте сьогодні хоча б одне питання або пройдіть тест, щоб її не втратити!`,
    profile: (p) =>
      `🏆 <b>Прогрес: ${esc(p.name)}</b>\n\n⭐ Рівень ${p.level} · ${p.points} балів (до наступного: ${Math.max(p.next_level - p.points, 0)})\n` +
      `📅 Цього тижня: ${p.wpts}\n🔥 Серія: ${p.streak} дн. (рекорд ${p.best_streak})\n\n` +
      `📚 Питань: ${p.total}\n🧠 Тестів: ${p.quizzes} (без помилок: ${p.perfect})\n🎯 Пробних варіантів: ${p.mocks}\n🔁 Помилок на повторення: ${p.mistakes}` +
      (p.due ? ` (час повторити: ${p.due} — /review)` : "") +
      `\n\n🎖 Значки (${p.badges.length}/13):\n${p.badges.length ? p.badges.map((b) => BADGES.uk[b]).join("\n") : "поки немає — поставте перше питання!"}` +
      (p.plan?.today ? `\n\n📅 Сьогодні за планом: ${esc(p.plan.today)}` : ""),
    points_rules: "\n\nБали: питання +1, правильна відповідь у тесті +2, тест без помилок +5, виправлена помилка +3, пробний варіант +10.",
    top: (lb) =>
      `🏆 <b>Рейтинг тижня</b>\n\n${lb.top.length ? board(lb.top) : "Поки нікого — будьте першим!"}` +
      (lb.rank > 10 ? `\n…\n${lb.rank}. <b>Ви — ${lb.my.pts}</b>` : "") +
      (lb.friends.length ? `\n\n👥 <b>Серед друзів</b>\n${board(lb.friends)}` : "\n\n👥 Запросіть друзів (/invite), щоб змагатися з ними.") +
      "\n\nРейтинг обнуляється щопонеділка.",
    review_none: (next) => next ? `🔁 Зараз повторювати нічого. Наступні питання будуть готові ${next}.` : "🔁 Помилок для повторення немає. Помилки з тестів потрапляють сюди й повертаються через 2 дні.",
    review_start: (n) => `🔁 Повторюємо помилки: ${n} питань. Відповісте правильно — питання зникне зі списку.`,
    review_due: (n) => `🔁 Час повторити ${n} питань, у яких ви помилилися. Це займе пару хвилин!`,
    btn_review: "🔁 Повторити",
    quiz_points: (pts) => `\n⭐ Балів усього: ${pts}`,
    quiz_mistakes: (n) => `\n🔁 Помилки збережено — повторимо через 2 дні (/review). Усього на повторенні: ${n}.`,
    plan_ask: "📅 План підготовки\n\nНапишіть одним повідомленням: іспит і предмет, дату іспиту й теми, які даються важко.\n\nНаприклад: «НМТ математика, 20 травня, погано з тригонометрією та логарифмами»",
    plan_wait: "⏳ Складаю план…",
    plan_fail: "😕 Не вдалося скласти план. Напишіть докладніше: предмет, дата іспиту, слабкі теми.",
    plan_text: (p, list) => `📅 <b>План: ${esc(p.subject)}</b>${p.date ? ` (іспит ${esc(p.date)})` : ""}\n\nЩодня надсилатиму тему дня з тестом.\n\n${list}`,
    plan_mock: "🎯 Пробний варіант (/mock)", plan_review: "🔁 Повторення помилок (/review)",
    plan_today: (topic, subj) => `📅 Сьогодні за планом (${subj}):\n<b>${esc(topic)}</b>\n\nРозберемо тему чи одразу тест?`,
    btn_plan_quiz: "🧠 Тест за темою", btn_plan_explain: "📚 Поясни тему", btn_plan_delete: "🗑 Видалити план",
    plan_deleted: "План видалено.", plan_nothing: "Сьогодні за планом відпочинок 😌 Можна повторити помилки: /review",
    plan_explain_q: (topic) => `Поясни тему «${topic}» для підготовки до іспиту: головне, формули/правила, типові завдання й помилки.`,
    mock_text: (exam) => `🎯 Пробний варіант${exam ? ` (${exam})` : ""}\n\nЗавдання у форматі іспиту, таймер і підсумковий бал. Відкрийте його в застосунку:`,
    btn_mock: "🎯 Почати пробний варіант",
    gift_btn: "🎁 Подарувати Pro",
    gift_text: (s) => `🎁 Подаруйте другу ⭐ Pro на ${s.pro_days} днів за ${s.price_stars} ⭐.\n\nПісля оплати надішлю посилання-подарунок — просто перешліть його другу.`,
    gift_ready: (link, code, days) => `🎁 Подарунок готовий: ⭐ Pro на ${days} днів!\n\nПерешліть другу це посилання:\n${link}\n\nАбо код: <code>${code}</code> (ввести командою /promo)`,
    gift_share: "📤 Надіслати другу", gift_share_text: "🎁 Дарую тобі Pro в боті-помічнику з навчання!",
    gift_got: (d) => `🎁 Вам подарували ⭐ Pro! Діє до ${d}.`,
    gift_used: (name) => `🎉 ${name} активував(-ла) ваш подарунок — Pro увімкнено!`,
    remind_on: "🔔 Нагадування увімкнено: план дня, повторення помилок, серія.", remind_off: "🔕 Нагадування вимкнено. Увімкнути: /remind",
    group_hi: "👋 Привіт! Я допомагаю з навчанням.\n\nЯк запитати мене в групі:\n• дайте відповідь на фото завдання командою /solve\n• або напишіть /solve і текст задачі\n• або дайте відповідь на моє повідомлення",
    group_empty: "Дайте відповідь командою /solve на повідомлення з фото чи текстом завдання — або напишіть задачу після /solve.",
    group_limit: (n) => `😔 У вас закінчилися безкоштовні питання на сьогодні (${n}). Підключіть ⭐ Pro в особистих повідомленнях зі мною.`,
  },

  en: {
    kb2: { progress: "🏆 Progress", plan: "📅 Plan", subject: "📚 Subject" },
    subjects: ["Any", "Math", "Algebra", "Geometry", "Physics", "Chemistry", "Biology", "English", "Literature", "History", "Geography",
      "Computer science", "Economics", "Ukrainian", "Russian", "Technical drawing", "Strength of materials"],
    subj_pick: (cur) => `📚 <b>Pick a subject.</b> Each subject has its own chat: the bot remembers each conversation separately.\nNow: <b>${esc(cur)}</b>`,
    subj_set: (s, n) => `📚 “<b>${esc(s)}</b>” chat.` + (n ? ` ${n} messages here already — picking up where you left off. /new to start over.` : " Ask away!"),
    subj_any: "Any",
    mytests_none: "No saved tests yet. Tap “🧠 Practice” and type a topic, e.g. <i>World War II, grade 9, 10 questions</i>.",
    mytests_list: "🗂 <b>My tests</b> — tap one to take it again:",
    mytests_saved: "💾 Test saved to “My tests” (/mytests) — you can retake it any time.",
    quiz_pick: "🧠 <b>A test on any topic</b>\n\nPick a subject below — or just type a topic, grade and number of questions, e.g.:\n• <i>quadratic equations, grade 8</i>\n• <i>chemistry: valence, 15 questions</i>\n• <i>Present Perfect</i>",
    quiz_subj_set: (s) => `🧠 Test: <b>${esc(s)}</b>\n\nType a topic and grade (e.g. <i>${esc(s)}, grade 7, first term</i>) — or tap “Any topics”.`,
    btn_any_topic: "🎲 Any topics",
    btn_mytests: "🗂 My tests", btn_mt_del: "🗑 Delete all",
    mytests_cleared: "Test list cleared.",
    help:
      "How to use:\n\n✍️ Type a question or problem\n📸 Send a photo of the task\n🎤 Or record a voice message\n📈 Graphs: /plot y = x² − 4\n\n" +
      "Commands:\n/new — new question\n/steps — step-by-step mode (I guide you instead of solving)\n/quiz — practice test\n/review — review mistakes\n" +
      "/mock — timed mock exam\n/plan — exam study plan\n/check — check homework\n/essay — check an essay\n/summary — notes from a photo\n" +
      "/cards — flashcards\n/me — my progress and badges\n/top — weekly leaderboard\n/exam — exams\n/pro — Pro\n/gift — gift Pro\n" +
      "/promo CODE — promo code\n/invite — invite a friend\n/lang — language\n/remind — reminders on/off\n\n" +
      "👥 In a group: reply to a photo of the task with /solve",
    btn_pdf: "📄 PDF", btn_tts: "🔊 Listen", btn_cards: "🃏 Flashcards",
    tts_only_en: "🔊 Voice-over in the bot works for English answers only. You can listen to any answer in the mini app: tap 🔊 under the answer.",
    tts_fail: "😕 Couldn't voice the answer.",
    nothing_yet: "Ask a question first — then you can make a PDF, flashcards or listen to the answer.",
    pdf_title: "Study notes", pdf_caption: "📄 Your notes as PDF", pdf_fail: "😕 Couldn't make the PDF.", pdf_sent: "📄 The PDF was sent to your chat with the bot.",
    cards_ask: "🃏 Flashcards\n\nType a topic (e.g. “irregular verbs” or “area formulas”) — or tap “🃏 Flashcards” under any answer.",
    cards_head: (n) => `🃏 ${n} flashcards. Tap the hidden answer to check yourself:`,
    cards_fail: "😕 Couldn't make flashcards. Try another topic.",
    tutor_on: "🪜 Step-by-step mode is on. I won't solve it for you — I'll guide you: hint → your step → check. To see the full solution, type “show the solution”. Turn off: /steps",
    tutor_off: "Step-by-step mode is off — full solutions again.",
    essay_ask: "✍️ Essay check\n\nSend the text of your essay or letter (a photo is fine). If you're preparing for an exam, pick it in /exam and I'll grade by its criteria.",
    plot_help: "📈 Type the formulas after the command, e.g.:\n/plot y = x² − 4x + 3; y = 2x − 1; x: −2..6\n\nFunctions: sqrt, abs, sin, cos, tan, ln, lg, power ^ or ².",
    plot_fail: (e) => `😕 I couldn't read the formula: ${e}\n\nExample: /plot y = x^2 - 4; x: -5..5`,
    plot_caption: "📈 Graph plotted exactly from the formula",
    streak_up: (n) => `🔥 ${n}-day streak! Keep it up!`,
    streak_keep: (n) => `🔥 You're on a ${n}-day streak. Ask one question or take a test today so you don't lose it!`,
    profile: (p) =>
      `🏆 <b>Progress: ${esc(p.name)}</b>\n\n⭐ Level ${p.level} · ${p.points} points (to next: ${Math.max(p.next_level - p.points, 0)})\n` +
      `📅 This week: ${p.wpts}\n🔥 Streak: ${p.streak} days (best ${p.best_streak})\n\n` +
      `📚 Questions: ${p.total}\n🧠 Tests: ${p.quizzes} (perfect: ${p.perfect})\n🎯 Mock exams: ${p.mocks}\n🔁 Mistakes to review: ${p.mistakes}` +
      (p.due ? ` (due now: ${p.due} — /review)` : "") +
      `\n\n🎖 Badges (${p.badges.length}/13):\n${p.badges.length ? p.badges.map((b) => BADGES.en[b]).join("\n") : "none yet — ask your first question!"}` +
      (p.plan?.today ? `\n\n📅 Today's plan: ${esc(p.plan.today)}` : ""),
    points_rules: "\n\nPoints: question +1, correct test answer +2, perfect test +5, fixed mistake +3, mock exam +10.",
    top: (lb) =>
      `🏆 <b>Weekly leaderboard</b>\n\n${lb.top.length ? board(lb.top) : "Nobody yet — be the first!"}` +
      (lb.rank > 10 ? `\n…\n${lb.rank}. <b>You — ${lb.my.pts}</b>` : "") +
      (lb.friends.length ? `\n\n👥 <b>Friends</b>\n${board(lb.friends)}` : "\n\n👥 Invite friends (/invite) to compete with them.") +
      "\n\nThe leaderboard resets every Monday.",
    review_none: (next) => next ? `🔁 Nothing to review right now. Next questions will be ready ${next}.` : "🔁 No mistakes to review. Mistakes from tests land here and come back after 2 days.",
    review_start: (n) => `🔁 Reviewing mistakes: ${n} questions. Answer correctly and the question leaves the list.`,
    review_due: (n) => `🔁 Time to review ${n} questions you got wrong. It takes a couple of minutes!`,
    btn_review: "🔁 Review",
    quiz_points: (pts) => `\n⭐ Total points: ${pts}`,
    quiz_mistakes: (n) => `\n🔁 Mistakes saved — we'll review them in 2 days (/review). In review: ${n}.`,
    plan_ask: "📅 Study plan\n\nIn one message, write: the exam and subject, the exam date and the topics you find hard.\n\nE.g.: “NMT math, May 20, weak at trigonometry and logarithms”",
    plan_wait: "⏳ Making your plan…",
    plan_fail: "😕 Couldn't make a plan. Please add details: subject, exam date, weak topics.",
    plan_text: (p, list) => `📅 <b>Plan: ${esc(p.subject)}</b>${p.date ? ` (exam ${esc(p.date)})` : ""}\n\nEvery day I'll send the topic of the day with a test.\n\n${list}`,
    plan_mock: "🎯 Mock exam (/mock)", plan_review: "🔁 Review mistakes (/review)",
    plan_today: (topic, subj) => `📅 Today's plan (${subj}):\n<b>${esc(topic)}</b>\n\nExplain the topic or go straight to a test?`,
    btn_plan_quiz: "🧠 Topic test", btn_plan_explain: "📚 Explain topic", btn_plan_delete: "🗑 Delete plan",
    plan_deleted: "Plan deleted.", plan_nothing: "Rest day according to the plan 😌 You can review mistakes: /review",
    plan_explain_q: (topic) => `Explain the topic “${topic}” for exam prep: key ideas, formulas/rules, typical tasks and mistakes.`,
    mock_text: (exam) => `🎯 Mock exam${exam ? ` (${exam})` : ""}\n\nExam-style tasks, a timer and a final score. Open it in the app:`,
    btn_mock: "🎯 Start mock exam",
    gift_btn: "🎁 Gift Pro",
    gift_text: (s) => `🎁 Gift a friend ⭐ Pro for ${s.pro_days} days for ${s.price_stars} ⭐.\n\nAfter payment I'll send a gift link — just forward it to your friend.`,
    gift_ready: (link, code, days) => `🎁 Your gift is ready: ⭐ Pro for ${days} days!\n\nForward this link to your friend:\n${link}\n\nOr the code: <code>${code}</code> (enter with /promo)`,
    gift_share: "📤 Send to a friend", gift_share_text: "🎁 Here's Pro in a study helper bot — my gift!",
    gift_got: (d) => `🎁 You've been gifted ⭐ Pro! Valid until ${d}.`,
    gift_used: (name) => `🎉 ${name} activated your gift — Pro is on!`,
    remind_on: "🔔 Reminders are on: plan of the day, mistake review, streak.", remind_off: "🔕 Reminders are off. Turn on: /remind",
    group_hi: "👋 Hi! I help with studies.\n\nHow to ask me in a group:\n• reply to a photo of the task with /solve\n• or type /solve and the problem\n• or reply to my message",
    group_empty: "Reply with /solve to a message with a photo or text of the task — or type the problem after /solve.",
    group_limit: (n) => `😔 You've used today's free questions (${n}). Get ⭐ Pro in a private chat with me.`,
  },
};
