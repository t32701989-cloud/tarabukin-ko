--!strict
-- Light, fog, weather and sounds of the story: day and night outside, lamps inside. ReplicatedStorage.Bunker.Sky
local Lighting = game:GetService("Lighting")
local folder = script.Parent
local Config = require(folder:WaitForChild("Config")) :: any
local Ambience = require(folder:WaitForChild("Ambience")) :: any
local World = require(folder:WaitForChild("World")) :: any

local Sky = {}
local state: Instance
local deep = 1                                                    -- 1 = in the bunker, 0 = in the street
local dark = 0                                                    -- 1 = night
local air: Atmosphere?, tone: ColorCorrectionEffect?
local snow: ParticleEmitter? = nil
local cloud: BasePart? = nil

local function mix(a: Color3, b: Color3, t: number): Color3
	return a:Lerp(b, t)
end

local DAY, NIGHT, RED_NIGHT = Color3.fromRGB(150, 152, 156), Color3.fromRGB(56, 70, 98), Color3.fromRGB(112, 40, 40)
local INSIDE = Color3.fromRGB(98, 102, 108)

local function theme(): any
	local id = state:GetAttribute("Theme")
	for _, t in ipairs(World.Themes) do
		if t.id == id then
			return t
		end
	end
	return World.Themes[1]
end

function Sky.step(now: number, dt: number, eye: Vector3)
	local inside = eye.Z < -0.5 and eye.Y < 14
	deep += ((inside and 1 or 0) - deep) * math.min(1, dt * 4)
	local phase, day = state:GetAttribute("Phase"), state:GetAttribute("Day") or 1
	local left = (state:GetAttribute("Ends") or 0) - now
	local night = phase == "night"
	dark += ((night and 1 or 0) - dark) * math.min(1, dt * 0.5)
	if phase == "day" then
		local whole = day == 1 and Config.Story.FirstDay or Config.Story.Day
		Lighting.ClockTime = 7 + 10.7 * (1 - math.clamp(left / whole, 0, 1))
	elseif night then
		Lighting.ClockTime = (20 + 8 * (1 - math.clamp(left / Config.Story.Night, 0, 1))) % 24
	else
		Lighting.ClockTime = 6.6
	end
	local t = theme()
	local sky = Color3.fromRGB(t.sky[1], t.sky[2], t.sky[3])
	local moon = night and (day % 10 == 0 or day == Config.Story.Days) and RED_NIGHT or NIGHT
	local out = mix(DAY, moon, dark)
	Lighting.OutdoorAmbient = mix(out, INSIDE, deep)
	Lighting.Ambient = mix(mix(Color3.fromRGB(104, 104, 104), moon, dark), INSIDE, deep)
	Lighting.Brightness = (2.6 - 1.7 * dark) * (1 - deep * 0.7)
	Lighting.ExposureCompensation = 0.1 + 0.3 * dark + 0.1 * deep
	if air then
		air.Density = (t.fog + 0.06 * dark) * (1 - deep * 0.95)
		air.Color = mix(sky, moon, dark)
		air.Decay = mix(mix(sky, Color3.fromRGB(120, 110, 96), 0.5), Color3.fromRGB(20, 24, 34), dark)
		air.Haze = 1.6 - 0.8 * dark
	end
	if tone then
		tone.Saturation = -0.06 - 0.1 * dark
	end
	if cloud then
		cloud.CFrame = CFrame.new(eye.X, eye.Y + 26, math.max(34, eye.Z))
		if snow then
			snow.Enabled = t.snow == true and not inside
		end
	end
	Ambience.level("wind", 1 - deep * 0.92)
	Ambience.level("hall", deep)
end

-- the red smoke over the airdrop
function Sky.smoke(model: Instance)
	local flare = model:WaitForChild("Flare", 5)
	local part = flare and (flare:IsA("BasePart") and flare or flare:FindFirstChildWhichIsA("BasePart", true)) :: BasePart?
	if not part then
		return
	end
	local e = Instance.new("ParticleEmitter")
	e.Name = "Smoke"
	e.Texture, e.Rate, e.Lifetime, e.Speed = "rbxasset://textures/particles/smoke_main.dds", 22, NumberRange.new(6, 9), NumberRange.new(9, 13)
	e.Color = ColorSequence.new(Color3.fromRGB(255, 70, 50), Color3.fromRGB(150, 60, 60))
	e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1.6), NumberSequenceKeypoint.new(1, 13) })
	e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.25), NumberSequenceKeypoint.new(0.7, 0.55), NumberSequenceKeypoint.new(1, 1) })
	e.LightEmission, e.LightInfluence, e.SpreadAngle, e.EmissionDirection = 0.25, 0.4, Vector2.new(7, 7), Enum.NormalId.Top
	e.Acceleration, e.RotSpeed, e.Rotation = Vector3.new(1.2, 1, 0.4), NumberRange.new(-20, 20), NumberRange.new(0, 360)
	local at = Instance.new("Attachment")
	at.CFrame = part.CFrame:Inverse() * CFrame.new(part.Position)      -- straight up, however the flare lies
	at.Parent = part
	e.Parent = at
end

function Sky.start(st: Instance)
	state = st
	air = Lighting:FindFirstChildOfClass("Atmosphere")
	tone = Lighting:FindFirstChildOfClass("ColorCorrectionEffect")
	local part = Instance.new("Part")
	part.Name = "Cloud"
	part.Anchored, part.CanCollide, part.CanTouch, part.CanQuery, part.Transparency, part.Size = true, false, false, false, 1, Vector3.new(90, 1, 90)
	local e = Instance.new("ParticleEmitter")
	e.Texture, e.Rate, e.Lifetime, e.Speed = "rbxasset://textures/particles/sparkles_main.dds", 160, NumberRange.new(5, 7), NumberRange.new(5, 8)
	e.EmissionDirection, e.SpreadAngle, e.Acceleration = Enum.NormalId.Bottom, Vector2.new(14, 14), Vector3.new(1, 0, 0.6)
	e.Size, e.Color = NumberSequence.new(0.28), ColorSequence.new(Color3.fromRGB(255, 255, 255), Color3.fromRGB(255, 255, 255))
	e.Enabled = false
	e.Parent = part
	part.Parent = workspace
	snow, cloud = e, part
	for _, name in ipairs({ "wind", "hall", "drone" }) do
		Ambience.sound(name)
	end
end

return Sky
