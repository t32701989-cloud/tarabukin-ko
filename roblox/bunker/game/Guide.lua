--!strict
-- The first steps: a line with the task and an arrow on the floor. "Пропустить" ends it. ReplicatedStorage.Bunker.Guide
local folder = script.Parent
local Kit = require(folder:WaitForChild("Kit")) :: any
local Pads = require(folder:WaitForChild("Pads")) :: any

local Guide = {}
local player: Player, state: Instance
local gui: ScreenGui, box: Frame, text: TextLabel, count: TextLabel
local scale: UIScale
local step = 0
local beam: Beam? = nil
local goal: Attachment? = nil
local mark: Part? = nil
local first = 50
local most = 0

local function shelter(path: { string }): Vector3?
	local o: Instance? = workspace:FindFirstChild("Shelter")
	for _, name in ipairs(path) do
		o = o and o:FindFirstChild(name, true)
	end
	return o and o:IsA("BasePart") and o.Position or nil
end

type Step = { text: string, at: () -> Vector3?, done: () -> boolean }
local STEPS: { Step } = {
	{ text = "Это твой бункер. Открой ворота: жёлтая кнопка слева от них", at = function()
		return shelter({ "PanelIn", "Use_gate" })
	end, done = function()
		return state:GetAttribute("Closed") == false
	end },
	{ text = "Выйди на улицу и подбери 3 вещи. В рюкзак влезает только 3!", at = function()
		local street = workspace:FindFirstChild("Street")
		local loot = street and street:FindFirstChild("Loot")
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
		local best, near = nil, 1e9
		for _, model in ipairs(loot and loot:GetChildren() or {}) do
			local part = model:FindFirstChildWhichIsA("BasePart", true)
			local d = part and root and (part.Position - root.Position).Magnitude or 1e9
			if part and d < near then
				best, near = part.Position, d
			end
		end
		return best
	end, done = function()
		most = math.max(most, #Kit.list(player:GetAttribute("Bag")))
		return most >= 3
	end },
	{ text = "Вернись в бункер и продай лишнее в зелёном автомате справа", at = function()
		return shelter({ "Seller", "Use_sell" })
	end, done = function()
		return (state:GetAttribute("Money") or 0) > first
	end },
	{ text = "Встань на ЗЕЛЁНУЮ плиту: хватает монет - купишь. На красную денег не хватает", at = function()
		local best, near = nil, 1e9
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
		for _, id in ipairs({ "pack", "gate", "storage", "price" }) do
			local part = Pads.part(id)
			local d = part and root and (part.Position - root.Position).Magnitude or 1e9
			if part and d < near then
				best, near = part.Position, d
			end
		end
		return best
	end, done = function()
		return (state:GetAttribute("Have") or "") ~= "" or (state:GetAttribute("Levels") or "") ~= ""
	end },
	{ text = "До ночи вернись и ЗАКРОЙ ворота. Ночью зомби будут ломиться внутрь", at = function()
		return shelter({ "PanelIn", "Use_gate" })
	end, done = function()
		return state:GetAttribute("Closed") == true
	end },
	{ text = "Готово! Ешь, пей, стреляй через бойницы у ворот и строй дальше. Кровать приближает ночь", at = function()
		return nil
	end, done = function()
		return false
	end },
}

local function finish()
	step = 0
	gui.Enabled = false
	if beam then
		beam.Enabled = false
	end
	if mark then
		mark.Transparency = 1
	end
end
Guide.finish = finish

local function go(n: number)
	step = n
	first = state:GetAttribute("Money") or 0
	text.Text = STEPS[n].text
	count.Text = n .. "/" .. #STEPS
	if n == #STEPS then
		task.delay(9, function()
			if step == n then
				finish()
			end
		end)
	end
end

function Guide.active(): number
	return step
end

local slow = 0
function Guide.step(dt: number, clock: number)
	if step == 0 then
		return
	end
	if mark and beam and beam.Enabled then
		mark.CFrame = CFrame.new(mark.Position) * CFrame.Angles(0, clock * 2, 0)
	end
	slow += dt
	if slow < 0.2 then
		return
	end
	slow = 0
	if STEPS[step].done() then
		go(step + 1)
	end
	local at = STEPS[step].at()
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if beam and goal and mark then
		local on = at ~= nil and root ~= nil
		beam.Enabled = on
		mark.Transparency = on and 0.1 or 1
		if at and root then
			local from = root:FindFirstChild("GuideFrom") :: Attachment?
			if not from then
				from = Instance.new("Attachment")
				from.Name, from.Position = "GuideFrom", Vector3.new(0, -2.4, 0)
				from.Parent = root
			end
			beam.Attachment0 = from
			mark.CFrame = CFrame.new(at.X, math.max(at.Y, 1) + 2.6, at.Z)
		end
	end
end

function Guide.start(me: Player, st: Instance)
	player, state = me, st
	gui = Kit.screen("Guide", 4, me)
	gui.Enabled = false
	if not st:GetAttribute("New") then
		return
	end
	gui.Enabled = true
	box = Kit.frame("Box", 0, 0, 600, 72, Kit.Panel, gui)
	box.AnchorPoint = Vector2.new(0.5, 1)
	scale = Kit.make("UIScale", {}, box)
	Kit.round(box, 12)
	Kit.stroke(box, Kit.Green, 3)
	count = Kit.text("Count", "", 26, 10, 0, 52, 72, Kit.Green, box, true)
	text = Kit.text("Text", "", 19, 64, 4, 392, 64, Kit.White, box, false, Enum.TextXAlignment.Left)
	Kit.button("Skip", "ПРОПУСТИТЬ", 18, 464, 13, 124, 46, Kit.Slot, Kit.White, box, finish)
	local function fit()
		local area = gui.AbsoluteSize
		local tall = area.X < area.Y
		scale.Scale = tall and (area.X - 16) / 600 or math.clamp(math.min(area.X / 1280, area.Y / 662), 0.6, 1.1)
		box.Position = UDim2.new(0.5, 0, 1, (tall and -158 or -16) - 112 * scale.Scale)
	end
	fit()
	gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit)
	local part = Kit.make("Part", {
		Name = "GuideMark", Shape = Enum.PartType.Cylinder, Anchored = true, CanCollide = false, CanTouch = false, CanQuery = false, CastShadow = false, Material = Enum.Material.Neon,
		Color = Kit.Green, Size = Vector3.new(1.6, 0.5, 1.6), Transparency = 1,
	}, workspace)
	mark = part
	goal = Kit.make("Attachment", { Name = "Goal", Position = Vector3.new(0, -2, 0) }, part)
	beam = Kit.make("Beam", {
		Name = "GuideBeam", Attachment1 = goal, Color = ColorSequence.new(Kit.Green, Kit.Green), Width0 = 0.7, Width1 = 0.7, FaceCamera = true, LightEmission = 0.7,
		Transparency = NumberSequence.new(0.35), Enabled = false,
	}, part)
	go(1)
end

return Guide
