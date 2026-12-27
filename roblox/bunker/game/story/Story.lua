--!strict
-- The story: 365 days, one after the other. ServerScriptService.Story.Story
--
-- State for the clients: attributes of ReplicatedStorage.Bunker.State
--   Day, Phase (day, night, end), Ends (server time), Money, Have, Levels, Stash, Closed, Broken, Gate, GateMax, Give, Use, Fuel, FuelMax, Power,
--   Block, Theme, Place, Seed, Trader, Offers, Swap, Rack, Drop, Left, Boss
-- Remotes: Do (client -> server), Say (server -> client), Mob (zombies, unreliable)
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TeleportService = game:GetService("TeleportService")

local here = script.Parent
local folder = ReplicatedStorage:WaitForChild("Bunker")

local Story = {}

local S: any = {
	Config = require(folder:WaitForChild("Config")), Goods = require(folder:WaitForChild("Goods")), Builds = require(folder:WaitForChild("Builds")),
	Foes = require(folder:WaitForChild("Foes")), World = require(folder:WaitForChild("World")), Cells = require(folder:WaitForChild("Cells")),
	Base = require(here:WaitForChild("Base")), Bag = require(here:WaitForChild("Bag")), Horde = require(here:WaitForChild("Horde")),
	Street = require(here:WaitForChild("Street")), Trade = require(here:WaitForChild("Trade")),
	art = folder:WaitForChild("Art"), rng = Random.new(),
	players = {}, day = 1, phase = "day", money = 50, have = {}, level = {}, stash = {}, fuel = 0, gate = nil, kills = 0, built = 0, sold = 0, taken = 0, nightMoney = 0,
}
local Save = require(here:WaitForChild("Save")) :: any
local Config = S.Config.Story
Story.S = S

local state = Instance.new("Folder")
local doing, saying: RemoteEvent, RemoteEvent
local ends = 0
local host = 0
local kept: { [string]: any } = {}                                -- the things of the players by their number
local canSave, finished = false, false
local started = false

function S.set(key: string, value: any)
	state:SetAttribute(key, value)
end
function S.say(player: Player?, ...: any)
	if player then
		saying:FireClient(player, ...)
	else
		saying:FireAllClients(...)
	end
end
function S.note(player: Player?, text: string)
	S.say(player, "note", text)
end
function S.pay(n: number)
	S.money = math.max(0, math.floor(S.money + n + 0.5))
	S.set("Money", S.money)
end
function S.human(player: Player): Humanoid?
	local character = player.Character
	return character and character:FindFirstChildOfClass("Humanoid") or nil
end
function S.root(player: Player): BasePart?
	local humanoid = S.human(player)
	if not humanoid or humanoid.Health <= 0 then
		return nil
	end
	return (player.Character :: Model):FindFirstChild("HumanoidRootPart") :: BasePart?
end
function S.count(): number
	local n = 0
	for _ in pairs(S.players) do
		n += 1
	end
	return math.max(1, n)
end

function S.killed(foe: any, by: Player?)
	S.pay(foe.pay)
	S.nightMoney += foe.pay
	S.say(nil, "dead", foe.id, foe.pay)
	if S.rng:NextNumber() < 0.05 and foe.z > 4 then
		S.Street.put(S.Goods.roll(S.rng, "Ammo", S.day), CFrame.new(foe.x, 0.15, foe.z))
	end
end

-- ---------------------------------------------------------------- the save
local function write()
	if not canSave or host == 0 then
		return
	end
	for player, P in pairs(S.players) do
		kept[tostring(player.UserId)] = S.Bag.pack(P)
	end
	local have = {}
	for id in pairs(S.have) do
		table.insert(have, id)
	end
	Save.write(host, finished and { day = 1, have = {}, done = true, wins = (S.wins or 0) } or {
		v = 1, day = S.day, money = S.money, seed = S.seed, have = have, level = S.level, stash = S.stash, fuel = math.ceil(S.fuel), gate = math.ceil(S.gate),
		players = kept, kills = S.kills, built = S.built, sold = S.sold, wins = S.wins or 0,
	})
end

local function read(fresh: boolean)
	local old, answered = Save.read(host)
	canSave = answered                                            -- without an answer nothing is written over the old game
	if not answered then
		warn("Bunker: the saves do not answer, this game will not be kept")
	end
	S.seed = S.rng:NextInteger(1, 1000000)
	if old then
		S.wins = old.wins or 0
		if not fresh and not old.done then
			S.day, S.money, S.seed = math.clamp(old.day, 1, Config.Days), old.money or 50, old.seed or S.seed
			for _, id in ipairs(old.have) do
				if S.Builds.ById[id] then
					S.have[id] = true
				end
			end
			for id, n in pairs(old.level or {}) do
				if S.Builds.ById[id] then
					S.level[id] = n
				end
			end
			S.stash, S.fuel, S.gate, kept = old.stash or {}, old.fuel or 0, old.gate, old.players or {}
			S.kills, S.built, S.sold = old.kills or 0, old.built or 0, old.sold or 0
		end
	end
end

-- ---------------------------------------------------------------- the players
local function alive(): number
	local n = 0
	for player, P in pairs(S.players) do
		if P.ready and S.root(player) then
			n += 1
		end
	end
	return n
end

local function come(player: Player)
	if S.players[player] then
		return
	end
	S.players[player] = S.Bag.new(kept[tostring(player.UserId)])
	player.CharacterAdded:Connect(function(character)
		S.Bag.born(player, character)
	end)
	player:LoadCharacter()
	S.Bag.show(player)
end

local wiped = false
function S.died(player: Player)
	S.say(nil, "fell", player.DisplayName)
	if S.phase == "night" and alive() == 0 and not finished then
		wiped = true
	end
end

function S.sleep(player: Player)
	local P = S.players[player]
	if S.phase ~= "day" then
		S.note(player, "Ночью не спится: у ворот зомби")
		return
	end
	if ends - workspace:GetServerTimeNow() > Config.Day * 0.7 and S.day > 1 then
		S.note(player, "Рано спать. Сначала сходи на улицу")
		return
	end
	P.sleep = true
	local n, all = 0, 0
	for _, one in pairs(S.players) do
		all += 1
		n += one.sleep and 1 or 0
	end
	if n < all then
		S.note(nil, player.DisplayName .. " хочет спать: " .. n .. " из " .. all)
		return
	end
	for one in pairs(S.players) do
		local humanoid = S.human(one)
		if humanoid then
			humanoid.Health = S.have.bunk1 and humanoid.MaxHealth or math.min(humanoid.MaxHealth, humanoid.Health + 40)
		end
	end
	S.say(nil, "sleep")
	ends = workspace:GetServerTimeNow() + 3
	S.set("Ends", ends)
end

-- ---------------------------------------------------------------- the days
local function turn(phase: string, time: number)
	S.phase = phase
	ends = workspace:GetServerTimeNow() + time
	S.set("Phase", phase)
	S.set("Ends", ends)
end

local function left(): number
	return ends - workspace:GetServerTimeNow()
end

local function run(night: boolean, each: () -> boolean)         -- the clock of one phase; each says when it is over
	local before, slow = os.clock(), 0
	while true do
		task.wait(0.1)
		local now = os.clock()
		local dt = math.min(0.3, now - before)
		before = now
		S.Horde.step(dt, night)
		slow += dt
		if slow >= 0.5 then
			S.Bag.step(slow)
			S.Base.burn(slow)
			slow = 0
		end
		S.Base.step()
		if each() then
			return
		end
	end
end

local function daytime()
	S.Horde.clearAll()
	S.set("Day", S.day)
	S.set("Left", 0)
	S.Street.build()
	S.Street.fill()
	S.Street.noDrop()
	S.Trade.away()
	S.Trade.morning()
	S.Base.day()
	for _, P in pairs(S.players) do
		P.sleep = false
	end
	turn("day", S.day == 1 and Config.FirstDay or Config.Day)
	if S.day % 7 == 0 then
		S.Trade.come()
	end
	if S.day == Config.Days then
		S.note(nil, "ПОСЛЕДНИЙ ДЕНЬ. Ночью придёт Хозяин города")
	end
	local dropAt = S.day % 7 == 5 and left() * 0.75 or -1
	local warned = false
	local newAt = os.clock() + 5
	run(false, function()
		if dropAt > 0 and left() < dropAt then
			dropAt = -1
			S.Street.airdrop()
		end
		if os.clock() > newAt and #S.Horde.foes < S.Foes.day(S.day, S.count()) and not (S.day == 1 and S.taken < 3) then
			newAt = os.clock() + 1.5
			S.Horde.spawn(false)
		end
		if left() < 25 and not warned then
			warned = true
			S.note(nil, "Скоро ночь! Возвращайся и закрывай ворота")
			S.say(nil, "dusk")
		end
		return left() <= 0
	end)
	S.Trade.away()
end

-- returns true when somebody has lived to see the morning
local function nighttime(): boolean
	wiped, S.nightMoney = false, 0
	local last = S.day == Config.Days
	local total = last and 40 or S.Foes.night(S.day, S.count())
	local came = 0
	local time = last and 900 or Config.Night
	turn("night", time)
	S.set("Left", total)
	S.say(nil, "night", S.day % 10 == 0 and not last)
	if last then
		S.Horde.boss()
	end
	for _, foe in ipairs(S.Horde.foes) do
		foe.awake = true
	end
	local gap, newAt = Config.Night * 0.62 / total, os.clock() + 1
	local quiet = 0
	run(true, function()
		local now = os.clock()
		if came < total and now > newAt and #S.Horde.foes < S.Foes.Alive and S.Horde.spawn(true) then
			came += 1
			newAt = now + (last and 6 or gap)
		end
		S.set("Left", math.max(0, total - came) + #S.Horde.foes)
		if wiped or finished then
			return true
		end
		if came >= total and #S.Horde.foes == 0 then
			quiet = quiet == 0 and now or quiet
			return now - quiet > 2.5
		end
		return left() <= 0
	end)
	return not wiped
end

function S.won()
	finished = true
end

-- the helicopter comes, everybody flies away
local function ending()
	S.Horde.clearAll()
	turn("end", Config.Escape)
	S.Base.gate(false)
	S.wins = (S.wins or 0) + 1
	local model = S.art:FindFirstChild("Figures"):FindFirstChild("helicopter"):Clone() :: Model
	model.Name = "Helicopter"
	local home: { [BasePart]: CFrame } = {}
	for _, part in ipairs(model:GetDescendants()) do
		if part:IsA("BasePart") then
			part.Anchored, part.CanCollide = true, false
			home[part] = part.CFrame
		end
	end
	model.Parent = S.Street.map
	local rotor = model:FindFirstChild("Rotor", true)
	S.say(nil, "helicopter")
	local at = CFrame.new(0, 90, 230)
	local spin = 0
	local aboard: { [Player]: boolean } = {}
	local function put(cf: CFrame)
		spin += 0.9
		for part, c in pairs(home) do
			part.CFrame = cf * (rotor and part:IsDescendantOf(rotor) and CFrame.Angles(0, spin, 0) * c or c)
		end
	end
	for i = 1, 120 do
		local k = 1 - (1 - i / 120) ^ 2
		at = CFrame.new(0, 90 - 90 * k, 230 - 200 * k)
		put(at)
		task.wait(0.05)
	end
	write()
	while left() > 0 do
		put(at)
		local all = true
		for player, P in pairs(S.players) do
			local root = S.root(player)
			if root and (root.Position - Vector3.new(0, 3, 30)).Magnitude < 11 and not aboard[player] then
				aboard[player] = true
				S.say(player, "aboard")
			end
			all = all and aboard[player] == true
		end
		if all then
			break
		end
		task.wait(0.1)
	end
	for i = 1, 70 do
		put(CFrame.new(0, i * i * 0.03, 30 + i * i * 0.03) * CFrame.Angles(math.rad(math.min(12, i)), math.pi, 0))
		task.wait(0.05)
	end
	S.say(nil, "end", { kills = S.kills, built = S.built, sold = S.sold, wins = S.wins })
	task.wait(16)
	Story.home(Players:GetPlayers())
end

function Story.home(list: { Player })
	if #list == 0 or RunService:IsStudio() then
		return
	end
	pcall(function()
		TeleportService:TeleportAsync(game.PlaceId, list)
	end)
end

local function days()
	while true do
		local first = true
		repeat
			daytime()
			local ok = nighttime()
			S.Horde.clearAll()
			if finished then
				ending()
				return
			end
			if not ok then                                             -- the same day once more
				S.say(nil, "wiped", S.day)
				if not S.have.safe then
					S.pay(-math.floor(S.money * 0.15))
				end
				task.wait(6)
				S.Base.repair(nil, 0.5)
			end
			first = false
		until ok
		-- the morning
		local _, _, pay = S.Foes.power(S.day)
		local gift = math.floor((14 + math.min(S.day, 60) * 0.6) * pay)
		S.pay(gift)
		S.day = math.min(Config.Days, S.day + 1)
		local lines = S.Base.morning()
		table.insert(lines, 1, "Ночь пережита: +" .. gift .. "   За зомби: +" .. S.nightMoney)
		S.say(nil, "morning", S.day, lines)
		task.spawn(write)
	end
end

local WISHES = { use = "Bag", drop = "Bag", keep = "Bag", back = "Bag", usestash = "Bag", sell = "Bag", hold = "Bag", reload = "Bag", buy = "Trade", deal = "Trade", swap = "Trade", rack = "Trade" }

-- info: { host, fresh }; the players who are in the server come at once, the others when they join
function Story.begin(info: any)
	if started then
		return
	end
	started = true
	host = info.host
	local lobby = workspace:FindFirstChild("Lobby")
	if lobby then
		lobby:Destroy()
	end
	state.Name = "State"
	doing, saying = Instance.new("RemoteEvent"), Instance.new("RemoteEvent")
	doing.Name, saying.Name = "Do", "Say"
	S.mob = Instance.new("UnreliableRemoteEvent")
	S.mob.Name = "Mob"
	read(info.fresh == true)
	S.set("Seed", S.seed)
	S.set("Money", S.money)
	S.set("Day", S.day)
	S.set("New", S.day == 1 and S.built == 0)
	S.Horde.start(S)
	S.Street.start(S)
	S.Base.start(S)
	S.Bag.start(S)
	S.Trade.start(S)
	state.Parent, doing.Parent, saying.Parent, S.mob.Parent = folder, folder, folder, folder
	folder:SetAttribute("Mode", "story")

	local tokens: { [Player]: number } = {}
	doing.OnServerEvent:Connect(function(player, what, a, b)
		if not S.players[player] or type(what) ~= "string" then
			return
		end
		tokens[player] = math.min(30, (tokens[player] or 30)) - 1
		if tokens[player] < 0 then
			return
		end
		if what == "fire" then
			S.Bag.fire(player, a, b)
		elseif what == "home" then
			Story.home({ player })
		elseif WISHES[what] and S.root(player) then
			S[WISHES[what]].wish(player, what, a)
		end
	end)
	task.spawn(function()
		while true do
			task.wait(0.5)
			for player, n in pairs(tokens) do
				tokens[player] = math.min(30, n + 9)
			end
		end
	end)
	Players.PlayerRemoving:Connect(function(player)
		if S.players[player] then
			kept[tostring(player.UserId)] = S.Bag.pack(S.players[player])
			S.players[player] = nil
		end
		tokens[player] = nil
		S.Base.gone(player)
		if S.phase == "night" and next(S.players) and alive() == 0 then
			wiped = true
		end
		if not next(S.players) then
			write()
		end
	end)
	Players.PlayerAdded:Connect(come)
	S.Street.build()
	for _, player in ipairs(Players:GetPlayers()) do
		task.spawn(come, player)
	end
	game:BindToClose(function()
		if next(S.players) then
			write()
		end
	end)
	task.spawn(days)
end

return Story
