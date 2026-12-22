-- Fx: small flying blocks for all effects of the game: puffs of dust, sparks, rings, confetti.
-- Parts are made once and used again; one loop moves them all. Everything is local to this player.
local UserInputService = game:GetService("UserInputService")

local Fx = {}

local FAR = CFrame.new(0, -500, 0)       -- free parts wait here
local WHITE = Color3.new(1, 1, 1)
Fx.PARTY = {
	Color3.fromRGB(255, 92, 110), Color3.fromRGB(255, 206, 64), Color3.fromRGB(92, 220, 120), Color3.fromRGB(84, 190, 255), Color3.fromRGB(196, 120, 255),
	Color3.fromRGB(255, 255, 255),
}
Fx.DUST = { Color3.fromRGB(255, 255, 255), Color3.fromRGB(238, 238, 246), Color3.fromRGB(222, 224, 238) }

local folder = nil
local limit = 150
local made = 0
local free, live = {}, {}

function Fx.start(parent)
	folder = Instance.new("Folder")
	folder.Name = "Effects"
	folder.Parent = parent
	limit = UserInputService.TouchEnabled and 80 or 150
end

local function take()
	local part = table.remove(free)
	if not part and made < limit then
		made = made + 1
		part = Instance.new("Part")
		part.Name = "Bit"
		part.Anchored, part.CanCollide, part.CanTouch, part.CanQuery, part.CastShadow = true, false, false, false, false
		part.Parent = folder
	end
	return part
end

-- one block. o: color, neon, size, grow (size at the end, part of size), way (speed), fall (gravity), life, drag, wait
function Fx.bit(position, o)
	local part = folder and take()
	if not part then
		return                                       -- too many already: nobody will miss one more
	end
	part.CFrame, part.Size = FAR, Vector3.new(0.05, 0.05, 0.05)       -- a late one waits outside of the map
	part.Color = o.color or WHITE
	part.Material = o.neon and Enum.Material.Neon or Enum.Material.SmoothPlastic
	table.insert(live, {
		part = part, at = position, way = o.way or Vector3.zero, fall = o.fall or 0, drag = o.drag or 0, life = o.life or 0.6, age = -(o.wait or 0),
		size = o.size or 0.5, grow = o.grow or 0, flat = o.flat, turn = math.random() * 6, spin = (math.random() - 0.5) * (o.spin or 10),
	})
end

local function pick(colors, i)
	return typeof(colors) == "Color3" and colors or colors[(i - 1) % #colors + 1]
end

-- a soft cloud of dust on the ground
function Fx.puff(position, size, colors)
	for i = 1, 9 do
		local a = i / 9 * math.pi * 2 + math.random() * 0.4
		local out = Vector3.new(math.cos(a), 0, math.sin(a))
		Fx.bit(position + out * size * 0.35 + Vector3.new(0, size * 0.15, 0), {
			color = pick(colors or Fx.DUST, i), size = size * (0.32 + math.random() * 0.16), way = out * size * 2.6 + Vector3.new(0, size * (0.6 + math.random()), 0),
			drag = 4, life = 0.5 + math.random() * 0.2, spin = 5,
		})
	end
end

-- shining sparks to all sides
function Fx.burst(position, colors, count, speed)
	for i = 1, count do
		local a, up = math.random() * math.pi * 2, math.random() * 1.1 - 0.15
		Fx.bit(position, {
			color = pick(colors, i), neon = true, size = 0.3 + math.random() * 0.3, way = Vector3.new(math.cos(a), up, math.sin(a)) * speed * (0.6 + math.random() * 0.6),
			fall = 16, drag = 1.6, life = 0.5 + math.random() * 0.35,
		})
	end
end

-- a circle that runs over the ground
function Fx.ring(position, colors, radius, count)
	for i = 1, count do
		local a = i / count * math.pi * 2
		local out = Vector3.new(math.cos(a), 0, math.sin(a))
		Fx.bit(position + out * 0.5, { color = pick(colors, i), neon = true, size = 0.42, way = out * radius * 4, drag = 4, life = 0.5, spin = 0 })
	end
end

-- paper pieces that fly up and slowly come down
function Fx.confetti(position, count, width)
	for i = 1, count do
		local a = math.random() * math.pi * 2
		Fx.bit(position + Vector3.new((math.random() - 0.5) * width, 0, (math.random() - 0.5) * width * 0.4), {
			color = pick(Fx.PARTY, i), flat = true, size = 0.55 + math.random() * 0.35, grow = 0.7, way = Vector3.new(math.cos(a) * 7, 20 + math.random() * 16, math.sin(a) * 7),
			fall = 22, drag = 1.3, life = 1.8 + math.random() * 0.9, spin = 16, wait = math.random() * 0.25,
		})
	end
end

function Fx.step(dt)
	for i = #live, 1, -1 do
		local b = live[i]
		b.age = b.age + dt
		local k = b.age / b.life
		if k >= 1 then
			b.part.CFrame = FAR
			table.insert(free, b.part)
			live[i] = live[#live]
			live[#live] = nil
		elseif k >= 0 then
			b.way = b.way * math.max(0, 1 - b.drag * dt) - Vector3.new(0, b.fall * dt, 0)
			b.at = b.at + b.way * dt
			-- appears fast, then slowly becomes small
			local size = math.max(0.05, b.size * math.min(1, 0.5 + k * 6) * (1 - (1 - b.grow) * k * k))
			b.part.Size = b.flat and Vector3.new(size, 0.06, size * 0.6) or Vector3.new(size, size, size)
			local turn = b.turn + b.spin * b.age
			b.part.CFrame = CFrame.new(b.at) * CFrame.Angles(turn, turn * 0.7, b.flat and turn * 0.4 or 0)
		end
	end
end

function Fx.count()
	return #live
end

return Fx
