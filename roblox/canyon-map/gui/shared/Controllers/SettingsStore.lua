-- SettingsStore: the player's settings on the client. Loads them from the server, sends changes back
-- (the server checks and saves them) and tells the interface when something changes.
local Config = require(script.Parent.Parent.Config)

local SettingsStore = {}

local values = Config.cleanSettings(nil)
local listeners = {}
local remotes = nil
local sendToken = 0
local loadedOnce = false         -- nothing is sent before the saved settings have arrived
local touched = {}            -- changed by the player before the server answered

SettingsStore.persistent = nil  -- true / false when known: does the server keep the settings after leaving

local function notify(key)
	for _, l in ipairs(listeners) do
		if l.key == nil or l.key == key then
			l.fn(values[key], key)
		end
	end
end

function SettingsStore.get(key)
	return values[key]
end

local function send()
	if not (remotes and loadedOnce) then
		return
	end
	-- a slider makes many changes in a row: only the last state is sent
	sendToken = sendToken + 1
	local mine = sendToken
	task.delay(0.6, function()
		if mine == sendToken then
			remotes.SaveSettings:FireServer(values)
		end
	end)
end

function SettingsStore.set(key, value)
	if values[key] == value then
		return
	end
	values[key] = value
	touched[key] = true
	notify(key)
	send()
end

-- fn(value, key) now and after every change
function SettingsStore.bind(key, fn)
	table.insert(listeners, { key = key, fn = fn })
	fn(values[key], key)
end

function SettingsStore.start(folder)
	remotes = folder
	task.spawn(function()
		local ok, loaded, persistent = pcall(function()
			return folder.GetSettings:InvokeServer()
		end)
		SettingsStore.persistent = ok and persistent == true
		if ok then
			local clean = Config.cleanSettings(loaded)
			for key, value in pairs(clean) do
				if not touched[key] and values[key] ~= value then
					values[key] = value
					notify(key)
				end
			end
		end
		loadedOnce = true
		if next(touched) then
			send()
		end
		if SettingsStore.onLoaded then
			SettingsStore.onLoaded()
		end
	end)
end

return SettingsStore
