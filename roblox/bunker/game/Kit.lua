--!strict
-- Small helpers for the interface: colours, fonts, buttons. ReplicatedStorage.Bunker.Kit
local TweenService = game:GetService("TweenService")

local Kit = {}

Kit.Back = Color3.fromRGB(20, 23, 24)
Kit.Panel = Color3.fromRGB(33, 37, 38)
Kit.Slot = Color3.fromRGB(47, 52, 53)
Kit.Line = Color3.fromRGB(78, 86, 86)
Kit.Yellow = Color3.fromRGB(240, 184, 40)
Kit.Red = Color3.fromRGB(206, 52, 40)
Kit.Green = Color3.fromRGB(86, 190, 92)
Kit.Orange = Color3.fromRGB(255, 138, 40)
Kit.Ink = Color3.fromRGB(16, 18, 19)
Kit.White = Color3.fromRGB(238, 240, 232)
Kit.Grey = Color3.fromRGB(166, 174, 170)

local TITLE = Font.new("rbxasset://fonts/families/Oswald.json", Enum.FontWeight.Bold, Enum.FontStyle.Normal)
local BODY = Font.new("rbxasset://fonts/families/RobotoCondensed.json", Enum.FontWeight.Bold, Enum.FontStyle.Normal)

function Kit.make(class: string, props: { [string]: any }, parent: Instance?): any
	local o = Instance.new(class) :: any
	if o:IsA("GuiObject") then
		o.BorderSizePixel = 0
	end
	for key, value in pairs(props) do
		o[key] = value
	end
	o.Parent = parent
	return o
end

function Kit.round(parent: Instance, radius: number)
	Kit.make("UICorner", { CornerRadius = UDim.new(0, radius) }, parent)
end

function Kit.stroke(parent: Instance, color: Color3, thickness: number): UIStroke
	return Kit.make("UIStroke", { Color = color, Thickness = thickness, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, parent)
end

function Kit.frame(name: string, x: number, y: number, w: number, h: number, color: Color3?, parent: Instance?): Frame
	return Kit.make("Frame", {
		Name = name, Position = UDim2.fromOffset(x, y), Size = UDim2.fromOffset(w, h),
		BackgroundColor3 = color or Kit.Back, BackgroundTransparency = color and 0 or 1,
	}, parent)
end

function Kit.text(name: string, text: string, size: number, x: number, y: number, w: number, h: number, color: Color3, parent: Instance?, title: boolean?, align: Enum.TextXAlignment?): TextLabel
	return Kit.make("TextLabel", {
		Name = name, Text = text, TextSize = size, FontFace = title and TITLE or BODY, TextColor3 = color, BackgroundTransparency = 1,
		Position = UDim2.fromOffset(x, y), Size = UDim2.fromOffset(w, h), TextWrapped = true, TextXAlignment = align or Enum.TextXAlignment.Center,
	}, parent)
end

Kit.clicked = function() end                           -- the sound of a button, set by the client script

function Kit.button(name: string, text: string, size: number, x: number, y: number, w: number, h: number, color: Color3, ink: Color3, parent: Instance?, press: () -> ()): TextButton
	local b: TextButton = Kit.make("TextButton", {
		Name = name, Text = text, TextSize = size, FontFace = TITLE, TextColor3 = ink, BackgroundColor3 = color, AutoButtonColor = true,
		Position = UDim2.fromOffset(x, y), Size = UDim2.fromOffset(w, h), TextWrapped = true,
	}, parent)
	Kit.round(b, 6)
	b.Activated:Connect(function()
		Kit.clicked()
		press()
	end)
	return b
end

-- a yellow and black band
function Kit.tape(parent: Instance, x: number, y: number, w: number, h: number): Frame
	local band = Kit.frame("Tape", x, y, w, h, Kit.Yellow, parent)
	local n = math.max(3, math.floor(w / (h * 3.4) / 2) * 2 + 1)
	for i = 1, n, 2 do
		Kit.frame("Bar", (i - 1) * w / n, 0, w / n, h, Kit.Ink, band)
	end
	return band
end

function Kit.tween(o: Instance, time: number, props: { [string]: any }): Tween
	local t = TweenService:Create(o, TweenInfo.new(time, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), props)
	t:Play()
	return t
end

function Kit.screen(name: string, order: number, player: Player): ScreenGui
	return Kit.make("ScreenGui", { Name = name, DisplayOrder = order, ResetOnSpawn = false, ZIndexBehavior = Enum.ZIndexBehavior.Sibling }, player:WaitForChild("PlayerGui"))
end

-- "a:1,b:2" -> { a = 1, b = 2 }; "a,b" -> { a = 1, b = 1 }
function Kit.map(text: any): { [string]: number }
	local out = {}
	for id, n in string.gmatch(text or "", "([%w_]+):?([%-%d%.]*)") do
		out[id] = tonumber(n) or 1
	end
	return out
end

function Kit.list(text: any): { string }
	return text and text ~= "" and string.split(text, ",") or {}
end

-- 1234567 -> 1 234 567; large numbers become short
function Kit.number(n: number): string
	if n >= 1e6 then
		return string.format("%.2f млн", n / 1e6)
	end
	local s = tostring(math.floor(n))
	return (string.gsub(string.reverse((string.gsub(string.reverse(s), "(%d%d%d)", "%1 "))), "^ ", ""))
end

return Kit
