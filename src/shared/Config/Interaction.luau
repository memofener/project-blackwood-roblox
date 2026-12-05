--[[
	Interaction system tuning.
]]

return {
	MaxActivationDistance = 8,
	DistanceTolerance = 5, -- extra studs allowed by the server check (latency)
	PlayerCooldown = 0.3, -- seconds between interactions per player
	RequiresLineOfSight = true,
	KeyboardKey = Enum.KeyCode.E,
	GamepadKey = Enum.KeyCode.ButtonX,

	Door = {
		OpenAngle = 95,
		TweenTime = 0.55,
		LockedMessage = "locked.default", -- localization key
	},

	Pickup = {
		DefaultBatteryAmount = 35,
	},
}
