--[[
	Flashlight tuning. The light itself is created by the server (so every player sees
	everyone's flashlight); clients only aim it and add visual flicker.
]]

return {
	StartsEquipped = true, -- Phase 6 moves this into the inventory (StarterItems)

	Light = {
		Brightness = 3.4,
		Range = 62,
		Angle = 46,
		Color = Color3.fromRGB(255, 238, 210),
		Shadows = true,
	},

	-- Attachment offset relative to the head (right, up, forward is -Z).
	HeadOffset = Vector3.new(0.45, 0.1, -0.9),

	Battery = {
		Max = 100,
		Start = 100,
		DrainPerSecond = 100 / 480, -- 8 minutes of continuous use
		LowThreshold = 18, -- below this the beam flickers
		ServerTickInterval = 1,
	},

	-- Look-direction replication (lets other players see where your beam points).
	Look = {
		ReportRate = 10, -- Hz, upper bound
		MinAngleDelta = 1.5, -- degrees; smaller changes are not sent
		RemoteBlendSpeed = 12,
		RemoteUpdateDistance = 240, -- studs; beams further away are not re-aimed
		AimRayLength = 140, -- third-person: aim at what the camera centre looks at
	},

	ToggleCooldown = 0.2,
}
