--[[
	PauseMenu
	Settings and controls. The game is multiplayer, so "pause" does not stop the world: it
	frees the cursor and blocks gameplay input for this player only.

	Tabs:
	  Settings - generated from Shared/Config/Settings (Slider / Toggle / Choice rows),
	             grouped by Settings.Categories
	  Controls - current keyboard / gamepad bindings

	The inventory and the journal are screens of their own (InventoryScreen,
	JournalScreen); two buttons next to the tabs open them (the only way to reach the
	journal on touch besides the HUD button).

	Every text is a localization key; the menu follows language changes while open.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Localization = require(ReplicatedStorage:WaitForChild("Shared").Localization)

local UI = script.Parent
local Theme = require(UI.Theme)
local Create = require(UI.Create)
local Button = require(UI.Components.Button)
local Slider = require(UI.Components.Slider)
local Toggle = require(UI.Components.Toggle)
local KeyNames = require(UI.Parent.Modules.KeyNames)

local PauseMenu = {}
PauseMenu.__index = PauseMenu

local TABS = { "Settings", "Controls" }
local SCREENS = { { Name = "Inventory", Label = "pause.tab.inventory" }, { Name = "Journal", Label = "pause.tab.journal" } }

local function clear(container: Instance)
	for _, child in container:GetChildren() do
		if child:IsA("GuiObject") then
			child:Destroy()
		end
	end
end

local function heading(parent: Instance, key: string, order: number)
	local label = Create.Text({
		Text = "",
		Font = Theme.Fonts.Heading,
		TextSize = Theme.TextSize.Small,
		TextColor3 = Theme.Colors.Accent,
		Size = UDim2.new(1, 0, 0, 26),
		TextYAlignment = Enum.TextYAlignment.Bottom,
		LayoutOrder = order,
		Parent = parent,
	})
	Localization.Bind(label, key)
	return label
end

--[[
	callbacks = {
		GetSetting(key) -> value, SetSetting(key, value),
		GetBindings() -> { { Label (key), Keyboard = {KeyCode}, Gamepad = {KeyCode},
			GamepadNote (key)? } },
		OpenScreen("Inventory" | "Journal"), CanOpenScreens() -> bool, Resume(),
	}
]]
function PauseMenu.new(root: Instance, definitions, categories: { string }, callbacks, versionText: string)
	local self = setmetatable({}, PauseMenu)
	self.Callbacks = callbacks
	self.Definitions = definitions
	self.Categories = categories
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
	for index, name in TABS do
		self.TabButtons[name] = Button.new(tabs, "pause.tab." .. string.lower(name), function()
			self:ShowTab(name)
		end, { Size = UDim2.new(0, 140, 1, 0), LayoutOrder = index, Name = name })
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
	-- the inventory and journal screens, right of the tabs
	local screens = Create.new("Frame", {
		Name = "Screens",
		BackgroundTransparency = 1,
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, 0, 0, 44),
		Size = UDim2.new(0, 268, 0, 36),
		Parent = panel,
	})
	Create.List(8, Enum.FillDirection.Horizontal, Enum.HorizontalAlignment.Right).Parent = screens
	for index, screen in SCREENS do
		Button.new(screens, screen.Label, function()
			callbacks.OpenScreen(screen.Name)
		end, { Size = UDim2.new(0, 130, 1, 0), LayoutOrder = index, Name = screen.Name })
	end
	self.ScreensFrame = screens

	-- footer
	self.ResumeButton = Button.new(panel, "pause.resume", function()
		callbacks.Resume()
	end, { Primary = true, Size = UDim2.new(0, 180, 0, 42), Name = "Resume" })
	self.ResumeButton.AnchorPoint = Vector2.new(1, 1)
	self.ResumeButton.Position = UDim2.fromScale(1, 1)
	local note = Create.Text({
		Text = "",
		TextColor3 = Theme.Colors.TextMuted,
		TextSize = Theme.TextSize.Small,
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.fromScale(0, 1),
		Size = UDim2.new(1, -200, 0, 42),
		Parent = panel,
	})
	Localization.Bind(note, "pause.coop_note")

	self:_buildSettings()
	Localization.LanguageChanged:Connect(function()
		if self.IsOpen and self.ActiveTab then
			self:ShowTab(self.ActiveTab) -- rebuilds the generated lists in the new language
		end
	end)
	return self
end

function PauseMenu:_buildSettings()
	local page = self.Pages.Settings
	local order = 0
	for _, category in self.Categories do
		order += 1
		heading(page, "settings.category." .. string.lower(category), order)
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

function PauseMenu:_refreshControls()
	local page = self.Pages.Controls
	clear(page)
	local rows = self.Callbacks.GetBindings()
	for index, binding in rows do
		local keyboard, gamepad = {}, {}
		for _, input in binding.Keyboard or {} do
			table.insert(keyboard, KeyNames.Keyboard(input))
		end
		for _, input in binding.Gamepad or {} do
			table.insert(gamepad, KeyNames.Gamepad(input))
		end
		local row = Create.new("Frame", {
			BackgroundTransparency = 1,
			Size = UDim2.new(1, 0, 0, 28),
			LayoutOrder = index,
			Parent = page,
		})
		Create.Text({ Text = Localization.T(binding.Label), Size = UDim2.new(0.4, 0, 1, 0), Parent = row })
		Create.Text({
			Text = table.concat(keyboard, " / "),
			TextColor3 = Theme.Colors.Accent,
			Position = UDim2.fromScale(0.42, 0),
			Size = UDim2.new(0.3, 0, 1, 0),
			Parent = row,
		})
		Create.Text({
			Text = if binding.GamepadNote then Localization.T(binding.GamepadNote) else table.concat(gamepad, " / "),
			TextColor3 = Theme.Colors.TextMuted,
			Position = UDim2.fromScale(0.74, 0),
			Size = UDim2.new(0.26, 0, 1, 0),
			Parent = row,
		})
	end
	Create.Text({
		Text = Localization.T("pause.rebind_note"),
		TextColor3 = Theme.Colors.TextMuted,
		TextSize = Theme.TextSize.Small,
		Size = UDim2.new(1, 0, 0, 30),
		LayoutOrder = #rows + 1,
		Parent = page,
	})
end

function PauseMenu:ShowTab(name: string)
	if name == "Controls" then
		self:_refreshControls()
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

-- tab: optional tab to open ("Settings" | "Controls")
function PauseMenu:Open(tab: string?)
	self.IsOpen = true
	self:RefreshSettings()
	self:ShowTab(tab or self.ActiveTab or "Settings")
	self.ScreensFrame.Visible = self.Callbacks.CanOpenScreens()
	self.Frame.Visible = true
end

function PauseMenu:Close()
	self.IsOpen = false
	self.Frame.Visible = false
end

return PauseMenu
