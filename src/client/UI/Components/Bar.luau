--[[
	Bar
	Labelled status bar (health, stamina, battery).

	  local bar = Bar.new(parent, { Label = "hud.health", Color = Theme.Colors.Health, LayoutOrder = 1 })
	  (Label is a localization key and stays translated when the language changes.)
	  bar:Set(72, 100)                 -- fraction from value / max, text "72"
	  bar:Set(40, 100, "40%")          -- custom value text
	  bar:SetColor(Theme.Colors.BatteryLow)
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Localization = require(ReplicatedStorage:WaitForChild("Shared").Localization)

local UI = script.Parent.Parent
local Theme = require(UI.Theme)
local Create = require(UI.Create)

local Bar = {}
Bar.__index = Bar

local FILL_TWEEN = TweenInfo.new(0.25, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)

function Bar.new(parent: Instance, options)
	local self = setmetatable({}, Bar)

	self.Frame = Create.new("CanvasGroup", {
		Name = options.Label,
		Size = UDim2.new(1, 0, 0, 22),
		BackgroundTransparency = 1,
		LayoutOrder = options.LayoutOrder or 0,
		Parent = parent,
	})
	local label = Create.Text({
		Name = "Label",
		Text = "",
		Font = Theme.Fonts.Heading,
		TextSize = Theme.TextSize.Small - 1,
		TextColor3 = Theme.Colors.TextMuted,
		Size = UDim2.new(0, 70, 1, 0),
		Parent = self.Frame,
	})
	Localization.Bind(label, options.Label)
	local track = Create.new("Frame", {
		Name = "Track",
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.new(0, 74, 0.5, 0),
		Size = UDim2.new(1, -124, 0, 8),
		BackgroundColor3 = Theme.Colors.Background,
		BackgroundTransparency = 0.25,
		BorderSizePixel = 0,
		Parent = self.Frame,
	}, { Create.Corner(UDim.new(0, 4)) })
	self.Fill = Create.new("Frame", {
		Name = "Fill",
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = options.Color,
		BorderSizePixel = 0,
		Parent = track,
	}, { Create.Corner(UDim.new(0, 4)) })
	self.ValueLabel = Create.Text({
		Name = "Value",
		Text = "",
		Font = Theme.Fonts.Body,
		TextSize = Theme.TextSize.Small,
		TextXAlignment = Enum.TextXAlignment.Right,
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.fromScale(1, 0),
		Size = UDim2.new(0, 44, 1, 0),
		Parent = self.Frame,
	})
	self.Fraction = 1
	return self
end

function Bar:Set(value: number, max: number, text: string?)
	local fraction = if max > 0 then math.clamp(value / max, 0, 1) else 0
	if math.abs(fraction - self.Fraction) > 0.001 then
		self.Fraction = fraction
		TweenService:Create(self.Fill, FILL_TWEEN, { Size = UDim2.fromScale(fraction, 1) }):Play()
	end
	self.ValueLabel.Text = text or tostring(math.floor(value + 0.5))
end

function Bar:SetColor(color: Color3)
	self.Fill.BackgroundColor3 = color
end

-- Fades the whole bar (used to hide the stamina bar while it is full).
function Bar:SetFaded(faded: boolean)
	TweenService:Create(self.Frame, TweenInfo.new(0.6), { GroupTransparency = if faded then 0.75 else 0 }):Play()
end

return Bar
