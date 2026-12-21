-- StatSource: reads a player statistic and reports every change.
-- Looks for leaderstats.<name> (IntValue / NumberValue) first, then for the player attribute <name>.
-- Both belong to the server, the interface only reads them.
local StatSource = {}

local function findValue(player, name)
	local stats = player:FindFirstChild("leaderstats")
	local value = stats and stats:FindFirstChild(name)
	if value and (value:IsA("IntValue") or value:IsA("NumberValue")) then
		return value
	end
	return nil
end

-- callback(number) or callback(nil) when this statistic does not exist yet
function StatSource.watch(player, name, callback)
	local value, connection = nil, nil
	local function push()
		local v
		if value then
			v = value.Value
		else
			v = player:GetAttribute(name)
		end
		if type(v) ~= "number" or v ~= v then
			v = nil
		end
		callback(v)
	end
	local function attach()
		local found = findValue(player, name)
		if found ~= value then
			if connection then
				connection:Disconnect()
				connection = nil
			end
			value = found
			if value then
				connection = value:GetPropertyChangedSignal("Value"):Connect(push)
			end
			push()
		end
	end
	local function watchFolder(folder)
		if folder.Name == "leaderstats" then
			folder.ChildAdded:Connect(attach)
			folder.ChildRemoved:Connect(function() task.defer(attach) end)
			attach()
		end
	end
	player:GetAttributeChangedSignal(name):Connect(push)
	player.ChildAdded:Connect(watchFolder)
	player.ChildRemoved:Connect(function(child)
		if child.Name == "leaderstats" then
			attach()
		end
	end)
	local existing = player:FindFirstChild("leaderstats")
	if existing then
		watchFolder(existing)
	end
	if not value then
		push()
	end
end

return StatSource
