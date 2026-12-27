--!strict
-- The panel at the top while the lift waits: who is inside and how many seconds are left. ReplicatedStorage.Bunker.PartyPanel
local folder = script.Parent
local Config = require(folder:WaitForChild("Config")) :: any
local Kit = require(folder:WaitForChild("Kit")) :: any

local Panel = {}

local W, H, CELL = 640, 190, 62
local gui: ScreenGui
local box: Frame, scale: UIScale
local title: TextLabel, line: TextLabel, count: TextLabel, seats: Frame, leave: TextButton, now: TextButton, clock: Frame
local drawn = ""

local function fit()
	local area = gui.AbsoluteSize
	if area.X > 0 then
		scale.Scale = math.min(1, (area.X - 16) / W, area.Y < 420 and 0.72 or 1)
	end
end

function Panel.start(player: Player, send: (...any) -> ())
	gui = Kit.screen("PartyPanel", 4, player)
	gui.Enabled = false
	box = Kit.frame("Box", 0, 8, W, H, Kit.Panel, gui)
	box.AnchorPoint = Vector2.new(0.5, 0)
	box.Position = UDim2.new(0.5, 0, 0, 8)
	scale = Kit.make("UIScale", {}, box)
	Kit.round(box, 10)
	Kit.stroke(box, Kit.Line, 3)
	title = Kit.text("Title", "", 26, 18, 6, 400, 34, Kit.White, box, true, Enum.TextXAlignment.Left)
	line = Kit.text("Line", "", 18, 18, 38, 400, 22, Kit.Grey, box, false, Enum.TextXAlignment.Left)
	seats = Kit.frame("Seats", 18, 63, 400, CELL, nil, box)
	clock = Kit.frame("Clock", W - 188, 12, 170, 110, Kit.Ink, box)
	Kit.round(clock, 8)
	count = Kit.text("Count", "", 72, 0, 0, 170, 110, Kit.Yellow, clock, true)
	leave = Kit.button("Leave", "ВЫЙТИ", 24, 18, 134, 170, 46, Kit.Red, Kit.White, box, function()
		send("leave")
	end)
	now = Kit.button("Now", "ЗАПУСТИТЬ СРАЗУ", 26, 200, 134, W - 218, 46, Kit.Green, Kit.Ink, box, function()
		send("now")
	end)
	fit()
	gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit)
end

local function seat(i: number, id: string?)
	local s = Kit.frame("Seat" .. i, (i - 1) * (CELL + 4), 2, CELL - 4, CELL - 4, id and Kit.Slot or Kit.Back, seats)
	Kit.round(s, 8)
	Kit.stroke(s, i == 1 and id and Kit.Yellow or Kit.Line, 2)
	if id then
		local face = Kit.make("ImageLabel", {
			Name = "Face", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1),
			Image = "rbxthumb://type=AvatarHeadShot&id=" .. id .. "&w=150&h=150",
		}, s)
		Kit.round(face, 8)
	else
		Kit.text("Plus", "+", 30, 0, 0, CELL - 4, CELL - 6, Kit.Line, s, true)
	end
end

-- lift: the model of the lift with its attributes; nil hides the panel
function Panel.show(lift: Instance?, host: boolean?)
	gui.Enabled = lift ~= nil
	if not lift then
		drawn = ""
		return
	end
	local mode = Config.mode(lift:GetAttribute("Mode"))
	title.Text = string.format("ЛИФТ %s  ·  %s", string.match(lift.Name, "%d+") or "", mode and mode.name or "")
	line.Text = lift:GetAttribute("Max") == 1 and "Ты едешь один" or lift:GetAttribute("Friends") and "Только друзья" or "Могут зайти все"
	local waits = lift:GetAttribute("State") == "wait"
	leave.Visible, now.Visible = waits, waits and host == true
	if (lift:GetAttribute("Max") or 1) > 1 and lift:GetAttribute("Count") == 1 then
		line.Text ..= ". Никто не зайдёт - поедешь один"
	end
	local key = tostring(lift:GetAttribute("Members")) .. "/" .. tostring(lift:GetAttribute("Max"))
	if key ~= drawn then
		drawn = key
		seats:ClearAllChildren()
		local ids = string.split(lift:GetAttribute("Members") or "", ",")
		for i = 1, lift:GetAttribute("Max") or 1 do
			seat(i, ids[i] ~= "" and ids[i] or nil)
		end
	end
end

function Panel.step(left: number?)
	if gui.Enabled then
		count.Text = left and tostring(left) or "..."
		count.TextColor3 = left and left <= 5 and Kit.Orange or Kit.Yellow
	end
end

return Panel
