--[[
	Movement and stamina tuning. Shared so the client can predict what the server enforces.
	Speeds are in studs/second (1 stud ~ 0.28 m; a Roblox character is ~5 studs tall).
]]

return {
	WalkSpeed = 12,
	SprintSpeed = 21,
	CrouchSpeed = 6.5,
	JumpHeight = 6,

	Stamina = {
		Max = 100,
		SprintDrainPerSecond = 15, -- ~6.5 s of continuous sprinting
		JumpCost = 12,
		RegenPerSecond = 22,
		RegenDelay = 1.1, -- seconds after the last drain before regeneration starts
		ExhaustedRegenDelay = 1.8, -- longer pause when the player runs completely dry
		MinToStartSprint = 10,
		ExhaustedRecoverThreshold = 35, -- sprint is locked until stamina climbs back to this
	},

	-- Horizontal speed (studs/s) above which the player counts as "moving" for stamina drain.
	MovingSpeedThreshold = 2,

	Crouch = {
		CameraOffsetY = -1.7, -- camera drop while crouched (no crouch animation yet, see ASSETS.md)
		NoiseMultiplier = 0.35, -- consumed by enemy hearing in Phase 5
	},

	FallDamage = {
		Enabled = true,
		MinImpactSpeed = 70, -- studs/s; ~12.5 stud drop
		DamagePerSpeed = 1.25, -- damage per stud/s above the minimum (a ~60 stud drop is lethal)
	},

	-- Server-side plausibility check of horizontal speed. Log-only until tuned in playtests.
	SpeedCheck = {
		Enabled = true,
		SampleInterval = 0.5,
		Tolerance = 1.6, -- multiplier over the state's allowed speed
		ViolationsBeforeWarn = 4,
	},

	-- Server stamina simulation rate (Hz).
	ServerTickRate = 10,
}
