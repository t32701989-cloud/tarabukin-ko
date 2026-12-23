-- Prizes: the picture of a prize for the windows: the wheel, the season, the shop for coins. A prize is a row of Config.realPrize or
-- Config.wheelPrize.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shop = script.Parent
local Config = require(Shop:WaitForChild("Config"))
local PetModel = require(Shop:WaitForChild("PetModel"))
local Gui = ReplicatedStorage:WaitForChild("GameGui")
local Icons = require(Gui:WaitForChild("Icons"))
local ItemIcon = require(Gui:WaitForChild("Components"):WaitForChild("ItemIcon"))

local Prizes = {}

local function icon(name, size, box, ink)
	local one = Icons.new(name, size, box, nil, ink)
	one.AnchorPoint, one.Position = Vector2.new(0.5, 0.5), UDim2.fromScale(0.5, 0.5)
end
Prizes.icon = icon

local ICON = { money = "cash", strength = "dumbbell", coins = "coin", spins = "wheel", rush = "clover" }

-- fills this box with the picture
function Prizes.picture(prize, size, box)
	box:ClearAllChildren()
	if ICON[prize.kind] then
		icon(ICON[prize.kind], size, box, size / 16)
	elseif prize.kind == "boost" then
		icon(prize.stat == "Money" and "coins" or "bolt", size * 0.94, box, size / 16)
	elseif prize.kind == "pet" then
		local pet = Config.petByName[prize.name]
		if pet then
			local tool = PetModel.tool(pet)
			ItemIcon(tool, size, box)
			tool:Destroy()
		end
	else
		local tool = Shop.Items:FindFirstChild(prize.name)
		if tool then
			ItemIcon(tool, size, box)
		end
	end
end

return Prizes
