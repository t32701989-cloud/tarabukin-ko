-- GuiClient: starts the interface. All parts live in ReplicatedStorage.GameGui.
local ContextActionService = game:GetService("ContextActionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterGui = game:GetService("StarterGui")
local UserInputService = game:GetService("UserInputService")

local Root = ReplicatedStorage:WaitForChild("GameGui")
local Components = Root:WaitForChild("Components")
local Controllers = Root:WaitForChild("Controllers")

local Config = require(Root:WaitForChild("Config"))
local Kit = require(Root:WaitForChild("Kit"))
local Layout = require(Controllers:WaitForChild("Layout"))
local Equipment = require(Controllers:WaitForChild("Equipment"))
local SettingsStore = require(Controllers:WaitForChild("SettingsStore"))
local Social = require(Controllers:WaitForChild("Social"))
local Audio = require(Controllers:WaitForChild("Audio"))
local Graphics = require(Controllers:WaitForChild("Graphics"))

local playerGui = Players.LocalPlayer:WaitForChild("PlayerGui")

local function screen(name, displayOrder, insets)
	return Kit.make("ScreenGui", {
		Name = name, ResetOnSpawn = false, DisplayOrder = displayOrder, ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		ScreenInsets = insets or Enum.ScreenInsets.CoreUISafeInsets,
	}, playerGui)
end
local hud = screen("GameHud", 5)
local topGui = screen("GameTopBar", 6, Enum.ScreenInsets.TopbarSafeInsets)
local windowsGui = screen("GameWindows", 20)

Layout.start(hud)
Kit.setupWindows(windowsGui)
Kit.setupToast(windowsGui)
Layout.bind(function(info)
	-- on phones the panel of the game is at the top, the messages stand under it (and above the windows)
	Kit.toastLayout(math.min(info.width - 24, 640 * info.scale), info.phone and math.floor((info.narrow and 72 or 104) * info.scale) or 10, info.phone and 16 or math.floor(22 * info.scale))
end)
Equipment.start()

-- our equipment bar replaces the standard one (the items are the same)
task.spawn(function()
	for _ = 1, 20 do
		if pcall(function() StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.Backpack, false) end) then
			return
		end
		task.wait(0.5)
	end
end)

local windows = {}
windows.inventory = require(Components:WaitForChild("InventoryWindow")).create(windowsGui)
windows.settings = require(Components:WaitForChild("SettingsWindow")).create(windowsGui, windows)
windows.menu = require(Components:WaitForChild("MenuWindow")).create(windowsGui, windows)
require(Components:WaitForChild("TopBar")).start(topGui, windows)
require(Components:WaitForChild("StatsPanel")).start(hud)
require(Components:WaitForChild("Hotbar")).start(hud)

SettingsStore.start(Root:WaitForChild("Remotes"))
task.spawn(Social.start, Layout.get().touch)
task.spawn(Audio.start)
task.spawn(Graphics.start)

-- keyboard
local slotOfKey = {}
for i, key in ipairs(Config.SlotKeys) do
	if i <= Config.HotbarSlots then
		slotOfKey[key] = i
	end
end
UserInputService.InputBegan:Connect(function(input, processed)
	if processed or UserInputService:GetFocusedTextBox() then
		return
	end
	local key = input.KeyCode
	if slotOfKey[key] then
		Equipment.toggleSlot(slotOfKey[key])
	elseif key == Config.BackpackKey then
		windows.inventory.toggle()
	elseif key == Config.MenuKey then
		windows.menu.toggle()
	end
end)

-- gamepad: the bumpers switch items, as in the standard Roblox bar
ContextActionService:BindAction("GameGuiCycleItems", function(_, state, input)
	if state == Enum.UserInputState.Begin then
		Equipment.cycle(input.KeyCode == Enum.KeyCode.ButtonR1 and 1 or -1)
	end
	return Enum.ContextActionResult.Pass
end, false, Enum.KeyCode.ButtonL1, Enum.KeyCode.ButtonR1)
