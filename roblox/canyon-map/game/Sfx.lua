-- Sfx: short sounds of the game (Config.Sounds), heard only by this player. They join the group SoundService.SFX, so the slider
-- "Эффекты" in the settings changes them. A sound that does not load stays silent and stops nothing.
local SoundService = game:GetService("SoundService")

local Config = require(script.Parent:WaitForChild("Config"))

local COPIES = 3                 -- the same sound at the same time

local Sfx = {}
local ready = {}                 -- name -> { copies, next }

-- louder: 1 = as in Config, pitch: 1.2 = higher
function Sfx.play(name, louder, pitch)
	local info = Config.Sounds[name]
	if not info or info.id == 0 then
		return
	end
	local list = ready[name]
	if not list then
		list = { next = 1 }
		ready[name] = list
	end
	local sound = list[list.next]
	if not sound then
		sound = Instance.new("Sound")
		sound.Name = "Fx" .. name
		sound.SoundId = "rbxassetid://" .. info.id
		sound.SoundGroup = SoundService:FindFirstChild("SFX")
		sound.Parent = SoundService
		list[list.next] = sound
	end
	list.next = list.next % COPIES + 1
	sound.Volume = info.volume * (louder or 1)
	sound.PlaybackSpeed = (info.speed or 1) * (pitch or 1)
	sound.TimePosition = 0
	sound:Play()
end

-- one copy of every sound is made at the start, so that the first one does not come late
function Sfx.start()
	for name, info in pairs(Config.Sounds) do
		if info.id ~= 0 and not ready[name] then
			local sound = Instance.new("Sound")
			sound.Name = "Fx" .. name
			sound.SoundId = "rbxassetid://" .. info.id
			sound.SoundGroup = SoundService:FindFirstChild("SFX")
			sound.Parent = SoundService
			ready[name] = { sound, next = 1 }
		end
	end
end

return Sfx
