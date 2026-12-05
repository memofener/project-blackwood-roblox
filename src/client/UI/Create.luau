--[[
	Create
	Tiny declarative helper for building UI in code.

	  Create.new("TextLabel", { Text = "Hi", Parent = frame }, { Create.Corner() })

	"Parent" is applied last so the instance is fully configured before it appears.
]]

local Theme = require(script.Parent.Theme)

local Create = {}

function Create.new(className: string, properties: { [string]: any }?, children: { Instance }?): any
	local instance: any = Instance.new(className)
	local parent = nil
	if properties then
		for key, value in properties do
			if key == "Parent" then
				parent = value
			else
				instance[key] = value
			end
		end
	end
	if children then
		for _, child in children do
			child.Parent = instance
		end
	end
	if parent then
		instance.Parent = parent
	end
	return instance
end

function Create.Corner(radius: UDim?): UICorner
	return Create.new("UICorner", { CornerRadius = radius or Theme.CornerRadius })
end

function Create.Padding(all: number, horizontal: number?): UIPadding
	local h = UDim.new(0, horizontal or all)
	local v = UDim.new(0, all)
	return Create.new("UIPadding", { PaddingLeft = h, PaddingRight = h, PaddingTop = v, PaddingBottom = v })
end

function Create.Stroke(color: Color3?, thickness: number?, transparency: number?): UIStroke
	return Create.new("UIStroke", {
		Color = color or Theme.Colors.Stroke,
		Thickness = thickness or 1,
		Transparency = transparency or 0.4,
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
	})
end

function Create.List(padding: number?, direction: Enum.FillDirection?, alignment: Enum.HorizontalAlignment?): UIListLayout
	return Create.new("UIListLayout", {
		Padding = UDim.new(0, padding or 6),
		FillDirection = direction or Enum.FillDirection.Vertical,
		HorizontalAlignment = alignment or Enum.HorizontalAlignment.Left,
		SortOrder = Enum.SortOrder.LayoutOrder,
	})
end

-- Plain text label with theme defaults.
function Create.Text(properties: { [string]: any }): TextLabel
	local defaults = {
		BackgroundTransparency = 1,
		Font = Theme.Fonts.Body,
		TextSize = Theme.TextSize.Body,
		TextColor3 = Theme.Colors.Text,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextWrapped = true,
	}
	for key, value in properties do
		defaults[key] = value
	end
	return Create.new("TextLabel", defaults)
end

-- Dark rounded panel.
function Create.Panel(properties: { [string]: any }): Frame
	local defaults = {
		BackgroundColor3 = Theme.Colors.Panel,
		BackgroundTransparency = Theme.PanelTransparency,
		BorderSizePixel = 0,
	}
	for key, value in properties do
		defaults[key] = value
	end
	local frame = Create.new("Frame", defaults)
	Create.Corner().Parent = frame
	Create.Stroke().Parent = frame
	return frame
end

return Create
