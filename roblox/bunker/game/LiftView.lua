--!strict
-- What everybody sees at the lifts: the screens, the lamps and the doors. ReplicatedStorage.Bunker.LiftView
local folder = script.Parent
local Config = require(folder:WaitForChild("Config")) :: any
local Kit = require(folder:WaitForChild("Kit")) :: any

local View = {}

local COLOR = { free = Color3.fromRGB(70, 230, 110), setup = Color3.fromRGB(255, 200, 50), wait = Color3.fromRGB(255, 138, 40), launch = Color3.fromRGB(255, 56, 40) }
local SHUT = 6.93                                       -- how far a door goes to the middle

type Door = { part: BasePart, from: CFrame, way: Vector3 }
type One = { model: Instance, gui: any, lamp: BasePart, light: Light?, doors: { Door }, open: number, goal: number }
local lifts: { One } = {}

function View.left(model: Instance, now: number): number
	return math.max(0, math.ceil((model:GetAttribute("Ends") or 0) - now))
end

local function paint(one: One, now: number)
	local model, gui = one.model, one.gui
	local state = model:GetAttribute("State") or "free"
	local color = COLOR[state] or COLOR.free
	local count, max = model:GetAttribute("Count") or 0, model:GetAttribute("Max") or Config.MaxPlayers
	local title, line
	if state == "free" then
		title, line = "СВОБОДНО", "Зайди внутрь"
	elseif state == "setup" then
		title, line = "ЗАНЯТО", (model:GetAttribute("Host") or "Игрок") .. " выбирает"
	elseif state == "wait" then
		local mode = Config.mode(model:GetAttribute("Mode"))
		title = "СТАРТ ЧЕРЕЗ " .. View.left(model, now)
		line = (mode and mode.name or "") .. (max == 1 and " · едет один" or model:GetAttribute("Friends") and " · только друзья" or " · могут зайти все")
	else
		title, line = "В ПУТИ", "Лифт идёт вниз"
	end
	gui.Title.Text, gui.Title.TextColor3 = title, color
	gui.Line.Text = line
	gui.Count.Text = count .. "/" .. max
	one.lamp.Color = color
	if one.light then
		one.light.Color = color
	end
	one.goal = state == "launch" and 1 or 0
end

function View.start(sound: (string, Instance?) -> ())
	for _, model in ipairs(workspace:WaitForChild("Lobby"):WaitForChild("Lifts"):GetChildren()) do
		local right = (model:WaitForChild("Block") :: BasePart).CFrame.RightVector
		local lamp = model:WaitForChild("Lamp") :: BasePart
		local one: One = {
			model = model, gui = model:WaitForChild("Screen"):WaitForChild("Sign"), lamp = lamp,
			light = lamp:FindFirstChildWhichIsA("Light") :: Light?, doors = {}, open = 0, goal = 0,
		}
		for name, side in pairs({ DoorL = 1, DoorR = -1 }) do
			for _, part in ipairs(model:WaitForChild(name):GetDescendants()) do
				if part:IsA("BasePart") then
					table.insert(one.doors, { part = part, from = part.CFrame, way = right * (side * SHUT) })
				end
			end
		end
		table.insert(lifts, one)
		model:GetAttributeChangedSignal("State"):Connect(function()
			local before = one.goal
			paint(one, workspace:GetServerTimeNow())
			if one.goal ~= before then
				sound("doors", lamp)
			end
		end)
		paint(one, workspace:GetServerTimeNow())
	end
end

function View.paint(now: number)
	for _, one in ipairs(lifts) do
		paint(one, now)
	end
end

-- the doors, every frame
function View.step(dt: number)
	for _, one in ipairs(lifts) do
		if one.open ~= one.goal then
			local step = dt / 1.1
			one.open = one.goal > one.open and math.min(one.goal, one.open + step) or math.max(one.goal, one.open - step)
			local a = one.open * one.open * (3 - 2 * one.open)
			for _, door in ipairs(one.doors) do
				door.part.CFrame = door.from + door.way * a
			end
		end
	end
end

return View
