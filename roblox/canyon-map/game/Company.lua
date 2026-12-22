-- Company: what goes together with every player and is seen by all: the pet that runs behind him (attribute Follow, the slot of a
-- pet in player.Pets) and the title of his rebirths over the head. Only pictures, made by every client itself.
local Players = game:GetService("Players")

local Shop = script.Parent
local Config = require(Shop:WaitForChild("Config"))
local PetMoves = require(Shop:WaitForChild("PetMoves"))
local Fx = require(Shop:WaitForChild("Fx"))

local SEE, FORGET = 170, 200     -- studs from the camera
local SIDE = 3.6                 -- the place of the pet: beside the player, a big one further away, so that it does not stand before the camera
local MOST = 4.6                 -- studs: big pets are smaller beside the player than in the pen
local LOST = 70                  -- so far from the player it appears again beside him
local FLOOR = 0.1                -- the ground of the spawn

local Company = {}

-- the pet that runs with this player now, or nil: the object in player.Pets and what kind it is
function Company.petOf(owner)
	local slot, pets = owner:GetAttribute("Follow"), owner:FindFirstChild("Pets")
	local character = owner.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not (slot and pets and root) or root.Position.Z > 20 then
		return nil
	end
	for _, object in ipairs(pets:GetChildren()) do
		if object:GetAttribute("Slot") == slot then
			return object, Config.petByName[object.Name], root
		end
	end
	return nil
end

-- o: newView(pet, cframe, text, most) makes a drawn pet, make(class, props, parent), font, ink
function Company.create(o)
	local self = {}
	local views = {}             -- player -> { view, object }
	local titles = {}            -- player -> { board, head, count }

	local function drop(owner)
		local v = views[owner]
		if v then
			views[owner] = nil
			v.view.model:Destroy()
		end
	end

	local function stepPet(owner, eye, now, dt)
		local object, pet, root = Company.petOf(owner)
		local v = views[owner]
		if not pet or (root.Position - eye).Magnitude > (v and FORGET or SEE) then
			drop(owner)
			return
		end
		local flat = Vector3.new(root.CFrame.LookVector.X, 0, root.CFrame.LookVector.Z)
		flat = flat.Magnitude > 0.05 and flat.Unit or Vector3.new(0, 0, 1)
		local right = Vector3.new(-flat.Z, 0, flat.X)
		local me = Vector3.new(root.Position.X, FLOOR, root.Position.Z)
		local place = me + right * (SIDE + (v and v.view.height or 5) * 0.4) + flat * 1.2
		place = Vector3.new(place.X, FLOOR, math.min(place.Z, -1))           -- not over the edge
		if v and (v.object ~= object or (v.at - place).Magnitude > LOST) then
			drop(owner)
			v = nil
		end
		if not v then
			local view = o.newView(pet, CFrame.lookAt(place, place + flat), string.format(Config.Text.followTag, owner.DisplayName), MOST)
			v = { view = view, object = object, at = place, look = flat, running = false }
			view.board.Enabled = owner ~= Players.LocalPlayer      -- everybody knows his own pet
			views[owner] = v
			PetMoves.act(view, "rise")
			Fx.puff(place, 2.4)
		end
		-- it stands while the player only turns around, and runs when he goes away
		local way = place - v.at
		local far = way.Magnitude
		v.running = far > (v.running and 0.6 or 3.4)
		if v.running then
			v.at = v.at + way.Unit * math.min(far, math.clamp(far * 7, 7, 70) * dt)
			v.look = way.Unit
		else
			local d = me - v.at
			v.look = d.Magnitude > 1 and d.Unit or v.look
		end
		PetMoves.step(v.view, v.at, v.look, now, dt, nil, (v.at - eye).Magnitude)
		if owner == Players.LocalPlayer and now > (v.jumpAt or 0) then
			v.jumpAt = now + 5 + math.random() * 6
			if not v.running and not v.view.act then
				PetMoves.act(v.view, "jump")
			end
		end
	end

	local function stepTitle(owner)
		local count = owner:GetAttribute("Rebirths") or 0
		local head = owner.Character and owner.Character:FindFirstChild("Head")
		local t = titles[owner]
		local title = head and Config.title(count)
		if t and (not title or t.head ~= head or t.count ~= count) then
			t.board:Destroy()
			titles[owner] = nil
			t = nil
		end
		if title and not t then
			local board = o.make("BillboardGui", {
				Name = "Title", Size = UDim2.fromScale(9, 1.5), StudsOffsetWorldSpace = Vector3.new(0, 3.1, 0), MaxDistance = 100, DistanceLowerLimit = 26, LightInfluence = 0, Adornee = head,
			}, head)
			local label = o.make("TextLabel", {
				Name = "Label", Text = string.format("%s  x%d", title.text, count + 1), TextColor3 = title.color, Font = o.font, TextScaled = true, BackgroundTransparency = 1,
				Size = UDim2.fromScale(1, 1),
			}, board)
			o.make("UIStroke", { Color = o.ink, Thickness = 2 }, label)
			titles[owner] = { board = board, head = head, count = count }
		end
	end

	function self.party(owner)
		if views[owner] then
			PetMoves.act(views[owner].view, "joy")
		end
	end

	function self.step(eye, now, dt)
		for _, owner in ipairs(Players:GetPlayers()) do
			stepPet(owner, eye, now, dt)
			stepTitle(owner)
		end
		for owner in pairs(views) do
			if owner.Parent ~= Players then
				drop(owner)
			end
		end
		for owner in pairs(titles) do
			if owner.Parent ~= Players then
				titles[owner] = nil
			end
		end
	end
	return self
end

return Company
