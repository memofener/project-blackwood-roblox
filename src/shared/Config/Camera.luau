--[[
	Camera tuning. The CameraController wraps Roblox's default camera (which provides
	input handling, mobile support and wall collision) and layers perspective switching,
	an over-the-shoulder offset, FOV effects, view bobbing and shake on top of it.
]]

return {
	ThirdPerson = {
		DefaultDistance = 9,
		MinDistance = 6,
		MaxDistance = 13,
		ShoulderOffset = Vector3.new(1.7, 0.35, 0), -- camera-space (right, up, back)
		ShoulderCollisionPadding = 0.4,
	},

	FirstPerson = {
		ZoomDistance = 0.5,
		ForwardOffset = -0.65, -- pushes the eye in front of the face so the body can stay visible
	},

	-- How quickly offsets (crouch height, perspective) blend (higher = snappier).
	OffsetBlendSpeed = 10,

	FOV = {
		Default = 72,
		SprintBoost = 6,
		BlendSpeed = 6,
	},

	Bobbing = {
		WalkAmplitude = 0.045,
		SprintAmplitude = 0.09,
		Frequency = 1.75, -- steps per stud travelled factor
		CrouchMultiplier = 0.5,
	},

	Shake = {
		MaxRoll = 1.6, -- degrees
		MaxPitch = 2.2,
		MaxYaw = 1.6,
		MaxOffset = 0.18, -- studs
		Frequency = 14,
		Decay = 1.4, -- trauma per second
	},

	-- Riding a vehicle (Phase 8a): zoom range in third person, and the field of view
	-- widens by up to FovBoost degrees towards FovBoostSpeed (studs/s).
	Vehicle = {
		DefaultDistance = 18,
		MinDistance = 10,
		MaxDistance = 30,
		FovBoost = 10,
		FovBoostSpeed = 60,
	},

	-- Sensitivity multiplier range is defined in Config/Settings.
}
