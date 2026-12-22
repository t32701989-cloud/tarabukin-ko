-- Layout: one place that knows the screen. Works in the safe area of the ScreenGui (below the Roblox
-- top bar, without notches) and tells every panel how big it should be.
local UserInputService = game:GetService("UserInputService")

local Layout = {}

local listeners = {}
local gui = nil
local info = nil

local function measure()
	local size = gui.AbsoluteSize
	local w, h = size.X, size.Y
	local touch = UserInputService.TouchEnabled and not UserInputService.MouseEnabled
	local phone = touch and math.min(w, h) <= 500
	local scale
	if phone then
		scale = math.clamp(math.min(w, h) / 330, 0.92, 1.1)      -- buttons stay at least 44 points wide
	elseif touch then
		scale = math.clamp(math.min(w, h) / 760, 1, 1.35)
	else
		scale = math.clamp(math.min(h / 860, w / 1200), 0.9, 1.8)
	end
	-- hud = 1: the buttons and numbers on the screen are as big as on a 1920 x 1080 screen
	local hud
	if phone then
		hud = math.clamp(math.min(w, h) / 560, 0.56, 0.62)
	elseif touch then
		hud = math.clamp(math.min(w, h) / 900, 0.72, 1)
	else
		hud = math.clamp(math.min(h / 1022, w / 1700), 0.64, 1.7)
	end
	local narrow = w < 600
	return {
		hud = hud,
		-- top of the column with big buttons on the left; on phones the numbers stand right under it
		column = math.floor(phone and (narrow and math.max(h * 0.26, 234) or 8) or h * 0.437 - 80 * hud),
		width = w,
		height = h,
		scale = scale,
		touch = touch,
		phone = phone,
		narrow = narrow,
		keyboard = UserInputService.KeyboardEnabled and not touch,
	}
end

function Layout.get()
	return info
end

-- Calls fn(info) now and after every change of the screen or of the input device.
function Layout.bind(fn)
	table.insert(listeners, fn)
	fn(info)
end

function Layout.start(screenGui)
	gui = screenGui
	info = measure()
	local function update()
		info = measure()
		for _, fn in ipairs(listeners) do
			fn(info)
		end
	end
	gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(update)
	UserInputService:GetPropertyChangedSignal("KeyboardEnabled"):Connect(update)
	UserInputService:GetPropertyChangedSignal("MouseEnabled"):Connect(update)
	UserInputService:GetPropertyChangedSignal("TouchEnabled"):Connect(update)
end

return Layout
