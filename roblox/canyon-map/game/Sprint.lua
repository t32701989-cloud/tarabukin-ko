-- Sprint: fast running. A round button with a scale: a press (or the key Shift held down) makes the player run faster while the
-- scale is not empty. It goes down only while the player really runs and fills again by itself. Numbers: Config.Sprint.
-- The speed is the WalkSpeed of the own character: Roblox lets every player move his own character, the server is not asked.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Shop = script.Parent
local Config = require(Shop:WaitForChild("Config"))
local Fx = require(Shop:WaitForChild("Fx"))
local Gui = ReplicatedStorage:WaitForChild("GameGui")
local Look = require(Gui:WaitForChild("Config"))
local Kit = require(Gui:WaitForChild("Kit"))
local ItemStyle = require(Gui:WaitForChild("Components"):WaitForChild("ItemStyle"))
local Layout = require(Gui:WaitForChild("Controllers"):WaitForChild("Layout"))
local SettingsStore = require(Gui.Controllers:WaitForChild("SettingsStore"))

local C, P = Config.Sprint, Look.Paint
local SIZE, BAR = 84, 176              -- for a 1920 x 1080 screen, see Layout.hud
local WIDER = 9                        -- degrees added to the view while running

local Sprint = {}

function Sprint.create(gui)
	local player = Players.LocalPlayer
	local left, on, held, tired = 1, false, false, false       -- left: how full the scale is
	local runner = nil                                          -- { humanoid, speed = its speed before }
	local wide = 0                                              -- how much the view is wider now
	local dust = 0

	local box = Kit.make("Frame", { Name = "Sprint", BackgroundTransparency = 1, AnchorPoint = Vector2.new(1, 1), Size = UDim2.fromOffset(SIZE + BAR + 10, SIZE) }, gui)
	local scale = Kit.make("UIScale", {}, box)
	local button = Kit.button(box, {
		name = "Run", icon = "bolt", iconSize = 58, iconInk = 4, paint = P.Blue, ink = 4, edge = 4, radius = 7,
		holder = { AnchorPoint = Vector2.new(1, 1), Position = UDim2.fromScale(1, 1), Size = UDim2.fromOffset(SIZE, SIZE) },
		onClick = function()
			on = not on and left > C.again
		end,
	})
	local track = Kit.box(box, { Name = "Track", BackgroundTransparency = 0.25 }, 4, 8)
	local fill = Kit.make("Frame", { Name = "Fill", BackgroundColor3 = Color3.new(1, 1, 1), Size = UDim2.fromScale(1, 1) }, track)
	Kit.corner(fill, 6)
	local paint = Kit.gradient(fill, Kit.paint(P.Yellow))
	local text = ItemStyle.text(track, { Name = "Label", Text = Config.Text.run, TextSize = 19, Size = UDim2.fromScale(1, 1), TextXAlignment = Enum.TextXAlignment.Center, ZIndex = 3 }, 3)
	local key = ItemStyle.text(box, { Name = "Key", Text = "Shift", TextSize = 17, TextXAlignment = Enum.TextXAlignment.Center }, 2.5)

	local function stop()
		if runner then
			if runner.humanoid.Parent then
				runner.humanoid.WalkSpeed = runner.speed
			end
			runner = nil
		end
	end

	local shown = nil
	local function draw(running)
		fill.Size = UDim2.fromScale(math.max(left, 0.001), 1)
		fill.Visible = left > 0.02
		local state = running and "run" or tired and "tired" or on and "on" or "off"
		if state ~= shown then
			shown = state
			paint.Color = Kit.paint(tired and P.Red or running and P.Green or P.Yellow)
			button.setColor(tired and P.Gray or (running or on) and P.Green or P.Blue)
			box:SetAttribute("State", state)
		end
	end

	local self = {}
	function self.step(dt, now)
		local character = player.Character
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		local root = character and character:FindFirstChild("HumanoidRootPart")
		local can = humanoid and humanoid.Health > 0 and root and not root.Anchored
		local moving = can and humanoid.MoveDirection.Magnitude > 0.1
		local running = moving and (on or held) and not tired
		if running then
			left = math.max(0, left - dt / C.seconds)
			if left <= 0 then
				tired, on = true, false                               -- out of breath: first the scale fills a little
				running = false
			end
		elseif left < 1 then
			left = math.min(1, left + dt / C.rest)
		end
		if tired and left >= C.again then
			tired = false
		end
		if runner and (not running or runner.humanoid ~= humanoid) then
			stop()
		end
		if running and not runner then
			runner = { humanoid = humanoid, speed = humanoid.WalkSpeed }
			humanoid.WalkSpeed = math.max(C.speed, runner.speed)
		end
		-- the view gets a little wider, dust under the feet
		local camera = Workspace.CurrentCamera
		if camera and camera.CameraType == Enum.CameraType.Custom then
			local want = running and WIDER or 0
			local next = wide + (want - wide) * math.min(1, dt * 7)
			next = math.abs(next - want) < 0.02 and want or next
			if next ~= wide then
				camera.FieldOfView = camera.FieldOfView + next - wide
				wide = next
			end
		end
		if running and now > dust and humanoid.FloorMaterial ~= Enum.Material.Air then
			dust = now + 0.16
			Fx.bit(root.Position - Vector3.new((math.random() - 0.5) * 2, 2.7, 0) - humanoid.MoveDirection, {
				color = Fx.DUST[math.random(1, 3)], size = 0.8 + math.random() * 0.5, way = Vector3.new(0, 3, 0) - humanoid.MoveDirection * 5, drag = 3, life = 0.45,
			})
		end
		draw(running)
	end

	-- another part of the game takes the camera now: the view must be as wide as always
	function self.narrow()
		local camera = Workspace.CurrentCamera
		if camera and wide ~= 0 then
			camera.FieldOfView = camera.FieldOfView - wide
			wide = 0
		end
	end

	local function shift(code)
		return code == Enum.KeyCode.LeftShift or code == Enum.KeyCode.RightShift
	end
	UserInputService.InputBegan:Connect(function(input, processed)
		if shift(input.KeyCode) and not UserInputService:GetFocusedTextBox() then
			held = true
		elseif input.KeyCode == Enum.KeyCode.ButtonL3 and not processed then
			on = not on and left > C.again
		end
	end)
	UserInputService.InputEnded:Connect(function(input)
		if shift(input.KeyCode) then
			held = false
		end
	end)

	Layout.bind(function(info)
		scale.Scale = info.hud
		local edge = math.floor(14 * info.hud)
		key.Visible = info.keyboard
		if info.touch then
			-- left of the jump button of Roblox, the scale stands over the button
			local jump = math.min(info.width, info.height) <= 500 and 70 or 120
			box.Size = UDim2.fromOffset(SIZE + 26, SIZE + 34)
			box.Position = UDim2.new(1, -math.floor(jump * 1.5 + 2), 1, -20)
			track.AnchorPoint, track.Position, track.Size = Vector2.new(1, 0), UDim2.new(1, 0, 0, 0), UDim2.fromOffset(SIZE, 24)
			text.TextSize = 17
		else
			box.Size = UDim2.fromOffset(SIZE + BAR + 14, SIZE)
			box.Position = UDim2.new(1, -edge, 1, -edge)
			track.AnchorPoint, track.Position, track.Size = Vector2.new(1, 1), UDim2.new(1, -SIZE - 14, 1, -24), UDim2.fromOffset(BAR, 32)
			key.AnchorPoint, key.Position, key.Size = Vector2.new(1, 1), UDim2.new(1, -SIZE - 14, 1, 0), UDim2.fromOffset(BAR, 20)
			text.TextSize = 21
		end
	end)
	SettingsStore.bind("showInterface", function(visible)
		box.Visible = visible
	end)
	return self
end

return Sprint
