-- AwayWindow: opens once after joining when the pets have earned money while the player was away. The money is already added by the
-- server (PlayerData), the button only closes the window.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(script.Parent:WaitForChild("Config"))
local Gui = ReplicatedStorage:WaitForChild("GameGui")
local Look = require(Gui:WaitForChild("Config"))
local Kit = require(Gui:WaitForChild("Kit"))
local Icons = require(Gui:WaitForChild("Icons"))
local NumberFormat = require(Gui:WaitForChild("NumberFormat"))
local ItemStyle = require(Gui:WaitForChild("Components"):WaitForChild("ItemStyle"))
local Layout = require(Gui:WaitForChild("Controllers"):WaitForChild("Layout"))

local T, P = Config.Text, Look.Paint

local AwayWindow = {}

-- closed(): the player has pressed the button
function AwayWindow.create(gui, closed)
	local player = Players.LocalPlayer
	local window = Kit.window(gui, "Away", T.awayTitle, "coins", P.Yellow)
	local body = window.body
	local function text(name, y, height, size, color, font)
		return ItemStyle.text(body, {
			Name = name, Text = "", TextSize = size, TextColor3 = color, Font = font, TextWrapped = true, Position = UDim2.fromOffset(16, y), Size = UDim2.new(1, -32, 0, height), TextXAlignment = Enum.TextXAlignment.Center,
		}, size > 30 and 4 or 2.5)
	end
	local time = text("Time", 8, 24, 17, Look.Colors.Text)
	local picture = Icons.new("coins", 84, body, nil, 4)
	picture.AnchorPoint, picture.Position = Vector2.new(0.5, 0), UDim2.new(0.5, 0, 0, 36)
	text("Text", 122, 22, 17, Look.Colors.Text).Text = T.awayText
	local sum = text("Sum", 144, 44, 38, Color3.fromRGB(140, 255, 60))
	text("Hint", 188, 34, 12, Look.Colors.TextDim, Look.Font.Bold).Text = string.format(T.awayHint, Config.Away.share * 100, Config.Away.hours)
	Kit.button(body, {
		name = "Take", text = T.awayTake, textSize = 20, textInk = 3, paint = P.Green, holder = { AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -14), Size = UDim2.fromOffset(200, 48) },
		onClick = function()
			window.close()
			closed()
		end,
	})
	Layout.bind(function(info)
		window.layout(math.min(380, info.width / info.scale - 16), math.min(348, info.height / info.scale - 8), info.scale)
	end)

	-- true when there is something to show
	function window.greet()
		local money, seconds = player:GetAttribute("AwayMoney"), player:GetAttribute("AwaySeconds")
		if not (money and seconds) then
			return false
		end
		local hours, minutes = math.floor(seconds / 3600), math.floor(seconds / 60) % 60
		time.Text = string.format(T.awayTime, hours > 0 and string.format(T.hoursText, hours, minutes) or string.format(T.minutesText, minutes))
		sum.Text = "+$" .. NumberFormat.short(money)
		window.open()
		return true
	end
	return window
end

return AwayWindow
