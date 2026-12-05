--[[
	DocumentReader
	Full-screen reader for notes, newspapers, posters, logs and phone screens
	(Shared/Data/Documents). Each Style gets its own paper colour and typeface so documents
	feel physical. Texts come from the language tables (doc.<id>.title / .subtitle / .body)
	and follow language changes while the reader is open.

	The reader is opened by the server's OpenDocument remote (the server decides what a
	player may read) or from the journal in the pause menu.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Localization = require(ReplicatedStorage:WaitForChild("Shared").Localization)

local UI = script.Parent
local Theme = require(UI.Theme)
local Create = require(UI.Create)
local Button = require(UI.Components.Button)

local DocumentReader = {}
DocumentReader.__index = DocumentReader

local function rgb(r, g, b)
	return Color3.fromRGB(r, g, b)
end

local STYLES = {
	Note = {
		Paper = rgb(246, 226, 126),
		Ink = rgb(36, 36, 60),
		TitleFont = Theme.Fonts.Note,
		BodyFont = Theme.Fonts.Note,
		BodySize = 24,
		Width = 460,
	},
	Newspaper = {
		Paper = rgb(226, 220, 204),
		Ink = rgb(28, 28, 28),
		TitleFont = Enum.Font.Garamond,
		BodyFont = Theme.Fonts.Newspaper,
		BodySize = 17,
		Width = 620,
	},
	Poster = {
		Paper = rgb(238, 236, 228),
		Ink = rgb(20, 20, 20),
		TitleFont = Theme.Fonts.Poster,
		BodyFont = Theme.Fonts.Body,
		BodySize = 18,
		Width = 480,
	},
	Log = {
		Paper = rgb(214, 208, 186),
		Ink = rgb(40, 38, 34),
		TitleFont = Theme.Fonts.Log,
		BodyFont = Theme.Fonts.Log,
		BodySize = 18,
		Width = 560,
	},
	-- a phone lock screen / notification list (dark, narrow, rounded)
	Phone = {
		Paper = rgb(16, 18, 24),
		Ink = rgb(226, 230, 238),
		TitleFont = Enum.Font.GothamMedium,
		BodyFont = Enum.Font.Gotham,
		BodySize = 17,
		Width = 360,
		Corner = 26,
	},
}

function DocumentReader.new(root: Instance, onCloseRequested: () -> ())
	local self = setmetatable({}, DocumentReader)
	self.IsOpen = false

	self.Frame = Create.new("CanvasGroup", {
		Name = "DocumentReader",
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Color3.new(0, 0, 0),
		BackgroundTransparency = 0.35,
		GroupTransparency = 1,
		Visible = false,
		ZIndex = 20,
		Parent = root,
	})
	self.Paper = Create.new("Frame", {
		Name = "Paper",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.48),
		Size = UDim2.new(0, 520, 0.72, 0),
		BorderSizePixel = 0,
		Parent = self.Frame,
	}, {
		Create.new("UISizeConstraint", { MaxSize = Vector2.new(math.huge, 640) }),
	})
	self.Corner = Create.Corner(UDim.new(0, 3))
	self.Corner.Parent = self.Paper
	self.Scroll = Create.new("ScrollingFrame", {
		Name = "Content",
		Size = UDim2.new(1, 0, 1, 0),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		CanvasSize = UDim2.new(),
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		ScrollBarThickness = 5,
		ScrollBarImageColor3 = rgb(60, 60, 60),
		Selectable = true, -- gamepad scrolling
		Parent = self.Paper,
	}, { Create.Padding(26, 32), Create.List(10) })
	self.Title = Create.Text({
		Name = "Title",
		TextXAlignment = Enum.TextXAlignment.Center,
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		LayoutOrder = 1,
		Parent = self.Scroll,
	})
	self.Subtitle = Create.Text({
		Name = "Subtitle",
		TextXAlignment = Enum.TextXAlignment.Center,
		Font = Theme.Fonts.Small,
		TextSize = Theme.TextSize.Small + 1,
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		LayoutOrder = 2,
		Parent = self.Scroll,
	})
	self.Body = Create.Text({
		Name = "Body",
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		LayoutOrder = 3,
		Parent = self.Scroll,
	})

	self.CloseButton = Button.new(self.Frame, "ui.close", onCloseRequested, {
		Size = UDim2.new(0, 160, 0, 40),
		Name = "Close",
	})
	self.CloseButton.AnchorPoint = Vector2.new(0.5, 0)
	self.CloseButton.Position = UDim2.new(0.5, 0, 0.88, 0)
	self.Hint = Create.Text({
		Text = "",
		TextXAlignment = Enum.TextXAlignment.Center,
		TextColor3 = Theme.Colors.TextMuted,
		TextSize = Theme.TextSize.Small,
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0.88, 46),
		Size = UDim2.new(0, 300, 0, 18),
		Parent = self.Frame,
	})
	return self
end

-- documentId: key prefix doc.<id>; closeHint: localization key (or "" for none)
function DocumentReader:Open(documentId: string, document, closeHint: string)
	local style = STYLES[document.Style] or STYLES.Note
	local prefix = "doc." .. documentId
	self.Paper.BackgroundColor3 = style.Paper
	self.Paper.Size = UDim2.new(0, style.Width, 0.72, 0)
	self.Corner.CornerRadius = UDim.new(0, style.Corner or 3)
	Localization.Bind(self.Title, prefix .. ".title")
	self.Title.Font = style.TitleFont
	self.Title.TextSize = if document.Style == "Poster" then 44 elseif document.Style == "Phone" then 22 else 28
	self.Title.TextColor3 = style.Ink
	if Localization.Has(prefix .. ".subtitle") then
		Localization.Bind(self.Subtitle, prefix .. ".subtitle")
	else
		Localization.Unbind(self.Subtitle)
		self.Subtitle.Text = ""
	end
	self.Subtitle.TextColor3 = style.Ink:Lerp(style.Paper, 0.35)
	Localization.Bind(self.Body, prefix .. ".body")
	self.Body.Font = style.BodyFont
	self.Body.TextSize = style.BodySize
	self.Body.TextColor3 = style.Ink
	self.Body.TextXAlignment = if document.Style == "Poster" then Enum.TextXAlignment.Center else Enum.TextXAlignment.Left
	self.Scroll.CanvasPosition = Vector2.zero
	if closeHint ~= "" then
		Localization.Bind(self.Hint, closeHint)
	else
		Localization.Unbind(self.Hint)
		self.Hint.Text = ""
	end

	self.IsOpen = true
	self.Frame.Visible = true
	TweenService:Create(self.Frame, TweenInfo.new(0.25), { GroupTransparency = 0 }):Play()
end

function DocumentReader:Close()
	if not self.IsOpen then
		return
	end
	self.IsOpen = false
	local fade = TweenService:Create(self.Frame, TweenInfo.new(0.2), { GroupTransparency = 1 })
	fade:Play()
	fade.Completed:Connect(function()
		if not self.IsOpen then
			self.Frame.Visible = false
		end
	end)
end

return DocumentReader
