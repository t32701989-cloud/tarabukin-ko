--!strict
-- The game of a host is kept: day, money, everything that is built, the things of the players. ServerScriptService.Story.Save
local DataStoreService = game:GetService("DataStoreService")
local RunService = game:GetService("RunService")

local Save = {}
local store: any = nil

local function open(): any
	if not store then
		local ok, result = pcall(function()
			return DataStoreService:GetDataStore("BunkerStory1")
		end)
		if ok then
			store = result
		end
	end
	return store
end

-- the kept game, nil when there is none; the second value: false when Roblox gave no answer
function Save.read(host: number): (any, boolean)
	local s = open()
	if not s then
		return nil, false
	end
	for try = 1, 3 do
		local ok, value = pcall(function()
			return s:GetAsync("h" .. host)
		end)
		if ok then
			if type(value) == "table" and type(value.day) == "number" and type(value.have) == "table" then
				return value, true
			end
			return nil, true
		end
		if RunService:IsStudio() then
			return nil, false                                   -- Studio without access to the saves: do not wait
		end
		task.wait(try)
	end
	return nil, false
end

function Save.write(host: number, value: any): boolean
	local s = open()
	if not s then
		return false
	end
	for try = 1, 3 do
		local ok, message = pcall(function()
			s:SetAsync("h" .. host, value)
		end)
		if ok then
			return true
		end
		if RunService:IsStudio() then
			return false
		end
		warn("Bunker: the game was not saved, try " .. try .. ": " .. tostring(message))
		task.wait(try * 2)
	end
	return false
end

return Save
