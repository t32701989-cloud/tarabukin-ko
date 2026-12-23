-- Purchases: everything that is bought for Robux, the server part. Used by ShopServer. What is sold and the numbers from the page of the
-- game are in Config: Robux, Spins and Season.gamepass.
--   * developer products (ropes, money, spins) come through ProcessReceipt, every purchase is given once and saved at once
--   * game passes are asked from Roblox when a player joins and when he has bought one; they are the attributes PassMoney, PassLuck and
--     SeasonGold
--   * while a number is 0 the thing cannot be bought. Only in Studio the server gives it for free then, to try it out
local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")

local Shop = ReplicatedStorage:WaitForChild("Shop")
local Config = require(Shop:WaitForChild("Config"))
local Play = Shop:WaitForChild("Play")
local Data = require(ServerScriptService:WaitForChild("PlayerData"))

local Purchases = {}

local passes = { Config.SeasonPass }
for _, offer in ipairs(Config.Robux) do
	if offer.kind == "pass" then
		table.insert(passes, offer)
	end
end

local function byProduct(id)
	for _, list in ipairs({ Config.Robux, Config.Spins }) do
		for _, offer in ipairs(list) do
			if id ~= 0 and offer.product == id then
				return offer
			end
		end
	end
	return nil
end

local function give(player, offer)
	if offer.kind == "pass" then
		player:SetAttribute(offer.pass, true)
	elseif offer.kind == "rope" then
		Data.payRope(player, offer.name)
	elseif offer.kind == "money" then
		Data.add(player, "Money", offer.money)
	elseif offer.kind == "spins" then
		Data.addSpins(player, offer.spins)
	end
end

-- Roblox calls this for every paid developer product and asks again later until the answer is PurchaseGranted. A game may have
-- only one ProcessReceipt: products of other scripts have to be added here
MarketplaceService.ProcessReceipt = function(receipt)
	local player = Players:GetPlayerByUserId(receipt.PlayerId)
	local offer = byProduct(receipt.ProductId)
	if player and offer and Data.purchase(player, receipt.PurchaseId, function() give(player, offer) end) then
		Play:FireClient(player, "paid")
		return Enum.ProductPurchaseDecision.PurchaseGranted
	end
	return Enum.ProductPurchaseDecision.NotProcessedYet
end

MarketplaceService.PromptGamePassPurchaseFinished:Connect(function(player, id, bought)
	for _, offer in ipairs(passes) do
		if bought and offer.gamepass ~= 0 and offer.gamepass == id then
			give(player, offer)
			Play:FireClient(player, "paid")
		end
	end
end)

local function askPasses(player)
	for _, offer in ipairs(passes) do
		if offer.gamepass ~= 0 then
			task.spawn(function()
				for try = 1, 3 do
					local ok, owns = pcall(function()
						return MarketplaceService:UserOwnsGamePassAsync(player.UserId, offer.gamepass)
					end)
					if ok then
						if owns then
							give(player, offer)
						end
						return
					end
					task.wait(try * 2)
				end
			end)
		end
	end
end
Players.PlayerAdded:Connect(askPasses)
for _, player in ipairs(Players:GetPlayers()) do
	task.spawn(askPasses, player)
end

-- a free try in Studio. what: { list = "Robux" | "Spins" | "Season", index = number }
function Purchases.try(player, _, what)
	local offer = type(what) == "table" and Config.offer(what.list, what.index)
	if not offer then
		return false, "gone"
	elseif not RunService:IsStudio() or Config.offerId(offer) ~= 0 then
		return false, "robuxSoon"
	end
	give(player, offer)
	return true, "robuxTest"
end

return Purchases
