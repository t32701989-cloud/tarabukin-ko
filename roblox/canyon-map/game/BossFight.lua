-- BossFight: the giant pet that comes to the edge of the spawn every 30 minutes, the server part. All players pull him together:
-- a click is one pull, every player who joins makes the boss stronger by the same number of clicks, so it does not matter how many
-- play. During a jerk clicks do not count. Rewards depend on the own share. GameServer calls step() and tap().
-- Clients see one invisible part "Boss" in workspace.CanyonPlay with attributes: Pet, State (come, fight, won, lost), Fight and Ends
-- (times of workspace:GetServerTimeNow()), Health 1..0, Jerk; players on the rope have BossPull = true and BossShare in percent.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Shop = ReplicatedStorage:WaitForChild("Shop")
local Config = require(Shop:WaitForChild("Config"))
local Play = Shop:WaitForChild("Play")
local Data = require(ServerScriptService:WaitForChild("PlayerData"))

local C = Config.Boss
local random = Random.new()

local legends, epics = {}, {}    -- the boss is a legendary pet, a prize an epic one of the world of the player
for _, pet in ipairs(Config.Pets) do
	if pet.rarity == 4 then
		table.insert(legends, pet)
	elseif pet.rarity == 3 then
		epics[pet.world] = epics[pet.world] or {}
		table.insert(epics[pet.world], pet)
	end
end

local BossFight = {}
local stage = nil
local slot = nil                 -- the number of the last half hour
local fight = nil                -- { part, state, fight, ends, pullers = { [player] = { done, need, force } }, jerkAt, jerkEnd, shownAt }

local function between(range)
	return random:NextNumber(range[1], range[2])
end

local function setState(state)
	fight.state = state
	fight.part:SetAttribute("State", state)
end

local function begin(now)
	local part = Instance.new("Part")
	part.Name = "Boss"
	part.Size, part.Transparency = Vector3.new(1, 1, 1), 1
	part.Anchored, part.CanCollide, part.CanTouch, part.CanQuery = true, false, false, false
	part.CFrame = CFrame.new(0, -30, -130)               -- under the middle of the spawn: every client gets it, wherever its player stands there
	part:SetAttribute("Pet", legends[slot % #legends + 1].index)
	part:SetAttribute("Fight", now + C.come)
	part:SetAttribute("Ends", now + C.come + C.time)
	part:SetAttribute("Health", 1)
	part:SetAttribute("Jerk", false)
	fight = { part = part, fight = now + C.come, ends = now + C.come + C.time, pullers = {}, jerkAt = now + C.come + between(C.calm), jerkFrom = 0, jerkEnd = 0, shownAt = 0 }
	setState("come")
	part.Parent = stage
end

local function totals()
	local done, need = 0, 0
	for player, p in pairs(fight.pullers) do
		if player.Parent then
			done, need = done + p.done, need + p.need
		else                                                 -- he has left: what he has not done is not asked from the others
			done, need = done + p.done, need + math.min(p.done, p.need)
		end
	end
	return done, need
end

local function finish(won)
	setState(won and "won" or "lost")
	fight.gone = workspace:GetServerTimeNow() + (won and 7 or 4)
	local list, all = {}, 0
	for player, p in pairs(fight.pullers) do
		all = all + p.done
		if player.Parent and Data.get(player) and p.done >= p.need * 0.03 then
			table.insert(list, { player = player, done = p.done, share = math.min(1, p.done / p.need) })
		end
	end
	table.sort(list, function(a, b) return a.done > b.done end)
	for place, p in ipairs(list) do
		local player = p.player
		local world = math.clamp(player:GetAttribute("World") or 1, 1, #Config.Quests)
		local part = won and (0.4 + 0.6 * p.share) * (place == 1 and #list > 1 and C.first or 1) or C.lost * p.share
		local money = Config.worldMoney(C.reward * part, world)
		local pet = won and p.share >= 0.5 and random:NextNumber() < C.pet and epics[world][random:NextInteger(1, #epics[world])] or nil
		if pet and not Data.receivePet(player, pet) then         -- the pen is full
			money, pet = money + pet.price, nil
		end
		local coins = won and math.max(1, math.floor(Config.Coins.boss * p.share + 0.5)) or 0
		Data.add(player, "Money", money)
		Data.add(player, "Coins", coins)
		Data.points(player, won and Config.Season.boss * p.share or 0)
		Play:FireClient(player, "bossPrize", { won = won, money = money, coins = coins, pet = pet and pet.index or nil, place = place, count = #list, share = math.floor(p.done / all * 100 + 0.5) })
	end
end

local function clear()
	for player in pairs(fight.pullers) do
		player:SetAttribute("BossPull", nil)
		player:SetAttribute("BossShare", nil)
	end
	fight.part:Destroy()
	fight = nil
end

function BossFight.start(folder)
	stage = folder
end

-- one click of a player at the edge
function BossFight.tap(player)
	local now = workspace:GetServerTimeNow()
	if not fight or fight.state ~= "fight" then
		return
	end
	local p = fight.pullers[player]
	if not p then
		local force = 1 + C.level * (Config.level(Data.stat(player, "Strength")) - 1)
		p = { done = 0, need = C.each * force, force = force }
		fight.pullers[player] = p
		player:SetAttribute("BossPull", true)
	end
	if now >= fight.jerkEnd or now < fight.jerkFrom + 0.3 then      -- the first moment of a jerk is forgiven: the message has to come first
		p.done = p.done + p.force
	end
end

function BossFight.step()
	local now = workspace:GetServerTimeNow()
	local this = math.floor(now / C.every)
	slot = slot or this                                          -- a new server waits for the next half hour
	if not fight then
		if this ~= slot then
			slot = this
			begin(now)
		end
		return
	end
	if fight.state == "come" then
		if now >= fight.fight then
			setState("fight")
		end
	elseif fight.state == "fight" then
		if now >= fight.jerkAt then
			fight.jerkFrom, fight.jerkEnd = now, now + between(C.jerkTime)
			fight.jerkAt = fight.jerkEnd + between(C.calm)
		end
		fight.part:SetAttribute("Jerk", now < fight.jerkEnd)
		local done, need = totals()
		if now >= fight.shownAt then
			fight.shownAt = now + 0.25
			fight.part:SetAttribute("Health", need > 0 and math.clamp(1 - done / need, 0, 1) or 1)
			for player, p in pairs(fight.pullers) do
				if player.Parent then
					player:SetAttribute("BossShare", done > 0 and math.floor(p.done / done * 100 + 0.5) or 0)
				end
			end
		end
		if need > 0 and done >= need then
			fight.part:SetAttribute("Health", 0)
			finish(true)
		elseif now >= fight.ends then
			finish(false)
		end
	elseif now >= fight.gone then
		clear()
	end
end

return BossFight
