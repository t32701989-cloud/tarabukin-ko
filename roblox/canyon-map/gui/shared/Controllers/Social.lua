-- Social: the size of the standard chat and the window that invites friends.
local Players = game:GetService("Players")
local SocialService = game:GetService("SocialService")
local StarterGui = game:GetService("StarterGui")
local TextChatService = game:GetService("TextChatService")

local Config = require(script.Parent.Parent.Config)
local Kit = require(script.Parent.Parent.Kit)

local Social = {}

-- The chat stays in its usual place in the top left corner and is opened by the button of Roblox. It is a little
-- lower than usual, so that it does not cover the buttons on the left; on touch screens it starts closed.
function Social.start(touch)
	if TextChatService.ChatVersion == Enum.ChatVersion.TextChatService then
		local window = TextChatService:FindFirstChildOfClass("ChatWindowConfiguration")
			or TextChatService:WaitForChild("ChatWindowConfiguration", 5)
		if window then
			window.HeightScale = 0.6
			window.WidthScale = 0.85
		end
	end
	if touch then
		pcall(function()
			StarterGui:SetCore("ChatActive", false)
		end)
	end
end

local asking = false
function Social.invite()
	if asking then
		return
	end
	asking = true
	local player = Players.LocalPlayer
	local ok, can = pcall(function()
		return SocialService:CanSendGameInviteAsync(player)
	end)
	if ok and can then
		ok = pcall(function()
			SocialService:PromptGameInvite(player)
		end)
	end
	asking = false
	if not (ok and can) then
		Kit.toast(Config.Text.inviteFailed)
	end
end

return Social
