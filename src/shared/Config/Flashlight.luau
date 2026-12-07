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

	-- Where the beam starts, relative to the head. Heads differ in size between avatars,
	-- so the position follows the head's size: right of centre, slightly up, and always in
	-- front of the face so the head can never block the light (it casts shadows).
	-- A default 1.2-stud head gives (0.45, 0.1, -0.9).
	Mount = {
		SideFraction = 0.375, -- of the head's width, to the right
		Up = 0.1, -- studs above the head's centre
		InFront = 0.3, -- studs in front of the face
	},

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
