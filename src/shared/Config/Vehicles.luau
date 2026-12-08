--[[
	Vehicles (Phase 8a). VehicleService (server) spawns and supervises them, the driver's
	VehicleController (client) drives them, VehicleMath holds the pure rules.

	How a vehicle works: a physics model (World/Builder/Vehicles). The wheels hang on
	HingeConstraints: Motor hinges spin all four wheels, Servo hinges turn the front
	wheels. Whoever sits in the VehicleSeat becomes the network owner of the whole
	vehicle; their client reads the seat's ThrottleFloat / SteerFloat (filled in by
	Roblox's own vehicle controls: keyboard, gamepad, touch thumbstick) and sets the
	hinges every frame. Without a driver the server owns it and holds it with the brake.

	Units: studs, seconds. 1 stud/s is about 1 km/h (1 stud = 0.28 m), which is why the
	speedometer shows studs/s as km/h.

	UNTESTED ASSUMPTIONS (to confirm in Studio, see docs/TESTING.md):
	  DriveSign: hinge motors spin positive around the attachments' X axis; the wheel
	             attachments point to the vehicle's right, so driving forward needs a
	             negative spin. If a vehicle drives backwards on W, flip it to 1.
	  SteerSign: a positive servo angle turns the wheels left (seen from above); the seat
	             reports right as positive, hence -1. If A and D are swapped, flip it.
]]

return {
	DriveSign = -1,
	SteerSign = -1,

	CollisionGroup = "Vehicles", -- parts of one vehicle never collide with each other

	Types = {
		-- Rusty pickup: two seats in the cab, two on the load bed. Fits the whole party.
		Pickup = {
			NameKey = "vehicle.pickup",
			Length = 16,
			Width = 7.4,
			WheelRadius = 1.5,
			WheelWidth = 1.1,
			WheelBase = 10, -- distance between the axles
			Track = 6.8, -- distance between the left and right wheel centres

			MaxSpeed = 68, -- studs/s forward (~68 km/h)
			ReverseSpeed = 20,
			Acceleration = 26, -- studs/s² while accelerating
			BrakeDeceleration = 60,
			CoastDeceleration = 8, -- engine braking with no throttle
			MotorTorque = 9000, -- per wheel
			BrakeTorque = 30000,
			CoastTorque = 1500,
			BrakeSwitchSpeed = 2, -- below this speed the opposite pedal drives instead of braking

			MaxSteerAngle = 32, -- degrees at walking pace
			HighSpeedSteer = 0.4, -- share of MaxSteerAngle left at MaxSpeed
			SteerSpeed = 5, -- rad/s the front wheels turn
			SteerTorque = 40000,

			-- Seats in vehicle space (X right, Y up from the ground, -Z forward). The first
			-- seat is the driver's VehicleSeat. Exit = where the player is put when leaving.
			Seats = {
				{ Position = Vector3.new(-1.5, 3.8, -1.2), Exit = Vector3.new(-6.5, 3, -1.2) },
				{ Position = Vector3.new(1.5, 3.8, -1.2), Exit = Vector3.new(6.5, 3, -1.2) },
				{ Position = Vector3.new(-1.6, 3.8, 4.4), Exit = Vector3.new(-6.5, 3, 4.4) },
				{ Position = Vector3.new(1.6, 3.8, 4.4), Exit = Vector3.new(6.5, 3, 4.4) },
			},
			Headlights = {
				Brightness = 3,
				Range = 70,
				Angle = 55,
			},
		},
	},

	-- Supervision on the server (VehicleService).
	CheckInterval = 0.25, -- seconds between checks of every vehicle
	EnterCooldown = 1, -- seconds between two enter attempts of one player
	SpeedCheck = {
		Tolerance = 1.35, -- factor on MaxSpeed (downhill, latency)
		Slack = 12, -- studs/s on top
		ViolationsBeforeReclaim = 3, -- checks in a row above the limit
		ReclaimSeconds = 2, -- the server takes the vehicle back for this long
	},
	FlipRecovery = {
		UpDot = 0.35, -- the roof points this far from up: lying on its side or roof
		Seconds = 3,
		MaxSpeed = 6, -- only recovered once it has come to rest
		Lift = 3, -- studs above the ground when set back on its wheels
	},
	Respawn = {
		FallY = -60, -- below this it fell out of the world: back to its spot at once
		IdleSeconds = 300, -- abandoned (nobody within NearbyRadius) this long ...
		Distance = 40, -- ... and this far from its spot: back to its spot
		NearbyRadius = 80,
	},
	Noise = {
		Interval = 0.5, -- seconds between engine noises (guards can hear vehicles)
		MinSpeed = 3,
		MinRadius = 22,
		MaxRadius = 60, -- at MaxSpeed
	},
	Horn = {
		Cooldown = 1.2,
		NoiseRadius = 90,
	},
	HeadlightDim = 0.12, -- headlights also come on in weather at least this dim (Config/Environment)
}
