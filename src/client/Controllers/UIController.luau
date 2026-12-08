--[[
	UIController
	Owns the Blackwood ScreenGuis and wires replicated state into the UI modules:

	  Player attributes   Health/MaxHealth/Alive, Stamina/Exhausted, FlashlightBattery, Zone,
	                      Downed/BleedOutEndsAt (downed screen), RespawnAt (death countdown),
	                      Inv_<id>/EquippedItem (inventory screen, Phase 6)
	  Character           UsingItem/UseStartedAt/UseEndsAt (item use progress bar)
	  SessionState        QuestId/QuestStep/QuestProgress/QuestTotal (party quest),
	                      Side_*/SideProgress_*/SideTotal_*/SideDone_* (side quests),
	                      HostUserId, Flag_* (shared journal entries, party items)
	  Remotes             Notify (key + args), OpenDocument

	Two ScreenGuis:
	  BlackwoodUI       (DisplayOrder 5)   HUD, notifications, downed and death screens
	  BlackwoodOverlay  (DisplayOrder 20)  inventory and journal screens, document reader
	                                       and pause menu, above the main menu, cutscenes
	                                       and dialogue

	Modal screens (inventory, journal, pause menu, document reader) block gameplay input,
	movement and prompts and free the cursor through ClientState (reason "Modal"). The
	inventory and the journal are one at a time: opening one closes the other; a gamepad
	switches between them with L1 / R1. A document opened from the journal lies on top of
	it and returns to it when closed. While downed, prompts are blocked (reason "Downed"):
	a downed player cannot interact (the server refuses too).
]]

local ContextActionService = game:GetService("ContextActionService")
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterGui = game:GetService("StarterGui")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Constants = require(Shared.Constants)
local GameConfig = require(Shared.Config.Game)
local MovementConfig = require(Shared.Config.Movement)
local FlashlightConfig = require(Shared.Config.Flashlight)
local SettingsConfig = require(Shared.Config.Settings)
local InventoryConfig = require(Shared.Config.Inventory)
local Documents = require(Shared.Data.Documents)
local Items = require(Shared.Data.Items)
local Quests = require(Shared.Data.Quests)
local Zones = require(Shared.Data.Zones)
local Localization = require(Shared.Localization)
local InventoryModel = require(Shared.Modules.InventoryModel)
local QuestLogic = require(Shared.Modules.QuestLogic)
local Signal = require(Shared.Modules.Signal)
local ZoneQuery = require(Shared.Modules.ZoneQuery)

local Client = script.Parent.Parent
local NetClient = require(Client.Net.NetClient)
local ClientState = require(Client.Modules.ClientState)
local KeyNames = require(Client.Modules.KeyNames)
local UI = Client.UI
local Create = require(UI.Create)
local Hud = require(UI.Hud)
local Notifications = require(UI.Notifications)
local DocumentReader = require(UI.DocumentReader)
local PauseMenu = require(UI.PauseMenu)
local InventoryScreen = require(UI.InventoryScreen)
local JournalScreen = require(UI.JournalScreen)
local ScreenTabs = require(UI.Components.ScreenTabs)
local DeathScreen = require(UI.DeathScreen)
local DownedScreen = require(UI.DownedScreen)
local Button = require(UI.Components.Button)

local SettingsController = require(script.Parent.SettingsController)
local InputController = require(script.Parent.InputController)
local AudioController = require(script.Parent.AudioController)

local UIController = {}

UIController.PauseClosed = Signal.new()

local Attr = Constants.Attributes
local CLOSE_ACTION = "Blackwood_CloseUI"
local SWITCH_ACTION = "Blackwood_SwitchScreen"
local LOCATION_COOLDOWN = 45
local NOTIFY_KINDS = { Info = true, Warning = true, Item = true, Party = true, Story = true }
local MODAL_BLOCKS = { "Gameplay", "Movement", "Prompts", "Cursor" }

local player = Players.LocalPlayer
local openModals: { [string]: boolean } = {}
local journal: { { Id: string, Title: string } } = {}

local hud = nil
local notifications = nil
local reader = nil
local pauseMenu = nil
local screens: { [string]: any } = {} -- "Inventory" | "Journal" -> its screen
local deathScreen = nil
local downedScreen = nil
local wasAlive = false
local lastHealth: number? = nil
local sessionState: Instance? = nil

--[[ Modals ---------------------------------------------------------------------------- ]]

local function isInGame(): boolean
	return player:GetAttribute(Attr.InGame) == true
end

local function closeHint(): string
	local kind = InputController.GetInputType()
	if kind == "Gamepad" then
		return "ui.close_hint.gamepad"
	elseif kind == "Touch" then
		return ""
	end
	return "ui.close_hint.keyboard"
end

local closeTopModal: () -> ()

local function refreshModalState()
	local anyOpen = next(openModals) ~= nil
	ClientState.Set("Modal", MODAL_BLOCKS, anyOpen)
	if anyOpen then
		ContextActionService:BindActionAtPriority(CLOSE_ACTION, function(_, state)
			if state == Enum.UserInputState.Begin then
				closeTopModal()
			end
			return Enum.ContextActionResult.Sink
		end, false, Enum.ContextActionPriority.High.Value, Enum.KeyCode.E, Enum.KeyCode.Backspace, Enum.KeyCode.ButtonB)
	else
		ContextActionService:UnbindAction(CLOSE_ACTION)
	end
end

local function setModal(name: string, open: boolean)
	openModals[name] = if open then true else nil
	refreshModalState()
end

-- Gamepads navigate menus through GuiService selection; give it a starting point.
local function selectForGamepad(target: GuiObject?)
	if InputController.GetInputType() == "Gamepad" or target == nil then
		GuiService.SelectedObject = target
	end
end

function UIController.IsModalOpen(): boolean
	return next(openModals) ~= nil
end

--[[ Inventory and journal screens ------------------------------------------------------ ]]

local SCREEN_KEYS = { Inventory = "Inventory", Journal = "Journal" } -- screen -> its key action
local OTHER_SCREEN = { Inventory = "Journal", Journal = "Inventory" }

local function openScreenName(): string?
	for name, screen in screens do
		if screen.IsOpen then
			return name
		end
	end
	return nil
end

local function keyboardKey(action: string): string
	local binding = InputController.GetBindings()[action]
	local input = binding and (binding.Keyboard or {})[1]
	return if input then KeyNames.Keyboard(input) else "?"
end

-- The close / switch hint in a screen's header, for the current input device.
local function screenHint(name: string): string
	local kind = InputController.GetInputType()
	local other = OTHER_SCREEN[name]
	if kind == "Gamepad" then
		return Localization.T("screen.hint.gamepad", { other = ScreenTabs.Label(other) })
	elseif kind == "Touch" then
		return ""
	end
	return Localization.T("screen.hint.keyboard", {
		key = keyboardKey(SCREEN_KEYS[name]),
		switch = keyboardKey(SCREEN_KEYS[other]),
		other = ScreenTabs.Label(other),
	})
end

local openScreen: (name: string) -> ()

-- While a screen is open, L1 / R1 switch between the inventory and the journal.
local function bindSwitch(enabled: boolean)
	if enabled then
		ContextActionService:BindActionAtPriority(SWITCH_ACTION, function(_, state)
			if state == Enum.UserInputState.Begin and not (reader and reader.IsOpen) then
				local current = openScreenName()
				if current then
					openScreen(OTHER_SCREEN[current])
				end
			end
			return Enum.ContextActionResult.Sink
		end, false, Enum.ContextActionPriority.High.Value, Enum.KeyCode.ButtonL1, Enum.KeyCode.ButtonR1)
	else
		ContextActionService:UnbindAction(SWITCH_ACTION)
	end
end

local function closeScreen(name: string)
	local screen = screens[name]
	if screen and screen.IsOpen then
		screen:Close()
		setModal(name, false)
		if not openScreenName() then
			bindSwitch(false)
			selectForGamepad(nil)
		end
	end
end

local closePause: () -> ()

local missingWarned: { [string]: boolean } = {}

openScreen = function(name: string)
	local screen = screens[name]
	if not screen then
		if not missingWarned[name] then
			missingWarned[name] = true
			warn(("[UI] the %s screen is not available (it failed to build, see the warning at start)"):format(name))
		end
		return
	end
	if screen.IsOpen or not isInGame() then
		return
	end
	local other = OTHER_SCREEN[name]
	local switching = screens[other] ~= nil and screens[other].IsOpen
	screen:SetHint(screenHint(name))
	screen:Open()
	-- the new modal first, so gameplay input never comes free in between
	setModal(name, true)
	if switching then
		screens[other]:Close()
		setModal(other, false)
	end
	closePause()
	bindSwitch(true)
	selectForGamepad(screen:SelectionTarget())
	AudioController.Play(if switching then "UIClick" else "UIOpen")
end

local function toggleScreen(name: string)
	if reader and reader.IsOpen then
		return
	end
	local screen = screens[name]
	if screen and screen.IsOpen then
		closeScreen(name)
	else
		openScreen(name)
	end
end

function UIController.OpenInventory()
	openScreen("Inventory")
end

function UIController.OpenJournal()
	openScreen("Journal")
end

local function refreshScreen(name: string)
	local screen = screens[name]
	if screen and screen.IsOpen then
		screen:Refresh()
	end
end

local function closeDocument()
	if reader and reader.IsOpen then
		reader:Close()
		setModal("Document", false)
		local current = openScreenName()
		if current then
			selectForGamepad(screens[current]:SelectionTarget())
		else
			selectForGamepad(if pauseMenu and pauseMenu.IsOpen then pauseMenu.ResumeButton else nil)
		end
	end
end

-- tab: optional ("Settings" | "Controls")
-- Returns whether the pause menu is open afterwards (false if it failed to build).
function UIController.OpenPause(tab: string?): boolean
	if not pauseMenu then
		return false
	end
	if not pauseMenu.IsOpen then
		for name in screens do
			closeScreen(name)
		end
		pauseMenu:Open(tab)
		setModal("Pause", true)
		selectForGamepad(pauseMenu.ResumeButton)
		AudioController.Play("UIOpen")
	elseif tab and pauseMenu.ActiveTab ~= tab then
		pauseMenu:ShowTab(tab)
	end
	return true
end

closePause = function()
	if pauseMenu and pauseMenu.IsOpen then
		pauseMenu:Close()
		setModal("Pause", false)
		selectForGamepad(nil)
		UIController.PauseClosed:Fire()
	end
end

closeTopModal = function()
	local current = openScreenName()
	if reader and reader.IsOpen then
		closeDocument()
	elseif current then
		closeScreen(current)
	elseif pauseMenu and pauseMenu.IsOpen then
		closePause()
	end
end

local function addToJournal(documentId: string)
	local document = Documents[documentId]
	if not document or document.Collectible == false then
		return
	end
	for _, entry in journal do
		if entry.Id == documentId then
			return
		end
	end
	table.insert(journal, { Id = documentId, Title = "doc." .. documentId .. ".title" })
	refreshScreen("Journal")
end

function UIController.OpenDocument(documentId: string)
	local document = Documents[documentId]
	if not document or not reader then
		return
	end
	addToJournal(documentId)
	reader:Open(documentId, document, closeHint())
	setModal("Document", true)
	selectForGamepad(reader.CloseButton)
end

-- key: localization key; args: placeholder values (strings may be keys themselves)
function UIController.Notify(key: string, args: { [string]: any }?, kind: string?)
	if notifications then
		notifications:Push(Localization.T(key, args), kind)
		AudioController.Play("Notification")
	end
end

--[[ State -> HUD ---------------------------------------------------------------------- ]]

local function number(value: any, fallback: number): number
	return if type(value) == "number" then value else fallback
end

local function refreshHealth()
	local health = number(player:GetAttribute(Attr.Health), 100)
	local maxHealth = number(player:GetAttribute(Attr.MaxHealth), 100)
	hud:SetHealth(health, maxHealth)
	if lastHealth and health < lastHealth - 0.5 then
		hud:FlashDamage(lastHealth - health)
	end
	lastHealth = health
end

local function refreshStamina()
	local maxStamina = number(player:GetAttribute(Attr.MaxStamina), MovementConfig.Stamina.Max)
	local stamina = number(player:GetAttribute(Attr.Stamina), maxStamina)
	hud:SetStamina(stamina, maxStamina, player:GetAttribute(Attr.Exhausted) == true)
end

local function refreshBattery()
	local battery = number(player:GetAttribute(Attr.FlashlightBattery), FlashlightConfig.Battery.Start)
	hud:SetBattery(battery, FlashlightConfig.Battery.Max, battery < FlashlightConfig.Battery.LowThreshold)
end

local function respawnAt(): number
	local value = player:GetAttribute(Attr.RespawnAt)
	return if type(value) == "number" then value else workspace:GetServerTimeNow() + GameConfig.RespawnDelay
end

local function refreshAlive()
	local alive = player:GetAttribute(Attr.Alive) == true
	if alive == wasAlive then
		return
	end
	if not alive and isInGame() then
		lastHealth = nil
		deathScreen:Show(respawnAt())
	else
		deathScreen:Hide()
	end
	wasAlive = alive
end

local function refreshRespawnAt()
	if not wasAlive and type(player:GetAttribute(Attr.RespawnAt)) == "number" then
		deathScreen:SetEndsAt(respawnAt())
	end
end

local function refreshDowned()
	local downed = player:GetAttribute(Attr.Downed) == true and isInGame()
	ClientState.Set("Downed", { "Prompts" }, downed)
	if downed then
		local endsAt = player:GetAttribute(Attr.BleedOutEndsAt)
		downedScreen:Show(if type(endsAt) == "number" then endsAt else nil)
	else
		downedScreen:Hide()
	end
end

local function refreshZone()
	if ClientState.IsBlocked("Hud") or player:GetAttribute(Attr.ClientLoaded) ~= true then
		return
	end
	local zone = ZoneQuery.ById(Zones, player:GetAttribute(Attr.Zone) or "")
	if zone and zone.DisplayName then
		hud:ShowLocation(zone.Id, zone.DisplayName, zone.Subtitle, LOCATION_COOLDOWN)
	end
end

local function refreshHudVisible()
	local visible = not ClientState.IsBlocked("Hud")
	hud:SetVisible(visible)
	hud:SetCrosshairVisible(not ClientState.IsBlocked("Cursor"))
	if visible then
		task.delay(0.8, refreshZone)
	end
end

-- The party quest's current step as HUD data, or nil.
local function currentObjective()
	local state = sessionState
	if not state then
		return nil, nil
	end
	local questId = state:GetAttribute(Attr.QuestId)
	local stepIndex = state:GetAttribute(Attr.QuestStep)
	local quest = if type(questId) == "string" then Quests[questId] else nil
	local step = if quest and type(stepIndex) == "number" then quest.Steps[stepIndex] else nil
	if not step then
		return nil, nil
	end
	return {
		Text = step.Text,
		Detail = step.Detail,
		Progress = number(state:GetAttribute(Attr.QuestProgress), 0),
		Total = number(state:GetAttribute(Attr.QuestTotal), 0),
	}, questId .. ":" .. step.Id
end

local function journalData()
	local data = { Quest = nil, Documents = journal }
	local state = sessionState
	if state then
		local questId = state:GetAttribute(Attr.QuestId)
		local stepIndex = state:GetAttribute(Attr.QuestStep)
		local quest = if type(questId) == "string" then Quests[questId] else nil
		if quest and type(stepIndex) == "number" then
			local steps = {}
			-- only steps the party has reached: the journal never spoils what comes next
			for index = 1, math.min(stepIndex, #quest.Steps) do
				table.insert(steps, { Text = quest.Steps[index].Text, Done = index < stepIndex })
			end
			data.Quest = { Title = quest.Title, Steps = steps }
		end
		local active, done = QuestLogic.ReadSides(Quests, state:GetAttributes(), Attr)
		local sides = {}
		for _, side in active do
			table.insert(sides, { Title = side.Title, Summary = Quests[side.Id].Summary, Text = side.Text, Done = false })
		end
		for _, questId in done do
			table.insert(sides, { Title = Quests[questId].Title, Summary = Quests[questId].Summary, Done = true })
		end
		data.Sides = sides
	end
	return data
end

--[[ Inventory (Phase 6) -------------------------------------------------------------- ]]

-- The local player's personal items, from the replicated Inv_<id> attributes.
local function personalItems(): { [string]: number }
	local items = {}
	for itemId, definition in Items do
		if not definition.Party then
			local count = player:GetAttribute(Attr.InventoryPrefix .. itemId)
			if type(count) == "number" and count > 0 then
				items[itemId] = count
			end
		end
	end
	return items
end

function UIController.GetItemCount(itemId: string): number
	local count = player:GetAttribute(Attr.InventoryPrefix .. itemId)
	return if type(count) == "number" then count else 0
end

local function actionKeyName(action: string): string?
	local kind = InputController.GetInputType()
	local binding = InputController.GetBindings()[action]
	if kind == "Touch" or not binding then
		return nil
	end
	if kind == "Gamepad" then
		local button = (binding.Gamepad or {})[1]
		return if button then KeyNames.Gamepad(button) else nil
	end
	local input = (binding.Keyboard or {})[1]
	return if input then KeyNames.Keyboard(input) else nil
end

local function inventoryData()
	local items = personalItems()
	local equipped = player:GetAttribute(Attr.EquippedItem)
	local list = {}
	for _, entry in InventoryModel.Sorted(Items, items, InventoryConfig.CategoryOrder) do
		local definition = Items[entry.Id]
		-- one tile per stack: a stack of up to MaxStack items takes one slot
		local stacks = {}
		local maxStack = math.max(definition.MaxStack or 1, 1)
		local left = entry.Count
		while left > 0 do
			table.insert(stacks, math.min(left, maxStack))
			left -= maxStack
		end
		local use = definition.Use
		table.insert(list, {
			Id = entry.Id,
			Count = entry.Count,
			Stacks = stacks,
			Name = "item." .. entry.Id,
			Desc = "item." .. entry.Id .. ".desc",
			DescArgs = if use then { amount = use.Amount, charge = use.Charge } else nil,
			Category = "inv.category." .. string.lower(definition.Category),
			Color = definition.Color,
			Use = use ~= nil,
			Equip = definition.Weapon ~= nil,
			Equipped = equipped == entry.Id,
			Drop = InventoryModel.CanDrop(definition),
		})
	end

	-- the party's story items (party flags Item_<id>)
	local party = {}
	local state = sessionState
	local partyIds = {}
	for itemId, definition in Items do
		if definition.Party then
			table.insert(partyIds, itemId)
		end
	end
	table.sort(partyIds)
	for _, itemId in partyIds do
		if state and state:GetAttribute(Attr.FlagPrefix .. "Item_" .. itemId) == true then
			table.insert(party, {
				Id = itemId,
				Name = "item." .. itemId,
				Desc = "item." .. itemId .. ".desc",
				Color = Items[itemId].Color,
			})
		end
	end

	return {
		SlotsUsed = InventoryModel.SlotsUsed(Items, items),
		Slots = InventoryConfig.Slots,
		Weapon = if type(equipped) == "string" and Items[equipped] then "item." .. equipped else nil,
		MedicalKey = actionKeyName("UseMedical"),
		Items = list,
		Party = party,
	}
end

local function refreshInventoryPage()
	refreshScreen("Inventory")
end

-- Item use progress bar for the own character.
local function refreshUse()
	local character = player.Character
	local itemId = character and character:GetAttribute(Attr.UsingItem)
	local startedAt = character and character:GetAttribute(Attr.UseStartedAt)
	local endsAt = character and character:GetAttribute(Attr.UseEndsAt)
	if type(itemId) == "string" and type(startedAt) == "number" and type(endsAt) == "number" then
		hud:ShowUse("item." .. itemId, startedAt, endsAt)
	else
		hud:HideUse()
	end
end

local function watchCharacterUse(character: Model)
	for _, name in { Attr.UsingItem, Attr.UseStartedAt, Attr.UseEndsAt } do
		character:GetAttributeChangedSignal(name):Connect(refreshUse)
	end
	refreshUse()
end

local function watchSession()
	local state = ReplicatedStorage:WaitForChild(Constants.Names.SessionState)
	sessionState = state

	local shownKey: string? = nil
	local function refreshObjective()
		local objective, key = currentObjective()
		local announce = shownKey ~= nil and key ~= nil and key ~= shownKey
		shownKey = key
		hud:SetObjective(objective, announce)
		if announce then
			AudioController.Play("ObjectiveUpdated")
		end
		refreshScreen("Journal")
	end

	local function refreshParty()
		local hostId = state:GetAttribute(Attr.HostUserId)
		local entries = {}
		for _, other in Players:GetPlayers() do
			if other ~= player and other:GetAttribute(Attr.InGame) == true then
				table.insert(entries, {
					Name = other.DisplayName,
					Health = number(other:GetAttribute(Attr.Health), 100),
					MaxHealth = number(other:GetAttribute(Attr.MaxHealth), 100),
					Alive = other:GetAttribute(Attr.Alive) == true,
					Downed = other:GetAttribute(Attr.Downed) == true,
					IsHost = other.UserId == hostId,
				})
			end
		end
		table.sort(entries, function(a, b)
			return a.Name < b.Name
		end)
		hud:SetParty(entries)
	end
	local function watchPlayer(other: Player)
		if other == player then
			return
		end
		for _, name in { Attr.Health, Attr.MaxHealth, Attr.Alive, Attr.InGame, Attr.Downed } do
			other:GetAttributeChangedSignal(name):Connect(refreshParty)
		end
	end

	-- shared clues: documents whose JournalFlag the party has set
	local flagToDocument = {}
	for documentId, document in Documents do
		if document.JournalFlag then
			flagToDocument[Attr.FlagPrefix .. document.JournalFlag] = documentId
		end
	end
	local function checkFlag(attribute: string)
		local documentId = flagToDocument[attribute]
		if documentId and state:GetAttribute(attribute) == true then
			addToJournal(documentId)
		end
	end

	local function refreshSides()
		local active = QuestLogic.ReadSides(Quests, state:GetAttributes(), Attr)
		hud:SetSideObjectives(active)
		refreshScreen("Journal")
	end
	local sidePrefixes = { Attr.SideQuestPrefix, Attr.SideProgressPrefix, Attr.SideTotalPrefix, Attr.SideDonePrefix }
	local partyItemPrefix = Attr.FlagPrefix .. "Item_"

	for _, name in { Attr.QuestId, Attr.QuestStep, Attr.QuestProgress, Attr.QuestTotal } do
		state:GetAttributeChangedSignal(name):Connect(refreshObjective)
	end
	state:GetAttributeChangedSignal(Attr.HostUserId):Connect(refreshParty)
	state.AttributeChanged:Connect(checkFlag)
	state.AttributeChanged:Connect(function(attribute: string)
		for _, prefix in sidePrefixes do
			if string.sub(attribute, 1, #prefix) == prefix then
				refreshSides()
				return
			end
		end
		if string.sub(attribute, 1, #partyItemPrefix) == partyItemPrefix then
			refreshInventoryPage()
		end
	end)
	for attribute in state:GetAttributes() do
		checkFlag(attribute)
	end
	Players.PlayerAdded:Connect(function(other)
		watchPlayer(other)
		refreshParty()
	end)
	Players.PlayerRemoving:Connect(function()
		task.defer(refreshParty)
	end)
	for _, other in Players:GetPlayers() do
		watchPlayer(other)
	end
	Localization.LanguageChanged:Connect(refreshParty)
	refreshObjective()
	refreshSides()
	refreshParty()
end

--[[ Lifecycle ------------------------------------------------------------------------- ]]

local function disableCoreGui()
	for _ = 1, 10 do
		local ok = pcall(function()
			StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.Health, false)
			StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.Backpack, false)
		end)
		if ok then
			return
		end
		task.wait(0.5)
	end
end

local function updateScale(scale: UIScale)
	local viewport = workspace.CurrentCamera.ViewportSize
	scale.Scale = math.clamp(math.min(viewport.X / 1280, viewport.Y / 720), 0.65, 1.25)
end

-- A full-screen ScreenGui with the shared UI scale (also used by other controllers).
function UIController.CreateScreen(name: string, displayOrder: number): ScreenGui
	local gui = Create.new("ScreenGui", {
		Name = name,
		ResetOnSpawn = false,
		IgnoreGuiInset = true,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		DisplayOrder = displayOrder,
	})
	local scale = Create.new("UIScale", { Parent = gui })
	updateScale(scale)
	workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(function()
		updateScale(scale)
	end)
	gui.Parent = player:WaitForChild("PlayerGui")
	return gui
end

function UIController.Start()
	task.spawn(disableCoreGui)

	Button.OnClick = function()
		AudioController.Play("UIClick")
	end

	local gui = UIController.CreateScreen("BlackwoodUI", 5)
	local overlay = UIController.CreateScreen("BlackwoodOverlay", 20)

	hud = Hud.new(gui)
	notifications = Notifications.new(gui)
	deathScreen = DeathScreen.new(gui)
	downedScreen = DownedScreen.new(gui)
	reader = DocumentReader.new(overlay, closeDocument)
	-- Built in isolation: a broken settings row must not take the HUD, notifications,
	-- documents and the session watcher down with it (they are set up below).
	local built, result = pcall(PauseMenu.new, overlay, SettingsConfig.Definitions, SettingsConfig.Categories, {
		GetSetting = SettingsController.Get,
		SetSetting = SettingsController.Set,
		GetBindings = function()
			local rows = {}
			for _, action in {
				"Sprint", "Crouch", "Flashlight", "TogglePerspective",
				"LightAttack", "HeavyAttack", "Block", "Dodge", "Inventory", "Journal", "UseMedical", "Pause",
			} do
				local binding = InputController.GetBindings()[action]
				if binding then
					table.insert(rows, binding)
				end
			end
			table.insert(rows, {
				Label = "action.interact",
				Keyboard = { Enum.KeyCode.E },
				Gamepad = { Enum.KeyCode.ButtonX },
			})
			return rows
		end,
		OpenScreen = openScreen,
		CanOpenScreens = isInGame, -- not from the main menu's settings
		Resume = closePause,
	}, "Blackwood " .. GameConfig.Version)
	if built then
		pauseMenu = result
	else
		warn(("[UI] pause menu failed to build, pause and settings are unavailable: %s"):format(tostring(result)))
	end
	SettingsController.Changed:Connect(function()
		if pauseMenu and pauseMenu.IsOpen then
			pauseMenu:RefreshSettings()
		end
	end)

	-- the inventory and journal screens, each built in isolation like the pause menu
	local screenBuilders = {
		Inventory = function()
			return InventoryScreen.new(overlay, {
				GetInventory = inventoryData,
				UseItem = function(id)
					closeScreen("Inventory") -- the use takes a few seconds: show the world and the bar
					NetClient.Fire("InventoryUse", id)
				end,
				EquipItem = function(id)
					NetClient.Fire("InventoryEquip", id)
				end,
				DropItem = function(id)
					NetClient.Fire("InventoryDrop", id, 1)
				end,
				Switch = openScreen,
				Close = function()
					closeScreen("Inventory")
				end,
			})
		end,
		Journal = function()
			return JournalScreen.new(overlay, {
				GetJournal = journalData,
				OpenDocument = UIController.OpenDocument, -- on top of the journal
				Switch = openScreen,
				Close = function()
					closeScreen("Journal")
				end,
			})
		end,
	}
	for name, build in screenBuilders do
		local ok, screen = pcall(build)
		if ok then
			screens[name] = screen
		else
			warn(("[UI] %s screen failed to build: %s"):format(name, tostring(screen)))
		end
	end
	InputController.InputTypeChanged:Connect(function()
		local current = openScreenName()
		if current then
			screens[current]:SetHint(screenHint(current))
		end
	end)

	-- mobile buttons (Pause, Inventory and Journal have no on-screen CAS buttons)
	if UserInputService.TouchEnabled then
		local pauseButton = Button.new(hud.Frame, "II", function()
			if pauseMenu and pauseMenu.IsOpen then
				closePause()
			elseif isInGame() then
				UIController.OpenPause()
			end
		end, { Size = UDim2.fromOffset(44, 44), Name = "PauseButton" })
		pauseButton.AnchorPoint = Vector2.new(1, 0)
		pauseButton.Position = UDim2.new(1, -16, 0, 64)
		local bagButton = Button.new(hud.Frame, "pause.tab.inventory", function()
			toggleScreen("Inventory")
		end, { Size = UDim2.fromOffset(104, 44), Name = "InventoryButton", TextSize = 14 })
		bagButton.AnchorPoint = Vector2.new(1, 0)
		bagButton.Position = UDim2.new(1, -68, 0, 64)
		local journalButton = Button.new(hud.Frame, "pause.tab.journal", function()
			toggleScreen("Journal")
		end, { Size = UDim2.fromOffset(104, 44), Name = "JournalButton", TextSize = 14 })
		journalButton.AnchorPoint = Vector2.new(1, 0)
		journalButton.Position = UDim2.new(1, -180, 0, 64)
	end

	for name, action in SCREEN_KEYS do
		InputController.Bind(action, function(state)
			if state == Enum.UserInputState.Begin then
				toggleScreen(name)
			end
		end)
	end

	InputController.Bind("Pause", function(state)
		if state ~= Enum.UserInputState.Begin then
			return
		end
		local current = openScreenName()
		if reader.IsOpen then
			closeDocument()
		elseif current then
			closeScreen(current)
		elseif pauseMenu and pauseMenu.IsOpen then
			closePause()
		elseif isInGame() then
			UIController.OpenPause()
		end
	end)

	-- server messages
	NetClient.On("Notify", function(payload)
		if type(payload) ~= "table" or type(payload.Key) ~= "string" then
			return
		end
		local args = if type(payload.Args) == "table" then payload.Args else nil
		local kind = if NOTIFY_KINDS[payload.Kind] then payload.Kind else "Info"
		UIController.Notify(payload.Key, args, kind)
	end)
	NetClient.On("OpenDocument", function(documentId)
		if type(documentId) == "string" then
			UIController.OpenDocument(documentId)
		end
	end)

	-- replicated player state
	for _, name in { Attr.Health, Attr.MaxHealth } do
		player:GetAttributeChangedSignal(name):Connect(refreshHealth)
	end
	for _, name in { Attr.Stamina, Attr.MaxStamina, Attr.Exhausted } do
		player:GetAttributeChangedSignal(name):Connect(refreshStamina)
	end
	player:GetAttributeChangedSignal(Attr.FlashlightBattery):Connect(refreshBattery)
	player:GetAttributeChangedSignal(Attr.Alive):Connect(refreshAlive)
	player:GetAttributeChangedSignal(Attr.RespawnAt):Connect(refreshRespawnAt)
	for _, name in { Attr.Downed, Attr.BleedOutEndsAt, Attr.InGame } do
		player:GetAttributeChangedSignal(name):Connect(refreshDowned)
	end
	player:GetAttributeChangedSignal(Attr.Zone):Connect(refreshZone)
	player.AttributeChanged:Connect(function(attribute: string)
		local prefix = Attr.InventoryPrefix
		if attribute == Attr.EquippedItem or string.sub(attribute, 1, #prefix) == prefix then
			refreshInventoryPage()
		end
	end)
	player.CharacterAdded:Connect(watchCharacterUse)
	if player.Character then
		watchCharacterUse(player.Character)
	end
	player:GetAttributeChangedSignal(Attr.ClientLoaded):Connect(refreshZone)
	ClientState.Changed:Connect(function(kind)
		if kind == "Hud" or kind == "Cursor" then
			refreshHudVisible()
		end
	end)
	refreshHealth()
	refreshStamina()
	refreshBattery()
	refreshAlive()
	refreshDowned()
	refreshHudVisible()

	task.spawn(watchSession)
end

return UIController
