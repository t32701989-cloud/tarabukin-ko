-- A small imitation of the Roblox client for tests: instances, properties checked against the API dump,
-- signals, tasks with virtual time, tweens, UI layout, mouse / touch / keyboard, remotes, DataStore.
-- API (the table from make_api.py) is defined before this file.
local M = { log = {}, deferred = false }
local realType = type
for _, name in { "DataModel", "Workspace", "Players", "RunService", "TeleportService", "SoundService", "TweenService", "ReplicatedStorage" } do       -- described in another file of the package
	API.classes[name] = API.classes[name] or { base = "Instance", p = {}, m = {}, e = {} }
end
local realTypeof = typeof

-- ---------------------------------------------------------------- data types
local function datatype(name, fields)
	local mt = { __type = name }
	mt.__index = mt
	mt.__eq = function(a, b)
		for _, f in ipairs(fields) do
			if a[f] ~= b[f] then return false end
		end
		return true
	end
	return mt
end
local V2 = datatype("Vector2", { "X", "Y" })
V2.__sub = function(a, b) return Vector2.new(a.X - b.X, a.Y - b.Y) end
V2.__add = function(a, b) return Vector2.new(a.X + b.X, a.Y + b.Y) end
V2.__index = function(v, k) if k == "Magnitude" then return math.sqrt(v.X * v.X + v.Y * v.Y) end return rawget(V2, k) end
Vector2 = { new = function(x, y) return setmetatable({ X = x or 0, Y = y or 0 }, V2) end }
local V3 = datatype("Vector3", { "X", "Y", "Z" })
Vector3 = { new = function(x, y, z) return setmetatable({ X = x or 0, Y = y or 0, Z = z or 0 }, V3) end }
V3.__add = function(a, b) return Vector3.new(a.X + b.X, a.Y + b.Y, a.Z + b.Z) end
V3.__sub = function(a, b) return Vector3.new(a.X - b.X, a.Y - b.Y, a.Z - b.Z) end
V3.__mul = function(a, k)
	if realType(a) == "number" then a, k = k, a end
	if realType(k) == "table" then return Vector3.new(a.X * k.X, a.Y * k.Y, a.Z * k.Z) end
	return Vector3.new(a.X * k, a.Y * k, a.Z * k)
end
V3.__div = function(a, k) return Vector3.new(a.X / k, a.Y / k, a.Z / k) end
V3.__unm = function(a) return a * -1 end
V3.Dot = function(a, b) return a.X * b.X + a.Y * b.Y + a.Z * b.Z end
V3.Cross = function(a, b) return Vector3.new(a.Y * b.Z - a.Z * b.Y, a.Z * b.X - a.X * b.Z, a.X * b.Y - a.Y * b.X) end
V3.Lerp = function(a, b, t) return a + (b - a) * t end
Vector3.zero = Vector3.new()
V3.__index = function(v, k)
	if k == "Magnitude" then return math.sqrt(v.X * v.X + v.Y * v.Y + v.Z * v.Z) end
	if k == "Unit" then return v / v.Magnitude end
	return rawget(V3, k) or error("Vector3 has no " .. tostring(k), 2)
end
-- R = rows of the rotation matrix
local CFm = { __type = "CFrame" }
local function cf(p, R) return setmetatable({ Position = p, R = R }, CFm) end
local function rotate(R, v)
	return Vector3.new(R[1][1] * v.X + R[1][2] * v.Y + R[1][3] * v.Z, R[2][1] * v.X + R[2][2] * v.Y + R[2][3] * v.Z, R[3][1] * v.X + R[3][2] * v.Y + R[3][3] * v.Z)
end
local function turned(R) return { { R[1][1], R[2][1], R[3][1] }, { R[1][2], R[2][2], R[3][2] }, { R[1][3], R[2][3], R[3][3] } } end
local function times(A, B)
	local out = {}
	for i = 1, 3 do out[i] = {} for j = 1, 3 do out[i][j] = A[i][1] * B[1][j] + A[i][2] * B[2][j] + A[i][3] * B[3][j] end end
	return out
end
local NOTURN = { { 1, 0, 0 }, { 0, 1, 0 }, { 0, 0, 1 } }
CFm.__mul = function(a, b)
	if getmetatable(b) == V3 then return rotate(a.R, b) + a.Position end
	return cf(rotate(a.R, b.Position) + a.Position, times(a.R, b.R))
end
CFm.__add = function(a, v) return cf(a.Position + v, a.R) end
CFm.__index = function(c, k)
	if k == "Rotation" then return cf(Vector3.new(), c.R) end
	if k == "UpVector" then return Vector3.new(c.R[1][2], c.R[2][2], c.R[3][2]) end
	if k == "X" or k == "Y" or k == "Z" then return c.Position[k] end
	if k == "RightVector" then return Vector3.new(c.R[1][1], c.R[2][1], c.R[3][1]) end
	if k == "LookVector" then return Vector3.new(-c.R[1][3], -c.R[2][3], -c.R[3][3]) end
	return rawget(CFm, k) or error("CFrame has no " .. tostring(k), 2)
end
function CFm:Inverse() local T = turned(self.R) return cf(rotate(T, self.Position) * -1, T) end
function CFm:ToObjectSpace(b) return self:Inverse() * b end
function CFm:PointToObjectSpace(v) return self:Inverse() * v end
function CFm:PointToWorldSpace(v) return self * v end
function CFm:VectorToWorldSpace(v) return rotate(self.R, v) end
CFrame = {
	new = function(x, y, z)
		if realType(x) == "table" then return cf(x, NOTURN) end
		return cf(Vector3.new(x, y, z), NOTURN)
	end,
	rows = function(x, y, z, R) return cf(Vector3.new(x, y, z), R) end,          -- only for the tests
	Angles = function(x, y, z)
		local function s(a) return math.cos(a), math.sin(a) end
		local cx, sx = s(x) local cy, sy = s(y) local cz, sz = s(z)
		return cf(Vector3.new(), times(times({ { 1, 0, 0 }, { 0, cx, -sx }, { 0, sx, cx } }, { { cy, 0, sy }, { 0, 1, 0 }, { -sy, 0, cy } }), { { cz, -sz, 0 }, { sz, cz, 0 }, { 0, 0, 1 } }))
	end,
}
function CFm:Lerp(b, t)                                          -- good enough for a camera: the axes are mixed and straightened
	local look = self.LookVector:Lerp(b.LookVector, t)
	return CFrame.lookAt(self.Position:Lerp(b.Position, t), self.Position:Lerp(b.Position, t) + look)
end
CFrame.lookAt = function(from, to, top)
	assert((to - from).Magnitude > 1e-6, "lookAt needs two different points")
	local back = (from - to).Unit
	local right = (top or Vector3.new(0, 1, 0)):Cross(back)
	right = right.Magnitude > 1e-4 and right.Unit or Vector3.new(1, 0, 0)
	local up = back:Cross(right)
	return cf(from, { { right.X, up.X, back.X }, { right.Y, up.Y, back.Y }, { right.Z, up.Z, back.Z } })
end
local RND = datatype("Random", {})
M.seed = 7                                               -- numbers without an own seed: every run of a test is the same
Random = { new = function(seed)
	if not seed then M.seed += 1 seed = M.seed * 7717 end
	local r = setmetatable({ s = math.floor(seed) % 2147483646 + 1 }, RND)
	for _ = 1, 5 do r:NextNumber() end
	return r
end }
function RND:NextNumber(a, b) a, b = a or 0, b or 1 assert(b >= a) self.s = self.s * 48271 % 2147483647 return a + (b - a) * (self.s / 2147483647) end
function RND:NextInteger(a, b) assert(b >= a and a % 1 == 0 and b % 1 == 0, "NextInteger " .. tostring(a) .. " " .. tostring(b)) return a + math.floor(self:NextNumber() * (b - a + 1) * 0.9999999) end
local UD = datatype("UDim", { "Scale", "Offset" })
UDim = { new = function(s, o) return setmetatable({ Scale = s or 0, Offset = o or 0 }, UD) end }
local UD2 = datatype("UDim2", { "X", "Y" })
UDim2 = {
	new = function(a, b, c, d)
		for _, v in { a or 0, b or 0, c or 0, d or 0 } do assert(realType(v) == "number" and v == v, "UDim2 needs numbers") end
		return setmetatable({ X = UDim.new(a, b), Y = UDim.new(c, d) }, UD2)
	end,
}
UDim2.fromScale = function(x, y) return UDim2.new(x, 0, y, 0) end
UDim2.fromOffset = function(x, y) return UDim2.new(0, x, 0, y) end
local C3 = datatype("Color3", { "R", "G", "B" })
Color3 = { new = function(r, g, b) return setmetatable({ R = r, G = g, B = b }, C3) end }
C3.Lerp = function(a, b, t) return Color3.new(a.R + (b.R - a.R) * t, a.G + (b.G - a.G) * t, a.B + (b.B - a.B) * t) end
local FT = datatype("Font", { "Family", "Weight", "Style" })
Font = { new = function(family, weight, style) return setmetatable({ Family = family, Weight = weight, Style = style }, FT) end }
local CS = datatype("ColorSequence", { "a", "b" })
ColorSequence = { new = function(a, b)
	b = b or a
	assert(getmetatable(a) == C3 and getmetatable(b) == C3, "ColorSequence needs colors")
	return setmetatable({ a = a, b = b }, CS)
end }
NumberSequence = { new = function(v) assert(realType(v) == "number" or #v >= 2) return setmetatable({}, datatype("NumberSequence", {})) end }
NumberSequenceKeypoint = { new = function(t, v) assert(t >= 0 and t <= 1 and v) return { t, v } end }
NumberRange = { new = function(a, b) assert(a <= (b or a)) return setmetatable({}, datatype("NumberRange", {})) end }
Color3.fromRGB = function(r, g, b) return Color3.new(r / 255, g / 255, b / 255) end
Color3.fromHSV = function(h, s, v)
	assert(h >= 0 and h <= 1 and s >= 0 and s <= 1 and v >= 0 and v <= 1, "fromHSV needs numbers from 0 to 1")
	local function f(n) local k = (n + h * 6) % 6 return v - v * s * math.max(0, math.min(k, 4 - k, 1)) end
	return Color3.new(f(5), f(3), f(1))
end
local TI = datatype("TweenInfo", {})
TweenInfo = { new = function(t, s, d) return setmetatable({ Time = t, Style = s, Dir = d }, TI) end }

local EnumItem = { __type = "EnumItem" }
EnumItem.__index = EnumItem
Enum = setmetatable({}, { __index = function(_, k) error("Enum." .. tostring(k) .. " does not exist", 2) end })
for name, items in pairs(API.enums) do
	local e = setmetatable({}, { __index = function(_, k) error("Enum." .. name .. "." .. tostring(k) .. " does not exist", 2) end })
	for item, value in pairs(items) do
		rawset(e, item, setmetatable({ Name = item, Value = value, enum = name }, EnumItem))
	end
	rawset(Enum, name, e)
end

local Inst = { __type = "Instance" }
function typeof(v)
	local mt = realType(v) == "table" and getmetatable(v)
	return realType(mt) == "table" and rawget(mt, "__type") or realTypeof(v)
end
function type(v)
	local mt = realType(v) == "table" and getmetatable(v)
	if realType(mt) == "table" and rawget(mt, "__type") then return "userdata" end
	return realType(v)
end

-- ---------------------------------------------------------------- tasks
local now = 0
local queue, deferredQueue = {}, {}
local seq = 0
local function fail(co, message)
	table.insert(M.log, "ERROR " .. tostring(message))
	print("ERROR", message, debug.traceback(co))
end
local function resume(co, ...)
	local ok, message = coroutine.resume(co, ...)
	if not ok then fail(co, message) end
end
local function schedule(at, co, args)
	seq += 1
	table.insert(queue, { at = at, seq = seq, co = co, args = args or {} })
end
local function thread(f) return realType(f) == "function" and coroutine.create(f) or f end
task = {
	wait = function(t)
		local start = now
		schedule(now + math.max(t or 0, 1 / 60), coroutine.running())
		coroutine.yield()
		return now - start
	end,
	spawn = function(f, ...) local co = thread(f) resume(co, ...) return co end,
	defer = function(f, ...) local co = thread(f) table.insert(deferredQueue, { co = co, args = { ... } }) return co end,
	delay = function(t, f, ...) local co = thread(f) schedule(now + math.max(t, 1 / 60), co, { ... }) return co end,
}
os = setmetatable({ clock = function() return now end }, { __index = os })
function warn(...) table.insert(M.log, "WARN " .. table.concat({ ... }, " ")) end
local function flush()
	local guard = 0
	while #deferredQueue > 0 do
		guard += 1
		assert(guard < 10000, "endless deferred loop")
		local d = table.remove(deferredQueue, 1)
		resume(d.co, unpack(d.args))
	end
end

-- ---------------------------------------------------------------- signals
local function signal()
	local s = { list = {} }
	function s:Connect(fn)
		assert(realType(fn) == "function", "Connect needs a function")
		local c = { Connected = true, fn = fn }
		function c:Disconnect() c.Connected = false end
		table.insert(s.list, c)
		return c
	end
	function s:Wait()
		local co, c = coroutine.running(), nil
		c = s:Connect(function(...) c.Connected = false schedule(now, co, { ... }) end)
		return coroutine.yield()
	end
	function s:Fire(...)
		if #s.list > 40 then                                    -- throw away what is not connected any more
			local alive = {}
			for _, c in ipairs(s.list) do if c.Connected then table.insert(alive, c) end end
			s.list = alive
		end
		for _, c in ipairs(table.clone(s.list)) do
			if c.Connected then
				if M.deferred then
					local fn, args = c.fn, { ... }
					task.defer(function() if c.Connected then fn(unpack(args)) end end)
				else
					task.spawn(c.fn, ...)
				end
			end
		end
	end
	return s
end

-- ---------------------------------------------------------------- instances
local version = 0
local data = setmetatable({}, { __mode = "k" })
local function classInfo(class, kind, key)
	local c = API.classes[class]
	while c do
		if c[kind][key] then return c[kind][key] end
		c = c.base and API.classes[c.base]
	end
	return nil
end
local function isA(class, base)
	while class do
		if class == base then return true end
		class = API.classes[class] and API.classes[class].base
	end
	return false
end

local DEFAULT = {
	Size = UDim2.new(), Position = UDim2.new(), CanvasSize = UDim2.new(0, 0, 2, 0), AnchorPoint = Vector2.new(), Visible = true, Enabled = true,
	ZIndex = 1, Scale = 1, BackgroundColor3 = Color3.fromRGB(163, 162, 165), TextColor3 = Color3.new(0, 0, 0), Color = Color3.new(0, 0, 0),
	Thickness = 1, ScrollingEnabled = true, CornerRadius = UDim.new(0, 8), Volume = 0.5, CanvasPosition = Vector2.new(), TextSize = 14,
	PaddingLeft = UDim.new(), PaddingRight = UDim.new(), PaddingTop = UDim.new(), PaddingBottom = UDim.new(), Padding = UDim.new(),
	FieldOfView = 70, Health = 100, MaxHealth = 100, CFrame = CFrame.new(), Grip = CFrame.new(), Transparency = 0,
}
local methods = {}
local function get(o, key)
	local d = data[o]
	if d.p[key] ~= nil then return d.p[key] end
	local info = classInfo(d.class, "p", key)
	if not info then return nil, false end
	if key == "Active" then return isA(d.class, "GuiButton"), true end
	if key == "Text" then return isA(d.class, "TextButton") and "Button" or "Label", true end
	if DEFAULT[key] ~= nil then return DEFAULT[key], true end
	local t = info[1]
	if t == "number" then return 0, true elseif t == "string" or string.find(t, "Content") then return "", true
	elseif t == "boolean" then return false, true end
	return nil, true
end

local function changedSignal(d, key)
	d.changed[key] = d.changed[key] or signal()
	return d.changed[key]
end
local function rawSet(o, key, value)
	local d = data[o]
	if get(o, key) == value then return end
	d.p[key] = value
	if isA(d.class, "BasePart") then                 -- two names of one place
		if key == "CFrame" then d.p.Position = value.Position elseif key == "Position" then d.p.CFrame = cf(value, (d.p.CFrame or CFrame.new()).R) end
	else
		version += 1
	end
	if d.changed[key] then d.changed[key]:Fire() end
end
M.rawSet = rawSet

local function sig(o, name)
	local d = data[o]
	d.s[name] = d.s[name] or signal()
	return d.s[name]
end
local function descendants(o, out)
	for _, c in ipairs(data[o].children) do
		table.insert(out, c)
		descendants(c, out)
	end
	return out
end
local function setParent(o, parent)
	local d = data[o]
	assert(not d.destroyed or parent == nil, "The Parent property of " .. d.p.Name .. " is locked")
	local old = d.parent
	if old == parent then return end
	if old then
		local list = data[old].children
		table.remove(list, table.find(list, o))
		sig(old, "ChildRemoved"):Fire(o)
	end
	d.parent = parent
	version += 1
	if parent then
		table.insert(data[parent].children, o)
		sig(parent, "ChildAdded"):Fire(o)
		local up = parent
		while up do
			if data[up].s.DescendantAdded then
				sig(up, "DescendantAdded"):Fire(o)
				for _, x in ipairs(descendants(o, {})) do sig(up, "DescendantAdded"):Fire(x) end
			end
			up = data[up].parent
		end
	end
end

M.keep = setmetatable({}, { __mode = "k" })            -- what only the picture needs: the props of the scene
local function cloneAll(o, twins)
	local copy = M.create(data[o].class)
	twins[o] = copy
	for k, v in pairs(data[o].p) do data[copy].p[k] = v end
	M.keep[copy] = M.keep[o]
	for k, v in pairs(data[o].attrs) do data[copy].attrs[k] = v end
	for _, c in ipairs(data[o].children) do setParent(cloneAll(c, twins), copy) end
	return copy
end
function methods.Clone(o)                -- like in Roblox: welds and PrimaryPart of a copy show parts of the copy
	local twins = {}
	local copy = cloneAll(o, twins)
	for _, twin in pairs(twins) do
		local p = data[twin].p
		for k, v in pairs(p) do if twins[v] then p[k] = twins[v] end end
	end
	return copy
end
local layoutOf
local function check(o, key, value)
	local d = data[o]
	local info = classInfo(d.class, "p", key)
	if not info then error(key .. " is not a valid member of " .. d.class .. " \"" .. d.p.Name .. "\"", 3) end
	if info[2] then error(d.class .. "." .. key .. " is read-only", 3) end
	local t, have = info[1], typeof(value)
	local ok
	if string.sub(t, 1, 5) == "Enum." then
		ok = have == "EnumItem" and "Enum." .. value.enum == t
	elseif value == nil then
		ok = string.find(t, "undefined") ~= nil
	elseif have == "Instance" then
		ok = false
		for one in string.gmatch(t, "%w+") do
			ok = ok or isA(data[value].class, one) or one == "PVInstance" and (isA(data[value].class, "BasePart") or isA(data[value].class, "Model"))
		end
	elseif t == "number" then
		ok = have == "number" and value == value
	else
		ok = have == t or (string.find(t, "Content") and have == "string")
	end
	if not ok then error(string.format("%s.%s needs %s, got %s", d.class, key, t, have), 3) end
end

M.badSounds = {}                                        -- numbers of tracks that do not load
Inst.__index = function(o, key)
	local d = data[o]
	if key == "Parent" then return d.parent end
	if key == "ClassName" then return d.class end
	if key == "ViewportSize" then return Vector2.new(M.screen.w, M.screen.h) end
	if key == "AbsoluteSize" or key == "AbsolutePosition" then
		local box = layoutOf(o)
		return key == "AbsoluteSize" and Vector2.new(box.w, box.h) or Vector2.new(box.x, box.y)
	end
	if d.class == "Sound" then                              -- a track is 100 seconds long
		local id = string.match(get(o, "SoundId") or "", "%d+$")
		local good = id ~= nil and not M.badSounds[tonumber(id)]
		local at = d.from and math.min(100, now - d.from) or 0
		if key == "IsLoaded" then return good elseif key == "TimeLength" then return good and 100 or 0
		elseif key == "TimePosition" then return at elseif key == "Playing" then return d.plays == true and at < 100
		elseif key == "Play" then return function() d.plays = true M.played = M.played or {} table.insert(M.played, tonumber(id)) end
		elseif key == "Stop" then return function() d.plays = false end end
	end
	local v, exists = get(o, key)
	if v ~= nil or exists then return v end
	if classInfo(d.class, "e", key) or key == "MouseButton1Click" then return sig(o, key) end
	if d.methods and d.methods[key] then return d.methods[key] end
	if methods[key] then return methods[key] end
	local child = methods.FindFirstChild(o, key)
	if child then return child end
	error(tostring(key) .. " is not a valid member of " .. d.class .. " \"" .. d.p.Name .. "\"", 2)
end
Inst.__newindex = function(o, key, value)
	if key == "OnServerInvoke" or key == "ProcessReceipt" then data[o].invoke = value return end
	if data[o].class == "Sound" and key == "TimePosition" then data[o].from = now - value return end
	check(o, key, value)
	if key == "Health" and data[o].class == "Humanoid" then methods.life(o, value) return end
	if key == "Parent" then setParent(o, value) else rawSet(o, key, value) end
end
Inst.__tostring = function(o) return data[o].p.Name end

local function create(class, name, parent)
	assert(API.classes[class], "unknown class " .. tostring(class))
	local o = setmetatable({}, Inst)
	data[o] = { class = class, p = { Name = name or class }, children = {}, s = {}, changed = {}, attrs = {}, attrSignals = {} }
	if class == "RemoteEvent" or class == "UnreliableRemoteEvent" then M.remote(o) elseif class == "TeleportOptions" then data[o].methods = { SetTeleportData = function(_, t) data[o].sent = t end } end
	if class == "Camera" then
		data[o].methods = {
			WorldToViewportPoint = function(_, p)
				local size, q = M.screen, get(o, "CFrame"):PointToObjectSpace(p)
				local k = size.h / 2 / math.tan(math.rad(get(o, "FieldOfView")) / 2)
				local z = -q.Z
				if math.abs(z) < 1e-3 then z = 1e-3 end
				local x, y = size.w / 2 + q.X / z * k, size.h / 2 - q.Y / z * k
				return Vector3.new(x, y, z), z > 0 and x >= 0 and y >= 0 and x <= size.w and y <= size.h
			end,
			ViewportPointToRay = function(_, x, y)
				local size, c = M.screen, get(o, "CFrame")
				local k = size.h / 2 / math.tan(math.rad(get(o, "FieldOfView")) / 2)
				return { Origin = c.Position, Direction = c:VectorToWorldSpace(Vector3.new((x - size.w / 2) / k, (size.h / 2 - y) / k, -1)).Unit }
			end,
		}
	end
	if parent then setParent(o, parent) end
	return o
end
M.create = create
Instance = { new = function(class, parent)
	for _, bad in { "GuiObject", "Player", "Workspace", "Light" } do assert(class ~= bad, "cannot create " .. class) end
	return create(class, nil, parent)
end }

function methods.IsA(o, class) return isA(data[o].class, class) end
function methods.GetChildren(o) return table.clone(data[o].children) end
function methods.GetDescendants(o) return descendants(o, {}) end
function methods.FindFirstChild(o, name, deep)
	for _, c in ipairs(deep and descendants(o, {}) or data[o].children) do if data[c].p.Name == name then return c end end
	return nil
end
function methods.FindFirstChildOfClass(o, class)
	for _, c in ipairs(data[o].children) do if data[c].class == class then return c end end
	return nil
end
function methods.life(h, value)                              -- health; at zero the character dies and comes again
	local before = get(h, "Health")
	value = math.clamp(value, 0, get(h, "MaxHealth"))
	rawSet(h, "Health", value)
	if value <= 0 and before > 0 then
		sig(h, "Died"):Fire()
		local character = data[h].parent
		for _, p in ipairs(methods.GetChildren(game:GetService("Players"))) do
			if p.Character == character and M.respawn then
				task.delay(5, function() if p.Parent and p.Character == character then M.load(p) end end)
			end
		end
	end
end
function methods.IsDescendantOf(o, root)
	local p = data[o].parent
	while p do if p == root then return true end p = data[p].parent end
	return false
end
function methods.FindFirstChildWhichIsA(o, class, deep)
	for _, c in ipairs(deep and descendants(o, {}) or data[o].children) do if isA(data[c].class, class) then return c end end
	return nil
end
function methods.FindFirstAncestor(o, name)
	local p = data[o].parent
	while p do if data[p].p.Name == name then return p end p = data[p].parent end
	return nil
end
function methods.FindFirstAncestorWhichIsA(o, class)
	local p = data[o].parent
	while p do if isA(data[p].class, class) then return p end p = data[p].parent end
	return nil
end
function methods.WaitForChild(o, name, timeout)
	local limit = now + (timeout or 30)
	while true do
		local c = methods.FindFirstChild(o, name)
		if c then return c end
		if now >= limit then
			if not timeout then error("Infinite yield possible on WaitForChild " .. name) end
			return nil
		end
		task.wait(0.05)
	end
end
function methods.ClearAllChildren(o) for _, c in ipairs(table.clone(data[o].children)) do methods.Destroy(c) end end
function methods.Destroy(o)
	setParent(o, nil)
	data[o].destroyed = true
	methods.ClearAllChildren(o)
end
function methods.GetPropertyChangedSignal(o, key)
	assert(classInfo(data[o].class, "p", key), key .. " is not a property of " .. data[o].class)
	return changedSignal(data[o], key)
end
function methods.GetAttribute(o, k) return data[o].attrs[k] end
function methods.PivotTo(o, c)
	local root = methods.FindFirstChild(o, "HumanoidRootPart")
	rawSet(root, "CFrame", c)
	M.solve(o)
end
function methods.SetAttribute(o, k, v)
	assert(v == nil or ({ string = 1, number = 1, boolean = 1 })[realType(v)], "bad attribute " .. k)
	assert(v == v, "NaN in the attribute " .. k)
	if data[o].attrs[k] ~= v then
		data[o].attrs[k] = v
		if data[o].attrSignals[k] then data[o].attrSignals[k]:Fire() end
		if data[o].s.AttributeChanged then data[o].s.AttributeChanged:Fire(k) end
	end
end
function methods.GetAttributeChangedSignal(o, k)
	data[o].attrSignals[k] = data[o].attrSignals[k] or signal()
	return data[o].attrSignals[k]
end

-- ---------------------------------------------------------------- services
game = create("DataModel", "Game")
data[game].methods = {}
local G = data[game].methods
function G.GetService(_, name)
	return methods.FindFirstChildOfClass(game, name) or create(name, name, game)
end
function G.IsLoaded() return true end
M.privateId, M.privateOwner = "", 0
rawSet(game, "PrivateServerId", "") rawSet(game, "PrivateServerOwnerId", 0) rawSet(game, "PlaceId", 4242)
local bindClose = {}
function G.BindToClose(_, fn) table.insert(bindClose, fn) end
workspace = create("Workspace", "Workspace", game)
M.serverTime = 20000 * 86400 + 36000                     -- ten o'clock of some day; a test may move it
RaycastParams = { new = function() return {} end }
local solidList, solidVersion = {}, -1
local solids = {}
function M.solid()                                        -- all parts that a ray can hit, with their boxes; made anew when something has changed
	table.clear(solids)
	for _, o in ipairs(descendants(workspace, {})) do
		local d = data[o]
		if d.p.CanQuery and d.p.Size and d.p.CFrame and isA(d.class, "BasePart") then table.insert(solids, o) end
	end
	return solids
end
local function hitBox(o, from, dir)                       -- the part of the way at which the ray comes in, or nil
	local c, h = data[o].p.CFrame, data[o].p.Size
	local a, b = c:PointToObjectSpace(from), rotate(turned(c.R), dir)
	local low, high = 0, 1
	for _, k in ipairs({ "X", "Y", "Z" }) do
		local p, v, s = a[k], b[k], h[k] / 2
		if math.abs(v) < 1e-9 then
			if math.abs(p) > s then return nil end
		else
			local t1, t2 = (-s - p) / v, (s - p) / v
			if t1 > t2 then t1, t2 = t2, t1 end
			low, high = math.max(low, t1), math.min(high, t2)
			if low > high then return nil end
		end
	end
	return low
end
data[workspace].methods = {
	GetServerTimeNow = function() return M.serverTime + now end,
	Raycast = function(_, from, dir, params)
		assert(typeof(from) == "Vector3" and typeof(dir) == "Vector3")
		local best, near = nil, 2
		if M.solidAt ~= now then M.solidAt = now M.solid() end
		for _, o in ipairs(solids) do
			local out = false
			for _, r in ipairs(params and params.FilterDescendantsInstances or {}) do out = out or r == o or methods.IsDescendantOf(o, r) end
			local t = not out and hitBox(o, from, dir)
			if t and t < near then best, near = o, t end
		end
		return best and { Instance = best, Position = from + dir * near, Distance = dir.Magnitude * near } or nil
	end,
}
local function service(name, m)
	local s = game:GetService(name)
	data[s].methods = m
	return s
end
M.others = {}                                             -- more players: they only exist on the server, see M.addPlayer
local Players = service("Players", { GetPlayers = function()
		local list = M.player and M.player.Parent and { M.player } or {}
		for _, p in ipairs(M.others) do table.insert(list, p) end
		return list
	end,
	GetNameFromUserIdAsync = function(_, id)
		task.wait(0.1)
		M.namesAsked = (M.namesAsked or 0) + 1
		if M.namesDown or not M.accounts[id] then error("HTTP 400") end
		return M.accounts[id]
	end,
	GetPlayerByUserId = function(_, id)
		if M.player and id == 1 then return M.player end
		for _, p in ipairs(M.others) do if data[p].p.UserId == id then return p end end
		return nil
	end })
M.input = { last = Enum.UserInputType.None }
local UIS = service("UserInputService", { GetLastInputType = function() return M.input.last end,
	GetMouseLocation = function() return M.mouseAt or Vector2.new(M.screen.w / 2, M.screen.h / 2) end })
M.frame = {}                                              -- functions of every frame, ordered by priority
service("RunService", {
	IsStudio = function() return M.studio == true end,
	UnbindFromRenderStep = function(_, name) for i = #M.frame, 1, -1 do if M.frame[i].name == name then table.remove(M.frame, i) end end end,
	BindToRenderStep = function(_, name, priority, fn) table.insert(M.frame, { name = name, priority = priority, fn = fn }) end,
})
M.trips, M.tripFails = {}, 0                              -- calls of TeleportAsync; how many of the next ones fail
service("TeleportService", { TeleportAsync = function(_, place, list, options)
	task.wait(0.2)
	assert(realType(place) == "number" and #list >= 1 and #list <= 50 and (not options or options.ClassName == "TeleportOptions"))
	if M.tripFails > 0 then M.tripFails -= 1 error("HTTP 500 teleport") end
	table.insert(M.trips, { place = place, list = table.clone(list), reserve = options and options.ShouldReserveServer, data = options and data[options].sent })
end })

service("StarterGui", { SetCoreGuiEnabled = function(_, kind, on) assert(kind.enum == "CoreGuiType" and on == false) M.core = M.core or {} M.core[kind.Name] = on end })
-- the saves: what goes in must be plain data
M.kept, M.storeDown = {}, false
local function plain(v, way)
	local t = typeof(v)
	if t == "table" then
		local out, n, words = {}, 0, 0
		for k, x in pairs(v) do
			if realType(k) == "number" then n += 1 else words += 1 assert(realType(k) == "string", "a key of the save " .. way) end
			out[k] = plain(x, way .. "." .. tostring(k))
		end
		assert(n == 0 or words == 0 and n == #v, "a mixed table in the save: " .. way)
		return out
	end
	assert(t == "string" or t == "boolean" or t == "number" and v == v and math.abs(v) < 1e300, "the save cannot keep " .. t .. " " .. way)
	return v
end
service("DataStoreService", { GetDataStore = function(_, name)
	return {
		GetAsync = function(_, key) task.wait(0.1) if M.storeDown then error("HTTP 502 store") end return M.kept[name .. "/" .. key] and plain(M.kept[name .. "/" .. key], "") end,
		SetAsync = function(_, key, value) task.wait(0.1) if M.storeDown then error("HTTP 502 store") end M.kept[name .. "/" .. key] = plain(value, "") M.writes = (M.writes or 0) + 1 end,
	}
end })

-- tweens
local tweens = {}
local function mix(a, b, t)
	local k = typeof(a)
	if k == "number" then return a + (b - a) * t end
	if k == "Color3" then return Color3.new(mix(a.R, b.R, t), mix(a.G, b.G, t), mix(a.B, b.B, t)) end
	if k == "UDim2" then
		return UDim2.new(mix(a.X.Scale, b.X.Scale, t), mix(a.X.Offset, b.X.Offset, t), mix(a.Y.Scale, b.Y.Scale, t), mix(a.Y.Offset, b.Y.Offset, t))
	end
	if k == "Vector3" then return a:Lerp(b, t) end
	error("cannot tween " .. k)
end
service("TweenService", { Create = function(_, o, info, props)
	for k, v in pairs(props) do check(o, k, v) assert(({ number = 1, Color3 = 1, UDim2 = 1, Vector3 = 1 })[typeof(v)], "cannot tween " .. k) end
	local t = { o = o, info = info, props = props }
	function t:Play()
		t.start, t.from = now, {}
		for k in pairs(props) do
			t.from[k] = get(o, k)
			for _, other in ipairs(tweens) do if other.o == o then other.stopped = other.stopped or {} other.stopped[k] = true end end
		end
		table.insert(tweens, t)
	end
	function t:Cancel() t.cancelled = true end
	return t
end })
local function stepTweens()
	for i = #tweens, 1, -1 do
		local t = tweens[i]
		local a = t.info.Time <= 0 and 1 or math.min((now - t.start) / t.info.Time, 1)
		if t.cancelled then a = 1 else
			for k, to in pairs(t.props) do
				if not (t.stopped and t.stopped[k]) then rawSet(t.o, k, a >= 1 and to or mix(t.from[k], to, 1 - (1 - a) ^ 2)) end
			end
		end
		if a >= 1 then table.remove(tweens, i) end
	end
end

-- time
function M.step(seconds)
	flush()
	local stop = now + (seconds or 0)
	repeat
		now = math.min(now + (M.dt or 1 / 60), math.max(stop, now))
		local due = {}
		for i = #queue, 1, -1 do if queue[i].at <= now + 1e-9 then table.insert(due, table.remove(queue, i)) end end
		table.sort(due, function(a, b) return a.at == b.at and a.seq < b.seq or a.at < b.at end)
		for _, d in ipairs(due) do resume(d.co, unpack(d.args)) flush() end
		stepTweens()
		table.sort(M.frame, function(a, b) return a.priority < b.priority end)
		for _, f in ipairs(M.frame) do
			if M.camera then M.camera() end
			local ok, message = pcall(f.fn, M.dt or 1 / 60)
			if not ok then fail(coroutine.running(), message) end
		end
		flush()
	until now >= stop - 1e-9
end

-- ---------------------------------------------------------------- UI layout
local TOP = 58                         -- height of the Roblox top bar
M.screen = { w = 1280, h = 720 }
local cache, cacheVersion = {}, -1

local function childOfClass(o, class) return methods.FindFirstChildOfClass(o, class) end
-- rough width of a line of text in pixels without scale
local function textWidth(o)
	local n = 0
	for _, code in utf8.codes(get(o, "Text")) do
		local c = utf8.char(code)
		n += (c == " " or c == "." or c == ",") and 0.32 or (c == "(" or c == ")") and 0.42 or string.find(c, "%u") and 0.98 or 0.74
	end
	return n * get(o, "TextSize") * 0.94
end
local function place(o, px, py, pw, ph, total, force)
	-- parent box (already without padding) and the total UIScale of the parent
	local ui = childOfClass(o, "UIScale")
	local s = ui and get(ui, "Scale") or 1
	local size, pos, anchor = get(o, "Size"), get(o, "Position"), get(o, "AnchorPoint")
	local w, h, x, y
	if force and force.w then w, h = force.w * s, force.h * s else
		local yy = (get(o, "SizeConstraint") or {}).Name == "RelativeYY"
		w = (size.X.Scale * (yy and ph or pw) + size.X.Offset * total) * s
		h = (size.Y.Scale * ph + size.Y.Offset * total) * s
		if (get(o, "AutomaticSize") or {}).Name == "X" then w = math.max(w, textWidth(o) * total * s) end
	end
	local most = childOfClass(o, "UISizeConstraint")
	if most then w, h = math.min(w, get(most, "MaxSize").X * total * s), math.min(h, get(most, "MaxSize").Y * total * s) end
	if force then x, y = force.x, force.y else
		x = px + pos.X.Scale * pw + pos.X.Offset * total - anchor.X * w
		y = py + pos.Y.Scale * ph + pos.Y.Offset * total - anchor.Y * h
	end
	cache[o] = { x = x, y = y, w = w, h = h, s = total * s }
	return cache[o]
end
local function arrange(o, box)
	local x, y, w, h, s = box.x, box.y, box.w, box.h, box.s
	if methods.IsA(o, "ScrollingFrame") then
		local canvas = get(o, "CanvasSize")
		box.canvas = canvas.Y.Scale * h + canvas.Y.Offset * s
		box.scroll = math.clamp(get(o, "CanvasPosition").Y, 0, math.max(0, box.canvas - h))
		y -= box.scroll
	end
	local pad = childOfClass(o, "UIPadding")
	if pad then
		local l, t = get(pad, "PaddingLeft").Offset * s, get(pad, "PaddingTop").Offset * s
		x += l y += t
		w -= l + get(pad, "PaddingRight").Offset * s
		h -= t + get(pad, "PaddingBottom").Offset * s
	end
	local list, grid = childOfClass(o, "UIListLayout"), childOfClass(o, "UIGridLayout")
	local kids = {}
	for i, c in ipairs(data[o].children) do if methods.IsA(c, "GuiObject") then table.insert(kids, { c, i }) end end
	if list or grid then
		table.sort(kids, function(a, b)
			local p, q = get(a[1], "LayoutOrder"), get(b[1], "LayoutOrder")
			return p == q and a[2] < b[2] or p < q
		end)
	end
	local cx, cy, column = x, y, 0
	for _, kid in ipairs(kids) do
		local c = kid[1]
		if list then
			local cb = place(c, x, y, w, h, s, { x = cx, y = cy })
			if (get(list, "VerticalAlignment") or {}).Name == "Center" and get(list, "FillDirection").Name == "Horizontal" then cb.y = y + (h - cb.h) / 2 end
			if get(c, "Visible") then
				local gap = get(list, "Padding").Offset * s
				if get(list, "FillDirection").Name == "Horizontal" then cx += cb.w + gap else cy += cb.h + gap end
			end
		elseif grid and get(c, "Visible") then
			local cell, gap = get(grid, "CellSize"), get(grid, "CellPadding")
			local cw, ch, gx, gy = cell.X.Offset * s, cell.Y.Offset * s, gap.X.Offset * s, gap.Y.Offset * s
			local columns = math.max(1, math.floor((w + gx) / (cw + gx) + 1e-6))
			place(c, x, y, w, h, s, { x = x + (column % columns) * (cw + gx), y = y + math.floor(column / columns) * (ch + gy), w = cw, h = ch })
			column += 1
		else
			place(c, x, y, w, h, s)
		end
		arrange(c, cache[c])
	end
	if column > 0 or list then box.content = list and cy - y or 0 end
end
local function relayout()
	if cacheVersion == version then return end
	cache = {}
	for _, gui in ipairs(data[M.playerGui].children) do
		if data[gui].class == "ScreenGui" then
			local bar = (get(gui, "ScreenInsets") or {}).Name == "TopbarSafeInsets"      -- to the right of the Roblox menu and chat
			cache[gui] = get(gui, "IgnoreGuiInset") and { x = 0, y = -TOP, w = M.screen.w, h = M.screen.h, s = 1 } or bar and { x = 164, y = -TOP, w = M.screen.w - 164, h = TOP, s = 1 } or { x = 0, y = 0, w = M.screen.w, h = M.screen.h - TOP, s = 1 }
			arrange(gui, cache[gui])
		end
	end
	cacheVersion = version
end
layoutOf = function(o)
	if M.playerGui then relayout() end
	return cache[o] or { x = 0, y = 0, w = 0, h = 0, s = 1 }
end
M.box = function(o) return layoutOf(o) end

local function ordered(o)
	local kids = {}
	for i, c in ipairs(data[o].children) do if methods.IsA(c, "GuiObject") then table.insert(kids, { c, get(c, "ZIndex"), i }) end end
	table.sort(kids, function(a, b) return a[2] == b[2] and a[3] < b[3] or a[2] < b[2] end)
	return kids
end
-- visits every visible GuiObject in drawing order
local function draw(fn)
	relayout()
	local guis = {}
	for _, g in ipairs(data[M.playerGui].children) do if data[g].class == "ScreenGui" and get(g, "Enabled") then table.insert(guis, g) end end
	table.sort(guis, function(a, b) return get(a, "DisplayOrder") < get(b, "DisplayOrder") end)
	local function visit(o, clip, turns)                   -- turns: the rotated frames around this object, the nearest first
		for _, k in ipairs(ordered(o)) do
			local c = k[1]
			if get(c, "Visible") then
				fn(c, cache[c], clip, turns)
				local inner, rotation = turns, get(c, "Rotation")
				if rotation ~= 0 then
					inner = table.clone(turns)
					table.insert(inner, 1, { cache[c].x + cache[c].w / 2, cache[c].y + cache[c].h / 2, rotation })
				end
				visit(c, methods.IsA(c, "ScrollingFrame") and cache[c] or clip, inner)
			end
		end
	end
	for _, g in ipairs(guis) do visit(g, nil, {}) end
end
M.draw = draw
M.get = get
M.data = data

-- ---------------------------------------------------------------- input
function M.topAt(x, y)
	local top = nil
	draw(function(o, b, clip)
		if get(o, "Active") and x >= b.x and x <= b.x + b.w and y >= b.y and y <= b.y + b.h
			and (not clip or (x >= clip.x and x <= clip.x + clip.w and y >= clip.y and y <= clip.y + clip.h)) then
			top = o
		end
	end)
	return top
end
local function newInput(kind, x, y, key)
	return { UserInputType = kind, KeyCode = key or "none", Position = Vector3.new(x, y, 0) }
end
function M.press(x, y)
	local touch = M.touch
	local kind = touch and Enum.UserInputType.Touch or Enum.UserInputType.MouseButton1
	M.input.last = kind
	local o = M.topAt(x, y)
	local input = newInput(kind, x, y)
	if o then
		sig(o, "MouseEnter"):Fire(x, y)
		sig(o, "InputBegan"):Fire(input)
	end
	sig(UIS, "InputBegan"):Fire(input, o ~= nil)
	M.step(0.05)
	return { o = o, input = input, touch = touch }
end
function M.drag(p, x, y)
	if p.touch then
		p.input.Position = Vector3.new(x, y, 0)
		sig(UIS, "InputChanged"):Fire(p.input, true)
	else
		sig(UIS, "InputChanged"):Fire(newInput(Enum.UserInputType.MouseMovement, x, y), true)
	end
	M.step(0.02)
end
function M.release(p, x, y)
	local o = M.topAt(x, y)
	if p.o then sig(p.o, "InputEnded"):Fire(p.input) end
	sig(UIS, "InputEnded"):Fire(p.input, true)
	if p.o and o == p.o and methods.IsA(o, "GuiButton") then sig(o, "Activated"):Fire(p.input, 1) end
	if p.o and p.touch then sig(p.o, "MouseLeave"):Fire(x, y) end
	M.step(0.05)
end
function M.center(o)
	local b = layoutOf(o)
	return b.x + b.w / 2, b.y + b.h / 2
end
-- presses the middle of the object; fails when something else covers it
function M.click(o)
	local x, y = M.center(o)
	local top = M.topAt(x, y)
	if top ~= o then
		error(string.format("%s is covered by %s", methods.path(o), top and methods.path(top) or "nothing (hidden?)"), 2)
	end
	local p = M.press(x, y)
	M.release(p, x, y)
	if not M.touch then sig(o, "MouseLeave"):Fire(x, y) end
	M.step(0.4)
end
function M.key(name, processed)
	M.input.last = Enum.UserInputType.Keyboard
	sig(UIS, "InputBegan"):Fire(newInput(Enum.UserInputType.Keyboard, 0, 0, Enum.KeyCode[name]), processed or false)
	M.step(0.4)
end
-- a key that is held down or let go
function M.hold(name, down)
	M.input.last = Enum.UserInputType.Keyboard
	sig(UIS, down and "InputBegan" or "InputEnded"):Fire(newInput(Enum.UserInputType.Keyboard, 0, 0, Enum.KeyCode[name]), false)
end
function methods.path(o)
	local s = data[o].p.Name
	local p = data[o].parent
	while p and p ~= M.playerGui and p ~= game do s = data[p].p.Name .. "." .. s p = data[p].parent end
	return s
end
M.path = methods.path

-- ---------------------------------------------------------------- the player
local function humanoidFor(character, player)
	local h = create("Humanoid", "Humanoid")
	rawSet(h, "WalkSpeed", 16) rawSet(h, "MoveDirection", Vector3.zero) rawSet(h, "FloorMaterial", Enum.Material.Plastic)
	data[h].methods = {
		TakeDamage = function(_, n) assert(n >= 0) methods.life(h, get(h, "Health") - n) end,
		EquipTool = function(_, tool)
			assert(typeof(tool) == "Instance" and tool:IsA("Tool"))
			for _, t in ipairs(character:GetChildren()) do if t:IsA("Tool") and t ~= tool then setParent(t, player.Backpack) end end
			setParent(tool, character)
		end,
		UnequipTools = function()
			for _, t in ipairs(character:GetChildren()) do if t:IsA("Tool") then setParent(t, player.Backpack) end end
		end,
	}
	return h
end
-- bodies: part, size, the part it hangs on, joint, C0, C1, turn of both around Y (R6)
local function v(x, y, z) return Vector3.new(x, y, z) end
local R15, R6 = {
	{ "LowerTorso", v(2, 0.4, 1), "HumanoidRootPart", "Root", v(0, -1, 0), v(0, -0.2, 0) }, { "UpperTorso", v(2, 1.6, 1), "LowerTorso", "Waist", v(0, 0.2, 0), v(0, -0.8, 0) },
	{ "Head", v(1.2, 1.2, 1.2), "UpperTorso", "Neck", v(0, 0.8, 0), v(0, -0.5, 0) },
}, {
	{ "Torso", v(2, 2, 1), "HumanoidRootPart", "RootJoint", v(0, 0, 0), v(0, 0, 0) }, { "Head", v(1.2, 1.2, 1.2), "Torso", "Neck", v(0, 1, 0), v(0, -0.5, 0) },
}
for side, s in pairs({ Right = 1, Left = -1 }) do
	for _, j in ipairs({
		{ "UpperArm", v(1, 1.17, 1), "UpperTorso", "Shoulder", v(s, 0.563, 0), v(-0.5 * s, 0.394, 0) }, { "LowerArm", v(1, 1.05, 1), side .. "UpperArm", "Elbow", v(0, -0.334, 0), v(0, 0.259, 0) },
		{ "Hand", v(1, 0.3, 1), side .. "LowerArm", "Wrist", v(0, -0.547, 0), v(0, 0.125, 0) },
		{ "UpperLeg", v(1, 1.22, 1), "LowerTorso", "Hip", v(0.5 * s, -0.2, 0), v(0, 0.421, 0) }, { "LowerLeg", v(1, 1.19, 1), side .. "UpperLeg", "Knee", v(0, -0.401, 0), v(0, 0.379, 0) },
		{ "Foot", v(1, 0.3, 1), side .. "LowerLeg", "Ankle", v(0, -0.547, 0), v(0, 0.102, 0) },
	}) do
		table.insert(R15, { side .. j[1], j[2], j[3], side .. j[4], j[5], j[6] })
	end
	table.insert(R6, { side .. " Arm", v(1, 2, 1), "Torso", side .. " Shoulder", v(s, 0.5, 0), v(-0.5 * s, 0.5, 0), 90 * s })
	table.insert(R6, { side .. " Leg", v(1, 2, 1), "Torso", side .. " Hip", v(s, -1, 0), v(0.5 * s, 1, 0), 90 * s })
end
-- moves the parts of a character or of a pet by its joints, like the physics of Roblox
function M.solve(model)
	for _, joint in ipairs(descendants(model, {})) do
		local d = data[joint]
		if (d.class == "Motor6D" or d.class == "Weld") and d.p.Part0 and d.p.Part1 then
			local c = get(d.p.Part0, "CFrame") * (d.p.C0 or CFrame.new())
			if d.p.Transform then c = c * d.p.Transform end
			rawSet(d.p.Part1, "CFrame", c * (d.p.C1 or CFrame.new()):Inverse())
		end
	end
end
function M.spawnCharacter(z, tools, player, place)
	player = player or M.player
	if player.Character then
		local old = player.Character
		rawSet(player, "Character", nil)
		old:Destroy()
	end
	local bag = player:FindFirstChildOfClass("Backpack")
	if bag then bag:Destroy() end
	bag = create("Backpack", "Backpack", player)
	for _, t in ipairs(tools or {}) do M.tool(t[1], t[2], t[3]) end
	local character = create("Model", player.Name)
	local root = create("Part", "HumanoidRootPart", character)
	rawSet(root, "CFrame", place or CFrame.lookAt(Vector3.new(0, 3, z), Vector3.new(0, 3, z + 1)))
	for _, j in ipairs(M.r6 and R6 or R15) do
		local part = create("Part", j[1], character)
		rawSet(part, "Size", j[2])
		local motor = create("Motor6D", j[4], part)
		rawSet(motor, "Part0", character[j[3]]) rawSet(motor, "Part1", part)
		rawSet(motor, "C0", CFrame.new(j[5]) * CFrame.Angles(0, math.rad(j[7] or 0), 0)) rawSet(motor, "C1", CFrame.new(j[6]) * CFrame.Angles(0, math.rad(j[7] or 0), 0))
		if M.r6 then setParent(motor, j[4] == "RootJoint" and root or character.Torso) end
	end
	M.solve(character)
	setParent(humanoidFor(character, player), character)
	setParent(character, workspace)
	rawSet(player, "Character", character)
	sig(player, "CharacterAdded"):Fire(character)
	return character
end
function M.load(p)                                        -- LoadCharacter: on the spawn
	local at = nil
	for _, o in ipairs(descendants(workspace, {})) do if data[o].class == "SpawnLocation" then at = get(o, "CFrame") break end end
	M.spawnCharacter(0, {}, p, (at or CFrame.new()) * CFrame.new(0, 3.2, 0))
end
-- a prompt near a player, as if the key was pressed
function M.prompt(p, name, from)
	local root = p.Character.HumanoidRootPart
	local best, near, all = nil, 1e9, {}
	for _, o in ipairs(descendants(from or workspace, {})) do
		if data[o].class == "ProximityPrompt" and (get(o, "ActionText") == name or data[o].p.Name == name or get(o, "ObjectText") == name) and data[o].p.Enabled ~= false then
			local d = (get(data[o].parent, "CFrame").Position - root.Position).Magnitude
			if d < near then best, near = o, d end
		end
	end
	if not best or near > (data[best].p.MaxActivationDistance or 10) then return false, near end
	sig(best, "Triggered"):Fire(p)
	M.step(0.15)
	return true, near
end
M.sig = function(o, name) return sig(o, name) end
M.friends, M.friendsDown = {}, false                    -- "1-2" = true
M.told = {}                                               -- messages for the other players: { player, name, ... }
local function friendly(p)
	data[p].methods = data[p].methods or {}
	data[p].methods.LoadCharacter = function() M.load(p) end
	data[p].methods.GetJoinData = function() return { TeleportData = M.joinData and M.joinData[data[p].p.UserId] } end
	data[p].methods.IsFriendsWithAsync = function(_, id)
		task.wait(0.05)
		if M.friendsDown then error("HTTP 500") end
		local a, b = math.min(id, data[p].p.UserId), math.max(id, data[p].p.UserId)
		return M.friends[a .. "-" .. b] == true
	end
end
function M.join()
	local p = create("Player", "TestPlayer", Players)
	rawSet(p, "UserId", 1)
	rawSet(p, "DisplayName", "Игрок")
	M.player = p
	M.mouse = { Hit = CFrame.new(0, 0, 0) }
	data[p].methods = { GetMouse = function() return M.mouse end }
	friendly(p)
	rawSet(Players, "LocalPlayer", p)
	M.playerGui = create("PlayerGui", "PlayerGui", p)
	sig(Players, "PlayerAdded"):Fire(p)
end
function M.addPlayer(name, id, z)
	local p = create("Player", name, Players)
	rawSet(p, "UserId", id) rawSet(p, "DisplayName", name)
	friendly(p)
	table.insert(M.others, p)
	M.spawnCharacter(z or -168, {}, p)
	sig(Players, "PlayerAdded"):Fire(p)
	return p
end
function M.removePlayer(p)
	table.remove(M.others, table.find(M.others, p))
	setParent(p, nil)
	sig(Players, "PlayerRemoving"):Fire(p)
end
function M.leave()
	local p = M.player
	setParent(p, nil)
	sig(Players, "PlayerRemoving"):Fire(p)
end
function M.close() for _, fn in ipairs(bindClose) do task.spawn(fn) end end
function M.device(w, h, touch)
	M.touch = touch
	rawSet(UIS, "TouchEnabled", touch)
	rawSet(UIS, "MouseEnabled", not touch)
	rawSet(UIS, "KeyboardEnabled", not touch)
	M.screen = { w = w, h = h }
	version += 1
	if M.playerGui then
		for _, g in ipairs(data[M.playerGui].children) do if data[g].changed.AbsoluteSize then data[g].changed.AbsoluteSize:Fire() end end
	end
end
-- remotes: both sides live here
local function copy(v) return realType(v) == "table" and not getmetatable(v) and table.clone(v) or v end
M.sent, M.messages = 0, {}
function M.wish(p, ...) sig(game:GetService("ReplicatedStorage").Bunker.Party, "OnServerEvent"):Fire(p, ...) end      -- what another player sends
local function remote(ev)
	data[ev].methods = {
		FireServer = function(_, ...)
			local args = table.pack(...)
			M.sent += 1
			task.delay(0.05, function() sig(ev, "OnServerEvent"):Fire(M.player, unpack(args, 1, args.n)) end)
		end,
		FireClient = function(_, p, ...)
			assert(typeof(p) == "Instance" and data[p].class == "Player")
			table.insert(M.messages, { p, ... })
			if #M.messages > 6000 then M.messages = table.move(M.messages, 3000, #M.messages, 1, {}) end
			local args = table.pack(...)
			if p == M.player then task.delay(0.05, function() sig(ev, "OnClientEvent"):Fire(unpack(args, 1, args.n)) end) end
		end,
		FireAllClients = function(_, ...)
			table.insert(M.messages, { "all", ... })
			local args = table.pack(...)
			if M.player and M.player.Parent and #sig(ev, "OnClientEvent").list > 0 then task.delay(0.05, function() sig(ev, "OnClientEvent"):Fire(unpack(args, 1, args.n)) end) end
		end,
	}
end
M.remote = remote

-- ---------------------------------------------------------------- dump for the picture
local function num(v) return string.format("%.3f", v) end
local function str(s) return '"' .. string.gsub(string.gsub(string.gsub(s, "\\", "\\\\"), '"', '\\"'), "\n", "\\n") .. '"' end
local function rgb(c) return string.format('"%d,%d,%d"', math.round(c.R * 255), math.round(c.G * 255), math.round(c.B * 255)) end
local function list(...)
	local out = {}
	for i, v in ipairs({ ... }) do out[i] = string.format("%.4f", v) end
	return "[" .. table.concat(out, ",") .. "]"
end
local function matrix(c) return "[" .. list(unpack(c.R[1])) .. "," .. list(unpack(c.R[2])) .. "," .. list(unpack(c.R[3])) .. "]" end
local function color255(c) return list(c.R * 255, c.G * 255, c.B * 255) end
function M.viewport(o)
	local cam, parts = get(o, "CurrentCamera"), {}
	for _, p in ipairs(data[o].children) do
		if methods.IsA(p, "BasePart") then
			local size, c = get(p, "Size"), get(p, "CFrame")
			local shape = data[p].class == "WedgePart" and "Wedge" or data[p].p.Shape and (data[p].p.Shape.Name == "Ball" and "Ball" or data[p].p.Shape.Name == "Cylinder" and "Cylinder") or "Block"
			table.insert(parts, string.format('{"shape":"%s","neon":%s,"size":%s,"pos":%s,"rot":%s,"color":%s}', shape, tostring((get(p, "Material") or {}).Name == "Neon"), list(size.X, size.Y, size.Z),
				list(c.Position.X, c.Position.Y, c.Position.Z), matrix(c), color255(get(p, "Color"))))
		end
	end
	local at, d = get(cam, "CFrame"), get(o, "LightDirection")
	return string.format('{"cam":{"pos":%s,"rot":%s,"fov":%s},"ambient":%s,"light":%s,"dir":%s,"parts":[%s]}', list(at.Position.X, at.Position.Y, at.Position.Z),
		matrix(at), num(get(cam, "FieldOfView")), color255(get(o, "Ambient")), color255(get(o, "LightColor")), list(d.X, d.Y, d.Z), table.concat(parts, ","))
end
function M.dump()
	local out = {}
	draw(function(o, b, clip, turns)
		local class = data[o].class
		local cx, cy, rotation = b.x + b.w / 2, b.y + b.h / 2, get(o, "Rotation")
		for _, t in ipairs(turns) do
			local a, dx, dy = math.rad(t[3]), cx - t[1], cy - t[2]
			cx, cy, rotation = t[1] + dx * math.cos(a) - dy * math.sin(a), t[2] + dx * math.sin(a) + dy * math.cos(a), rotation + t[3]
		end
		local f = { '"n":' .. str(methods.path(o)), '"x":' .. num(cx - b.w / 2), '"y":' .. num(cy - b.h / 2 + TOP), '"w":' .. num(b.w), '"h":' .. num(b.h),
			'"rot":' .. num(rotation), '"bg":' .. rgb(get(o, "BackgroundColor3")), '"bt":' .. num(get(o, "BackgroundTransparency")) }
		local corner = childOfClass(o, "UICorner")
		if corner then
			local r = get(corner, "CornerRadius")
			table.insert(f, '"r":' .. num(math.min(r.Scale * math.min(b.w, b.h) + r.Offset * b.s, math.min(b.w, b.h) / 2)))
		end
		local stroke = childOfClass(o, "UIStroke")
		if stroke and not isA(class, "TextLabel") then table.insert(f, string.format('"stroke":[%s,%s,%s]', rgb(get(stroke, "Color")), num(get(stroke, "Transparency")), num(get(stroke, "Thickness") * b.s))) end
		if clip then table.insert(f, string.format('"clip":[%s,%s,%s,%s]', num(clip.x), num(clip.y + TOP), num(clip.w), num(clip.h))) end
		local empty = class == "TextBox" and get(o, "Text") == ""         -- a field shows its hint then
		if (isA(class, "TextLabel") or class == "TextBox" or class == "TextButton") and get(o, "Text") ~= "" or empty then
			if stroke and (get(stroke, "ApplyStrokeMode") or {}).Name ~= "Border" then table.insert(f, string.format('"ink":[%s,%s,%s]', rgb(get(stroke, "Color")), num(get(stroke, "Thickness") * b.s), num(get(stroke, "Transparency")))) end
			table.insert(f, string.format('"text":%s,"tc":%s,"tt":%s,"ts":%s,"font":"%s","xa":"%s","ya":"%s","wrap":%s,"cut":%s', str(empty and get(o, "PlaceholderText") or get(o, "Text")), rgb(empty and get(o, "PlaceholderColor3") or get(o, "TextColor3")),
				num(get(o, "TextTransparency")), num(get(o, "TextSize") * b.s), string.find(get(o, "FontFace").Family, "Oswald") and "title" or "body", (get(o, "TextXAlignment") or Enum.TextXAlignment.Center).Name,
				(get(o, "TextYAlignment") or Enum.TextYAlignment.Center).Name, tostring(get(o, "TextWrapped")), tostring((get(o, "TextTruncate") or {}).Name == "AtEnd")))
		end
		local gradient = childOfClass(o, "UIGradient")
		if gradient then
			local g = get(gradient, "Color")
			assert(get(gradient, "Rotation") == 90, "the preview draws only vertical gradients")
			table.insert(f, '"grad":[' .. rgb(g.a) .. "," .. rgb(g.b) .. "]")
		end
		if class == "ViewportFrame" then table.insert(f, '"view":' .. M.viewport(o)) local tint = get(o, "ImageColor3") if tint then table.insert(f, '"dim":' .. num(tint.G)) end end
		if isA(class, "ImageLabel") then table.insert(f, '"image":' .. str(get(o, "Image"))) end
		if isA(class, "ScrollingFrame") then table.insert(f, string.format('"canvas":%s,"scroll":%s', num(b.canvas), num(b.scroll))) end
		table.insert(out, "{" .. table.concat(f, ",") .. "}")
	end)
	return "[" .. table.concat(out, ",") .. "]"
end
return M
