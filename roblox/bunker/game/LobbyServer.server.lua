--!strict
-- The lifts of the lobby. ServerScriptService.LobbyServer
--
-- The server decides everything: who is inside, who may come in, when the lift goes. Clients only see attributes:
--   the model of a lift   State (free, setup, wait, launch), Count, Max, Friends, Mode, Ends (server time), Members ("id,id", the first is the host)
--   the player            Lift = number of the lift
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")
local TeleportService = game:GetService("TeleportService")

local folder = ReplicatedStorage:WaitForChild("Bunker")
local Config = require(folder:WaitForChild("Config")) :: any
local Text = Config.Text
local modules = ServerScriptService:WaitForChild("Story")

-- the own server of a party: no lobby, the story begins
if game.PrivateServerId ~= "" and game.PrivateServerOwnerId == 0 then
	local first = Players:GetPlayers()[1] or Players.PlayerAdded:Wait()
	local data: any = first:GetJoinData().TeleportData
	local id = type(data) == "table" and tonumber(data.host) or first.UserId
	local limit = os.clock() + 15
	while not Players:GetPlayerByUserId(id) and os.clock() < limit do
		task.wait(0.2)                                       -- the game belongs to the host: wait a little for the host
	end
	local host = Players:GetPlayerByUserId(id) or Players:GetPlayers()[1] or first
	local mine: any = host:GetJoinData().TeleportData
	local story = require(modules:WaitForChild("Story")) :: any
	story.begin({ host = host.UserId, fresh = type(mine) == "table" and mine.fresh == true and mine.host == host.UserId })
	return
end
folder:SetAttribute("Mode", "lobby")
local over = false                                      -- in Studio the same server goes on with the story
local Save = require(modules:WaitForChild("Save")) :: any

local party = Instance.new("RemoteEvent")
party.Name = "Party"
party.Parent = folder

type Lift = {
	index: number, model: Model, zone: BasePart, block: BasePart, exit: BasePart,
	state: string, members: { Player }, max: number, friends: boolean, mode: string, ends: number, fresh: boolean,
	seen: { [number]: boolean },                       -- who has already changed the timer
}

local lifts: { Lift } = {}
local where: { [Player]: Lift } = {}
local asking: { [Player]: boolean } = {}           -- the list of friends is being checked
local quiet: { [Player]: number } = {}             -- until this time the player is not let in again
local told: { [Player]: number } = {}
local asked: { [Player]: number } = {}

local function now(): number
	return workspace:GetServerTimeNow()
end

local function show(lift: Lift)
	local ids = {}
	for i, p in ipairs(lift.members) do
		ids[i] = tostring(p.UserId)
	end
	local model = lift.model
	model:SetAttribute("Count", #lift.members)
	model:SetAttribute("Max", lift.max)
	model:SetAttribute("Friends", lift.friends)
	model:SetAttribute("Mode", lift.mode)
	model:SetAttribute("Ends", lift.ends)
	model:SetAttribute("Members", table.concat(ids, ","))
	model:SetAttribute("Host", lift.members[1] and lift.members[1].DisplayName or "")
	model:SetAttribute("State", lift.state)
	lift.block.CanCollide = lift.state == "launch"
end

local function free(lift: Lift)
	for _, p in ipairs(lift.members) do
		where[p] = nil
		p:SetAttribute("Lift", nil)
	end
	table.clear(lift.members)
	table.clear(lift.seen)
	lift.state, lift.max, lift.friends, lift.mode, lift.ends = "free", Config.MaxPlayers, false, "", 0
	show(lift)
end

local function rootOf(player: Player): BasePart?
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not character or not humanoid or humanoid.Health <= 0 then
		return nil
	end
	return character:FindFirstChild("HumanoidRootPart") :: BasePart?
end

local function inside(lift: Lift, root: BasePart): boolean
	local at, half = lift.zone.CFrame:PointToObjectSpace(root.Position), lift.zone.Size / 2
	return math.abs(at.X) <= half.X and math.abs(at.Y) <= half.Y and math.abs(at.Z) <= half.Z
end

-- puts the player in front of the lift, with the back to it
local function push(player: Player, lift: Lift, place: number?)
	quiet[player] = os.clock() + 1
	local character = player.Character
	if character and rootOf(player) then
		local side = ((place or math.random(1, 3)) - 1) % 3 - 1
		character:PivotTo(lift.exit.CFrame * CFrame.new(side * 3, 0.5, math.floor(((place or 1) - 1) / 3) * 3) * CFrame.Angles(0, math.pi, 0))
	end
end

local function tell(player: Player, text: string)
	if os.clock() >= (told[player] or 0) then
		told[player] = os.clock() + 1.5
		party:FireClient(player, "note", text)
	end
end

local function leave(player: Player)
	local lift = where[player]
	if not lift then
		return
	end
	where[player] = nil
	player:SetAttribute("Lift", nil)
	table.remove(lift.members, table.find(lift.members, player) :: number)
	if #lift.members == 0 and lift.state ~= "launch" then
		free(lift)
	else
		show(lift)                                       -- the next player becomes the host
	end
end

local function join(player: Player, lift: Lift)
	where[player] = lift
	table.insert(lift.members, player)
	player:SetAttribute("Lift", lift.index)
end

local function refuse(player: Player, lift: Lift, text: string)
	push(player, lift)
	tell(player, text)
end

local function enter(player: Player, lift: Lift)
	if os.clock() < (quiet[player] or 0) then
		push(player, lift)
	elseif lift.state == "free" then
		join(player, lift)
		lift.seen[player.UserId] = true
		lift.state, lift.ends = "setup", now() + Config.SetupTime
		show(lift)
	elseif lift.state == "setup" then
		refuse(player, lift, Text.busy)
	elseif lift.state == "launch" then
		refuse(player, lift, Text.gone)
	elseif #lift.members >= lift.max then
		refuse(player, lift, Text.full)
	else
		if lift.friends then
			asking[player] = true
			local host = lift.members[1]
			local ok, friend = pcall(function()
				return player:IsFriendsWithAsync(host.UserId)
			end)
			asking[player] = nil
			local root = rootOf(player)                       -- a lot may have changed during the question
			if where[player] or not player.Parent or not root or not inside(lift, root) then
				return
			end
			if not ok or not friend then
				refuse(player, lift, ok and Text.friends or Text.friendsDown)
				return
			end
			if lift.state ~= "wait" or not lift.friends or lift.members[1] ~= host or #lift.members >= lift.max then
				return                                             -- the next look at the players decides again
			end
		end
		join(player, lift)
		if not lift.seen[player.UserId] then                -- once for everybody: running in and out does not hold the lift
			lift.seen[player.UserId] = true
			lift.ends = now() + Config.JoinWait
		end
		show(lift)
	end
end

-- true when everybody is on the way
local function teleport(lift: Lift): boolean
	if #lift.members == 0 then
		return false                                         -- everybody has left the game
	end
	local options = Instance.new("TeleportOptions")
	options.ShouldReserveServer = true                   -- an own server for this party
	options:SetTeleportData({ mode = lift.mode, friends = lift.friends, max = lift.max, host = lift.members[1].UserId, size = #lift.members, fresh = lift.fresh })
	for try = 1, 3 do
		local list = table.clone(lift.members)
		if #list == 0 then
			return false
		end
		local ok, message = pcall(function()
			TeleportService:TeleportAsync(game.PlaceId, list, options)    -- this very place: an own server starts the story
		end)
		if ok then
			return true
		end
		warn("Bunker: the teleport failed, try " .. try .. ": " .. tostring(message))
		task.wait(try * 2)
	end
	return false
end

local function launch(lift: Lift)
	lift.state = "launch"
	show(lift)
	task.spawn(function()
		task.wait(Config.Ride)
		if RunService:IsStudio() then                       -- no teleport in Studio: this server becomes the bunker
			over = true
			local story = require(modules:WaitForChild("Story")) :: any
			local host = lift.members[1] or Players:GetPlayers()[1]
			story.begin({ host = host and host.UserId or 0, fresh = lift.fresh })
			return
		end
		if teleport(lift) then
			task.wait(25)                                   -- whoever is still here was not taken
		end
		local list = table.clone(lift.members)
		free(lift)
		for i, p in ipairs(list) do
			push(p, lift, i)
			tell(p, Text.failed)
		end
	end)
end

local function create(player: Player, max: any, friends: any, id: any, fresh: any)
	local lift, mode = where[player], Config.mode(id)
	if not lift or lift.state ~= "setup" or lift.members[1] ~= player then
		return
	end
	if type(max) ~= "number" or max ~= math.floor(max) or max < 1 or max > Config.MaxPlayers or type(friends) ~= "boolean" or not mode then
		return
	end
	if not mode.open then
		tell(player, Text.endless)
		return
	end
	lift.state, lift.max, lift.friends, lift.mode, lift.fresh = "wait", max, friends, mode.id, fresh == true
	lift.ends = now() + (max == 1 and Config.JoinWait or Config.Wait)
	show(lift)
end

party.OnServerEvent:Connect(function(player, what, max, friends, mode, fresh)
	if os.clock() < (asked[player] or 0) then
		return
	end
	asked[player] = os.clock() + 0.15
	if what == "create" then
		create(player, max, friends, mode, fresh)
	elseif what == "now" then                               -- the host does not want to wait
		local lift = where[player]
		if lift and lift.state == "wait" and lift.members[1] == player then
			launch(lift)
		end
	elseif what == "leave" then
		local lift = where[player]
		if lift and lift.state ~= "launch" then
			leave(player)
			push(player, lift)
		end
	end
end)

-- the day of the kept game stands in the window of the host
local function look(player: Player)
	local old = Save.read(player.UserId)
	if old and not old.done and player.Parent then
		player:SetAttribute("Saved", old.day)
	end
end
Players.PlayerAdded:Connect(look)
for _, player in ipairs(Players:GetPlayers()) do
	task.spawn(look, player)
end

Players.PlayerRemoving:Connect(function(player)
	leave(player)
	quiet[player], told[player], asked[player], asking[player] = nil, nil, nil, nil
end)

for i, model in ipairs(workspace:WaitForChild("Lobby"):WaitForChild("Lifts"):GetChildren()) do
	local index = tonumber(string.match(model.Name, "%d+")) or i
	local lift: Lift = {
		index = index, model = model :: Model, zone = model:FindFirstChild("Zone") :: BasePart, block = model:FindFirstChild("Block") :: BasePart,
		exit = model:FindFirstChild("Exit") :: BasePart, state = "free", members = {}, max = Config.MaxPlayers, friends = false, mode = "", ends = 0, fresh = false, seen = {},
	}
	table.insert(lifts, lift)
	free(lift)
end

while not over do
	for _, player in ipairs(Players:GetPlayers()) do
		local root, lift = rootOf(player), where[player]
		if lift then
			if lift.state ~= "launch" and (not root or not inside(lift, root)) then
				leave(player)                                   -- walked out or died
			end
		elseif root and not asking[player] then
			for _, one in ipairs(lifts) do
				if inside(one, root) then
					task.spawn(enter, player, one)
					break
				end
			end
		end
	end
	for _, lift in ipairs(lifts) do
		if lift.state == "setup" and now() >= lift.ends then
			local host = lift.members[1]
			leave(host)
			push(host, lift)
			tell(host, Text.late)
		elseif lift.state == "wait" and now() >= lift.ends then
			launch(lift)
		end
	end
	task.wait(0.1)
end
