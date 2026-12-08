--[[
	DownedScreen
	Shown while the local player is downed (Phase 5): a red edge, what happened, that a
	teammate can help, and how long until the player passes out. The server owns the
	downed state and its timer (HealthService, BleedOutEndsAt); this is display only.
	Lighter than the death screen: the player can still see and crawl.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Localization = require(ReplicatedStorage:WaitForChild("Shared").Localization)

local UI = script.Parent
local Theme = require(UI.Theme)
local Create = require(UI.Create)

local DownedScreen = {}
DownedScreen.__index = DownedScreen

function DownedScreen.new(root: Instance)
	local self = setmetatable({}, DownedScreen)
	self.Frame = Create.new("CanvasGroup", {
		Name = "DownedScreen",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		GroupTransparency = 1,
		Visible = false,
		ZIndex = 24,
		Parent = root,
	})
	-- red edge: a transparent centre fading to dark red at the borders
	Create.new("Frame", {
		Name = "Edge",
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Color3.fromRGB(90, 0, 0),
		BackgroundTransparency = 0,
		BorderSizePixel = 0,
		Parent = self.Frame,
	}, {
		Create.new("UIGradient", {
			Rotation = 90,
			Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 0.35),
				NumberSequenceKeypoint.new(0.3, 0.9),
				NumberSequenceKeypoint.new(0.7, 0.9),
				NumberSequenceKeypoint.new(1, 0.35),
			}),
		}),
	})
	local title = Create.Text({
		Text = "",
		Font = Theme.Fonts.Title,
		TextSize = 40,
		TextColor3 = Theme.Colors.Danger,
		TextXAlignment = Enum.TextXAlignment.Center,
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.fromScale(0.5, 0.16),
		Size = UDim2.new(1, 0, 0, 46),
		Parent = self.Frame,
	})
	Localization.Bind(title, "downed.title")
	local help = Create.Text({
		Text = "",
		Font = Theme.Fonts.Body,
		TextColor3 = Theme.Colors.Text,
		TextXAlignment = Enum.TextXAlignment.Center,
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0.16, 52),
		Size = UDim2.new(0.8, 0, 0, 24),
		Parent = self.Frame,
	})
	Localization.Bind(help, "downed.help")
	self.Countdown = Create.Text({
		Text = "",
		Font = Theme.Fonts.Body,
		TextColor3 = Theme.Colors.TextMuted,
		TextXAlignment = Enum.TextXAlignment.Center,
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0.16, 80),
		Size = UDim2.new(0.8, 0, 0, 24),
		Parent = self.Frame,
	})
	return self
end

-- endsAt: server time (workspace:GetServerTimeNow()) when the player passes out, or nil
-- when there is no timer.
function DownedScreen:Show(endsAt: number?)
	self.EndsAt = endsAt
	if self.Token then
		return -- already shown; the loop below reads the new EndsAt
	end
	local token = {}
	self.Token = token
	self.Frame.Visible = true
	TweenService:Create(self.Frame, TweenInfo.new(0.6), { GroupTransparency = 0 }):Play()
	task.spawn(function()
		while self.Token == token do
			local endsAtNow = self.EndsAt
			if endsAtNow then
				local remaining = math.max(0, math.ceil(endsAtNow - workspace:GetServerTimeNow()))
				self.Countdown.Text = Localization.T("downed.countdown", { seconds = remaining })
			else
				self.Countdown.Text = ""
			end
			task.wait(0.25)
		end
	end)
end

function DownedScreen:Hide()
	if not self.Token then
		return
	end
	self.Token = nil
	local fade = TweenService:Create(self.Frame, TweenInfo.new(0.5), { GroupTransparency = 1 })
	fade:Play()
	fade.Completed:Connect(function()
		if self.Token == nil then
			self.Frame.Visible = false
		end
	end)
end

return DownedScreen
