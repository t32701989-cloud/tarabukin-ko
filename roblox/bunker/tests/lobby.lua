-- Scenarios of the lobby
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
local function told(p) for i = #M.messages, 1, -1 do if M.messages[i][1] == p then return M.messages[i][3] end end return nil end
local function screen(n) return lift(n).Screen.Sign end
local function left(n) return lift(n):GetAttribute("Ends") - workspace:GetServerTimeNow() end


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
	M.click(w.Mode_endless) eq(gui("Notes").Note.Visible, true, "endless is not ready") ok(w.Mode_story:FindFirstChild("Picture") ~= nil and #w.Mode_endless.Picture:GetChildren() > 50, "pictures")
	M.click(w.Create) M.step(0.3)
	eq(state(2), "wait", "created") eq(lift(2):GetAttribute("Mode"), "story", "the mode stays story") eq(lift(2):GetAttribute("Max"), 4, "4 people at first") eq(lift(2):GetAttribute("Friends"), false, "for everybody")
	eq(gui("Setup").Enabled, false, "the window is closed") eq(gui("PartyPanel").Enabled, true, "the panel is open")
	ok(left(2) > 19 and left(2) <= 20, "20 seconds: " .. left(2)) ok(string.find(text(screen(2).Title), "СТАРТ ЧЕРЕЗ") ~= nil, "the screen counts: " .. text(screen(2).Title))
	eq(lift(2).Block.CanCollide, false, "the doors are open")
	M.step(left(2) - 0.5) eq(state(2), "wait", "still waits") M.step(0.8) eq(state(2), "launch", "nobody has come: goes alone") eq(lift(2).Block.CanCollide, true, "nobody walks out")
	eq(gui("PartyPanel").Enabled, false, "no panel") eq(gui("Ride").Enabled, true, "the ride") eq(text(screen(2).Title), "В ПУТИ", "screen")
	local door = lift(2).DoorL.Leaf
	M.step(1.4) ok(math.abs(door.CFrame.Position.Z + 26) < 3.7, "the door is shut " .. door.CFrame.Position.Z) ok(string.find(text(lift(2).Depth.Sign.Depth), "^%-%d+ м") ~= nil, "metres run")
	M.step(4.2) ok(string.find(text(gui("Ride").Dark.Big), "ДЕНЬ") ~= nil, "day 1") frame("day1", v(20, 8, -31), v(44, 7, -24))
	eq(#M.trips, 1, "on the way") eq(M.trips[1].place, 4242, "this very place") eq(M.trips[1].reserve, true, "an own server")
	M.step(27) eq(state(2), "free", "free again") eq(M.player:GetAttribute("Lift"), nil, "outside") ok(not isIn(M.player, 2), "stands outside")
	M.step(1.5) eq(gui("Ride").Enabled, false, "the screen is clear") eq(text(lift(2).Depth.Sign.Depth), "0 м", "zero metres") ok(math.abs(door.CFrame.Position.Z + 26) > 9, "the doors are open") eq(state(2), "free", "nobody was taken again")
end

-- "start at once" and "leave"; only the host may
function SCENARIO.now()
	start() local a = M.addPlayer("Аня", 2, 40)
	go(M.player, 2) M.click(gui("Setup").Window.People2) M.click(gui("Setup").Window.FriendsNo) M.click(gui("Setup").Window.Create) M.step(0.3)
	local box = gui("PartyPanel").Box
	eq(box.Now.Visible, true, "the button") ok(string.find(text(box.Line), "поедешь один") ~= nil, "what happens") frame("wait", v(20, 8, -31), v(44, 7, -24))
	go(a, 2, 2) M.step(0.5) ok(left(2) <= 5, "5 seconds") M.wish(a, "now") M.step(0.4) eq(state(2), "wait", "a guest cannot start")
	M.click(box.Now) M.step(0.2) eq(state(2), "launch", "at once") M.step(5) eq(#M.trips, 1, "on the way") eq(#M.trips[1].list, 2, "both")
end

-- an old game: go on or begin anew
function SCENARIO.saved()
	M.kept["BunkerStory1/h1"] = { v = 1, day = 37, money = 900, seed = 5, have = { "storage" }, level = {}, stash = {}, players = {} }
	start() M.step(0.5) eq(M.player:GetAttribute("Saved"), 37, "the day is known")
	go(M.player, 1) local w = gui("Setup").Window
	ok(string.find(text(w.Go_on), "37") ~= nil, "the day stands on the button") frame("setup_saved", v(20, 8, -31), v(44, 7, -24))
	M.click(w.Fresh) ok(string.find(text(w.Hint), "пропадёт") ~= nil, "a warning") M.click(w.Create) M.step(0.3) M.click(gui("PartyPanel").Box.Now) M.step(5) eq(M.trips[1].data.fresh, true, "anew")
end

-- somebody comes in: five seconds; the lift is full; the host leaves
function SCENARIO.party()
	start() local a, b, c = M.addPlayer("Аня", 2, 40), M.addPlayer("Борис", 3, 42), M.addPlayer("Вика", 4, 44)
	go(M.player, 3)
	go(a, 3, 2) ok(not isIn(a, 3), "nobody comes in during the choice") eq(told(a), "Хозяин лифта ещё выбирает. Подожди немного", "why") eq(lift(3):GetAttribute("Count"), 1, "alone")
	local w = gui("Setup").Window
	M.click(w.People3) M.click(w.Create) M.step(0.3) eq(lift(3):GetAttribute("Max"), 3, "3 people")
	M.step(3) ok(left(3) > 15, "20 seconds run")
	M.step(1) go(a, 3, 2) eq(lift(3):GetAttribute("Count"), 2, "came in") ok(left(3) > 4.4 and left(3) <= 5, "5 seconds: " .. left(3)) eq(text(screen(3).Count), "2/3", "screen")
	eq(lift(3):GetAttribute("Members"), "1,2", "members") eq(#gui("PartyPanel").Box.Seats:GetChildren(), 3, "three seats") ok(gui("PartyPanel").Box.Seats.Seat2:FindFirstChild("Face") ~= nil, "a face")
	M.step(3.6) go(b, 3, -2, 3) eq(lift(3):GetAttribute("Count"), 3, "full") ok(left(3) > 4.4, "again 5 seconds: " .. left(3))
	frame("party", v(-19, 8, -64), v(-42, 6, -57))
	go(c, 3, 0, -3) ok(not isIn(c, 3), "no place") eq(told(c), "В этом лифте нет мест", "why")
	M.click(gui("PartyPanel").Box.Leave) M.step(0.2) eq(M.player:GetAttribute("Lift"), nil, "left") ok(not isIn(M.player, 3), "outside") eq(lift(3):GetAttribute("Members"), "2,3", "the next one is the host") eq(gui("PartyPanel").Enabled, false, "no panel")
	out(a) out(b) eq(state(3), "free", "everybody has walked out") eq(lift(3):GetAttribute("Count"), 0, "empty")
	-- running in and out does not hold the lift
	M.step(1.5) go(M.player, 3) M.click(gui("Setup").Window.Create) M.step(1) go(a, 3, 2) M.step(2) out(a) local rest = left(3) go(a, 3, 2) eq(lift(3):GetAttribute("Count"), 2, "again inside") ok(left(3) < rest, "the timer goes on")
	M.step(left(3) + 0.3) eq(state(3), "launch", "the lift goes") M.step(31) eq(state(3), "free", "back")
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
	go(M.player, 6) M.click(gui("Setup").Window.People1) M.click(gui("Setup").Window.Create) M.step(6) eq(state(6), "launch", "goes") M.leave() M.step(20) eq(state(6), "free", "free again")
end

-- the way to the own server
function SCENARIO.trip()
	start() Config = require(folder.Config) local a = M.addPlayer("Аня", 2, 40)
	go(M.player, 1) M.click(gui("Setup").Window.People2) M.click(gui("Setup").Window.FriendsNo) M.click(gui("Setup").Window.Create) M.step(0.3) go(a, 1, 2) M.step(5) eq(state(1), "launch", "goes") M.tripFails = 1 M.step(8)
	eq(#M.trips, 1, "one trip, the second try") local t = M.trips[1] eq(t.place, 4242, "place") eq(#t.list, 2, "two players") eq(t.reserve, true, "own server") eq(t.data.mode, "story", "mode") eq(t.data.host, 1, "host") eq(t.data.size, 2, "size") eq(t.data.fresh, false, "not anew")
	ok(string.find(text(gui("Ride").Dark.Big), "ДЕНЬ") ~= nil, "still day 1")
	M.step(26) eq(state(1), "free", "whoever was not taken is free") eq(told(a), Config.Text.failed, "why")
	M.tripFails = 9 M.step(2) go(M.player, 1) M.click(gui("Setup").Window.People1) M.click(gui("Setup").Window.Create) M.step(5 + 4 + 14) eq(state(1), "free", "three tries, then back") eq(#M.trips, 1, "no trip") M.step(1) eq(gui("Ride").Enabled, false, "the screen is clear")
	-- everybody leaves the game in the last seconds
	M.tripFails = 0 go(a, 2) M.wish(a, "create", 1, false, "story") M.step(6) eq(state(2), "launch", "goes") M.removePlayer(a) M.step(6) eq(state(2), "free", "the lift does not hang")
end

-- every lift works, also all six together
function SCENARIO.all()
	start() local list = { M.player } for i = 2, 6 do table.insert(list, M.addPlayer("Игрок" .. i, i, 30 + i * 3)) end
	for i, p in ipairs(list) do go(p, i) eq(state(i), "setup", "lift " .. i) eq(p:GetAttribute("Lift"), i, "player " .. i) end
	for i, p in ipairs(list) do M.wish(p, "create", i, i % 2 == 0, "story") end M.step(0.3)
	for i in ipairs(list) do eq(state(i), "wait", "lift " .. i) eq(lift(i):GetAttribute("Max"), i, "max " .. i) end
	frame("hall", v(2, 9, -4), v(0, 9, -60), 70, true)
	M.step(20 + 4 + 28) for i, p in ipairs(list) do eq(state(i), "free", "lift " .. i) ok(not isIn(p, i), "outside " .. i) ok(math.abs(p.Character.HumanoidRootPart.Position.X) < 27, "in the hall") end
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

