--[[
	Default input bindings. InputController reads these; players can rebind at runtime
	(InputController.Rebind). Touch = true creates an on-screen button on mobile.
	Interact is not listed: ProximityPrompts handle it (Config/Interaction).
]]

return {
	Sprint = {
		Label = "Sprint",
		Keyboard = { Enum.KeyCode.LeftShift },
		Gamepad = { Enum.KeyCode.ButtonL3 },
		Touch = true,
		TouchPosition = UDim2.new(1, -170, 1, -150),
	},
	Crouch = {
		Label = "Crouch",
		Keyboard = { Enum.KeyCode.C, Enum.KeyCode.LeftControl },
		Gamepad = { Enum.KeyCode.ButtonB },
		Touch = true,
		TouchPosition = UDim2.new(1, -230, 1, -90),
	},
	Flashlight = {
		Label = "Flashlight",
		Keyboard = { Enum.KeyCode.F },
		Gamepad = { Enum.KeyCode.DPadUp },
		Touch = true,
		TouchPosition = UDim2.new(1, -110, 1, -210),
	},
	TogglePerspective = {
		Label = "Switch camera",
		Keyboard = { Enum.KeyCode.V },
		Gamepad = { Enum.KeyCode.DPadDown },
		Touch = true,
		TouchPosition = UDim2.new(1, -60, 0, 140),
	},
	Pause = {
		Label = "Pause / Settings",
		Keyboard = { Enum.KeyCode.P },
		Gamepad = { Enum.KeyCode.DPadRight },
		Touch = false, -- mobile uses the gear button in the HUD
	},
}
