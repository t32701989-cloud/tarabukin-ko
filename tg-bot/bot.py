"""
Telegram-бот для решения задач и разбора чертежей на базе Claude.

Умеет:
  - решать текстовые задачи (математика, физика, сопромат, строительные расчёты и т.д.);
  - разбирать фото/сканы чертежей (PNG/JPG) и PDF-файлы;
  - помнить контекст диалога (можно задавать уточняющие вопросы);
  - /new — начать новый диалог.
"""

import asyncio
import base64
import logging
import os
from collections import defaultdict

import anthropic
from aiogram import Bot, Dispatcher, F
from aiogram.enums import ChatAction
from aiogram.filters import Command
from aiogram.types import Message
from dotenv import load_dotenv

load_dotenv()

TELEGRAM_BOT_TOKEN = os.environ["TELEGRAM_BOT_TOKEN"]
ALLOWED_USERS = {
    int(x) for x in os.getenv("ALLOWED_USERS", "").replace(" ", "").split(",") if x
}

MODEL = "claude-opus-5-5"
MAX_HISTORY_MESSAGES = 20  # сколько последних сообщений диалога помнить
TG_LIMIT = 4000  # лимит длины одного сообщения Telegram (4096) с запасом

SYSTEM_PROMPT = """Ты — помощник-инженер в Telegram. Решаешь задачи и разбираешь чертежи.

Что ты делаешь:
- Решаешь задачи по математике, физике, теоретической механике, сопромату, \
строительной механике, начертательной геометрии, инженерной графике, электротехнике.
- Читаешь чертежи (строительные, машиностроительные, планы, разрезы, узлы, схемы): \
определяешь размеры, масштаб, обозначения, материалы; находишь ошибки и несоответствия ГОСТ/ДСТУ/СНиП/ЕСКД; \
считаешь площади, объёмы, количество материалов.
- Если на изображении задача — переписываешь условие, затем решаешь.

Как отвечаешь:
- На языке пользователя (русский или украинский).
- Решение пошагово: Дано → Найти → Решение → Ответ. Формулы пиши простым текстом \
(например: S = a * b = 3 * 4 = 12 м²), без LaTeX, без markdown-таблиц, без ** и #.
- Указывай единицы измерения и проверяй размерность.
- Если что-то на чертеже не читается или данных не хватает — прямо скажи, \
какие допущения ты сделал или что нужно уточнить.
- Будь кратким: Telegram — не место для длинных эссе."""

client = anthropic.AsyncAnthropic()  # читает ANTHROPIC_API_KEY из окружения
bot = Bot(TELEGRAM_BOT_TOKEN)
dp = Dispatcher()

# История диалогов в памяти: user_id -> список сообщений для Claude.
history: dict[int, list] = defaultdict(list)
# Чтобы один пользователь не запускал несколько запросов одновременно.
locks: dict[int, asyncio.Lock] = defaultdict(asyncio.Lock)

IMAGE_TYPES = {"image/jpeg", "image/png", "image/gif", "image/webp"}


def allowed(message: Message) -> bool:
    return not ALLOWED_USERS or (message.from_user and message.from_user.id in ALLOWED_USERS)


def split_text(text: str, limit: int = TG_LIMIT) -> list[str]:
    parts = []
    while len(text) > limit:
        cut = text.rfind("\n", 0, limit)
        if cut < limit // 2:
            cut = limit
        parts.append(text[:cut])
        text = text[cut:].lstrip("\n")
    if text:
        parts.append(text)
    return parts


async def download_b64(file_id: str) -> str:
    file = await bot.get_file(file_id)
    data = await bot.download_file(file.file_path)
    return base64.standard_b64encode(data.read()).decode("utf-8")


async def keep_typing(chat_id: int, stop: asyncio.Event) -> None:
    while not stop.is_set():
        await bot.send_chat_action(chat_id, ChatAction.TYPING)
        try:
            await asyncio.wait_for(stop.wait(), timeout=4)
        except asyncio.TimeoutError:
            pass


async def ask_claude(user_id: int, content: list) -> str:
    """Добавляет сообщение в историю, спрашивает Claude, возвращает текст ответа."""
    msgs = history[user_id]
    msgs.append({"role": "user", "content": content})

    async with client.beta.messages.stream(
        model=MODEL,
        max_tokens=32000,
        system=SYSTEM_PROMPT,
        messages=msgs,
        thinking={"type": "adaptive"},
        output_config={"effort": "high"},
        # Если модель откажется отвечать, запрос автоматически повторится на запасной модели.
        betas=["server-side-fallback-2026-07-01"],
        fallbacks="default",
    ) as stream:
        response = await stream.get_final_message()

    if response.stop_reason == "refusal":
        msgs.pop()
        return "Не могу помочь с этим запросом. Попробуйте переформулировать."

    # Сохраняем ответ целиком (включая блоки размышлений) — так требует API.
    msgs.append({"role": "assistant", "content": response.content})

    # Обрезаем историю, начиная всегда с сообщения пользователя.
    if len(msgs) > MAX_HISTORY_MESSAGES:
        del msgs[: len(msgs) - MAX_HISTORY_MESSAGES]
        while msgs and msgs[0]["role"] != "user":
            msgs.pop(0)

    text = "".join(b.text for b in response.content if b.type == "text").strip()
    if response.stop_reason == "max_tokens":
        text += "\n\n(Ответ обрезан — напишите «продолжи».)"
    return text or "Пустой ответ, попробуйте ещё раз."


async def handle(message: Message, content: list) -> None:
    user_id = message.from_user.id
    lock = locks[user_id]
    if lock.locked():
        await message.answer("⏳ Ещё решаю предыдущую задачу, подождите…")
        return

    async with lock:
        stop = asyncio.Event()
        typing = asyncio.create_task(keep_typing(message.chat.id, stop))
        try:
            answer = await ask_claude(user_id, content)
        except anthropic.RateLimitError:
            answer = "Слишком много запросов. Попробуйте через минуту."
        except anthropic.BadRequestError as e:
            logging.exception("Bad request")
            history[user_id].clear()
            answer = f"Не удалось обработать запрос (возможно, файл слишком большой). История очищена.\n{e.message}"
        except (anthropic.APIStatusError, anthropic.APIConnectionError):
            logging.exception("API error")
            if history[user_id]:
                history[user_id].pop()
            answer = "Сервис временно недоступен, попробуйте ещё раз."
        finally:
            stop.set()
            await typing

    for part in split_text(answer):
        await message.answer(part)


@dp.message(lambda m: not allowed(m))
async def not_allowed(message: Message) -> None:
    await message.answer("Доступ закрыт.")


@dp.message(Command("start", "help"))
async def cmd_start(message: Message) -> None:
    await message.answer(
        "Привет! Я решаю задачи и разбираю чертежи.\n\n"
        "• Напишите условие задачи текстом\n"
        "• Или пришлите фото / скан чертежа или задачи (можно с подписью — что нужно сделать)\n"
        "• PDF тоже подойдёт — отправьте как файл\n"
        "• Лучше качество: отправляйте чертёж «как файл», без сжатия\n\n"
        "Я помню диалог — можно задавать уточняющие вопросы.\n"
        "/new — начать новую задачу"
    )


@dp.message(Command("new", "reset"))
async def cmd_new(message: Message) -> None:
    history.pop(message.from_user.id, None)
    await message.answer("🆕 Начинаем заново. Присылайте задачу.")


@dp.message(F.photo)
async def on_photo(message: Message) -> None:
    photo = message.photo[-1]  # самое большое разрешение
    data = await download_b64(photo.file_id)
    await handle(message, [
        {"type": "image", "source": {"type": "base64", "media_type": "image/jpeg", "data": data}},
        {"type": "text", "text": message.caption or "Разбери это изображение и реши задачу / проанализируй чертёж."},
    ])


@dp.message(F.document)
async def on_document(message: Message) -> None:
    doc = message.document
    mime = doc.mime_type or ""
    if doc.file_size and doc.file_size > 20 * 1024 * 1024:
        await message.answer("Файл больше 20 МБ — Telegram не даёт боту его скачать.")
        return

    caption = message.caption or "Разбери этот файл и реши задачу / проанализируй чертёж."
    if mime in IMAGE_TYPES:
        block = {"type": "image", "source": {"type": "base64", "media_type": mime, "data": await download_b64(doc.file_id)}}
    elif mime == "application/pdf":
        block = {"type": "document", "source": {"type": "base64", "media_type": "application/pdf", "data": await download_b64(doc.file_id)}}
    else:
        await message.answer("Поддерживаются изображения (JPG, PNG, WEBP, GIF) и PDF. "
                             "Чертёж из DWG/DXF сохраните в PDF или PNG.")
        return
    await handle(message, [block, {"type": "text", "text": caption}])


@dp.message(F.text)
async def on_text(message: Message) -> None:
    await handle(message, [{"type": "text", "text": message.text}])


async def main() -> None:
    logging.basicConfig(level=logging.INFO)
    await dp.start_polling(bot)


if __name__ == "__main__":
    asyncio.run(main())
