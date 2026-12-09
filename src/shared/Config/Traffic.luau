--[[
	Traffic (Phase 8b)
	Cars driving round town on the loops in Data/TrafficRoutes. TrafficService (server)
	decides how they move, TrafficController (client) draws them. Speeds in studs per
	second; the speed limits are on the route segments (Data/TrafficRoutes).
]]

return {
	Enabled = true,
	TickInterval = 0.2, -- seconds between server decisions
	SpawnInterval = 2, -- seconds between checks of the number of cars

	-- How many cars are out, by hour (Shared/Modules/TrafficMath.CountForHour). Blackwood
	-- is quiet at night: one car, often the sheriff's.
	Density = {
		{ FromHour = 6.5, ToHour = 9, Count = 6 },
		{ FromHour = 9, ToHour = 16, Count = 4 },
		{ FromHour = 16, ToHour = 19, Count = 6 },
		{ FromHour = 19, ToHour = 22.5, Count = 3 },
		{ FromHour = 22.5, ToHour = 6.5, Count = 1 },
	},
	MaxCars = 8,

	Acceleration = 7,
	Braking = 9, -- normal braking; an obstacle that appears close in front makes it brake harder
	LookAhead = 90, -- how far ahead a driver looks for obstacles and slower limits
	StopGap = 5, -- room left between bumper and obstacle
	StopTime = 1.2, -- seconds a car waits at a stop sign
	CarHalfLength = 8.5, -- centre to bumper (a pickup is 17 long)
	LaneHalfWidth = 3.4, -- an obstacle this close to the path (plus its radius) is in the way
	PlayerRadius = 1.6,
	PedestrianRadius = 1.4,
	VehicleRadius = 4,
	TrafficCarRadius = 3.6,
	SameDirectionDot = 0.3, -- other traffic only blocks if it heads roughly the same way
	-- Junctions (Data/TrafficRoutes Stops): a car at a stop sign or a give-way point waits
	-- while another car is inside JunctionRadius of the junction, or is moving towards it
	-- within JunctionApproach.
	JunctionRadius = 12,
	JunctionApproach = 60,
	YieldCommitDistance = 10, -- this close to a give-way point with the junction clear: go
	-- Cars that block each other in a circle (can happen where routes cross): after
	-- DeadlockSeconds one of them ignores other traffic for DeadlockIgnoreSeconds.
	DeadlockSeconds = 6,
	DeadlockIgnoreSeconds = 3,
	StuckDespawnSeconds = 40, -- standing that long (and out of sight): taken away

	-- A car appears or disappears only this far from every player (out of sight).
	SpawnMinDistance = 170,
	SpawnSpacing = 45, -- distance kept to other cars on the same route when appearing

	ReplanHorizon = 1, -- seconds: a new plan is published if the car would be...
	ReplanTolerance = 0.35, -- ...this many studs (or studs/s) off the old one

	Colors = {
		Color3.fromRGB(92, 30, 30),
		Color3.fromRGB(48, 58, 70),
		Color3.fromRGB(170, 168, 160),
		Color3.fromRGB(40, 44, 40),
		Color3.fromRGB(110, 96, 70),
		Color3.fromRGB(26, 28, 32),
		Color3.fromRGB(60, 72, 88),
		Color3.fromRGB(136, 120, 92),
	},
	PickupChance = 0.3,
}
