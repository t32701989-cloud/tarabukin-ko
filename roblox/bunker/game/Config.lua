--!strict
-- All numbers and texts of the lobby. ReplicatedStorage.Bunker.Config
local Config = {}

Config.MaxPlayers = 6                 -- people in one lift
Config.Wait = 15                      -- seconds before the lift goes
Config.JoinWait = 5                   -- somebody has come in: this many seconds are left (also when you go alone)
Config.SetupTime = 40                 -- time for the choice; then the lift is free again
Config.Ride = 4                       -- seconds from the closed doors to the start

-- The place with the story map. 0 = it is not ready: the lift shows the ride and brings everybody back.
-- When the map is published, write its Place ID here (a place of the SAME game, see README).
Config.StoryPlace = 0

Config.Modes = {
	{ id = "story", name = "СЮЖЕТ", line = "Продержись 365 дней", open = true },
	{ id = "endless", name = "БЕСКОНЕЧНО", line = "В РАЗРАБОТКЕ", open = false },
}

Config.Sounds = {                     -- free sounds of the Roblox library; id = 0 switches a sound off
	wind = { id = 9114228774, volume = 0.35, loop = true },             -- in the yard
	hall = { id = 9114872242, volume = 0.45, loop = true },             -- under the ground
	drone = { id = 1843834827, volume = 0.22, loop = true },            -- quiet music, everywhere
	click = { id = 15675059323, volume = 0.4 },
	join = { id = 9119717523, volume = 0.7 },
	beep = { id = 9114281883, volume = 0.25 },                          -- the last five seconds
	doors = { id = 9116725218, volume = 0.9, speed = 0.7 },
	ride = { id = 9114533164, volume = 0.8 },
	creak = { id = 9116638811, volume = 0.5 },
	alarm = { id = 9113085764, volume = 0.3 },
}

Config.Text = {
	hint = "Спустись в бункер и зайди в любой лифт",
	busy = "Хозяин лифта ещё выбирает. Подожди немного",
	full = "В этом лифте нет мест",
	friends = "Этот лифт только для друзей хозяина",
	friendsDown = "Не получилось проверить друзей. Попробуй ещё раз",
	gone = "Лифт уже уходит",
	late = "Время на выбор вышло",
	endless = "Бесконечный режим ещё в разработке",
	failed = "Не получилось отправить вас в бункер. Попробуйте ещё раз",
	demoTitle = "КАРТА БУНКЕРА ЕЩЁ СТРОИТСЯ",
	demoLine = "Возвращаем вас в лобби",
	day = "ДЕНЬ 1",
	dayLine = "Дверь закрылась. До поверхности 365 дней",
}

function Config.mode(id: any)
	for _, mode in ipairs(Config.Modes) do
		if mode.id == id then
			return mode
		end
	end
	return nil
end

return Config
