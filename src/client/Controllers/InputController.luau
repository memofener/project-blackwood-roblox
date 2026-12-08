--[[
	InputController
	Maps physical inputs (keyboard, gamepad, on-screen touch buttons) to named actions
	from Shared/Config/Keybinds using ContextActionService.

	  InputController.Bind("Flashlight", function(state) if state == Enum.UserInputState.Begin then ... end end)

	Handlers receive Begin / End (Cancel is reported as End). While anything blocks
	gameplay (ClientState "Gameplay": menus, cutscenes, dialogue), gameplay actions pass
	through to the UI and any held action (e.g. sprint) receives a synthetic End so nothing
	gets stuck. Touch button titles are localization keys.
	ContextActionService already ignores keys typed into a TextBox (chat).
	Touch buttons of CombatOnly and OnDemand actions stay hidden until SetTouchButtonVisible
	shows them.
	Actions are bound at the Default priority. Bindings marked HighPriority are bound at
	High, so a Roblox default binding of the same key (the camera's I / O zoom keys, bound
	again whenever the camera module restarts) cannot swallow them.
]]

local ContextActionService = game:GetService("ContextActionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Keybinds = require(Shared.Config.Keybinds)
local Localization = require(Shared.Localization)
local Signal = require(Shared.Modules.Signal)

local ClientState = require(script.Parent.Parent.Modules.ClientState)

local InputController = {}

InputController.InputTypeChanged = Signal.new() -- ("KeyboardMouse" | "Gamepad" | "Touch")

local ACTION_PREFIX = "Blackwood_"
-- keyboard shortcuts that also work (and close or switch their screen) while a menu is open
local ALWAYS_ENABLED = { Pause = true, Inventory = true, Journal = true }

local handlers: { [string]: { (Enum.UserInputState) -> () } } = {}
local held: { [string]: boolean } = {}
local bindings = {}
local gameplayEnabled = true
local inputType = "KeyboardMouse"
local touchVisible: { [string]: boolean } = {}

local function dispatch(action: string, state: Enum.UserInputState)
	if state == Enum.UserInputState.Cancel then
		state = Enum.UserInputState.End
	end
	if state == Enum.UserInputState.Begin then
		held[action] = true
	elseif state == Enum.UserInputState.End then
		if not held[action] then
			return -- never send End without a matching Begin
		end
		held[action] = nil
	else
		return
	end
	for _, handler in handlers[action] or {} do
		task.spawn(handler, state)
	end
end

local function classify(lastInput: Enum.UserInputType): string?
	if lastInput == Enum.UserInputType.Touch then
		return "Touch"
	elseif lastInput.Name:find("Gamepad") then
		return "Gamepad"
	elseif lastInput == Enum.UserInputType.Keyboard or lastInput.Name:find("Mouse") then
		return "KeyboardMouse"
	end
	return nil
end

local function applyTouchVisibility(action: string)
	local binding = bindings[action]
	if not binding or not binding.Touch then
		return
	end
	local button = ContextActionService:GetButton(ACTION_PREFIX .. action)
	if button then
		local visible = touchVisible[action]
		if visible == nil then
			visible = binding.CombatOnly ~= true and binding.OnDemand ~= true
		end
		button.Visible = visible
	end
end

local function bindAction(action: string, binding)
	local inputs = {}
	for _, keyCode in binding.Keyboard or {} do
		table.insert(inputs, keyCode)
	end
	for _, keyCode in binding.Gamepad or {} do
		table.insert(inputs, keyCode)
	end
	local name = ACTION_PREFIX .. action
	local priority = if binding.HighPriority
		then Enum.ContextActionPriority.High.Value
		else Enum.ContextActionPriority.Default.Value
	ContextActionService:BindActionAtPriority(name, function(_, state, input)
		if not gameplayEnabled then
			-- While a menu is open, gamepad buttons belong to menu navigation (d-pad);
			-- only keyboard shortcuts of always-enabled actions (Pause) still work.
			local fromGamepad = input.UserInputType.Name:find("Gamepad") ~= nil
			if not ALWAYS_ENABLED[action] or fromGamepad then
				return Enum.ContextActionResult.Pass
			end
		end
		dispatch(action, state)
		return Enum.ContextActionResult.Sink
	end, binding.Touch == true, priority, table.unpack(inputs))
	if binding.Touch then
		ContextActionService:SetTitle(name, Localization.T(binding.Label))
		if binding.TouchPosition then
			ContextActionService:SetPosition(name, binding.TouchPosition)
		end
		applyTouchVisibility(action)
	end
end

-- Shows or hides an action's on-screen touch button (no effect without one).
function InputController.SetTouchButtonVisible(action: string, visible: boolean)
	touchVisible[action] = visible
	applyTouchVisibility(action)
end

function InputController.Bind(action: string, handler: (Enum.UserInputState) -> ())
	assert(Keybinds[action], ("[Input] unknown action '%s'"):format(action))
	handlers[action] = handlers[action] or {}
	table.insert(handlers[action], handler)
end

function InputController.IsHeld(action: string): boolean
	return held[action] == true
end

function InputController.GetBindings()
	return bindings
end

function InputController.GetInputType(): string
	return inputType
end

local function setGameplayEnabled(enabled: boolean)
	if gameplayEnabled == enabled then
		return
	end
	gameplayEnabled = enabled
	if not enabled then
		for action in held do
			if not ALWAYS_ENABLED[action] then
				dispatch(action, Enum.UserInputState.End)
			end
		end
	end
end

function InputController.IsGameplayEnabled(): boolean
	return gameplayEnabled
end

-- Runtime rebinding (used by the future controls menu). Pass nil to keep a device's keys.
function InputController.Rebind(action: string, keyboard: { Enum.KeyCode }?, gamepad: { Enum.KeyCode }?)
	local binding = bindings[action]
	assert(binding, ("[Input] unknown action '%s'"):format(action))
	if held[action] then
		dispatch(action, Enum.UserInputState.End)
	end
	binding.Keyboard = keyboard or binding.Keyboard
	binding.Gamepad = gamepad or binding.Gamepad
	ContextActionService:UnbindAction(ACTION_PREFIX .. action)
	bindAction(action, binding)
end

function InputController.Init()
	for action, binding in Keybinds do
		bindings[action] = table.clone(binding)
	end
end

function InputController.Start()
	for action, binding in bindings do
		bindAction(action, binding)
	end
	setGameplayEnabled(not ClientState.IsBlocked("Gameplay"))
	ClientState.Changed:Connect(function(kind, blocked)
		if kind == "Gameplay" then
			setGameplayEnabled(not blocked)
		end
	end)
	Localization.LanguageChanged:Connect(function()
		for action, binding in bindings do
			if binding.Touch then
				ContextActionService:SetTitle(ACTION_PREFIX .. action, Localization.T(binding.Label))
			end
		end
	end)
	local function refreshInputType(lastInput: Enum.UserInputType)
		local kind = classify(lastInput)
		if kind and kind ~= inputType then
			inputType = kind
			InputController.InputTypeChanged:Fire(kind)
		end
	end
	if UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled then
		inputType = "Touch"
	end
	refreshInputType(UserInputService:GetLastInputType())
	UserInputService.LastInputTypeChanged:Connect(refreshInputType)
end

return InputController
