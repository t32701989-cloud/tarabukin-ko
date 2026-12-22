-- ZoneView: what every player sees in workspace.CanyonMap.CatchZones for himself:
--   * barriers of the open worlds fly apart and disappear, the board of the next one shows how much of the quest is done
--   * boards with the eight pets of a world: caught pets are bright, others are dark
-- Models come from tools/zones.py. Everything here is local; the server checks closed worlds by itself (GameServer).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shop = script.Parent
local Config = require(Shop:WaitForChild("Config"))
local PetModel = require(Shop:WaitForChild("PetModel"))
local Fx = require(Shop:WaitForChild("Fx"))
local Gui = ReplicatedStorage:WaitForChild("GameGui")
local Look = require(Gui:WaitForChild("Config"))
local Kit = require(Gui:WaitForChild("Kit"))
local MapConfig = require(ReplicatedStorage:WaitForChild("MapConfig"))
local NumberFormat = require(Gui:WaitForChild("NumberFormat"))
local ItemIcon = require(Gui:WaitForChild("Components"):WaitForChild("ItemIcon"))
local ItemStyle = require(Gui.Components:WaitForChild("ItemStyle"))

local T = Config.Text
local SEE, FORGET = 130, 170     -- studs from the camera where a board is drawn
local PIXELS = 40                -- of a board for one stud

local ZoneView = {}

function ZoneView.create(playerGui)
	local player = Players.LocalPlayer
	local zones = Workspace:WaitForChild("CanyonMap"):WaitForChild("CatchZones")

	local function openWorld()
		return player:GetAttribute("World") or 1
	end

	-- ---------------------------------------------------------------- barriers

	local pieces = {}            -- part or SurfaceGui of a barrier -> { world, transparency, collide, open }

	-- the number of the world when the object belongs to the field of a barrier
	local function worldOf(object)
		local field = object:FindFirstAncestor("Field")
		local world = field and field:FindFirstAncestor("CatchZones") and field.Parent.Parent
		return world and tonumber(string.match(world.Name, "%d+"))
	end

	-- strips of light run up from the middle to the sides, chains and the lock fall apart
	local function flyAway(object)
		local from = object.Position
		local x = from.X
		local light = object.Name == "Curtain"
		local way = light and Vector3.new(0, 26, 0) or Vector3.new(x * 0.3 + (math.random() - 0.5) * 8, -7 - math.random() * 5, (math.random() - 0.5) * 12)
		task.delay(light and 0.15 + math.abs(x) / 42 * 0.4 or 0, function()
			Kit.tween(object, light and 0.7 or 0.8, { Transparency = 1, Position = from + way }, Enum.EasingStyle.Quad, light and Enum.EasingDirection.In or Enum.EasingDirection.Out)
		end)
	end

	local function apply(object, piece, smooth)
		local open = piece.world <= openWorld()
		if piece.open == open then
			return
		end
		piece.open = open
		if object:IsA("SurfaceGui") then
			object.Enabled = not open
			return
		end
		object.CanCollide = piece.collide and not open
		local transparency = open and 1 or piece.transparency
		if smooth and open and piece.transparency < 1 then
			flyAway(object)
		else
			object.Transparency = transparency
		end
	end

	local function writeQuest(object, world)
		local label = object:IsA("SurfaceGui") and object.Parent.Name == "Quest" and object:FindFirstChildOfClass("TextLabel")
		if label then
			local open, quest = openWorld(), Config.Quests[openWorld()]
			label.Text = world == open + 1 and string.format(T.lockedQuest, Config.questText(open), player:GetAttribute("Quest") or 0, quest.need)
				or string.format(T.lockedFar, world - 1)
		end
	end

	local function add(object)
		if pieces[object] or not (object:IsA("BasePart") or object:IsA("SurfaceGui")) then
			return
		end
		local world = worldOf(object)
		if not world then
			return
		end
		local part = object:IsA("BasePart")
		local piece = { world = world, transparency = part and object.Transparency or 0, collide = part and object.CanCollide }
		pieces[object] = piece
		apply(object, piece, false)
		writeQuest(object, world)
	end

	zones.DescendantAdded:Connect(function(object)
		add(object)
		if object:IsA("TextLabel") then                    -- the text of a board that has just been loaded
			local surface = object.Parent
			if pieces[surface] then
				writeQuest(surface, pieces[surface].world)
			end
		end
	end)
	zones.DescendantRemoving:Connect(function(object)
		pieces[object] = nil
	end)
	for _, object in ipairs(zones:GetDescendants()) do
		add(object)
	end

	-- ---------------------------------------------------------------- boards with pets

	local boards = {}            -- number of the world -> { gui, cells = { { pet, picture, mark, frame } } }

	local function paint(board)
		local album = player:GetAttribute("Album")
		for _, cell in ipairs(board.cells) do
			local caught = Config.inAlbum(album, cell.pet.name)
			cell.picture.ImageColor3 = caught and Color3.new(1, 1, 1) or Color3.fromRGB(62, 66, 92)
			cell.mark.Visible = caught
			cell.name.TextTransparency = caught and 0 or 0.25
		end
	end

	local function draw(world, grid)
		local w, h = grid.Size.X * PIXELS, grid.Size.Y * PIXELS
		local surface = Kit.make("SurfaceGui", {
			Name = "Album" .. world, Adornee = grid, Face = Enum.NormalId.Front, SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud, PixelsPerStud = PIXELS,
			LightInfluence = 0, ResetOnSpawn = false,
		}, playerGui)
		local board = { gui = surface, cells = {} }
		local cw, ch, gap = (w - 5 * 10) / 4, (h - 3 * 10) / 2, 10
		for i, pet in ipairs(Config.petsOfWorld[world]) do
			local color = Config.Rarity[pet.rarity].color
			local frame = Kit.make("Frame", {
				Name = "Pet" .. i, Position = UDim2.fromOffset(gap + (i - 1) % 4 * (cw + gap), gap + math.floor((i - 1) / 4) * (ch + gap)), Size = UDim2.fromOffset(cw, ch),
			}, surface)
			Kit.corner(frame, 14)
			frame.BackgroundColor3 = Color3.new(1, 1, 1)
			Kit.gradient(frame, Kit.paint(ItemStyle.cardPaint(color)))
			Kit.edges(frame, 5, 10)
			Kit.stroke(frame, 0, Look.Colors.Ink, 5)
			local size = math.floor(math.min(cw - 10, ch - 50))
			local box = Kit.make("Frame", {
				Name = "IconBox", BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 4), Size = UDim2.fromOffset(size, size),
			}, frame)
			local tool = PetModel.tool(pet)
			local picture = ItemIcon(tool, size, box)
			tool:Destroy()
			local name = ItemStyle.text(frame, {
				Name = "PetName", Text = pet.name, TextSize = 17, TextScaled = true, Position = UDim2.new(0, 6, 1, -46), Size = UDim2.new(1, -12, 0, 20),
				TextXAlignment = Enum.TextXAlignment.Center,
			})
			ItemStyle.text(frame, {
				Name = "Info", Text = string.format(T.weaponInfo, NumberFormat.short(pet.power)), TextSize = 16,
				Position = UDim2.new(0, 4, 1, -25), Size = UDim2.new(1, -8, 0, 20), TextXAlignment = Enum.TextXAlignment.Center,
			})
			local mark = ItemStyle.check(frame, UDim2.new(1, -7, 0, 7))
			Kit.make("UIScale", { Scale = 1.5 }, mark)
			board.cells[i] = { pet = pet, picture = picture, mark = mark, name = name }
		end
		paint(board)
		return board
	end

	local self = {}

	-- a few boards near the camera exist at a time
	function self.step(eye)
		for world = 1, #Config.Quests do
			local folder = zones:FindFirstChild(string.format("World%02d", world))
			local album = folder and folder:FindFirstChild("Album")
			local grid = album and album:FindFirstChild("Grid", true)
			local board = boards[world]
			local d = grid and (grid.Position - eye).Magnitude or math.huge
			if board and (d > FORGET or board.gui.Adornee ~= grid) then
				board.gui:Destroy()
				boards[world] = nil
			elseif not board and d < SEE then
				boards[world] = draw(world, grid)
				return                                      -- one board in a step, so that the game does not stop
			end
		end
	end

	local function refresh()
		for object, piece in pairs(pieces) do
			apply(object, piece, true)
			writeQuest(object, piece.world)
		end
	end
	local before = openWorld()
	player:GetAttributeChangedSignal("World"):Connect(function()
		refresh()
		local world = MapConfig.Worlds[openWorld()]
		local camera = Workspace.CurrentCamera
		if world and openWorld() == before + 1 and camera and math.abs(camera.CFrame.Position.Z - world.startZ) < 300 then
			for x = -36, 36, 9 do                               -- sparks along the whole barrier
				Fx.burst(Vector3.new(x, world.floorY + 4 + math.random() * 12, world.startZ - 2), Fx.PARTY, 6, 20)
			end
		end
		before = openWorld()
	end)
	player:GetAttributeChangedSignal("Quest"):Connect(refresh)
	player:GetAttributeChangedSignal("Album"):Connect(function()
		for _, board in pairs(boards) do
			paint(board)
		end
	end)
	return self
end

return ZoneView
