# Бот на Cloudflare Workers + Workers AI (бесплатно)

ИИ работает на моделях Cloudflare Workers AI (Llama 4 Scout, запасная Mistral Small 3.1).
Бесплатно в пределах дневного лимита Cloudflare. Ключ Claude не нужен.
PDF читается как текст; чертежи лучше присылать картинкой.

Работает круглосуточно, отдельный сервер не нужен. Адрес Worker:
https://drawings-solver-bot.timoha-game.workers.dev

## Подключение (один раз)
1. Откройте панель Cloudflare: **Workers & Pages → drawings-solver-bot → Settings → Variables and Secrets**.
2. Добавьте секрет (тип **Secret**) `TELEGRAM_BOT_TOKEN`: токен от @BotFather.
3. Откройте в браузере https://drawings-solver-bot.timoha-game.workers.dev/setup.
   Должен появиться ответ `"ok": true` с именем бота. После этого напишите боту в Telegram.

Чтобы ботом пользовались только вы, впишите свой Telegram ID в переменную `ALLOWED_USERS`
(тип **Text**). Если ID несколько, укажите их через запятую.

## Обновление кода
```bash
npm install
npx wrangler deploy
```

## Мини-приложение
Адрес: https://drawings-solver-bot.timoha-game.workers.dev/app. Открывается кнопкой «📐 Открыть» в меню бота.
- **Решить задачу**: чат с ИИ, можно прикрепить фото. Перед отправкой фото сжимается до 1600 px.
- **Калькуляторы**: площадь помещения, бетон, кирпич, плитка.

Сервер принимает запросы только из Telegram, так как проверяет подпись `initData`.
Аватарка бота лежит в файле `tg-bot/avatar.png`.
