-- Buy: the client part of the purchases for Robux, one for all windows. The server part is Purchases.
--   * the number of the offer is not 0: the window of Roblox opens, there the player confirms or not
--   * the number is 0: the text robuxSoon; in Studio the thing is given for free, to try it out
local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shop = script.Parent
local Config = require(Shop:WaitForChild("Config"))
local Kit = require(ReplicatedStorage:WaitForChild("GameGui"):WaitForChild("Kit"))

local T = Config.Text
local player = Players.LocalPlayer
local Buy = {}

-- this player has it for ever already
function Buy.owned(offer)
	return offer.kind == "pass" and player:GetAttribute(offer.pass) == true or offer.kind == "rope" and Config.has(player:GetAttribute("Paid"), offer.name)
end

-- list, index: see Config.offer
function Buy.ask(list, index)
	local offer = Config.offer(list, index)
	local id = Config.offerId(offer)
	if Buy.owned(offer) then
		Kit.toast(T.robuxMine)
	elseif offer.random and player:GetAttribute("SpinShop") ~= true then
		Kit.toast(T.robuxClosed)
	elseif id ~= 0 and offer.gamepass then
		MarketplaceService:PromptGamePassPurchase(player, id)
	elseif id ~= 0 then
		MarketplaceService:PromptProductPurchase(player, id)
	elseif RunService:IsStudio() then
		local ok, _, text = pcall(function()
			return Shop.Action:InvokeServer("try", { list = list, index = index })
		end)
		Kit.toast(ok and T[text] or T.wait)
	else
		Kit.toast(T.robuxSoon)
	end
end

-- writes the real price from the page of the game into this label
function Buy.price(offer, label)
	local id = Config.offerId(offer)
	if id ~= 0 then
		task.spawn(function()
			local ok, info = pcall(function()
				return MarketplaceService:GetProductInfo(id, offer.gamepass and Enum.InfoType.GamePass or Enum.InfoType.Product)
			end)
			if ok and info and info.PriceInRobux then
				label.Text = tostring(info.PriceInRobux)
			end
		end)
	end
end

return Buy
