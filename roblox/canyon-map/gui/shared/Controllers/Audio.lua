-- Audio: connects the volume sliders with real sounds. Two SoundGroups (made by the server script) hold
-- the volumes: SoundService.Music and SoundService.SFX. Every Sound without its own group joins one of
-- them automatically: a looped Sound in SoundService or one with "music" in its name goes to Music,
-- all others go to SFX. Only this player's copy of the sound is changed.
local SoundService = game:GetService("SoundService")

local SettingsStore = require(script.Parent.SettingsStore)

local Audio = {}

function Audio.start()
	local music = SoundService:WaitForChild("Music", 10)
	local sfx = SoundService:WaitForChild("SFX", 10)
	if not (music and sfx) then
		warn("GameGui: SoundGroups Music and SFX not found, is GuiServer running?")
		return
	end
	local function adopt(o)
		if o:IsA("Sound") and o.SoundGroup == nil then
			local isMusic = string.find(string.lower(o.Name), "music", 1, true) or (o.Looped and o.Parent == SoundService)
			o.SoundGroup = isMusic and music or sfx
		end
	end
	for _, root in ipairs({ workspace, SoundService }) do
		root.DescendantAdded:Connect(adopt)
		for _, o in ipairs(root:GetDescendants()) do
			adopt(o)
		end
	end
	SettingsStore.bind("music", function(v) music.Volume = v end)
	SettingsStore.bind("sfx", function(v) sfx.Volume = v end)
end

return Audio
