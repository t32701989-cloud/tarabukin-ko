-- ShopClient: opens the window of a stall when the player steps into its light circle and closes it on the way out.
-- The button prompt of the stall opens it again.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shop = ReplicatedStorage:WaitForChild("Shop")
local Config = require(Shop:WaitForChild("Config"))
local player = Players.LocalPlayer

-- the interface makes its windows first; the message line is the last of them
local gui = player:WaitForChild("PlayerGui"):WaitForChild("GameWindows")
gui:WaitForChild("Toast")
local window = require(Shop:WaitForChild("ShopWindow")).create(gui)

local shops = workspace:WaitForChild("CanyonMap"):WaitForChild("00_FarmSpawn"):WaitForChild("Shops")
local zones = {}
for name, stall in pairs(Config.Stalls) do
	local zone = shops:WaitForChild(name):WaitForChild("Zone")
	zones[stall] = zone
	zone:WaitForChild("Open").Triggered:Connect(function()
		window.show(stall)
	end)
end

local function stallAt(position)
	for stall, zone in pairs(zones) do
		local d = position - zone.Position
		if d.X * d.X + d.Z * d.Z <= Config.Circle * Config.Circle and math.abs(d.Y) < 20 then
			return stall
		end
	end
	return nil
end

local inside = nil
while true do
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	local stall = root and stallAt(root.Position)
	if stall ~= inside then
		inside = stall
		if stall then
			window.show(stall)
		else
			window.close()
		end
	end
	task.wait(0.15)
end
