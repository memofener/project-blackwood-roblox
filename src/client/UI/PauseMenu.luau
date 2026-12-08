--[[
	PauseMenu
	Journal, settings and controls. The game is multiplayer, so "pause" does not stop the
	world: it frees the cursor and blocks gameplay input for this player only.

	Tabs:
	  Inventory - the player's items by category (use / equip / drop) and the party's
	              story items (Phase 6)
	  Journal  - the party's current task, side quests and the documents found
	  Settings - generated from Shared/Config/Settings (Slider / Toggle / Choice rows),
	             grouped by Settings.Categories
	  Controls - current keyboard / gamepad bindings

	Every text is a localization key; the menu follows language changes while open.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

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

local TABS = { "Inventory", "Journal", "Settings", "Controls" }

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
		GetBindings() -> { { Label (key), Keyboard = {KeyCode}, Gamepad = {KeyCode} } },
		GetJournal() -> {
			Quest = { Title (key), Steps = { { Text (key), Done (bool) } } }?,
			Sides = { { Title (key), Summary (key)?, Text (key)?, Done (bool) } },
			Documents = { { Id, Title (key) } },
		},
		GetInventory() -> {
			SlotsUsed, Slots, Weapon (item key)?, MedicalKey (key name)?,
			Groups = { { Category (key), Items = { {
				Id, Count, Name (key), Desc (key), DescArgs, Use (bool), Equip (bool),
				Equipped (bool), Drop (bool) } } } },
			Party = { { Name (key), Desc (key) } },
		},
		UseItem(id), EquipItem(id | ""), DropItem(id),
		OpenDocument(id), Resume(),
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
			Text = table.concat(gamepad, " / "),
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

function PauseMenu:_refreshJournal()
	local page = self.Pages.Journal
	clear(page)
	local journal = self.Callbacks.GetJournal()
	local order = 0
	local function nextOrder(): number
		order += 1
		return order
	end

	-- current task
	heading(page, "pause.journal.tasks", nextOrder())
	local quest = journal.Quest
	if quest then
		Create.Text({
			Text = Localization.T(quest.Title),
			Font = Theme.Fonts.Heading,
			Size = UDim2.new(1, 0, 0, 0),
			AutomaticSize = Enum.AutomaticSize.Y,
			LayoutOrder = nextOrder(),
			Parent = page,
		})
		for _, step in quest.Steps do
			Create.Text({
				Text = (if step.Done then "✓  " else "•  ") .. Localization.T(step.Text),
				TextColor3 = if step.Done then Theme.Colors.TextMuted else Theme.Colors.Text,
				TextSize = Theme.TextSize.Body - 1,
				Size = UDim2.new(1, 0, 0, 0),
				AutomaticSize = Enum.AutomaticSize.Y,
				LayoutOrder = nextOrder(),
				Parent = page,
			})
		end
	else
		Create.Text({
			Text = Localization.T("pause.journal.no_task"),
			TextColor3 = Theme.Colors.TextMuted,
			Size = UDim2.new(1, 0, 0, 28),
			LayoutOrder = nextOrder(),
			Parent = page,
		})
	end

	-- side quests (running first, then finished)
	if journal.Sides and #journal.Sides > 0 then
		heading(page, "pause.journal.side", nextOrder())
		for _, side in journal.Sides do
			Create.Text({
				Text = Localization.T(side.Title)
					.. (if side.Done then "  ·  " .. Localization.T("pause.journal.side_done") else ""),
				Font = Theme.Fonts.Heading,
				TextColor3 = if side.Done then Theme.Colors.TextMuted else Theme.Colors.Text,
				Size = UDim2.new(1, 0, 0, 0),
				AutomaticSize = Enum.AutomaticSize.Y,
				LayoutOrder = nextOrder(),
				Parent = page,
			})
			if side.Summary then
				Create.Text({
					Text = Localization.T(side.Summary),
					TextColor3 = Theme.Colors.TextMuted,
					TextSize = Theme.TextSize.Small,
					Size = UDim2.new(1, 0, 0, 0),
					AutomaticSize = Enum.AutomaticSize.Y,
					LayoutOrder = nextOrder(),
					Parent = page,
				})
			end
			if side.Text and not side.Done then
				Create.Text({
					Text = "•  " .. Localization.T(side.Text),
					TextSize = Theme.TextSize.Body - 1,
					Size = UDim2.new(1, 0, 0, 0),
					AutomaticSize = Enum.AutomaticSize.Y,
					LayoutOrder = nextOrder(),
					Parent = page,
				})
			end
		end
	end

	-- documents
	heading(page, "pause.journal.documents", nextOrder())
	if #journal.Documents == 0 then
		Create.Text({
			Text = Localization.T("pause.journal.empty"),
			TextColor3 = Theme.Colors.TextMuted,
			Size = UDim2.new(1, 0, 0, 40),
			LayoutOrder = nextOrder(),
			Parent = page,
		})
		return
	end
	for _, entry in journal.Documents do
		Button.new(page, entry.Title, function()
			self.Callbacks.OpenDocument(entry.Id)
		end, { LayoutOrder = nextOrder(), Size = UDim2.new(1, -8, 0, 38), Name = entry.Id })
	end
end

-- One inventory row: name and count, description, action buttons on the right.
function PauseMenu:_itemRow(page: Instance, item, order: number)
	local row = Create.Panel({
		Name = item.Id,
		Size = UDim2.new(1, -8, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundTransparency = 0.35,
		LayoutOrder = order,
		Parent = page,
	})
	Create.Padding(8, 10).Parent = row
	local text = Create.new("Frame", {
		BackgroundTransparency = 1,
		Size = UDim2.new(1, -230, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		Parent = row,
	}, { Create.List(2) })
	local title = Localization.T(item.Name) .. (if item.Count > 1 then ("  ×%d"):format(item.Count) else "")
	if item.Equipped then
		title ..= "   " .. Localization.T("inv.equipped")
	end
	Create.Text({
		Text = title,
		Font = Theme.Fonts.Heading,
		TextColor3 = if item.Equipped then Theme.Colors.Accent else Theme.Colors.Text,
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		LayoutOrder = 1,
		Parent = text,
	})
	Create.Text({
		Text = Localization.T(item.Desc, item.DescArgs),
		TextColor3 = Theme.Colors.TextMuted,
		TextSize = Theme.TextSize.Small,
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		LayoutOrder = 2,
		Parent = text,
	})

	local buttons = Create.new("Frame", {
		BackgroundTransparency = 1,
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.fromScale(1, 0),
		Size = UDim2.new(0, 222, 0, 34),
		Parent = row,
	})
	Create.List(6, Enum.FillDirection.Horizontal, Enum.HorizontalAlignment.Right).Parent = buttons
	local callbacks = self.Callbacks
	if item.Use then
		Button.new(buttons, "inv.use", function()
			callbacks.UseItem(item.Id)
		end, { Size = UDim2.new(0, 108, 1, 0), LayoutOrder = 1, TextSize = Theme.TextSize.Small, Name = "Use" })
	elseif item.Equip then
		Button.new(buttons, if item.Equipped then "inv.unequip" else "inv.equip", function()
			callbacks.EquipItem(if item.Equipped then "" else item.Id)
		end, { Size = UDim2.new(0, 108, 1, 0), LayoutOrder = 1, TextSize = Theme.TextSize.Small, Name = "Equip" })
	end
	if item.Drop then
		Button.new(buttons, "inv.drop", function()
			callbacks.DropItem(item.Id)
		end, { Size = UDim2.new(0, 108, 1, 0), LayoutOrder = 2, TextSize = Theme.TextSize.Small, Name = "Drop" })
	end
end

function PauseMenu:_refreshInventory()
	local page = self.Pages.Inventory
	clear(page)
	local inventory = self.Callbacks.GetInventory()
	local order = 0
	local function nextOrder(): number
		order += 1
		return order
	end
	local function line(text: string, color: Color3?)
		Create.Text({
			Text = text,
			TextColor3 = color or Theme.Colors.TextMuted,
			TextSize = Theme.TextSize.Small,
			Size = UDim2.new(1, 0, 0, 0),
			AutomaticSize = Enum.AutomaticSize.Y,
			LayoutOrder = nextOrder(),
			Parent = page,
		})
	end

	line(Localization.T("inv.slots", { used = inventory.SlotsUsed, max = inventory.Slots })
		.. "   ·   " .. (if inventory.Weapon
			then Localization.T("inv.weapon", { item = inventory.Weapon })
			else Localization.T("inv.weapon_fists")), Theme.Colors.Text)
	if inventory.MedicalKey then
		line(Localization.T("inv.medical_hint", { key = inventory.MedicalKey }))
	end

	if #inventory.Groups == 0 then
		line(Localization.T("inv.empty"))
	end
	for _, group in inventory.Groups do
		heading(page, group.Category, nextOrder())
		for _, item in group.Items do
			self:_itemRow(page, item, nextOrder())
		end
	end

	if #inventory.Party > 0 then
		heading(page, "inv.party", nextOrder())
		line(Localization.T("inv.party_note"))
		for _, item in inventory.Party do
			Create.Text({
				Text = Localization.T(item.Name),
				Font = Theme.Fonts.Heading,
				Size = UDim2.new(1, 0, 0, 0),
				AutomaticSize = Enum.AutomaticSize.Y,
				LayoutOrder = nextOrder(),
				Parent = page,
			})
			line(Localization.T(item.Desc))
		end
	end
end

-- Rebuilds the inventory page if it is showing (the inventory changed).
function PauseMenu:RefreshInventory()
	if self.IsOpen and self.ActiveTab == "Inventory" then
		self:_refreshInventory()
	end
end

function PauseMenu:ShowTab(name: string)
	if name == "Controls" then
		self:_refreshControls()
	elseif name == "Journal" then
		self:_refreshJournal()
	elseif name == "Inventory" then
		self:_refreshInventory()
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

-- tab: optional tab to open ("Inventory" | "Journal" | "Settings" | "Controls")
function PauseMenu:Open(tab: string?)
	self.IsOpen = true
	self:RefreshSettings()
	self:ShowTab(tab or self.ActiveTab or "Journal")
	self.Frame.Visible = true
end

function PauseMenu:Close()
	self.IsOpen = false
	self.Frame.Visible = false
end

return PauseMenu
