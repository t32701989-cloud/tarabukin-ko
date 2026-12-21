-- GuiServer: the server side of the interface.
--   * makes sure every player has Strength, Coins and Money (attributes, start at 0). Only the server can
--     change them for everybody:  player:SetAttribute("Coins", player:GetAttribute("Coins") + 10)
--     If your game makes leaderstats with the same names, the interface shows leaderstats instead.
--   * keeps the interface settings of every player in a DataStore.
-- It does not give items and does not add money: that is the job of the game itself.
local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")

local GameGui = ReplicatedStorage:WaitForChild("GameGui")
local Config = require(GameGui:WaitForChild("Config"))
local Remotes = GameGui:WaitForChild("Remotes")

for _, name in ipairs({ "Music", "SFX" }) do
	if not SoundService:FindFirstChild(name) then
		local group = Instance.new("SoundGroup")
		group.Name = name
		group.Parent = SoundService
	end
end

-- not available in Studio until "Enable Studio Access to API Services" is on, and in an unpublished place
local store = nil
pcall(function()
	store = DataStoreService:GetDataStore("GuiSettings_v1")
end)

local sessions = {}      -- player -> { settings, loaded, persistent, dirty }

local function load(player)
	local session = { settings = Config.cleanSettings(nil), loaded = false, persistent = false, dirty = false }
	sessions[player] = session
	if store then
		local ok, data = pcall(function()
			return store:GetAsync("p" .. player.UserId)
		end)
		session.persistent = ok
		if ok and not session.dirty then
			session.settings = Config.cleanSettings(data)
		end
	end
	session.loaded = true
end

local function save(player)
	local session = sessions[player]
	sessions[player] = nil
	if session and session.dirty and store then
		local ok, message = pcall(function()
			store:SetAsync("p" .. player.UserId, session.settings)
		end)
		if not ok then
			warn("GuiServer: settings of " .. player.Name .. " were not saved: " .. tostring(message))
		end
	end
end

local function join(player)
	if sessions[player] then
		return
	end
	for _, stat in ipairs(Config.Stats) do
		if player:GetAttribute(stat.name) == nil then
			player:SetAttribute(stat.name, 0)
		end
	end
	load(player)
end

Remotes.GetSettings.OnServerInvoke = function(player)
	local deadline = os.clock() + 15
	while not (sessions[player] and sessions[player].loaded) do
		if os.clock() > deadline or player.Parent == nil then
			return nil, false
		end
		task.wait(0.1)
	end
	return sessions[player].settings, sessions[player].persistent
end

-- The message only changes the memory of the server; the DataStore is written once, when the player leaves.
Remotes.SaveSettings.OnServerEvent:Connect(function(player, raw)
	local session = sessions[player]
	if session and type(raw) == "table" then
		session.settings = Config.cleanSettings(raw)
		session.dirty = true
	end
end)

Players.PlayerAdded:Connect(join)
Players.PlayerRemoving:Connect(save)
for _, player in ipairs(Players:GetPlayers()) do
	task.spawn(join, player)
end
game:BindToClose(function()
	local waiting = 0
	for _, player in ipairs(Players:GetPlayers()) do
		waiting = waiting + 1
		task.spawn(function()
			save(player)
			waiting = waiting - 1
		end)
	end
	while waiting > 0 do
		task.wait()
	end
end)
