-- Equipment: the player's items. It does not keep its own list: items are ordinary Roblox Tools from
-- player.Backpack and from the character, which the server gives out. Equipping goes through
-- Humanoid:EquipTool, so it works with every weapon made as a Tool.
-- Optional on a Tool: ToolTip (description), Color3Value "GuiColor" (color of its card), TextureId (picture).
-- Without a picture the icon shows the model of the Tool itself; a Tool without a model can choose a drawn icon
-- with the attribute GuiIcon = "sword", "knife", "hammer".
local Players = game:GetService("Players")

local Config = require(script.Parent.Parent.Config)

local Equipment = {}

local player = Players.LocalPlayer
local listeners = {}
local order = setmetatable({}, { __mode = "k" })   -- tool -> number of its first appearance
local nextOrder = 0
local version = setmetatable({}, { __mode = "k" }) -- tool -> number that grows when its model changes
local items = {}                                   -- list of { tool, key, name, equipped, version }
local slots = {}                                   -- slot number -> item key
local pending = false

local changed

local function collect()
	local tools = {}
	local function scan(container)
		if container then
			for _, child in ipairs(container:GetChildren()) do
				if child:IsA("Tool") then
					if not order[child] then
						nextOrder = nextOrder + 1
						order[child] = nextOrder
						version[child] = 0
						child.DescendantAdded:Connect(function()      -- parts may arrive after the Tool itself
							version[child] = version[child] + 1
							changed()
						end)
					end
					table.insert(tools, child)
				end
			end
		end
	end
	scan(player.Character)
	scan(player:FindFirstChildOfClass("Backpack"))
	table.sort(tools, function(a, b) return order[a] < order[b] end)

	-- the key survives a respawn: the name and the number among items with the same name
	local count = {}
	local list = {}
	for _, tool in ipairs(tools) do
		count[tool.Name] = (count[tool.Name] or 0) + 1
		table.insert(list, {
			tool = tool,
			name = tool.Name,
			key = tool.Name .. "#" .. count[tool.Name],
			equipped = tool.Parent == player.Character,
			version = version[tool],
		})
	end
	return list
end

local function assignSlots()
	local present, placed = {}, {}
	for _, item in ipairs(items) do
		present[item.key] = true
	end
	for i = 1, Config.HotbarSlots do
		if slots[i] then
			placed[slots[i]] = true
		end
	end
	for _, item in ipairs(items) do
		if not placed[item.key] then
			local free = nil
			for i = 1, Config.HotbarSlots do
				if not slots[i] then
					free = i
					break
				end
			end
			if not free then
				-- a slot whose item is gone can be reused
				for i = 1, Config.HotbarSlots do
					if not present[slots[i]] then
						free = i
						break
					end
				end
			end
			if not free then
				return
			end
			slots[free] = item.key
			placed[item.key] = true
		end
	end
end

local function refresh()
	pending = false
	items = collect()
	assignSlots()
	for _, fn in ipairs(listeners) do
		fn()
	end
end

-- several changes in one moment (respawn, switching weapons) become one update
function changed()
	if not pending then
		pending = true
		task.defer(refresh)
	end
end

function Equipment.items()
	return items
end

function Equipment.find(key)
	for _, item in ipairs(items) do
		if item.key == key then
			return item
		end
	end
	return nil
end

function Equipment.equipped()
	for _, item in ipairs(items) do
		if item.equipped then
			return item
		end
	end
	return nil
end

function Equipment.inSlot(index)
	return slots[index] and Equipment.find(slots[index]) or nil
end

function Equipment.slotOf(key)
	for i = 1, Config.HotbarSlots do
		if slots[i] == key then
			return i
		end
	end
	return nil
end

-- Puts an item into a slot; if it was in another slot, the two items change places.
function Equipment.bindSlot(index, key)
	if index < 1 or index > Config.HotbarSlots or not Equipment.find(key) then
		return
	end
	local from = Equipment.slotOf(key)
	if from == index then
		return
	end
	local other = slots[index]
	slots[index] = key
	if from then
		slots[from] = other
	end
	changed()
end

local function humanoid()
	local character = player.Character
	local h = character and character:FindFirstChildOfClass("Humanoid")
	if h and h.Health > 0 then
		return h
	end
	return nil
end

function Equipment.equip(key)
	local h, item = humanoid(), Equipment.find(key)
	if h and item and not item.equipped then
		h:EquipTool(item.tool)
	end
end

function Equipment.unequip()
	local h = humanoid()
	if h then
		h:UnequipTools()
	end
end

function Equipment.toggle(key)
	local item = Equipment.find(key)
	if item and item.equipped then
		Equipment.unequip()
	elseif item then
		Equipment.equip(key)
	end
end

function Equipment.toggleSlot(index)
	local item = Equipment.inSlot(index)
	if item then
		Equipment.toggle(item.key)
	end
end

-- step = 1 or -1: the next filled slot
function Equipment.cycle(step)
	local n = Config.HotbarSlots
	local item = Equipment.equipped()
	local start = item and Equipment.slotOf(item.key) or (step > 0 and 0 or n + 1)
	for i = 1, n do
		local index = (start + step * i - 1) % n + 1
		local candidate = Equipment.inSlot(index)
		if candidate and not candidate.equipped then
			Equipment.equip(candidate.key)
			return
		end
	end
end

function Equipment.onChanged(fn)
	table.insert(listeners, fn)
	fn()
end

function Equipment.start()
	local function watch(container)
		container.ChildAdded:Connect(function(child)
			if child:IsA("Tool") then
				changed()
			end
		end)
		container.ChildRemoved:Connect(function(child)
			if child:IsA("Tool") then
				changed()
			end
		end)
		changed()
	end
	player.CharacterAdded:Connect(watch)
	if player.Character then
		watch(player.Character)
	end
	player.ChildAdded:Connect(function(child)          -- a new Backpack appears after every respawn
		if child:IsA("Backpack") then
			watch(child)
		end
	end)
	local backpack = player:FindFirstChildOfClass("Backpack")
	if backpack then
		watch(backpack)
	end
	refresh()
end

return Equipment
