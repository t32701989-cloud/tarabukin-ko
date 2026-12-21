-- WinterClient: snow falls around the camera while it is over the spawn area (z < 0). Only this player sees it.
local RunService = game:GetService("RunService")

local HEIGHT = 34
local EDGE = 12                 -- the snow ends a little behind the entrance of the canyon

local cloud = Instance.new("Part")
cloud.Name = "SnowCloud"
cloud.Anchored = true
cloud.CanCollide = false
cloud.CanTouch = false
cloud.CanQuery = false
cloud.CastShadow = false
cloud.Transparency = 1
cloud.Size = Vector3.new(130, 1, 130)

local function layer(size, rate, speed)
	local snow = Instance.new("ParticleEmitter")
	snow.Name = "Snow"
	snow.Texture = "rbxasset://textures/particles/smoke_main.dds"
	snow.Color = ColorSequence.new(Color3.new(1, 1, 1))
	snow.Size = NumberSequence.new(size)
	snow.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.08, 0.05), NumberSequenceKeypoint.new(0.9, 0.05), NumberSequenceKeypoint.new(1, 1),
	})
	snow.LightEmission = 0.4
	snow.LightInfluence = 0
	snow.EmissionDirection = Enum.NormalId.Bottom
	snow.Lifetime = NumberRange.new(5, 6)
	snow.Speed = NumberRange.new(speed * 0.8, speed)
	snow.SpreadAngle = Vector2.new(14, 14)
	snow.RotSpeed = NumberRange.new(-60, 60)
	snow.Rate = rate
	snow.Enabled = false
	snow.Parent = cloud
	return snow
end
local layers = { layer(0.55, 150, 9), layer(0.9, 60, 7) }
cloud.Parent = workspace

local falling = false
RunService.Heartbeat:Connect(function()
	local camera = workspace.CurrentCamera
	if not camera then
		return
	end
	local p = camera.CFrame.Position
	local over = p.Z < EDGE
	if over ~= falling then
		falling = over
		for _, snow in ipairs(layers) do
			snow.Enabled = over
		end
	end
	if over then
		local ahead = p + camera.CFrame.LookVector * 34
		cloud.CFrame = CFrame.new(ahead.X, p.Y + HEIGHT, math.min(ahead.Z, EDGE - 65))
	end
end)
