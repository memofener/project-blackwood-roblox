--[[
	Default input bindings. InputController reads these; players can rebind at runtime
	(InputController.Rebind). Touch = true creates an on-screen button on mobile;
	CombatOnly buttons are hidden until CombatController shows them; OnDemand buttons are
	hidden until their controller shows them (e.g. UseMedical while hurt and carrying medicine).
	Keyboard entries are KeyCodes or mouse buttons (Enum.UserInputType.MouseButton1/2).
	Label is a localization key (Shared/Localization).
	HighPriority = true binds above Roblox's own default bindings (ContextActionService
	priority High): needed where a key is also a Roblox default, e.g. I (camera zoom).
	GamepadNote (localization key) replaces the gamepad column in the controls list for
	actions without a gamepad button of their own.
	Interact is not listed: ProximityPrompts handle it (Config/Interaction).
]]

return {
	Sprint = {
		Label = "action.sprint",
		Keyboard = { Enum.KeyCode.LeftShift },
		Gamepad = { Enum.KeyCode.ButtonL3 },
		Touch = true,
		TouchPosition = UDim2.new(1, -170, 1, -150),
	},
	Crouch = {
		Label = "action.crouch",
		Keyboard = { Enum.KeyCode.C, Enum.KeyCode.LeftControl },
		Gamepad = { Enum.KeyCode.ButtonB },
		Touch = true,
		TouchPosition = UDim2.new(1, -230, 1, -90),
	},
	Flashlight = {
		Label = "action.flashlight",
		Keyboard = { Enum.KeyCode.F },
		Gamepad = { Enum.KeyCode.DPadUp },
		Touch = true,
		TouchPosition = UDim2.new(1, -110, 1, -210),
	},
	TogglePerspective = {
		Label = "action.toggle_perspective",
		Keyboard = { Enum.KeyCode.V },
		Gamepad = { Enum.KeyCode.DPadDown },
		Touch = true,
		TouchPosition = UDim2.new(1, -60, 0, 140),
	},
	-- Combat (Phase 5). Touch buttons only appear while an enemy is close.
	LightAttack = {
		Label = "action.light_attack",
		Keyboard = { Enum.UserInputType.MouseButton1 },
		Gamepad = { Enum.KeyCode.ButtonR1 },
		Touch = true,
		TouchPosition = UDim2.new(1, -110, 1, -280),
		CombatOnly = true,
	},
	HeavyAttack = {
		Label = "action.heavy_attack",
		Keyboard = { Enum.UserInputType.MouseButton2 },
		Gamepad = { Enum.KeyCode.ButtonR2 },
		Touch = true,
		TouchPosition = UDim2.new(1, -180, 1, -250),
		CombatOnly = true,
	},
	Block = {
		Label = "action.block",
		Keyboard = { Enum.KeyCode.Q },
		Gamepad = { Enum.KeyCode.ButtonL1 },
		Touch = true,
		TouchPosition = UDim2.new(1, -250, 1, -210),
		CombatOnly = true,
	},
	Dodge = {
		Label = "action.dodge",
		Keyboard = { Enum.KeyCode.R },
		Gamepad = { Enum.KeyCode.ButtonL2 },
		Touch = true,
		TouchPosition = UDim2.new(1, -300, 1, -150),
		CombatOnly = true,
	},
	-- Inventory and journal: screens of their own. Mobile opens them with the buttons in
	-- the HUD. I is also the default camera's zoom-in key: the camera module binds it after
	-- us at the same priority and would swallow it, hence HighPriority.
	Inventory = {
		Label = "action.inventory",
		Keyboard = { Enum.KeyCode.I },
		Gamepad = { Enum.KeyCode.DPadLeft },
		Touch = false,
		HighPriority = true,
	},
	-- Every gamepad button is taken during play: gamepads switch to the journal from the
	-- inventory with L1 / R1.
	Journal = {
		Label = "action.journal",
		Keyboard = { Enum.KeyCode.J },
		Gamepad = {},
		Touch = false,
		HighPriority = true,
		GamepadNote = "controls.journal_gamepad",
	},
	UseMedical = {
		Label = "action.use_medical",
		Keyboard = { Enum.KeyCode.H },
		Gamepad = { Enum.KeyCode.ButtonY },
		Touch = true,
		TouchPosition = UDim2.new(1, -60, 1, -280),
		OnDemand = true,
	},
	-- Vehicles (Phase 8a). Driving itself uses Roblox's vehicle controls (W/S/A/D, the
	-- gamepad's left stick and triggers, the touch thumbstick); jump leaves the seat.
	-- The horn's touch button only shows while driving.
	Horn = {
		Label = "action.horn",
		Keyboard = { Enum.KeyCode.G },
		Gamepad = { Enum.KeyCode.ButtonR3 },
		Touch = true,
		TouchPosition = UDim2.new(1, -180, 1, -330),
		OnDemand = true,
	},
	Pause = {
		Label = "action.pause",
		Keyboard = { Enum.KeyCode.P },
		Gamepad = { Enum.KeyCode.DPadRight },
		Touch = false, -- mobile uses the gear button in the HUD
	},
}
