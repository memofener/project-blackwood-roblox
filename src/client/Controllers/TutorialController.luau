--[[
	TutorialController
	Short contextual hints for new players, each shown once per session and only while
	the player is in the game with nothing else on screen (no cutscene, menu or dialogue).
	The TutorialHints setting turns them off.

	  move         after entering the game
	  flashlight   shortly after (it is night)
	  interact     the first time an interaction prompt appears
	  sprint       on the first walk outside
	  journal      after reading the first document
	  crouch       when the story asks for it (StoryEvent "Hint", Arthur's advice)
	  perspective  after a few minutes of play
	  stealth      the first time a guard is near (queued by CombatController, as are the next)
	  attack       the first time a guard turns hostile
	  block, dodge after the first hit taken
	  heavy        after the first own hit
	  revive       when a teammate goes down

	Key names follow the current input device (keyboard, gamepad, touch).
]]

local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Constants = require(Shared.Constants)
local InteractionConfig = require(Shared.Config.Interaction)
local Zones = require(Shared.Data.Zones)
local Localization = require(Shared.Localization)
local ZoneQuery = require(Shared.Modules.ZoneQuery)

local Client = script.Parent.Parent
local NetClient = require(Client.Net.NetClient)
local ClientState = require(Client.Modules.ClientState)
local KeyNames = require(Client.Modules.KeyNames)
local HintPanel = require(Client.UI.HintPanel)

local InputController = require(script.Parent.InputController)
local SettingsController = require(script.Parent.SettingsController)
local UIController = require(script.Parent.UIController)

local TutorialController = {}

local Attr = Constants.Attributes
local SHOW_TIME = 7
local GAP = 1.5

-- hint id -> action whose key is shown ({key} in the text)
local HINT_ACTIONS = {
	flashlight = "Flashlight",
	sprint = "Sprint",
	crouch = "Crouch",
	journal = "Journal",
	perspective = "TogglePerspective",
	stealth = "Crouch",
	attack = "LightAttack",
	heavy = "HeavyAttack",
	block = "Block",
	dodge = "Dodge",
	inventory = "Inventory",
	medical = "UseMedical",
	weapon = "Inventory",
}

local player = Players.LocalPlayer
local panel = nil
local queue: { string } = {}
local shown: { [string]: boolean } = {}
local enteredAt: number? = nil

local function keyName(action: string): string
	local kind = InputController.GetInputType()
	if kind == "Touch" then
		return Localization.T("hint.touch_button")
	end
	local binding = InputController.GetBindings()[action]
	if not binding then
		return "?"
	end
	if kind == "Gamepad" then
		local button = (binding.Gamepad or {})[1]
		if button then
			return KeyNames.Gamepad(button)
		end
		return if binding.GamepadNote then Localization.T(binding.GamepadNote) else "?"
	end
	local input = (binding.Keyboard or {})[1]
	return if input then KeyNames.Keyboard(input) else "?"
end

local function interactKey(): string
	local kind = InputController.GetInputType()
	if kind == "Touch" then
		return Localization.T("hint.touch_tap")
	elseif kind == "Gamepad" then
		return (InteractionConfig.GamepadKey.Name:gsub("^Button", ""))
	end
	local text = UserInputService:GetStringForKeyCode(InteractionConfig.KeyboardKey)
	return if text and text ~= "" then text else InteractionConfig.KeyboardKey.Name
end

local function hintText(id: string): string
	if id == "move" then
		local kind = InputController.GetInputType()
		local device = if kind == "Gamepad" then "gamepad" elseif kind == "Touch" then "touch" else "keyboard"
		return Localization.T("hint.move." .. device)
	elseif id == "interact" then
		return Localization.T("hint.interact", { key = interactKey() })
	elseif id == "revive" then
		return Localization.T("hint.revive", { key = interactKey() })
	end
	return Localization.T("hint." .. id, { key = keyName(HINT_ACTIONS[id] or "") })
end

-- Queues a hint (each id once per session).
function TutorialController.Queue(id: string)
	if shown[id] or table.find(queue, id) then
		return
	end
	table.insert(queue, id)
end

local function canShow(): boolean
	return SettingsController.Get("TutorialHints") == true
		and player:GetAttribute(Attr.InGame) == true
		and player:GetAttribute(Attr.Alive) == true
		and not ClientState.IsBlocked("Hud")
		and not ClientState.IsBlocked("Cursor")
		and not UIController.IsModalOpen()
end

local function run()
	while true do
		task.wait(0.5)
		local id = queue[1]
		if id and canShow() then
			table.remove(queue, 1)
			shown[id] = true
			panel:Show(hintText(id))
			local shownAt = os.clock()
			while os.clock() - shownAt < SHOW_TIME and canShow() do
				task.wait(0.25)
			end
			panel:Hide()
			task.wait(GAP)
		end
		if enteredAt and os.clock() - enteredAt > 240 then
			TutorialController.Queue("perspective")
		end
	end
end

function TutorialController.Start()
	local gui = UIController.CreateScreen("BlackwoodHints", 6)
	panel = HintPanel.new(gui)

	local function onInGame()
		if player:GetAttribute(Attr.InGame) == true and not enteredAt then
			enteredAt = os.clock()
			TutorialController.Queue("move")
			task.delay(12, TutorialController.Queue, "flashlight")
		end
	end
	player:GetAttributeChangedSignal(Attr.InGame):Connect(onInGame)
	onInGame()

	ProximityPromptService.PromptShown:Connect(function()
		TutorialController.Queue("interact")
	end)
	player:GetAttributeChangedSignal(Attr.Zone):Connect(function()
		local zone = ZoneQuery.ById(Zones, player:GetAttribute(Attr.Zone) or "")
		if zone and not zone.Interior and enteredAt and os.clock() - enteredAt > 20 then
			TutorialController.Queue("sprint")
		end
	end)
	NetClient.On("OpenDocument", function()
		TutorialController.Queue("journal")
	end)
	NetClient.On("StoryEvent", function(payload)
		if type(payload) == "table" and payload.Kind == "Hint" and type(payload.Id) == "string" then
			TutorialController.Queue(payload.Id)
		end
	end)
	task.spawn(run)
end

return TutorialController
