-- RebirthWindow: what a rebirth gives, what is lost and what stays. The button has to be pressed twice. The server checks everything
-- (PlayerData.rebirth).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shop = script.Parent
local Config = require(Shop:WaitForChild("Config"))
local Gui = ReplicatedStorage:WaitForChild("GameGui")
local Look = require(Gui:WaitForChild("Config"))
local Kit = require(Gui:WaitForChild("Kit"))
local Icons = require(Gui:WaitForChild("Icons"))
local ItemStyle = require(Gui:WaitForChild("Components"):WaitForChild("ItemStyle"))
local Layout = require(Gui:WaitForChild("Controllers"):WaitForChild("Layout"))

local T, P = Config.Text, Look.Paint
local GREEN, RED, GOLD = Color3.fromRGB(140, 255, 60), Color3.fromRGB(255, 120, 104), Color3.fromRGB(255, 222, 60)

local RebirthWindow = {}

function RebirthWindow.create(gui)
	local player = Players.LocalPlayer
	local window = Kit.window(gui, "Rebirth", T.rebirthTitle, "star", P.Purple)
	local body = window.body
	local center = Enum.TextXAlignment.Center

	-- "x1 -> x2"
	local gain = Kit.box(body, { Name = "Gain", Position = UDim2.fromOffset(16, 10), Size = UDim2.new(1, -32, 0, 92) }, 3, 7)
	local now = ItemStyle.text(gain, { Name = "Now", Text = "", TextSize = 24, Position = UDim2.fromOffset(4, 6), Size = UDim2.new(0.42, -4, 0, 34), TextXAlignment = center }, 3)
	local arrow = Icons.new("right", 30, gain, nil, 3)
	arrow.AnchorPoint, arrow.Position = Vector2.new(0.5, 0), UDim2.new(0.5, 0, 0, 8)
	local after = ItemStyle.text(gain, { Name = "Then", Text = "", TextSize = 24, TextColor3 = GREEN, Position = UDim2.new(0.58, 0, 0, 6), Size = UDim2.new(0.42, -4, 0, 34), TextXAlignment = center }, 3)
	ItemStyle.text(gain, { Name = "What", Text = T.rebirthWhat, TextSize = 14, Position = UDim2.fromOffset(4, 40), Size = UDim2.new(1, -8, 0, 20), TextXAlignment = center })
	local title = ItemStyle.text(gain, { Name = "Title", Text = "", TextSize = 18, Position = UDim2.fromOffset(4, 62), Size = UDim2.new(1, -8, 0, 24), TextXAlignment = center }, 2.5)

	local lists = {}
	for i, l in ipairs({ { "Lose", T.rebirthLose, RED }, { "Keep", T.rebirthKeep, GREEN } }) do
		local box = Kit.box(body, { Name = l[1], Position = UDim2.new((i - 1) / 2, i == 1 and 16 or 5, 0, 112), Size = UDim2.new(0.5, -21, 1, -180) }, 3, 7)
		ItemStyle.text(box, { Name = "Head", Text = l[2], TextSize = 16, TextColor3 = l[3], Position = UDim2.fromOffset(4, 5), Size = UDim2.new(1, -8, 0, 20), TextXAlignment = center })
		lists[i] = ItemStyle.text(box, {
			Name = "List", Text = "", TextSize = 13, Font = Look.Font.Bold, TextWrapped = true, TextTruncate = Enum.TextTruncate.None, Position = UDim2.fromOffset(8, 25), Size = UDim2.new(1, -14, 1, -29), TextXAlignment = center,
			TextYAlignment = Enum.TextYAlignment.Top,
		})
	end
	local lost, kept = { T.rebirthLost.money, T.rebirthLost.worlds }, { T.rebirthKept.pets, T.rebirthKept.decor, T.rebirthKept.index }
	local gone, stay = {}, {}
	for _, name in ipairs({ "rope", "bait", "bars" }) do
		local keep = Config.Rebirth.keep[name]
		table.insert(keep and stay or gone, (keep and T.rebirthKept or T.rebirthLost)[name])
	end
	for list, things in pairs({ [lost] = gone, [kept] = stay }) do      -- in one line: a phone has little place
		if #things > 0 then
			table.insert(list, table.concat(things, " · "))
		end
	end
	lists[1].Text, lists[2].Text = table.concat(lost, "\n"), table.concat(kept, "\n")

	local sure, waiting, update = 0, false, nil
	local button = Kit.button(body, {
		name = "Do", text = "", textSize = 18, textInk = 3, paint = P.Green, holder = { AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -12), Size = UDim2.new(1, -32, 0, 50) },
		onClick = function()
			if (player:GetAttribute("World") or 1) <= #Config.Quests then
				Kit.toast(T.rebirthEarly)
				return
			elseif waiting then
				return
			elseif os.clock() > sure then
				sure = os.clock() + 4
				update()
				task.delay(4.1, function() update() end)
				return
			end
			waiting, sure = true, 0
			local ok, done, info = pcall(function()
				return Shop.Action:InvokeServer("rebirth")
			end)
			waiting = false
			if ok and done then
				window.close()
			else
				Kit.toast(ok and T[info] or T.wait)
			end
			update()
		end,
	})

	update = function()
		local count, world = player:GetAttribute("Rebirths") or 0, player:GetAttribute("World") or 1
		local ready = world > #Config.Quests
		if window.onReady then
			window.onReady(ready)
		end
		now.Text, after.Text = string.format(T.rebirthNow, count + 1), string.format(T.rebirthThen, count + 2)
		local name = Config.title(count + 1)
		title.Text, title.TextColor3 = string.format(T.rebirthName, name.text), name.color
		local asks = os.clock() <= sure
		button.label.Text = not ready and string.format(T.rebirthLater, world - 1, #Config.Quests) or asks and T.rebirthSure or T.rebirthDo
		button.label.TextColor3 = asks and GOLD or Color3.new(1, 1, 1)
		button.setColor(not ready and P.Gray or asks and P.Red or P.Green)
	end
	window.onOpen = function()
		sure = 0
		update()
	end
	player:GetAttributeChangedSignal("Rebirths"):Connect(update)
	player:GetAttributeChangedSignal("World"):Connect(update)
	Layout.bind(function(info)
		local w = math.min(500, info.width / info.scale - 16)
		local h = math.min(366, info.height / info.scale - 8)
		window.layout(w, h, info.scale)
		local narrow = w < 430
		now.TextSize, after.TextSize = narrow and 17 or 24, narrow and 17 or 24
		button.label.TextSize = narrow and 14 or 18
		for _, list in ipairs(lists) do
			list.TextSize = (narrow or h < 356) and 11 or 13
		end
	end)
	update()
	return window
end

return RebirthWindow
