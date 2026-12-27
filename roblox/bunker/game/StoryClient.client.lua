--!strict
-- Puts the interface of the story together. StarterPlayer.StarterPlayerScripts.StoryClient
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterGui = game:GetService("StarterGui")
local UserInputService = game:GetService("UserInputService")

if not game:IsLoaded() then
	game.Loaded:Wait()
end
local folder = ReplicatedStorage:WaitForChild("Bunker")
while folder:GetAttribute("Mode") ~= "story" do
	folder:GetAttributeChangedSignal("Mode"):Wait()
	task.wait(0.2)                                             -- in Studio the interface of the lobby goes away first
end
local state = folder:WaitForChild("State")
local doing, saying, mob = folder:WaitForChild("Do") :: RemoteEvent, folder:WaitForChild("Say") :: RemoteEvent, folder:WaitForChild("Mob") :: UnreliableRemoteEvent
local function load(name: string): any
	return require(folder:WaitForChild(name)) :: any
end
local Kit, Goods, Builds, Ambience = load("Kit"), load("Goods"), load("Builds"), load("Ambience")
local Hud, Windows, Pads, Swarm, Guns, Sky, Guide, Detail = load("Hud"), load("Windows"), load("Pads"), load("Swarm"), load("Guns"), load("Sky"), load("Guide"), load("Detail")

local player = Players.LocalPlayer
local sound = Ambience.sound

local function send(...: any)
	doing:FireServer(...)
end
local function openMap()
	if Windows.name == "map" then
		Windows.close()
	else
		Windows.open("map")
	end
end
local asked = 0
local function home()                                          -- the second press within three seconds
	if os.clock() - asked < 3 then
		send("home")
		Hud.note("Возвращаемся в лобби", Kit.Yellow)
	else
		asked = os.clock()
		Hud.note("Нажми ещё раз, чтобы выйти в лобби. Игра сохраняется каждое утро", Kit.Yellow)
	end
end

Kit.clicked = function()
	sound("click")
end
task.spawn(function()                                           -- the game has its own backpack
	for _ = 1, 20 do
		if pcall(function()
			StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.Backpack, false)
			StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.Health, false)
		end) then
			return
		end
		task.wait(0.5)
	end
end)

Swarm.sound = sound
Swarm.start()
Hud.start(player, state, send, openMap, home, function(on: boolean)
	Guns.held = on
end)
Windows.start(player, state, send)
Pads.start(state)
Sky.start(state)
Guns.start(player, send, sound)
Guns.busy = function(): boolean
	return Windows.name ~= nil
end
Guide.start(player, state)

mob.OnClientEvent:Connect(Swarm.read)

-- ---------------------------------------------------------------- news of the server
local function ring(x: number, z: number)
	local part = Kit.make("Part", {
		Name = "Ring", Shape = Enum.PartType.Cylinder, Anchored = true, CanCollide = false, CanTouch = false, CanQuery = false, CastShadow = false, Material = Enum.Material.Neon,
		Color = Color3.fromRGB(255, 60, 40), Transparency = 0.55, Size = Vector3.new(0.2, 4, 4), CFrame = CFrame.new(x, 0.25, z) * CFrame.Angles(0, 0, math.rad(90)),
	}, workspace)
	Kit.tween(part, 1.35, { Size = Vector3.new(0.2, 48, 48) })
	task.delay(1.4, function()
		sound("boom", part)
		Kit.tween(part, 0.4, { Transparency = 1 })
		task.wait(1)
		part:Destroy()
	end)
end

local function joint(id: number): BasePart?
	local one = Swarm.all[id]
	return one and one.body.groups[1].joint or nil
end

local TURRETS = { turret1 = -14, turret2 = 14, turret3 = -24, turret4 = 24 }
local news: { [string]: (...any) -> () } = {}
function news.note(text: string)
	Hud.note(text)
end
function news.open(name: string)
	sound("click")
	Windows.open(name)
end
function news.poor(n: number)
	Hud.note("Не хватает " .. Kit.number(n) .. " монет", Kit.Red)
	sound("beep")
end
function news.hits(list: { any })
	for _, h in ipairs(list) do
		Hud.pop(joint(h[1]), tostring(h[2]), h[3] and Kit.Yellow or Kit.White, h[3] and 30 or 22)
	end
	sound("hit")
end
function news.dead(id: number, pay: number)
	Hud.pop(joint(id), "+" .. pay, Kit.Green, 20)
	Swarm.dead(id)
end
function news.shot(who: Player, id: string, at: Vector3)
	if who and typeof(at) == "Vector3" then
		Guns.show(who, id, at)
	end
end
function news.turret(list: { any })
	for i = 1, #list, 2 do
		local part = joint(list[i + 1])
		if part then
			local from = Vector3.new(TURRETS[list[i]], 23, 3)
			Guns.line(from, part.Position, Color3.fromRGB(255, 150, 90), 0.12)
			local model = workspace.Shelter.Builds:FindFirstChild(list[i])
			local head = model and model:FindFirstChildWhichIsA("BasePart", true)
			if head then
				sound("smg", head)
			end
		end
	end
end
function news.spit(id: number, at: Vector3)
	local part = joint(id)
	if part then
		Guns.line(part.Position, at, Color3.fromRGB(140, 255, 80), 0.6)
	end
end
function news.ouch()
	Hud.ouch()
	sound("hit")
end
function news.bang()
	sound("bang")
end
function news.gate()
	sound("doors")
end
function news.broken()
	Hud.banner("ВОРОТА СЛОМАНЫ", "Зомби внутри! Почини ворота у жёлтой кнопки", Kit.Red, 4)
	sound("alarm")
end
function news.repair()
	sound("build")
	Hud.note("Ворота починены", Kit.Green)
end
function news.built(id: string, who: string)
	sound("build")
	local one = Builds.ById[id]
	Hud.note(one.level and one.name .. ": уровень " .. (Kit.map(state:GetAttribute("Levels"))[id] or 1) or "Построено: " .. one.name .. (#Players:GetPlayers() > 1 and " (" .. who .. ")" or ""), Kit.Green)
end
function news.got(id: string, n: number)
	sound("join")
	local info = Goods.Items[id]
	Hud.note(info.kind == "ammo" and info.name .. " +" .. n or "Взято: " .. info.name .. ". " .. (info.kind == "gun" and "Урон " .. info.damage or Hud.effect(info)), Kit.Green)
end
function news.eat(id: string)
	sound(Goods.Items[id].kind == "food" and "eat" or "drink")
end
function news.heal()
	sound("drink")
	Hud.note("Ты полностью здоров", Kit.Green)
end
function news.fuel()
	sound("drink")
	Hud.note("Топливо залито", Kit.Green)
end
function news.sold()
	sound("cash")
end
function news.night(blood: boolean)
	Hud.banner(blood and "КРАСНАЯ НОЧЬ" or "НОЧЬ " .. (state:GetAttribute("Day") or 1), blood and "Зомби сегодня в полтора раза больше" or "Они идут. Держите ворота!", Kit.Red, 3.2)
	sound("siren")
end
function news.dusk()
	sound("alarm")
end
function news.morning(day: number, lines: { string })
	Hud.banner("ДЕНЬ " .. day, table.concat(lines, "\n"), Kit.Yellow, 6)
	sound("cash")
end
function news.sleep()
	Hud.banner("СПОКОЙНОЙ НОЧИ", "День прошёл", Kit.Yellow, 2.4)
end
function news.fell(name: string)
	if name ~= player.DisplayName then
		Hud.note(name .. " погиб", Kit.Red)
	else
		Hud.banner("ТЫ ПОГИБ", "Очнёшься в бункере", Kit.Red, 3.5)
	end
end
function news.wiped(day: number)
	Hud.banner("НОЧЬ НЕ ПЕРЕЖИТА", "День " .. day .. " начнётся ещё раз", Kit.Red, 5)
end
function news.drop()
	sound("helicopter")
end
function news.opened(name: string, money: number)
	Hud.note(name .. " открывает дроп: +" .. Kit.number(money) .. " монет", Kit.Green)
end
function news.stomp(x: number, z: number)
	ring(x, z)
	sound("roar")
end
function news.helicopter()
	Hud.banner("ХОЗЯИН ГОРОДА ПОВЕРЖЕН", "Вертолёт садится у ворот. Беги к нему!", Kit.Green, 6)
	sound("helicopter")
end
function news.aboard()
	Hud.note("Ты в вертолёте. Ждём остальных", Kit.Green)
end
news["end"] = function(info: any)
	Hud.final(info)
end
saying.OnClientEvent:Connect(function(what: string, ...: any)
	local fn = news[what]
	if fn then
		fn(...)
	end
end)

-- ---------------------------------------------------------------- changes
local late = true                                             -- the screen is drawn again in the next frame
local function touch()
	late = true
end
state.AttributeChanged:Connect(touch)
player.AttributeChanged:Connect(function(name: string)
	if name ~= "Food" and name ~= "Water" then
		late = true
	end
	if name == "Reload" and player:GetAttribute("Reload") then
		sound("reload")
	end
end)

local street = workspace:WaitForChild("Street")
street.ChildAdded:Connect(function(child)
	if child.Name == "Drop" then
		Sky.smoke(child)
	end
end)
Detail.start(street:WaitForChild("City"))
Detail.rooms(workspace:WaitForChild("Shelter"):WaitForChild("Помещения"))
local early = street:FindFirstChild("Drop")
if early then
	task.spawn(Sky.smoke, early)
end

UserInputService.InputBegan:Connect(function(input, used)
	if used then
		return
	end
	if input.KeyCode == Enum.KeyCode.M then
		openMap()
	elseif input.KeyCode == Enum.KeyCode.Q and Windows.name then
		Windows.close()
	end
end)

local slow, growl = 0, 0
RunService:BindToRenderStep("BunkerStory", Enum.RenderPriority.Camera.Value + 1, function(dt: number)
	local clock, now = os.clock(), workspace:GetServerTimeNow()
	local camera = workspace.CurrentCamera
	local eye = camera and camera.CFrame.Position or Vector3.zero
	Swarm.step(dt, clock, eye)
	Guns.step(dt)
	Guide.step(dt, clock)
	Pads.step(clock)
	Windows.step(dt)
	if late then
		late = false
		Hud.refresh()
		Pads.refresh()
		Windows.touch()
	end
	Sky.step(now, dt, eye)
	Detail.step(eye)
	slow += dt
	if slow > 0.1 then
		slow = 0
		Hud.step(now)
	end
	if clock > growl then                                       -- somebody growls near by
		growl = clock + 2 + math.random() * 5
		for _, one in pairs(Swarm.all) do
			if not one.fall and (Swarm.head(one) - eye).Magnitude < 60 then
				sound("growl", one.body.groups[1].joint)
				break
			end
		end
	end
end)
