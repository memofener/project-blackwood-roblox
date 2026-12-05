--[[
	HintPanel
	Small tutorial card on the right side of the screen ("Tipp: [F] Taschenlampe").
	Display only: TutorialController decides which hint to show and when.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Localization = require(ReplicatedStorage:WaitForChild("Shared").Localization)

local UI = script.Parent
local Theme = require(UI.Theme)
local Create = require(UI.Create)

local HintPanel = {}
HintPanel.__index = HintPanel

function HintPanel.new(root: Instance)
	local self = setmetatable({}, HintPanel)
	self.Frame = Create.new("CanvasGroup", {
		Name = "Hint",
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -24, 0.42, 0),
		Size = UDim2.new(0, 300, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundColor3 = Theme.Colors.Panel,
		BackgroundTransparency = Theme.PanelTransparency,
		GroupTransparency = 1,
		Visible = false,
		Parent = root,
	}, { Create.Corner(), Create.Padding(12, 16), Create.List(4) })
	local title = Create.Text({
		Text = "",
		Font = Theme.Fonts.Heading,
		TextSize = Theme.TextSize.Small,
		TextColor3 = Theme.Colors.Accent,
		Size = UDim2.new(1, 0, 0, 16),
		LayoutOrder = 1,
		Parent = self.Frame,
	})
	Localization.Bind(title, "hint.title")
	self.Text = Create.Text({
		Text = "",
		TextSize = Theme.TextSize.Body - 1,
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		LayoutOrder = 2,
		Parent = self.Frame,
	})
	return self
end

function HintPanel:Show(text: string)
	self.Text.Text = text
	self.Frame.Visible = true
	TweenService:Create(self.Frame, TweenInfo.new(0.4), { GroupTransparency = 0 }):Play()
end

function HintPanel:Hide()
	local fade = TweenService:Create(self.Frame, TweenInfo.new(0.6), { GroupTransparency = 1 })
	fade:Play()
	fade.Completed:Connect(function()
		if self.Frame.GroupTransparency >= 0.99 then
			self.Frame.Visible = false
		end
	end)
end

return HintPanel
