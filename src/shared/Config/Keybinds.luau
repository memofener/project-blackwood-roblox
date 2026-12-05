--[[
	Default input bindings. InputController reads these; players can rebind at runtime
	(InputController.Rebind). Touch = true creates an on-screen button on mobile.
	Label is a localization key (Shared/Localization).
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
	Pause = {
		Label = "action.pause",
		Keyboard = { Enum.KeyCode.P },
		Gamepad = { Enum.KeyCode.DPadRight },
		Touch = false, -- mobile uses the gear button in the HUD
	},
}
