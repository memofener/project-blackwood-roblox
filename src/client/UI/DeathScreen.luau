--[[
	DeathScreen
	Shown while the local player is dead, with the respawn countdown. The server owns
	respawning (PlayerService); this is display only. The countdown runs on server time
	(the server's RespawnAt attribute), so it matches the real respawn.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Localization = require(ReplicatedStorage:WaitForChild("Shared").Localization)

local UI = script.Parent
local Theme = require(UI.Theme)
local Create = require(UI.Create)

local DeathScreen = {}
DeathScreen.__index = DeathScreen

function DeathScreen.new(root: Instance)
	local self = setmetatable({}, DeathScreen)
	self.Frame = Create.new("CanvasGroup", {
		Name = "DeathScreen",
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Color3.fromRGB(8, 0, 0),
		BackgroundTransparency = 0.25,
		GroupTransparency = 1,
		Visible = false,
		ZIndex = 25,
		Parent = root,
	})
	local title = Create.Text({
		Text = "",
		Font = Theme.Fonts.Title,
		TextSize = 52,
		TextColor3 = Theme.Colors.Danger,
		TextXAlignment = Enum.TextXAlignment.Center,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.45),
		Size = UDim2.new(1, 0, 0, 60),
		Parent = self.Frame,
	})
	Localization.Bind(title, "death.title")
	self.Countdown = Create.Text({
		Text = "",
		Font = Theme.Fonts.Body,
		TextColor3 = Theme.Colors.TextMuted,
		TextXAlignment = Enum.TextXAlignment.Center,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.53),
		Size = UDim2.new(1, 0, 0, 24),
		Parent = self.Frame,
	})
	return self
end

-- endsAt: server time (workspace:GetServerTimeNow()) of the respawn
function DeathScreen:Show(endsAt: number)
	local token = {}
	self.Token = token
	self.EndsAt = endsAt
	self.Frame.Visible = true
	TweenService:Create(self.Frame, TweenInfo.new(1.5), { GroupTransparency = 0 }):Play()
	task.spawn(function()
		while self.Token == token do
			local remaining = math.max(0, math.ceil(self.EndsAt - workspace:GetServerTimeNow()))
			self.Countdown.Text = if remaining > 0
				then Localization.T("death.countdown", { seconds = remaining })
				else Localization.T("death.waking")
			task.wait(0.25)
		end
	end)
end

-- Corrects the respawn time while shown (the server's RespawnAt can arrive a moment later).
function DeathScreen:SetEndsAt(endsAt: number)
	self.EndsAt = endsAt
end

function DeathScreen:Hide()
	self.Token = nil
	local fade = TweenService:Create(self.Frame, TweenInfo.new(0.8), { GroupTransparency = 1 })
	fade:Play()
	fade.Completed:Connect(function()
		if self.Token == nil then
			self.Frame.Visible = false
		end
	end)
end

return DeathScreen
