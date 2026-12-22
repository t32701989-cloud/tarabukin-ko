-- Tug: the scale of the rope while a pet is pulled. Only numbers: the server counts with it (GameServer), clients show it.
-- value goes from 0 (the rope hangs) to 1 (it is about to break). Every click lifts the value, it falls by itself. While it
-- stays inside the green zone the pet comes closer. Under the zone the pet runs away, over it the rope wears out and breaks.
-- During a jerk the pet pulls the value up by itself: stop clicking. Rare pets have a narrow zone that moves.
local Config = require(script.Parent:WaitForChild("Config"))
local C = Config.Tug

local Tug = {}

-- ratio = strength of the player with the rope / strength of the pet
function Tug.new(rarity, ratio, random)
	local t = { rarity = rarity, value = C.start, strain = 0, age = 0, phase = random:NextNumber(0, math.pi * 2) }
	Tug.place(t, ratio)
	return t
end

-- the green zone now: a stronger player has a wider one
function Tug.place(t, ratio)
	local kind = C.kinds[t.rarity]
	t.width = kind.width * math.clamp(ratio ^ 0.35, 0.6, 1.4)
	t.middle = C.middle + kind.move * math.sin(t.phase + t.age * kind.speed)
	t.low, t.high = t.middle - t.width / 2, t.middle + t.width / 2
end

-- one step: returns how many studs the pet comes closer (less than 0: it goes away) and "low", "good" or "high"
function Tug.step(t, ratio, taps, jerk, dt)
	local kind = C.kinds[t.rarity]
	t.age = t.age + dt
	Tug.place(t, ratio)
	t.value = math.clamp(t.value + taps * C.tap + (jerk and C.jerk or -kind.fall) * dt, 0, 1)
	if t.value > t.high then
		t.strain = math.min(1, t.strain + dt / kind.hold)
		return C.reel * 0.4 * math.min(ratio, 1) * dt, "high"
	end
	t.strain = math.max(0, t.strain - dt * C.rest)
	if t.value < t.low then
		if t.age < C.grace then                              -- the first moment to understand what happens
			return 0, "low"
		end
		return -C.run / math.clamp(ratio, 0.5, 2) * dt, "low"
	end
	return C.reel * math.min(ratio, C.maxRatio) ^ 0.6 * (jerk and 0.3 or 1) * dt, "good"
end

return Tug
