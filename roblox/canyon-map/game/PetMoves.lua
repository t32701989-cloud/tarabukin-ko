-- PetMoves: how pets move. PetModel gives every pet joints (legs, arms, wings, a tail, a head); here they are turned
-- a little every frame. Nothing is uploaded: there are no Animation objects, so it works in any copy of the game.
--   step(view, ...)  walking, flying, looking around, sniffing, pulling on the rope, being dizzy
--   act(view, name)  one short move: jump, joy, land, rise, start, leap
-- view.size: a giant pet is so many times bigger, see PetModel.build
local PetMoves = {}

local sin, cos, abs, min, max, pi = math.sin, math.cos, math.abs, math.min, math.max, math.pi
local NEAR, FAR = 65, 130                -- studs: joints move every frame, every third frame, not at all

local TIME = { jump = 0.62, joy = 2.6, land = 0.95, rise = 0.6, start = 0.4, leap = 1.4 }

function PetMoves.new(model, pet, cf)
	local view = {
		model = model, root = model.PrimaryPart, pet = pet, position = cf.Position, look = cf.LookVector, seed = math.random() * 10,
		moving = 0, joy = 0, hooked = 0, sniff = 0, stun = 0, limbs = {}, frame = math.random(0, 2),
	}
	for _, part in ipairs(model:GetChildren()) do
		if part.Name == "Joint" then
			local weld = part:FindFirstChildOfClass("Weld")
			local kind = part:GetAttribute("Kind")
			table.insert(view.limbs, { weld = weld, rest = weld.C0, kind = kind, side = part:GetAttribute("Side") })
			view.legs = view.legs or kind == "leg"
		end
	end
	return view
end

function PetMoves.act(view, name, onGround)
	view.act = { name = name, age = 0, time = TIME[name], onGround = onGround }
end

local function hop(k)                    -- up and down once
	return 4 * k * (1 - k)
end
local function smooth(k)
	k = min(1, max(0, k))
	return k * k * (3 - 2 * k)
end

-- height, turn around itself and pitch of the short move
local function actNow(view, dt)
	local act = view.act
	if not act then
		return 0, 0, 0
	end
	act.age = act.age + dt
	local k = act.age / act.time
	if k >= 1 then
		view.act = nil
		if act.onGround then
			act.onGround()
		end
		return 0, 0, 0
	end
	if act.name == "jump" then
		return hop(k) * 2.6, 0, sin(k * pi * 2) * 0.22
	elseif act.name == "joy" then        -- three jumps, the second with a full turn
		local n = math.floor(k * 3)
		local part = k * 3 - n
		return hop(part) * (n == 1 and 3.6 or 2.2), n == 1 and smooth(part) * pi * 2 or 0, sin(part * pi * 2) * 0.16
	elseif act.name == "land" then       -- falls from the sky, then one small jump
		local fall = 0.45
		if k < fall then
			return (1 - (k / fall) ^ 2) * 17, (1 - k / fall) * pi * 2, 0
		end
		if act.onGround then
			act.onGround()
			act.onGround = nil
		end
		return hop((k - fall) / (1 - fall)) * 1.5, 0, 0
	elseif act.name == "rise" then       -- jumps out of the ground
		local height = view.height or 4
		return k < 0.5 and (smooth(k * 2) * 1.35 - 1) * height or (0.35 * (1 - ((k - 0.5) * 2) ^ 2)) * height, 0, 0
	end
	if act.name == "leap" then           -- away into the sky
		return k * k * 30, k * pi * 3, 0
	end
	return hop(k) * 1.4, 0, 0.25 * hop(k)
end

local function limbsNow(view, t)
	local m, joy, hooked, sniff, stun = view.moving, view.joy, view.hooked, view.sniff, view.stun
	local calm = (1 - m) * (1 - joy) * (1 - hooked) * (1 - stun)
	local hover = view.pet.hover
	local step = sin(t * 11)
	for _, limb in ipairs(view.limbs) do
		local kind, side = limb.kind, limb.side
		local x, y, z, up = 0, 0, 0, 0
		if kind == "leg" then
			x = side * step * 0.72 * m + hooked * (0.42 + sin(t * 24 + side) * 0.16) + joy * sin(t * 16 + side * 1.5) * 0.35
			if hover then
				x = x * 0.3 - 0.35 + sin(t * 2.4 + side) * 0.12
			end
		elseif kind == "arm" then
			x = -side * step * 0.6 * m + calm * sin(t * 1.8 + side) * 0.1 + joy * (2.5 + sin(t * 18 + side) * 0.35) + hooked * (1.3 + sin(t * 22 + side) * 0.25)
			z = side * (joy * 0.25 + stun * 0.5 * abs(sin(t * 5)))
		elseif kind == "wing" then
			local slow = hover and sin(t * 13) * 0.5 + 0.12 or sin(t * 2.2) * 0.1 + max(0, sin(t * 0.9)) ^ 8 * sin(t * 20) * 0.4
			z = side * (slow * (1 - joy) * (1 - hooked) + (joy + hooked) * (sin(t * 24) * 0.6 + 0.15) + m * (hover and 0 or 0.12))
		elseif kind == "tail" then
			y = sin(t * 2.6) * 0.26 * calm + sin(t * 11) * 0.3 * m + sin(t * 19) * 0.5 * joy + sin(t * 26) * 0.35 * hooked
			x = sin(t * 1.9) * 0.06 + 0.14 * joy
		elseif kind == "head" then
			y = sin(t * 0.7) * sin(t * 0.31) * 0.6 * calm * (1 - sniff) + sin(t * 15) * 0.32 * hooked + sin(t * 4.4) * 0.3 * stun
			x = sin(t * 1.8) * 0.035 + sin(t * 22) * 0.05 * m + 0.2 * joy + 0.14 * hooked - sniff * (0.2 + sin(t * 9) * 0.14)
			z = sin(t * 5) * 0.26 * stun + sin(t * 9) * 0.14 * joy + sin(t * 0.43) * 0.07 * calm
		elseif kind == "wave" then       -- rings of a caterpillar
			up = max(0, sin(t * 7 - side * 1.2)) * 0.5 * m + sin(t * 2 - side * 1.1) * 0.05
			up = up + joy * abs(sin(t * 12 - side)) * 0.6
		elseif kind == "sway" then       -- ribbons of a jellyfish
			x, z = sin(t * 2.3 + side) * 0.13, cos(t * 1.9 + side) * 0.13
		end
		limb.weld.C0 = limb.rest * CFrame.new(0, up * (view.size or 1), 0) * CFrame.Angles(x, y, z)
	end
end

-- position and turn follow the goal smoothly; far = studs from the camera
function PetMoves.step(view, goal, look, now, dt, state, far, happy)
	local k = 1 - math.exp(-10 * dt)
	local before = view.position
	view.position = before:Lerp(goal, k)
	local speed = dt > 0 and (view.position - before).Magnitude / dt or 0
	view.moving = view.moving + (min(speed / 6, 1) - view.moving) * k
	local turned = view.look:Lerp(look, k)
	view.look = turned.Magnitude > 0.05 and turned.Unit or look
	local jumping = view.act and (view.act.name == "joy" or view.act.name == "jump")
	view.joy = view.joy + ((jumping and 1 or happy and 0.45 or 0) - view.joy) * k
	view.hooked = view.hooked + ((state == "hooked" and 1 or 0) - view.hooked) * k
	view.stun = view.stun + ((state == "stun" and 1 or 0) - view.stun) * k
	view.sniff = view.sniff + ((state == "sniff" and 1 or 0) - view.sniff) * k

	local t = now + view.seed
	local m = view.moving
	local y, pitch, tilt = 0, 0, 0
	if view.pet.hover then
		y = 1.3 + sin(t * 2.4) * 0.35
		pitch = -0.12 * m
	elseif view.legs then
		y = abs(sin(t * 11)) * 0.32 * m
		tilt = sin(t * 11) * 0.05 * m
	else                                 -- pets without legs jump
		y = abs(sin(t * 9)) * 0.85 * m
		tilt = sin(t * 9) * 0.09 * m
	end
	pitch = pitch + 0.13 * view.hooked + sin(t * 1.7) * 0.02 * (1 - m) - 0.06 * view.sniff
	tilt = tilt + sin(t * 22) * 0.1 * view.hooked + sin(t * 6) * 0.15 * view.stun
	local up, spin, lean = actNow(view, dt)
	view.at = CFrame.lookAt(view.position, view.position + view.look) * CFrame.new(0, (y + up) * (view.size or 1), 0)
	view.root.CFrame = view.at * CFrame.Angles(0, spin, 0) * CFrame.Angles(pitch + lean, 0, tilt)

	view.frame = view.frame + 1
	if far < NEAR or far < FAR and view.frame % 3 == 0 then
		limbsNow(view, t)
	end
end

-- a caught pet: jumps out of the ground with a turn and flies in an arc to the player. k = 0..1, height = of the arc
function PetMoves.fly(view, from, to, k, now, height)
	local rise = 1 - (1 - min(1, k / 0.3)) ^ 2
	local go = smooth((k - 0.16) / 0.84)
	local at = (from + Vector3.new(0, rise * 5, 0)):Lerp(to, go) + Vector3.new(0, 4 * height * go * (1 - go), 0)
	view.position = at
	view.joy = 1
	view.hooked = 0
	view.root.CFrame = CFrame.lookAt(at, at + view.look) * CFrame.Angles(0, smooth(k / 0.45) * pi * 4, sin(k * pi) * 0.25)
	limbsNow(view, now + view.seed)
end

return PetMoves
