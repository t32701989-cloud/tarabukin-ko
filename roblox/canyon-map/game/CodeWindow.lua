-- CodeWindow: a field for a promo code. The codes and their prizes are known only to the server (Codes).
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shop = script.Parent
local Config = require(Shop:WaitForChild("Config"))
local Gui = ReplicatedStorage:WaitForChild("GameGui")
local Look = require(Gui:WaitForChild("Config"))
local Kit = require(Gui:WaitForChild("Kit"))
local NumberFormat = require(Gui:WaitForChild("NumberFormat"))
local ItemStyle = require(Gui:WaitForChild("Components"):WaitForChild("ItemStyle"))
local Layout = require(Gui:WaitForChild("Controllers"):WaitForChild("Layout"))

local T, P = Config.Text, Look.Paint
local CodeWindow = {}

-- onTaken(): a code has worked
function CodeWindow.create(gui, onTaken)
	local window = Kit.window(gui, "Code", T.codeTitle, "gift", P.Purple)
	local body = window.body
	local hint = ItemStyle.text(body, { Name = "Hint", Text = T.codeHint, TextSize = 15, Position = UDim2.fromOffset(16, 12), Size = UDim2.new(1, -32, 0, 22), TextXAlignment = Enum.TextXAlignment.Center }, 2.5)
	local box = Kit.box(body, { Name = "Field", Position = UDim2.fromOffset(24, 42), Size = UDim2.new(1, -48, 0, 50) }, 3, 7)
	local field = Kit.make("TextBox", {
		Name = "Input", Text = "", PlaceholderText = T.codeEmpty, PlaceholderColor3 = Color3.fromRGB(168, 172, 190), TextColor3 = Color3.new(1, 1, 1), Font = Look.Font.Heavy, TextSize = 23,
		BackgroundTransparency = 1, ClearTextOnFocus = false, Position = UDim2.fromOffset(10, 0), Size = UDim2.new(1, -20, 1, 0), ZIndex = 3, TextXAlignment = Enum.TextXAlignment.Center,
		TextTruncate = Enum.TextTruncate.AtEnd,
	}, box)
	local waiting = false
	local function send()
		if waiting then
			return
		elseif field.Text == "" then
			Kit.toast(T.codeHint)
			return
		end
		waiting = true
		local ok, done, info = pcall(function()
			return Shop.Action:InvokeServer("code", field.Text)
		end)
		waiting = false
		if ok and done then
			local names = {}
			for i, prize in ipairs(info) do
				names[i] = Config.prizeText(prize, NumberFormat.short)
			end
			Kit.toast(string.format(T.codeGot, table.concat(names, ", ")))
			field.Text = ""
			onTaken()
		else
			Kit.toast(ok and T[info] or T.wait)
		end
	end
	field.FocusLost:Connect(function(enter)
		if enter then
			send()
		end
	end)
	Kit.button(body, {
		name = "Take", text = T.codeTake, textSize = 19, textInk = 3, paint = P.Green, holder = { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 104), Size = UDim2.new(1, -48, 0, 50) }, onClick = send,
	})
	Layout.bind(function(info)
		local w = math.min(420, info.width / info.scale - 16)
		window.layout(w, 56 + 172, info.scale)
		hint.TextSize = w < 380 and 12.5 or 15
	end)
	return window
end

return CodeWindow
