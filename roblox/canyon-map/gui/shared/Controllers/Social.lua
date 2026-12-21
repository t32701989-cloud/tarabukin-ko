-- Social: the chat button and the friends button, both use the standard Roblox systems.
local Players = game:GetService("Players")
local SocialService = game:GetService("SocialService")
local StarterGui = game:GetService("StarterGui")
local TextChatService = game:GetService("TextChatService")

local Config = require(script.Parent.Parent.Config)
local Kit = require(script.Parent.Parent.Kit)

local Social = {}

local window, input = nil, nil
local listeners = {}
local open = true

local function notify()
	for _, fn in ipairs(listeners) do
		fn(open)
	end
end

function Social.setChat(on)
	if window then
		window.Enabled = on
		if input then
			input.Enabled = on
		end
	else
		local ok = pcall(function()
			StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.Chat, on)
		end)
		if not ok then
			Kit.toast(Config.Text.chatFailed)
			return
		end
	end
	open = on
	notify()
end

function Social.toggleChat()
	Social.setChat(not open)
end

function Social.onChat(fn)
	table.insert(listeners, fn)
	fn(open)
end

-- The chat window normally covers the top left corner, where our buttons are. It is moved to the lower
-- left on a computer and to the upper right on touch screens, away from the movement controls.
function Social.start(touch)
	if TextChatService.ChatVersion == Enum.ChatVersion.TextChatService then
		window = TextChatService:FindFirstChildOfClass("ChatWindowConfiguration")
			or TextChatService:WaitForChild("ChatWindowConfiguration", 5)
		input = TextChatService:FindFirstChildOfClass("ChatInputBarConfiguration")
	end
	if window then
		window.HorizontalAlignment = touch and Enum.HorizontalAlignment.Right or Enum.HorizontalAlignment.Left
		window.VerticalAlignment = touch and Enum.VerticalAlignment.Top or Enum.VerticalAlignment.Bottom
		window.HeightScale = 0.8
		window.WidthScale = 0.85
		window:GetPropertyChangedSignal("Enabled"):Connect(function()
			if open ~= window.Enabled then
				open = window.Enabled
				notify()
			end
		end)
	end
	Social.setChat(not touch)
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
