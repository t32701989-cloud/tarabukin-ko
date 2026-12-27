--!strict
--!native
--!optimize 2
-- The zombies think on the server as points on a grid; the clients draw them. ServerScriptService.Story.Horde
-- Ten times a second every client gets one small message (a buffer) with all of them:
--   number of zombies, then for each: id u16, kind u8, x and z i16 (1/64 of a stud), health u8 (0..255), flags u8 (1 = strikes, 2 = asleep)
local Horde = {}
local S: any
local Foes: any, World: any, Cells: any, Builds: any

local NX, NZ, X0, Z0, CELL = 0, 0, 0, 0, 2
local SIDE, TOP = 0, 0                                          -- the edges of the city
local wall: buffer                                              -- 1 = closed for ever, 2 = closed for now
local town: buffer                                              -- the walls of the city without the things on the free places
local dist: buffer                                              -- steps to the nearest player, two bytes for a cell
local fresh: buffer                                             -- the next field: it grows a little in every step and then takes the place of dist
local queue: buffer
local FAR, STEPS = 65535, 210                                   -- nobody looks for a way that is longer

type Foe = {
	id: number, kind: any, x: number, z: number, hp: number, max: number, awake: boolean, strike: number, busy: number,
	toX: number, toZ: number, think: number, pay: number, gate: number, hit: number, lost: boolean?,
}
local foes: { Foe } = {}
Horde.foes = foes
local nextId = 0
local rng = Random.new()
local boss: Foe? = nil
local stompAt = 0

-- ---------------------------------------------------------------- the grid
local function at(x: number, z: number): number
	local i, j = (x - X0) // CELL, (z - Z0) // CELL
	if i < 0 or j < 0 or i >= NX or j >= NZ then
		return -1
	end
	return j * NX + i
end

local function closed(x: number, z: number): boolean
	local c = at(x, z)
	return c < 0 or buffer.readu8(wall, c) ~= 0
end

-- nothing stands between two points (steps of one stud)
local function clear(x: number, z: number, x2: number, z2: number): boolean
	local dx, dz = x2 - x, z2 - z
	local n = math.ceil(math.sqrt(dx * dx + dz * dz))
	for i = 1, n - 1 do
		if closed(x + dx * i / n, z + dz * i / n) then
			return false
		end
	end
	return true
end
Horde.clear = clear

local function rows(text: string, nx: number, fn: (number, number) -> ())
	local j = 0
	for word in string.gmatch(text, "[^/]+") do
		local bits = {}
		for h = 1, #word do
			local v = tonumber(string.sub(word, h, h), 16) :: number
			for b = 3, 0, -1 do
				table.insert(bits, bit32.extract(v, b))
			end
		end
		local first = #bits - nx                                    -- behind the 1 that stands in front
		for i = 1, nx do
			if bits[first + i] == 1 then
				fn(i - 1, j)
			end
		end
		j += 1
	end
end

local function put(c: number, v: number)
	if c >= 0 then
		buffer.writeu8(wall, c, v)
	end
end

local function rect(x1: number, x2: number, z1: number, z2: number, v: number)
	for z = z1, z2, CELL do
		for x = x1, x2, CELL do
			put(at(x, z), v)
		end
	end
end

-- the ground of a new street: plan is from World.plan
function Horde.street(plan: any)
	local first = ((0 - Z0) // CELL + 1) * NX
	buffer.copy(wall, first, town, first)
	for _, lot in ipairs(plan.lots) do
		rows(Cells.Lots[lot.name], 20, function(i, j)
			local x, z = i * 2 - 19, j * 2 - 19                          -- the middle of the cell in the lot
			for _ = 1, lot.turn / 90 do                                -- a quarter turn around Y
				x, z = z, -x
			end
			put(at(lot.x + x, lot.z + z), 1)
		end)
	end
end

local FIRST, STEP = -57, 28                                     -- the same numbers as in tools/shelter.py
function Horde.door(id: string)
	local i = table.find(Builds.Rooms, id) :: number - 1
	local z, side = FIRST - STEP / 2 - i // 2 * STEP, i % 2 == 0 and -1 or 1
	rect(side * 7 - 0.5, side * 7 + 1.5, z - 3.5, z + 3.5, 0)
end
function Horde.rock(k: number)
	rect(-5, 5, FIRST - k * STEP - 1.6, FIRST - k * STEP + 0.4, 0)
end
function Horde.wall(id: string)
	for _, c in ipairs(Cells.Things[id] or {}) do
		put(at(Cells.X + c % Cells.NX * 2 + 1, Cells.Z + c // Cells.NX * 2 + 1), 1)
	end
end

-- how many steps it is to the nearest player (or to the shut gate)
local targets: { { x: number, z: number, y: number, root: BasePart, player: Player } } = {}
local head, tail, growing, shut = 1, 0, false, false
local AT_ONCE = 9000                                            -- cells in one step: the server never stops for long

local function begin(x: number, z: number)
	local c = at(x, z)
	if c >= 0 and buffer.readu16(fresh, c * 2) == FAR then
		buffer.writeu16(fresh, c * 2, 0)
		tail += 1
		buffer.writeu32(queue, tail * 4, c)
	end
end

local function flow()
	head, tail, growing, shut = 1, 0, true, S.closed
	buffer.fill(fresh, 0, 255)
	for _, t in ipairs(targets) do
		if closed(t.x, t.z) then                                      -- stands on a car or between walls: they come as near as they can
			for dx = -8, 8, 2 do
				for dz = -8, 8, 2 do
					if not closed(t.x + dx, t.z + dz) then
						begin(t.x + dx, t.z + dz)
					end
				end
			end
		end
		begin(t.x, t.z)
	end
	if shut then
		for x = -7, 7, 2 do
			begin(x, 1)
		end
	end
end

local function grow()
	local gate = at(0, -2.7) // NX
	local all = NX * NZ
	local last = head + AT_ONCE
	while head <= tail and head < last do
		local c = buffer.readu32(queue, head * 4)
		head += 1
		local d = buffer.readu16(fresh, c * 2) + 1
		if d < STEPS then
			for way = 1, 4 do
				local n = way == 1 and c + 1 or way == 2 and c - 1 or way == 3 and c + NX or c - NX
				if n >= 0 and n < all and buffer.readu8(wall, n) == 0 and buffer.readu16(fresh, n * 2) == FAR and not (shut and n // NX == gate) then
					buffer.writeu16(fresh, n * 2, d)
					tail += 1
					buffer.writeu32(queue, tail * 4, n)
				end
			end
		end
	end
	if head > tail then
		growing = false
		dist, fresh = fresh, dist
	end
end

-- ---------------------------------------------------------------- coming and going
local function add(kind: any, x: number, z: number, awake: boolean): Foe
	nextId = nextId % 65000 + 1
	local hp, gate, pay = Foes.power(S.day)
	local health = kind.hp * hp / Foes.power(kind.day)                 -- the numbers of a kind are for the day when it comes
	local foe: Foe = {
		id = nextId, kind = kind, x = x, z = z, hp = health, max = health, awake = awake, strike = 0, busy = 0, toX = x, toZ = z, think = 0,
		pay = math.max(1, math.floor(kind.pay * pay / select(3, Foes.power(kind.day)) + 0.5)), gate = kind.gate * gate / select(2, Foes.power(kind.day)), hit = Foes.hit(kind, S.day),
	}
	table.insert(foes, foe)
	return foe
end

-- a free cell of the city that is so many steps away from the players (or from the gate)
local function place(low: number, high: number): (number?, number?)
	local out = {}
	for _, t in ipairs(targets) do
		if t.z > 0 then
			table.insert(out, t)
		end
	end
	for _ = 1, 90 do
		local t = #out > 0 and out[rng:NextInteger(1, #out)] or nil
		local x, z = (t and t.x or 0) + rng:NextNumber(-high, high) * 1.5, (t and t.z or 0) + rng:NextNumber(-high, high) * 1.5
		local c = z > 46 and at(x, z) or -1
		if c >= 0 and buffer.readu8(wall, c) == 0 then
			local d = buffer.readu16(dist, c * 2)
			if d >= low and d <= high then
				return x, z
			end
		end
	end
	return nil, nil
end

function Horde.spawn(awake: boolean): boolean
	local x, z = place(awake and 34 or 36, awake and 95 or 130)
	if x and z then
		add(Foes.pick(rng, S.day), x, z, awake)
		return true
	end
	return false
end

local function send(now: number)
	local n = math.min(#foes, 90)
	local b = buffer.create(1 + n * 9)
	buffer.writeu8(b, 0, n)
	for i = 1, n do
		local foe, p = foes[i], 1 + (i - 1) * 9
		buffer.writeu16(b, p, foe.id)
		buffer.writeu8(b, p + 2, foe.kind.index)
		buffer.writei16(b, p + 3, math.floor(foe.x * 64))
		buffer.writei16(b, p + 5, math.floor(foe.z * 64))
		buffer.writeu8(b, p + 7, math.clamp(math.ceil(foe.hp / foe.max * 255), 1, 255))
		buffer.writeu8(b, p + 8, (now < foe.busy and 1 or 0) + (foe.awake and 0 or 2))
	end
	S.mob:FireAllClients(b)
end

function Horde.boss()
	local kind = Foes.ById.boss
	local x, z = place(110, 170)
	local foe = add(kind, x or 0, z or 230, true)
	foe.hp = 30000 * S.Base.damage() * (0.6 + 0.4 * S.count())
	foe.max = foe.hp
	foe.gate, foe.pay = S.Base.gateMax() / 14, 0
	boss, stompAt = foe, os.clock() + 12
	S.set("Boss", 100)
end

function Horde.clearAll()
	table.clear(foes)
	send(0)                                                      -- the clients hear at once that nobody is left
	boss = nil
	S.set("Boss", nil)
end

local function die(foe: Foe, by: Player?)
	local i = table.find(foes, foe)
	if not i then
		return
	end
	table.remove(foes, i)
	S.kills += 1
	S.killed(foe, by)
	if foe == boss then
		boss = nil
		S.set("Boss", nil)
		S.won()
	end
end

function Horde.find(id: number): Foe?
	for _, foe in ipairs(foes) do
		if foe.id == id then
			return foe
		end
	end
	return nil
end

-- returns true when it is dead
function Horde.damage(foe: Foe, amount: number, by: Player?): boolean
	if foe.hp <= 0 then
		return true
	end
	foe.hp -= amount
	if not foe.awake then
		foe.awake = true
	end
	for _, other in ipairs(foes) do                             -- the noise wakes the neighbours
		if not other.awake and math.abs(other.x - foe.x) < 22 and math.abs(other.z - foe.z) < 22 then
			other.awake = true
		end
	end
	if foe == boss then
		S.set("Boss", math.max(0, math.ceil(foe.hp / foe.max * 100)))
	end
	if foe.hp <= 0 then
		die(foe, by)
		return true
	end
	return false
end

-- ---------------------------------------------------------------- one step (ten times a second)
local function strike(foe: Foe, t: any)
	local humanoid = S.human(t.player)
	if humanoid and humanoid.Health > 0 then
		S.Bag.hurt(t.player, foe.hit)
		if foe.kind.spit then
			S.say(nil, "spit", foe.id, t.root.Position)
		end
	end
end

local lastFlow, turretAt, trapAt = 0, 0, 0
local TURRETS = { { "turret1", -14 }, { "turret2", 14 }, { "turret3", -24 }, { "turret4", 24 } }

local function defences(now: number)
	local Base = S.Base
	if now >= turretAt then
		turretAt = now + (Base.on("control") and 0.25 or 0.5)
		local shots = {}
		for _, one in ipairs(TURRETS) do
			if Base.on(one[1]) then
				local best, near = nil, 95
				for _, foe in ipairs(foes) do
					if foe.z > 1 then
						local d = math.sqrt((foe.x - one[2]) ^ 2 + foe.z ^ 2)
						if d < near and foe.awake then
							best, near = foe, d
						end
					end
				end
				if best then
					table.insert(shots, one[1])
					table.insert(shots, best.id)
					Horde.damage(best, 17 * Base.damage() * (Base.on("cooling") and 2 or 1), nil)
				end
			end
		end
		if #shots > 0 then
			S.say(nil, "turret", shots)
		end
	end
	if now >= trapAt then
		trapAt = now + 0.5
		local spikes, flame = S.have.spikes, Base.on("flame")
		if spikes or flame then
			for _, foe in ipairs(table.clone(foes)) do
				if foe.z > 1 and foe.z < 15 and math.abs(foe.x) < 26 then
					local v = (spikes and foe.z > 7 and 3 or 0) + (flame and foe.z < 13 and math.abs(foe.x) < 14 and 11 or 0)
					if v > 0 then
						Horde.damage(foe, v * Base.damage(), nil)
					end
				end
			end
		end
	end
end

local AROUND = { { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 }, { 1, 1 }, { 1, -1 }, { -1, 1 }, { -1, -1 } }

local function walk(foe: Foe, dx: number, dz: number, far: number)
	local d = math.sqrt(dx * dx + dz * dz)
	if d < 0.05 then
		return
	end
	local k = math.min(1, far / d)
	local x, z = foe.x + dx * k, foe.z + dz * k
	if not closed(x, z) or closed(foe.x, foe.z) then
		foe.x, foe.z = x, z
	elseif not closed(x, foe.z) then                             -- slides along the wall
		foe.x = x
	elseif not closed(foe.x, z) then
		foe.z = z
	end
	foe.x, foe.z = math.clamp(foe.x, -SIDE, SIDE), math.clamp(foe.z, -254, TOP)
end

local function think(foe: Foe, dt: number, now: number, night: boolean)
	local kind = foe.kind
	-- the nearest player
	local best, near = nil, FAR
	for _, t in ipairs(targets) do
		local d = math.sqrt((t.x - foe.x) ^ 2 + (t.z - foe.z) ^ 2)
		if d < near then
			best, near = t, d
		end
	end
	if not foe.awake then
		if best and near > 330 and (best.z > 0 or foe.z > 330) then
			foe.lost = true
			return
		end
		if best and near < 44 and clear(foe.x, foe.z, best.x, best.z) then
			foe.awake = true
		else
			if now > foe.think then                                    -- strolls about
				foe.think = now + rng:NextNumber(3, 7)
				foe.toX, foe.toZ = foe.x + rng:NextNumber(-14, 14), math.max(48, foe.z + rng:NextNumber(-14, 14))
			end
			walk(foe, foe.toX - foe.x, foe.toZ - foe.z, kind.speed * 0.35 * dt)
			return
		end
	elseif not night and near > 110 and not kind.boss then
		foe.awake, foe.think = false, now + 2
		return
	end
	if now < foe.busy then                                         -- stands while it strikes
		return
	end
	local seen = best and near < 60 and math.abs(best.y - 3) < 9 and clear(foe.x, foe.z, best.x, best.z)
		and not (S.closed and (best.z < -2.7) ~= (foe.z < -2.7) and not kind.spit)
	if seen and best and near <= kind.reach then
		if now >= foe.strike then
			foe.strike, foe.busy = now + (kind.spit and 2.6 or 1.25), now + 0.45
			local t = best
			task.delay(0.25, function()
				local ok = foe.hp > 0 and math.sqrt((t.root.Position.X - foe.x) ^ 2 + (t.root.Position.Z - foe.z) ^ 2) <= kind.reach + 2.5
				if ok then
					strike(foe, t)
				end
			end)
		end
		return
	end
	if S.closed and foe.z > -2.7 and foe.z < (kind.spit and 20 or kind.wide + 3.4) and math.abs(foe.x) < 8.5 + kind.wide then
		if now >= foe.strike then
			foe.strike, foe.busy = now + 1.25, now + 0.45
			S.Base.hurt(foe.gate)
			S.say(nil, "bang", foe.x)
		end
		return
	end
	local speed = kind.speed
	if foe.z > 2 and foe.z < 19 and S.have.wire and math.abs(foe.x) < 32 then
		speed *= 0.6
	end
	if night and foe.z > 0 and S.Base.on("flood") then
		speed *= 0.88
	end
	if seen and best and near < 30 and not kind.spit then
		walk(foe, best.x - foe.x, best.z - foe.z, math.min(speed * dt, math.max(0, near - 2.4)))
		return
	end
	-- down the field of steps
	local c = at(foe.x, foe.z)
	if c < 0 then
		foe.x, foe.z = 0, 200
		return
	end
	local i, j = c % NX, c // NX
	local low, toI, toJ = buffer.readu16(dist, c * 2), i, j
	for n, a in ipairs(AROUND) do
		local ni, nj = i + a[1], j + a[2]
		if ni >= 0 and nj >= 0 and ni < NX and nj < NZ then
			local d = buffer.readu16(dist, (nj * NX + ni) * 2)
			if d < low and (n <= 4 or buffer.readu8(wall, j * NX + ni) == 0 and buffer.readu8(wall, nj * NX + i) == 0) then
				low, toI, toJ = d, ni, nj
			end
		end
	end
	if low < FAR then
		walk(foe, X0 + toI * CELL + 1 - foe.x, Z0 + toJ * CELL + 1 - foe.z, speed * dt)
	end
end

local function apart()
	for i = 1, #foes do
		local a = foes[i]
		for k = i + 1, #foes do
			local b = foes[k]
			local dx, dz = b.x - a.x, b.z - a.z
			local r = (a.kind.wide + b.kind.wide) * 0.8
			local d2 = dx * dx + dz * dz
			if d2 < r * r then
				local d = math.sqrt(d2)
				if d < 0.01 then
					dx, dz, d = 0.1, (k % 3 - 1) * 0.1, 0.14
				end
				local push = (r - d) / d * 0.25
				local heavy = a.kind.wide / (a.kind.wide + b.kind.wide)
				if not closed(b.x + dx * push, b.z + dz * push) then
					b.x += dx * push * heavy
					b.z += dz * push * heavy
				end
				if not closed(a.x - dx * push, a.z - dz * push) then
					a.x -= dx * push * (1 - heavy)
					a.z -= dz * push * (1 - heavy)
				end
			end
		end
	end
end

local quiet = false
function Horde.step(dt: number, night: boolean)
	local now = os.clock()
	table.clear(targets)
	for player in pairs(S.players) do
		local root = S.root(player)
		if root and S.players[player].ready then
			local p = root.Position
			table.insert(targets, { x = p.X, z = p.Z, y = p.Y, root = root, player = player })
		end
	end
	if growing then
		grow()
	elseif now - lastFlow >= 0.5 and (#foes > 0 or lastFlow == 0 or now - lastFlow > 2) then
		lastFlow = now
		flow()
		grow()
	end
	for _, foe in ipairs(table.clone(foes)) do
		if foe.hp > 0 then
			think(foe, dt, now, night)
			if foe.lost then                                       -- everybody has gone far away: it is somewhere else now
				table.remove(foes, table.find(foes, foe) :: number)
			end
		end
	end
	apart()
	defences(now)
	if boss and now >= stompAt then                              -- a blow against the ground: run away from the red ring
		stompAt = now + 9
		local b = boss :: Foe
		S.say(nil, "stomp", b.x, b.z)
		b.busy = now + 1.6
		task.delay(1.4, function()
			for _, t in ipairs(targets) do
				local p = t.root.Position
				if math.sqrt((p.X - b.x) ^ 2 + (p.Z - b.z) ^ 2) < 24 and p.Z > -2 and b.hp > 0 then
					S.Bag.hurt(t.player, 40)
				end
			end
		end)
	end
	if #foes > 0 or not quiet then
		quiet = #foes == 0
		send(now)
	end
end

function Horde.start(state: any)
	S = state
	Foes, World, Cells, Builds = S.Foes, S.World, S.Cells, S.Builds
	NX, NZ, X0, Z0, CELL = World.NX, World.NZ, World.X0, World.Z0, World.CELL
	SIDE, TOP = World.Left - 4, World.Top - 4
	wall, town, dist, fresh, queue = buffer.create(NX * NZ), buffer.create(NX * NZ), buffer.create(NX * NZ * 2), buffer.create(NX * NZ * 2), buffer.create(NX * NZ * 4 + 8)
	for j = 0, (0 - Z0) // CELL do
		for i = 0, NX - 1 do
			buffer.writeu8(wall, j * NX + i, 1)
		end
	end
	for j = 0, Cells.NZ - 1 do
		for i = 0, Cells.NX - 1 do
			put(at(Cells.X + i * 2 + 1, Cells.Z + j * 2 + 1), 0)
		end
	end
	rows(Cells.City, Cells.CityNX, function(i, j)
		buffer.writeu8(town, at(Cells.CityX + i * 2 + 1, Cells.CityZ + j * 2 + 1), 1)
	end)
	rows(Cells.Bunker, Cells.NX, function(i, j)
		put(at(Cells.X + i * 2 + 1, Cells.Z + j * 2 + 1), 1)
	end)
	for i = 0, #Builds.Rooms - 1 do                              -- the shutters and the rubble
		local z, side = FIRST - STEP / 2 - i // 2 * STEP, i % 2 == 0 and -1 or 1
		rect(side * 7 - 0.5, side * 7 + 1.5, z - 3.5, z + 3.5, 2)
	end
	for k = 1, #Builds.Rooms / 2 - 1 do
		rect(-5, 5, FIRST - k * STEP - 1.6, FIRST - k * STEP + 0.4, 2)
	end
	buffer.fill(dist, 0, 255)
end

return Horde
