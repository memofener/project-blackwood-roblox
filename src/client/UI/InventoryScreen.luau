--[[
	InventoryScreen
	The player's inventory as a screen of its own (I / D-pad left / bag button), not a tab
	of the pause menu. A canvas-bag panel:

	  left   the slots as a grid (one tile per stack, empty slots dimmed), then the party's
	         story items ("FÜR DIE GRUPPE"), which take no slot
	  right  the selected item: name, category, description, and Use / Equip / Drop

	Items have no icons yet (ASSETS.md): a tile shows the item's colour as a swatch and its
	name. Mouse and touch select a tile by clicking it; a gamepad selects by moving onto
	it, and A jumps to the item's buttons. The screen only shows replicated state and sends
	requests through the callbacks; the server decides everything.

	callbacks = {
		GetInventory() -> {
			SlotsUsed, Slots, Weapon (item key)?, MedicalKey (key name)?,
			Items = { { Id, Count, Stacks = { number }, Name (key), Desc (key), DescArgs,
				Category (key), Color (Color3)?, Use (bool), Equip (bool), Equipped (bool),
				Drop (bool) } },
			Party = { { Id, Name (key), Desc (key), Color (Color3)? } },
		},
		UseItem(id), EquipItem(id | ""), DropItem(id),
		Switch(screenName), Close(),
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

local InventoryScreen = {}
InventoryScreen.__index = InventoryScreen

local function rgb(r, g, b)
	return Color3.fromRGB(r, g, b)
end

-- canvas bag: warm dark browns, stitched edges, amber highlights
local STYLE = {
	Panel = rgb(31, 27, 23),
	Stroke = rgb(104, 86, 62),
	Tile = rgb(21, 19, 16),
	TileEmpty = rgb(26, 23, 20),
	TileStroke = rgb(78, 66, 50),
	Detail = rgb(22, 20, 17),
	Text = Theme.Colors.Text,
	Muted = rgb(156, 146, 128),
	Accent = Theme.Colors.Accent,
	Swatch = rgb(214, 202, 178),
}

local PANEL_SIZE = Vector2.new(820, 500)
local TILE = 104
local TILE_GAP = 8
local COLUMNS = 4
local LEFT_WIDTH = COLUMNS * TILE + (COLUMNS - 1) * TILE_GAP + 16 -- grid plus scroll bar room
local PARTY_TILE = 76

local function clear(container: Instance)
	for _, child in container:GetChildren() do
		if child:IsA("GuiObject") then
			child:Destroy()
		end
	end
end

local function sectionHeading(parent: Instance, key: string, order: number)
	local label = Create.Text({
		Text = Localization.T(key),
		Font = Theme.Fonts.Heading,
		TextSize = Theme.TextSize.Small,
		TextColor3 = STYLE.Accent,
		TextYAlignment = Enum.TextYAlignment.Bottom,
		Size = UDim2.new(1, 0, 0, 24),
		LayoutOrder = order,
		Parent = parent,
	})
	return label
end

function InventoryScreen.new(root: Instance, callbacks)
	local self = setmetatable({}, InventoryScreen)
	self.Callbacks = callbacks
	self.IsOpen = false
	self.SelectedId = nil :: string?
	self.Tiles = {} :: { [string]: GuiObject } -- item id -> its first tile
	self.ActionButtons = {} :: { GuiObject }

	self.Frame = Create.new("Frame", {
		Name = "InventoryScreen",
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Color3.new(0, 0, 0),
		BackgroundTransparency = 0.35,
		Visible = false,
		ZIndex = 15,
		Parent = root,
	})
	local panel = Create.new("Frame", {
		Name = "Bag",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(PANEL_SIZE.X, PANEL_SIZE.Y),
		BackgroundColor3 = STYLE.Panel,
		BackgroundTransparency = 0.04,
		BorderSizePixel = 0,
		Parent = self.Frame,
	}, {
		Create.Corner(UDim.new(0, 10)),
		Create.Stroke(STYLE.Stroke, 2, 0.1),
		Create.Padding(16),
	})
	-- stitching: a thin inner line a few pixels inside the edge
	Create.new("Frame", {
		Name = "Stitching",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.new(1, 18, 1, 18),
		BackgroundTransparency = 1,
		Parent = panel,
	}, {
		Create.Corner(UDim.new(0, 8)),
		Create.Stroke(STYLE.Stroke, 1, 0.55),
	})

	self.Tabs = ScreenTabs.new(panel, "Inventory", {
		Switch = function(name)
			callbacks.Switch(name)
		end,
		Close = function()
			callbacks.Close()
		end,
	}, { Accent = STYLE.Accent, Muted = STYLE.Muted })

	local body = Create.new("Frame", {
		Name = "Body",
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(0, ScreenTabs.Height + 12),
		Size = UDim2.new(1, 0, 1, -(ScreenTabs.Height + 12)),
		Parent = panel,
	})

	-- left: info line, slot grid, party items
	self.Left = Create.new("ScrollingFrame", {
		Name = "Slots",
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Size = UDim2.new(0, LEFT_WIDTH, 1, 0),
		CanvasSize = UDim2.new(),
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		ScrollBarThickness = 4,
		ScrollBarImageColor3 = STYLE.Stroke,
		Selectable = false,
		Parent = body,
	}, { Create.List(6) })
	self.Info = Create.Text({
		Name = "Info",
		Text = "",
		TextSize = Theme.TextSize.Small,
		TextColor3 = STYLE.Text,
		Size = UDim2.new(1, -16, 0, 20),
		LayoutOrder = 1,
		Parent = self.Left,
	})
	self.Grid = Create.new("Frame", {
		Name = "Grid",
		BackgroundTransparency = 1,
		Size = UDim2.new(1, -16, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		LayoutOrder = 2,
		Parent = self.Left,
	}, {
		Create.new("UIGridLayout", {
			CellSize = UDim2.fromOffset(TILE, TILE),
			CellPadding = UDim2.fromOffset(TILE_GAP, TILE_GAP),
			SortOrder = Enum.SortOrder.LayoutOrder,
		}),
	})
	self.PartyHeading = sectionHeading(self.Left, "inv.party", 3)
	self.PartyRow = Create.new("Frame", {
		Name = "Party",
		BackgroundTransparency = 1,
		Size = UDim2.new(1, -16, 0, PARTY_TILE),
		LayoutOrder = 4,
		Parent = self.Left,
	}, { Create.List(TILE_GAP, Enum.FillDirection.Horizontal) })

	-- right: details of the selected item
	local detail = Create.new("Frame", {
		Name = "Detail",
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.fromScale(1, 0),
		Size = UDim2.new(1, -(LEFT_WIDTH + 12), 1, 0),
		BackgroundColor3 = STYLE.Detail,
		BackgroundTransparency = 0.1,
		BorderSizePixel = 0,
		Parent = body,
	}, {
		Create.Corner(UDim.new(0, 8)),
		Create.Stroke(STYLE.TileStroke, 1, 0.3),
		Create.Padding(14),
	})
	self.DetailText = Create.new("ScrollingFrame", {
		Name = "Text",
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Size = UDim2.new(1, 0, 1, -150),
		CanvasSize = UDim2.new(),
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		ScrollBarThickness = 4,
		ScrollBarImageColor3 = STYLE.Stroke,
		Selectable = false,
		Parent = detail,
	}, { Create.List(6) })
	self.DetailButtons = Create.new("Frame", {
		Name = "Actions",
		BackgroundTransparency = 1,
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.fromScale(0, 1),
		Size = UDim2.new(1, 0, 0, 142),
		Parent = detail,
	}, { Create.List(6, Enum.FillDirection.Vertical, Enum.HorizontalAlignment.Center) })

	Localization.LanguageChanged:Connect(function()
		if self.IsOpen then
			self:Refresh()
		end
	end)
	return self
end

--[[ Tiles ------------------------------------------------------------------------------- ]]

-- A coloured square standing in for the item's icon.
local function swatch(parent: Instance, color: Color3?, size: number, position: UDim2)
	return Create.new("Frame", {
		Name = "Swatch",
		AnchorPoint = Vector2.new(0.5, 0),
		Position = position,
		Size = UDim2.fromOffset(size, size),
		BackgroundColor3 = color or STYLE.Accent,
		BorderSizePixel = 0,
		Parent = parent,
	}, {
		Create.Corner(UDim.new(0, 8)),
		Create.Stroke(STYLE.Swatch, 1, 0.55),
	})
end

function InventoryScreen:_tile(parent: Instance, item, count: number?, size: number, order: number, isParty: boolean)
	local selected = self.SelectedId == item.Id
	local tile = Create.new("TextButton", {
		Name = item.Id,
		Text = "",
		AutoButtonColor = false,
		BackgroundColor3 = STYLE.Tile,
		BackgroundTransparency = 0.05,
		BorderSizePixel = 0,
		Size = UDim2.fromOffset(size, size),
		LayoutOrder = order,
		Selectable = true,
		Parent = parent,
	}, { Create.Corner(UDim.new(0, 8)) })
	local stroke = Create.Stroke(if selected then STYLE.Accent else STYLE.TileStroke, if selected then 2 else 1, 0.1)
	stroke.Parent = tile
	local swatchSize = if isParty then 30 else 42
	swatch(tile, item.Color, swatchSize, UDim2.new(0.5, 0, 0, if isParty then 8 else 12))
	Create.Text({
		Name = "Name",
		Text = Localization.T(item.Name),
		Font = Theme.Fonts.Body,
		TextSize = if isParty then 11 else 12,
		TextColor3 = STYLE.Text,
		TextXAlignment = Enum.TextXAlignment.Center,
		TextYAlignment = Enum.TextYAlignment.Top,
		TextTruncate = Enum.TextTruncate.AtEnd,
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -4),
		Size = UDim2.new(1, -8, 0, if isParty then 28 else 32),
		Parent = tile,
	})
	if count and count > 1 then
		Create.Text({
			Name = "Count",
			Text = "×" .. count,
			Font = Theme.Fonts.Heading,
			TextSize = 13,
			TextColor3 = STYLE.Accent,
			TextXAlignment = Enum.TextXAlignment.Right,
			AnchorPoint = Vector2.new(1, 0),
			Position = UDim2.new(1, -6, 0, 4),
			Size = UDim2.fromOffset(40, 16),
			Parent = tile,
		})
	end
	if item.Equipped then
		Create.new("Frame", {
			Name = "Equipped",
			AnchorPoint = Vector2.new(0.5, 1),
			Position = UDim2.fromScale(0.5, 1),
			Size = UDim2.new(1, -16, 0, 3),
			BackgroundColor3 = STYLE.Accent,
			BorderSizePixel = 0,
			Parent = tile,
		})
	end

	local function choose()
		if self.SelectedId ~= item.Id then
			self.SelectedId = item.Id
			self:_highlight()
			self:_showDetail()
		end
	end
	tile.MouseEnter:Connect(function()
		tile.BackgroundColor3 = STYLE.Tile:Lerp(Color3.new(1, 1, 1), 0.06)
	end)
	tile.MouseLeave:Connect(function()
		tile.BackgroundColor3 = STYLE.Tile
	end)
	-- a gamepad previews the item it moves onto
	tile.SelectionGained:Connect(choose)
	tile.Activated:Connect(function()
		local hook = Button.OnClick
		if hook then
			hook()
		end
		choose()
		-- gamepad: A on a tile jumps to its first action button
		if GuiService.SelectedObject == tile and self.ActionButtons[1] then
			GuiService.SelectedObject = self.ActionButtons[1]
		end
	end)
	return tile
end

-- Re-strokes the tiles after the selection changed (without rebuilding them).
function InventoryScreen:_highlight()
	for _, container in { self.Grid, self.PartyRow } do
		for _, tile in container:GetChildren() do
			local stroke = tile:FindFirstChildOfClass("UIStroke")
			if tile:IsA("TextButton") and stroke then
				local selected = tile.Name == self.SelectedId
				stroke.Color = if selected then STYLE.Accent else STYLE.TileStroke
				stroke.Thickness = if selected then 2 else 1
			end
		end
	end
end

--[[ Detail ------------------------------------------------------------------------------ ]]

function InventoryScreen:_findSelected()
	local data = self.Data
	if not data or not self.SelectedId then
		return nil, false
	end
	for _, item in data.Items do
		if item.Id == self.SelectedId then
			return item, false
		end
	end
	for _, item in data.Party do
		if item.Id == self.SelectedId then
			return item, true
		end
	end
	return nil, false
end

function InventoryScreen:_showDetail()
	clear(self.DetailText)
	clear(self.DetailButtons)
	table.clear(self.ActionButtons)
	local data = self.Data
	local item, isParty = self:_findSelected()
	local order = 0
	local function nextOrder(): number
		order += 1
		return order
	end
	local function text(value: string, properties)
		local defaults = {
			Text = value,
			TextColor3 = STYLE.Muted,
			TextSize = Theme.TextSize.Small,
			Size = UDim2.new(1, -6, 0, 0),
			AutomaticSize = Enum.AutomaticSize.Y,
			LayoutOrder = nextOrder(),
			Parent = self.DetailText,
		}
		for key, v in properties or {} do
			defaults[key] = v
		end
		return Create.Text(defaults)
	end

	if not item then
		local empty = data and #data.Items == 0 and #data.Party == 0
		text(Localization.T(if empty then "inv.empty" else "inv.select_hint"), { TextSize = Theme.TextSize.Body })
		if data and data.MedicalKey then
			text(Localization.T("inv.medical_hint", { key = data.MedicalKey }))
		end
		return
	end

	-- header: swatch and name
	local header = Create.new("Frame", {
		BackgroundTransparency = 1,
		Size = UDim2.new(1, -6, 0, 56),
		LayoutOrder = nextOrder(),
		Parent = self.DetailText,
	})
	swatch(header, item.Color, 48, UDim2.new(0, 24, 0, 4))
	Create.Text({
		Text = Localization.T(item.Name),
		Font = Theme.Fonts.Heading,
		TextSize = Theme.TextSize.Heading,
		TextColor3 = if item.Equipped then STYLE.Accent else STYLE.Text,
		TextYAlignment = Enum.TextYAlignment.Center,
		Position = UDim2.fromOffset(60, 0),
		Size = UDim2.new(1, -60, 1, 0),
		Parent = header,
	})
	text(Localization.T(if isParty then "inv.category.quest" else item.Category), {
		Font = Theme.Fonts.Heading,
		TextColor3 = STYLE.Accent,
	})
	if item.Equipped then
		text(Localization.T("inv.equipped"), { Font = Theme.Fonts.Heading, TextColor3 = STYLE.Accent })
	end
	text(Localization.T(item.Desc, item.DescArgs), { TextColor3 = STYLE.Text, TextSize = Theme.TextSize.Body - 1 })
	if isParty then
		text(Localization.T("inv.party_note"))
		return
	end
	if item.Count > 1 then
		text(Localization.T("inv.count", { count = item.Count }))
	end

	-- actions
	local callbacks = self.Callbacks
	local function action(key: string, primary: boolean, onActivated: () -> ())
		local button = Button.new(self.DetailButtons, key, onActivated, {
			Size = UDim2.new(1, 0, 0, 40),
			LayoutOrder = #self.ActionButtons + 1,
			Primary = primary,
			Name = key,
		})
		table.insert(self.ActionButtons, button)
	end
	if item.Use then
		action("inv.use", true, function()
			callbacks.UseItem(item.Id)
		end)
	end
	if item.Equip then
		action(if item.Equipped then "inv.unequip" else "inv.equip", not item.Use, function()
			callbacks.EquipItem(if item.Equipped then "" else item.Id)
		end)
	end
	if item.Drop then
		action("inv.drop", false, function()
			callbacks.DropItem(item.Id)
		end)
	end
end

--[[ Public ------------------------------------------------------------------------------ ]]

-- Rebuilds everything from GetInventory(), keeping the selected item (and the gamepad
-- selection on it) if the item is still there.
function InventoryScreen:Refresh()
	local data = self.Callbacks.GetInventory()
	self.Data = data
	local selectedObject = GuiService.SelectedObject
	local hadSelection = selectedObject ~= nil and selectedObject:IsDescendantOf(self.Frame)
	local onAction = hadSelection and table.find(self.ActionButtons, selectedObject) ~= nil

	-- keep the selection only while the item exists
	local known = false
	for _, item in data.Items do
		known = known or item.Id == self.SelectedId
	end
	for _, item in data.Party do
		known = known or item.Id == self.SelectedId
	end
	if not known then
		self.SelectedId = if data.Items[1] then data.Items[1].Id elseif data.Party[1] then data.Party[1].Id else nil
	end

	self.Info.Text = Localization.T("inv.slots", { used = data.SlotsUsed, max = data.Slots })
		.. "   ·   "
		.. (if data.Weapon
			then Localization.T("inv.weapon", { item = data.Weapon })
			else Localization.T("inv.weapon_fists"))

	clear(self.Grid)
	table.clear(self.Tiles)
	local order = 0
	for _, item in data.Items do
		for _, stack in item.Stacks do
			order += 1
			local tile = self:_tile(self.Grid, item, stack, TILE, order, false)
			if not self.Tiles[item.Id] then
				self.Tiles[item.Id] = tile
			end
		end
	end
	for _ = order + 1, data.Slots do
		order += 1
		Create.new("Frame", {
			Name = "Empty",
			BackgroundColor3 = STYLE.TileEmpty,
			BackgroundTransparency = 0.4,
			BorderSizePixel = 0,
			LayoutOrder = order,
			Parent = self.Grid,
		}, { Create.Corner(UDim.new(0, 8)), Create.Stroke(STYLE.TileStroke, 1, 0.7) })
	end

	clear(self.PartyRow)
	local hasParty = #data.Party > 0
	self.PartyHeading.Visible = hasParty
	self.PartyRow.Visible = hasParty
	for index, item in data.Party do
		self.Tiles[item.Id] = self:_tile(self.PartyRow, item, nil, PARTY_TILE, index, true)
	end

	self:_showDetail()
	if hadSelection then
		local target = if onAction then self.ActionButtons[1] else nil
		GuiService.SelectedObject = target or self:SelectionTarget()
	end
end

-- Where a gamepad starts: the selected item's tile, else the close button.
function InventoryScreen:SelectionTarget(): GuiObject
	local tile = self.SelectedId and self.Tiles[self.SelectedId]
	return tile or self.Tabs.CloseButton
end

function InventoryScreen:SetHint(text: string)
	self.Tabs:SetHint(text)
end

function InventoryScreen:Open()
	self.IsOpen = true
	self:Refresh()
	self.Frame.Visible = true
end

function InventoryScreen:Close()
	self.IsOpen = false
	self.Frame.Visible = false
end

return InventoryScreen
