--!strict
-- All numbers and texts of the lobby. ReplicatedStorage.Bunker.Config
local Config = {}

Config.MaxPlayers = 6                 -- people in one lift
Config.Wait = 20                      -- seconds before the lift goes; nobody comes - the host goes alone
Config.JoinWait = 5                   -- somebody has come in: this many seconds are left (also when you go alone)
Config.SetupTime = 40                 -- time for the choice; then the lift is free again
Config.Ride = 4                       -- seconds from the closed doors to the start

-- The story: numbers of the days
Config.Story = {
	Days = 365,
	FirstDay = 300,                      -- the first day is long: the player learns
	Day = 150,                           -- seconds
	Night = 80,
	Escape = 90,                         -- time to run to the helicopter
}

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
	-- the story
	pistol = { id = 9117399569, volume = 0.5 },
	revolver = { id = 9117399110, volume = 0.6 },
	shotgun = { id = 9118174271, volume = 0.7, speed = 0.75 },
	smg = { id = 9117396996, volume = 0.35, speed = 1.3 },
	rifle = { id = 9118173739, volume = 0.5 },
	sniper = { id = 9118174270, volume = 0.8, speed = 0.9 },
	swing = { id = 9120972321, volume = 0.6 },
	reload = { id = 9116725218, volume = 0.4, speed = 1.8 },
	hit = { id = 9117969584, volume = 0.5 },
	fall = { id = 9113480915, volume = 0.5 },
	growl = { id = 9113980480, volume = 0.5 },
	roar = { id = 9113980512, volume = 0.9 },
	bang = { id = 9116700296, volume = 0.6 },
	cash = { id = 9113728625, volume = 0.5 },
	coin = { id = 9113849492, volume = 0.35 },
	build = { id = 9125672726, volume = 0.5 },
	eat = { id = 9114224859, volume = 0.5 },
	drink = { id = 9114172109, volume = 0.6 },
	siren = { id = 9113073742, volume = 0.25 },
	helicopter = { id = 9113417552, volume = 0.6 },
	boom = { id = 9114224354, volume = 0.6 },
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
	day = "ДЕНЬ 1",
	dayLine = "Дверь закрылась. Продержись 365 дней",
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
