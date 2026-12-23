-- TradeWindow: exchange of pets with another player: first the list of players, then both offers side by side, own pets below.
-- The server (Trade) keeps the exchange and checks everything; this window only shows what it says and sends wishes.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shop = script.Parent
local Config = require(Shop:WaitForChild("Config"))
local PetModel = require(Shop:WaitForChild("PetModel"))
local Gui = ReplicatedStorage:WaitForChild("GameGui")
local Look = require(Gui:WaitForChild("Config"))
local Kit = require(Gui:WaitForChild("Kit"))
local Icons = require(Gui:WaitForChild("Icons"))
local NumberFormat = require(Gui:WaitForChild("NumberFormat"))
local ItemIcon = require(Gui:WaitForChild("Components"):WaitForChild("ItemIcon"))
local ItemStyle = require(Gui:WaitForChild("Components"):WaitForChild("ItemStyle"))
local Layout = require(Gui:WaitForChild("Controllers"):WaitForChild("Layout"))
local Social = require(Gui.Controllers:WaitForChild("Social"))

local T, P, C = Config.Text, Look.Paint, Config.Trade
local short = NumberFormat.short
local GREEN, RED, YELLOW = Color3.fromRGB(140, 255, 60), Color3.fromRGB(255, 120, 104), Color3.fromRGB(255, 222, 60)
local CENTER = Enum.TextXAlignment.Center
local MINE = 74                  -- size of an own pet in the lower list

local TradeWindow = {}

local function describe(pet)
	return string.format(T.tradePet, pet.name, Config.rarityText(pet), Config.income(pet, short))
end

function TradeWindow.create(gui)
	local player = Players.LocalPlayer
	local window = Kit.window(gui, "Trade", T.tradeTitle, "swap", P.Blue)
	local body = window.body
	local state = nil                                        -- what the server says about the exchange, nil: the list of players
	local cell, columns, waiting = 70, 3, false
	local update

	local function send(what)
		local ok, done, info = pcall(function()
			return Shop.Action:InvokeServer("trade", what)
		end)
		if not (ok and done) then
			Kit.toast(ok and info == "tradeLimit" and string.format(T.tradeLimit, C.places) or ok and T[info] or T.wait)
		end
		return ok and done
	end

	-- ------------------------------------------------------------ the list of players

	local lobby = Kit.make("Frame", { Name = "Lobby", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1) }, body)
	local pick = ItemStyle.text(lobby, { Name = "Pick", Text = T.tradePick, TextSize = 18, Position = UDim2.fromOffset(16, 8), Size = UDim2.new(1, -32, 0, 26), TextXAlignment = CENTER }, 2.5)
	local list = Kit.make("ScrollingFrame", {
		Name = "List", BackgroundTransparency = 1, Position = UDim2.fromOffset(16, 40), Size = UDim2.new(1, -32, 1, -50), CanvasSize = UDim2.new(), ScrollingDirection = Enum.ScrollingDirection.Y, ScrollBarThickness = 6,
		ScrollBarImageColor3 = Look.Colors.Text,
	}, lobby)
	Kit.make("UIPadding", { PaddingLeft = UDim.new(0, 4), PaddingTop = UDim.new(0, 4), PaddingRight = UDim.new(0, 10), PaddingBottom = UDim.new(0, 4) }, list)
	Kit.list(list, false, 8)
	local alone = Kit.make("Frame", { Name = "Alone", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Visible = false }, lobby)
	local face = Icons.new("friends", 60, alone, nil, 4)
	face.AnchorPoint, face.Position = Vector2.new(0.5, 1), UDim2.new(0.5, 0, 0.5, -44)
	ItemStyle.text(alone, { Name = "Title", Text = T.tradeNobody, TextSize = 18, Position = UDim2.new(0, 16, 0.5, -38), Size = UDim2.new(1, -32, 0, 26), TextXAlignment = CENTER })
	ItemStyle.text(alone, {
		Name = "Hint", Text = string.format(T.tradeNobodyHint, Config.Friends.bonus * 100), TextSize = 14, Font = Look.Font.Bold, TextWrapped = true, Position = UDim2.new(0, 24, 0.5, -10), Size = UDim2.new(1, -48, 0, 54), TextXAlignment = CENTER,
		TextYAlignment = Enum.TextYAlignment.Top,
	})
	Kit.button(alone, { name = "Invite", text = T.tradeInvite, textSize = 17, icon = "friends", paint = P.Green, holder = { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0.5, 50), Size = UDim2.fromOffset(230, 48) }, onClick = Social.invite })

	local rows = {}                                          -- player -> { frame, button, till }
	local function showLobby()
		local count = 0
		for _, other in ipairs(Players:GetPlayers()) do
			if other ~= player then
				count = count + 1
				local r = rows[other]
				if not r then
					local frame = Kit.box(list, { Name = "Row", Size = UDim2.new(1, 0, 0, 58) }, 3, 7)
					ItemStyle.text(frame, { Name = "PlayerName", Text = other.DisplayName, TextSize = 17, Position = UDim2.fromOffset(14, 6), Size = UDim2.new(1, -164, 0, 26) }, 2.5)
					local pets = ItemStyle.text(frame, { Name = "Pets", Text = "", TextSize = 12, Font = Look.Font.Bold, Position = UDim2.fromOffset(14, 31), Size = UDim2.new(1, -164, 0, 18) })
					r = { frame = frame, pets = pets, till = 0 }
					r.button = Kit.button(frame, {
						name = "Ask", text = T.tradeAsk, textSize = 14, paint = P.Green, holder = { AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -7, 0.5, 0), Size = UDim2.fromOffset(134, 44) },
						onClick = function()
							if os.clock() >= r.till and send({ op = "ask", to = other.UserId }) then
								r.till = os.clock() + C.again
								update()
							end
						end,
					})
					rows[other] = r
				end
				local folder = other:FindFirstChild("Pets")
				r.pets.Text = string.format(T.tradePets, folder and #folder:GetChildren() or 0, Config.PenPlaces)
				local asked = os.clock() < r.till
				r.button.label.Text = asked and T.tradeAsked or T.tradeAsk
				r.button.setColor(asked and P.Gray or P.Green)
			end
		end
		for other, r in pairs(rows) do
			if other.Parent ~= Players then
				r.frame:Destroy()
				rows[other] = nil
			end
		end
		list.CanvasSize = UDim2.fromOffset(0, count * 66 + 8)
		alone.Visible, list.Visible, pick.Visible = count == 0, count > 0, count > 0
	end

	-- ------------------------------------------------------------ the exchange

	local deal = Kit.make("Frame", { Name = "Deal", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Visible = false }, body)
	-- a small card with a pet
	local function petCell(parent, pet, size, name, onClick)
		local tool = PetModel.tool(pet)
		local frame, front = Kit.plate("TextButton", parent, { Name = name, Size = UDim2.fromOffset(size, size) }, { paint = ItemStyle.cardPaint(Config.Rarity[pet.rarity].color), radius = 6, edge = 2, ink = 2 })
		local named = size >= 64
		local icon = ItemIcon(tool, named and size - 24 or size - 6, front)
		icon.AnchorPoint, icon.Position = Vector2.new(0.5, 0), UDim2.new(0.5, 0, 0, 1)
		tool:Destroy()
		if named then
			ItemStyle.text(front, {
				Name = "PetName", Text = pet.name, TextSize = 9, TextWrapped = true, AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 0, 1, -1), Size = UDim2.new(1, 0, 0, 21), TextXAlignment = CENTER, ZIndex = 3,
				TextTruncate = Enum.TextTruncate.None,
			}, 1.5)
		end
		frame.Activated:Connect(onClick)
		return frame
	end

	local sides = {}
	for i, name in ipairs({ "You", "They" }) do
		local box = Kit.box(deal, { Name = name }, 3, 7)
		local line = box:FindFirstChildOfClass("UIStroke")
		local head = ItemStyle.text(box, { Name = "Head", Text = i == 1 and T.tradeYou or "", TextSize = 13, Position = UDim2.fromOffset(8, 3), Size = UDim2.new(1, -16, 0, 18), TextXAlignment = CENTER })
		local places = Kit.make("Frame", { Name = "Places", BackgroundTransparency = 1, Position = UDim2.fromOffset(6, 23), Size = UDim2.new(1, -12, 1, -26) }, box)
		sides[i] = { box = box, line = line, head = head, places = places, cells = {}, shown = nil }
	end
	local status = ItemStyle.text(deal, { Name = "Status", Text = "", TextSize = 14, TextXAlignment = CENTER, Size = UDim2.new(1, -32, 0, 22) }, 2.5)
	local mine = Kit.make("ScrollingFrame", {
		Name = "Mine", BackgroundTransparency = 1, CanvasSize = UDim2.new(), ScrollingDirection = Enum.ScrollingDirection.Y, ScrollBarThickness = 6, ScrollBarImageColor3 = Look.Colors.Text,
	}, deal)
	local padding = Kit.make("UIPadding", { PaddingLeft = UDim.new(0, 5), PaddingTop = UDim.new(0, 5), PaddingRight = UDim.new(0, 5), PaddingBottom = UDim.new(0, 5) }, mine)
	Kit.make("UIGridLayout", { CellSize = UDim2.fromOffset(MINE, MINE), CellPadding = UDim2.fromOffset(7, 7), SortOrder = Enum.SortOrder.LayoutOrder }, mine)
	local ready = Kit.button(deal, {
		name = "Ready", text = T.tradeReady, textSize = 17, textInk = 3, paint = P.Green, holder = { AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 16, 1, -10), Size = UDim2.new(0.62, -22, 0, 46) },
		onClick = function()
			if state and not waiting then
				waiting = true
				send({ op = "ready", on = not state.ready, number = state.number })
				waiting = false
			end
		end,
	})
	Kit.button(deal, {
		name = "Stop", text = T.tradeStop, textSize = 15, paint = P.Red, holder = { AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -16, 1, -10), Size = UDim2.new(0.38, -16, 0, 46) },
		onClick = function() window.close() end,
	})

	local function objects(owner, slots)
		local found = {}
		local folder = owner and owner:FindFirstChild("Pets")
		for slot in string.gmatch(slots, "%d+") do
			for _, object in ipairs(folder and folder:GetChildren() or {}) do
				if object:GetAttribute("Slot") == tonumber(slot) and Config.petByName[object.Name] then
					table.insert(found, object)
				end
			end
		end
		return found
	end

	local own = {}                                           -- own pet -> { frame, line }
	local function showOwn()
		local folder = player:FindFirstChild("Pets")
		local pets, present = {}, {}
		for _, object in ipairs(folder and folder:GetChildren() or {}) do
			if Config.petByName[object.Name] then
				present[object] = true
				table.insert(pets, object)
			end
		end
		table.sort(pets, function(a, b)
			local x, y = Config.petByName[a.Name], Config.petByName[b.Name]
			if x.power == y.power and x.income == y.income then
				return (a:GetAttribute("Slot") or 0) < (b:GetAttribute("Slot") or 0)
			end
			return Config.better(x, y)
		end)
		for i, object in ipairs(pets) do
			local c = own[object]
			if not c then
				local frame = petCell(mine, Config.petByName[object.Name], MINE, "Own", function()
					if state and not waiting then
						waiting = true
						send({ op = "pet", pet = object })
						waiting = false
					end
				end)
				c = { frame = frame, line = Kit.stroke(frame, 1, Look.Item.Selected, 3), check = ItemStyle.check(frame, UDim2.new(1, -3, 0, 3)) }
				own[object] = c
			end
			c.frame.LayoutOrder = i
			local put = Config.has(state.mine, object:GetAttribute("Slot"))
			c.line.Transparency = put and 0 or 1
			c.check.Visible = put
		end
		for object, c in pairs(own) do
			if not present[object] then
				c.frame:Destroy()
				own[object] = nil
			end
		end
		local inRow = ItemStyle.columns(padding, mine.Size.X.Offset, MINE, 7)
		mine.CanvasSize = UDim2.fromOffset(0, math.ceil(#pets / inRow) * (MINE + 7) + 4)
	end

	local function showSide(i, owner, slots)
		local side = sides[i]
		local key = slots .. "/" .. cell .. "/" .. columns
		if side.shown == key then
			return
		end
		side.shown = key
		side.places:ClearAllChildren()
		local list_ = objects(owner, slots)
		for n = 1, C.places do
			local x, y = (n - 1) % columns * (cell + 6), math.floor((n - 1) / columns) * (cell + 6)
			local object = list_[n]
			if object then
				local pet = Config.petByName[object.Name]
				petCell(side.places, pet, cell, "Pet" .. n, function()
					Kit.toast(describe(pet))
				end).Position = UDim2.fromOffset(x, y)
			else
				local hole = Kit.box(side.places, { Name = "Place" .. n, Position = UDim2.fromOffset(x + 2, y + 2), Size = UDim2.fromOffset(cell - 4, cell - 4) }, 2, 6)
				hole.BackgroundTransparency = 0.7
			end
		end
	end

	local function showDeal()
		local with = Players:GetPlayerByUserId(state.with)
		local name = with and with.DisplayName or "?"
		window.title.Text = string.format(T.tradeWith, name)
		sides[2].head.Text = string.format(T.tradeThey, name)
		showSide(1, player, state.mine)
		showSide(2, with, state.theirs)
		sides[1].line.Color, sides[2].line.Color = state.ready and GREEN or Look.Colors.Ink, state.their and GREEN or Look.Colors.Ink
		showOwn()
	end

	local function clockText()
		local now = Workspace:GetServerTimeNow()
		local text, color = T.tradeCheck, Color3.new(1, 1, 1)
		if state.doneAt then
			text, color = string.format(T.tradeSoon, math.max(1, math.ceil(state.doneAt - now))), GREEN
		elseif state.mine == "" and state.theirs == "" then
			text = T.tradeEmpty
		elseif state.theirs == "" then
			text, color = T.tradeGift, RED
		elseif state.ready then
			text, color = T.tradeOne, YELLOW
		elseif state.their then
			text, color = string.format(T.tradeOther, (Players:GetPlayerByUserId(state.with) or player).DisplayName), GREEN
		end
		status.Text, status.TextColor3 = text, color
		local wait = math.ceil(state.openAt - now)
		local empty = state.mine == "" and state.theirs == ""
		ready.label.Text = state.ready and T.tradeUnready or wait > 0 and not empty and string.format(T.tradeWaitText, wait) or T.tradeReady
		ready.setColor(state.ready and P.Orange or (wait > 0 or empty) and P.Gray or P.Green)
	end

	update = function()
		if not window.isOpen then
			return
		end
		lobby.Visible, deal.Visible = state == nil, state ~= nil
		if state then
			showDeal()
			clockText()
		else
			window.title.Text = T.tradeTitle
			showLobby()
		end
	end
	window.onOpen = update
	window.onClose = function()                              -- another window or the cross: the exchange is over
		if state then
			state = nil
			task.spawn(send, { op = "stop" })
		end
	end

	-- ------------------------------------------------------------ somebody asks

	local ask = Kit.box(gui, { Name = "TradeAsk", BackgroundColor3 = Look.Colors.Window, BackgroundTransparency = 0.08, AnchorPoint = Vector2.new(0.5, 0), Size = UDim2.fromOffset(344, 118), ZIndex = 4, Visible = false }, 4, 10)
	local askScale = Kit.make("UIScale", {}, ask)
	ask.Active = true
	local askText = ItemStyle.text(ask, { Name = "Text", Text = "", TextSize = 15, TextWrapped = true, Position = UDim2.fromOffset(12, 8), Size = UDim2.new(1, -24, 0, 44), TextXAlignment = CENTER }, 2.5)
	local asker, askTill = nil, 0
	local function answer(yes)
		local from = asker
		asker = nil
		ask.Visible = false
		if from then
			send({ op = "answer", to = from, yes = yes })
		end
	end
	Kit.button(ask, { name = "Yes", text = T.tradeYes, textSize = 17, paint = P.Green, holder = { AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 10, 1, -9), Size = UDim2.new(0.5, -15, 0, 46) }, onClick = function() answer(true) end })
	Kit.button(ask, { name = "No", text = T.tradeNo, textSize = 17, paint = P.Red, holder = { AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -10, 1, -9), Size = UDim2.new(0.5, -15, 0, 46) }, onClick = function() answer(false) end })

	-- messages of the server
	function window.asked(from)
		local other = Players:GetPlayerByUserId(from)
		if other and not state then
			asker, askTill = from, os.clock() + C.ask
			askText.Text = string.format(T.tradeOffer, other.DisplayName)
			ask.Visible = true
		end
	end
	function window.state(new)
		state = new
		asker = nil
		ask.Visible = false
		if window.isOpen then
			update()
		else
			window.open()
		end
	end
	function window.finished(why)
		state = nil
		Kit.toast(why == "done" and T.tradeDone or why == "full" and T.tradeFull or T.tradeOff)
		window.close()
	end
	function window.refused(from)
		local other = Players:GetPlayerByUserId(from)
		if other then
			if rows[other] then
				rows[other].till = 0
			end
			Kit.toast(string.format(T.tradeRefused, other.DisplayName))
			update()
		end
	end

	task.spawn(function()
		while true do
			task.wait(0.25)
			if state and window.isOpen then
				clockText()
			elseif window.isOpen then
				showLobby()
			end
			if asker and (os.clock() > askTill or not Players:GetPlayerByUserId(asker)) then
				asker = nil
				ask.Visible = false
			end
		end
	end)

	Layout.bind(function(info)
		local w = math.min(620, info.width / info.scale - 16)
		local h = math.min(470, info.height / info.scale - 8)
		window.layout(w, h, info.scale)
		window.title.TextSize = w < 430 and 16 or 21
		local half = (w - 42) / 2
		local low = h < 400
		columns = low and w > 500 and 6 or 3
		cell = math.floor(math.min(74, (half - 14 - (columns - 1) * 6) / columns))
		local rowsOf = C.places / columns
		local tall = 28 + rowsOf * (cell + 6)
		for i, side in ipairs(sides) do
			side.box.Position = UDim2.fromOffset(i == 1 and 16 or 26 + half, 8)
			side.box.Size = UDim2.fromOffset(half, tall)
			side.places.Position = UDim2.fromOffset(math.floor((half - columns * (cell + 6) + 6) / 2), 23)
			side.head.TextSize = half < 200 and 11 or 13
		end
		status.Position = UDim2.fromOffset(16, tall + 11)
		status.TextSize = w < 430 and 11 or 14
		mine.Position = UDim2.fromOffset(12, tall + 34)
		mine.Size = UDim2.fromOffset(w - 24, h - 56 - tall - 34 - 62)
		askScale.Scale = info.scale
		ask.Position = UDim2.new(0.5, 0, 0, info.phone and math.floor(8 * info.scale) or 60)
		update()
	end)
	return window
end

return TradeWindow
