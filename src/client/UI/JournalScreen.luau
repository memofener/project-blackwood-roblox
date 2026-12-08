--[[
	JournalScreen
	The party's journal as a screen of its own (J, or L1 / R1 from the inventory, or the
	journal button on touch), drawn as an open notebook:

	  left page   AUFGABEN: the main quest with the steps reached so far (done ones struck
	              through), then the side quests (running with their current step,
	              finished ones marked)
	  right page  DOKUMENTE: every document found or shared with the party; choosing one
	              opens it in the document reader on top of the journal

	The screen only shows what the callbacks return and follows language changes.

	callbacks = {
		GetJournal() -> {
			Quest = { Title (key), Steps = { { Text (key), Done (bool) } } }?,
			Sides = { { Title (key), Summary (key)?, Text (key)?, Done (bool) } },
			Documents = { { Id, Title (key) } },
		},
		OpenDocument(id), Switch(screenName), Close(),
	}
]]

local GuiService = game:GetService("GuiService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Localization = require(ReplicatedStorage:WaitForChild("Shared").Localization)

local UI = script.Parent
local Theme = require(UI.Theme)
local Create = require(UI.Create)
local Button = require(UI.Components.Button)
local ScreenTabs = require(UI.Components.ScreenTabs)

local JournalScreen = {}
JournalScreen.__index = JournalScreen

local function rgb(r, g, b)
	return Color3.fromRGB(r, g, b)
end

local STYLE = {
	Cover = rgb(54, 39, 29),
	CoverStroke = rgb(28, 20, 15),
	Spine = rgb(34, 25, 19),
	PaperLeft = rgb(228, 218, 192),
	PaperRight = rgb(232, 222, 197),
	Margin = rgb(196, 122, 110),
	Ink = rgb(38, 34, 30),
	InkMuted = rgb(112, 100, 84),
	InkDone = rgb(132, 122, 104),
	InkRed = rgb(126, 44, 34),
	Highlight = rgb(206, 192, 160),
}

local BOOK_SIZE = Vector2.new(860, 520)
local MARGIN_X = 30 -- the red margin line on each page

local function clear(container: Instance)
	for _, child in container:GetChildren() do
		if child:IsA("GuiObject") then
			child:Destroy()
		end
	end
end

local function escape(text: string): string
	return (text:gsub("&", "&amp;"):gsub("<", "&lt;"):gsub(">", "&gt;"))
end

-- One paper page with a margin line and a scrolling content area.
local function page(parent: Instance, name: string, color: Color3, position: UDim2): ScrollingFrame
	local paper = Create.new("Frame", {
		Name = name,
		Position = position,
		Size = UDim2.new(0.5, -15, 1, -20),
		BackgroundColor3 = color,
		BorderSizePixel = 0,
		Parent = parent,
	}, { Create.Corner(UDim.new(0, 4)) })
	Create.new("Frame", {
		Name = "Margin",
		Position = UDim2.fromOffset(MARGIN_X, 0),
		Size = UDim2.new(0, 1, 1, 0),
		BackgroundColor3 = STYLE.Margin,
		BackgroundTransparency = 0.3,
		BorderSizePixel = 0,
		Parent = paper,
	})
	return Create.new("ScrollingFrame", {
		Name = "Content",
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Size = UDim2.fromScale(1, 1),
		CanvasSize = UDim2.new(),
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		ScrollBarThickness = 4,
		ScrollBarImageColor3 = STYLE.InkMuted,
		Selectable = true, -- a gamepad can scroll a long page
		Parent = paper,
	}, {
		Create.List(6),
		Create.new("UIPadding", {
			PaddingLeft = UDim.new(0, MARGIN_X + 12),
			PaddingRight = UDim.new(0, 16),
			PaddingTop = UDim.new(0, 16),
			PaddingBottom = UDim.new(0, 16),
		}),
	})
end

function JournalScreen.new(root: Instance, callbacks)
	local self = setmetatable({}, JournalScreen)
	self.Callbacks = callbacks
	self.IsOpen = false
	self.DocumentButtons = {} :: { [string]: GuiObject }
	self.LastDocument = nil :: string?

	self.Frame = Create.new("Frame", {
		Name = "JournalScreen",
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Color3.new(0, 0, 0),
		BackgroundTransparency = 0.35,
		Visible = false,
		ZIndex = 15,
		Parent = root,
	})
	local container = Create.new("Frame", {
		Name = "Container",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(BOOK_SIZE.X, BOOK_SIZE.Y + ScreenTabs.Height + 10),
		BackgroundTransparency = 1,
		Parent = self.Frame,
	})
	self.Tabs = ScreenTabs.new(container, "Journal", {
		Switch = function(name)
			callbacks.Switch(name)
		end,
		Close = function()
			callbacks.Close()
		end,
	})

	local book = Create.new("Frame", {
		Name = "Book",
		Position = UDim2.fromOffset(0, ScreenTabs.Height + 10),
		Size = UDim2.fromOffset(BOOK_SIZE.X, BOOK_SIZE.Y),
		BackgroundColor3 = STYLE.Cover,
		BorderSizePixel = 0,
		Parent = container,
	}, {
		Create.Corner(UDim.new(0, 10)),
		Create.Stroke(STYLE.CoverStroke, 2, 0),
	})
	self.Left = page(book, "LeftPage", STYLE.PaperLeft, UDim2.fromOffset(10, 10))
	self.Right = page(book, "RightPage", STYLE.PaperRight, UDim2.new(0.5, 5, 0, 10))
	Create.new("Frame", {
		Name = "Spine",
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 6),
		Size = UDim2.new(0, 8, 1, -12),
		BackgroundColor3 = STYLE.Spine,
		BorderSizePixel = 0,
		Parent = book,
	}, { Create.Corner(UDim.new(0, 3)) })

	Localization.LanguageChanged:Connect(function()
		if self.IsOpen then
			self:Refresh()
		end
	end)
	return self
end

--[[ Writing on the pages ------------------------------------------------------------------ ]]

local function write(parent: Instance, order: number, text: string, properties)
	local defaults = {
		Text = text,
		Font = Theme.Fonts.Note,
		TextSize = 20,
		TextColor3 = STYLE.Ink,
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		LayoutOrder = order,
		Parent = parent,
	}
	for key, value in properties or {} do
		defaults[key] = value
	end
	return Create.Text(defaults)
end

local function heading(parent: Instance, order: number, key: string)
	return write(parent, order, Localization.T(key), {
		Font = Theme.Fonts.Title,
		TextSize = 18,
		TextColor3 = STYLE.InkRed,
		Size = UDim2.new(1, 0, 0, 30),
		AutomaticSize = Enum.AutomaticSize.None,
		TextYAlignment = Enum.TextYAlignment.Bottom,
	})
end

function JournalScreen:_writeTasks(journal)
	local parent = self.Left
	clear(parent)
	local order = 0
	local function nextOrder(): number
		order += 1
		return order
	end

	heading(parent, nextOrder(), "journal.tasks")
	local quest = journal.Quest
	if quest then
		write(parent, nextOrder(), Localization.T(quest.Title), { Font = Theme.Fonts.Title, TextSize = 20 })
		for _, step in quest.Steps do
			local text = escape(Localization.T(step.Text))
			write(parent, nextOrder(), if step.Done then "✓  <s>" .. text .. "</s>" else "–  " .. text, {
				RichText = true,
				TextColor3 = if step.Done then STYLE.InkDone else STYLE.Ink,
			})
		end
	else
		write(parent, nextOrder(), Localization.T("journal.no_task"), { TextColor3 = STYLE.InkMuted })
	end

	local sides = journal.Sides or {}
	if #sides > 0 then
		write(parent, nextOrder(), "", { Size = UDim2.new(1, 0, 0, 8), AutomaticSize = Enum.AutomaticSize.None })
		heading(parent, nextOrder(), "journal.side")
		for _, side in sides do
			local title = Localization.T(side.Title)
			if side.Done then
				title ..= "  —  " .. Localization.T("journal.side_done")
			end
			write(parent, nextOrder(), title, {
				Font = Theme.Fonts.Title,
				TextSize = 17,
				TextColor3 = if side.Done then STYLE.InkDone else STYLE.Ink,
			})
			if side.Summary then
				write(parent, nextOrder(), Localization.T(side.Summary), { TextSize = 17, TextColor3 = STYLE.InkMuted })
			end
			if side.Text and not side.Done then
				write(parent, nextOrder(), "»  " .. Localization.T(side.Text))
			end
		end
	end
end

function JournalScreen:_writeDocuments(journal)
	local parent = self.Right
	clear(parent)
	table.clear(self.DocumentButtons)
	heading(parent, 1, "journal.documents")
	if #journal.Documents == 0 then
		write(parent, 2, Localization.T("journal.empty"), { TextSize = 18, TextColor3 = STYLE.InkMuted })
		return
	end
	for index, entry in journal.Documents do
		local entryButton = Create.new("TextButton", {
			Name = entry.Id,
			Text = "–  " .. Localization.T(entry.Title),
			Font = Theme.Fonts.Log,
			TextSize = 17,
			TextColor3 = STYLE.Ink,
			TextXAlignment = Enum.TextXAlignment.Left,
			TextWrapped = true,
			AutoButtonColor = false,
			BackgroundColor3 = STYLE.Highlight,
			BackgroundTransparency = 1,
			BorderSizePixel = 0,
			Size = UDim2.new(1, 0, 0, 0),
			AutomaticSize = Enum.AutomaticSize.Y,
			LayoutOrder = index + 1,
			Selectable = true,
			Parent = parent,
		}, { Create.Corner(UDim.new(0, 3)), Create.Padding(5, 6) })
		local function setHover(hovered: boolean)
			entryButton.BackgroundTransparency = if hovered then 0.2 else 1
		end
		entryButton.MouseEnter:Connect(function()
			setHover(true)
		end)
		entryButton.MouseLeave:Connect(function()
			setHover(false)
		end)
		entryButton.SelectionGained:Connect(function()
			setHover(true)
		end)
		entryButton.SelectionLost:Connect(function()
			setHover(false)
		end)
		entryButton.Activated:Connect(function()
			local hook = Button.OnClick
			if hook then
				hook()
			end
			self.LastDocument = entry.Id
			self.Callbacks.OpenDocument(entry.Id)
		end)
		self.DocumentButtons[entry.Id] = entryButton
	end
end

--[[ Public ------------------------------------------------------------------------------ ]]

-- Rewrites both pages; a gamepad selection inside the journal stays on its document.
function JournalScreen:Refresh()
	local selectedObject = GuiService.SelectedObject
	local selectedDocument: string? = nil
	if selectedObject and selectedObject:IsDescendantOf(self.Frame) then
		for id, entryButton in self.DocumentButtons do
			if entryButton == selectedObject then
				selectedDocument = id
			end
		end
		selectedDocument = selectedDocument or ""
	end
	local journal = self.Callbacks.GetJournal()
	self:_writeTasks(journal)
	self:_writeDocuments(journal)
	if selectedDocument then
		GuiService.SelectedObject = self.DocumentButtons[selectedDocument] or self:SelectionTarget()
	end
end

-- Where a gamepad starts: the last opened document, the first document, else the
-- tasks page (scrollable).
function JournalScreen:SelectionTarget(): GuiObject
	local last = self.LastDocument and self.DocumentButtons[self.LastDocument]
	if last then
		return last
	end
	local first, firstOrder = nil, math.huge
	for _, entryButton in self.DocumentButtons do
		if entryButton.LayoutOrder < firstOrder then
			first, firstOrder = entryButton, entryButton.LayoutOrder
		end
	end
	return first or self.Left
end

function JournalScreen:SetHint(text: string)
	self.Tabs:SetHint(text)
end

function JournalScreen:Open()
	self.IsOpen = true
	self:Refresh()
	self.Frame.Visible = true
end

function JournalScreen:Close()
	self.IsOpen = false
	self.Frame.Visible = false
end

return JournalScreen
