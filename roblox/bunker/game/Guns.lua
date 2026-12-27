--!strict
-- Shooting: finds the zombie under the cursor (on a phone the one in front), draws shots. ReplicatedStorage.Bunker.Guns
local UserInputService = game:GetService("UserInputService")
local folder = script.Parent
local Goods = require(folder:WaitForChild("Goods")) :: any
local Swarm = require(folder:WaitForChild("Swarm")) :: any
local Kit = require(folder:WaitForChild("Kit")) :: any

local Guns = {}
Guns.held = false                                              -- the button of fire is down
Guns.busy = function(): boolean                                -- a window is open
	return false
end

local player: Player
local send: (...any) -> ()
local sound: (string, Instance?) -> ()
local nextShot = 0
local kick = 0

local function weapon(): (any, number)
	local held = player:GetAttribute("Held") or 0
	local text = Kit.list(player:GetAttribute("Guns"))[held]
	if not text or text == "-" then
		return nil, 0
	end
	local id, mag = string.match(text, "([%w_]+):(%d+)")
	return Goods.Items[id or ""], tonumber(mag) or 0
end
Guns.weapon = weapon

local ignore = RaycastParams.new()
ignore.FilterType = Enum.RaycastFilterType.Exclude

local function free(from: Vector3, to: Vector3): boolean       -- no wall between
	return workspace:Raycast(from, to - from, ignore) == nil
end

-- the zombies that would be hit, the best one first, and the point of the aim
local function aim(info: any, head: Vector3, look: Vector3): ({ number }, Vector3)
	local camera = workspace.CurrentCamera
	local size = camera.ViewportSize
	local touch = UserInputService.TouchEnabled and not UserInputService.MouseEnabled
	local mouse = touch and Vector2.new(size.X / 2, size.Y * 0.45) or UserInputService:GetMouseLocation()
	local list: { { id: number, rank: number, at: Vector3 } } = {}
	for id, one in pairs(Swarm.all) do
		if not one.fall then
			local at = Vector3.new(one.x, one.kind.height * 0.62, one.z)
			local way = at - head
			local flat = Vector3.new(way.X, 0, way.Z)
			if flat.Magnitude <= info.range + one.kind.wide then
				if info.melee then
					if flat.Magnitude < 3 or flat.Unit:Dot(look) > 0.25 then
						table.insert(list, { id = id, rank = flat.Magnitude, at = at })
					end
				else
					local p, on = camera:WorldToViewportPoint(at)
					if on then
						local px = (Vector2.new(p.X, p.Y) - mouse).Magnitude
						local near = one.kind.height * 0.55 * size.Y / math.max(4, p.Z) + (touch and size.Y * 0.36 or 34)
						if px < near and (free(head, at) or free(head, Vector3.new(at.X, one.kind.height * 0.85, at.Z))) then
							table.insert(list, { id = id, rank = px + p.Z * (touch and 3 or 0.4), at = at })
						end
					end
				end
			end
		end
	end
	table.sort(list, function(a, b)
		return a.rank < b.rank
	end)
	local ids = {}
	for i = 1, math.min(#list, info.hits or 1) do
		ids[i] = list[i].id
	end
	if list[1] then
		return ids, list[1].at
	end
	local ray = camera:ViewportPointToRay(mouse.X, mouse.Y)
	local hit = workspace:Raycast(ray.Origin, ray.Direction * 300, ignore)
	return ids, hit and hit.Position or ray.Origin + ray.Direction * 200
end

local function line(from: Vector3, to: Vector3, color: Color3, wide: number)
	local d = (to - from).Magnitude
	if d < 1 then
		return
	end
	local part = Kit.make("Part", {
		Name = "Tracer", Anchored = true, CanCollide = false, CanTouch = false, CanQuery = false, CastShadow = false, Material = Enum.Material.Neon, Color = color,
		Size = Vector3.new(wide, wide, d), CFrame = CFrame.lookAt((from + to) / 2, to), Transparency = 0.2,
	}, workspace)
	Kit.tween(part, 0.12, { Transparency = 1 })
	task.delay(0.13, function()
		part:Destroy()
	end)
end
Guns.line = line

local function muzzle(character: Instance?): Vector3?
	local tool = character and character:FindFirstChildOfClass("Tool")
	local handle = tool and tool:FindFirstChild("Handle") :: BasePart?
	return handle and handle.Position + handle.CFrame.LookVector * 2 or nil
end

-- the picture and the sound of a shot; also for the other players
function Guns.show(who: Player, id: string, to: Vector3)
	local character = who.Character
	local info = Goods.Items[id]
	local from = muzzle(character)
	local tool = character and character:FindFirstChildOfClass("Tool")
	if not info or not character then
		return
	end
	sound(info.sound, tool and tool:FindFirstChild("Handle") or character:FindFirstChild("Head"))
	if info.melee then
		if tool then                                                -- the standard animation script plays this
			Kit.make("StringValue", { Name = "toolanim", Value = "Slash" }, tool)
		end
	elseif from then
		if id == "shotgun" then
			for i = -2, 2 do
				line(from, to + Vector3.new(i * 1.1, (i * 7 % 3 - 1) * 0.8, i * 0.8), Color3.fromRGB(255, 220, 140), 0.07)
			end
		else
			line(from, to, Color3.fromRGB(255, 226, 150), id == "sniper" and 0.16 or 0.09)
		end
		local flash = Kit.make("Part", {
			Name = "Flash", Shape = Enum.PartType.Ball, Anchored = true, CanCollide = false, CanTouch = false, CanQuery = false, Material = Enum.Material.Neon,
			Color = Color3.fromRGB(255, 200, 90), Size = Vector3.new(0.7, 0.7, 0.7), CFrame = CFrame.new(from),
		}, workspace)
		Kit.make("PointLight", { Color = Color3.fromRGB(255, 190, 90), Brightness = 3, Range = 16 }, flash)
		task.delay(0.05, function()
			flash:Destroy()
		end)
	end
end

local function shoot()
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local head = character and character:FindFirstChild("Head") :: BasePart?
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	local info, mag = weapon()
	local now = os.clock()
	if not humanoid or humanoid.Health <= 0 or not head or not root or not info or now < nextShot or player:GetAttribute("Reload") then
		return
	end
	nextShot = now + 1 / info.rate
	if info.mag and mag <= 0 then
		send("reload")
		nextShot = now + 0.5
		return
	end
	ignore.FilterDescendantsInstances = { character, workspace:FindFirstChild("Swarm") or character }
	local ids, at = aim(info, head.Position, root.CFrame.LookVector)
	send("fire", ids, at)
	Guns.show(player, info.id, at)
	local flat = Vector3.new(at.X, root.Position.Y, at.Z)
	if (flat - root.Position).Magnitude > 1 and (not info.melee or #ids > 0) then
		root.CFrame = CFrame.lookAt(root.Position, flat)              -- turns to the aim
	end
	kick = math.min(0.05, kick + (info.melee and 0 or 0.012))
end

function Guns.step(dt: number)
	if Guns.held and not Guns.busy() then
		shoot()
	end
	if kick > 0.0005 and workspace.CurrentCamera then
		workspace.CurrentCamera.CFrame *= CFrame.Angles(kick, 0, 0)
		kick *= math.exp(-dt * 16)
	end
end

function Guns.start(me: Player, fire: (...any) -> (), play: (string, Instance?) -> ())
	player, send, sound = me, fire, play
	UserInputService.InputBegan:Connect(function(input, used)
		if used then
			return
		end
		if input.UserInputType == Enum.UserInputType.MouseButton1 then
			Guns.held = true
		elseif input.KeyCode == Enum.KeyCode.R then
			send("reload")
		elseif input.KeyCode == Enum.KeyCode.One then
			send("hold", 1)
		elseif input.KeyCode == Enum.KeyCode.Two then
			send("hold", 2)
		end
	end)
	UserInputService.InputEnded:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 then
			Guns.held = false
		end
	end)
end

return Guns
