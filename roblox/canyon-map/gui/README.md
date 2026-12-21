# Интерфейс для карты-каньона

Файлы для Studio лежат уровнем выше:

| Файл | Когда нужен |
|---|---|
| `CanyonGame.rbxlx` | Карта и интерфейс вместе. Просто открыть. Карта внутри та же самая: сборщик сверяет все 20 820 её объектов и скриптов с `CanyonMap.rbxlx`. |
| `GameGui.rbxmx` | Только интерфейс, если ты уже что-то менял в своём плейсе. |

> ⚠️ Roblox Studio здесь недоступна, поэтому в Studio интерфейс **не проверялся**. Код запускался в имитации Roblox (`tests/`), а картинки в `screenshots/` нарисованы по её координатам. Это макеты, и предметы с числами на них тестовые.
> Если в Output появятся ошибки, пришли их текст и скриншот.

## Установка в уже изменённый плейс

1. В Explorer правой кнопкой по `Workspace` → **Insert from File** → `GameGui.rbxmx`.
2. Включи **View → Command Bar**, вставь строку и нажми Enter:

```lua
local box = workspace:FindFirstChild("GameGui_Install") for _, place in box:GetChildren() do local to = place.Name == "StarterPlayerScripts" and game:GetService("StarterPlayer").StarterPlayerScripts or game:GetService(place.Name) for _, item in place:GetChildren() do local old = to:FindFirstChild(item.Name) if old then old:Destroy() end if item:IsA("BaseScript") then item.Enabled = true end item.Parent = to end end box:Destroy() print("GameGui установлен")
```

Строка раскладывает всё по местам. При обновлении она заменяет прошлую версию интерфейса, другие скрипты не трогает.

## Что работает сразу

| Элемент | Что делает |
|---|---|
| Меню (M) | Имя, аватар, мир и поле, где стоит игрок (из `MapConfig`), точная статистика, переходы |
| Чат | Открывает и закрывает обычный чат Roblox |
| Друзья | Окно приглашения Roblox. Если приглашать нельзя, появляется сообщение |
| Рюкзак (B) | Все `Tool` игрока: выбрать, взять в руки, убрать, назначить слот |
| Панель оружия (1–5) | Те же предметы. Клик, тап, клавиши или L1/R1 на геймпаде |
| Графика | Низкая показывает декор своего мира и соседних, Средняя – трёх миров в каждую сторону, Высокая – всё. Меняется только у самого игрока. Качество графики Roblox скрипт менять не может |
| Видимость | Можно скрыть весь интерфейс, статистику или панель. Шестерёнка остаётся всегда |
| Сохранение настроек | DataStore. В Studio нужен опубликованный плейс и **Game Settings → Security → Enable Studio Access to API Services** |

## Что ждёт твоих систем

Выдуманных данных нет, поэтому сейчас это пусто или ноль:

- **Сила, Монеты, Деньги** начинаются с 0. Никто их пока не начисляет, и между заходами они не сохраняются: это задача экономики игры.
- **Оружия в игре нет**, поэтому слоты пустые.
- **Музыки и звуков в игре нет.** Ползунки уже управляют группами `SoundService.Music` и `SoundService.SFX`.

## Как подключить

**Числа.** Меняй на сервере, интерфейс обновится сам:

```lua
player:SetAttribute("Coins", player:GetAttribute("Coins") + 10)   -- Strength, Coins, Money
```

Если в игре есть `leaderstats` с такими же именами, показываются они.

**Оружие.** Любой обычный `Tool` в `StarterPack` или `Backpack` появится сам. Картинка берётся из `TextureId`, описание из `ToolTip`. Без картинки можно задать атрибут `GuiIcon`: `sword`, `knife`, `hammer` или `box`.

**Звуки.** `Sound` с `music` в имени или зацикленный `Sound` в `SoundService` идёт в музыку, остальные в эффекты.

**Настройка вида.** Цвета, тексты, число слотов и клавиши лежат в `ReplicatedStorage.GameGui.Config`.

## Быстрая проверка в Studio

До запуска, в Command Bar (создаёт пустые тестовые предметы, потом удали их из `StarterPack`):

```lua
for _, t in {{"Тестовый меч", "sword"}, {"Тестовый нож", "knife"}, {"Тестовый молот", "hammer"}} do local x = Instance.new("Tool") x.Name = t[1] x.RequiresHandle = false x:SetAttribute("GuiIcon", t[2]) x.Parent = game.StarterPack end
```

Во время Play переключись на сервер (кнопка **Current: Client**) и выполни:

```lua
for _, p in game.Players:GetPlayers() do p:SetAttribute("Strength", 987) p:SetAttribute("Coins", 12345) p:SetAttribute("Money", 4500000) end
```

Телефон и планшет: вкладка **Test → Device**.

## Устройство

- `shared/` → `ReplicatedStorage.GameGui`: `Config`, `Kit` (кнопки, окна, анимации), `Icons` (рисуются кодом, загружать ничего не надо), `Components` (панели и окна), `Controllers` (данные и системы).
- `client/` → `StarterPlayerScripts.GuiClient`, `server/` → `ServerScriptService.GuiServer`.
- Сервер принимает от клиента только настройки интерфейса и проверяет каждое поле. Числа и предметы клиент только читает, брать предметы в руки умеет сам Roblox.

Пересборка: `python3 tools/build_gui.py`. Тесты: `python3 gui/tests/run.py <luau> <api.lua>`, где `api.lua` делает `make_api.py` из пакета `@rbxts/types`.
