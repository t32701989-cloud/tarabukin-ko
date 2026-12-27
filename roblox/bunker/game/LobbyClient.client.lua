--!strict
-- Puts the interface of the lobby together. StarterPlayer.StarterPlayerScripts.LobbyClient
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

if not game:IsLoaded() then
	game.Loaded:Wait()
end
local folder = ReplicatedStorage:WaitForChild("Bunker")
while not folder:GetAttribute("Mode") do                -- the server says what this place is now
	folder:GetAttributeChangedSignal("Mode"):Wait()
end
if folder:GetAttribute("Mode") ~= "lobby" then
	return
end
local party = folder:WaitForChild("Party") :: RemoteEvent
local Config = require(folder:WaitForChild("Config")) :: any
local Kit = require(folder:WaitForChild("Kit")) :: any
local Setup = require(folder:WaitForChild("SetupWindow")) :: any
local Panel = require(folder:WaitForChild("PartyPanel")) :: any
local View = require(folder:WaitForChild("LiftView")) :: any
local Ride = require(folder:WaitForChild("Ride")) :: any
local Ambience = require(folder:WaitForChild("Ambience")) :: any

local player = Players.LocalPlayer
local lifts = workspace:WaitForChild("Lobby"):WaitForChild("Lifts")

-- ---------------------------------------------------------------- the line at the bottom
local gui = Kit.screen("Notes", 10, player)
local function line(name: string, y: number, color: Color3, size: number): (Frame, TextLabel)
	local box = Kit.make("Frame", {
		Name = name, AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, y), Size = UDim2.new(1, -24, 0, 46), BackgroundColor3 = Kit.Back,
		BackgroundTransparency = 0.15, Visible = false,
	}, gui)
	Kit.make("UISizeConstraint", { MaxSize = Vector2.new(520, 60) }, box)
	Kit.round(box, 8)
	Kit.stroke(box, color, 2)
	local text = Kit.text("Text", "", size, 0, 0, 10, 10, Kit.White, box)
	text.Size, text.Position = UDim2.new(1, -16, 1, 0), UDim2.fromOffset(8, 0)
	return box, text
end
local note, noteText = line("Note", -104, Kit.Orange, 21)
local hint, hintText = line("Hint", -48, Kit.Yellow, 20)
hintText.Text = Config.Text.hint
hint.Visible = true
local function raise()                                  -- on an upright phone the lines stay above the buttons of Roblox
	local up = gui.AbsoluteSize.X < gui.AbsoluteSize.Y and 150 or 0
	note.Position, hint.Position = UDim2.new(0.5, 0, 1, -104 - up), UDim2.new(0.5, 0, 1, -48 - up)
end
raise()
gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(raise)

local noteTurn = 0
local function say(text: string)
	noteTurn += 1
	local mine = noteTurn
	noteText.Text = text
	note.Visible = true
	task.delay(3.2, function()
		if noteTurn == mine then
			note.Visible = false
		end
	end)
end

-- ----------------------------------------------------------------
local function send(...: any)
	party:FireServer(...)
end
Kit.clicked = function()
	Ambience.sound("click")
end

Ambience.start()
View.start(Ambience.sound)
Setup.start(player, send, say)
Panel.start(player, send)
Ride.start(player)

party.OnClientEvent:Connect(function(what: string, text: any)
	if what == "note" and type(text) == "string" then
		say(text)
	end
end)

local mine: Instance? = nil
local watch: { RBXScriptConnection } = {}
local count = 0

local function refresh()
	local state = mine and mine:GetAttribute("State") or nil
	Setup.show(state == "setup", mine and mine:GetAttribute("Ends"))
	local first = mine and string.match(mine:GetAttribute("Members") or "", "^%d+")
	Panel.show((state == "wait" or state == "launch" and not Ride.active()) and mine or nil, first == tostring(player.UserId))
	if state == "launch" then
		if not Ride.active() then
			Panel.show(nil)
			Ride.go(mine :: Instance, os.clock(), Ambience.sound)
		end
	else
		Ride.stop()
	end
	local people = mine and mine:GetAttribute("Count") or 0
	if state == "wait" and people > count and count > 0 then
		Ambience.sound("join")
	end
	count = people
end

local function change()
	local index = player:GetAttribute("Lift")
	mine = index and lifts:FindFirstChild("Lift" .. tostring(index)) or nil
	for _, c in ipairs(watch) do
		c:Disconnect()
	end
	table.clear(watch)
	if mine then
		hint.Visible = false                                -- the player knows it now
		for _, name in ipairs({ "State", "Count", "Members", "Max", "Ends" }) do
			table.insert(watch, mine:GetAttributeChangedSignal(name):Connect(refresh))
		end
	end
	count = 0
	refresh()
end
player:GetAttributeChangedSignal("Lift"):Connect(change)
change()

local before, over = -1, false
RunService:BindToRenderStep("BunkerLobby", Enum.RenderPriority.Camera.Value + 1, function(dt: number)
	if over or not lifts:IsDescendantOf(workspace) then
		return
	end
	local clock, camera = os.clock(), workspace.CurrentCamera
	View.step(dt)
	if camera then
		Ambience.step(clock, dt, camera.CFrame.Position)
		local shake = Ride.shake(clock)
		if shake then
			camera.CFrame *= shake
		end
	end
	local now = workspace:GetServerTimeNow()
	local second = math.floor(now * 5)
	if second ~= before then                              -- texts five times a second
		before = second
		View.paint(now)
		Setup.step(now)
		if mine and mine:GetAttribute("State") == "wait" then
			local left = View.left(mine, now)
			local old = Panel.last
			Panel.step(left)
			Panel.last = left
			if left ~= old and left <= 5 and left > 0 then
				Ambience.sound("beep")
			end
		end
	end
end)

-- only in Studio: the same server goes on with the story
folder:GetAttributeChangedSignal("Mode"):Connect(function()
	over = true
	RunService:UnbindFromRenderStep("BunkerLobby")
	Ambience.stop()
	Ride.close()
	for _, name in ipairs({ "Setup", "PartyPanel", "Notes" }) do
		local old = player:WaitForChild("PlayerGui"):FindFirstChild(name)
		if old then
			old:Destroy()
		end
	end
end)
