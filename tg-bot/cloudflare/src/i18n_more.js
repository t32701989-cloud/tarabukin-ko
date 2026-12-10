// Тексты: страница задач, уровни объяснения, формулы, домашка, дуэли, отчёты, задача дня, учитель, родители, тарифы, заметки, тёмные картинки.

const esc = (s) => String(s ?? "").replace(/&/g, "&amp;").replace(/</g, "&lt;").replace(/>/g, "&gt;");
const pct = (c, n) => (n ? Math.round((100 * c) / n) : 0);
const medal = (i) => ["🥇", "🥈", "🥉"][i] || `${i + 1}.`;
const rows = (list) => list.map((r, i) => `${medal(i)} ${esc(r.name)} — ${r.correct}/${r.total} (${pct(r.correct, r.total)}%)`).join("\n");

export const Y = {
  ru: {
    kb3: { hw: "📝 Домашка", duel: "⚔️ Дуэль" },
    help:
      "Как пользоваться:\n\n✍️ Напишите вопрос или задачу\n📸 Пришлите фото — даже целую страницу, бот спросит, какую задачу решить\n🎤 Или запишите голосовое\n\n" +
      "Учёба:\n/subject — свой чат для каждого предмета\n/new — новый вопрос\n/steps — режим «по шагам»\n/check — проверить решение по строкам\n/essay — проверить сочинение\n" +
      "/summary — конспект по фото\n/formulas — справочник формул (физика 9 класс)\n/plot — график по формуле\n/note — запомнить что-то о вашей учёбе\n\n" +
      "Тесты:\n/quiz — тест на любую тему\n/mytests — мои тесты\n/duel — дуэль с другом\n/daily — задача дня\n/review — повторить ошибки\n/mock — пробный вариант\n/cards — карточки\n\n" +
      "Планы:\n/hw — домашка на завтра (напомню вечером)\n/plan — план подготовки к экзамену\n/me — прогресс · /top — рейтинг · /report — отчёт за неделю\n\n" +
      "Для учителей и родителей:\n/teacher — тест для класса с таблицей результатов\n/parent — ссылка для родителя\n\n" +
      "Ещё: /pro · /gift · /promo · /invite · /exam · /lang · /remind · /dark\n\n👥 В группе: ответьте на фото задания командой /solve",
    // 1. страница задач
    page_found: (n) => `📄 На фото нашёл задач: ${n}. Какую решить?`,
    btn_page_all: "✅ Решить все по порядку",
    page_gone: "Фото уже устарело — пришлите его ещё раз.",
    // 2. уровни
    btn_kid: "👶 Как для 5 класса", btn_uni: "🎓 Как для студента",
    // 4. формулы
    formulas_ask: "📐 Справочник формул\n\nНапишите предмет и класс, например:\n• физика 9 класс\n• геометрия 8 класс, площади\n• химия 10 класс\n\nПришлю шпаргалку и PDF.",
    // 5. домашка
    hw_ask: "📝 Домашка\n\nНапишите, что задали, например:\n«завтра алгебра №245, 247; физика §12 вопросы 1–3; англ. упр. 5 стр. 40»\n\nВечером напомню и помогу с каждым заданием.",
    hw_saved: (list) => `📝 Записал:\n\n${list}\n\nНапомню вечером накануне. Нажмите на задание — помогу прямо сейчас.`,
    hw_none: "📝 Домашки нет. Напишите, что задали, — например «завтра алгебра №245, физика §12».",
    hw_list: (list) => `📝 <b>Ваша домашка</b>\n\n${list}\n\nНажмите на задание, чтобы я помог.`,
    hw_remind: (list) => `🌙 Домашка на завтра:\n\n${list}\n\nНажмите на задание — помогу разобраться.`,
    hw_fail: "😕 Не понял, что задали. Напишите, например: «завтра алгебра №245, физика §12».",
    hw_done: "✅ Отмечено!", hw_cleared: "🗑 Список домашки очищен.",
    btn_hw_add: "➕ Добавить", btn_hw_clear: "🗑 Очистить",
    hw_help_q: (s, task) => `Помоги с домашним заданием по предмету «${s}»: ${task}. Если это номер из учебника и условия нет — попроси прислать фото условия.`,
    // 6. дуэли
    duel_ask: "⚔️ Дуэль\n\nНапишите тему — составлю тест, вы пройдёте его и получите ссылку для друга. Кто наберёт больше?\n\nНапример: «дроби, 6 класс» или «Present Simple».",
    duel_ready: (link, topic) => `⚔️ Дуэль «${esc(topic)}» готова!\n\n1️⃣ Пройдите тест — вопросы ниже.\n2️⃣ Отправьте другу ссылку:\n${link}\n\nКогда друг пройдёт, пришлю результат обоим.`,
    btn_duel_share: "📤 Отправить другу",
    duel_share_text: "Вызываю тебя на дуэль по учёбе! Кто наберёт больше? ⚔️",
    duel_join: (name, topic) => `⚔️ ${esc(name)} вызывает вас на дуэль: «${esc(topic)}». Вопросы ниже — удачи!`,
    duel_board: (topic, list) => `⚔️ <b>Дуэль «${esc(topic)}»</b>\n\n${rows(list)}`,
    duel_wait: "Ждём, пока соперник пройдёт тест…",
    duel_gone: "😕 Дуэль не найдена или устарела.",
    duel_again: "Вы уже прошли этот тест.",
    // 7. отчёт
    report: (r) =>
      `📊 <b>Неделя: ${esc(r.name)}</b>\n\n📚 Вопросов: ${r.q}\n🧠 Тестов: ${r.tests}` + (r.total ? ` · верно ${pct(r.correct, r.total)}%` : "") +
      `\n⭐ Очков за неделю: ${r.pts}\n🔥 Серия: ${r.streak} дн.` + (r.subjects.length ? `\n📘 Предметы: ${esc(r.subjects.join(", "))}` : "") +
      (r.weak.length ? `\n\n⚠️ Слабые темы:\n${r.weak.map((w) => `• ${esc(w.topic)} — ${w.pct}%`).join("\n")}` : "\n\n✅ Слабых тем не видно — так держать!") +
      (r.mistakes ? `\n🔁 Ошибок на повторение: ${r.mistakes}` : ""),
    report_tip: "\n\nСовет: пройдите тест по слабой теме — кнопка ниже.",
    btn_weak_quiz: (t) => `🧠 Тест: ${t}`.slice(0, 60),
    report_empty: "📊 На этой неделе пока нет активности. Задайте вопрос или пройдите тест!",
    // 8. задача дня
    daytask_head: (s) => `🌅 Задача дня · ${s}\nОтветьте правильно — +5 очков!`,
    daytask_right: "🎉 Верно! +5 очков за задачу дня.", daytask_wrong: "Не совсем. Объяснение — в викторине. Завтра будет новая задача!",
    daytask_none: "Задача дня ещё готовится — загляните чуть позже.",
    daytask_done: "Вы уже решали сегодняшнюю задачу. Новая будет завтра!",
    // 9. учитель
    teacher_ask: "👩‍🏫 Режим учителя\n\nНапишите тему теста для класса (можно класс и число вопросов) — или вставьте свои вопросы с ответами, я оформлю их в тест.\n\nНапример: «История Украины, 8 класс, 15 вопросов».\n\nУченики проходят тест по ссылке, а вы видите таблицу результатов: /classes",
    class_ready: (link, topic, n) => `👩‍🏫 Тест для класса готов: «${esc(topic)}», ${n} вопр.\n\nОтправьте ученикам ссылку:\n${link}\n\nРезультаты: кнопка ниже или /classes`,
    class_join: (topic) => `👩‍🏫 Тест от учителя: «${esc(topic)}». Отвечайте на вопросы ниже — результат увидит учитель.`,
    class_done: (c, n) => `✅ Тест сдан: ${c} из ${n}. Результат отправлен учителю.`,
    class_results: (topic, list) => `📊 <b>${esc(topic)}</b> — сдали: ${list.length}\n\n${list.length ? list.map((r, i) => `${i + 1}. ${esc(r.name)} — ${r.correct}/${r.total} (${pct(r.correct, r.total)}%)`).join("\n") : "пока никто"}` +
      (list.length ? `\n\nСредний результат: ${pct(list.reduce((a, r) => a + r.correct, 0), list.reduce((a, r) => a + r.total, 0))}%` : ""),
    class_new: (name, c, n, topic) => `📥 ${esc(name)} сдал(а) «${esc(topic)}»: ${c}/${n}`,
    classes_list: "👩‍🏫 <b>Ваши тесты для класса</b> — нажмите, чтобы увидеть результаты:",
    classes_none: "У вас ещё нет тестов для класса. Создайте: /teacher",
    btn_results: "📊 Результаты", btn_share_class: "📤 Отправить ученикам",
    class_share_text: "Тест от учителя — пройди по ссылке:",
    // 10. родители
    parent_link: (link) => `👨‍👩‍👧 Ссылка для родителя:\n${link}\n\nРодитель откроет её в Telegram и будет раз в неделю получать ваш отчёт: вопросы, тесты, слабые темы. Отключить: /parent off`,
    parent_linked: (name) => `👨‍👩‍👧 Готово! Каждое воскресенье буду присылать отчёт об учёбе: ${esc(name)}. Вот отчёт за эту неделю:`,
    parent_child: (name) => `👨‍👩‍👧 ${esc(name)} теперь получает ваш еженедельный отчёт.`,
    parent_off: "Родители больше не получают отчёты.", parent_bad: "😕 Ссылка недействительна.",
    parent_report_head: (name) => `👨‍👩‍👧 Отчёт об учёбе: ${esc(name)}\n\n`,
    // 11–13. тарифы
    pro_text2: (s) =>
      "⭐ <b>Pro-версия</b>\n\n✅ Без лимита вопросов\n✅ Самый умный ИИ и перепроверка ответов\n✅ Подробные объяснения, как у репетитора\n✅ Тесты до 20 вопросов, пробники, чертежи\n\n" +
      `📅 Месяц: <b>${s.price_stars} ⭐</b> или <b>${s.price_rub} ₽</b>` + (s.discount ? ` <s>${s.base_stars} ⭐ / ${s.base_rub} ₽</s>\n🔥 Скидка ${s.discount}% за серию ${s.disc_streak}+ дней!` : "") +
      `\n🗓 Неделя: ${s.week_stars} ⭐ или ${s.week_rub} ₽\n👨‍👩‍👧 Семья/класс (${s.fam_size} чел., месяц): ${s.fam_stars} ⭐ или ${s.fam_rub} ₽` +
      (!s.discount && s.disc_pct ? `\n\n🔥 Держите серию ${s.disc_streak}+ дней — и месяц будет со скидкой ${s.disc_pct}%.` : "") + "\n\nЧто выбираете?",
    btn_p_month: (n) => `⭐ Месяц — ${n} звёзд`, btn_p_week: (n) => `⭐ Неделя — ${n} звёзд`, btn_p_fam: (n) => `⭐ Семья — ${n} звёзд`,
    btn_c_month: (n) => `💳 Месяц — ${n} ₽ переводом`, btn_c_week: (n) => `💳 Неделя — ${n} ₽`, btn_c_fam: (n) => `💳 Семья — ${n} ₽`,
    fam_ready: (link, code, n) => `👨‍👩‍👧 Семейный Pro активирован! Вы уже в Pro.\n\nОтправьте эту ссылку ещё ${n - 1} людям — им тоже включится Pro:\n${link}\n\nИли код: <code>${code}</code> (/promo ${code})`,
    btn_fam_share: "📤 Поделиться Pro",
    fam_share_text: "Дарю Pro в боте для учёбы — жми по ссылке:",
    // 14. заметки
    note_help: "📌 Заметки для бота\n\nНапишите /note и то, что мне нужно помнить, например:\n/note у нас учебник Мерзляка\n/note учитель требует писать «Дано»\n\nЗаметки свои для каждого предмета. Список: /notes",
    note_saved: (s) => `📌 Запомнил${s ? ` (предмет: ${esc(s)})` : ""}. Буду учитывать в ответах. Список: /notes`,
    notes_list: (s, list) => `📌 <b>Заметки${s ? ` — ${esc(s)}` : ""}</b>\n\n${list.map((n, i) => `${i + 1}. ${esc(n)}`).join("\n")}`,
    notes_none: (s) => `📌 Заметок${s ? ` по предмету «${esc(s)}»` : ""} нет. Добавьте: /note у нас учебник Мерзляка`,
    notes_cleared: "🗑 Заметки удалены.", btn_notes_clear: "🗑 Удалить заметки",
    // 16. тёмные картинки
    dark_on: "🌙 Графики и чертежи теперь в тёмном цвете. Вернуть светлые: /dark",
    dark_off: "☀️ Графики и чертежи снова светлые.",
  },

  uk: {
    kb3: { hw: "📝 Домашка", duel: "⚔️ Дуель" },
    help:
      "Як користуватися:\n\n✍️ Напишіть питання або задачу\n📸 Надішліть фото — навіть цілу сторінку, бот запитає, яку задачу розв'язати\n🎤 Або запишіть голосове\n\n" +
      "Навчання:\n/subject — свій чат для кожного предмета\n/new — нове питання\n/steps — режим «по кроках»\n/check — перевірити розв'язок по рядках\n/essay — перевірити твір\n" +
      "/summary — конспект з фото\n/formulas — довідник формул (фізика 9 клас)\n/plot — графік за формулою\n/note — запам'ятати щось про ваше навчання\n\n" +
      "Тести:\n/quiz — тест на будь-яку тему\n/mytests — мої тести\n/duel — дуель з другом\n/daily — задача дня\n/review — повторити помилки\n/mock — пробний варіант\n/cards — картки\n\n" +
      "Плани:\n/hw — домашка на завтра (нагадаю ввечері)\n/plan — план підготовки до іспиту\n/me — прогрес · /top — рейтинг · /report — звіт за тиждень\n\n" +
      "Для вчителів і батьків:\n/teacher — тест для класу з таблицею результатів\n/parent — посилання для батьків\n\n" +
      "Ще: /pro · /gift · /promo · /invite · /exam · /lang · /remind · /dark\n\n👥 У групі: дайте відповідь на фото завдання командою /solve",
    page_found: (n) => `📄 На фото знайшов задач: ${n}. Яку розв'язати?`,
    btn_page_all: "✅ Розв'язати всі по черзі",
    page_gone: "Фото вже застаріло — надішліть його ще раз.",
    btn_kid: "👶 Як для 5 класу", btn_uni: "🎓 Як для студента",
    formulas_ask: "📐 Довідник формул\n\nНапишіть предмет і клас, наприклад:\n• фізика 9 клас\n• геометрія 8 клас, площі\n• хімія 10 клас\n\nНадішлю шпаргалку і PDF.",
    hw_ask: "📝 Домашка\n\nНапишіть, що задали, наприклад:\n«завтра алгебра №245, 247; фізика §12 питання 1–3; англ. впр. 5 с. 40»\n\nУвечері нагадаю і допоможу з кожним завданням.",
    hw_saved: (list) => `📝 Записав:\n\n${list}\n\nНагадаю ввечері напередодні. Натисніть на завдання — допоможу просто зараз.`,
    hw_none: "📝 Домашки немає. Напишіть, що задали, — наприклад «завтра алгебра №245, фізика §12».",
    hw_list: (list) => `📝 <b>Ваша домашка</b>\n\n${list}\n\nНатисніть на завдання, щоб я допоміг.`,
    hw_remind: (list) => `🌙 Домашка на завтра:\n\n${list}\n\nНатисніть на завдання — допоможу розібратися.`,
    hw_fail: "😕 Не зрозумів, що задали. Напишіть, наприклад: «завтра алгебра №245, фізика §12».",
    hw_done: "✅ Позначено!", hw_cleared: "🗑 Список домашки очищено.",
    btn_hw_add: "➕ Додати", btn_hw_clear: "🗑 Очистити",
    hw_help_q: (s, task) => `Допоможи з домашнім завданням з предмета «${s}»: ${task}. Якщо це номер з підручника і умови немає — попроси надіслати фото умови.`,
    duel_ask: "⚔️ Дуель\n\nНапишіть тему — складу тест, ви пройдете його й отримаєте посилання для друга. Хто набере більше?\n\nНаприклад: «дроби, 6 клас» або «Present Simple».",
    duel_ready: (link, topic) => `⚔️ Дуель «${esc(topic)}» готова!\n\n1️⃣ Пройдіть тест — питання нижче.\n2️⃣ Надішліть другу посилання:\n${link}\n\nКоли друг пройде, надішлю результат обом.`,
    btn_duel_share: "📤 Надіслати другу",
    duel_share_text: "Викликаю тебе на дуель з навчання! Хто набере більше? ⚔️",
    duel_join: (name, topic) => `⚔️ ${esc(name)} викликає вас на дуель: «${esc(topic)}». Питання нижче — успіху!`,
    duel_board: (topic, list) => `⚔️ <b>Дуель «${esc(topic)}»</b>\n\n${rows(list)}`,
    duel_wait: "Чекаємо, поки суперник пройде тест…",
    duel_gone: "😕 Дуель не знайдено або вона застаріла.",
    duel_again: "Ви вже пройшли цей тест.",
    report: (r) =>
      `📊 <b>Тиждень: ${esc(r.name)}</b>\n\n📚 Питань: ${r.q}\n🧠 Тестів: ${r.tests}` + (r.total ? ` · правильно ${pct(r.correct, r.total)}%` : "") +
      `\n⭐ Очок за тиждень: ${r.pts}\n🔥 Серія: ${r.streak} дн.` + (r.subjects.length ? `\n📘 Предмети: ${esc(r.subjects.join(", "))}` : "") +
      (r.weak.length ? `\n\n⚠️ Слабкі теми:\n${r.weak.map((w) => `• ${esc(w.topic)} — ${w.pct}%`).join("\n")}` : "\n\n✅ Слабких тем не видно — так тримати!") +
      (r.mistakes ? `\n🔁 Помилок на повторення: ${r.mistakes}` : ""),
    report_tip: "\n\nПорада: пройдіть тест зі слабкої теми — кнопка нижче.",
    btn_weak_quiz: (t) => `🧠 Тест: ${t}`.slice(0, 60),
    report_empty: "📊 Цього тижня поки немає активності. Поставте питання або пройдіть тест!",
    daytask_head: (s) => `🌅 Задача дня · ${s}\nВідповідайте правильно — +5 очок!`,
    daytask_right: "🎉 Правильно! +5 очок за задачу дня.", daytask_wrong: "Не зовсім. Пояснення — у вікторині. Завтра буде нова задача!",
    daytask_none: "Задача дня ще готується — зазирніть трохи пізніше.",
    daytask_done: "Ви вже розв'язували сьогоднішню задачу. Нова буде завтра!",
    teacher_ask: "👩‍🏫 Режим учителя\n\nНапишіть тему тесту для класу (можна клас і кількість питань) — або вставте свої питання з відповідями, я оформлю їх у тест.\n\nНаприклад: «Історія України, 8 клас, 15 питань».\n\nУчні проходять тест за посиланням, а ви бачите таблицю результатів: /classes",
    class_ready: (link, topic, n) => `👩‍🏫 Тест для класу готовий: «${esc(topic)}», ${n} пит.\n\nНадішліть учням посилання:\n${link}\n\nРезультати: кнопка нижче або /classes`,
    class_join: (topic) => `👩‍🏫 Тест від учителя: «${esc(topic)}». Відповідайте на питання нижче — результат побачить учитель.`,
    class_done: (c, n) => `✅ Тест здано: ${c} з ${n}. Результат надіслано вчителю.`,
    class_results: (topic, list) => `📊 <b>${esc(topic)}</b> — здали: ${list.length}\n\n${list.length ? list.map((r, i) => `${i + 1}. ${esc(r.name)} — ${r.correct}/${r.total} (${pct(r.correct, r.total)}%)`).join("\n") : "поки ніхто"}` +
      (list.length ? `\n\nСередній результат: ${pct(list.reduce((a, r) => a + r.correct, 0), list.reduce((a, r) => a + r.total, 0))}%` : ""),
    class_new: (name, c, n, topic) => `📥 ${esc(name)} здав(ла) «${esc(topic)}»: ${c}/${n}`,
    classes_list: "👩‍🏫 <b>Ваші тести для класу</b> — натисніть, щоб побачити результати:",
    classes_none: "У вас ще немає тестів для класу. Створіть: /teacher",
    btn_results: "📊 Результати", btn_share_class: "📤 Надіслати учням",
    class_share_text: "Тест від учителя — пройди за посиланням:",
    parent_link: (link) => `👨‍👩‍👧 Посилання для батьків:\n${link}\n\nБатьки відкриють його в Telegram і щотижня отримуватимуть ваш звіт: питання, тести, слабкі теми. Вимкнути: /parent off`,
    parent_linked: (name) => `👨‍👩‍👧 Готово! Щонеділі надсилатиму звіт про навчання: ${esc(name)}. Ось звіт за цей тиждень:`,
    parent_child: (name) => `👨‍👩‍👧 ${esc(name)} тепер отримує ваш щотижневий звіт.`,
    parent_off: "Батьки більше не отримують звіти.", parent_bad: "😕 Посилання недійсне.",
    parent_report_head: (name) => `👨‍👩‍👧 Звіт про навчання: ${esc(name)}\n\n`,
    pro_text2: (s) =>
      "⭐ <b>Pro-версія</b>\n\n✅ Без ліміту питань\n✅ Найрозумніший ШІ та перевірка відповідей\n✅ Докладні пояснення, як у репетитора\n✅ Тести до 20 питань, пробники, креслення\n\n" +
      `📅 Місяць: <b>${s.price_stars} ⭐</b> або <b>${s.price_rub} ₽</b>` + (s.discount ? ` <s>${s.base_stars} ⭐ / ${s.base_rub} ₽</s>\n🔥 Знижка ${s.discount}% за серію ${s.disc_streak}+ днів!` : "") +
      `\n🗓 Тиждень: ${s.week_stars} ⭐ або ${s.week_rub} ₽\n👨‍👩‍👧 Сім'я/клас (${s.fam_size} ос., місяць): ${s.fam_stars} ⭐ або ${s.fam_rub} ₽` +
      (!s.discount && s.disc_pct ? `\n\n🔥 Тримайте серію ${s.disc_streak}+ днів — і місяць буде зі знижкою ${s.disc_pct}%.` : "") + "\n\nЩо обираєте?",
    btn_p_month: (n) => `⭐ Місяць — ${n} зірок`, btn_p_week: (n) => `⭐ Тиждень — ${n} зірок`, btn_p_fam: (n) => `⭐ Сім'я — ${n} зірок`,
    btn_c_month: (n) => `💳 Місяць — ${n} ₽ переказом`, btn_c_week: (n) => `💳 Тиждень — ${n} ₽`, btn_c_fam: (n) => `💳 Сім'я — ${n} ₽`,
    fam_ready: (link, code, n) => `👨‍👩‍👧 Сімейний Pro активовано! Ви вже в Pro.\n\nНадішліть це посилання ще ${n - 1} людям — їм теж увімкнеться Pro:\n${link}\n\nАбо код: <code>${code}</code> (/promo ${code})`,
    btn_fam_share: "📤 Поділитися Pro",
    fam_share_text: "Дарую Pro в боті для навчання — тисни на посилання:",
    note_help: "📌 Нотатки для бота\n\nНапишіть /note і те, що мені треба пам'ятати, наприклад:\n/note у нас підручник Мерзляка\n/note вчитель вимагає писати «Дано»\n\nНотатки свої для кожного предмета. Список: /notes",
    note_saved: (s) => `📌 Запам'ятав${s ? ` (предмет: ${esc(s)})` : ""}. Враховуватиму у відповідях. Список: /notes`,
    notes_list: (s, list) => `📌 <b>Нотатки${s ? ` — ${esc(s)}` : ""}</b>\n\n${list.map((n, i) => `${i + 1}. ${esc(n)}`).join("\n")}`,
    notes_none: (s) => `📌 Нотаток${s ? ` з предмета «${esc(s)}»` : ""} немає. Додайте: /note у нас підручник Мерзляка`,
    notes_cleared: "🗑 Нотатки видалено.", btn_notes_clear: "🗑 Видалити нотатки",
    dark_on: "🌙 Графіки й креслення тепер у темному кольорі. Повернути світлі: /dark",
    dark_off: "☀️ Графіки й креслення знову світлі.",
  },

  en: {
    kb3: { hw: "📝 Homework", duel: "⚔️ Duel" },
    help:
      "How to use:\n\n✍️ Type a question or problem\n📸 Send a photo — even a whole page, I'll ask which task to solve\n🎤 Or record a voice message\n\n" +
      "Study:\n/subject — a separate chat per subject\n/new — new question\n/steps — step-by-step mode\n/check — line-by-line check of your solution\n/essay — check an essay\n" +
      "/summary — notes from a photo\n/formulas — formula sheet (physics grade 9)\n/plot — plot a function\n/note — tell me something to remember\n\n" +
      "Tests:\n/quiz — test on any topic\n/mytests — my tests\n/duel — duel a friend\n/daily — problem of the day\n/review — review mistakes\n/mock — mock exam\n/cards — flashcards\n\n" +
      "Plans:\n/hw — homework for tomorrow (evening reminder)\n/plan — exam study plan\n/me — progress · /top — leaderboard · /report — weekly report\n\n" +
      "Teachers and parents:\n/teacher — class test with a results table\n/parent — link for a parent\n\n" +
      "More: /pro · /gift · /promo · /invite · /exam · /lang · /remind · /dark\n\n👥 In a group: reply /solve to a photo of the task",
    page_found: (n) => `📄 I found ${n} tasks in the photo. Which one should I solve?`,
    btn_page_all: "✅ Solve all in order",
    page_gone: "That photo has expired — please send it again.",
    btn_kid: "👶 Like I'm 10", btn_uni: "🎓 University level",
    formulas_ask: "📐 Formula sheet\n\nType a subject and grade, e.g.:\n• physics grade 9\n• geometry grade 8, areas\n• chemistry grade 10\n\nI'll send a cheat sheet and a PDF.",
    hw_ask: "📝 Homework\n\nType what you were given, e.g.:\n“tomorrow algebra #245, 247; physics §12 questions 1–3; English ex. 5 p. 40”\n\nI'll remind you in the evening and help with each task.",
    hw_saved: (list) => `📝 Saved:\n\n${list}\n\nI'll remind you the evening before. Tap a task and I'll help right now.`,
    hw_none: "📝 No homework saved. Type what you were given, e.g. “tomorrow algebra #245, physics §12”.",
    hw_list: (list) => `📝 <b>Your homework</b>\n\n${list}\n\nTap a task and I'll help.`,
    hw_remind: (list) => `🌙 Homework for tomorrow:\n\n${list}\n\nTap a task and I'll help you with it.`,
    hw_fail: "😕 I didn't get what was assigned. Try: “tomorrow algebra #245, physics §12”.",
    hw_done: "✅ Done!", hw_cleared: "🗑 Homework list cleared.",
    btn_hw_add: "➕ Add", btn_hw_clear: "🗑 Clear",
    hw_help_q: (s, task) => `Help me with homework in ${s}: ${task}. If it's a textbook number and the task text is missing, ask me to send a photo of it.`,
    duel_ask: "⚔️ Duel\n\nType a topic — I'll make a test, you take it and get a link for a friend. Who scores more?\n\nE.g. “fractions, grade 6” or “Present Simple”.",
    duel_ready: (link, topic) => `⚔️ Duel “${esc(topic)}” is ready!\n\n1️⃣ Take the test — questions below.\n2️⃣ Send your friend the link:\n${link}\n\nWhen your friend finishes, you'll both get the result.`,
    btn_duel_share: "📤 Send to a friend",
    duel_share_text: "I challenge you to a study duel! Who scores more? ⚔️",
    duel_join: (name, topic) => `⚔️ ${esc(name)} challenges you to a duel: “${esc(topic)}”. Questions below — good luck!`,
    duel_board: (topic, list) => `⚔️ <b>Duel “${esc(topic)}”</b>\n\n${rows(list)}`,
    duel_wait: "Waiting for your opponent to finish…",
    duel_gone: "😕 Duel not found or expired.",
    duel_again: "You've already taken this test.",
    report: (r) =>
      `📊 <b>Week: ${esc(r.name)}</b>\n\n📚 Questions: ${r.q}\n🧠 Tests: ${r.tests}` + (r.total ? ` · ${pct(r.correct, r.total)}% correct` : "") +
      `\n⭐ Points this week: ${r.pts}\n🔥 Streak: ${r.streak} days` + (r.subjects.length ? `\n📘 Subjects: ${esc(r.subjects.join(", "))}` : "") +
      (r.weak.length ? `\n\n⚠️ Weak topics:\n${r.weak.map((w) => `• ${esc(w.topic)} — ${w.pct}%`).join("\n")}` : "\n\n✅ No weak topics — keep it up!") +
      (r.mistakes ? `\n🔁 Mistakes to review: ${r.mistakes}` : ""),
    report_tip: "\n\nTip: take a test on a weak topic — button below.",
    btn_weak_quiz: (t) => `🧠 Test: ${t}`.slice(0, 60),
    report_empty: "📊 No activity this week yet. Ask a question or take a test!",
    daytask_head: (s) => `🌅 Problem of the day · ${s}\nAnswer correctly for +5 points!`,
    daytask_right: "🎉 Correct! +5 points for the problem of the day.", daytask_wrong: "Not quite. See the explanation in the quiz. New problem tomorrow!",
    daytask_none: "Today's problem isn't ready yet — check back a bit later.",
    daytask_done: "You've already solved today's problem. A new one comes tomorrow!",
    teacher_ask: "👩‍🏫 Teacher mode\n\nType a topic for a class test (grade and number of questions optional) — or paste your own questions with answers and I'll turn them into a test.\n\nE.g. “World War II, grade 9, 15 questions”.\n\nStudents take it via a link and you get a results table: /classes",
    class_ready: (link, topic, n) => `👩‍🏫 Class test ready: “${esc(topic)}”, ${n} q.\n\nSend students this link:\n${link}\n\nResults: button below or /classes`,
    class_join: (topic) => `👩‍🏫 Test from your teacher: “${esc(topic)}”. Answer the questions below — your teacher will see the result.`,
    class_done: (c, n) => `✅ Test submitted: ${c} of ${n}. Your teacher has the result.`,
    class_results: (topic, list) => `📊 <b>${esc(topic)}</b> — submitted: ${list.length}\n\n${list.length ? list.map((r, i) => `${i + 1}. ${esc(r.name)} — ${r.correct}/${r.total} (${pct(r.correct, r.total)}%)`).join("\n") : "nobody yet"}` +
      (list.length ? `\n\nAverage: ${pct(list.reduce((a, r) => a + r.correct, 0), list.reduce((a, r) => a + r.total, 0))}%` : ""),
    class_new: (name, c, n, topic) => `📥 ${esc(name)} submitted “${esc(topic)}”: ${c}/${n}`,
    classes_list: "👩‍🏫 <b>Your class tests</b> — tap one to see results:",
    classes_none: "You have no class tests yet. Create one: /teacher",
    btn_results: "📊 Results", btn_share_class: "📤 Send to students",
    class_share_text: "Test from your teacher — open the link:",
    parent_link: (link) => `👨‍👩‍👧 Link for a parent:\n${link}\n\nThey open it in Telegram and get your weekly report: questions, tests, weak topics. Turn off: /parent off`,
    parent_linked: (name) => `👨‍👩‍👧 Done! Every Sunday I'll send a study report for ${esc(name)}. Here's this week's report:`,
    parent_child: (name) => `👨‍👩‍👧 ${esc(name)} now gets your weekly report.`,
    parent_off: "Parents no longer get reports.", parent_bad: "😕 This link is not valid.",
    parent_report_head: (name) => `👨‍👩‍👧 Study report: ${esc(name)}\n\n`,
    pro_text2: (s) =>
      "⭐ <b>Pro</b>\n\n✅ Unlimited questions\n✅ Smartest AI with answer re-checks\n✅ Detailed tutor-style explanations\n✅ Tests up to 20 questions, mock exams, drawings\n\n" +
      `📅 Month: <b>${s.price_stars} ⭐</b> or <b>${s.price_rub} ₽</b>` + (s.discount ? ` <s>${s.base_stars} ⭐ / ${s.base_rub} ₽</s>\n🔥 ${s.discount}% off for a ${s.disc_streak}+ day streak!` : "") +
      `\n🗓 Week: ${s.week_stars} ⭐ or ${s.week_rub} ₽\n👨‍👩‍👧 Family/class (${s.fam_size} people, month): ${s.fam_stars} ⭐ or ${s.fam_rub} ₽` +
      (!s.discount && s.disc_pct ? `\n\n🔥 Keep a ${s.disc_streak}+ day streak and the month is ${s.disc_pct}% off.` : "") + "\n\nWhich one?",
    btn_p_month: (n) => `⭐ Month — ${n} stars`, btn_p_week: (n) => `⭐ Week — ${n} stars`, btn_p_fam: (n) => `⭐ Family — ${n} stars`,
    btn_c_month: (n) => `💳 Month — ${n} ₽ transfer`, btn_c_week: (n) => `💳 Week — ${n} ₽`, btn_c_fam: (n) => `💳 Family — ${n} ₽`,
    fam_ready: (link, code, n) => `👨‍👩‍👧 Family Pro is on! You already have Pro.\n\nSend this link to ${n - 1} more people — they get Pro too:\n${link}\n\nOr the code: <code>${code}</code> (/promo ${code})`,
    btn_fam_share: "📤 Share Pro",
    fam_share_text: "Here's Pro in a study bot for you — open the link:",
    note_help: "📌 Notes for the bot\n\nType /note and what I should remember, e.g.:\n/note our textbook is Cambridge Maths 8\n/note the teacher wants units in every answer\n\nNotes are per subject. List: /notes",
    note_saved: (s) => `📌 Got it${s ? ` (subject: ${esc(s)})` : ""}. I'll keep it in mind. List: /notes`,
    notes_list: (s, list) => `📌 <b>Notes${s ? ` — ${esc(s)}` : ""}</b>\n\n${list.map((n, i) => `${i + 1}. ${esc(n)}`).join("\n")}`,
    notes_none: (s) => `📌 No notes${s ? ` for ${esc(s)}` : ""}. Add one: /note our textbook is Cambridge Maths 8`,
    notes_cleared: "🗑 Notes deleted.", btn_notes_clear: "🗑 Delete notes",
    dark_on: "🌙 Graphs and drawings are now dark. Back to light: /dark",
    dark_off: "☀️ Graphs and drawings are light again.",
  },
};
