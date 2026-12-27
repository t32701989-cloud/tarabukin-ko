-- What the scenarios of the lobby and of the story share. M is the mock, SCENE the map, SOURCES the scripts.
M.deferred = DEFERRED
local checks, failed = 0, 0
local function ok(v, text)
	checks += 1
	if not v then failed += 1 print("FAILED " .. NAME .. ": " .. text) end
end
local function eq(a, b, text) ok(a == b, text .. ": got " .. tostring(a) .. ", need " .. tostring(b)) end

-- ---------------------------------------------------------------- the map
local PARTS = { Part = true, WedgePart = true, SpawnLocation = true }
local KEEP = M.keep                                        -- things of the map that only the picture needs
local function build(node, parent)
	local class, name, p, children = node[1], node[2], node[3], node[4]
	local o = M.create(class, name)
	if PARTS[class] then
		local a = p.at
		M.rawSet(o, "CFrame", CFrame.rows(a[1], a[2], a[3], { { a[4], a[5], a[6] }, { a[7], a[8], a[9] }, { a[10], a[11], a[12] } }))
		M.rawSet(o, "Size", Vector3.new(p.size[1], p.size[2], p.size[3]))
		M.rawSet(o, "Color", Color3.fromRGB(p.color[1], p.color[2], p.color[3]))
		M.rawSet(o, "Material", Enum.Material[p.mat])
		M.rawSet(o, "Transparency", p.t)
		M.rawSet(o, "CanCollide", p.solid) M.rawSet(o, "CanQuery", p.solid) M.rawSet(o, "Anchored", true)
		KEEP[o] = p
	elseif class == "SurfaceGui" then
		KEEP[o] = p
		for _, l in ipairs(p.labels) do
			local t = M.create("TextLabel", l.name)
			M.rawSet(t, "Text", l.text) M.rawSet(t, "TextColor3", Color3.fromRGB(l.color[1], l.color[2], l.color[3]))
			KEEP[t] = l
			t.Parent = o
		end
	elseif p.brightness then
		M.rawSet(o, "Color", Color3.fromRGB(p.color[1], p.color[2], p.color[3])) M.rawSet(o, "Brightness", p.brightness) M.rawSet(o, "Range", p.range)
		KEEP[o] = p
	end
	for _, c in ipairs(children) do build(c, o) end
	o.Parent = parent
	return o
end

local folder
local function run(name, script) return SOURCES[name](script) end
local loaded = {}
local realRequire = require
function require(o)
	if typeof(o) ~= "Instance" then return realRequire(o) end
	if loaded[o] == nil then loaded[o] = run(o.Name, o) end
	return loaded[o]
end

local function server()
	build(SCENE(), workspace)
	folder = M.create("Folder", "Bunker", game:GetService("ReplicatedStorage"))
	build(ART(), folder)
	build(STORE(), game:GetService("ServerStorage"))
	local story = M.create("Folder", "Story", game:GetService("ServerScriptService"))
	for name, where in pairs(PLACES) do
		if where == "story" then M.create("ModuleScript", name, story) elseif where == "module" then M.create("ModuleScript", name, folder) end
	end
	task.spawn(function() run("LobbyServer", M.create("Script", "LobbyServer")) end)
end
local function client(w, h, touch)
	M.device(w or 1280, h or 720, touch or false)
	local camera = M.create("Camera", "Camera", workspace)
	M.rawSet(workspace, "CurrentCamera", camera) M.rawSet(camera, "CFrame", CFrame.new(0, 8, 72))
	M.join()
	if not M.player.Character then M.spawnCharacter(58, {}) end
	for _, name in ipairs({ "LobbyClient", "StoryClient" }) do task.spawn(function() run(name, M.create("LocalScript", name)) end) end
	M.step(0.3)
end
local function gui(name) return M.playerGui[name] end
local function text(o) return M.get(o, "Text") end
local Config

-- ---------------------------------------------------------------- pictures
local function n2(v) return string.format("%.4g", v) end
local function q(s) return '"' .. string.gsub(string.gsub(string.gsub(s, "\\", "\\\\"), '"', '\\"'), "\n", "\\n") .. '"' end
local function rgb(c) return string.format("[%d,%d,%d]", c.R * 255, c.G * 255, c.B * 255) end
local function matrix(c) local r = {} for i = 1, 3 do for j = 1, 3 do table.insert(r, n2(c.R[i][j])) end end return "[" .. table.concat(r, ",") .. "]" end
local SKIN = { Color3.fromRGB(234, 184, 146), Color3.fromRGB(204, 142, 105), Color3.fromRGB(255, 204, 153), Color3.fromRGB(175, 122, 88), Color3.fromRGB(234, 184, 146), Color3.fromRGB(204, 142, 105) }
local SHIRT = { Color3.fromRGB(64, 110, 180), Color3.fromRGB(196, 70, 80), Color3.fromRGB(70, 140, 86), Color3.fromRGB(214, 150, 50), Color3.fromRGB(120, 86, 170), Color3.fromRGB(80, 90, 96) }
-- the environment of the picture: yard at night, bunker, street by day and by night
local ENV = {
	inside = '{"day":1,"bg":329482,"fog":0.004,"hemi":1.15,"hsky":11187388,"hground":5920334,"exp":1.4}',
	day = '{"day":1,"bg":11123915,"fog":0.0036,"hemi":1.9,"hsky":14674162,"hground":7829606,"sun":16772300,"sunk":2.6,"exp":1.0,"at":[%d,0,%d]}',
	night = '{"nomist":1,"bg":1580073,"fog":0.0075,"hemi":1.5,"hsky":7638974,"hground":3158328,"sun":10336742,"sunk":1.1,"exp":1.35,"at":[%d,0,%d]}',
}
local function project(p)
	local q, on = workspace.CurrentCamera:WorldToViewportPoint(p)
	return q.X, q.Y, q.Z, on
end
-- names and prices over things: BillboardGui
local function boards(list)
	for _, root in ipairs({ workspace, M.playerGui }) do
		for _, g in ipairs(root:GetDescendants()) do
			if g.ClassName == "BillboardGui" and M.get(g, "Enabled") then
				local part = M.get(g, "Adornee") or g.Parent
				local at = M.get(part, "CFrame").Position + (M.get(g, "StudsOffsetWorldSpace") or Vector3.zero)
				local x, y, z, on = project(at)
				if on and z < (M.data[g].p.MaxDistance or 1e9) then
					local size = M.get(g, "Size")
					local k = M.screen.h / 2 / math.tan(math.rad(M.get(workspace.CurrentCamera, "FieldOfView")) / 2) / z
					local w, h = size.X.Scale * k + size.X.Offset, size.Y.Scale * k + size.Y.Offset
					local function item(o, px, py, pw, ph)
						for _, c in ipairs(o:GetChildren()) do
							if c:IsA("GuiObject") and M.get(c, "Visible") then
								local cp, cs = M.get(c, "Position"), M.get(c, "Size")
								local cx, cy, cw, ch = px + cp.X.Scale * pw + cp.X.Offset, py + cp.Y.Scale * ph + cp.Y.Offset, cs.X.Scale * pw + cs.X.Offset, cs.Y.Scale * ph + cs.Y.Offset
								local label = c:IsA("TextLabel") and text(c) or ""
								local n = math.max(1, utf8.len(label))
								local font = M.get(c, "TextScaled") and math.min(ch * 0.86, cw / n / 0.5) or M.get(c, "TextSize") or 12
								local b, tc = M.get(c, "BackgroundColor3"), c:IsA("TextLabel") and M.get(c, "TextColor3") or Color3.new(1, 1, 1)
								table.insert(list, { z = z, s = string.format('{"n":"board","x":%s,"y":%s,"w":%s,"h":%s,"bg":"%d,%d,%d","bt":%s%s}', n2(cx), n2(cy), n2(cw), n2(ch), b.R * 255, b.G * 255, b.B * 255, n2(M.get(c, "BackgroundTransparency")),
									label ~= "" and string.format(',"text":%s,"tc":"%d,%d,%d","tt":0,"ts":%s,"font":"%s","xa":"Center","ink":["16,18,19",2,0]', q(label), tc.R * 255, tc.G * 255, tc.B * 255, n2(font), c.Name == "Info" and "body" or "title") or "") })
								item(c, cx, cy, cw, ch)
							end
						end
					end
					item(g, x - w / 2, y - h / 2, w, h)
				end
			end
		end
	end
end
-- the prompt of the nearest thing, drawn like the usual one of Roblox
local function prompts(list)
	local root = M.player.Character and M.player.Character.HumanoidRootPart
	local best, near = nil, 1e9
	for _, o in ipairs(root and workspace:GetDescendants() or {}) do
		if o.ClassName == "ProximityPrompt" and M.data[o].p.Enabled ~= false then
			local d = (M.get(o.Parent, "CFrame").Position - root.Position).Magnitude
			if d < near and d < (M.data[o].p.MaxActivationDistance or 10) then best, near = o, d end
		end
	end
	if best then
		local x, y, _, on = project(M.get(best.Parent, "CFrame").Position)
		if on then
			local key = M.data[best].p.KeyboardKeyCode and M.data[best].p.KeyboardKeyCode.Name or "E"
			local a, b = M.get(best, "ActionText"), M.get(best, "ObjectText")
			local w = 74 + math.max(utf8.len(a), utf8.len(b)) * 9.5
			local function add(px, py, pw, ph, bg, bt, r, label, size, tc)
				table.insert(list, { z = -1, s = string.format('{"n":"prompt","x":%s,"y":%s,"w":%s,"h":%s,"bg":"%s","bt":%s,"r":%d%s}', n2(px), n2(py), n2(pw), n2(ph), bg, n2(bt), r,
					label and string.format(',"text":%s,"tc":"%s","tt":0,"ts":%d,"font":"body","xa":"%s"', q(label), tc, size, size > 20 and "Center" or "Left") or "") })
			end
			add(x - w / 2, y - 32, w, 64, "25,25,28", 0.25, 10)
			add(x - w / 2 + 10, y - 21, 42, 42, "245,245,245", 0.05, 9, M.touch and "•" or key, 26, "30,30,30")
			add(x - w / 2 + 62, y - 24, w - 64, 20, "0,0,0", 1, 0, b, 15, "190,190,190")
			add(x - w / 2 + 62, y - 5, w - 64, 26, "0,0,0", 1, 0, a, 19, "255,255,255")
		end
	end
end
local function frame(name, pos, at, fov, noGui, env)
	if not SHOTS then return end
	local parts, lights = {}, {}
	local cam = workspace.CurrentCamera
	M.rawSet(cam, "CFrame", CFrame.lookAt(pos, at)) M.rawSet(cam, "FieldOfView", fov or 70)
	local function row(o, col, mat, t, shape, signs, shadow, refl, cf)
		local c, s = cf or M.get(o, "CFrame"), M.get(o, "Size")
		table.insert(parts, string.format('{"c":"%s","s":[%s,%s,%s],"p":[%s,%s,%s],"r":%s,"col":%s,"m":"%s","t":%s,"sh":%s,"refl":%s%s}', shape, n2(s.X), n2(s.Y), n2(s.Z),
			n2(c.Position.X), n2(c.Position.Y), n2(c.Position.Z), matrix(c), rgb(col), mat, n2(t), tostring(shadow), n2(refl or 0), signs))
	end
	local function one(o, cf)
		local p = KEEP[o] or {}
		local signs = {}
		for _, g in ipairs(o:GetChildren()) do
			if g:IsA("SurfaceGui") and KEEP[g] then
				local k, ls = KEEP[g], {}
				for _, t in ipairs(g:GetChildren()) do
					local l = KEEP[t]
					table.insert(ls, string.format('{"text":%s,"x":%s,"y":%s,"w":%s,"h":%s,"color":%s,"font":"%s","align":"%s","back":%s}', q(text(t)), n2(l.x), n2(l.y), n2(l.w), n2(l.h), rgb(M.get(t, "TextColor3")), l.font, l.align,
						l.back and string.format("[%d,%d,%d]", l.back[1], l.back[2], l.back[3]) or "null"))
				end
				table.insert(signs, string.format('{"face":"%s","glow":%s,"back":%s,"l":[%s]}', k.face, n2(k.glow), k.back and string.format("[%d,%d,%d]", k.back[1], k.back[2], k.back[3]) or "null", table.concat(ls, ",")))
			end
		end
		local tr = M.get(o, "Transparency")
		if tr < 1 or #signs > 0 then
			local form = M.data[o].p.Shape and M.data[o].p.Shape.Name or p.shape
			row(o, M.get(o, "Color"), M.get(o, "Material") and M.get(o, "Material").Name or "SmoothPlastic", tr, o.ClassName == "WedgePart" and "W" or form == "Ball" and "S" or form == "Cylinder" and "C" or "B",
				#signs > 0 and ',"signs":[' .. table.concat(signs, ",") .. "]" or "", p.shadow == true and tr == 0, p.refl, cf)
		end
	end
	local swarm = workspace:FindFirstChild("Swarm")
	if swarm then M.solve(swarm) end
	for _, root in ipairs(workspace:GetChildren()) do
		local body = root:FindFirstChildOfClass("Humanoid")
		local parts = body and {} or root:GetDescendants() if not body then table.insert(parts, root) end
		for _, o in ipairs(parts) do
			local p = KEEP[o]
			if o:IsA("BasePart") then
				one(o)
			elseif p and p.brightness and M.get(o, "Enabled") then
				local c, s = M.get(o.Parent, "CFrame"), M.get(o.Parent, "Size")
				table.insert(lights, string.format('{"k":"%s","p":[%s,%s,%s],"r":%s,"col":%s,"b":%s,"range":%s,"a":%s,"f":"%s","sh":%s}', o.ClassName, n2(c.Position.X), n2(c.Position.Y), n2(c.Position.Z), matrix(c), rgb(M.get(o, "Color")),
					n2(M.get(o, "Brightness")), n2(p.range), n2(p.angle), p.face, tostring(p.shadows)))
			end
		end
	end
	local all = { M.player }
	for _, p in ipairs(M.others) do table.insert(all, p) end
	for i, p in ipairs(all) do
		if p.Character then
			local tool = p.Character:FindFirstChildOfClass("Tool")
			if tool then                                                -- the arm is stretched forward, like with every tool
				local root = p.Character.HumanoidRootPart.CFrame
				for _, n in ipairs({ { "RightUpperArm", 0 }, { "RightLowerArm", -1 }, { "RightHand", -1.7 } }) do
					local o = p.Character:FindFirstChild(n[1])
					if o then M.rawSet(o, "CFrame", root * CFrame.new(1.5, 0.55, n[2] - 0.2) * CFrame.Angles(math.rad(90), 0, 0)) end
				end
				local grip = root * CFrame.new(1.5, 0.5, -2.1)
				local base = M.get(tool.Handle, "CFrame")
				for _, o in ipairs(tool:GetChildren()) do if o:IsA("BasePart") then one(o, grip * base:Inverse() * M.get(o, "CFrame")) end end
			end
			for _, o in ipairs(p.Character:GetChildren()) do
				if o:IsA("BasePart") and o.Name ~= "HumanoidRootPart" then
					local skin = o.Name == "Head" or string.find(o.Name, "Hand") or string.find(o.Name, "LowerArm")
					row(o, skin and SKIN[(i - 1) % 6 + 1] or string.find(o.Name, "Leg") and Color3.fromRGB(52, 58, 72) or string.find(o.Name, "Foot") and Color3.fromRGB(34, 34, 36) or SHIRT[(i - 1) % 6 + 1], "SmoothPlastic", 0, "B", "", true)
				end
			end
		end
	end
	local extra = {}
	if not noGui then
		boards(extra) prompts(extra)
		table.sort(extra, function(a, b) return a.z > b.z end)
	end
	for i, e in ipairs(extra) do extra[i] = e.s end
	local dump = noGui and "[]" or M.dump()
	if #extra > 0 then dump = "[" .. table.concat(extra, ",") .. (dump == "[]" and "" or ",") .. string.sub(dump, 2) end
	local light = env and ',"env":' .. string.format(ENV[env], pos.X, pos.Z) .. ',"inside":' .. tostring(env == "inside") or ""
	local screenSize = M.screen
	print(string.format('FRAME %s\t{"w":%d,"h":%d,"touch":%s,"cam":{"pos":[%s,%s,%s],"at":[%s,%s,%s],"fov":%s%s},"parts":[%s],"lights":[%s],"gui":%s}', name, screenSize.w, screenSize.h, tostring(M.touch), n2(pos.X), n2(pos.Y), n2(pos.Z),
		n2(at.X), n2(at.Y), n2(at.Z), n2(fov or 70), light, table.concat(parts, ","), table.concat(lights, ","), dump))
end
local v = Vector3.new

local SCENARIO = {}
