-- Decor: how fences, floors and fountains of the pens look. A part is written as { shape, size, place, colour, material, transparency }.
--   Decor.tool(item)   a small model for the pictures in the window
--   Decor.create(o)    draws the chosen decorations of all pens (attributes DecorFence, DecorFloor, DecorFountain of the owners)
-- The map is not changed: the fence of the map gets other colours only on this client, everything else is added on top.
local Players = game:GetService("Players")

local Shop = script.Parent
local Config = require(Shop:WaitForChild("Config"))
local Fx = require(Shop:WaitForChild("Fx"))
local PetModel = require(Shop:WaitForChild("PetModel"))

local rgb, pi = Color3.fromRGB, math.pi
local SMOOTH, NEON, ICE, METAL, WOOD, BRICK = Enum.Material.SmoothPlastic, Enum.Material.Neon, Enum.Material.Glass, Enum.Material.Metal, Enum.Material.WoodPlanks, Enum.Material.Brick
local UP = CFrame.Angles(0, 0, pi / 2)          -- a cylinder that stands

-- colours of posts, rails and caps; top = what stands on every post
local FENCES = {
	["Белый забор"] = { post = rgb(244, 246, 252), rail = rgb(226, 232, 244), cap = rgb(120, 196, 255), material = SMOOTH, top = { "Ball", 1.7, rgb(255, 255, 255), SMOOTH } },
	["Кирпичный забор"] = { post = rgb(176, 78, 58), rail = rgb(204, 104, 78), cap = rgb(232, 222, 206), material = BRICK, top = { "Block", 1.3, rgb(232, 222, 206), SMOOTH } },
	["Ледяной забор"] = { post = rgb(150, 214, 255), rail = rgb(196, 236, 255), cap = rgb(255, 255, 255), material = ICE, top = { "Crystal", 1.5, rgb(120, 226, 255), NEON } },
	["Неоновый забор"] = { post = rgb(48, 34, 92), rail = rgb(255, 70, 210), cap = rgb(60, 240, 255), material = SMOOTH, rails = NEON, top = { "Ball", 1.6, rgb(60, 240, 255), NEON } },
	["Золотой забор"] = { post = rgb(255, 196, 40), rail = rgb(255, 222, 96), cap = rgb(200, 40, 70), material = METAL, top = { "Crystal", 1.6, rgb(255, 60, 100), NEON } },
}
-- two colours; kind: check = squares, planks = boards
local FLOORS = {
	["Тёплый песок"] = { rgb(244, 214, 144), rgb(236, 200, 124), SMOOTH, "check" },
	["Дощатый пол"] = { rgb(186, 124, 74), rgb(166, 106, 60), WOOD, "planks" },
	["Шахматный пол"] = { rgb(244, 244, 250), rgb(58, 62, 84), SMOOTH, "check" },
	["Звёздный пол"] = { rgb(34, 30, 84), rgb(58, 44, 128), SMOOTH, "stars" },
	["Золотой пол"] = { rgb(255, 206, 60), rgb(238, 172, 28), METAL, "check" },
}
-- stone, darker stone, water, material of the water, colours of the drops, what stands on the top
local FOUNTAINS = {
	["Каменный фонтан"] = { rgb(176, 184, 204), rgb(136, 144, 168), rgb(84, 186, 255), ICE, { rgb(150, 220, 255), rgb(255, 255, 255) }, { "Ball", 1.5, rgb(200, 208, 226), SMOOTH } },
	["Цветочный фонтан"] = { rgb(255, 236, 242), rgb(240, 170, 196), rgb(96, 206, 255), ICE, { rgb(255, 170, 210), rgb(255, 255, 255) }, { "Ball", 1.6, rgb(255, 110, 170), SMOOTH }, rgb(255, 110, 170) },
	["Ледяной фонтан"] = { rgb(206, 238, 255), rgb(140, 206, 250), rgb(60, 226, 255), NEON, { rgb(200, 244, 255), rgb(255, 255, 255) }, { "Crystal", 2.2, rgb(120, 230, 255), NEON } },
	["Лавовый фонтан"] = { rgb(74, 62, 72), rgb(48, 40, 50), rgb(255, 104, 24), NEON, { rgb(255, 190, 50), rgb(255, 90, 20) }, { "Crystal", 2, rgb(255, 160, 30), NEON } },
	["Золотой фонтан"] = { rgb(255, 210, 70), rgb(224, 158, 24), rgb(120, 236, 255), NEON, { rgb(255, 236, 130), rgb(255, 255, 255) }, { "Crystal", 2.4, rgb(255, 60, 110), NEON } },
}

local Decor = {}

local function ornament(top, at)
	local size = top[2]
	if top[1] == "Crystal" then
		return { "Block", Vector3.new(size * 0.75, size * 0.75, size * 0.75), CFrame.new(at) * CFrame.Angles(pi / 4, 0, 0.62), top[3], top[4] }
	end
	return { top[1], Vector3.new(size, size, size), CFrame.new(at), top[3], top[4] }
end

-- stands on y = 0; the last value is the height of the jet
local function fountain(f)
	local parts = {
		{ "Cylinder", Vector3.new(0.5, 8.8, 8.8), CFrame.new(0, 0.25, 0) * UP, f[2], SMOOTH },
		{ "Cylinder", Vector3.new(1.5, 8, 8), CFrame.new(0, 0.95, 0) * UP, f[1], SMOOTH },
		{ "Cylinder", Vector3.new(0.2, 7, 7), CFrame.new(0, 1.68, 0) * UP, f[3], f[4] },
		{ "Cylinder", Vector3.new(3.4, 1.6, 1.6), CFrame.new(0, 2.6, 0) * UP, f[2], SMOOTH },
		{ "Cylinder", Vector3.new(0.8, 4.4, 4.4), CFrame.new(0, 4.4, 0) * UP, f[1], SMOOTH },
		{ "Cylinder", Vector3.new(0.2, 3.7, 3.7), CFrame.new(0, 4.82, 0) * UP, f[3], f[4] },
		{ "Cylinder", Vector3.new(1.6, 1, 1), CFrame.new(0, 5.5, 0) * UP, f[2], SMOOTH },
		ornament(f[6], Vector3.new(0, 6.5 + f[6][2] * 0.3, 0)),
	}
	for i = 1, 8 do                                         -- stones or flowers on the edge
		local a = i / 8 * pi * 2
		local at = Vector3.new(math.cos(a) * 3.8, f[7] and 2 or 1.85, math.sin(a) * 3.8)
		table.insert(parts, f[7] and { "Ball", Vector3.new(1.1, 1.1, 1.1), CFrame.new(at), i % 2 == 0 and f[7] or rgb(255, 214, 80), SMOOTH }
			or { "Block", Vector3.new(1.2, 0.5, 1.2), CFrame.new(at) * CFrame.Angles(0, -a, 0), f[2], SMOOTH })
	end
	for i = 1, 4 do                                         -- water that falls from the upper bowl
		local a = i / 4 * pi * 2 + 0.4
		table.insert(parts, { "Block", Vector3.new(0.4, 3, 0.9), CFrame.new(math.cos(a) * 2.35, 3.1, math.sin(a) * 2.35) * CFrame.Angles(0, -a, 0), f[3], f[4], 0.35 })
	end
	return parts
end

local function part(row, base, parent, name)
	local p = Instance.new("Part")
	p.Name = name or "Decor"
	if row[1] == "Cylinder" then
		p.Shape = Enum.PartType.Cylinder
	elseif row[1] == "Ball" then
		p.Shape = Enum.PartType.Ball
	end
	p.Size, p.Color, p.Material, p.Transparency = row[2], row[4], row[5], row[6] or 0
	p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery, p.CastShadow = true, false, false, false, false
	p.CFrame = base * row[3]
	p.Parent = parent
	return p
end

-- the posts and rails of the usual fence
local WOODEN = { post = rgb(112, 62, 44), rail = rgb(138, 80, 56), cap = rgb(84, 168, 250), material = SMOOTH, top = { "Block", 1, rgb(248, 250, 255), SMOOTH } }
local GRASS = { rgb(116, 206, 84), rgb(104, 192, 76), SMOOTH, "check" }

function Decor.tool(item)
	local tool = Instance.new("Tool")
	tool.Name = item.name
	local handle = Instance.new("Part")
	handle.Name, handle.Transparency, handle.Size = "Handle", 1, Vector3.new(0.2, 0.2, 0.2)
	handle.Parent = tool
	local rows = {}
	if item.kind == "fence" then
		local f = FENCES[item.name] or WOODEN
		for _, x in ipairs({ -3, 3 }) do
			table.insert(rows, { "Block", Vector3.new(1.7, 5.4, 1.7), CFrame.new(x, 2.7, 0), f.post, f.material })
			table.insert(rows, { "Block", Vector3.new(2.2, 0.6, 2.2), CFrame.new(x, 5.6, 0), f.cap, SMOOTH })
			table.insert(rows, ornament(f.top, Vector3.new(x, 6.7, 0)))
		end
		for _, y in ipairs({ 2, 4.2 }) do
			table.insert(rows, { "Block", Vector3.new(7.6, 0.9, 0.7), CFrame.new(0, y, 0), f.rail, f.rails or f.material })
		end
	elseif item.kind == "floor" then
		local f = FLOORS[item.name] or GRASS
		table.insert(rows, { "Block", Vector3.new(8, 1.2, 8), CFrame.new(0, 0, 0), f[2]:Lerp(rgb(0, 0, 0), 0.3), SMOOTH })
		for x = 0, 3 do
			for z = 0, 3 do
				local second = f[4] == "planks" and x % 2 or (x + z) % 2
				table.insert(rows, { "Block", Vector3.new(2, 0.3, 2), CFrame.new(x * 2 - 3, 0.75, z * 2 - 3), second == 1 and f[2] or f[1], f[3] })
			end
		end
		if f[4] == "stars" then
			for i = 1, 5 do
				table.insert(rows, { "Ball", Vector3.new(0.7, 0.3, 0.7), CFrame.new(math.cos(i * 2.4) * i * 0.62, 1, math.sin(i * 2.4) * i * 0.62), rgb(255, 236, 140), NEON })
			end
		end
	elseif FOUNTAINS[item.name] then
		rows = fountain(FOUNTAINS[item.name])
	else                                                    -- no fountain: an empty place with flowers
		rows = {
			{ "Cylinder", Vector3.new(0.6, 8, 8), CFrame.new(0, 0, 0) * UP, GRASS[2], SMOOTH }, { "Ball", Vector3.new(1.2, 1.2, 1.2), CFrame.new(1, 1, 1), rgb(255, 110, 170), SMOOTH },
			{ "Ball", Vector3.new(1, 1, 1), CFrame.new(-1.6, 0.9, 0.4), rgb(255, 214, 80), SMOOTH }, { "Ball", Vector3.new(0.9, 0.9, 0.9), CFrame.new(0.2, 0.8, -1.8), rgb(255, 255, 255), SMOOTH },
		}
	end
	for _, row in ipairs(rows) do
		part(row, CFrame.new(), tool, "Part")
	end
	tool.Grip = PetModel.GRIP
	return tool
end

-- o: pens = the folder of the map, models = folder for everything drawn
function Decor.create(o)
	local self = {}
	local pens = {}              -- number -> { fence, floor, fountain = names, folders = { kind = Folder }, old = { part = { colour, material } } }

	local function clear(pen, kind)
		if pen.folders[kind] then
			pen.folders[kind]:Destroy()
			pen.folders[kind] = nil
		end
		if kind == "fence" then
			for p, was in pairs(pen.old) do
				p.Color, p.Material = was[1], was[2]
			end
			pen.old = {}
		end
		if kind == "fountain" then
			pen.jet = nil
		end
	end

	local draw = {}
	function draw.fence(pen, name, folder)
		local f = FENCES[name]
		if not f then
			return
		end
		for _, p in ipairs(pen.model:GetChildren()) do
			local color = p.Name == "Post" and f.post or p.Name == "Rail" and f.rail or p.Name == "PostCap" and f.cap
			if color and p:IsA("BasePart") then
				pen.old[p] = { p.Color, p.Material }
				p.Color = color
				p.Material = p.Name == "Rail" and f.rails or p.Name ~= "PostCap" and f.material or SMOOTH
				if p.Name == "PostCap" then
					part(ornament(f.top, Vector3.new(0, 1.4, 0)), CFrame.new(p.Position), folder, "Top")
				end
			end
		end
	end

	function draw.floor(pen, name, folder)
		local f = FLOORS[name]
		if not f then
			return
		end
		local size = Vector3.new(pen.area.Size.X + 9, 0, pen.area.Size.Z + 9)
		local base = CFrame.new(pen.area.Position.X, pen.area.Position.Y - pen.area.Size.Y / 2, pen.area.Position.Z)
		part({ "Block", Vector3.new(size.X, 0.1, size.Z), CFrame.new(0, 0.03, 0), f[1], f[3] }, base, folder, "Floor")
		local planks = f[4] == "planks"
		local nx, nz = planks and 1 or 8, planks and 9 or 4
		for x = 1, nx do
			for z = 1, nz do
				if (planks and z or x + z) % 2 == 0 then
					part({ "Block", Vector3.new(size.X / nx, 0.1, size.Z / nz), CFrame.new((x - 0.5) / nx * size.X - size.X / 2, 0.06, (z - 0.5) / nz * size.Z - size.Z / 2), f[2], f[3] }, base, folder, "Tile")
				end
			end
		end
		if f[4] == "stars" then
			for i = 1, 26 do
				local x, z = (i * 0.618 % 1 - 0.5) * (size.X - 4), (i * 0.381 % 1 * 0.5 + i * 7 % 13 / 26 - 0.5) * (size.Z - 4)
				local s = 0.5 + i % 3 * 0.35
				part({ "Block", Vector3.new(s, 0.1, s), CFrame.new(x, 0.1, z) * CFrame.Angles(0, i, 0), i % 4 == 0 and rgb(140, 220, 255) or rgb(255, 236, 140), NEON }, base, folder, "Star")
			end
		end
	end

	-- outside of the pen, beside its entrance: nobody has to walk through the pets to see it
	function draw.fountain(pen, name, folder)
		local f = FOUNTAINS[name]
		if not f then
			return
		end
		local side = pen.area.Position.X > 0 and 1 or -1
		local at = Vector3.new(pen.area.Position.X - side * (pen.area.Size.X / 2 + 13.5), pen.area.Position.Y - pen.area.Size.Y / 2 - 0.1, pen.area.Position.Z + 19)
		for i, row in ipairs(fountain(f)) do
			part(row, CFrame.new(at), folder).CanCollide = i <= 2
		end
		pen.jet = { at = at + Vector3.new(0, 7, 0), colors = f[5], next = 0 }
	end

	local function penOf(number)
		local pen = pens[number]
		if not pen then
			local model = o.pens:FindFirstChild("Pen" .. number)
			local area = model and model:FindFirstChild("Area")
			if not area then
				return nil
			end
			pen = { model = model, area = area, folders = {}, old = {} }
			pens[number] = pen
		end
		return pen
	end

	local checkAt = 0
	function self.step(eye, now)
		if now >= checkAt then
			checkAt = now + 0.4
			local owners = {}
			for _, player in ipairs(Players:GetPlayers()) do
				owners[player:GetAttribute("Pen") or 0] = player
			end
			for number = 1, 6 do
				local pen = penOf(number)
				for _, kind in ipairs(pen and Config.DecorKinds or {}) do
					local name = owners[number] and owners[number]:GetAttribute(Config.DecorAttribute[kind])
					if name ~= pen[kind] then
						pen[kind] = name
						clear(pen, kind)
						if name then
							local folder = Instance.new("Folder")
							folder.Name = "Pen" .. number .. kind
							draw[kind](pen, name, folder)
							folder.Parent = o.models
							pen.folders[kind] = folder
						end
					end
				end
			end
		end
		for _, pen in pairs(pens) do                          -- drops of the fountains that are near
			local jet = pen.jet
			if jet and now >= jet.next and (jet.at - eye).Magnitude < 90 then
				jet.next = now + 0.12
				local a = math.random() * pi * 2
				Fx.bit(jet.at, { color = jet.colors[math.random(1, #jet.colors)], size = 0.4, life = 1, fall = 22, way = Vector3.new(math.cos(a) * 3.2, 7 + math.random() * 2, math.sin(a) * 3.2) })
			end
		end
	end
	return self
end

return Decor
