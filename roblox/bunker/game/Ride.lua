--!strict
-- The way down: the cabin shakes, the metres run, the screen goes dark. ReplicatedStorage.Bunker.Ride
local folder = script.Parent
local Config = require(folder:WaitForChild("Config")) :: any
local Kit = require(folder:WaitForChild("Kit")) :: any
local Text = Config.Text

local Ride = {}

local gui: ScreenGui, dark: Frame, big: TextLabel, small: TextLabel
local from: number? = nil                               -- when the ride began
local model: Instance? = nil
local turn = 0

function Ride.start(player: Player)
	gui = Kit.screen("Ride", 20, player)
	gui.IgnoreGuiInset = true
	gui.Enabled = false
	dark = Kit.make("Frame", { Name = "Dark", Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.new(0, 0, 0), BackgroundTransparency = 1, Active = true }, gui)
	big = Kit.text("Big", "", 72, 0, 0, 10, 10, Kit.Red, dark, true)
	big.Position, big.Size, big.AnchorPoint = UDim2.fromScale(0.5, 0.44), UDim2.new(1, -40, 0, 170), Vector2.new(0.5, 0.5)
	small = Kit.text("Small", "", 26, 0, 0, 10, 10, Kit.White, dark, false)
	small.Position, small.Size, small.AnchorPoint = UDim2.new(0.5, 0, 0.44, 110), UDim2.new(1, -40, 0, 70), Vector2.new(0.5, 0.5)
end

local function depth(text: string)
	local plate = model and model:FindFirstChild("Depth")
	local sign = plate and plate:FindFirstChild("Sign")
	local label = sign and sign:FindFirstChild("Depth")
	if label then
		(label :: TextLabel).Text = text
	end
end

-- letters come one after another
local function type_(label: TextLabel, text: string, mine: number)
	for i = 1, utf8.len(text) :: number do
		if turn ~= mine then
			return
		end
		label.Text = string.sub(text, 1, (utf8.offset(text, i + 1) or #text + 1) - 1)
		task.wait(0.035)
	end
end

function Ride.go(lift: Instance, clock: number, sound: (string, Instance?) -> ())
	turn += 1
	local mine = turn
	from, model = clock, lift
	big.Text, small.Text = "", ""
	big.TextSize = gui.AbsoluteSize.X < 700 and 44 or 72
	big.TextColor3 = Kit.Red
	dark.BackgroundTransparency = 1
	gui.Enabled = true
	sound("ride")
	task.spawn(function()
		task.wait(1.6)
		if turn ~= mine then
			return
		end
		sound("creak")
		Kit.tween(dark, 1.6, { BackgroundTransparency = 0 })
		task.wait(1.7)
		type_(big, Text.day, mine)
		type_(small, Text.dayLine, mine)
	end)
end

function Ride.stop()
	if not from then
		return
	end
	turn += 1
	local mine = turn
	depth("0 м")
	from, model = nil, nil
	big.Text, small.Text = "", ""
	Kit.tween(dark, 0.7, { BackgroundTransparency = 1 })
	task.delay(0.75, function()
		if turn == mine then
			gui.Enabled = false
		end
	end)
end

-- how much the camera shakes now; nil when there is no ride
function Ride.shake(clock: number): CFrame?
	if not from then
		return nil
	end
	local t = clock - from
	depth(string.format("-%d м", math.floor(math.min(365, t * t * 26))))
	local power = math.min(1, t) * 0.09
	return CFrame.new(math.sin(t * 47) * power, math.sin(t * 61 + 1) * power, 0) * CFrame.Angles(0, 0, math.sin(t * 23) * power * 0.07)
end

function Ride.close()                                    -- the story has begun: only the dark stays for a moment
	from, model = nil, nil
	turn += 1
	task.delay(2.5, function()
		Kit.tween(dark, 1.4, { BackgroundTransparency = 1 })
		Kit.tween(big, 1, { TextTransparency = 1 })
		Kit.tween(small, 1, { TextTransparency = 1 })
		task.wait(1.5)
		gui:Destroy()
	end)
end

function Ride.active(): boolean
	return from ~= nil
end

return Ride
