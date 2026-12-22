-- ShopServer: buying, choosing and selling at the stalls, daily rewards, the leader boards and the stand with the next update. The server owns the prices, the
-- money and the list of bought things; a client only says what it wants.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Shop = ReplicatedStorage:WaitForChild("Shop")
local Config = require(Shop:WaitForChild("Config"))
local Action = Shop:WaitForChild("Action")
local Data = require(ServerScriptService:WaitForChild("PlayerData"))
local NumberFormat = require(ReplicatedStorage:WaitForChild("GameGui"):WaitForChild("NumberFormat"))

local BOARD_ROWS = 8

local place = workspace:WaitForChild("CanyonMap"):WaitForChild("00_FarmSpawn")
local stalls = place:WaitForChild("Shops")

-- true when the player stands at a stall that does this (and sells this kind of goods)
local function near(player, mode, kind)
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	for name, stall in pairs(Config.Stalls) do
		local model = stall.mode == mode and stall.kind == kind and stalls:FindFirstChild(name)
		local zone = model and model:FindFirstChild("Zone")
		if root and zone and (root.Position - zone.Position).Magnitude <= Config.Reach then
			return true
		end
	end
	return false
end

local actions = {}

-- buys a thing; a rope or a bait that is already bought is chosen
function actions.buy(player, session, name)
	local item = Config.find(name)
	if not item or item.gift then
		return false, "gone"
	end
	if not near(player, "buy", item.kind) then
		return false, "far"
	end
	if session.items[name] then
		if item.kind == "weapon" then
			return false, "gone"
		end
		Data.choose(player, item)
		return true, "chosen"
	end
	if Data.stat(player, "Money") < item.price then
		return false, "money_low"
	end
	Data.add(player, "Money", -item.price)
	Data.setItem(player, name, true)
	if item.kind == "weapon" then
		Data.giveTools(player)
	else
		Data.choose(player, item)
	end
	return true, "bought"
end

function actions.sellWeapon(player, session, name)
	local item = Config.find(name)
	if not item or item.kind ~= "weapon" or item.gift or not session.items[name] then
		return false, "gone"
	end
	if not near(player, "sellWeapon") then
		return false, "far"
	end
	Data.setItem(player, name, false)
	for _, tool in ipairs(Data.toolsNamed(player, name)) do
		tool:Destroy()
	end
	Data.add(player, "Money", Config.sellPrice(item))
	return true, Config.sellPrice(item)
end

function actions.sellPet(player, _, object)
	if typeof(object) ~= "Instance" or object.Parent ~= player:FindFirstChild("Pets") then
		return false, "gone"
	end
	local pet = Config.petByName[object.Name]
	if not pet then
		return false, "gone"
	end
	if not near(player, "sellPet") then
		return false, "far"
	end
	object:Destroy()
	Data.add(player, "Money", pet.price)
	return true, pet.price
end

function actions.daily(player, _, index)
	return Data.takeDaily(player, index)
end

Action.OnServerInvoke = function(player, mode, what)
	local action = type(mode) == "string" and actions[mode]
	if not action then
		return false, "gone"
	end
	local session = Data.get(player)
	if not session or session.busy then
		return false, "wait"
	end
	session.busy = true
	local ok, done, info = pcall(action, player, session, what)
	session.busy = false
	if not ok then
		warn("ShopServer: " .. tostring(done))
		return false, "wait"
	end
	return done, info
end

-- leader boards of the players on this server
local function fillBoards()
	for _, board in ipairs(place.Leaderboards:GetChildren()) do
		local rows = board:FindFirstChild("Rows")
		local gui = rows and rows:FindFirstChild("List")
		local label = gui and gui:FindFirstChild("Label")
		if label then
			local list = {}
			for _, player in ipairs(Players:GetPlayers()) do
				table.insert(list, { name = player.DisplayName, value = Data.stat(player, board.Name) })
			end
			table.sort(list, function(a, b)
				if a.value ~= b.value then
					return a.value > b.value
				end
				return a.name < b.name
			end)
			local lines = {}
			for i = 1, BOARD_ROWS do
				lines[i] = i .. ".  " .. (list[i] and (list[i].name .. "  " .. NumberFormat.short(list[i].value)) or "—")
			end
			label.Text = table.concat(lines, "\n")
		end
	end
end

-- the stand with the time until the next update, see Config.Update
local function writeUpdate()
	local model = place:FindFirstChild("UpdateStand")
	local stand = model and model:FindFirstChild("Stand")
	if not stand then
		return
	end
	local left = Config.Update.date and math.max(0, os.time(Config.Update.date) - os.time()) or 0
	local days, h, m, s = math.floor(left / 86400), math.floor(left / 3600) % 24, math.floor(left / 60) % 60, left % 60
	local clock = days > 0 and string.format(Config.Text.updateDays, days, h, m, s) or string.format("%02d:%02d:%02d", h, m, s)
	for name, text in pairs({ Title = Config.Update.title, Time = clock, Sub = Config.Update.hint }) do
		local board = stand:FindFirstChild(name)
		local gui = board and board:FindFirstChildOfClass("SurfaceGui")
		local label = gui and gui:FindFirstChildOfClass("TextLabel")
		if label and label.Text ~= text then
			label.Text = text
		end
	end
end
task.spawn(function()
	while true do
		writeUpdate()
		task.wait(1)
	end
end)

task.spawn(function()
	place:WaitForChild("Leaderboards")
	while true do
		fillBoards()
		task.wait(3)
	end
end)
