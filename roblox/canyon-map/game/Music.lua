-- Music: calm tracks one after another (Config.Music). The Sound joins the group SoundService.Music, so the slider "Музыка" in
-- the settings changes its volume. A track that does not load is skipped.
local ContentProvider = game:GetService("ContentProvider")
local SoundService = game:GetService("SoundService")

local Config = require(script.Parent:WaitForChild("Config")).Music

local FADE = 2                   -- seconds of silence growing into music and back

local Music = {}

function Music.start()
	if #Config.tracks == 0 then
		return
	end
	local sound = Instance.new("Sound")
	sound.Name = "GameMusic"
	sound.Volume = 0
	sound.SoundGroup = SoundService:WaitForChild("Music", 10)
	sound.Parent = SoundService

	-- a new random order every time, never the same track twice in a row
	local last = nil
	local function shuffled()
		local list = table.clone(Config.tracks)
		for i = #list, 2, -1 do
			local j = math.random(1, i)
			list[i], list[j] = list[j], list[i]
		end
		if #list > 1 and list[1] == last then
			table.insert(list, table.remove(list, 1))
		end
		return list
	end
	local function play(track)
		sound.SoundId = "rbxassetid://" .. track.id
		pcall(function()
			ContentProvider:PreloadAsync({ sound })
		end)
		local waited = 0
		while not sound.IsLoaded and waited < 8 do
			waited = waited + task.wait(0.25)
		end
		if not sound.IsLoaded or sound.TimeLength <= 0 then
			return false
		end
		last = track
		sound.TimePosition = 0
		sound:Play()
		while sound.Playing do
			local at, long = sound.TimePosition, sound.TimeLength
			sound.Volume = Config.volume * math.clamp(math.min(at, long - at) / FADE, 0.05, 1)
			if at >= long - 0.1 then
				break
			end
			task.wait(0.1)
		end
		sound:Stop()
		return true
	end
	task.spawn(function()
		while true do
			local played = 0
			for _, track in ipairs(shuffled()) do
				if play(track) then
					played = played + 1
					task.wait(3)
				end
			end
			if played == 0 then
				warn("Music: no track could be loaded. Look at the numbers in Config.Music")
				task.wait(60)
			end
		end
	end)
end

return Music
