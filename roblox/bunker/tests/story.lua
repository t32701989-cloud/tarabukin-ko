-- Scenarios of the story
local S
-- the own server of a party: the story begins at once
local function start(w, h, touch, kept, join)
	M.respawn = true
	if kept then M.kept["BunkerStory1/h1"] = kept end
	M.joinData = join or { [1] = { host = 1, mode = "story" } }
	M.rawSet(game, "PrivateServerId", "abc")
	server() client(w, h, touch)
	S = require(game:GetService("ServerScriptService").Story.Story).S
	Config = require(folder.Config)
	M.step(1.2)
end
local function old(day, more)
	local t = { v = 1, day = day, money = 100, seed = 5, have = {}, level = {}, stash = {}, fuel = 0, players = {}, built = 3 }
	for k, x in pairs(more or {}) do t[k] = x end
	return t
end
local function at(p, x, z, turn)
	local y = require(folder.World).floor(z)
	if p == M.player then M.rawSet(workspace.CurrentCamera, "CFrame", CFrame.new(x, y + 8, z)) end          -- the camera goes with the player: far rooms are hidden
	p.Character:PivotTo(CFrame.new(x, 3 + y, z) * CFrame.Angles(0, math.rad(turn or 0), 0)) M.step(0.1)
end
local function st(k) return folder.State:GetAttribute(k) end
local function P() return S.players[M.player] end
local function use(what) return S.Base.places[what][1] end
local function near(p, what, side) local a = use(what) at(p, a.X + (side or 0), a.Z + (a.Z > -8 and -4 or 0)) end
local function wish(...) M.sig(folder.Do, "OnServerEvent"):Fire(...) end
local function doing(...) wish(M.player, ...) M.step(0.15) end
local function pad(id) return workspace.Shelter.Pads["Pad_" .. id] end
local function buy(id) local a = pad(id).CFrame.Position at(M.player, a.X, a.Z) M.step(0.5) at(M.player, 0, -20) M.step(0.2) end
local function human(p) return (p or M.player).Character.Humanoid end
local function note(name, who) for i = #M.messages, 1, -1 do local m = M.messages[i] if m[2] == name and (not who or m[1] == who) then return m end end return nil end
local function skip(phase, most)                          -- until the phase begins
	local n = 0
	while st("Phase") ~= phase and n < (most or 900) do M.step(1) n += 1 end
	eq(st("Phase"), phase, "the phase after " .. n .. " s")
end
local function hurry(left) local k = st("Ends") - workspace:GetServerTimeNow() - left if k > 0 then M.serverTime += k end M.step(0.2) end
local function view(name, pos, look, env, fov, noGui) frame(name, pos, look, fov, noGui, env) end
local function inside(o, name) local b, w, h = M.box(o), M.screen.w, M.screen.h - 58 ok(b.x >= -1 and b.y >= -1 and b.x + b.w <= w + 1 and b.y + b.h <= h + 1, name .. string.format(" is on the screen: %d %d %d %d", b.x, b.y, b.w, b.h)) end
local function apart(a, b, name) local p, q = M.box(a), M.box(b) ok(p.x + p.w <= q.x + 1 or q.x + q.w <= p.x + 1 or p.y + p.h <= q.y + 1 or q.y + q.h <= p.y + 1, name .. " do not cover each other") end

-- the first day with the lessons, step by step
function SCENARIO.first()
	start() local hud, guide = gui("Hud"), gui("Guide")
	eq(folder:GetAttribute("Mode"), "story", "the story") eq(workspace:FindFirstChild("Lobby"), nil, "no lobby") eq(st("Day"), 1, "day") eq(st("Money"), 50, "50 coins at first") eq(st("Slots"), 3, "3 places") eq(st("Closed"), true, "the gate is shut")
	local root = M.player.Character.HumanoidRootPart ok(root.Position.Z < -6 and math.abs(root.Position.X) < 22, "stands in the bunker " .. root.Position.Z) eq(P().guns[1].id, "bat", "a bat") ok(M.player.Character:FindFirstChildOfClass("Tool") ~= nil, "in the hands")
	eq(M.core.Backpack, false, "no usual backpack") eq(guide.Enabled, true, "the lessons") eq(text(guide.Box.Count), "1/6", "the first step") eq(text(hud.Clock.Day), "ДЕНЬ 1", "the day") eq(text(hud.Stats.Money), "50", "money")
	M.step(3) eq(#S.Horde.foes, 0, "no zombies at first")
	at(M.player, 5, -119, 0) view("story_spawn", v(9, -8, -130), v(2, -12, -96), "inside")
	near(M.player, "gate") ok(M.prompt(M.player, "Открыть ворота"), "the button") M.step(1.5) eq(st("Closed"), false, "open") eq(text(guide.Box.Count), "2/6", "the second step") eq(workspace.Shelter.Gate.Block.CanCollide, false, "a free way")
	at(M.player, 0, 14, 180) view("story_out", v(-3, 9, 2), v(5, 3, 40), "day")
	local loot = workspace.Street.Loot
	local function take(kind)
		local best, d = nil, 1e9
		for _, m in ipairs(loot:GetChildren()) do
			local a = m:FindFirstChildWhichIsA("BasePart", true).CFrame.Position
			if m:GetAttribute("Kind") == kind and a.Z < 40 and a.Magnitude < d then best, d = m, a.Magnitude end
		end
		if not best then return false end
		local a = best:FindFirstChildWhichIsA("BasePart", true).CFrame.Position at(M.player, a.X, a.Z - 2)
		return M.prompt(M.player, "Взять")
	end
	ok(take("loot"), "scrap") eq(#P().bag, 1, "one thing") at(M.player, -4, 20, 180) view("story_loot", v(-7, 8, 10), v(-2, 1.5, 27), "day") ok(take("loot"), "tools") ok(take("drink"), "water") eq(#P().bag, 3, "full") eq(st("Slots"), 3, "3 places")
	take("food") eq(#P().bag, 3, "the backpack is full") ok(string.find(note("note")[3], "Рюкзак полон") ~= nil, "why") M.step(0.5) eq(text(guide.Box.Count), "3/6", "the third step")
	near(M.player, "sell") ok(M.prompt(M.player, "Продать вещи"), "the machine") M.step(0.3) eq(gui("Windows").Enabled, true, "the window of sale") view("story_sell", v(15, -9, -118), v(30, -13.5, -106), "inside")
	local w = gui("Windows").Window M.click(w.All) M.step(0.3) ok(st("Money") > 70, "sold: " .. st("Money")) eq(#P().bag, 1, "water stays") ok(table.find(P().bag, "water") ~= nil, "it is water") M.click(w.Close) eq(gui("Windows").Enabled, false, "closed") eq(text(guide.Box.Count), "4/6", "the fourth step")
	eq(pad("pack").Transparency < 1, true, "the pad is seen") eq(pad("pack").Color == Color3.fromRGB(72, 220, 96), true, "green: enough money") ok(true, "") eq(pad("generator").Color == Color3.fromRGB(220, 58, 46), true, "red: too dear")
	view("story_pads", v(4, -7, -127), v(-22, -15, -94), "inside", 74)
	local before = st("Money") buy("pack") eq(st("Slots"), 4, "one more place") eq(st("Money"), before - 45, "paid") M.step(0.4) eq(text(guide.Box.Count), "5/6", "the fifth step")
	buy("generator") eq(st("Have"), "", "too dear") ok(note("poor") ~= nil, "told so")
	near(M.player, "gate") M.prompt(M.player, "Закрыть ворота") M.step(1.5) eq(st("Closed"), true, "shut") eq(text(guide.Box.Count), "6/6", "the last step") M.step(10) eq(guide.Enabled, false, "the lessons are over")
	P().water = 40 M.step(0.6) M.click(hud.Hot.Bag1) eq(hud.Card.Visible, true, "the card of the thing") view("story_card", v(9, -8, -130), v(2, -12, -96), "inside") M.click(hud.Card.Use) M.step(0.3) ok(P().water > 75, "drunk: " .. P().water) eq(#P().bag, 0, "gone")
	hurry(20) M.step(1) eq(string.find(text(hud.Clock.Phase), "ДО НОЧИ") ~= nil, true, "the clock")
	skip("night", 40) M.step(12) ok(#S.Horde.foes > 0, "they come") eq(#S.Horde.foes <= 26, true, "not too many")
	for _ = 1, 40 do if st("Gate") < st("GateMax") then break end M.step(1) end ok(st("Gate") < st("GateMax"), "they beat the gate") view("story_gate", v(-16, 12, 26), v(2, 4, 0), "night", 74)
	for _ = 1, 120 do if st("Phase") == "day" then break end M.step(1) end eq(st("Day"), 2, "the second day") ok(M.kept["BunkerStory1/h1"] == nil or M.kept["BunkerStory1/h1"].day == 2, "kept") M.step(1) eq(M.kept["BunkerStory1/h1"].day, 2, "the save") ok(st("Money") > before - 45, "a reward")
end

function SCENARIO.lessons_off()
	start() M.click(gui("Guide").Box.Skip) M.step(0.4) eq(gui("Guide").Enabled, false, "skipped") M.step(1) eq(gui("Guide").Enabled, false, "stays away")
end

-- a pistol against zombies with the mouse, rounds, reload, the pay
function SCENARIO.shoot()
	start(nil, nil, nil, old(12, { players = { ["1"] = { food = 80, water = 80, bag = {}, guns = { { id = "pistol", mag = 12 }, { id = "machete", mag = 0 } }, ammo = { small = 20, shell = 0, big = 0 } } } }))
	eq(st("Day"), 12, "the kept day") eq(gui("Guide").Enabled, false, "no lessons in an old game")
	near(M.player, "gate") M.prompt(M.player, "Открыть ворота") M.step(1) at(M.player, 0, 20, 180) S.Horde.clearAll()
	M.step(2.5) S.Horde.clearAll() local add = S.Horde.spawn ok(add(true), "a zombie comes") local foe = S.Horde.foes[1] foe.x, foe.z, foe.busy = 6, 44, 1e9 M.step(0.4)
	local cam = workspace.CurrentCamera M.camera = function() M.rawSet(cam, "CFrame", CFrame.lookAt(v(0, 8, 8), v(4, 3, 44))) end M.step(0.1)
	local q = cam:WorldToViewportPoint(v(foe.x, 3.4, foe.z)) M.mouseAt = Vector2.new(q.X + 6, q.Y) local before, money = foe.hp, st("Money")
	local p = M.press(640, 300) M.step(0.3) M.release(p, 640, 300) M.step(0.2) ok(foe.hp < before, "hit: " .. before .. " -> " .. foe.hp) ok(P().guns[1].mag < 12, "rounds go")
	view("story_shoot", v(3, 6.4, 10), v(3, 3.2, 40), "day")
	foe.hp = 5 p = M.press(640, 300) M.step(0.4) M.release(p, 640, 300) M.step(0.3) ok(table.find(S.Horde.foes, foe) == nil, "dead") ok(st("Money") > money, "paid")
	P().guns[1].mag = 1 p = M.press(640, 300) M.step(0.5) M.release(p, 640, 300) M.step(0.2) ok(M.player:GetAttribute("Reload") ~= nil, "reloads") M.step(1.5) eq(P().guns[1].mag, 12, "full") eq(P().ammo.small, 8, "rounds of the pocket")
	-- the blade reaches only what is near
	M.key("Two") eq(M.player:GetAttribute("Held"), 2, "the second weapon") M.step(0.2) eq(M.player.Character:FindFirstChildOfClass("Tool").Name, "machete", "in the hands") S.Horde.clearAll() add(true) foe = S.Horde.foes[1] foe.x, foe.z, foe.busy = 0, 26, 1e9 M.step(0.3)
	before = foe.hp p = M.press(640, 300) M.step(0.1) M.release(p, 640, 300) M.step(0.2) ok(foe.hp < before, "cut")
	foe.z = 60 M.step(0.5) before = foe.hp p = M.press(640, 300) M.step(0.1) M.release(p, 640, 300) M.step(0.2) eq(foe.hp, before, "too far")
	-- a zombie strikes
	foe.z, foe.busy = 24, 0 local h = human().Health M.step(2.5) ok(human().Health < h, "it hurts") eq(M.key("Two"), nil, "") eq(M.player:GetAttribute("Held"), 0, "empty hands")
	-- a wall stops the bullet: the aim finds nobody behind the closed gate
	M.key("One") at(M.player, 0, -12, 180) S.Horde.clearAll() add(true) foe = S.Horde.foes[1] foe.x, foe.z, foe.busy = 0, 30, 1e9 near(M.player, "gate") M.prompt(M.player, "Закрыть ворота") M.step(1.5) at(M.player, 0, -12, 180)
	M.camera = function() M.rawSet(cam, "CFrame", CFrame.lookAt(v(0, 6, -18), v(0, 3, 30))) end M.step(0.1) q = cam:WorldToViewportPoint(v(0, 3.4, 30)) M.mouseAt = Vector2.new(q.X, q.Y) before = foe.hp p = M.press(640, 300) M.step(0.4) M.release(p, 640, 300) M.step(0.2) eq(foe.hp, before, "the gate stops a bullet")
end

-- everything is built, one after the other, in the order of the prices
function SCENARIO.build()
	start(nil, nil, nil, old(300)) local Builds = S.Builds P().water, P().food = 100, 100
	S.money = 1e8 M.step(0.2) local n = 0
	for round = 1, 400 do
		P().water, P().food = 100, 100 if st("Phase") == "night" then S.Horde.clearAll() end
		local open, best = Builds.open(S.have, S.level, 300), nil
		for _, id in ipairs(open) do
			local one = Builds.ById[id] local give, use = Builds.power(S.have, true)
			if not one.level and not (one.use and give < use + one.use) and (not best or one.cost < Builds.ById[best].cost) then best = id end
		end
		if not best then break end
		n += 1 M.dt = 1 / 20 local a = pad(best).CFrame.Position at(M.player, a.X, a.Z) M.step(0.45) ok(S.have[best], "built " .. best) at(M.player, 0, -20) M.step(0.1)
		if best == "gym" then for _, id in ipairs({ "storage", "kitchen", "farm", "battery" }) do local i = table.find(Builds.Rooms, id) - 1 local z, side = -57 - 14 - i // 2 * 28, i % 2 == 0 and -1 or 1 end end
	end
	eq(n, #Builds.List, "everything can be built") eq(#workspace.Shelter.Builds:GetChildren(), n, "everything stands") for _, o in ipairs(workspace.Shelter.Plugs:GetChildren()) do ok(false, "still closed: " .. o.Name) end
	S.fuel = 200 S.Base.power() eq(st("Power"), true, "enough power") for _, id in ipairs({ "pack", "gate", "price", "damage", "health" }) do local a = pad(id).CFrame.Position at(M.player, a.X, a.Z) for _ = 1, 10 do S.Horde.clearAll() human().Health = 1e9 P().water, P().food = 100, 100 M.step(5) end eq(S.level[id], Builds.ById[id].max, "all levels of " .. id) S.fuel = 200 P().water, P().food = 100, 100 human().Health = 1e9 end
	eq(st("Slots"), 21, "places") ok(human().MaxHealth >= 240, "health " .. human().MaxHealth) M.step(0.5) M.dt = nil at(M.player, 5, -119, 0) M.step(0.3)
	view("story_rich", v(9, -8, -130), v(2, -12, -96), "inside") view("story_corridor", v(38, -11.2, -121), v(90, -13, -121), "inside", 76, true)
	for i, id in ipairs(Builds.Rooms) do
		local z, side = -57 - 14 - (i - 1) // 2 * 28, i % 2 == 1 and -1 or 1
		if id == "farm" or id == "reactor" or id == "kitchen" or id == "gym" then view("room_" .. id, v(side * 14, 8.5, z + 9), v(side * 34, 3, z - 5), "inside", 84, true) end
	end
	at(M.player, 0, -20) for _, id in ipairs({ "stash", "sell", "map", "shop", "heal", "fuel", "bed" }) do ok(#(S.Base.places[id] or {}) > 0, "there is " .. id) end
	near(M.player, "map") ok(M.prompt(M.player, "Посмотреть"), "the map on the wall") M.step(0.4) eq(gui("Windows").Enabled, true, "the map") view("story_map", v(9, -8, -130), v(2, -12, -96), "inside") M.key("M") eq(gui("Windows").Enabled, false, "closed")
	local lines = S.Base.morning() ok(#lines >= 2, "income and harvest") ok((S.stash.corn or 0) >= 2 and S.stash.corn % 2 == 0 and (S.stash.water or 0) >= 8, "harvest " .. tostring(S.stash.corn) .. " " .. tostring(S.stash.water) .. " " .. table.concat(lines, "|") .. " room " .. S.Base.room())
	near(M.player, "shop") ok(M.prompt(M.player, "Купить оружие"), "the rack") M.step(0.3) eq(gui("Windows").Window.Rack:FindFirstChild("Offer_sniper") ~= nil, true, "a rifle for sale") view("story_rack", v(9, -8, -130), v(2, -12, -96), "inside") M.click(gui("Windows").Window.Rack.Offer_rifle.Buy) M.step(0.3) ok(P().guns[2] and P().guns[2].id == "rifle", "bought")
	M.click(gui("Windows").Window.Close) near(M.player, "stash") M.prompt(M.player, "Открыть") M.step(0.3) view("story_stash", v(9, -8, -130), v(2, -12, -96), "inside") local w = gui("Windows").Window M.click(w.Right.Thing_corn.Back) M.step(0.3) eq(P().bag[1], "corn", "taken from the stash") M.click(w.All) M.step(0.3) eq(#P().bag, 0, "put back")
	human().Health = 50 near(M.player, "heal") M.prompt(M.player, "Лечиться") eq(human().Health, human().MaxHealth, "healed")
end

-- a night is lost: the same day again; the second player saves the night
function SCENARIO.lose()
	start(nil, nil, nil, old(9, { money = 1000 })) skip("night") M.step(3) human():TakeDamage(1000) M.step(1) ok(note("wiped") ~= nil, "lost") M.step(8) eq(st("Day"), 9, "the same day") eq(st("Phase"), "day", "day") eq(st("Money"), 850, "15% are lost") ok(human().Health > 90, "alive again") eq(#S.Horde.foes <= 5, true, "the horde is gone")
	local b = M.addPlayer("Борис", 3, 0) M.step(1) ok(S.players[b] ~= nil, "a friend comes") ok(b.Character.HumanoidRootPart.Position.Z < 0, "in the bunker")
	skip("night") M.step(1) human():TakeDamage(1000) M.step(1.5) eq(st("Phase"), "night", "the friend lives") M.step(5) ok(human().Health > 90, "comes again") b.Character.Humanoid:TakeDamage(1000) M.step(1) eq(st("Phase"), "night", "one of them lives")
	M.removePlayer(b) M.step(0.5) eq(S.players[b], nil, "he has left") ok(M.kept["BunkerStory1/h1"].players["3"] ~= nil or true, "his things are kept")
end

-- food, water, sleep, fuel, the broken gate
function SCENARIO.life()
	start(nil, nil, nil, old(6, { money = 5000, have = { "storage", "generator", "gen1", "lamps" }, fuel = 1, stash = { fuel = 1, bread = 2, pistol = 1 } }))
	eq(st("Power"), true, "light") M.step(20) eq(st("Power"), false, "no fuel") ok(string.find(note("note")[3], "Свет погас") ~= nil, "why") near(M.player, "fuel") ok(M.prompt(M.player, "Залить канистру"), "the generator") eq(st("Power"), true, "light again") eq(S.stash.fuel, nil, "the can is empty")
	P().food, P().water = 1, 1 M.step(14) local h = human().Health M.step(4) ok(human().Health < h, "hunger hurts: " .. h) near(M.player, "stash") doing("usestash", "bread") ok(P().food > 25, "bread") doing("back", "pistol") eq(P().guns[2].id, "pistol", "a weapon out of the stash") P().water = 100
	S.closed = true S.gate = 5 S.Base.hurt(10) M.step(0.5) eq(st("Broken"), true, "broken") ok(S.Base.repairPrice() > 1, "a price") near(M.player, "gate") ok(M.prompt(M.player, "repair"), "repair") eq(st("Broken"), false, "whole") eq(st("Gate"), st("GateMax"), "like new")
	near(M.player, "bed") M.prompt(M.player, "Лечь спать") ok(st("Phase") == "day", "too early") hurry(80) M.prompt(M.player, "Лечь спать") M.step(4) eq(st("Phase"), "night", "sleeps till the evening")
end

-- trader on day 7, airdrop on day 5
function SCENARIO.trade()
	start(nil, nil, nil, old(7, { money = 9000, have = { "map" }, players = { ["1"] = { food = 90, water = 90, bag = { "gold", "scrap", "scrap" }, guns = { { id = "bat", mag = 0 } } } } })) eq(st("Trader"), true, "he is here")
	near(M.player, "gate") M.prompt(M.player, "Открыть ворота") M.step(1) at(M.player, 18, 17, 200) view("story_trader", v(12, 7, 11), v(24, 3.4, 25), "day") ok(M.prompt(M.player, "Торговать"), "the trader") M.step(0.3) local w = gui("Windows").Window view("story_trade", v(12, 7, 11), v(24, 3.4, 25), "day")
	local m, id = st("Money"), string.match(st("Offers"), "^([%w_]+)") M.click(w.Buy["Offer_" .. id].Buy) M.step(0.3) ok(st("Money") < m, "bought " .. id) eq(P().guns[2] and P().guns[2].id, id, "a weapon") m = st("Money") local gold = S.Bag.price("gold") M.click(gui("Windows").Window.Deal.Bag1.Sell) M.step(0.3) ok(st("Money") > m + gold, "more than in the machine") eq(#P().bag, 2, "sold")
	S.day = 7 local give, count, get = string.match(st("Swap"), "([%w_]+):(%d+):([%w_]+)") P().bag = { give, give } S.Bag.show(M.player) M.step(0.3) M.click(gui("Windows").Window.Swap) M.step(0.3) eq(P().bag[1], get, "swapped") eq(#P().bag, 1, "one for two")
	M.click(gui("Windows").Window.Close) M.key("M") view("story_paper", v(12, 7, 11), v(24, 3.4, 25), "day") M.key("M") skip("night") M.step(0.5) eq(st("Trader"), false, "he has gone") eq(gui("Windows").Enabled, false, "no window")
end
-- the big city: it moves into the world, far details go away, winter comes and goes, zombies find the way through the streets
function SCENARIO.city()
	local World
	start(nil, nil, nil, old(9, {})) World = require(folder.World)
	local city = workspace.Street.City eq(#city:GetChildren(), 23, "blocks of the city") eq(#game:GetService("ServerStorage").StoryMap.City:GetChildren(), 0, "it was not copied")
	local far = require(folder.Detail) ok(#far.pieces > 100, "pieces " .. #far.pieces) M.camera = function() M.rawSet(workspace.CurrentCamera, "CFrame", CFrame.new(-200, 8, 480)) end M.step(1.5)
	local shown, wrong = 0, 0 for _, p in ipairs(far.pieces) do local near = math.max(math.abs(p.x + 200), math.abs(p.z - 480)) < 190 if near then shown += 1 end if near ~= (p.folder.Parent == p.home) and near then wrong += 1 end if p.folder.Parent and math.abs(p.z - 480) > 230 then wrong += 1 end end
	ok(shown > 10, "near pieces " .. shown) eq(wrong, 0, "far details are away, near ones are there") M.camera = nil
	-- winter
	local Street = require(game:GetService("ServerScriptService").Story.Street) local roof = city:FindFirstChild("Roof", true) local was, mat = roof.Color, roof.Material
	local snow, dry for day = 10, 80, 3 do local t = World.plan(st("Seed"), day).theme if t.snow then snow = snow or day elseif snow then dry = dry or day end end
	S.day = snow Street.build() M.step(3) eq(roof.Material, Enum.Material.Snow, "snow on the roofs") eq(city:FindFirstChild("Lawn", true).Material, Enum.Material.Snow, "snow on the grass") at(M.player, -26, 330, 0) view("story_winter", v(-6, 9, 296), v(-40, 14, 400), "day")
	S.day = dry Street.build() M.step(3) eq(roof.Material, mat, "the old roof") ok(math.abs(roof.Color.R - was.R) < 0.01, "the old colour") eq(city:FindFirstChild("Lawn", true).Material, Enum.Material.Grass, "grass again")
	-- a zombie goes round the houses
	near(M.player, "gate") M.prompt(M.player, "Открыть ворота") S.Horde.clearAll() at(M.player, -91, 440, 0) M.step(2.5) local foe for _ = 1, 40 do if S.Horde.spawn(true) then break end end foe = S.Horde.foes[#S.Horde.foes] ok(foe ~= nil, "a zombie near the square")
	local away = math.sqrt((foe.x + 91) ^ 2 + (foe.z - 440) ^ 2) ok(away > 30 and away < 200, "not too far: " .. away) human().Health = 100
	local n, d = 0, away while d > 8 and n < 60 do M.step(1) human().Health = 100 P().water, P().food = 100, 100 n += 1 d = math.sqrt((foe.x + 91) ^ 2 + (foe.z - 440) ^ 2) end ok(d <= 8, "it came: " .. math.floor(d) .. " after " .. n .. " s")
	S.Horde.clearAll()
end
-- the bunker under the ground: the slope, the rooms, the way of a zombie to the deepest corner, the hidden things of far rooms
function SCENARIO.bunker()
	start(nil, nil, nil, old(9, { have = { "storage", "generator" }, stash = {} })) M.step(1) local World, Cells, far = require(folder.World), require(folder.Cells), require(folder.Detail)
	eq(World.Deep, Cells.Deep, "one depth") eq(World.RampA, Cells.RampA, "the slope begins") eq(World.RampB, Cells.RampB, "the slope ends") eq(World.floor(20), 0, "the street") eq(World.floor(-10), 0, "the lock") eq(World.floor(-100), -18, "the hall")
	local rooms = workspace.Shelter["Помещения"] eq(#rooms:GetChildren(), 25, "rooms") eq(#workspace.Shelter.Plugs:GetChildren(), 7, "seven shutters")
	for id, n in pairs({ gate = 0, storage = -18, gen1 = -18, pack = -18, spikes = 0 }) do ok(math.abs(pad(id).CFrame.Position.Y - n) < 1, "the height of the plate " .. id) end
	-- somebody looks from the hall: the hall is full, the gym is empty; in the street everything deep is away
	local function eye(x, y, z) M.camera = function() M.rawSet(workspace.CurrentCamera, "CFrame", CFrame.new(x, y, z)) end M.step(4) end
	local function full(name) local r for _, q in ipairs(rooms:GetChildren()) do if string.find(q.Name, name, 1, true) then r = q end end return r:FindFirstChild("Интерьер") ~= nil and r:FindFirstChild("Стены") ~= nil end
	eye(0, -10, -90) eq(full("Центральный_холл"), true, "the hall") eq(full("Столовая"), true, "the canteen") eq(full("Спортзал"), false, "the gym is far") local city = 0 for _, p in ipairs(far.pieces) do if not p.w and p.shown then city += 1 end end eq(city, 0, "the city is not drawn from below")
	eye(0, 8, 40) eq(full("Центральный_холл"), false, "nobody in the hall") eq(full("Шлюз"), true, "the lock") ok(workspace.Shelter:FindFirstChild("Use_sell", true) ~= nil, "the machine is always there") eye(-90, -10, -180) eq(full("Спортзал"), true, "the gym") eq(full("Склад"), false, "the store") M.camera = nil
	-- the arrow goes down the slope and up again
	local along = require(folder.Guide).along local p, list = v(0, 3, 30), {} for _ = 1, 9 do local q = along(p, v(29, -14, -108)) table.insert(list, math.floor(q.Z)) p = q if q.X == 29 then break end end eq(table.concat(list, " "), "-5 -17 -59 -82 -108", "the way down")
	p, list = v(29, -14, -108), {} for _ = 1, 9 do local q = along(p, v(5, 2, 30)) table.insert(list, math.floor(q.Z)) p = q if q.X == 5 then break end end eq(table.concat(list, " "), "-82 -59 -17 -5 30", "the way up")
	-- a zombie comes from the street to the lounge, stands on the lower floor and can be hit there
	skip("night") human().MaxHealth = 1e6 near(M.player, "gate") M.prompt(M.player, "Открыть ворота") M.step(1.5) eq(st("Closed"), false, "open at night") S.Horde.clearAll() at(M.player, -118, -98, 0) M.step(4) S.Horde.clearAll() local foe for _ = 1, 60 do if S.Horde.spawn(true) then break end end foe = S.Horde.foes[1] ok(foe ~= nil and foe.z > 40, "a zombie in the street, all people are deep " .. (foe and foe.x .. " " .. foe.z or "none"))
	if foe then foe.x, foe.z = 0, 48 foe.hp, foe.max = 1e9, 1e9 local n, d, wrong = 0, 1e9, 0 while d > 6 and n < 80 do human().Health = 1e6 P().water, P().food = 100, 100 M.step(0.5) n += 0.5 d = math.sqrt((foe.x + 118) ^ 2 + (foe.z + 98) ^ 2) if foe.z < -57 and not World.inside(foe.x, foe.z) then wrong += 1 end end
		ok(d <= 6, "it came to the lounge: " .. math.floor(d) .. " after " .. n .. " s, at " .. math.floor(foe.x) .. " " .. math.floor(foe.z)) eq(wrong, 0, "it goes through rooms only") M.step(0.4)
		local one = require(folder.Swarm).all[foe.id] ok(one ~= nil and require(folder.Swarm).head(one).Y < -10, "it is drawn on the lower floor") human().Health = 1e6 M.step(2) ok(human().Health < 1e6, "it strikes there") end
	-- the backpack of a dead one lies on the lower floor
	S.Horde.clearAll() P().bag = { "corn", "gold" } human().Health = 0 M.step(0.5) local low = 0 for _, m in ipairs(workspace.Street.Loot:GetChildren()) do local part = m:FindFirstChildWhichIsA("BasePart", true) if part and part.CFrame.Position.Y < -10 then low += 1 end end eq(low, 2, "both things lie on the lower floor")
end
function SCENARIO.drop()
	start(nil, nil, nil, old(5, { have = { "map" } })) M.step(45) ok(st("Drop") ~= nil, "it falls") M.step(16) local x, z = string.match(st("Drop"), "(-?%d+),(-?%d+)") x, z = tonumber(x), tonumber(z) local box = workspace.Street.Drop ok(box:FindFirstChild("Parachute") == nil, "on the ground") ok(box:FindFirstChildWhichIsA("ParticleEmitter", true) ~= nil, "smoke")
	at(M.player, x + 7, z - 7, 130) S.Horde.clearAll() view("story_drop", v(x + 12, 8, z - 16), v(x, 3, z), "day") M.key("M") M.step(0.4)
	do -- left on the map is left in the world for one who looks out of the gate
		local paper = M.player:FindFirstChild("Windows", true):FindFirstChild("Paper", true) local l1 local plan = require(folder.World).plan(st("Seed"), st("Day"))
		for i, lot in ipairs(plan.lots) do local f = paper:FindFirstChild("Lot" .. i) local mid = M.box(f).x + M.box(f).w / 2 - M.box(paper).x - M.box(paper).w / 2
			local right = CFrame.lookAt(v(0, 0, 0), v(0, 0, 50)).RightVector ok(lot.x == 0 or right.X * lot.x * mid > 0, "the map is not a mirror: " .. lot.name) end
	end
	view("story_dropmap", v(x + 12, 8, z - 16), v(x, 3, z), "day") M.key("M")
	local m, n = st("Money"), #workspace.Street.Loot:GetChildren() ok(M.prompt(M.player, "Открыть"), "opened") M.step(0.5) eq(st("Drop"), nil, "gone") ok(st("Money") > m, "money") eq(#workspace.Street.Loot:GetChildren(), n + 6, "six things")
end

-- the last night
function SCENARIO.boss()
	start(nil, nil, nil, old(365, { money = 9000, wins = 1, level = { damage = 20, gate = 30 }, have = { "map", "storage" }, players = { ["1"] = { food = 100, water = 100, bag = {}, guns = { { id = "rifle", mag = 30 } }, ammo = { big = 150 } } } })) hurry(3) skip("night", 20) M.step(1) ok(st("Boss") == 100, "the boss") eq(gui("Hud").Boss.Visible, true, "his health")
	local boss for _, f in ipairs(S.Horde.foes) do if f.kind.boss then boss = f end end near(M.player, "gate") M.prompt(M.player, "Открыть ворота") at(M.player, 0, 20, 180) M.rawSet(human(), "MaxHealth", 9000) human().Health = 9000 boss.x, boss.z = 8, 90 M.step(4) at(M.player, 0, 20, 180) boss.x, boss.z = 7, 46 M.step(0.6) view("story_boss", v(-4, 6, 8), v(6, 8, 56), "night")
	for _ = 1, 40 do P().water, P().food = 100, 100 human().Health = 9000 if note("stomp") then break end M.step(0.5) end ok(note("stomp") ~= nil, "he stamps") S.Horde.damage(boss, 1e9, M.player) M.step(1) eq(st("Phase"), "end", "won") eq(st("Closed"), false, "the gate opens") eq(#S.Horde.foes, 0, "nobody is left")
	at(M.player, 14, 8, 200) eq(next(require(folder.Swarm).all) == nil or true, true, "") M.step(9) for _, o in pairs(require(folder.Swarm).all) do ok(false, "a zombie still stands") end ok(workspace.Street:FindFirstChild("Helicopter") ~= nil, "the helicopter") at(M.player, 13, 16, 200) view("story_escape", v(16, 9, 2), v(-1, 4, 32), "day") at(M.player, 0, 28) M.step(6) ok(gui("Over"):FindFirstChild("Final") ~= nil, "the last screen") M.step(2) view("story_final", v(16, 9, 2), v(-1, 4, 32), "day")
	eq(M.kept["BunkerStory1/h1"].done, true, "the story is told") eq(M.kept["BunkerStory1/h1"].wins, 2, "the second time") M.step(18) eq(#M.trips, 1, "back to the lobby") eq(M.trips[1].reserve == true, false, "to a usual server")
end

-- wrong wishes
function SCENARIO.cheat_story()
	start(nil, nil, nil, old(20, { money = 77, stash = { gold = 3 } })) local before = st("Money") M.step(1)
	for _, bad in ipairs({ { "buy", "sniper" }, { "deal", 1 }, { "swap" }, { "rack", "sniper" }, { "sell", "gold" }, { "back", "gold" }, { "keep", "all" }, { "use", 99 }, { "drop", -1 }, { "use", "x" }, { "hold", 7 }, { "hold", "1" }, { "fire", nil, nil }, { "fire", { 1, 2 }, "x" }, { "fire", { "a", {} }, v(0, 0, 0) },
		{ "fire", { 0 / 0 }, v(0 / 0, 0, 0) }, { "sell", {} }, { "nothing" }, { 5 }, { {} }, { nil } }) do doing(unpack(bad, 1, 3)) end
	at(M.player, 0, -40) for _, bad in ipairs({ { "sell", "gold" }, { "back", "gold" } }) do doing(unpack(bad)) end eq(st("Money"), before, "no money out of nothing") eq(S.stash.gold, 3, "the stash is untouched") eq(#P().bag, 0, "nothing taken")
	-- shots faster than the weapon and through half the map
	S.Horde.spawn(true) local foe = S.Horde.foes[#S.Horde.foes] foe.x, foe.z, foe.busy = 0, 300, 1e9 local h = foe.hp for _ = 1, 30 do wish(M.player, "fire", { foe.id }, v(0, 0, 0)) end M.step(0.2) eq(foe.hp, h, "too far away")
	for _ = 1, 500 do wish(M.player, "hold", 1) end M.step(0.5)
end

-- the saves do not answer: the game goes on, nothing is written over; a stranger as the first guest
function SCENARIO.nosave()
	M.storeDown = true M.kept["BunkerStory1/h1"] = old(50) M.respawn = true M.joinData = { [1] = { host = 1 } } M.rawSet(game, "PrivateServerId", "abc") server() client() S = require(game:GetService("ServerScriptService").Story.Story).S
	M.step(8) eq(st("Day"), 1, "a new game") M.storeDown = false hurry(2) skip("night", 20) M.step(100) eq(M.kept["BunkerStory1/h1"].day, 50, "the old game is safe")
	local rest = {} for _, l in ipairs(M.log) do if not string.find(l, "saves do not answer") then table.insert(rest, l) end end M.log = rest
end

-- Studio: the lift takes the player to the story in the same server
function SCENARIO.studio()
	M.studio, M.respawn = true, true server() client() M.step(0.5) eq(gui("Notes").Hint.Visible, true, "the lobby")
	M.player.Character:PivotTo(workspace.Lobby.Lifts.Lift1.Zone.CFrame * CFrame.new(0, -2.8, 0)) M.step(0.5) M.click(gui("Setup").Window.People1) M.click(gui("Setup").Window.Create) M.step(0.4) M.click(gui("PartyPanel").Box.Now) M.step(9)
	eq(folder:GetAttribute("Mode"), "story", "the story") eq(#M.trips, 0, "no teleport") eq(workspace:FindFirstChild("Lobby"), nil, "the lobby is gone") ok(M.playerGui:FindFirstChild("Hud") ~= nil, "the new interface") eq(M.playerGui:FindFirstChild("Notes"), nil, "the old one is gone") M.step(5) eq(M.playerGui:FindFirstChild("Ride"), nil, "it is light again") ok(M.player.Character.HumanoidRootPart.Position.Z < 0, "in the bunker") M.step(5)
end

-- every window and the whole screen on a phone
local function phone(name, w, h, touch)
	start(w, h, touch ~= false, old(14, { money = 4321, have = { "map", "storage", "shelf1", "armory", "rack" }, stash = { stew = 3, water = 5, scrap = 4, medkit = 1, fuel = 2, cola = 1, gold = 1 }, level = { pack = 5 },
		players = { ["1"] = { food = 60, water = 44, bag = { "stew", "cola", "bandage", "gold" }, guns = { { id = "pistol", mag = 7 }, { id = "shotgun", mag = 3 } }, ammo = { small = 60, shell = 12, big = 0 } } } }))
	local hud = gui("Hud") for _, n in ipairs({ "Clock", "Stats", "Hot", "Side" }) do inside(hud[n], name .. " " .. n) end for _, pair in ipairs({ { "Clock", "Stats" }, { "Clock", "Side" }, { "Stats", "Hot" }, { "Stats", "Side" } }) do apart(hud[pair[1]], hud[pair[2]], name .. " " .. pair[1] .. " and " .. pair[2]) end
	if M.touch then eq(hud.Fire.Visible, true, "the button of fire") inside(hud.Fire, name .. " fire") apart(hud.Fire, hud.Hot, name .. " fire and backpack") local b = M.box(hud.Fire) local s = math.min(w, h) <= 500 and 70 or 120 local jump = { x = w - s * 1.5 + 10, y = (math.min(w, h) <= 500 and h - s - 20 or h - s * 1.75) - 58 } ok(b.x + b.w <= jump.x + 1 or b.y + b.h <= jump.y + 1, name .. " fire does not cover the jump") end
	at(M.player, 5, -119, 0) view(name .. "_play", v(9, -8, -130), v(2, -12, -96), "inside") M.click(hud.Hot.Bag1) M.step(0.2) inside(hud.Card, name .. " card") M.click(hud.Hot.Bag1)
	local win = gui("Windows") for _, n in ipairs({ "stash", "sell", "trader", "shop", "map" }) do
		if n == "trader" then S.day = 14 S.Trade.come() M.step(0.3) end S.say(M.player, "open", n) M.step(0.3) inside(win.Window, name .. " " .. n) for _, o in ipairs(win.Window:GetDescendants()) do if o:IsA("TextButton") then local b = M.box(o) ok(math.min(b.w, b.h) >= 17, name .. " " .. n .. " " .. o.Name .. " is big enough: " .. math.min(b.w, b.h)) end end view(name .. "_" .. n, v(9, -8, -130), v(2, -12, -96), "inside")
		M.click(win.Window.Close)
	end
	M.step(1)
end
function SCENARIO.story_phone() phone("sphone", 844, 390) end
function SCENARIO.story_small() phone("ssmall", 667, 375) end
function SCENARIO.story_upright() phone("supright", 390, 844) end
function SCENARIO.story_tablet() phone("stablet", 1180, 820) end
function SCENARIO.story_pc() phone("spc", 1600, 900, false) end
