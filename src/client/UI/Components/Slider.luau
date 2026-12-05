--[[
	Slider
	Settings row for a numeric value: label, [-] track [+], value text.
	Drag the track with mouse/touch; the -/+ buttons make it usable with a gamepad.

	  local slider = Slider.new(parent, definition, currentValue, function(value) end)
	  slider:Set(value)   -- update without firing the callback

	definition = { Label (localization key), Min, Max, Step } (see Shared/Config/Settings)
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Localization = require(ReplicatedStorage:WaitForChild("Shared").Localization)

local UI = script.Parent.Parent
local Theme = require(UI.Theme)
local Create = require(UI.Create)
local Button = require(script.Parent.Button)

local Slider = {}
Slider.__index = Slider

local function format(definition, value: number): string
	if definition.Max <= 1 then
		return ("%d%%"):format(math.floor(value * 100 + 0.5))
	elseif definition.Step >= 1 then
		return tostring(math.floor(value + 0.5))
	end
	local text = ("%.2f"):format(value)
	return if Localization.GetLanguage() == "de" then (string.gsub(text, "%.", ",")) else text
end

local function snap(definition, value: number): number
	local stepped = definition.Min + math.floor((value - definition.Min) / definition.Step + 0.5) * definition.Step
	return math.clamp(stepped, definition.Min, definition.Max)
end

function Slider.new(parent: Instance, definition, value: number, onChanged: (number) -> ())
	local self = setmetatable({}, Slider)
	self.Definition = definition
	self.OnChanged = onChanged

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
	local controls = Create.new("Frame", {
		BackgroundTransparency = 1,
		Position = UDim2.fromScale(0.44, 0),
		Size = UDim2.new(0.56, 0, 1, 0),
		Parent = self.Frame,
	})
	Button.new(controls, "-", function()
		self:_change(self.Value - definition.Step)
	end, { Size = UDim2.new(0, 28, 0, 28), Name = "Minus" }).Position = UDim2.new(0, 0, 0.5, -14)
	Button.new(controls, "+", function()
		self:_change(self.Value + definition.Step)
	end, { Size = UDim2.new(0, 28, 0, 28), Name = "Plus" }).Position = UDim2.new(1, -80, 0.5, -14)

	local track = Create.new("TextButton", {
		Name = "Track",
		Text = "",
		AutoButtonColor = false,
		Selectable = false,
		BackgroundColor3 = Theme.Colors.Background,
		BorderSizePixel = 0,
		Position = UDim2.new(0, 36, 0.5, -4),
		Size = UDim2.new(1, -124, 0, 8),
		Parent = controls,
	}, { Create.Corner(UDim.new(0, 4)) })
	self.Fill = Create.new("Frame", {
		BackgroundColor3 = Theme.Colors.Accent,
		BorderSizePixel = 0,
		Size = UDim2.fromScale(0, 1),
		Parent = track,
	}, { Create.Corner(UDim.new(0, 4)) })
	self.ValueLabel = Create.Text({
		Text = "",
		TextXAlignment = Enum.TextXAlignment.Right,
		TextSize = Theme.TextSize.Small + 1,
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.fromScale(1, 0),
		Size = UDim2.new(0, 46, 1, 0),
		Parent = controls,
	})

	-- dragging
	local dragging: InputObject? = nil
	local function updateFromX(x: number)
		local alpha = math.clamp((x - track.AbsolutePosition.X) / math.max(track.AbsoluteSize.X, 1), 0, 1)
		self:_change(definition.Min + (definition.Max - definition.Min) * alpha)
	end
	track.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			dragging = input
			updateFromX(input.Position.X)
		end
	end)
	self._changedConnection = UserInputService.InputChanged:Connect(function(input)
		if not dragging then
			return
		end
		local isMouse = input.UserInputType == Enum.UserInputType.MouseMovement
			and dragging.UserInputType == Enum.UserInputType.MouseButton1
		if isMouse or input == dragging then
			updateFromX(input.Position.X)
		end
	end)
	self._endedConnection = UserInputService.InputEnded:Connect(function(input)
		if dragging and (input == dragging or input.UserInputType == Enum.UserInputType.MouseButton1) then
			dragging = nil
		end
	end)
	local languageConnection = Localization.LanguageChanged:Connect(function()
		self:Set(self.Value) -- decimal separator
	end)
	self.Frame.Destroying:Connect(function()
		self._changedConnection:Disconnect()
		self._endedConnection:Disconnect()
		languageConnection:Disconnect()
	end)

	self:Set(value)
	return self
end

function Slider:Set(value: number)
	local definition = self.Definition
	self.Value = snap(definition, value)
	local alpha = (self.Value - definition.Min) / (definition.Max - definition.Min)
	self.Fill.Size = UDim2.fromScale(alpha, 1)
	self.ValueLabel.Text = format(definition, self.Value)
end

function Slider:_change(value: number)
	local before = self.Value
	self:Set(value)
	if self.Value ~= before then
		self.OnChanged(self.Value)
	end
end

return Slider
