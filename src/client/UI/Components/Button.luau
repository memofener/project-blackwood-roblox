--[[
	Button
	Themed text button. Works with mouse, touch and gamepad (Selectable, Activated).

	  Button.new(parent, "Resume", function() ... end, { LayoutOrder = 1, Primary = true })

	Button.OnClick is an optional global hook (set by UIController) used to play the UI
	click sound without making components depend on the audio system.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Localization = require(ReplicatedStorage:WaitForChild("Shared").Localization)

local UI = script.Parent.Parent
local Theme = require(UI.Theme)
local Create = require(UI.Create)

local Button = {}

Button.OnClick = nil :: (() -> ())?

function Button.new(parent: Instance, text: string, onActivated: () -> (), options): TextButton
	options = options or {}
	local primary = options.Primary == true
	local baseColor = if primary then Theme.Colors.Accent else Theme.Colors.PanelLight
	local hoverColor = baseColor:Lerp(Color3.new(1, 1, 1), 0.12)
	local button = Create.new("TextButton", {
		Name = options.Name or text,
		Text = text,
		Font = Theme.Fonts.Heading,
		TextSize = options.TextSize or Theme.TextSize.Body,
		TextColor3 = if primary then Theme.Colors.Background else Theme.Colors.Text,
		BackgroundColor3 = baseColor,
		BackgroundTransparency = 0.05,
		AutoButtonColor = false,
		BorderSizePixel = 0,
		Size = options.Size or UDim2.new(1, 0, 0, 40),
		LayoutOrder = options.LayoutOrder or 0,
		Selectable = true,
		Parent = parent,
	}, { Create.Corner() })
	if Localization.LooksLikeKey(text) then
		Localization.Bind(button, text)
	end
	local function setHover(hovered: boolean)
		button.BackgroundColor3 = if hovered then hoverColor else baseColor
	end
	button.MouseEnter:Connect(function()
		setHover(true)
	end)
	button.MouseLeave:Connect(function()
		setHover(false)
	end)
	button.SelectionGained:Connect(function()
		setHover(true)
	end)
	button.SelectionLost:Connect(function()
		setHover(false)
	end)
	button.Activated:Connect(function()
		local hook = Button.OnClick
		if hook then
			hook()
		end
		onActivated()
	end)
	return button
end

return Button
