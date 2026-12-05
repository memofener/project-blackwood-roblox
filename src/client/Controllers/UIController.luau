--[[
	UIController
	Owns the Blackwood ScreenGui and wires replicated state into the UI modules:

	  Player attributes   Health/MaxHealth/Alive, Stamina/Exhausted, FlashlightBattery, Zone
	  SessionState        ObjectiveId (shared party objective), HostUserId
	  Remotes             Notify, OpenDocument

	It also manages modal screens (pause menu, document reader): while one is open the
	cursor is free (CameraController asks IsCursorRequested), gameplay input is passed
	through and interaction prompts are hidden.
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
local Documents = require(Shared.Data.Documents)
local Objectives = require(Shared.Data.Objectives)
local Zones = require(Shared.Data.Zones)
local ZoneQuery = require(Shared.Modules.ZoneQuery)

local Client = script.Parent.Parent
local NetClient = require(Client.Net.NetClient)
local UI = Client.UI
local Create = require(UI.Create)
local Hud = require(UI.Hud)
local Notifications = require(UI.Notifications)
local DocumentReader = require(UI.DocumentReader)
local PauseMenu = require(UI.PauseMenu)
local DeathScreen = require(UI.DeathScreen)
local Button = require(UI.Components.Button)

local SettingsController = require(script.Parent.SettingsController)
local InputController = require(script.Parent.InputController)
local AudioController = require(script.Parent.AudioController)
local InteractionController = require(script.Parent.InteractionController)

local UIController = {}

local Attr = Constants.Attributes
local CLOSE_ACTION = "Blackwood_CloseUI"
local LOCATION_COOLDOWN = 45
local NOTIFY_KINDS = { Info = true, Warning = true, Item = true, Party = true, Story = true }

local player = Players.LocalPlayer
local openModals: { [string]: boolean } = {}
local journal: { { Id: string, Title: string } } = {}

local root: ScreenGui? = nil
local hud = nil
local notifications = nil
local reader = nil
local pauseMenu = nil
local deathScreen = nil
local wasAlive = false
local lastHealth: number? = nil
local chapterShown = false

--[[ Modals ---------------------------------------------------------------------------- ]]

function UIController.IsCursorRequested(): boolean
	return next(openModals) ~= nil
end

local function closeHint(): string
	local kind = InputController.GetInputType()
	if kind == "Gamepad" then
		return "Press B to close"
	elseif kind == "Touch" then
		return ""
	end
	return "Press E or Backspace to close"
end

local closeTopModal: () -> ()

local function refreshModalState()
	local anyOpen = next(openModals) ~= nil
	InputController.SetGameplayEnabled(not anyOpen)
	InteractionController.SetEnabled(not anyOpen)
	if hud then
		hud:SetCrosshairVisible(not anyOpen)
	end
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

local function closeDocument()
	if reader and reader.IsOpen then
		reader:Close()
		setModal("Document", false)
		selectForGamepad(if pauseMenu and pauseMenu.IsOpen then pauseMenu.ResumeButton else nil)
	end
end

local function openPause()
	if pauseMenu and not pauseMenu.IsOpen then
		pauseMenu:Open()
		setModal("Pause", true)
		selectForGamepad(pauseMenu.ResumeButton)
		AudioController.Play("UIOpen")
	end
end

local function closePause()
	if pauseMenu and pauseMenu.IsOpen then
		pauseMenu:Close()
		setModal("Pause", false)
		selectForGamepad(nil)
	end
end

closeTopModal = function()
	if reader and reader.IsOpen then
		closeDocument()
	elseif pauseMenu and pauseMenu.IsOpen then
		closePause()
	end
end

function UIController.OpenDocument(documentId: string)
	local document = Documents[documentId]
	if not document or not reader then
		return
	end
	if document.Collectible ~= false then
		local known = false
		for _, entry in journal do
			if entry.Id == documentId then
				known = true
				break
			end
		end
		if not known then
			table.insert(journal, { Id = documentId, Title = document.Title })
		end
	end
	reader:Open(document, closeHint())
	setModal("Document", true)
	selectForGamepad(reader.CloseButton)
end

function UIController.Notify(text: string, kind: string?)
	if notifications then
		notifications:Push(text, kind)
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

local function refreshAlive()
	local alive = player:GetAttribute(Attr.Alive) == true
	if alive == wasAlive then
		return
	end
	if not alive then
		lastHealth = nil
		deathScreen:Show(GameConfig.RespawnDelay)
	else
		deathScreen:Hide()
	end
	wasAlive = alive
end

local function refreshZone()
	local zone = ZoneQuery.ById(Zones, player:GetAttribute(Attr.Zone) or "")
	if zone and zone.DisplayName and player:GetAttribute(Attr.ClientLoaded) == true then
		hud:ShowLocation(zone.Id, zone.DisplayName, zone.Subtitle, LOCATION_COOLDOWN)
	end
end

local function watchSession()
	local state = ReplicatedStorage:WaitForChild(Constants.Names.SessionState)
	local currentObjective: string? = nil
	local function refreshObjective()
		local id = state:GetAttribute(Attr.ObjectiveId)
		local objective = if type(id) == "string" then Objectives[id] else nil
		local announce = currentObjective ~= nil and id ~= currentObjective
		currentObjective = id
		hud:SetObjective(objective, announce)
		if announce and objective then
			AudioController.Play("ObjectiveUpdated")
		end
	end
	local function refreshParty()
		local hostId = state:GetAttribute(Attr.HostUserId)
		local entries = {}
		for _, other in Players:GetPlayers() do
			if other ~= player then
				table.insert(entries, {
					Name = other.DisplayName,
					Health = number(other:GetAttribute(Attr.Health), 100),
					MaxHealth = number(other:GetAttribute(Attr.MaxHealth), 100),
					Alive = other:GetAttribute(Attr.Alive) == true,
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
		for _, name in { Attr.Health, Attr.MaxHealth, Attr.Alive } do
			other:GetAttributeChangedSignal(name):Connect(refreshParty)
		end
	end

	state:GetAttributeChangedSignal(Attr.ObjectiveId):Connect(refreshObjective)
	state:GetAttributeChangedSignal(Attr.HostUserId):Connect(refreshParty)
	Players.PlayerAdded:Connect(function(other)
		watchPlayer(other)
		refreshParty()
	end)
	Players.PlayerRemoving:Connect(function(other)
		task.defer(refreshParty)
		if other ~= player then
			UIController.Notify(("%s left the session."):format(other.DisplayName), "Party")
		end
	end)
	for _, other in Players:GetPlayers() do
		watchPlayer(other)
	end
	refreshObjective()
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

function UIController.Start()
	task.spawn(disableCoreGui)

	local playerGui = player:WaitForChild("PlayerGui")
	local gui = Create.new("ScreenGui", {
		Name = "BlackwoodUI",
		ResetOnSpawn = false,
		IgnoreGuiInset = true,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		DisplayOrder = 5,
	})
	root = gui
	local scale = Create.new("UIScale", { Parent = gui })
	updateScale(scale)
	workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(function()
		updateScale(scale)
	end)

	Button.OnClick = function()
		AudioController.Play("UIClick")
	end

	hud = Hud.new(gui)
	notifications = Notifications.new(gui)
	deathScreen = DeathScreen.new(gui)
	reader = DocumentReader.new(gui, closeDocument)
	pauseMenu = PauseMenu.new(gui, SettingsController.Definitions, {
		GetSetting = SettingsController.Get,
		SetSetting = SettingsController.Set,
		GetBindings = function()
			local rows = {}
			for _, action in { "Sprint", "Crouch", "Flashlight", "TogglePerspective", "Pause" } do
				local binding = InputController.GetBindings()[action]
				if binding then
					table.insert(rows, binding)
				end
			end
			table.insert(rows, {
				Label = "Interact",
				Keyboard = { Enum.KeyCode.E },
				Gamepad = { Enum.KeyCode.ButtonX },
			})
			return rows
		end,
		GetJournal = function()
			return journal
		end,
		OpenDocument = function(id)
			closePause()
			UIController.OpenDocument(id)
		end,
		Resume = closePause,
	}, "Blackwood " .. GameConfig.Version)
	SettingsController.Changed:Connect(function()
		if pauseMenu.IsOpen then
			pauseMenu:RefreshSettings()
		end
	end)

	-- mobile pause button (Pause has no on-screen CAS button)
	if UserInputService.TouchEnabled then
		local pauseButton = Button.new(gui, "II", function()
			if pauseMenu.IsOpen then
				closePause()
			else
				openPause()
			end
		end, { Size = UDim2.fromOffset(44, 44), Name = "PauseButton" })
		pauseButton.AnchorPoint = Vector2.new(1, 0)
		pauseButton.Position = UDim2.new(1, -16, 0, 64)
	end

	gui.Parent = playerGui

	InputController.Bind("Pause", function(state)
		if state ~= Enum.UserInputState.Begin then
			return
		end
		if reader.IsOpen then
			closeDocument()
		elseif pauseMenu.IsOpen then
			closePause()
		else
			openPause()
		end
	end)

	-- server messages
	NetClient.On("Notify", function(payload)
		if type(payload) ~= "table" or type(payload.Text) ~= "string" then
			return
		end
		local kind = if NOTIFY_KINDS[payload.Kind] then payload.Kind else "Info"
		UIController.Notify(payload.Text, kind)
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
	player:GetAttributeChangedSignal(Attr.Zone):Connect(refreshZone)
	refreshHealth()
	refreshStamina()
	refreshBattery()
	refreshAlive()

	-- first spawn after the loading screen: chapter card, then the location title
	local function onLoaded()
		if chapterShown or player:GetAttribute(Attr.ClientLoaded) ~= true then
			return
		end
		chapterShown = true
		hud:ShowChapterCard("CHAPTER ONE", "The Disappearance")
		task.delay(7.5, refreshZone)
	end
	player:GetAttributeChangedSignal(Attr.ClientLoaded):Connect(onLoaded)
	onLoaded()

	task.spawn(watchSession)
end

return UIController
