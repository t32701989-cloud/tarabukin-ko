--!strict
-- The city has thousands of small things. Far away nobody sees them: they are taken out of the world of this player
-- and come back when the player comes nearer. The rooms of the bunker do the same with what stands in them. ReplicatedStorage.Bunker.Detail
local Detail = {}

local NEAR, FAR = 190, 225                                      -- studs from the middle of a piece of 60 x 60
local AT_ONCE = 5                                               -- pieces in one frame, so that nothing jerks

local ROOM_NEAR, ROOM_FAR = 58, 70                              -- studs from the walls of a room
local UNDER = -6                                                 -- lower than this nobody sees the city

type Piece = { folder: Instance, home: Instance, x: number, z: number, shown: boolean }
type Room = Piece & { w: number, d: number }
local pieces: { Piece } = {}
local inner: { Room } = {}
Detail.pieces, Detail.inner = pieces, inner

function Detail.add(chunk: Instance)
	local x, z = string.match(chunk.Name, "^C(-?%d+)_(-?%d+)$")
	local folder = chunk:FindFirstChild("Detail")
	if x and z and folder then
		table.insert(pieces, { folder = folder, home = chunk, x = (tonumber(x) :: number) * 60 + 30, z = (tonumber(z) :: number) * 60 + 30, shown = true })
	end
end

-- a room of the bunker: its walls and doors stay, the things and the lamps go
function Detail.room(room: Instance)
	local walls, things = room:WaitForChild("Стены", 20), room:WaitForChild("Интерьер", 20)
	local floor = walls and (walls:FindFirstChild("Ramp") or walls:WaitForChild("Floor", 20)) :: BasePart?
	if floor and things then
		local p, s = floor.Position, floor.Size
		table.insert(inner, { folder = things, home = room, x = p.X, z = p.Z, w = s.X / 2, d = s.Z / 2, shown = true })
	end
end

local at = 0
function Detail.step(eye: Vector3)
	for _, r in ipairs(inner) do                                -- the rooms come first: the player may stand in one of them
		local d = math.max(math.abs(r.x - eye.X) - r.w, math.abs(r.z - eye.Z) - r.d)
		local show = d < (r.shown and ROOM_FAR or ROOM_NEAR)
		if show ~= r.shown then
			r.shown = show
			r.folder.Parent = show and r.home or nil
			if d > 0 then                                          -- one in a frame; the room around the eye at once
				break
			end
		end
	end
	local changed = 0
	for _ = 1, #pieces do
		at = at % #pieces + 1
		local p = pieces[at]
		local d = math.max(math.abs(p.x - eye.X), math.abs(p.z - eye.Z))
		local show = eye.Y > UNDER and d < (p.shown and FAR or NEAR)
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

function Detail.rooms(bunker: Instance)
	for _, room in ipairs(bunker:GetChildren()) do
		task.spawn(Detail.room, room)
	end
	bunker.ChildAdded:Connect(Detail.room)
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
