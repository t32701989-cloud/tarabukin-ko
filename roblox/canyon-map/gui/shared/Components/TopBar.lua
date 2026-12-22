-- TopBar: the round buttons of the backpack and the settings. They stand in the top bar of Roblox, right after its own
-- menu and chat buttons: the ScreenGui uses the free part of that bar (ScreenInsets.TopbarSafeInsets).
local Root = script.Parent.Parent
local Kit = require(Root.Kit)
local SettingsStore = require(Root.Controllers.SettingsStore)

local TopBar = {}

-- windows: { inventory, settings }
function TopBar.start(gui, windows)
	local row = Kit.make("Frame", {
		Name = "TopBar", BackgroundTransparency = 1, AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 8, 1, -2), Size = UDim2.fromOffset(96, 44),
	}, gui)
	Kit.list(row, true, 8)
	local backpack = Kit.round(row, { name = "Backpack", order = 1, icon = "backpack", onClick = windows.inventory.toggle })
	local gear = Kit.round(row, { name = "Settings", order = 2, icon = "gear", onClick = windows.settings.toggle })
	windows.inventory.onState = backpack.setActive
	windows.settings.onState = gear.setActive
	-- with the interface switched off only the gear stays, so it can always be switched on again
	SettingsStore.bind("showInterface", function(on)
		backpack.holder.Visible = on
	end)
end

return TopBar
