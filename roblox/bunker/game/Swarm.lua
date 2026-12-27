--!strict
-- Draws the zombies: the server sends points, here they walk, strike and fall. ReplicatedStorage.Bunker.Swarm
local folder = script.Parent
local Foes = require(folder:WaitForChild("Foes")) :: any
local Kit = require(folder:WaitForChild("Kit")) :: any
local World = require(folder:WaitForChild("World")) :: any
local art = folder:WaitForChild("Art"):WaitForChild("Zombies")

local Swarm = {}

type Group = { joint: BasePart, rest: CFrame, name: string }
type Body = { model: Model, groups: { Group }, bar: any, fill: any }
type One = {
	id: number, kind: any, body: Body, x: number, z: number, toX: number, toZ: number, turn: number, walk: number, speed: number, hp: number, strike: boolean, hit: number, fall: number?, seen: number,
}
local all: { [number]: One } = {}
Swarm.all = all
local store: { [string]: { Body } } = {}
local home: Folder
Swarm.sound = function(_: string, _: Instance?) end

-- the parts of a group hang on its invisible Joint: only six parts of a zombie are moved
local function body(kind: any): Body
	local free = store[kind.id]
	if free and #free > 0 then
		local b = table.remove(free) :: Body
		b.model.Parent = home
		return b
	end
	local model = art:WaitForChild(kind.id):Clone() :: Model
	local groups = {}
	for _, group in ipairs(model:GetChildren()) do
		local joint = group:FindFirstChild("Joint") :: BasePart?
		if joint then
			for _, part in ipairs(group:GetChildren()) do
				if part:IsA("BasePart") then
					part.CanCollide, part.CanTouch, part.CanQuery = false, false, false
					if part ~= joint then
						local weld = Instance.new("Weld")
						weld.Part0, weld.Part1 = joint, part
						weld.C0 = joint.CFrame:ToObjectSpace(part.CFrame)
						weld.Parent = part
						part.Massless, part.Anchored = true, false
					end
				end
			end
			joint.Anchored = true
			table.insert(groups, { joint = joint, rest = joint.CFrame, name = group.Name })
		end
	end
	local bar = Kit.make("BillboardGui", { Name = "Bar", Size = UDim2.fromOffset(52, 7), StudsOffsetWorldSpace = Vector3.new(0, 2.2, 0), MaxDistance = 90, Enabled = false, AlwaysOnTop = false }, nil)
	for _, g in ipairs(groups) do
		if g.name == "Head" then
			bar.Adornee = g.joint
		end
	end
	local back = Kit.make("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = Kit.Ink }, bar)
	local fill = Kit.make("Frame", { Name = "Fill", Size = UDim2.fromScale(1, 1), BackgroundColor3 = Kit.Red }, back)
	bar.Parent = model
	model.Parent = home
	return { model = model, groups = groups, bar = bar, fill = fill }
end

local function away(one: One)
	all[one.id] = nil
	one.body.model.Parent = nil
	one.body.bar.Enabled = false
	local free = store[one.kind.id] or {}
	store[one.kind.id] = free
	if #free < 12 and not one.kind.boss then
		table.insert(free, one.body)
	else
		one.body.model:Destroy()
	end
end

local stamp, heard = 0, 0
function Swarm.read(b: buffer)
	stamp += 1
	local clock = os.clock()
	heard = clock
	local count = buffer.readu8(b, 0)
	for i = 1, count do
		local p = 1 + (i - 1) * 9
		local id, kind = buffer.readu16(b, p), Foes.Kinds[buffer.readu8(b, p + 2)]
		local x, z = buffer.readi16(b, p + 3) / 64, buffer.readi16(b, p + 5) / 64
		local one = all[id]
		if one and one.kind ~= kind then
			away(one)
			one = nil :: any
		end
		if not one then
			one = { id = id, kind = kind, body = body(kind), x = x, z = z, toX = x, toZ = z, turn = 0, walk = id % 7, speed = 0, hp = 255, strike = false, hit = 0, fall = nil, seen = 0 } :: One
			all[id] = one
		end
		if one.fall == nil then
			one.toX, one.toZ, one.seen = x, z, stamp
			local hp, flags = buffer.readu8(b, p + 7), buffer.readu8(b, p + 8)
			if hp ~= one.hp then
				one.hp, one.hit = hp, clock
				one.body.bar.Enabled = hp < 255 and not one.kind.boss
				one.body.fill.Size = UDim2.fromScale(hp / 255, 1)
			end
			one.strike = bit32.band(flags, 1) == 1
		end
	end
	for _, one in pairs(all) do                                  -- whoever is not in the message is gone
		if one.fall == nil and (stamp - one.seen > 2 or count == 0) then
			Swarm.dead(one.id)
		end
	end
end

function Swarm.dead(id: number)
	local one = all[id]
	if one and not one.fall then
		one.fall = os.clock()
		one.body.bar.Enabled = false
		Swarm.sound("fall", one.body.groups[1].joint)
	end
end

function Swarm.head(one: One): Vector3
	return Vector3.new(one.x, World.floor(one.z) + one.kind.height * 0.8, one.z)
end

function Swarm.step(dt: number, clock: number, eye: Vector3)
	local silence = clock - heard > 1.5                           -- the last message was lost: nobody is there any more
	for _, one in pairs(all) do
		if silence and not one.fall then
			away(one)
			continue
		end
		local fall = one.fall and clock - one.fall
		if fall and fall > 2.2 then
			away(one)
			continue
		end
		if not fall then
			local dx, dz = one.toX - one.x, one.toZ - one.z
			local d = math.sqrt(dx * dx + dz * dz)
			local k = d > 14 and 1 or 1 - math.exp(-dt * 9)
			one.x += dx * k
			one.z += dz * k
			one.speed += (math.min(24, d * 9) - one.speed) * math.min(1, dt * 6)
			if d > 0.25 then
				local goal = math.atan2(-dx, -dz)
				local turn = (goal - one.turn + math.pi) % (2 * math.pi) - math.pi
				one.turn += turn * math.min(1, dt * 8)
			end
			one.walk += dt * (2 + one.speed * 0.55 / (one.kind.height / 5.4))
		end
		if (one.x - eye.X) ^ 2 + (one.z - eye.Z) ^ 2 > 62500 then
			continue
		end
		local ground = World.floor(one.z)
		local base = CFrame.new(one.x, ground + math.abs(math.sin(one.walk)) * 0.12, one.z) * CFrame.Angles(0, one.turn, 0)
		if fall then
			base = CFrame.new(one.x, ground + 0.4 - math.max(0, fall - 1.5) * one.kind.height * 0.4, one.z) * CFrame.Angles(0, one.turn, 0) * CFrame.Angles(math.rad(88) * math.min(1, fall * 2.6) ^ 2, 0, 0)
		elseif clock - one.hit < 0.12 then
			base *= CFrame.Angles(math.rad(7), 0, 0)
		end
		local swing = math.sin(one.walk) * math.min(1, one.speed / 5) * 0.65
		local blow = one.strike and math.sin(clock * 15) * 0.7 or 0
		for _, g in ipairs(one.body.groups) do
			local a = 0
			if g.name == "LegL" then
				a = swing
			elseif g.name == "LegR" then
				a = -swing
			elseif g.name == "ArmL" then
				a = 1.35 + math.sin(one.walk * 0.7) * 0.12 + blow
			elseif g.name == "ArmR" then
				a = 1.15 + math.cos(one.walk * 0.8) * 0.12 + blow
			end
			local cf = base * g.rest
			if a ~= 0 then
				cf *= CFrame.Angles(a, 0, 0)
			elseif g.name == "Head" then
				cf *= CFrame.Angles(0, 0, math.sin(one.walk * 0.5) * 0.14)
			end
			g.joint.CFrame = cf
		end
	end
end

function Swarm.start()
	home = Instance.new("Folder")
	home.Name = "Swarm"
	home.Parent = workspace
end

return Swarm
