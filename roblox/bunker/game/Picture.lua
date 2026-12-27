--!strict
-- Small three-dimensional pictures in the windows: the modes, things, the trader. ReplicatedStorage.Bunker.Picture
local folder = script.Parent
local Kit = require(folder:WaitForChild("Kit")) :: any
local art = folder:WaitForChild("Art")

local Picture = {}

local function frame(x: number, y: number, w: number, h: number, parent: Instance, back: Color3?): (ViewportFrame, Camera)
	local view = Kit.make("ViewportFrame", {
		Name = "Picture", Position = UDim2.fromOffset(x, y), Size = UDim2.fromOffset(w, h), BackgroundColor3 = back or Kit.Ink, BackgroundTransparency = back and 0 or 1,
		Ambient = Color3.fromRGB(150, 150, 156), LightColor = Color3.fromRGB(255, 244, 226), LightDirection = Vector3.new(-0.5, -1, -0.7),
	}, parent)
	local camera = Kit.make("Camera", { FieldOfView = 40 }, view)
	view.CurrentCamera = camera
	return view, camera
end

local function put(source: Instance?, at: CFrame, view: Instance, tint: ((Color3) -> Color3)?)
	if not source then
		return
	end
	local copy = source:Clone()
	for _, part in ipairs(copy:GetDescendants()) do
		if part:IsA("BasePart") and part.Transparency < 1 then
			part.CFrame = at * part.CFrame
			if tint then
				part.Color = tint(part.Color)
			end
			part:ClearAllChildren()
			part.Parent = view
		end
	end
	copy:Destroy()
end

local function block(view: Instance, size: Vector3, at: CFrame, color: Color3, neon: boolean?, material: Enum.Material?)
	return Kit.make("Part", { Size = size, CFrame = at, Color = color, Anchored = true, Material = neon and Enum.Material.Neon or material or Enum.Material.SmoothPlastic }, view)
end

local function rgb(r: number, g: number, b: number): Color3
	return Color3.fromRGB(r, g, b)
end

-- one thing or weapon
function Picture.item(id: string, x: number, y: number, w: number, h: number, parent: Instance): ViewportFrame
	local view, camera = frame(x, y, w, h, parent)
	local gun = art:WaitForChild("Weapons"):FindFirstChild(id)
	local source = gun or art:WaitForChild("Items"):FindFirstChild(id)
	put(source, CFrame.new(), view)
	local low, high = Vector3.new(1e3, 1e3, 1e3), Vector3.new(-1e3, -1e3, -1e3)
	for _, part in ipairs(view:GetChildren()) do
		if part:IsA("BasePart") then
			local c, s = part.CFrame, part.Size / 2
			local r, u, l = c.RightVector, c.UpVector, c.LookVector
			local half = Vector3.new(math.abs(r.X) * s.X + math.abs(u.X) * s.Y + math.abs(l.X) * s.Z, math.abs(r.Y) * s.X + math.abs(u.Y) * s.Y + math.abs(l.Y) * s.Z,
				math.abs(r.Z) * s.X + math.abs(u.Z) * s.Y + math.abs(l.Z) * s.Z)
			local a, b = c.Position - half, c.Position + half
			low = Vector3.new(math.min(low.X, a.X), math.min(low.Y, a.Y), math.min(low.Z, a.Z))
			high = Vector3.new(math.max(high.X, b.X), math.max(high.Y, b.Y), math.max(high.Z, b.Z))
		end
	end
	local middle, size = (low + high) / 2, (high - low).Magnitude
	local way = gun and Vector3.new(0.95, 0.22, 0.2) or Vector3.new(0.55, 0.42, 0.9)
	camera.CFrame = CFrame.lookAt(middle + way.Unit * size * 1.42, middle)
	return view
end

function Picture.figure(name: string, x: number, y: number, w: number, h: number, parent: Instance, back: Color3?): ViewportFrame
	local view, camera = frame(x, y, w, h, parent, back)
	put(art:WaitForChild("Figures"):FindFirstChild(name), CFrame.new(), view)
	camera.CFrame = CFrame.lookAt(Vector3.new(-1.6, 5.2, -9.4), Vector3.new(0, 3.3, 0))
	return view
end

local function zombie(view: Instance, kind: string, x: number, z: number, turn: number, tint: ((Color3) -> Color3)?)
	local source = art:WaitForChild("Zombies"):FindFirstChild(kind)
	if not source then
		return
	end
	for _, group in ipairs(source:GetChildren()) do                 -- the arms reach forward
		local joint = group:FindFirstChild("Joint") :: BasePart?
		local at = CFrame.new(x, 0, z) * CFrame.Angles(0, math.rad(turn), 0)
		if joint and string.sub(group.Name, 1, 3) == "Arm" then
			local c = joint.CFrame
			at = at * c * CFrame.Angles(math.rad(group.Name == "ArmL" and 82 or 64), 0, 0) * c:Inverse()
		end
		put(group, at, view, tint)
	end
end

-- the picture of a mode
function Picture.make(id: string, x: number, y: number, w: number, h: number, parent: Instance)
	if id == "story" then
		local view, camera = frame(x, y, w, h, parent, rgb(66, 82, 98))
		view.Ambient, view.LightDirection = rgb(120, 128, 142), Vector3.new(0.6, -0.8, -0.8)
		block(view, Vector3.new(160, 1, 90), CFrame.new(0, -0.5, 0), rgb(74, 80, 62))
		block(view, Vector3.new(16, 0.1, 60), CFrame.new(0, 0.06, 10), rgb(62, 64, 68))
		-- the hill with the gate
		for i, r in ipairs({ { -30, 22, 24, 8 }, { -17, 28, 16, -6 }, { 17, 27, 17, 7 }, { 31, 20, 24, -9 }, { 0, 34, 24, 3 } }) do
			block(view, Vector3.new(r[3], r[2], 14), CFrame.new(r[1], r[2] / 2 - 2, -17) * CFrame.Angles(0, 0, math.rad(r[4])), i % 2 == 0 and rgb(92, 90, 84) or rgb(106, 102, 94))
		end
		block(view, Vector3.new(24, 17, 6), CFrame.new(0, 8.5, -9), rgb(124, 126, 118))
		block(view, Vector3.new(14, 11, 0.6), CFrame.new(0, 5.5, -5.8), rgb(24, 26, 28))
		block(view, Vector3.new(5.2, 11, 0.8), CFrame.new(-4.4, 5.5, -5.5), rgb(96, 106, 100))
		block(view, Vector3.new(5.2, 11, 0.8), CFrame.new(5.6, 5.5, -5.5), rgb(96, 106, 100))
		block(view, Vector3.new(4.6, 9.6, 0.2), CFrame.new(0.6, 5, -5.4), rgb(255, 190, 96), true)
		for i = 0, 6 do
			block(view, Vector3.new(2.4, 1.4, 0.4), CFrame.new(-9.6 + i * 3.2, 12.4, -5.8), i % 2 == 0 and rgb(240, 184, 40) or rgb(20, 22, 24))
		end
		-- the big number
		local bars = { { { 0, 4, 3, 1 }, { 0, 2, 3, 1 }, { 0, 0, 3, 1 }, { 1.4, 2, 1, 5 } }, { { 0, 4, 3, 1 }, { 0, 2, 3, 1 }, { 0, 0, 3, 1 }, { -1, 2, 1, 5 }, { 1, 1, 1, 3 } }, { { 0, 4, 3, 1 }, { 0, 2, 3, 1 }, { 0, 0, 3, 1 }, { -1, 3, 1, 3 }, { 1, 1, 1, 3 } } }
		for i, digit in ipairs(bars) do
			for _, b in ipairs(digit) do
				block(view, Vector3.new(b[3], b[4], 0.8), CFrame.new((i - 2) * 4.4 + b[1], 15 + b[2], -5.4), rgb(255, 74, 52), true)
			end
		end
		put(art:WaitForChild("Figures"):FindFirstChild("survivor"), CFrame.new(-2.6, 0, 8) * CFrame.Angles(0, math.rad(196), 0), view)
		zombie(view, "walker", 9, 1, 130) zombie(view, "strong", 13, -2, 120) zombie(view, "walker2", -12, 0, -130)
		camera.FieldOfView = 52
		camera.CFrame = CFrame.lookAt(Vector3.new(-4, 6.4, 24), Vector3.new(0, 6.6, -4))
	else
		local view, camera = frame(x, y, w, h, parent, rgb(54, 14, 18))
		view.Ambient, view.LightColor, view.LightDirection = rgb(168, 120, 122), rgb(255, 150, 120), Vector3.new(0.5, -0.6, -0.7)
		block(view, Vector3.new(200, 1, 120), CFrame.new(0, -0.5, 0), rgb(52, 32, 32))
		Kit.make("Part", { Shape = Enum.PartType.Ball, Size = Vector3.new(26, 26, 26), CFrame = CFrame.new(9, 23, -60), Color = rgb(255, 86, 58), Material = Enum.Material.Neon, Anchored = true }, view)
		for i = 0, 8 do
			local t = 12 + (i * 37 % 13)
			block(view, Vector3.new(8, t, 6), CFrame.new(-42 + i * 10.5, t / 2, -44), rgb(30, 14, 18))
		end
		local kinds = { "walker", "mutant", "nightmare", "armored", "walker2", "strong", "toxic", "runner", "golem", "walker", "strong", "mutant" }
		for i, kind in ipairs(kinds) do
			local row = (i - 1) // 5
			zombie(view, kind, ((i - 1) % 5 - 2) * 5.4 + row * 2 % 5, 4 - row * 7 - (i % 2) * 1.6, 180 + (i * 29 % 30) - 15)
		end
		camera.FieldOfView = 46
		camera.CFrame = CFrame.lookAt(Vector3.new(0, 6.2, 21), Vector3.new(0, 4.9, -6))
	end
end

return Picture
