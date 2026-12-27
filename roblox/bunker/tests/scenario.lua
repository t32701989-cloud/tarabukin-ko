-- Scenarios for the lobby. M is the mock, SCENE the map, SOURCES the scripts.
M.deferred = DEFERRED
local checks, failed = 0, 0
local function ok(v, text)
	checks += 1
	if not v then failed += 1 print("FAILED " .. NAME .. ": " .. text) end
end
local function eq(a, b, text) ok(a == b, text .. ": got " .. tostring(a) .. ", need " .. tostring(b)) end

-- ---------------------------------------------------------------- the map
local PARTS = { Part = true, WedgePart = true, SpawnLocation = true }
local KEEP = {}                                           -- things of the map that only the picture needs
local function build(node, parent)
	local class, name, p, children = node[1], node[2], node[3], node[4]
	local o = M.create(class, name)
	if PARTS[class] then
		local a = p.at
		M.rawSet(o, "CFrame", CFrame.rows(a[1], a[2], a[3], { { a[4], a[5], a[6] }, { a[7], a[8], a[9] }, { a[10], a[11], a[12] } }))
		M.rawSet(o, "Size", Vector3.new(p.size[1], p.size[2], p.size[3]))
		M.rawSet(o, "Color", Color3.fromRGB(p.color[1], p.color[2], p.color[3]))
		M.rawSet(o, "Material", Enum.Material[p.mat])
		M.rawSet(o, "Transparency", p.t)
		M.rawSet(o, "CanCollide", p.solid)
		KEEP[o] = p
	elseif class == "SurfaceGui" then
		KEEP[o] = p
		for _, l in ipairs(p.labels) do
			local t = M.create("TextLabel", l.name)
			M.rawSet(t, "Text", l.text) M.rawSet(t, "TextColor3", Color3.fromRGB(l.color[1], l.color[2], l.color[3]))
			KEEP[t] = l
			t.Parent = o
		end
	elseif p.brightness then
		M.rawSet(o, "Color", Color3.fromRGB(p.color[1], p.color[2], p.color[3])) M.rawSet(o, "Brightness", p.brightness) M.rawSet(o, "Range", p.range)
		KEEP[o] = p
	end
	for _, c in ipairs(children) do build(c, o) end
	o.Parent = parent
	return o
end

local folder
local function run(name, script) return SOURCES[name](script) end
local loaded = {}
local realRequire = require
function require(o)
	if typeof(o) ~= "Instance" then return realRequire(o) end
	if loaded[o] == nil then loaded[o] = run(o.Name, o) end
	return loaded[o]
end

local function server()
	build(SCENE(), workspace)
	folder = M.create("Folder", "Bunker", game:GetService("ReplicatedStorage"))
	for name in pairs(SOURCES) do if name ~= "LobbyServer" and name ~= "LobbyClient" then M.create("ModuleScript", name, folder) end end
	task.spawn(function() run("LobbyServer", M.create("Script", "LobbyServer")) end)
end
local function client(w, h, touch)
	M.device(w or 1280, h or 720, touch or false)
	M.join()
	local camera = M.create("Camera", "Camera", workspace)
	M.rawSet(workspace, "CurrentCamera", camera) M.rawSet(camera, "CFrame", CFrame.new(0, 8, 72))
	M.spawnCharacter(58, {})
	task.spawn(function() run("LobbyClient", M.create("LocalScript", "LobbyClient")) end)
	M.step(0.3)
end
local function start(w, h, touch) server() client(w, h, touch) end

local function lift(n) return workspace.Lobby.Lifts["Lift" .. n] end
local function state(n) return lift(n):GetAttribute("State") end
local function stand(p, x, y, z, turn)
	p.Character:PivotTo(CFrame.new(x, y, z) * CFrame.Angles(0, math.rad(turn or 0), 0))
end
-- into the lift, as if the player walked there
local function go(p, n, dx, dz)
	local c = lift(n).Zone.CFrame * CFrame.new(dx or 0, -2.8, dz or 0)
	p.Character:PivotTo(c) M.step(0.3)
end
local function out(p) p.Character:PivotTo(CFrame.new(0, 3, -60)) M.step(0.3) end
local function isIn(p, n)
	local at, half = lift(n).Zone.CFrame:PointToObjectSpace(p.Character.HumanoidRootPart.Position), lift(n).Zone.Size / 2
	return math.abs(at.X) < half.X and math.abs(at.Z) < half.Z
end
local function gui(name) return M.playerGui[name] end
local function text(o) return M.get(o, "Text") end
local function told(p) for i = #M.messages, 1, -1 do if M.messages[i][1] == p then return M.messages[i][3] end end return nil end
local function screen(n) return lift(n).Screen.Sign end
local function left(n) return lift(n):GetAttribute("Ends") - workspace:GetServerTimeNow() end
local Config

-- ---------------------------------------------------------------- pictures
local function n2(v) return string.format("%.4g", v) end
local function q(s) return '"' .. string.gsub(string.gsub(string.gsub(s, "\\", "\\\\"), '"', '\\"'), "\n", "\\n") .. '"' end
local function rgb(c) return string.format("[%d,%d,%d]", c.R * 255, c.G * 255, c.B * 255) end
local function matrix(c) local r = {} for i = 1, 3 do for j = 1, 3 do table.insert(r, n2(c.R[i][j])) end end return "[" .. table.concat(r, ",") .. "]" end
local SKIN = { Color3.fromRGB(234, 184, 146), Color3.fromRGB(204, 142, 105), Color3.fromRGB(255, 204, 153), Color3.fromRGB(175, 122, 88), Color3.fromRGB(234, 184, 146), Color3.fromRGB(204, 142, 105) }
local SHIRT = { Color3.fromRGB(64, 110, 180), Color3.fromRGB(196, 70, 80), Color3.fromRGB(70, 140, 86), Color3.fromRGB(214, 150, 50), Color3.fromRGB(120, 86, 170), Color3.fromRGB(80, 90, 96) }
local function frame(name, pos, at, fov, noGui)
	if not SHOTS then return end
	local parts, lights = {}, {}
	local function row(o, col, mat, t, shape, signs, shadow, refl)
		local c, s = M.get(o, "CFrame"), M.get(o, "Size")
		table.insert(parts, string.format('{"c":"%s","s":[%s,%s,%s],"p":[%s,%s,%s],"r":%s,"col":%s,"m":"%s","t":%s,"sh":%s,"refl":%s%s}', shape, n2(s.X), n2(s.Y), n2(s.Z),
			n2(c.Position.X), n2(c.Position.Y), n2(c.Position.Z), matrix(c), rgb(col), mat, n2(t), tostring(shadow), n2(refl or 0), signs))
	end
	for _, o in ipairs(workspace.Lobby:GetDescendants()) do
		local p = KEEP[o]
		if PARTS[o.ClassName] then
			local signs = {}
			for _, g in ipairs(o:GetChildren()) do
				if g:IsA("SurfaceGui") then
					local k, ls = KEEP[g], {}
					for _, t in ipairs(g:GetChildren()) do
						local l = KEEP[t]
						table.insert(ls, string.format('{"text":%s,"x":%s,"y":%s,"w":%s,"h":%s,"color":%s,"font":"%s","align":"%s","back":%s}', q(text(t)), n2(l.x), n2(l.y), n2(l.w), n2(l.h), rgb(M.get(t, "TextColor3")), l.font, l.align,
							l.back and string.format("[%d,%d,%d]", l.back[1], l.back[2], l.back[3]) or "null"))
					end
					table.insert(signs, string.format('{"face":"%s","glow":%s,"back":%s,"l":[%s]}', k.face, n2(k.glow), k.back and string.format("[%d,%d,%d]", k.back[1], k.back[2], k.back[3]) or "null", table.concat(ls, ",")))
				end
			end
			local tr = M.get(o, "Transparency")
			if tr < 1 or #signs > 0 then
				row(o, M.get(o, "Color"), p.mat, tr, o.ClassName == "WedgePart" and "W" or p.shape == "Ball" and "S" or p.shape == "Cylinder" and "C" or "B", #signs > 0 and ',"signs":[' .. table.concat(signs, ",") .. "]" or "", p.shadow and tr == 0, p.refl)
			end
		elseif p and p.brightness then
			local c, s = M.get(o.Parent, "CFrame"), M.get(o.Parent, "Size")
			table.insert(lights, string.format('{"k":"%s","p":[%s,%s,%s],"r":%s,"col":%s,"b":%s,"range":%s,"a":%s,"f":"%s","sh":%s}', o.ClassName, n2(c.Position.X), n2(c.Position.Y), n2(c.Position.Z), matrix(c), rgb(M.get(o, "Color")),
				n2(M.get(o, "Brightness")), n2(p.range), n2(p.angle), p.face, tostring(p.shadows)))
		end
	end
	local all = { M.player }
	for _, p in ipairs(M.others) do table.insert(all, p) end
	for i, p in ipairs(all) do
		if p.Character then
			for _, o in ipairs(p.Character:GetChildren()) do
				if o:IsA("BasePart") and o.Name ~= "HumanoidRootPart" then
					local skin = o.Name == "Head" or string.find(o.Name, "Hand") or string.find(o.Name, "LowerArm")
					row(o, skin and SKIN[(i - 1) % 6 + 1] or string.find(o.Name, "Leg") and Color3.fromRGB(52, 58, 72) or string.find(o.Name, "Foot") and Color3.fromRGB(34, 34, 36) or SHIRT[(i - 1) % 6 + 1], "SmoothPlastic", 0, "B", "", true)
				end
			end
		end
	end
	local screenSize = M.screen
	print(string.format('FRAME %s\t{"w":%d,"h":%d,"touch":%s,"cam":{"pos":[%s,%s,%s],"at":[%s,%s,%s],"fov":%s},"parts":[%s],"lights":[%s],"gui":%s}', name, screenSize.w, screenSize.h, tostring(M.touch), n2(pos.X), n2(pos.Y), n2(pos.Z),
		n2(at.X), n2(at.Y), n2(at.Z), n2(fov or 70), table.concat(parts, ","), table.concat(lights, ","), noGui and "[]" or M.dump()))
end
local v = Vector3.new

local SCENARIO = {}

-- one player: comes in, chooses, waits, rides, comes back
function SCENARIO.solo()
	start() Config = require(folder.Config)
	for i = 1, 6 do eq(state(i), "free", "lift " .. i) eq(text(screen(i).Title), "СВОБОДНО", "screen " .. i) eq(text(screen(i).Count), "0/6", "count " .. i) end
	eq(gui("Notes").Hint.Visible, true, "the hint is seen") eq(gui("Setup").Enabled, false, "no window")
	frame("spawn", v(4, 8, 74), v(-1, 11, 20))
	go(M.player, 2)
	eq(state(2), "setup", "the first one chooses") eq(M.player:GetAttribute("Lift"), 2, "number of the lift") eq(gui("Setup").Enabled, true, "the window is open") eq(gui("Notes").Hint.Visible, false, "no hint")
	eq(text(screen(2).Title), "ЗАНЯТО", "screen") ok(string.find(text(screen(2).Line), "Игрок") ~= nil, "the name is on the screen")
	local w = gui("Setup").Window
	frame("setup", v(20, 8, -31), v(44, 7, -24))
	M.click(w.Mode_endless) eq(gui("Notes").Note.Visible, true, "endless is not ready")
	M.click(w.Create) M.step(0.3)
	eq(state(2), "wait", "created") eq(lift(2):GetAttribute("Mode"), "story", "the mode stays story") eq(lift(2):GetAttribute("Max"), 4, "4 people at first") eq(lift(2):GetAttribute("Friends"), false, "for everybody")
	eq(gui("Setup").Enabled, false, "the window is closed") eq(gui("PartyPanel").Enabled, true, "the panel is open")
	ok(left(2) > 14 and left(2) <= 15, "15 seconds: " .. left(2)) ok(string.find(text(screen(2).Title), "СТАРТ ЧЕРЕЗ 1[45]") ~= nil, "the screen counts: " .. text(screen(2).Title))
	eq(lift(2).Block.CanCollide, false, "the doors are open")
	M.step(left(2) - 0.5) eq(state(2), "wait", "still waits") M.step(0.8) eq(state(2), "launch", "goes") eq(lift(2).Block.CanCollide, true, "nobody walks out")
	eq(gui("PartyPanel").Enabled, false, "no panel") eq(gui("Ride").Enabled, true, "the ride") eq(text(screen(2).Title), "В ПУТИ", "screen")
	local door = lift(2).DoorL.Leaf
	M.step(1.4) ok(math.abs(door.CFrame.Position.Z + 26) < 3.7, "the door is shut " .. door.CFrame.Position.Z) ok(string.find(text(lift(2).Depth.Sign.Depth), "^%-%d+ м") ~= nil, "metres run")
	M.step(4.2) ok(string.find(text(gui("Ride").Dark.Big), "ДЕНЬ") ~= nil, "day 1") frame("day1", v(20, 8, -31), v(44, 7, -24))
	M.step(3) eq(text(gui("Ride").Dark.Big), Config.Text.demoTitle, "honest text") frame("demo", v(20, 8, -31), v(44, 7, -24))
	M.step(2.5) eq(state(2), "free", "free again") eq(M.player:GetAttribute("Lift"), nil, "outside") ok(not isIn(M.player, 2), "stands outside")
	M.step(1.5) eq(gui("Ride").Enabled, false, "the screen is clear") eq(text(lift(2).Depth.Sign.Depth), "0 м", "zero metres") ok(math.abs(door.CFrame.Position.Z + 26) > 9, "the doors are open") eq(state(2), "free", "nobody was taken again")
	eq(#M.trips, 0, "no teleport without a place")
end

-- somebody comes in: five seconds; the lift is full; the host leaves
function SCENARIO.party()
	start() local a, b, c = M.addPlayer("Аня", 2, 40), M.addPlayer("Борис", 3, 42), M.addPlayer("Вика", 4, 44)
	go(M.player, 3)
	go(a, 3, 2) ok(not isIn(a, 3), "nobody comes in during the choice") eq(told(a), "Хозяин лифта ещё выбирает. Подожди немного", "why") eq(lift(3):GetAttribute("Count"), 1, "alone")
	local w = gui("Setup").Window
	M.click(w.People3) M.click(w.Create) M.step(0.3) eq(lift(3):GetAttribute("Max"), 3, "3 people")
	M.step(3) ok(left(3) > 10, "15 seconds run")
	M.step(1) go(a, 3, 2) eq(lift(3):GetAttribute("Count"), 2, "came in") ok(left(3) > 4.4 and left(3) <= 5, "5 seconds: " .. left(3)) eq(text(screen(3).Count), "2/3", "screen")
	eq(lift(3):GetAttribute("Members"), "1,2", "members") eq(#gui("PartyPanel").Box.Seats:GetChildren(), 3, "three seats") ok(gui("PartyPanel").Box.Seats.Seat2:FindFirstChild("Face") ~= nil, "a face")
	M.step(3.6) go(b, 3, -2, 3) eq(lift(3):GetAttribute("Count"), 3, "full") ok(left(3) > 4.4, "again 5 seconds: " .. left(3))
	frame("party", v(-19, 8, -64), v(-42, 6, -57))
	go(c, 3, 0, -3) ok(not isIn(c, 3), "no place") eq(told(c), "В этом лифте нет мест", "why")
	M.click(gui("PartyPanel").Box.Leave) M.step(0.2) eq(M.player:GetAttribute("Lift"), nil, "left") ok(not isIn(M.player, 3), "outside") eq(lift(3):GetAttribute("Members"), "2,3", "the next one is the host") eq(gui("PartyPanel").Enabled, false, "no panel")
	out(a) out(b) eq(state(3), "free", "everybody has walked out") eq(lift(3):GetAttribute("Count"), 0, "empty")
	-- running in and out does not hold the lift
	M.step(1.5) go(M.player, 3) M.click(gui("Setup").Window.Create) M.step(1) go(a, 3, 2) M.step(2) out(a) local rest = left(3) go(a, 3, 2) eq(lift(3):GetAttribute("Count"), 2, "again inside") ok(left(3) < rest, "the timer goes on")
	M.step(left(3) + 0.3) eq(state(3), "launch", "the lift goes") M.step(12) eq(state(3), "free", "back")
	-- alone: five seconds at once
	M.step(1.5) go(M.player, 3) M.click(gui("Setup").Window.People1) M.click(gui("Setup").Window.Create) M.step(0.2) ok(left(3) <= 5 and left(3) > 4, "alone 5 seconds") go(c, 3) ok(not isIn(c, 3), "nobody else")
end

function SCENARIO.friends()
	start() local a, b = M.addPlayer("Аня", 2, 40), M.addPlayer("Борис", 3, 42) M.friends["1-3"] = true
	go(M.player, 1) local w = gui("Setup").Window M.click(w.FriendsYes) M.click(w.Create) M.step(0.3) eq(lift(1):GetAttribute("Friends"), true, "only friends")
	go(a, 1, 2) M.step(0.3) ok(not isIn(a, 1), "a stranger stays outside") eq(told(a), "Этот лифт только для друзей хозяина", "why") eq(lift(1):GetAttribute("Count"), 1, "alone")
	go(b, 1, 2) M.step(0.3) ok(isIn(b, 1), "a friend is inside") eq(lift(1):GetAttribute("Count"), 2, "two")
	out(b) M.friendsDown = true M.step(1) go(b, 1, 2) M.step(0.3) ok(not isIn(b, 1), "no answer of Roblox") eq(told(b), "Не получилось проверить друзей. Попробуй ещё раз", "why")
end

-- bad wishes of a client change nothing
function SCENARIO.cheat()
	start() local a = M.addPlayer("Аня", 2, 40) go(a, 4) eq(state(4), "setup", "setup")
	for _, bad in ipairs({ { 0, false, "story" }, { 7, false, "story" }, { 2.5, false, "story" }, { "3", false, "story" }, { 0 / 0, false, "story" }, { math.huge, true, "story" }, { 3, "yes", "story" }, { 3, false, "endless" }, { 3, false, "nothing" }, { 3, false, nil }, { nil, nil, nil } }) do
		M.wish(a, "create", bad[1], bad[2], bad[3]) M.step(0.3) eq(state(4), "setup", "refused " .. tostring(bad[1]) .. " " .. tostring(bad[3]))
	end
	M.wish(a, {}, {}) M.wish(M.player, "create", 3, false, "story") M.step(0.3) M.wish(M.player, "leave") M.step(0.3) eq(state(4), "setup", "a stranger cannot")
	M.wish(a, "create", 6, false, "story") M.step(0.3) eq(state(4), "wait", "created") M.wish(a, "create", 2, false, "story") M.step(0.3) eq(lift(4):GetAttribute("Max"), 6, "only once")
end

-- the host thinks too long, dies, leaves the game
function SCENARIO.gone()
	start() local a, b = M.addPlayer("Аня", 2, 40), M.addPlayer("Борис", 3, 42)
	go(M.player, 5) M.step(39) eq(state(5), "setup", "still thinks") M.step(1.5) eq(state(5), "free", "too long") ok(not isIn(M.player, 5), "outside") eq(gui("Setup").Enabled, false, "closed")
	go(a, 5) M.wish(a, "create", 3, false, "story") M.step(0.3) go(b, 5, 2) eq(lift(5):GetAttribute("Count"), 2, "two") M.rawSet(a.Character.Humanoid, "Health", 0) M.step(0.3) eq(lift(5):GetAttribute("Members"), "3", "the dead one is out")
	M.removePlayer(b) M.step(0.3) eq(state(5), "free", "he left the game") eq(lift(5):GetAttribute("Count"), 0, "empty")
	-- somebody leaves the game on the way
	go(M.player, 6) M.click(gui("Setup").Window.People1) M.click(gui("Setup").Window.Create) M.step(6) eq(state(6), "launch", "goes") M.leave() M.step(12) eq(state(6), "free", "free again")
end

-- the place is ready
function SCENARIO.trip()
	server() Config = require(folder.Config) Config.StoryPlace = 777 client() local a = M.addPlayer("Аня", 2, 40)
	go(M.player, 1) M.click(gui("Setup").Window.People2) M.click(gui("Setup").Window.Create) M.step(0.3) go(a, 1, 2) M.step(5) eq(state(1), "launch", "goes") M.tripFails = 1 M.step(8)
	eq(#M.trips, 1, "one trip, the second try") local t = M.trips[1] eq(t.place, 777, "place") eq(#t.list, 2, "two players") eq(t.reserve, true, "own server") eq(t.data.mode, "story", "mode") eq(t.data.host, 1, "host") eq(t.data.size, 2, "size")
	ok(string.find(text(gui("Ride").Dark.Big), "ДЕНЬ") ~= nil, "still day 1")
	M.step(26) eq(state(1), "free", "whoever was not taken is free") eq(told(a), Config.Text.failed, "why")
	M.tripFails = 9 M.step(2) go(M.player, 1) M.click(gui("Setup").Window.People1) M.click(gui("Setup").Window.Create) M.step(5 + 4 + 14) eq(state(1), "free", "three tries, then back") eq(#M.trips, 1, "no trip") M.step(1) eq(gui("Ride").Enabled, false, "the screen is clear")
	-- everybody leaves the game in the last seconds
	M.tripFails = 0 go(a, 2) M.wish(a, "create", 1, false, "story") M.step(6) eq(state(2), "launch", "goes") M.removePlayer(a) M.step(6) eq(state(2), "free", "the lift does not hang")
	M.studio = true M.tripFails = 0 M.step(1) go(M.player, 1) M.click(gui("Setup").Window.Create) M.step(5 + 4 + 8) eq(#M.trips, 1, "no teleport in Studio") eq(lift(1):GetAttribute("Demo"), true, "demo in Studio")
end

-- every lift works, also all six together
function SCENARIO.all()
	start() local list = { M.player } for i = 2, 6 do table.insert(list, M.addPlayer("Игрок" .. i, i, 30 + i * 3)) end
	for i, p in ipairs(list) do go(p, i) eq(state(i), "setup", "lift " .. i) eq(p:GetAttribute("Lift"), i, "player " .. i) end
	for i, p in ipairs(list) do M.wish(p, "create", i, i % 2 == 0, "story") end M.step(0.3)
	for i in ipairs(list) do eq(state(i), "wait", "lift " .. i) eq(lift(i):GetAttribute("Max"), i, "max " .. i) end
	frame("hall", v(2, 9, -4), v(0, 9, -60), 70, true)
	M.step(34) for i, p in ipairs(list) do eq(state(i), "free", "lift " .. i) ok(not isIn(p, i), "outside " .. i) ok(math.abs(p.Character.HumanoidRootPart.Position.X) < 27, "in the hall") end
end

local function phone(name, w, h)
	start(w, h, true) frame(name .. "_hud", v(4, 8, 74), v(-1, 11, 20)) local a = M.addPlayer("Аня", 2, 40)
	go(M.player, 2) local win = gui("Setup").Window
	local box = M.box(win) ok(box.x >= 0 and box.y >= 0 and box.x + box.w <= w + 1 and box.y + box.h <= h - 58 + 1, name .. " the window fits")
	for _, o in ipairs(win:GetChildren()) do if o:IsA("TextButton") then local b = M.box(o) ok(math.min(b.w, b.h) >= 32, name .. " " .. o.Name .. " is big enough: " .. math.min(b.w, b.h)) end end
	frame(name .. "_setup", v(20, 8, -31), v(44, 7, -24))
	M.click(win.People6) M.click(win.FriendsNo) M.click(win.Mode_story) M.click(win.Create) M.step(0.3) go(a, 2, 2, 2) eq(lift(2):GetAttribute("Count"), 2, "two")
	frame(name .. "_party", v(19, 8, -31), v(44, 6, -25)) M.click(gui("PartyPanel").Box.Leave) M.step(0.3) eq(M.player:GetAttribute("Lift"), nil, "left")
end
function SCENARIO.phone() phone("phone", 844, 390) end
function SCENARIO.phone_small() phone("small", 667, 375) end
function SCENARIO.upright() phone("upright", 390, 844) end
function SCENARIO.tablet() phone("tablet", 1180, 820) end

SCENARIO[NAME]()
for _, line in ipairs(M.log) do if not (NAME == "trip" and string.find(line, "teleport failed")) then failed += 1 print("LOG " .. NAME .. ": " .. line) end end
print(string.format("%s%s: %d checks, %d failed", NAME, DEFERRED and " (deferred)" or "", checks, failed))
