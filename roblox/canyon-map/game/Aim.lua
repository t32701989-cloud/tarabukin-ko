-- Aim: the scale before a throw. An arrow runs from one side to the other, the player stops it. The closer to the middle, the
-- better the throw: rare pets bite more often and the bait is noticed from farther away (GameServer). Only numbers, no pictures.
local Config = require(script.Parent:WaitForChild("Config"))
local C = Config.Aim

local Aim = {}

-- where the arrow is after so many seconds: 0..1
function Aim.at(seconds)
	local x = seconds % C.period / C.period
	return x < 0.5 and x * 2 or 2 - x * 2
end

-- how good this place is: 1 = the green middle, 0 = the edge
function Aim.quality(place)
	return math.clamp((0.5 - math.abs(place - 0.5)) / (0.5 - C.perfect), 0, 1)
end

-- a number that came from a client
function Aim.clean(quality)
	return type(quality) == "number" and quality == quality and math.clamp(quality, 0, 1) or 0
end

-- so many times more often rare pets bite after this throw
function Aim.luck(quality)
	return math.floor((1 + (C.luck - 1) * quality * quality) * 10 + 0.5) / 10
end

-- the word for a throw and its color
function Aim.word(quality)
	for _, w in ipairs(C.words) do
		if quality >= w.from then
			return w.text, w.color
		end
	end
end

return Aim
