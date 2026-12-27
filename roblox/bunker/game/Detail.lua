--!strict
-- The city has thousands of small things. Far away nobody sees them: they are taken out of the world of this player
-- and come back when the player comes nearer. ReplicatedStorage.Bunker.Detail
local Detail = {}

local NEAR, FAR = 190, 225                                      -- studs from the middle of a piece of 60 x 60
local AT_ONCE = 5                                               -- pieces in one frame, so that nothing jerks

type Piece = { folder: Instance, home: Instance, x: number, z: number, shown: boolean }
local pieces: { Piece } = {}
Detail.pieces = pieces

function Detail.add(chunk: Instance)
	local x, z = string.match(chunk.Name, "^C(-?%d+)_(-?%d+)$")
	local folder = chunk:FindFirstChild("Detail")
	if x and z and folder then
		table.insert(pieces, { folder = folder, home = chunk, x = (tonumber(x) :: number) * 60 + 30, z = (tonumber(z) :: number) * 60 + 30, shown = true })
	end
end

local at = 0
function Detail.step(eye: Vector3)
	local changed = 0
	for _ = 1, #pieces do
		at = at % #pieces + 1
		local p = pieces[at]
		local d = math.max(math.abs(p.x - eye.X), math.abs(p.z - eye.Z))
		local show = d < (p.shown and FAR or NEAR)
		if show ~= p.shown then
			p.shown = show
			p.folder.Parent = show and p.home or nil
			changed += 1
			if changed >= AT_ONCE then
				return
			end
		end
	end
end

function Detail.start(city: Instance)
	local function block(b: Instance)
		for _, c in ipairs(b:GetChildren()) do
			Detail.add(c)
		end
		b.ChildAdded:Connect(function(c)
			c:WaitForChild("Detail", 20)
			Detail.add(c)
		end)
	end
	for _, b in ipairs(city:GetChildren()) do
		block(b)
	end
	city.ChildAdded:Connect(block)
end

return Detail
