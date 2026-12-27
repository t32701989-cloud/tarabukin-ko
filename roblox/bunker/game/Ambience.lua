--!strict
-- Living things of the lobby, only on the screen of the player: mist, fire, lamps that flicker, the searchlight, fans, sounds.
-- ReplicatedStorage.Bunker.Ambience
local SoundService = game:GetService("SoundService")
local folder = script.Parent
local Config = require(folder:WaitForChild("Config")) :: any

local Ambience = {}

type Turn = { parts: { { part: BasePart, at: CFrame } }, axis: CFrame }
type Flicker = { parts: { BasePart }, lights: { { light: Light, power: number } }, seed: number, on: boolean }
type Pulse = { light: Light, power: number, speed: number, seed: number }

local search: Turn? = nil
local fans: { Turn } = {}
local flickers: { Flicker } = {}
local pulses: { Pulse } = {}
local flames: { { part: BasePart, size: Vector3, at: CFrame } } = {}
local eyes: { BasePart } = {}
local loops: { [string]: Sound } = {}

local function turning(model: Instance, axis: CFrame): Turn
	local parts = {}
	for _, part in ipairs(model:GetDescendants()) do
		if part:IsA("BasePart") then
			table.insert(parts, { part = part, at = axis:ToObjectSpace(part.CFrame) })
		end
	end
	return { parts = parts, axis = axis }
end

local function turn(it: Turn, by: CFrame)
	local axis = it.axis * by
	for _, p in ipairs(it.parts) do
		p.part.CFrame = axis * p.at
	end
end

local function flicker(model: Instance)
	local f: Flicker = { parts = {}, lights = {}, seed = math.random() * 50, on = true }
	for _, o in ipairs(model:GetDescendants()) do
		if o:IsA("Light") then
			table.insert(f.lights, { light = o, power = o.Brightness })
		elseif o:IsA("BasePart") and o.Material == Enum.Material.Neon then
			table.insert(f.parts, o)
		end
	end
	table.insert(flickers, f)
end

local function emitter(at: Vector3, size: Vector3, props: { [string]: any })
	local part = Instance.new("Part")
	part.Name = "Mist"
	part.Anchored, part.CanCollide, part.CanTouch, part.CanQuery, part.Transparency = true, false, false, false, 1
	part.Size, part.Position = size, at
	local e = Instance.new("ParticleEmitter") :: any
	for key, value in pairs(props) do
		e[key] = value
	end
	e.Parent = part
	part.Parent = workspace
end

local function mist(at: Vector3, size: Vector3, rate: number, color: Color3)
	emitter(at, size, {
		Texture = "rbxasset://textures/particles/smoke_main.dds", Rate = rate, Lifetime = NumberRange.new(9, 14), Speed = NumberRange.new(0.3, 1), Color = ColorSequence.new(color, color),
		Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 9), NumberSequenceKeypoint.new(1, 17) }), LightInfluence = 0.6,
		Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.4, 0.93), NumberSequenceKeypoint.new(1, 1) }),
		Rotation = NumberRange.new(0, 360), RotSpeed = NumberRange.new(-6, 6), SpreadAngle = Vector2.new(180, 20), Shape = Enum.ParticleEmitterShape.Box,
	})
end

function Ambience.sound(name: string, at: Instance?): Sound?
	local s = Config.Sounds[name]
	if not s or s.id == 0 then
		return nil
	end
	local sound = loops[name]
	if not sound or at then
		sound = Instance.new("Sound")
		sound.Name = name
		sound.SoundId = "rbxassetid://" .. s.id
		sound.Volume, sound.PlaybackSpeed, sound.Looped = s.volume, s.speed or 1, s.loop == true
		if at then
			sound.RollOffMaxDistance = 70
		end
		sound.Parent = at or SoundService
		if at then
			task.delay(6, function()
				sound:Destroy()
			end)
		else
			loops[name] = sound
		end
	end
	sound:Play()
	return sound
end

function Ambience.start()
	local lobby = workspace:WaitForChild("Lobby")
	local tower = lobby:WaitForChild("Yard"):WaitForChild("Tower"):WaitForChild("Search")
	search = turning(tower, (tower:WaitForChild("Axis") :: BasePart).CFrame)
	for _, o in ipairs(lobby:GetDescendants()) do
		if o:IsA("Model") then
			if o.Name == "Flicker" then
				flicker(o)
			elseif o.Name == "Blades" then
				table.insert(fans, turning(o, (o:WaitForChild("Axis") :: BasePart).CFrame))
			elseif o.Name == "Eyes" then
				for _, eye in ipairs(o:GetChildren()) do
					table.insert(eyes, eye :: BasePart)
				end
			end
		elseif o:IsA("PointLight") and o.Parent then
			local lamp = o.Parent :: BasePart
			if lamp.Name == "Blink" or lamp.Name == "Glow" and lamp:FindFirstAncestor("Alarm") then
				table.insert(pulses, { light = o, power = o.Brightness, speed = lamp.Name == "Blink" and 2.2 or 3.4, seed = math.random() * 6 })
			end
		elseif o:IsA("BasePart") and o.Name == "Flame" then
			table.insert(flames, { part = o, size = o.Size, at = o.CFrame })
		end
	end
	mist(Vector3.new(0, 1.5, 62), Vector3.new(130, 1, 104), 9, Color3.fromRGB(150, 168, 182))
	mist(Vector3.new(0, 1, -62), Vector3.new(52, 1, 108), 4, Color3.fromRGB(160, 154, 142))
	local heart = lobby.Yard:FindFirstChild("Heart", true) :: BasePart?
	if heart then
		emitter(heart.Position + Vector3.new(0, 2, 0), Vector3.new(1.4, 0.4, 1.4), {
			Texture = "rbxasset://textures/particles/sparkles_main.dds", Rate = 14, Lifetime = NumberRange.new(1, 2.4), Speed = NumberRange.new(3, 7), LightEmission = 1,
			Color = ColorSequence.new(Color3.fromRGB(255, 190, 80), Color3.fromRGB(255, 80, 20)), SpreadAngle = Vector2.new(22, 22),
			Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.28), NumberSequenceKeypoint.new(1, 0) }),
		})
	end
	for _, name in ipairs({ "wind", "hall", "drone" }) do
		Ambience.sound(name)
	end
end

function Ambience.level(name: string, k: number)
	if loops[name] then
		loops[name].Volume = Config.Sounds[name].volume * k
	end
end

function Ambience.stop()
	for _, sound in pairs(loops) do
		sound:Destroy()
	end
	table.clear(loops)
	for _, o in ipairs(workspace:GetChildren()) do
		if o.Name == "Mist" then
			o:Destroy()
		end
	end
end

function Ambience.step(clock: number, dt: number, eye: Vector3)
	if search then
		turn(search, CFrame.Angles(0, math.sin(clock * 0.22) * 0.75, 0))
	end
	local near = eye.Z < -50
	if near then
		for i, fan in ipairs(fans) do
			turn(fan, CFrame.Angles(clock * (i == 1 and 5 or 3.4), 0, 0))
		end
	end
	for _, f in ipairs(flickers) do
		local t = clock + f.seed
		local on = math.noise(t * 1.3, f.seed) < 0.18 or math.noise(t * 14, f.seed) > 0.05
		if on ~= f.on then
			f.on = on
			for _, l in ipairs(f.lights) do
				l.light.Brightness = on and l.power or 0
			end
			for _, p in ipairs(f.parts) do
				p.Transparency = on and 0 or 0.75
			end
		end
	end
	for _, p in ipairs(pulses) do
		p.light.Brightness = p.power * (0.25 + 0.75 * math.max(0, math.sin(clock * p.speed + p.seed)))
	end
	if eye.Z > 0 then
		for i, f in ipairs(flames) do
			local k = 1 + 0.22 * math.sin(clock * (7 + i * 2.3) + i)
			f.part.Size = Vector3.new(f.size.X, f.size.Y * k, f.size.Z)
			f.part.CFrame = f.at + Vector3.new(0, f.size.Y * (k - 1) / 2, 0)
		end
	end
	-- somebody looks through the window of the big door, but not when you come close
	if eyes[1] then
		local far = (eyes[1].Position - eye).Magnitude > 34
		local open = far and (clock % 9) > 0.25 and (clock % 23) < 17
		for _, e in ipairs(eyes) do
			e.Transparency = open and 0 or 1
		end
	end
	-- the wind stays outside
	local deep = math.clamp((6 - eye.Z) / 24, 0, 1)
	if loops.wind then
		loops.wind.Volume = Config.Sounds.wind.volume * (1 - deep * 0.92)
	end
	if loops.hall then
		loops.hall.Volume = Config.Sounds.hall.volume * deep
	end
end

return Ambience
