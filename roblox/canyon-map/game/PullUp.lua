-- PullUp: training on the bars. The hands hold the crossbar and the body goes up until the chin is over it: the arms are
-- counted from the real length of the bones, so it fits every avatar (R15 and R6) and needs no uploaded animation.
-- The player who trains also gets: a camera behind the back, a shining bar, "+2 силы" near the body, levels, and a big
-- round button at the right.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shop = script.Parent
local Config = require(Shop:WaitForChild("Config"))
local Fx = require(Shop:WaitForChild("Fx"))
local Gui = ReplicatedStorage:WaitForChild("GameGui")
local Look = require(Gui:WaitForChild("Config"))
local Kit = require(Gui:WaitForChild("Kit"))
local Icons = require(Gui:WaitForChild("Icons"))
local NumberFormat = require(Gui:WaitForChild("NumberFormat"))
local Layout = require(Gui:WaitForChild("Controllers"):WaitForChild("Layout"))
local SettingsStore = require(Gui.Controllers:WaitForChild("SettingsStore"))

local ZERO, FRONT = Vector3.zero, Vector3.new(0, 0, -1)
local NONE = CFrame.new()
local GLOW = Color3.fromRGB(110, 255, 90)
local BAR = 3.3                          -- the crossbar over the middle of the part Spot
local BEHIND = 0.5                       -- the body hangs so far behind the bar, a little more at the top
local SEE = 180

local PullUp = {}


-- ------------------------------------------------------------------ the body

-- a joint of a character: the usual Motor6D or the new AnimationConstraint
function PullUp.joint(character, partName, name)
	local part = character:FindFirstChild(partName)
	local object = part and part:FindFirstChild(name)
	if not object then
		return nil
	end
	if object:IsA("Motor6D") then
		return { object = object, c0 = object.C0, c1 = object.C1, back = object.C1:Inverse() }
	elseif object:IsA("AnimationConstraint") and object.Attachment0 and object.Attachment1 then
		local c1 = object.Attachment1.CFrame
		return { object = object, c0 = object.Attachment0.CFrame, c1 = c1, back = c1:Inverse() }
	end
	return nil
end

local joint = PullUp.joint

local function readRig(character)
	local head = character:FindFirstChild("Head")
	if not head then
		return nil
	end
	if character:FindFirstChild("Torso") then
		local rig = {
			r6 = true, root = joint(character, "HumanoidRootPart", "RootJoint"), neck = joint(character, "Torso", "Neck"),
			right = joint(character, "Torso", "Right Shoulder"), left = joint(character, "Torso", "Left Shoulder"),
			rightHip = joint(character, "Torso", "Right Hip"), leftHip = joint(character, "Torso", "Left Hip"), head = head.Size.Y,
		}
		return rig.root and rig.neck and rig.right and rig.left and rig.rightHip and rig.leftHip and rig or nil
	end
	local rig = {
		root = joint(character, "LowerTorso", "Root"), waist = joint(character, "UpperTorso", "Waist"), neck = joint(character, "Head", "Neck"), head = head.Size.Y,
	}
	if not (rig.root and rig.waist and rig.neck) then
		return nil
	end
	for _, side in ipairs({ "Right", "Left" }) do
		local limb = {
			shoulder = joint(character, side .. "UpperArm", side .. "Shoulder"), elbow = joint(character, side .. "LowerArm", side .. "Elbow"),
			wrist = joint(character, side .. "Hand", side .. "Wrist"), hip = joint(character, side .. "UpperLeg", side .. "Hip"),
			knee = joint(character, side .. "LowerLeg", side .. "Knee"), ankle = joint(character, side .. "Foot", side .. "Ankle"),
		}
		if not (limb.shoulder and limb.elbow and limb.wrist and limb.hip and limb.knee and limb.ankle) then
			return nil
		end
		limb.upper = limb.elbow.c0.Position - limb.shoulder.c1.Position        -- shoulder -> elbow -> middle of the hand
		limb.lower = (limb.wrist.c0 * limb.wrist.back).Position - limb.elbow.c1.Position
		rig[side] = limb
	end
	return rig
end

local function eachJoint(rig, fn)
	for _, value in pairs(rig) do
		if type(value) == "table" then
			if value.object then
				fn(value.object)
			else
				eachJoint(value, fn)
			end
		end
	end
end

local function set(j, transform)
	j.object.Transform = transform
	return transform
end

local function aim(direction, up)
	return CFrame.lookAt(ZERO, direction, up)
end
-- turns a bone (its direction in its own space) into this direction of the world
local function turnBone(bone, direction, hint)
	return aim(direction, hint) * aim(bone, FRONT):Inverse()
end

-- the arm from the shoulder of this torso to the grip; the elbow goes to the pole
local function arm(limb, torso, grip, pole)
	local from = torso * limb.shoulder.c0
	local way = grip - from.Position
	local l1, l2 = limb.upper.Magnitude, limb.lower.Magnitude
	local d = math.clamp(way.Magnitude, math.abs(l1 - l2) + 0.02, l1 + l2 - 0.01)
	local n = way.Unit
	local along = (l1 * l1 - l2 * l2 + d * d) / (2 * d)
	local out = pole - n * pole:Dot(n)
	out = out.Magnitude > 0.01 and out.Unit or Vector3.new(0, -1, 0)
	local elbow = n * along + out * math.sqrt(math.max(0, l1 * l1 - along * along))
	local hint = -out
	local turn1 = set(limb.shoulder, from.Rotation:Inverse() * turnBone(limb.upper, elbow.Unit, hint) * limb.shoulder.c1.Rotation)
	local upper = from * turn1 * limb.shoulder.back * limb.elbow.c0
	set(limb.elbow, upper.Rotation:Inverse() * turnBone(limb.lower, (n * d - elbow).Unit, hint) * limb.elbow.c1.Rotation)
	set(limb.wrist, NONE)
end

local function bend(x)
	return CFrame.Angles(x, 0, 0)
end

-- where the body is at the bottom and at the top, and where the hands are; all in studs from the crossbar
local function measure(rig)
	if rig.r6 then
		local shoulder = (rig.root.c0 * rig.root.back * rig.right.c0).Position
		local c1 = rig.right.c1.Position
		rig.long = Vector3.new(-c1.X, -c1.Y - 0.9, 0)                          -- shoulder -> hand; one stiff bone
		rig.shoulder = shoulder
		local size = rig.long.Magnitude
		rig.low = -(shoulder.Y + size * 0.93)
		rig.high = -(shoulder.Y + size * 0.3)
		return
	end
	local chest = rig.root.c0 * rig.root.back * rig.waist.c0 * rig.waist.back
	local shoulder = (chest * rig.Right.shoulder.c0).Position
	local reach = rig.Right.upper.Magnitude + rig.Right.lower.Magnitude
	rig.grip = math.clamp(math.abs(shoulder.X) + reach * 0.42, 0.9, 2.6)
	local side = rig.grip - math.abs(shoulder.X)
	rig.low = -(shoulder.Y + math.sqrt(math.max(0.05, (reach * 0.95) ^ 2 - side ^ 2 - BEHIND ^ 2)))
	local head = (chest * rig.neck.c0 * rig.neck.back).Position
	rig.high = math.max(rig.low + 0.6, 0.3 + rig.head * 0.4 - head.Y)          -- the chin is over the bar
end

-- h: 0 = hangs, 1 = the chin is over the bar
local function pose(p, root, h, now)
	local rig = p.rig
	local swing = math.sin(now * 2.1 + p.seed) * (1 - h)
	local at = p.bar + Vector3.new(0, rig.low + (rig.high - rig.low) * h, 0)
	root.CFrame = p.turn + at + p.turn:VectorToWorldSpace(Vector3.new(0, 0, BEHIND + 0.35 * h))
	if rig.r6 then
		set(rig.root, NONE)
		set(rig.neck, NONE)
		for _, side in ipairs({ 1, -1 }) do
			local shoulder = side == 1 and rig.right or rig.left
			local from = root.CFrame * rig.root.c0 * rig.root.back * shoulder.c0
			local up = p.bar.Y - from.Position.Y
			local out = math.sqrt(math.max(0, rig.long.Magnitude ^ 2 - up * up))     -- the hands slide along the bar
			local way = p.turn:VectorToWorldSpace(Vector3.new(side * out, 0, -0.25)) + Vector3.new(0, up, 0)
			set(shoulder, from.Rotation:Inverse() * turnBone(Vector3.new(side * rig.long.X, rig.long.Y, 0), way.Unit, p.turn.LookVector) * shoulder.c1.Rotation)
			local hip = side == 1 and rig.rightHip or rig.leftHip
			set(hip, CFrame.Angles(0, 0, side * (0.12 + 0.3 * h) + swing * 0.08))
		end
		return
	end
	local low = root.CFrame * rig.root.c0 * set(rig.root, CFrame.Angles(0.05 + 0.13 * h, 0, swing * 0.035)) * rig.root.back
	local chest = low * rig.waist.c0 * set(rig.waist, bend(0.1 * h)) * rig.waist.back
	set(rig.neck, bend(0.34 - 0.36 * h))
	for name, side in pairs({ Right = 1, Left = -1 }) do
		local limb = rig[name]
		local grip = p.bar + p.turn:VectorToWorldSpace(Vector3.new(side * rig.grip, 0, 0))
		arm(limb, chest, grip, p.turn:VectorToWorldSpace(Vector3.new(side * 0.75, -1, 0.3)))
		local late = side * 0.1
		set(limb.hip, CFrame.Angles(0.1 + (0.42 + late) * h + swing * 0.07, 0, side * 0.03))
		set(limb.knee, bend(-0.28 - (0.75 + late) * h))
		set(limb.ankle, bend(-0.35))
	end
end

-- ------------------------------------------------------------------ one pull-up

local function startRep(p, now)
	local gap = now - p.at
	p.speed = math.clamp(gap / 0.36, 1, 1.75)        -- fast clicks: fast pull-ups
	p.at, p.from, p.going = now, p.h, true
end

local function stepRep(p, now)
	if not p.going then
		return
	end
	local up = (0.07 + 0.08 * (1 - p.from)) * p.speed
	local down = 0.18 * p.speed
	local age = now - p.at
	if age < up then
		p.h = p.from + (1 - p.from) * math.sin(age / up * math.pi / 2)
	else
		local k = math.min(1, (age - up) / down)
		p.h = 1 - k * k * (3 - 2 * k)
		p.going = k < 1
	end
end

-- ------------------------------------------------------------------ the button

local function tapButton(gui, onTap)
	local holder = Kit.make("Frame", { Name = "Tap", BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(150, 150), Visible = false }, gui)
	local scale = Kit.make("UIScale", {}, holder)
	local function circle(class, name, parent, inset, color)
		local o = Kit.make(class, {
			Name = name, BackgroundColor3 = color, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.new(1, -inset * 2, 1, -inset * 2),
		}, parent)
		Kit.corner(o, 90)
		return o
	end
	local wave = circle("Frame", "Wave", holder, 0, Color3.fromRGB(214, 150, 255))
	wave.BackgroundTransparency = 1
	local button = circle("TextButton", "Button", holder, 0, Look.Colors.Ink)
	button.Text, button.AutoButtonColor = "", false
	local rim = circle("Frame", "Rim", button, 5, Color3.new(1, 1, 1))
	Kit.gradient(rim, Kit.paint({ Color3.fromRGB(226, 172, 255), Color3.fromRGB(116, 40, 196) }))
	local face = circle("Frame", "Face", button, 13, Color3.new(1, 1, 1))
	Kit.gradient(face, Kit.paint({ Color3.fromRGB(190, 96, 255), Color3.fromRGB(140, 48, 226) }))
	local icon = Icons.new("tap", 84, button, Color3.fromRGB(255, 214, 60), 4)
	icon.AnchorPoint, icon.Position = Vector2.new(0.5, 0.5), UDim2.fromScale(0.5, 0.5)
	Kit.feedback(button)
	button.Activated:Connect(onTap)

	local base, hit, hitAt, seen = 1, 0, 0, false
	Layout.bind(function(info)
		local edge = 14 * info.hud + 84 * info.hud           -- the button with the own pets is at the edge
		base = info.phone and 0.72 or 0.94 * info.scale
		local r = 75 * base
		if info.narrow then
			holder.Position = UDim2.new(1, -r - 22, 0.64, 0)
		else
			holder.Position = UDim2.new(1, -edge - r - 18, info.phone and 0.47 or 0.54, 0)
		end
	end)
	local shown = true
	SettingsStore.bind("showInterface", function(value)
		shown = value
	end)
	return {
		hit = function(now, byItself)
			if not (byItself and now - hitAt < 0.5) then          -- the click has already been shown
				hit, hitAt = 1, now
			end
		end,
		step = function(visible, now, dt)
			visible = visible and shown
			if seen ~= visible then
				seen = visible
				holder.Visible = visible
			end
			if visible then
				hit = math.max(0, hit - dt * 4.5)
				scale.Scale = base * (1 + math.sin(now * 5) * 0.035 - hit * 0.12)
				icon.Rotation = -hit * 16
				local k = 1 - hit
				wave.Size = UDim2.new(1, 60 * k * (hit > 0 and 1 or 0), 1, 60 * k * (hit > 0 and 1 or 0))
				wave.BackgroundTransparency = hit > 0 and 0.45 + 0.55 * k or 1
			end
		end,
	}
end

-- ------------------------------------------------------------------ all together

-- o: hud (ScreenGui), models (Folder), show (Show), pull()
function PullUp.create(o)
	local player = Players.LocalPlayer
	local gym = Workspace:WaitForChild("CanyonMap"):WaitForChild("00_FarmSpawn"):WaitForChild("Gym")
	local training = {}                      -- player -> { base, rig, h ... }
	local own = nil                          -- the camera and the light of this player
	local button = tapButton(o.hud, o.pull)
	local level = nil

	local function onRep(p, now)             -- a pull-up of this player has been counted
		local bar = Config.Bars[p.index]
		o.show.gain(string.format(Config.Text.gainStrength, NumberFormat.short(bar.gain * Config.boost(player, "Strength", Workspace:GetServerTimeNow()))))
		button.hit(now, true)
		if own then
			own.kick = 1
		end
		local new = Config.level(player:GetAttribute("Strength") or 0)
		if level and new > level then
			o.show.levelUp(new)
			local grip = p.turn:VectorToWorldSpace(Vector3.new(3.4, 0, 0))
			Fx.burst(p.bar + grip, Fx.PARTY, 14, 16)
			Fx.burst(p.bar - grip, Fx.PARTY, 14, 16)
		end
		level = new
	end

	local function finish(other, p)
		training[other] = nil
		if p.rig then
			eachJoint(p.rig, function(object)
				object.Transform = NONE
			end)
		end
		if p.root.Parent then
			p.root.CFrame = p.base
		end
	end

	local self = {}

	-- the player has clicked
	function self.tap()
		button.hit(os.clock(), false)
	end

	-- after the animations of the character, before the picture
	function self.pose(now, eye)
		for _, other in ipairs(Players:GetPlayers()) do
			local character = other.Character
			local root = character and character:FindFirstChild("HumanoidRootPart")
			local index = other:GetAttribute("Training")
			local p = training[other]
			if p and (p.root ~= root or p.index ~= index) then
				finish(other, p)
				p = nil
			end
			if index and root and not p then
				local model = gym:FindFirstChild("Bar" .. index)
				local spot = model and model:FindFirstChild("Spot")
				if spot then
					p = {
						index = index, root = root, base = root.CFrame, turn = root.CFrame.Rotation, h = 0, from = 0, at = now - 1, speed = 1, seed = math.random() * 6,
						bar = Vector3.new(root.Position.X, spot.Position.Y + BAR, spot.Position.Z), reps = other:GetAttribute("Reps"),
					}
					training[other] = p
					if other == player then
						level = Config.level(player:GetAttribute("Strength") or 0)
					end
				end
			end
			if p then
				local reps = other:GetAttribute("Reps")
				if p.reps ~= reps then
					p.reps = reps
					startRep(p, now)
					if other == player then
						onRep(p, now)
					end
				end
				if not p.rig then                        -- the character may be still loading
					p.rig = readRig(character)
					if p.rig then
						measure(p.rig)
					end
				end
				stepRep(p, now)
				if p.rig and (p.bar - eye).Magnitude < SEE then
					pose(p, root, p.h, now)
				end
			end
		end
		for other, p in pairs(training) do
			if not other.Parent then
				finish(other, p)
			end
		end
	end

	local function light(p)
		local glow = Instance.new("Part")
		glow.Name = "BarGlow"
		glow.Shape = Enum.PartType.Cylinder
		glow.Anchored, glow.CanCollide, glow.CanTouch, glow.CanQuery, glow.CastShadow = true, false, false, false, false
		glow.Material = Enum.Material.Neon
		glow.Color = GLOW
		glow.Transparency = 1
		glow.Size = Vector3.new(7, 0.9, 0.9)
		glow.CFrame = CFrame.new(gym["Bar" .. p.index].Spot.Position.X, p.bar.Y, p.bar.Z)
		local lamp = Instance.new("PointLight")
		lamp.Color, lamp.Range, lamp.Brightness, lamp.Shadows = GLOW, 14, 0, false
		lamp.Parent = glow
		glow.Parent = o.models
		return glow, lamp
	end

	-- the camera, the light of the bar and the button
	function self.frame(now, dt)
		local p = training[player]
		local camera = Workspace.CurrentCamera
		if own and own.p ~= p then
			own.glow:Destroy()
			if own.camera.CameraType == Enum.CameraType.Scriptable then
				own.camera.CameraType = Enum.CameraType.Custom
			end
			own.camera.FieldOfView = own.view
			own = nil
		end
		if p and camera and not own then
			own = { p = p, age = 0, from = camera.CFrame, camera = camera, view = camera.FieldOfView, kick = 0 }
			own.glow, own.lamp = light(p)
			camera.CameraType = Enum.CameraType.Scriptable
		end
		button.step(p ~= nil, now, dt)
		if not own then
			return
		end
		own.age = own.age + dt
		own.kick = math.max(0, own.kick - dt * 3.2)
		own.glow.Transparency = 1 - 0.72 * own.kick
		own.lamp.Brightness = 3 * own.kick
		local info = Layout.get()
		local far = info.width < info.height and 12.5 or 9.6
		local back = p.turn:VectorToWorldSpace(Vector3.new(0, 0, far))
		local eye = p.bar + back + Vector3.new(0, 2.1, 0)
		local goal = CFrame.lookAt(eye, p.bar + Vector3.new(0, -1.1 + p.h * 0.35, 0))
		local k = math.min(1, own.age / 0.55)
		own.camera.CFrame = k < 1 and own.from:Lerp(goal, k * k * (3 - 2 * k)) or goal
		own.camera.FieldOfView = own.view - 3.5 * p.h
	end

	return self
end

return PullUp
