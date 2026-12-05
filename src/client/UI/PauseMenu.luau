--[[
	PauseMenu
	Settings, controls and the session journal. The game is multiplayer, so "pause" does
	not stop the world: it frees the cursor and blocks gameplay input for this player only.

	Tabs:
	  Settings - generated from Shared/Config/Settings (Slider / Toggle / Choice rows)
	  Controls - current keyboard / gamepad bindings
	  Journal  - documents read this session (re-open them)
]]

local UserInputService = game:GetService("UserInputService")

local UI = script.Parent
local Theme = require(UI.Theme)
local Create = require(UI.Create)
local Button = require(UI.Components.Button)
local Slider = require(UI.Components.Slider)
local Toggle = require(UI.Components.Toggle)

local PauseMenu = {}
PauseMenu.__index = PauseMenu

local CATEGORY_ORDER = { "Controls", "Camera", "Audio", "Graphics" }

--[[
	callbacks = {
		GetSetting(key) -> value, SetSetting(key, value),
		GetBindings() -> { { Label, Keyboard = {KeyCode}, Gamepad = {KeyCode} } },
		GetJournal() -> { { Id, Title } }, OpenDocument(id),
		Resume(),
	}
]]
function PauseMenu.new(root: Instance, definitions, callbacks, versionText: string)
	local self = setmetatable({}, PauseMenu)
	self.Callbacks = callbacks
	self.Definitions = definitions
	self.IsOpen = false
	self.Rows = {}

	self.Frame = Create.new("Frame", {
		Name = "PauseMenu",
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Color3.new(0, 0, 0),
		BackgroundTransparency = 0.4,
		Visible = false,
		ZIndex = 30,
		Parent = root,
	})
	local panel = Create.Panel({
		Name = "Panel",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.new(0, 640, 0.8, 0),
		BackgroundTransparency = 0.05,
		Parent = self.Frame,
	})
	Create.new("UISizeConstraint", { MaxSize = Vector2.new(math.huge, 620) }).Parent = panel
	Create.Padding(18, 22).Parent = panel

	Create.Text({
		Text = "BLACKWOOD",
		Font = Theme.Fonts.Title,
		TextSize = 30,
		Size = UDim2.new(1, 0, 0, 34),
		Parent = panel,
	})
	Create.Text({
		Text = versionText,
		Font = Theme.Fonts.Small,
		TextSize = Theme.TextSize.Small,
		TextColor3 = Theme.Colors.TextMuted,
		TextXAlignment = Enum.TextXAlignment.Right,
		Size = UDim2.new(1, 0, 0, 34),
		Parent = panel,
	})

	-- tab buttons
	local tabs = Create.new("Frame", {
		Name = "Tabs",
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(0, 44),
		Size = UDim2.new(1, 0, 0, 36),
		Parent = panel,
	})
	Create.List(8, Enum.FillDirection.Horizontal).Parent = tabs
	self.Pages = {}
	self.TabButtons = {}
	local pageArea = Create.new("Frame", {
		Name = "Pages",
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(0, 92),
		Size = UDim2.new(1, 0, 1, -146),
		Parent = panel,
	})
	for index, name in { "Settings", "Controls", "Journal" } do
		self.TabButtons[name] = Button.new(tabs, name, function()
			self:ShowTab(name)
		end, { Size = UDim2.new(0, 130, 1, 0), LayoutOrder = index })
		self.Pages[name] = Create.new("ScrollingFrame", {
			Name = name,
			Size = UDim2.fromScale(1, 1),
			BackgroundTransparency = 1,
			BorderSizePixel = 0,
			CanvasSize = UDim2.new(),
			AutomaticCanvasSize = Enum.AutomaticSize.Y,
			ScrollBarThickness = 5,
			Visible = false,
			Parent = pageArea,
		}, { Create.List(6), Create.Padding(2, 4) })
	end

	-- footer
	self.ResumeButton = Button.new(panel, "Resume", function()
		callbacks.Resume()
	end, { Primary = true, Size = UDim2.new(0, 180, 0, 42) })
	self.ResumeButton.AnchorPoint = Vector2.new(1, 1)
	self.ResumeButton.Position = UDim2.fromScale(1, 1)
	Create.Text({
		Text = "Co-op: other players keep playing while this menu is open.",
		TextColor3 = Theme.Colors.TextMuted,
		TextSize = Theme.TextSize.Small,
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.fromScale(0, 1),
		Size = UDim2.new(1, -200, 0, 42),
		Parent = panel,
	})

	self:_buildSettings()
	return self
end

function PauseMenu:_buildSettings()
	local page = self.Pages.Settings
	local order = 0
	for _, category in CATEGORY_ORDER do
		order += 1
		Create.Text({
			Text = string.upper(category),
			Font = Theme.Fonts.Heading,
			TextSize = Theme.TextSize.Small,
			TextColor3 = Theme.Colors.Accent,
			Size = UDim2.new(1, 0, 0, 26),
			TextYAlignment = Enum.TextYAlignment.Bottom,
			LayoutOrder = order,
			Parent = page,
		})
		for _, definition in self.Definitions do
			if definition.Category == category then
				order += 1
				local row
				local value = self.Callbacks.GetSetting(definition.Key)
				local function onChanged(newValue)
					self.Callbacks.SetSetting(definition.Key, newValue)
				end
				if definition.Type == "Slider" then
					row = Slider.new(page, definition, value, onChanged)
				else
					row = Toggle.new(page, definition, value, onChanged)
				end
				row.Frame.LayoutOrder = order
				self.Rows[definition.Key] = row
			end
		end
	end
end

local function keyName(keyCode: Enum.KeyCode): string
	local text = UserInputService:GetStringForKeyCode(keyCode)
	if text == nil or text == "" then
		text = keyCode.Name
	end
	return text
end

function PauseMenu:_refreshControls()
	local page = self.Pages.Controls
	for _, child in page:GetChildren() do
		if child:IsA("GuiObject") then
			child:Destroy()
		end
	end
	local rows = self.Callbacks.GetBindings()
	for index, binding in rows do
		local keyboard, gamepad = {}, {}
		for _, keyCode in binding.Keyboard or {} do
			table.insert(keyboard, keyName(keyCode))
		end
		for _, keyCode in binding.Gamepad or {} do
			table.insert(gamepad, (keyCode.Name:gsub("^Button", "")))
		end
		local row = Create.new("Frame", {
			BackgroundTransparency = 1,
			Size = UDim2.new(1, 0, 0, 28),
			LayoutOrder = index,
			Parent = page,
		})
		Create.Text({ Text = binding.Label, Size = UDim2.new(0.4, 0, 1, 0), Parent = row })
		Create.Text({
			Text = table.concat(keyboard, " / "),
			TextColor3 = Theme.Colors.Accent,
			Position = UDim2.fromScale(0.42, 0),
			Size = UDim2.new(0.3, 0, 1, 0),
			Parent = row,
		})
		Create.Text({
			Text = table.concat(gamepad, " / "),
			TextColor3 = Theme.Colors.TextMuted,
			Position = UDim2.fromScale(0.74, 0),
			Size = UDim2.new(0.26, 0, 1, 0),
			Parent = row,
		})
	end
	Create.Text({
		Text = "Rebinding from this menu arrives with settings persistence (Phase 7).",
		TextColor3 = Theme.Colors.TextMuted,
		TextSize = Theme.TextSize.Small,
		Size = UDim2.new(1, 0, 0, 30),
		LayoutOrder = #rows + 1,
		Parent = page,
	})
end

function PauseMenu:_refreshJournal()
	local page = self.Pages.Journal
	for _, child in page:GetChildren() do
		if child:IsA("GuiObject") then
			child:Destroy()
		end
	end
	local entries = self.Callbacks.GetJournal()
	if #entries == 0 then
		Create.Text({
			Text = "Nothing yet. Notes, papers and logs you read will be kept here.",
			TextColor3 = Theme.Colors.TextMuted,
			Size = UDim2.new(1, 0, 0, 40),
			Parent = page,
		})
		return
	end
	for index, entry in entries do
		Button.new(page, entry.Title, function()
			self.Callbacks.OpenDocument(entry.Id)
		end, { LayoutOrder = index, Size = UDim2.new(1, -8, 0, 38) })
	end
end

function PauseMenu:ShowTab(name: string)
	if name == "Controls" then
		self:_refreshControls()
	elseif name == "Journal" then
		self:_refreshJournal()
	end
	for tabName, page in self.Pages do
		page.Visible = tabName == name
		self.TabButtons[tabName].TextColor3 = if tabName == name then Theme.Colors.Accent else Theme.Colors.Text
	end
	self.ActiveTab = name
end

-- Re-syncs every settings row with the live values (settings can change elsewhere,
-- e.g. the perspective key).
function PauseMenu:RefreshSettings()
	for key, row in self.Rows do
		row:Set(self.Callbacks.GetSetting(key))
	end
end

function PauseMenu:Open()
	self.IsOpen = true
	self:RefreshSettings()
	self:ShowTab(self.ActiveTab or "Settings")
	self.Frame.Visible = true
end

function PauseMenu:Close()
	self.IsOpen = false
	self.Frame.Visible = false
end

return PauseMenu
