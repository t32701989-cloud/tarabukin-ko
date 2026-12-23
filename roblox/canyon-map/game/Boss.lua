-- Boss: what this client shows of the giant pet (BossFight on the server): the clock over the edge, how he falls from the sky,
-- the ropes of all players, how he is pulled and how he leaves. PlayHud shows his strength, clicks go through tap().
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shop = script.Parent
local Config = require(Shop:WaitForChild("Config"))
local PetModel = require(Shop:WaitForChild("PetModel"))
local PetMoves = require(Shop:WaitForChild("PetMoves"))
local Fx = require(Shop:WaitForChild("Fx"))
local Rope = require(Shop:WaitForChild("Rope"))
local Sfx = require(Shop:WaitForChild("Sfx"))
local MapConfig = require(ReplicatedStorage:WaitForChild("MapConfig"))

local C, T = Config.Boss, Config.Text
local SLOW = 0.5                 -- a giant moves slowly
local FALL = 1.3                   -- seconds of the fall before the fight begins
local LINKS = 9                  -- parts of one rope
local DUST = { Color3.fromRGB(255, 255, 255), Color3.fromRGB(226, 214, 190), Color3.fromRGB(200, 190, 176) }

local Boss = {}

-- o: stage, models, make(class, props, parent), font, ink, toast(text), shout(title, text), items = folder with the ropes
function Boss.create(o)
	local player = Players.LocalPlayer
	local self = {}
	local view, part, landed, gone, state = nil, nil, false, nil, nil
	local ropes = {}             -- player -> { parts, color }
	local shakeTill, stompAt, warned = 0, 0, nil
	local floor = MapConfig.Worlds[1].floorY

	-- the clock over the edge, to be seen from the whole spawn
	local post = o.make("Part", {
		Name = "BossClock", Size = Vector3.new(1, 1, 1), Transparency = 1, Anchored = true, CanCollide = false, CanTouch = false, CanQuery = false, CFrame = CFrame.new(0, 21, 10),
	}, o.models)
	local clock = o.make("BillboardGui", { Name = "Clock", Size = UDim2.fromScale(26, 7), MaxDistance = 300, LightInfluence = 0, Adornee = post }, post)
	local function line(name, y, height, color)
		local label = o.make("TextLabel", {
			Name = name, Text = "", TextColor3 = color, Font = o.font, TextScaled = true, BackgroundTransparency = 1, Position = UDim2.fromScale(0, y), Size = UDim2.fromScale(1, height),
		}, clock)
		o.make("UIStroke", { Color = o.ink, Thickness = 3 }, label)
		return label
	end
	local top, time = line("Title", 0, 0.4, Color3.fromRGB(255, 120, 90)), line("Time", 0.4, 0.6, Color3.new(1, 1, 1))

	-- over it: how long the golden hour lasts, see Config.CoinShop
	local rush = o.make("BillboardGui", { Name = "Rush", Size = UDim2.fromScale(26, 6), StudsOffsetWorldSpace = Vector3.new(0, 7.5, 0), MaxDistance = 300, LightInfluence = 0, Adornee = post, Enabled = false }, post)
	local rushText = o.make("TextLabel", {
		Name = "Time", Text = "", TextColor3 = Color3.fromRGB(255, 220, 70), Font = o.font, TextScaled = true, BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1),
	}, rush)
	o.make("UIStroke", { Color = o.ink, Thickness = 3 }, rushText)

	local function text(seconds)
		seconds = math.max(0, math.ceil(seconds))
		return string.format("%d:%02d", math.floor(seconds / 60), seconds % 60)
	end

	local function shake(seconds)
		shakeTill = os.clock() + seconds
	end
	local function stepShake(now)
		local character = player.Character
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		if humanoid and shakeTill > 0 then
			local k = math.max(0, shakeTill - now)
			humanoid.CameraOffset = k > 0 and Vector3.new(math.sin(now * 53), math.cos(now * 47), 0) * math.min(0.7, k) or Vector3.zero
			if k == 0 then
				shakeTill = 0
			end
		end
	end

	local function dust(at, size)
		for i = 1, 10 do
			local a = i / 10 * math.pi * 2
			local out = Vector3.new(math.cos(a), 0, math.sin(a))
			Fx.bit(at + out * size * 0.4 + Vector3.new(0, 1, 0), { color = DUST[i % 3 + 1], size = 3.4 + math.random() * 2, way = out * size * 1.8 + Vector3.new(0, 7, 0), drag = 3, life = 1.1, spin = 3 })
		end
	end

	local function appear(pet)
		local model = PetModel.build(pet.index, C.height)
		local at = Vector3.new(0, floor, C.at[1])
		view = PetMoves.new(model, pet, CFrame.lookAt(at, at - Vector3.new(0, 0, 1)))
		view.size, view.height, view.seed = model:GetAttribute("Size") or 6, C.height, 0
		local board = o.make("BillboardGui", { Name = "Tag", Size = UDim2.fromScale(34, 6), StudsOffsetWorldSpace = Vector3.new(0, C.height + 5, 0), MaxDistance = 400, LightInfluence = 0, Adornee = model.PrimaryPart }, model)
		local name = o.make("TextLabel", {
			Name = "PetName", Text = string.format(T.bossTitle, pet.name), TextColor3 = Color3.fromRGB(255, 120, 90), Font = o.font, TextScaled = true, BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1),
		}, board)
		o.make("UIStroke", { Color = o.ink, Thickness = 3 }, name)
		view.root.CFrame = CFrame.new(0, 400, C.at[1])
		model.Parent = o.models
		landed = false
		PetMoves.act(view, "land", function()
			landed = true
			dust(at, 20)
			Fx.ring(at + Vector3.new(0, 1, 0), { Color3.fromRGB(255, 214, 60), Color3.new(1, 1, 1) }, 18, 24)
			shake(0.9)
			Sfx.play("fall")
			Sfx.play("roar")
		end)
	end

	local function vanish()
		if view then
			view.model:Destroy()
		end
		view, gone = nil, nil
		for owner, r in pairs(ropes) do
			r.model:Destroy()
			ropes[owner] = nil
		end
	end

	-- the players who hold a rope now, with their hands
	function self.pullers()
		local list = {}
		if state == "fight" and landed then
			for _, owner in ipairs(Players:GetPlayers()) do
				local root = owner.Character and owner.Character:FindFirstChild("HumanoidRootPart")
				if owner:GetAttribute("BossPull") and root and Config.atEdge(root.Position) then
					table.insert(list, owner)
				end
			end
		end
		return list
	end

	local function stepRopes(now)
		local seen = {}
		for i, owner in ipairs(self.pullers()) do
			local hand = Rope.hand(owner.Character)
			if hand then
				seen[owner] = true
				local r = ropes[owner]
				local name = owner:GetAttribute("Rope")
				if not r then
					local tool = o.items:FindFirstChild(name or "")
					local color = tool and tool:FindFirstChild("GuiColor") and tool.GuiColor.Value or Color3.fromRGB(214, 170, 110)
					r = { model = Instance.new("Model"), parts = {} }
					r.model.Name = "BossRope"
					for k = 1, LINKS do
						r.parts[k] = o.make("Part", {
							Name = "Link", Color = k % 2 == 0 and color or color:Lerp(Color3.new(0, 0, 0), 0.25), Material = Enum.Material.SmoothPlastic, Anchored = true, CanCollide = false,
							CanTouch = false, CanQuery = false, CastShadow = false,
						}, r.model)
					end
					r.model.Parent = o.models
					ropes[owner] = r
				end
				local side = (i % 5 - 2) * 0.16
				local to = view.at * Vector3.new(side * C.height * 0.5, C.height * 0.5, -C.height * 0.2)
				local last = hand
				for k, piece in ipairs(r.parts) do
					local s = k / LINKS
					local point = hand:Lerp(to, s) - Vector3.new(0, math.sin(s * math.pi) * (part:GetAttribute("Jerk") and 0.3 or 2.4 + math.sin(now * 9 + i) * 0.5), 0)
					local long = (point - last).Magnitude
					piece.Size = Vector3.new(0.4, 0.4, long + 0.2)
					piece.CFrame = CFrame.lookAt((last + point) / 2, point)
					last = point
				end
			end
		end
		for owner, r in pairs(ropes) do
			if not seen[owner] then
				r.model:Destroy()
				ropes[owner] = nil
			end
		end
	end

	-- small wild pets hide from the giant
	function self.covers(position)
		return view ~= nil and math.abs(position.Z - (C.at[1] + C.at[2]) / 2) < 30
	end

	function self.jerk()
		return part ~= nil and part:GetAttribute("Jerk") == true
	end

	-- for PlayHud: nil when he is not here
	function self.info()
		if not part or state ~= "come" and state ~= "fight" then
			return nil
		end
		local now = Workspace:GetServerTimeNow()
		return {
			state = state, name = Config.Pets[part:GetAttribute("Pet")].name, left = text((state == "come" and part:GetAttribute("Fight") or part:GetAttribute("Ends")) - now),
			health = part:GetAttribute("Health") or 1, jerk = self.jerk(), share = player:GetAttribute("BossShare"), pulls = player:GetAttribute("BossPull") == true,
		}
	end

	local function writeClock()
		local now = Workspace:GetServerTimeNow()
		local left = C.every - now % C.every
		if part and (state == "come" or state == "fight") then
			top.Text, time.Text = T.bossHere, text((part:GetAttribute("Ends") or now) - now)
		else
			top.Text, time.Text = T.bossSoon, text(left)
			local number = math.floor(now / C.every)
			if left <= 60 and left > 50 and warned ~= number then
				warned = number
				o.toast(T.bossMinute)
				Sfx.play("bell")
			end
		end
		clock.Enabled = view == nil                              -- the giant has his own name
	end

	local clockAt = 0
	function self.step(eye, now, dt)
		if now >= clockAt then
			clockAt = now + 0.25
			writeClock()
			local left = (o.stage:GetAttribute("RushUntil") or 0) - workspace:GetServerTimeNow()
			rush.Enabled = left > 0
			rushText.Text = T.rushHere .. "  " .. text(left)
		end
		stepShake(now)
		local there = o.stage:FindFirstChild("Boss")
		if there ~= part then
			vanish()
			part, state = there, nil
		end
		if not part then
			return
		end
		local new = part:GetAttribute("State")
		if new ~= state then
			local old = state
			state = new
			if new == "come" then
				o.shout(T.bossComes, T.bossComesHint)
				Sfx.play("roar", 0.7, 0.8)
			elseif view and new == "won" then
				PetMoves.act(view, "joy")
				gone = now + 4.6
				Fx.confetti(view.position + Vector3.new(0, 20, -14), 60, 40)
			elseif view and old and new == "lost" then
				gone = now + 0.4
				Sfx.play("roar")
			end
		end
		local server = Workspace:GetServerTimeNow()
		if not view and (state == "fight" or state == "come" and server >= (part:GetAttribute("Fight") or 0) - FALL) then
			appear(Config.Pets[part:GetAttribute("Pet")])
		end
		if not view or view.hidden then
			return
		end
		if gone and now >= gone and not view.leaving then
			view.leaving = true
			PetMoves.act(view, "leap")
			dust(view.position, 16)
			shake(0.5)
		end
		if view.leaving and not view.act then                    -- he is over the clouds
			view.model:Destroy()
			view.hidden = true
			return
		end
		local jerk = self.jerk() and state == "fight"
		local health = part:GetAttribute("Health") or 1
		local z = C.at[2] + (C.at[1] - C.at[2]) * health + (jerk and 4 or 0)
		local x = jerk and math.sin(now * 5) * 3 or math.sin(now * 0.7) * 1.5
		if view.act and view.act.name == "land" then
			x, z = 0, C.at[1]
		end
		PetMoves.step(view, Vector3.new(x, floor, z), Vector3.new(0, 0, -1), now * SLOW, dt * (view.act and (view.act.name == "land" and 0.6 or 0.7) or SLOW), jerk and "hooked" or nil, 0, state == "won")
		if jerk and now >= stompAt then
			stompAt = now + 0.45
			dust(view.position, 14)
			shake(0.35)
			if not self.roared then
				self.roared = true
				Sfx.play("roar", 0.8)
			end
		elseif not jerk then
			self.roared = false
		end
		stepRopes(now)
	end

	return self
end

return Boss
