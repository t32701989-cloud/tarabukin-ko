# Бот на Cloudflare Workers

Работает круглосуточно, отдельный сервер не нужен. Адрес Worker:
https://drawings-solver-bot.timoha-game.workers.dev

## Подключение (один раз)
1. Откройте панель Cloudflare: **Workers & Pages → drawings-solver-bot → Settings → Variables and Secrets**.
2. Добавьте два секрета (тип **Secret**):
   - `TELEGRAM_BOT_TOKEN`: токен от @BotFather;
   - `ANTHROPIC_API_KEY`: ключ с https://console.anthropic.com.
3. Откройте в браузере https://drawings-solver-bot.timoha-game.workers.dev/setup.
   Должен появиться ответ `"ok": true` с именем бота. После этого напишите боту в Telegram.

Чтобы ботом пользовались только вы, впишите свой Telegram ID в переменную `ALLOWED_USERS`
(тип **Text**). Если ID несколько, укажите их через запятую.

## Обновление кода
```bash
npm install
npx wrangler deploy
```
