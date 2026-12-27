--!strict
-- The pads: green when there is enough money, red when not. ReplicatedStorage.Bunker.Pads
local folder = script.Parent
local Builds = require(folder:WaitForChild("Builds")) :: any
local Kit = require(folder:WaitForChild("Kit")) :: any

local Pads = {}
local state: Instance
local home: Instance
type Pad = { part: BasePart, sign: any, ring: BasePart }
local list: { [string]: Pad } = {}
local GREEN, RED, GREY = Color3.fromRGB(72, 220, 96), Color3.fromRGB(220, 58, 46), Color3.fromRGB(236, 172, 50)

local function make(id: string, part: BasePart): Pad
	local ring = Kit.make("Part", {
		Name = "Ring", Anchored = true, CanCollide = false, CanTouch = false, CanQuery = false, CastShadow = false, Material = Enum.Material.Metal, Color = Color3.fromRGB(40, 44, 46),
		Size = Vector3.new(5.6, 0.22, 5.6), CFrame = part.CFrame * CFrame.new(0, -0.06, 0),
	}, part)
	local sign = Kit.make("BillboardGui", { Name = "Price", Adornee = part, Size = UDim2.fromScale(7.4, 3.3), StudsOffsetWorldSpace = Vector3.new(0, 4.6, 0), MaxDistance = 34, LightInfluence = 0 }, part)
	local function text(name: string, y: number, h: number, color: Color3, title: boolean): TextLabel
		local t = Kit.text(name, "", 20, 0, 0, 0, 0, color, sign, title)
		t.Position, t.Size, t.TextScaled = UDim2.fromScale(0, y), UDim2.fromScale(1, h), true
		Kit.make("UIStroke", { Color = Kit.Ink, Thickness = 2 }, t)
		return t
	end
	text("Title", 0, 0.34, Kit.White, true)
	text("Cost", 0.34, 0.38, Kit.Yellow, true)
	text("Info", 0.74, 0.26, Color3.fromRGB(214, 222, 218), false)
	return { part = part, sign = sign, ring = ring }
end

function Pads.refresh()
	local have, level = Kit.map(state:GetAttribute("Have")), Kit.map(state:GetAttribute("Levels"))
	local money = state:GetAttribute("Money") or 0
	local give, use = Builds.power(have, true)
	local open = {}
	for _, id in ipairs(Builds.open(have, level, state:GetAttribute("Day") or 1)) do
		open[id] = true
	end
	for id, pad in pairs(list) do
		if not open[id] then
			pad.part:ClearAllChildren()
			pad.part.Transparency = 1
			list[id] = nil
		end
	end
	for id in pairs(open) do
		local pad = list[id]
		if not pad then
			local part = home:FindFirstChild("Pad_" .. id) :: BasePart?
			if part then
				pad = make(id, part)
				list[id] = pad
			end
		end
		if pad then
			local one = Builds.ById[id]
			local n = level[id] or 0
			local price = Builds.price(id, n)
			local weak = one.use and give < use + one.use
			local color = weak and GREY or money >= price and GREEN or RED
			pad.part.Color, pad.part.Transparency = color, 0.15
			pad.sign.Title.Text = one.name .. (one.level and " " .. n + 1 or "")
			pad.sign.Cost.Text, pad.sign.Cost.TextColor3 = Kit.number(price), color
			pad.sign.Info.Text = weak and "Не хватает энергии: нужно " .. one.use or one.info .. (one.use and " (-" .. one.use .. " энергии)" or "")
		end
	end
end

function Pads.part(id: string): BasePart?
	return list[id] and list[id].part or nil
end

function Pads.step(clock: number)                               -- they breathe a little
	local k = 0.12 + 0.12 * math.sin(clock * 3)
	for _, pad in pairs(list) do
		pad.part.Transparency = k + 0.05
	end
end

function Pads.start(st: Instance)
	state = st
	home = workspace:WaitForChild("Shelter"):WaitForChild("Pads")
	Pads.refresh()
end

return Pads
