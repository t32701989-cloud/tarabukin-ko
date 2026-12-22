-- StatModel: small models for the pictures of strength and money on the screen (ItemIcon photographs them).
local ItemIcon = require(script.Parent.ItemIcon)

-- the camera of ItemIcon looks from the side; this grip turns a model so that it is seen from above at an angle
local VIEW = CFrame.Angles(0, math.rad(116), 0) * CFrame.Angles(math.rad(-12), 0, 0) * CFrame.Angles(0, 0, math.rad(29))
local function grip(turn, down, tilt)
	return CFrame.Angles(0, math.rad(turn), 0) * CFrame.Angles(math.rad(-down), 0, 0) * CFrame.Angles(0, 0, math.rad(tilt)) * VIEW:Inverse()
end

local GREEN, GREEN_D, GREEN_L = Color3.fromRGB(44, 176, 84), Color3.fromRGB(22, 122, 62), Color3.fromRGB(126, 226, 130)
local GOLD, GOLD_L = Color3.fromRGB(255, 176, 32), Color3.fromRGB(255, 214, 92)
local BLUE, BLUE_D, STEEL = Color3.fromRGB(56, 140, 255), Color3.fromRGB(24, 86, 214), Color3.fromRGB(222, 232, 248)

-- { x, y, z, width, height, depth, color, cylinder = true }; a cylinder lies along X
local MODELS = {
	cash = {
		grip = grip(38, 36, 0),
		parts = {
			{ 0, 0, 0, 4.6, 0.5, 2.5, GREEN }, { 0, 0.34, 0, 4.4, 0.18, 2.3, GREEN_D }, { 0, 0.68, 0, 4.6, 0.5, 2.5, GREEN }, { 0, 1.02, 0, 4.4, 0.18, 2.3, GREEN_D },
			{ 0, 1.36, 0, 4.6, 0.5, 2.5, GREEN }, { 0, 1.63, 0, 4, 0.06, 1.9, GREEN_L }, { 0, 1.68, 0, 3.6, 0.06, 1.5, GREEN },
			{ -1.3, 1.73, 0, 0.7, 0.06, 0.7, GREEN_L }, { 1.3, 1.73, 0, 0.7, 0.06, 0.7, GREEN_L },
			{ 0, 0.68, 0, 1.1, 2.24, 2.72, GOLD }, { 0, 1.82, 0, 0.5, 0.06, 2.72, GOLD_L },
		},
	},
	dumbbell = {
		grip = grip(34, 24, 24),
		parts = {
			{ 0, 0, 0, 5.4, 0.56, 0.56, STEEL, true }, { -1.35, 0, 0, 0.7, 2.7, 2.7, BLUE, true }, { 1.35, 0, 0, 0.7, 2.7, 2.7, BLUE, true },
			{ -2.02, 0, 0, 0.6, 2, 2, BLUE_D, true }, { 2.02, 0, 0, 0.6, 2, 2, BLUE_D, true }, { 1.72, 0, 0, 0.08, 1.5, 1.5, STEEL, true },
			{ 2.4, 0, 0, 0.2, 1.1, 1.1, BLUE, true }, { -2.4, 0, 0, 0.2, 1.1, 1.1, BLUE, true },
		},
	},
}

return function(name, size, parent)
	local model = MODELS[name]
	local tool = Instance.new("Tool")
	local handle = Instance.new("Part")
	handle.Name = "Handle"
	handle.Transparency = 1
	handle.Parent = tool
	for _, r in ipairs(model.parts) do
		local part = Instance.new("Part")
		if r[8] then
			part.Shape = Enum.PartType.Cylinder
		end
		part.Size = Vector3.new(r[4], r[5], r[6])
		part.Color = r[7]
		part.CFrame = handle.CFrame * CFrame.new(r[1], r[2], r[3])
		part.Parent = tool
	end
	tool.Grip = model.grip
	local icon = ItemIcon(tool, size, parent)
	tool:Destroy()
	return icon
end
