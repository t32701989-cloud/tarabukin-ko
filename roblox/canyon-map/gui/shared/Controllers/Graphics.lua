-- Graphics: the quality setting. A script cannot change the graphics level of the Roblox client, so this
-- does what really helps on this map: on lower settings the decorations of distant worlds are taken out
-- of the scene for this player only. The terrain is never touched and the map on the server stays as it is.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(script.Parent.Parent.Config)
local SettingsStore = require(script.Parent.SettingsStore)

local Graphics = {}

function Graphics.start()
	local map = workspace:WaitForChild("CanyonMap", 20)
	local configModule = ReplicatedStorage:WaitForChild("MapConfig", 5)
	if not (map and configModule) then
		return
	end
	local MapConfig = require(configModule)
	local folders = {}                  -- world id -> { home = world folder, deco = Decorations }
	for _, w in ipairs(MapConfig.Worlds) do
		local home = map:FindFirstChild(w.folder)
		local deco = home and home:FindFirstChild("Decorations")
		if deco then
			folders[w.id] = { home = home, deco = deco }
		end
	end

	local radius = math.huge
	local lastWorld = 1
	local running = false
	local function apply()
		if running then
			return
		end
		running = true
		local again = true
		while again do
			again = false
			local character = Players.LocalPlayer.Character
			local root = character and character:FindFirstChild("HumanoidRootPart")
			local world = root and MapConfig.worldAt(root.Position)
			-- ViewWorld is set by the game while the camera is in another world than the player
			local view = Players.LocalPlayer:GetAttribute("ViewWorld")
			lastWorld = view or world and world.id or root and 1 or lastWorld
			for id, f in pairs(folders) do
				local visible = math.abs(id - lastWorld) <= radius
				local parent = visible and f.home or nil
				if f.deco.Parent ~= parent then
					f.deco.Parent = parent
					again = true
					task.wait()        -- one world per frame, no freezes
					break
				end
			end
		end
		running = false
	end
	SettingsStore.bind("graphics", function(level)
		radius = Config.Graphics[level].radius
		task.spawn(apply)
	end)
	Players.LocalPlayer:GetAttributeChangedSignal("ViewWorld"):Connect(function()
		if radius < math.huge then
			apply()
		end
	end)
	task.spawn(function()
		while true do
			task.wait(1)
			if radius < math.huge then
				apply()
			end
		end
	end)
end

return Graphics
