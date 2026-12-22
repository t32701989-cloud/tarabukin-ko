-- Rope: everything that is seen when a rope is thrown from the edge of the spawn into a world.
--   * while the arrow of the scale runs, a loop of the rope turns over the head (lasso)
--   * the bait flies in a high arc, the rope uncoils behind it, with sparks and a shining trail; a splash where it lands
--   * the camera of the thrower flies after the bait, watches the glade, goes along with the pet on the rope, comes home
--     together with the caught pet and is given back to the player
-- Only pictures: where the bait falls and who bites is decided by GameServer; one part "Line" in CanyonPlay.Lines is one rope.
local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shop = script.Parent
local Config = require(Shop:WaitForChild("Config"))
local Fx = require(Shop:WaitForChild("Fx"))
local PetMoves = require(Shop:WaitForChild("PetMoves"))
local PullUp = require(Shop:WaitForChild("PullUp"))
local MapConfig = require(ReplicatedStorage:WaitForChild("MapConfig"))
local Items = Shop:WaitForChild("Items")

local OWN, OTHER = 26, 12            -- parts of one rope: of this player and of others
local BAIT = 2.3                     -- the bait on the rope is so many times bigger than in the hand
local OUT = 0.5                      -- seconds in which an empty rope comes back
local LOOP = 12                      -- parts of the loop over the head
local WHITE, GOLD = Color3.new(1, 1, 1), Color3.fromRGB(255, 226, 110)
local pi, sin, cos = math.pi, math.sin, math.cos

local Rope = {}

local function smooth(k)
	k = math.clamp(k, 0, 1)
	return k * k * (3 - 2 * k)
end

-- a point of the arc between two places, k = 0..1
function Rope.arc(from, to, k, height)
	return from:Lerp(to, k) + Vector3.new(0, 4 * height * k * (1 - k), 0)
end

-- the farther the throw, the higher it flies
function Rope.height(from, to)
	return math.clamp((to - from).Magnitude * 0.13, 16, 120)
end

-- seconds in which a caught pet flies home
function Rope.homeTime(from, to)
	return 1.25 + math.min(1.5, (to - from).Magnitude / 1500)
end

function Rope.hand(character)
	local hand = character and (character:FindFirstChild("RightHand") or character:FindFirstChild("Right Arm") or character:FindFirstChild("HumanoidRootPart"))
	return hand and hand.Position
end

function Rope.chest(owner)
	local root = owner and owner.Character and owner.Character:FindFirstChild("HumanoidRootPart")
	return root and root.Position + Vector3.new(0, 1, 0)
end

local function rarityColors(pet)
	return { Config.Rarity[pet.rarity].color, WHITE, Config.Rarity[pet.rarity].color }
end

-- o: models = folder for everything drawn, lines = CanyonPlay.Lines, view(part) = the drawn pet of a part of the server
function Rope.create(o)
	local player = Players.LocalPlayer
	local self = {}
	local views = {}                 -- Line -> view
	local leaving = {}               -- ropes that come back
	local flying = {}                -- caught pets on the way home
	local calm = UserInputService.TouchEnabled and 0.05 or 0.025      -- seconds between sparks

	local function solid(name, size, color, parent)
		local part = Instance.new("Part")
		part.Name, part.Size, part.Color = name, size, color
		part.Anchored, part.CanCollide, part.CanTouch, part.CanQuery, part.CastShadow = true, false, false, false, false
		part.Material = Enum.Material.SmoothPlastic
		part.Parent = parent
		return part
	end

	local function colorsOf(name)
		local tool = Items:FindFirstChild(name or "")
		local color = tool and tool:FindFirstChild("GuiColor") and tool.GuiColor.Value or Color3.fromRGB(214, 170, 110)
		return color, color:Lerp(Color3.new(0, 0, 0), 0.24)
	end

	local function baitModel(name, parent)
		local tool = Items:FindFirstChild(name or "")
		local handle = tool and tool:FindFirstChild("Handle")
		local parts = {}
		for _, child in ipairs(handle and tool:GetChildren() or {}) do
			if child:IsA("BasePart") and child ~= handle then
				local copy = child:Clone()
				copy:ClearAllChildren()
				copy.Anchored = true
				copy.Size = child.Size * BAIT
				copy.Parent = parent
				local offset = handle.CFrame:ToObjectSpace(child.CFrame)
				table.insert(parts, { part = copy, offset = offset.Rotation + offset.Position * BAIT })
			end
		end
		return parts
	end

	local function placeBait(bait, cf)
		for _, b in ipairs(bait) do
			b.part.CFrame = cf * b.offset
		end
	end

	local function stretch(piece, from, to, thick)
		local length = (to - from).Magnitude
		if length > 0.01 then
			piece.Size = Vector3.new(thick, thick, length + thick * 0.4)
			piece.CFrame = CFrame.lookAt((from + to) / 2, to)
		end
	end

	-- two points on a flying part and a shining band between them
	local function comet(parent, color)
		local carrier = solid("Comet", Vector3.new(0.2, 0.2, 0.2), color, parent)
		carrier.Transparency = 1
		local ends = {}
		for i, y in ipairs({ 0.9, -0.9 }) do
			ends[i] = Instance.new("Attachment")
			ends[i].Name, ends[i].Position = "End" .. i, Vector3.new(0, y, 0)
			ends[i].Parent = carrier
		end
		local trail = Instance.new("Trail")
		trail.Attachment0, trail.Attachment1 = ends[1], ends[2]
		trail.Color = ColorSequence.new(WHITE, color)
		trail.Transparency = NumberSequence.new(0.25, 1)
		trail.LightEmission, trail.LightInfluence, trail.Lifetime, trail.FaceCamera = 0.8, 0, 0.45, true
		trail.Parent = carrier
		local light = Instance.new("PointLight")
		light.Color, light.Range, light.Brightness = color, 16, 2
		light.Parent = carrier
		return { part = carrier, trail = trail, light = light }
	end

	-- ---------------------------------------------------------------- the camera of the thrower

	local cam = nil                  -- { camera, view = old field of view, mode, from, since, kick }
	local function rootOf()
		local character = player.Character
		return character and character:FindFirstChild("HumanoidRootPart")
	end
	local function home(root)
		return CFrame.lookAt(root.Position + Vector3.new(0, 7, -14), root.Position + Vector3.new(0, 2.5, 16))
	end

	-- goal: where the camera wants to be, time: how long it goes there when the mode has just changed
	local function aimCamera(mode, goal, view, time, now)
		if not cam then
			local camera = Workspace.CurrentCamera
			if not camera then
				return
			end
			cam = { camera = camera, view = camera.FieldOfView, kick = 0, cf = camera.CFrame, fov = camera.FieldOfView }
			camera.CameraType = Enum.CameraType.Scriptable
		end
		if cam.mode ~= mode then
			cam.mode, cam.from, cam.fovFrom, cam.since = mode, cam.cf, cam.fov, now
		end
		local k = smooth((now - cam.since) / time)
		cam.cf = k < 1 and cam.from:Lerp(goal, k) or goal
		cam.fov = cam.fovFrom + (view - cam.fovFrom) * k
	end

	local function release()
		cam.camera.CameraType = Enum.CameraType.Custom
		cam.camera.FieldOfView = cam.view
		cam = nil
	end

	local function shake(power)
		if cam then
			cam.kick = math.max(cam.kick, power)
		end
	end

	function self.watching()
		return cam ~= nil
	end

	-- the middle of the glade where the bait lies: the arch of the glade must not stand before the camera
	local function gladeView(at, line)
		local z = at.Z - 21
		local worlds = line:GetAttribute("World") and Config.Glades.centers[line:GetAttribute("Glade") or 1]
		if worlds then
			z = math.max(z, (line:GetAttribute("World") - 1) * MapConfig.WORLD_LEN + worlds - 21.5)
		end
		return CFrame.lookAt(Vector3.new(at.X * 0.7 + 5, at.Y + 12.5, z), at + Vector3.new(0, 0.5, 5))
	end

	local function stepCamera(now, dt)
		local root = rootOf()
		local pet, line = nil, nil
		for _, f in ipairs(flying) do
			pet = f.owner == player and f or pet
		end
		for _, view in pairs(views) do
			line = view.own and view or line
		end
		if not root then
			if cam then
				release()
			end
			return
		end
		if pet then                                               -- together with the caught pet
			local p, k = pet.view.position, pet.age / pet.time
			local goal = CFrame.lookAt(p + Vector3.new(7, 7, 17), p + Vector3.new(0, 0, -16))
			aimCamera("home", goal:Lerp(home(root), smooth((k - 0.72) / 0.28)), cam and cam.view + 8 or 78, 0.4, now)
		elseif line and line.petView and line.petView.position then
			local p = line.petView.position
			line.side = line.side or (p.X > 0 and -1 or 1)
			-- not wider and not higher than the opening of the arch, because the pet is pulled through it
			local x = math.clamp(p.X + line.side * 14, -9.5, 9.5)
			aimCamera("reel", CFrame.lookAt(Vector3.new(x, p.Y + 9.8, p.Z - 14), p + Vector3.new(0, 2.4, 0)), cam and cam.view - 4 or 66, 0.7, now)
			if line.part:GetAttribute("Jerk") then
				shake(0.22)
			end
		elseif line then
			local k = math.clamp((now - line.born) / line.flight, 0, 1)
			local rest = gladeView(line.to, line.part)
			if k < 1 then
				local at, next = line.tip, Rope.arc(line.from, line.to, math.min(1, line.k + 0.02), line.height)
				local way = next - at
				way = way.Magnitude > 0.01 and way.Unit or Vector3.new(0, 0, 1)
				local goal = CFrame.lookAt(at - way * 15 + Vector3.new(2, 5, 0), at + way * 12)
				aimCamera("flight", goal:Lerp(rest, smooth((k - 0.8) / 0.2)), (cam and cam.view or 70) + 16 * sin(k * pi), math.min(0.5, line.flight * 0.35), now)
			else
				aimCamera("watch", rest, cam and cam.view or 70, 0.01, now)
			end
		elseif cam then
			aimCamera("back", home(root), cam.view, 0.45, now)
			if now - cam.since >= 0.45 then
				cam.camera.CFrame = cam.cf
				release()
			end
		end
		if cam then
			cam.kick = math.max(0, cam.kick - dt * 1.6)
			local j = cam.kick * 0.9
			cam.camera.CFrame = cam.cf * CFrame.new(sin(now * 61) * j, cos(now * 53) * j, 0)
			cam.camera.FieldOfView = cam.fov
		end
	end

	-- ---------------------------------------------------------------- ropes

	local function newView(part, owner, from)
		local own = owner == player
		local model = Instance.new("Model")
		model.Name = "Rope"
		model.Parent = o.models
		local color, dark = colorsOf(part:GetAttribute("Rope"))
		local view = {
			part = part, owner = owner, own = own, model = model, color = color, colors = {}, links = {}, heat = 0, born = os.clock(), k = 0, from = from,
			flight = part:GetAttribute("Flight") or 1, to = part.Position + Vector3.new(0, 1.1, 0), bait = baitModel(part:GetAttribute("Bait"), model), tip = from, spark = 0,
		}
		view.height = Rope.height(from, view.to)
		for i = 1, own and OWN or OTHER do
			view.colors[i] = i % 2 == 0 and color or dark
			view.links[i] = solid("Link", Vector3.new(0.3, 0.3, 1), view.colors[i], model)
		end
		view.comet = comet(model, color)
		return view
	end

	-- the rope from the hand to its end. height: of the arc, wave: how much it uncoils, sag: how it hangs near the end
	local function drawRope(view, from, tip, height, wave, sag, now)
		local n = #view.links
		local last = from
		local far = (tip - from).Magnitude
		local upTo = math.max(view.k, 0.001)
		for i, piece in ipairs(view.links) do
			local s = 1 - (1 - i / n) ^ 2.6                         -- most parts are near the bait, where the camera is
			local point
			if height > 0.01 and view.k < 1 then
				point = Rope.arc(view.from, view.to, upTo * s, height)  -- exactly the way that the bait has flown
				point = point + (from - view.from) * (1 - s)
			else
				point = Rope.arc(from, tip, s, height)
			end
			if i < n then
				local turn = i * 1.25 - now * 21
				local size = wave * sin(math.min(1, (n - i) / 5) * pi / 2) * math.min(1, i / 4)
				point = point + Vector3.new(cos(turn), sin(turn), 0) * size
				local near = (1 - s) * far                              -- studs before the end
				if sag > 0 and near < 46 then
					point = point - Vector3.new(0, sin(near / 46 * pi) * sag, 0)
				end
			else
				point = tip
			end
			stretch(piece, last, point, view.own and 0.32 or 0.26)
			last = point
		end
	end

	local function dropBait(view)
		for _, b in ipairs(view.bait) do
			b.part:Destroy()
		end
		view.bait = {}
	end

	local function splash(view)
		local at = view.part.Position
		Fx.ring(at + Vector3.new(0, 0.4, 0), { GOLD, WHITE }, 5, 18)
		Fx.ring(at + Vector3.new(0, 1.2, 0), { view.color, WHITE }, 2.6, 10)
		Fx.puff(at, 3)
		Fx.burst(at + Vector3.new(0, 1, 0), { view.color, WHITE, GOLD }, view.own and 18 or 8, 17)
		view.comet.trail.Enabled = false
		if view.own then
			shake(0.75)
		end
	end

	local function stepView(view, from, now, dt)
		local part = view.part
		local age = now - view.born
		local link = part:FindFirstChild("PetPart")
		view.petView = link and link.Value and o.view(link.Value) or view.petView
		if view.petView then                                      -- a tight rope to the mouth of the pet
			local pet = view.petView
			pet.owner = view.owner
			dropBait(view)
			view.k = 1
			view.tip = pet.at and pet.at * Vector3.new(0, 1.7, -1.6) or pet.position
			local tension, high = part:GetAttribute("Tension") or 0.5, part:GetAttribute("High") or 1
			local heat = math.clamp((tension - high) * 6, 0, 1)      -- a loose rope hangs, a tight one gets red
			if view.heat ~= heat then
				view.heat = heat
				for i, piece in ipairs(view.links) do
					piece.Color = view.colors[i]:Lerp(Color3.fromRGB(255, 40, 30), heat)
				end
			end
			drawRope(view, from, view.tip, 0, 0.05 + heat * 0.22, 0.1 + 4 * math.max(0, 0.7 - tension), now)
			if part:GetAttribute("Jerk") and now > view.spark then
				view.spark = now + 0.12
				Fx.puff(pet.position, 1.7)
			end
			return
		end
		local t = math.clamp(age / view.flight, 0, 1)
		if t < 1 then
			view.k = 0.3 * t + 0.7 * smooth(t)
			view.tip = Rope.arc(view.from, view.to, view.k, view.height)
			drawRope(view, from, view.tip, view.height, 1.15 * (1 - t * 0.4), 0, now)
			placeBait(view.bait, CFrame.new(view.tip) * CFrame.Angles(now * 8, now * 6, 0))
			if now > view.spark then
				view.spark = now + calm
				Fx.bit(view.tip, {
					color = math.random() < 0.5 and view.color or GOLD, neon = true, size = 0.35 + math.random() * 0.4, life = 0.7, drag = 1,
					way = Vector3.new((math.random() - 0.5) * 9, (math.random() - 0.5) * 9, (math.random() - 0.5) * 9), fall = 6,
				})
			end
		else
			if not view.landed then
				view.landed, view.k = now, 1
				splash(view)
			end
			local rest = now - view.landed
			local bounce = math.abs(cos(rest * 9)) * math.max(0, 1 - rest / 0.7) * 3        -- jumps twice, then sways
			view.tip = view.to + Vector3.new(0, bounce + sin(now * 3) * 0.12, 0)
			drawRope(view, from, view.tip, view.height * math.max(0, 1 - rest / 0.55) ^ 3, math.max(0, 0.7 - rest * 1.4), math.min(1.6, rest * 3), now)
			placeBait(view.bait, CFrame.new(view.tip) * CFrame.Angles(0, now * 1.5, 0))
			view.comet.light.Brightness = 1.4 + sin(now * 4) * 0.6
		end
		view.comet.part.CFrame = CFrame.new(view.tip) * CFrame.Angles(0, 0, now * 5)
	end

	local function stepLines(now, dt)
		for _, part in ipairs(o.lines:GetChildren()) do
			local view = views[part]
			local owner = view and view.owner or Players:GetPlayerByUserId(part:GetAttribute("Owner") or 0)
			local from = owner and Rope.hand(owner.Character)
			if from and not view then
				view = newView(part, owner, from)
				views[part] = view
			end
			if from and view then
				stepView(view, from, now, dt)
			end
		end
		for part, view in pairs(views) do
			if part.Parent ~= o.lines then
				views[part] = nil
				view.gone = now
				table.insert(leaving, view)
			end
		end
		for i = #leaving, 1, -1 do                                 -- without a pet the rope runs back into the hand
			local view = leaving[i]
			local from = Rope.hand(view.owner.Character)
			local home, pet = nil, nil
			for _, f in ipairs(flying) do
				pet = f.view == view.petView and f or pet
			end
			local k = (now - view.gone) / OUT
			if from and pet then
				view.gone = now
				drawRope(view, from, pet.view.position + Vector3.new(0, 1.5, 0), 0, 0.12, 0, now)
			elseif from and k < 1 then
				home = view.tip:Lerp(from, k * k)
				drawRope(view, from, home, 0, 0.5 * (1 - k), 0, now)
				placeBait(view.bait, CFrame.new(home) * CFrame.Angles(now * 9, 0, 0))
				view.comet.part.CFrame = CFrame.new(home)
			else
				view.model:Destroy()
				table.remove(leaving, i)
			end
		end
	end

	-- ---------------------------------------------------------------- a caught pet flies home

	-- view: the drawn pet, it is destroyed at the end
	function self.bring(view, owner)
		local to = Rope.chest(owner)
		local colors = rarityColors(view.pet)
		Fx.ring(view.position + Vector3.new(0, 0.4, 0), colors, 7, 18)
		Fx.burst(view.position + Vector3.new(0, 3, 0), colors, 8 + view.pet.rarity * 5, 14)
		table.insert(flying, { view = view, owner = owner, from = view.position, age = 0, time = Rope.homeTime(view.position, to), height = Rope.height(view.position, to), spark = 0 })
		if owner == player then
			shake(0.5)
		end
	end

	local function stepFlying(now, dt)
		for i = #flying, 1, -1 do
			local f = flying[i]
			f.age = f.age + dt
			local to = Rope.chest(f.owner) or f.from
			local k = math.min(1, f.age / f.time)
			PetMoves.fly(f.view, f.from, to, k, now, f.height)
			if now > f.spark then
				f.spark = now + calm * 1.4
				Fx.bit(f.view.position, { color = rarityColors(f.view.pet)[math.random(1, 2)], neon = true, size = 0.5, life = 0.7, way = Vector3.new((math.random() - 0.5) * 8, 2, (math.random() - 0.5) * 8) })
			end
			if k >= 1 then
				Fx.burst(to, rarityColors(f.view.pet), 16, 13)
				Fx.ring(to - Vector3.new(0, 3.4, 0), rarityColors(f.view.pet), 6, 16)
				Fx.puff(to, 2)
				f.view.model:Destroy()
				table.remove(flying, i)
			end
		end
	end

	-- ---------------------------------------------------------------- the lasso over the head while the arrow runs

	local lasso = nil
	local function endLasso()
		if lasso then
			lasso.model:Destroy()
			if lasso.arm then
				lasso.arm.object.Transform = CFrame.new()
			end
			lasso = nil
		end
	end

	-- on: the scale is on the screen; fast: the arrow is stopped, the server has not answered yet
	local function stepLasso(on, fast, now, dt)
		local character = player.Character
		local head = character and character:FindFirstChild("Head")
		local hand = Rope.hand(character)
		for _, view in pairs(views) do
			on = on and not view.own
		end
		if not (on and head and hand) then
			endLasso()
			return
		end
		if not lasso or lasso.character ~= character then
			endLasso()
			local model = Instance.new("Model")
			model.Name = "Lasso"
			model.Parent = o.models
			local color, dark = colorsOf(player:GetAttribute("Rope"))
			lasso = { model = model, character = character, links = {}, turn = 0, age = 0, arm = PullUp.joint(character, "RightUpperArm", "RightShoulder"), bait = baitModel(player:GetAttribute("Bait"), model) }
			for i = 1, LOOP + 1 do
				lasso.links[i] = solid("Link", Vector3.new(0.24, 0.24, 1), i % 2 == 0 and color or dark, model)
			end
		end
		lasso.age = lasso.age + dt
		local size = 2.5 * smooth(lasso.age / 0.35) + (fast and 0.8 or 0)
		lasso.turn = lasso.turn + dt * (fast and 24 or 7 + math.min(6, lasso.age * 3))
		local center = head.Position + Vector3.new(0, 3.1, 0)
		local plane = CFrame.new(center) * CFrame.Angles(0.2 * sin(lasso.turn), 0, 0.2 * cos(lasso.turn))
		local function rim(i)
			local a = lasso.turn + i / LOOP * pi * 2
			return plane * Vector3.new(cos(a) * size, sin(a * 2 + now * 5) * 0.14, sin(a) * size)
		end
		for i = 1, LOOP do
			stretch(lasso.links[i], rim(i - 1), rim(i), 0.24)
		end
		stretch(lasso.links[LOOP + 1], hand, rim(0), 0.24)
		placeBait(lasso.bait, CFrame.new(rim(LOOP / 2)) * CFrame.Angles(0, -lasso.turn, 0))
	end

	-- after the animations of Roblox: the arm with the lasso is up
	function self.pose()
		if lasso and lasso.arm then
			lasso.arm.object.Transform = CFrame.Angles(2.75 + sin(lasso.turn) * 0.14, 0, cos(lasso.turn) * 0.2)
		end
	end

	-- the pet on the own rope: only its name is shown then
	function self.hooked()
		for _, view in pairs(views) do
			if view.own and view.petView then
				return view.petView
			end
		end
		return nil
	end

	-- where pets must be drawn already now, although the camera is not there yet
	function self.focus()
		for _, view in pairs(views) do
			if view.own then
				return view.to
			end
		end
		return nil
	end

	-- aiming: is the scale on the screen, thrown: is the arrow stopped
	function self.step(now, dt, aiming, thrown)
		stepFlying(now, dt)
		stepLines(now, dt)
		stepLasso(aiming, thrown, now, dt)
		stepCamera(now, dt)
	end

	return self
end

return Rope
