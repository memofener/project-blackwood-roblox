--[[
	Notifications
	Short toast messages (server Notify remote, local feedback). Newest on top, at most
	MAX_VISIBLE at once, each fades out after a few seconds.

	Kinds: "Info" (default), "Warning", "Item", "Party", "Story"
]]

local TweenService = game:GetService("TweenService")

local UI = script.Parent
local Theme = require(UI.Theme)
local Create = require(UI.Create)

local Notifications = {}
Notifications.__index = Notifications

local MAX_VISIBLE = 4
local LIFETIME = 4.5

local KIND_COLORS = {
	Info = Theme.Colors.TextMuted,
	Warning = Theme.Colors.Warning,
	Item = Theme.Colors.Item,
	Party = Theme.Colors.Party,
	Story = Theme.Colors.Accent,
}

function Notifications.new(root: Instance)
	local self = setmetatable({}, Notifications)
	self.Counter = 0
	self.Frame = Create.new("Frame", {
		Name = "Notifications",
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 64),
		Size = UDim2.new(0, 420, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundTransparency = 1,
		Parent = root,
	})
	Create.List(6, nil, Enum.HorizontalAlignment.Center).Parent = self.Frame
	return self
end

function Notifications:Push(text: string, kind: string?)
	self.Counter += 1
	local toast = Create.new("CanvasGroup", {
		Name = "Toast",
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundColor3 = Theme.Colors.Panel,
		BackgroundTransparency = Theme.PanelTransparency,
		GroupTransparency = 1,
		LayoutOrder = -self.Counter, -- newest first
		Parent = self.Frame,
	}, { Create.Corner(), Create.Padding(10, 16) })
	Create.new("Frame", {
		Name = "Accent",
		Size = UDim2.new(0, 3, 1, 0),
		Position = UDim2.fromOffset(-10, 0),
		BackgroundColor3 = KIND_COLORS[kind or "Info"] or KIND_COLORS.Info,
		BorderSizePixel = 0,
		Parent = toast,
	})
	Create.Text({
		Text = text,
		TextSize = Theme.TextSize.Body - 1,
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		Parent = toast,
	})
	TweenService:Create(toast, TweenInfo.new(0.3), { GroupTransparency = 0 }):Play()

	-- trim the oldest beyond the limit
	local toasts = {}
	for _, child in self.Frame:GetChildren() do
		if child:IsA("CanvasGroup") then
			table.insert(toasts, child)
		end
	end
	table.sort(toasts, function(a, b)
		return a.LayoutOrder < b.LayoutOrder
	end)
	for index = MAX_VISIBLE + 1, #toasts do
		toasts[index]:Destroy()
	end

	task.delay(LIFETIME, function()
		if toast.Parent then
			local fade = TweenService:Create(toast, TweenInfo.new(0.6), { GroupTransparency = 1 })
			fade:Play()
			fade.Completed:Wait()
			toast:Destroy()
		end
	end)
end

return Notifications
