--[[
	ScreenTabs
	Header strip shared by the inventory and the journal screen: two tabs to switch
	between them, a key hint and a close button. Works with mouse, touch and gamepad.

	  local tabs = ScreenTabs.new(panel, "Inventory", {
	      Switch = function(name) ... end,   -- "Inventory" | "Journal"
	      Close = function() ... end,
	  }, style)
	  tabs:SetHint("[I] oder [E]: schließen")

	style (optional) colours the strip for the screen: { Text, Muted, Accent, Button }.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Localization = require(ReplicatedStorage:WaitForChild("Shared").Localization)

local UI = script.Parent.Parent
local Theme = require(UI.Theme)
local Create = require(UI.Create)
local Button = require(UI.Components.Button)

local ScreenTabs = {}
ScreenTabs.__index = ScreenTabs

local TABS = {
	{ Name = "Inventory", Label = "pause.tab.inventory" },
	{ Name = "Journal", Label = "pause.tab.journal" },
}

ScreenTabs.Height = 40

function ScreenTabs.new(parent: Instance, active: string, callbacks, style)
	local self = setmetatable({}, ScreenTabs)
	style = style or {}
	self.Frame = Create.new("Frame", {
		Name = "Tabs",
		BackgroundTransparency = 1,
		Size = UDim2.new(1, 0, 0, ScreenTabs.Height),
		Parent = parent,
	})
	local row = Create.new("Frame", {
		BackgroundTransparency = 1,
		Size = UDim2.new(0, 300, 1, 0),
		Parent = self.Frame,
	}, { Create.List(8, Enum.FillDirection.Horizontal) })
	self.Buttons = {}
	for index, tab in TABS do
		local button = Button.new(row, tab.Label, function()
			if tab.Name ~= active then
				callbacks.Switch(tab.Name)
			end
		end, { Size = UDim2.new(0, 140, 1, 0), LayoutOrder = index, Name = tab.Name })
		if tab.Name == active then
			button.TextColor3 = style.Accent or Theme.Colors.Accent
			Create.new("Frame", {
				Name = "Underline",
				AnchorPoint = Vector2.new(0.5, 1),
				Position = UDim2.fromScale(0.5, 1),
				Size = UDim2.new(1, -24, 0, 2),
				BackgroundColor3 = style.Accent or Theme.Colors.Accent,
				BorderSizePixel = 0,
				Parent = button,
			})
		end
		self.Buttons[tab.Name] = button
	end

	self.CloseButton = Button.new(self.Frame, "×", function()
		callbacks.Close()
	end, { Size = UDim2.fromOffset(ScreenTabs.Height, ScreenTabs.Height), Name = "Close", TextSize = 26 })
	self.CloseButton.AnchorPoint = Vector2.new(1, 0)
	self.CloseButton.Position = UDim2.fromScale(1, 0)

	self.Hint = Create.Text({
		Name = "Hint",
		Text = "",
		TextSize = Theme.TextSize.Small,
		TextColor3 = style.Muted or Theme.Colors.TextMuted,
		TextXAlignment = Enum.TextXAlignment.Right,
		TextWrapped = false,
		TextTruncate = Enum.TextTruncate.AtEnd,
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -(ScreenTabs.Height + 12), 0, 0),
		Size = UDim2.new(1, -(300 + ScreenTabs.Height + 24), 1, 0),
		Parent = self.Frame,
	})
	return self
end

-- text: already translated (built by UIController for the current input device)
function ScreenTabs:SetHint(text: string)
	self.Hint.Text = text
end

-- Tab label for another screen, translated (used in hints).
function ScreenTabs.Label(name: string): string
	for _, tab in TABS do
		if tab.Name == name then
			return Localization.T(tab.Label)
		end
	end
	return name
end

return ScreenTabs
