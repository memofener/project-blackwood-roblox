--[[
	Toggle
	Settings row for a boolean ("Toggle") or a fixed list of options ("Choice").
	Clicking the button flips / cycles the value.

	  local row = Toggle.new(parent, definition, currentValue, function(value) end)
	  row:Set(value)   -- update without firing the callback
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Localization = require(ReplicatedStorage:WaitForChild("Shared").Localization)

local UI = script.Parent.Parent
local Theme = require(UI.Theme)
local Create = require(UI.Create)
local Button = require(script.Parent.Button)

local Toggle = {}
Toggle.__index = Toggle

local function display(definition, value: any): string
	if definition.Type == "Toggle" then
		return Localization.T(if value then "ui.on" else "ui.off")
	end
	local labels = definition.OptionLabels
	return if labels and labels[value] then Localization.Resolve(labels[value]) else tostring(value)
end

local function nextValue(definition, value: any): any
	if definition.Type == "Toggle" then
		return not value
	end
	local options = definition.Options
	local index = table.find(options, value) or 0
	return options[index % #options + 1]
end

function Toggle.new(parent: Instance, definition, value: any, onChanged: (any) -> ())
	local self = setmetatable({}, Toggle)
	self.Definition = definition

	self.Frame = Create.new("Frame", {
		Name = definition.Key,
		BackgroundTransparency = 1,
		Size = UDim2.new(1, 0, 0, 34),
		LayoutOrder = definition.LayoutOrder or 0,
		Parent = parent,
	})
	local label = Create.Text({
		Text = "",
		Size = UDim2.new(0.42, 0, 1, 0),
		TextSize = Theme.TextSize.Body - 1,
		TextTruncate = Enum.TextTruncate.AtEnd,
		TextWrapped = false,
		Parent = self.Frame,
	})
	Localization.Bind(label, definition.Label)
	self.Button = Button.new(self.Frame, "", function()
		self:Set(nextValue(definition, self.Value))
		onChanged(self.Value)
	end, { Size = UDim2.new(0.56, 0, 0, 30), Name = "Value", TextSize = Theme.TextSize.Small + 1 })
	self.Button.Position = UDim2.new(0.44, 0, 0.5, -15)

	self:Set(value)
	local connection = Localization.LanguageChanged:Connect(function()
		self:Set(self.Value)
	end)
	self.Frame.Destroying:Connect(function()
		connection:Disconnect()
	end)
	return self
end

function Toggle:Set(value: any)
	self.Value = value
	self.Button.Text = display(self.Definition, value)
end

return Toggle
