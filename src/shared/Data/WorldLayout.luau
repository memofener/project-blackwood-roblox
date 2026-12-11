--[[
	WorldLayout
	Anchor coordinates for the Blackwood map, shared by the world builder (server) and
	zone definitions (both sides). Change a location here and both stay consistent.

	Axes: +X = east, -Z = north. Ground level is Y = 0. Units are studs.
]]

local WorldLayout = {}

WorldLayout.Bounds = {
	MinX = -420,
	MaxX = 420,
	MinZ = -720,
	MaxZ = 450,
}

WorldLayout.MainStreet = {
	Z = 0,
	MinX = -300,
	MaxX = 300,
	RoadHalfWidth = 18,
	SidewalkWidth = 14,
}

WorldLayout.MapleStreet = {
	X = -40,
	StartZ = 18, -- joins Main Street's road edge
	EndZ = 400,
	RoadHalfWidth = 12,
	SidewalkWidth = 10,
	LotSetback = 22, -- lawn depth between sidewalk and house front
	LotSpacing = 60,
	FirstLotZ = 80,
	LotsPerSide = 5,
}

WorldLayout.LoggingRoad = {
	X = 230,
	StartZ = -32,
	EndZ = -585,
	Width = 14,
}

-- The party's home base: the player's house on Maple Street (east side, third lot).
WorldLayout.PlayerHouse = {
	Position = Vector3.new(4, 0, 200), -- centre of the front wall at ground level
	Facing = Vector3.new(-1, 0, 0), -- front door faces the street (west)
	Width = 38,
	Depth = 30,
	-- Party spawn points inside the living room, in house-local space
	-- (X = right when facing the street, Y = up, +Z = deeper into the house).
	-- (Kept clear of the living-room furniture in World/Layout/Residential.)
	SpawnPoints = {
		Vector3.new(-14, 4.5, 6),
		Vector3.new(-6.5, 4.5, 6.5),
		Vector3.new(-4.5, 4.5, 10.5),
		Vector3.new(-1, 4.5, 7),
	},
}

WorldLayout.RangerLookout = {
	Center = Vector3.new(230, 0, -622),
	ClearingRadius = 48,
}

-- Northfield's fenced shaft west of the lookout (Phase 5 guard encounter; Chapter 3 in
-- the story bible). Ground level is flat (Y = 0): hills and trees keep out of Radius.
-- Fence: MinZ is the north side. The gate is in the east fence, facing the trail.
WorldLayout.NorthfieldSite = {
	Center = Vector3.new(96, 0, -646),
	Radius = 46,
	Fence = { MinX = 66, MaxX = 126, MinZ = -668, MaxZ = -624, GateZ = -646, GateWidth = 10 },
	ShaftPad = { Center = Vector3.new(90, 0, -648), Size = 16 },
	Office = { Center = Vector3.new(110, 0, -661), Size = Vector2.new(14, 7) },
	-- Survey-marker trail from the lookout clearing to the gate.
	Trail = {
		Vector3.new(182, 0, -624),
		Vector3.new(162, 0, -631),
		Vector3.new(142, 0, -641),
		Vector3.new(127, 0, -646),
	},
	TrailWidth = 5,
	-- Floodlights: guards see as well as by day inside these circles at night.
	LitAreas = {
		{ Position = Vector3.new(100, 0, -629), Radius = 20 },
		{ Position = Vector3.new(72, 0, -650), Radius = 18 },
	},
	-- Studio test spawn (Config/Game Debug.SpawnAtNorthfield): the lookout clearing's
	-- west edge, out of the guards' sight, facing the trail.
	TestSpawn = Vector3.new(194, 0, -621),
	Guards = {
		-- gate guard: stands, looks down the trail
		{ Type = "NorthfieldGuard", Post = Vector3.new(121, 0, -641), Facing = Vector3.new(1, 0, 0) },
		-- inner patrol around the shaft pad
		{
			Type = "NorthfieldGuard",
			Post = Vector3.new(104, 0, -634),
			Facing = Vector3.new(-1, 0, 0),
			Route = {
				Vector3.new(104, 0, -634),
				Vector3.new(78, 0, -634),
				Vector3.new(78, 0, -662),
				Vector3.new(98, 0, -664),
				Vector3.new(104, 0, -650),
			},
		},
		-- outer patrol along the fence
		{
			Type = "NorthfieldGuard",
			Post = Vector3.new(132, 0, -619),
			Facing = Vector3.new(-1, 0, 0),
			Route = {
				Vector3.new(132, 0, -619),
				Vector3.new(60, 0, -618),
				Vector3.new(60, 0, -674),
				Vector3.new(132, 0, -674),
			},
		},
	},
}

-- Commercial lots: MinX/MaxX along Main Street, Side = "North" | "South".
WorldLayout.Lots = {
	PoliceStation = { Side = "North", MinX = -244, MaxX = -184, Depth = 42 },
	Hardware = { Side = "North", MinX = -172, MaxX = -138, Depth = 30 },
	Diner = { Side = "North", MinX = -126, MaxX = -82, Depth = 34 },
	Gazette = { Side = "North", MinX = -70, MaxX = -38, Depth = 30 },
	Pharmacy = { Side = "North", MinX = -26, MaxX = 10, Depth = 30 },
	ForLease = { Side = "North", MinX = 22, MaxX = 52, Depth = 28 },
	Tavern = { Side = "North", MinX = 64, MaxX = 104, Depth = 32 },
	CornerMart = { Side = "South", MinX = -152, MaxX = -110, Depth = 32 },
	Laundromat = { Side = "South", MinX = -100, MaxX = -68, Depth = 28 },
	Bank = { Side = "South", MinX = -8, MaxX = 34, Depth = 32 },
	VideoStore = { Side = "South", MinX = 46, MaxX = 82, Depth = 28 },
}

WorldLayout.GasStation = {
	Center = Vector3.new(152, 0, 78),
}

--[[ East side (Phase 8a) ----------------------------------------------------------------
	Main Street continues east past the old town limits as Route 9, a two-lane county road,
	to the industrial district (old sawmill, substation, rail yard, warehouses) and
	Northfield Energy's fenced Blackwood Research campus. Beyond the campus the road ends at
	the washed-out bridge. Bounds above stay the town + forest area the forest generator
	fills; EastBounds is the new land (Layout/Industrial and Layout/ResearchSite build it).
]]

WorldLayout.EastBounds = {
	MinX = 420, -- open to the town area (Bounds.MaxX) between MinZ and MaxZ
	MaxX = 900,
	MinZ = -330,
	MaxZ = 260,
}

WorldLayout.Route9 = {
	Z = 0,
	StartX = 300, -- Main Street's east end
	EndX = 862, -- barricade: the bridge is out
	RoadHalfWidth = 10,
	ShoulderWidth = 4, -- gravel on both sides
}

WorldLayout.Industrial = {
	-- north of Route 9
	Sawmill = { MinX = 336, MaxX = 452, MinZ = -128, MaxZ = -16 },
	Substation = { MinX = 478, MaxX = 548, MinZ = -96, MaxZ = -30, GateX = 513 },
	-- south of Route 9
	Warehouses = {
		{ Center = Vector3.new(372, 0, 46), Size = Vector2.new(56, 30) },
		{ Center = Vector3.new(452, 0, 46), Size = Vector2.new(56, 30) },
	},
	Rail = { MinX = 330, MaxX = 610, TrackZ = { 96, 110 } },
	SignalBox = Vector3.new(540, 0, 76),
}

-- Northfield's research campus. The fence keeps everyone out until Chapter 4 (the
-- interior is Phase 9); Phase 8a has the outside: the gate checkpoint, security cameras
-- and guards patrolling the fence. Fence: MinZ is the north side, the gate is in the south
-- fence where the access road from Route 9 arrives.
WorldLayout.ResearchSite = {
	Fence = { MinX = 640, MaxX = 812, MinZ = -244, MaxZ = -72, GateX = 720, GateWidth = 14, Height = 12 },
	AccessRoad = { X = 720, FromZ = -10, ToZ = -72, HalfWidth = 7 },
	Booth = Vector3.new(733, 0, -54), -- gate booth, east of the access road
	BarrierZ = -50, -- the boom across the access road
	MainBuilding = { MinX = 672, MaxX = 782, MinZ = -214, MaxZ = -150, Height = 26 },
	Lab = { MinX = 660, MaxX = 700, MinZ = -132, MaxZ = -104, Height = 14 },
	ParkingLot = { MinX = 736, MaxX = 798, MinZ = -132, MaxZ = -86 },
	-- floodlights: guards see as well as by day inside these circles at night
	LitAreas = {
		{ Position = Vector3.new(720, 0, -52), Radius = 22 },
		{ Position = Vector3.new(640, 0, -72), Radius = 14 },
		{ Position = Vector3.new(812, 0, -72), Radius = 14 },
		{ Position = Vector3.new(640, 0, -244), Radius = 14 },
		{ Position = Vector3.new(812, 0, -244), Radius = 14 },
	},
	-- Security cameras on poles just outside the fence. Yaw: degrees, 0 = looking north
	-- (-Z), 90 = west, 180 = south, 270 = east (CFrame.Angles(0, rad(yaw), 0)). Each camera
	-- sweeps Sweep degrees around its yaw in Period seconds.
	Cameras = {
		{ Position = Vector3.new(741, 9, -60), Yaw = 180, Pitch = -18, Sweep = 70, Period = 9, Phase = 0 },
		{ Position = Vector3.new(636, 10, -68), Yaw = 135, Pitch = -20, Sweep = 80, Period = 11, Phase = 0.3 },
		{ Position = Vector3.new(816, 10, -68), Yaw = 225, Pitch = -20, Sweep = 80, Period = 11, Phase = 0.7 },
		{ Position = Vector3.new(816, 10, -248), Yaw = 315, Pitch = -20, Sweep = 80, Period = 12, Phase = 0.1 },
		{ Position = Vector3.new(636, 10, -248), Yaw = 45, Pitch = -20, Sweep = 80, Period = 12, Phase = 0.55 },
	},
	-- Studio test spawn (Config/Game Debug.SpawnAtResearch): across Route 9 from the gate.
	TestSpawn = Vector3.new(706, 0, 30),
	Guards = {
		-- gate guard beside the booth, watching the access road
		{ Type = "NorthfieldGuard", Post = Vector3.new(728, 0, -46), Facing = Vector3.new(0, 0, 1) },
		-- perimeter patrol, clockwise round the outside of the fence
		{
			Type = "NorthfieldGuard",
			Post = Vector3.new(700, 0, -64),
			Facing = Vector3.new(-1, 0, 0),
			Route = {
				Vector3.new(700, 0, -64),
				Vector3.new(632, 0, -64),
				Vector3.new(632, 0, -252),
				Vector3.new(820, 0, -252),
				Vector3.new(820, 0, -64),
				Vector3.new(746, 0, -64),
			},
		},
		-- the same round, the other way and half a lap behind
		{
			Type = "NorthfieldGuard",
			Post = Vector3.new(820, 0, -160),
			Facing = Vector3.new(0, 0, -1),
			Route = {
				Vector3.new(820, 0, -160),
				Vector3.new(820, 0, -252),
				Vector3.new(632, 0, -252),
				Vector3.new(632, 0, -64),
				Vector3.new(820, 0, -64),
			},
		},
	},
}

--[[ South side and forest locations (Phase 8b) -------------------------------------------
	Pine Street leaves Main Street opposite the logging road and runs south to a turning
	circle: Blackwood High School on its west side, the county hospital on its east side
	(Layout/PineStreet). In the forest: Cedar Lake with its trailhead, reached by a gravel road
	from Main Street's west end, and an abandoned camp west of the Northfield fence
	(Layout/ForestLocations). Rectangles: MinZ is the north side.
]]

WorldLayout.PineStreet = {
	X = 230,
	StartZ = 18, -- joins Main Street's road edge
	EndZ = 330, -- centre of the turning circle
	RoadHalfWidth = 10,
	SidewalkWidth = 8,
	TurnRadius = 22, -- asphalt radius of the turning circle (sidewalk ring outside it)
}

WorldLayout.School = {
	-- main building: the front faces Pine Street (east), the facade is at MaxX
	Building = { MinX = 150, MaxX = 194, MinZ = 160, MaxZ = 268, Height = 22 },
	-- gymnasium behind the north half; its doors face the parking lot (north)
	Gym = { MinX = 104, MaxX = 150, MinZ = 160, MaxZ = 204, Height = 28 },
	ParkingLot = { MinX = 120, MaxX = 204, MinZ = 116, MaxZ = 156 },
	Field = { MinX = 84, MaxX = 140, MinZ = 216, MaxZ = 330 },
}

WorldLayout.Hospital = {
	-- main block: the front faces Pine Street (west), the facade is at MinX
	Building = { MinX = 290, MaxX = 334, MinZ = 176, MaxZ = 272, Height = 34 },
	-- emergency department north of it; its doors face the ambulance bay (north)
	Emergency = { MinX = 294, MaxX = 332, MinZ = 144, MaxZ = 176, Height = 14 },
	AmbulanceBay = { MinX = 296, MaxX = 330, MinZ = 124, MaxZ = 144 },
	ParkingLot = { MinX = 250, MaxX = 284, MinZ = 150, MaxZ = 300 },
	ServiceYard = { MinX = 292, MaxX = 334, MinZ = 276, MaxZ = 304 },
	EmergencyDriveZ = 130, -- the drive from Pine Street to the ambulance bay
}

WorldLayout.CedarLake = {
	-- two overlapping basins make the shore irregular
	Basins = {
		{ Center = Vector3.new(-250, 0, -365), Radius = 48 },
		{ Center = Vector3.new(-216, 0, -398), Radius = 30 },
	},
	Depth = 10,
	-- Cedar Lake Road: gravel, from Main Street's north sidewalk to the trailhead
	Road = { X = -258, FromZ = -32, ToZ = -180, Width = 12 },
	Trailhead = { MinX = -282, MaxX = -234, MinZ = -214, MaxZ = -180 },
	-- footpath from the trailhead to the dock on the south shore
	Trail = {
		Vector3.new(-258, 0, -214),
		Vector3.new(-263, 0, -250),
		Vector3.new(-253, 0, -288),
		Vector3.new(-250, 0, -312),
	},
	TrailWidth = 5,
	Dock = { Shore = Vector3.new(-250, 0, -314), Length = 26 }, -- reaches north into the water
	Campsite = { Center = Vector3.new(-170, 0, -350), Radius = 18 },
}

-- Somebody has been living rough here (Dawes' hideout in Chapter 3; Phase 8b builds it
-- empty). A faint path leads from the logging road, south of the Northfield fence.
WorldLayout.HiddenCamp = {
	Center = Vector3.new(-24, 0, -596),
	Radius = 22,
	Path = {
		Vector3.new(222, 0, -480),
		Vector3.new(140, 0, -520),
		Vector3.new(50, 0, -548),
		Vector3.new(-8, 0, -580),
	},
	PathWidth = 3,
}

-- Areas the forest generator keeps free of mounds (Layout/Forest) and the forest locations
-- clear of trees (Layout/ForestLocations). Circle: Center, Radius. Segment: From, To,
-- HalfWidth. Rect: MinX, MaxX, MinZ, MaxZ.
function WorldLayout.ForestKeepClear(): { any }
	local lake = WorldLayout.CedarLake
	local camp = WorldLayout.HiddenCamp
	local list = {}
	for _, basin in lake.Basins do
		table.insert(list, { Kind = "Circle", Center = basin.Center, Radius = basin.Radius + 14 })
	end
	table.insert(list, { Kind = "Circle", Center = lake.Campsite.Center, Radius = lake.Campsite.Radius + 4 })
	table.insert(list, {
		Kind = "Segment",
		From = Vector3.new(lake.Road.X, 0, lake.Road.FromZ),
		To = Vector3.new(lake.Road.X, 0, lake.Road.ToZ),
		HalfWidth = lake.Road.Width / 2 + 3,
	})
	local head = lake.Trailhead
	table.insert(list, {
		Kind = "Rect", MinX = head.MinX - 4, MaxX = head.MaxX + 4, MinZ = head.MinZ - 4, MaxZ = head.MaxZ + 4,
	})
	for index = 1, #lake.Trail - 1 do
		table.insert(list, { Kind = "Segment", From = lake.Trail[index], To = lake.Trail[index + 1],
			HalfWidth = lake.TrailWidth / 2 + 2 })
	end
	table.insert(list, { Kind = "Circle", Center = camp.Center, Radius = camp.Radius + 4 })
	for index = 1, #camp.Path - 1 do
		table.insert(list, { Kind = "Segment", From = camp.Path[index], To = camp.Path[index + 1],
			HalfWidth = camp.PathWidth / 2 + 1 })
	end
	return list
end

-- Horizontal distance from (x, z) to one ForestKeepClear shape (0 inside it).
function WorldLayout.DistanceToShape(shape, x: number, z: number): number
	if shape.Kind == "Circle" then
		local dx, dz = x - shape.Center.X, z - shape.Center.Z
		return math.max(0, math.sqrt(dx * dx + dz * dz) - shape.Radius)
	elseif shape.Kind == "Segment" then
		local a, b = shape.From, shape.To
		local abx, abz = b.X - a.X, b.Z - a.Z
		local length2 = abx * abx + abz * abz
		local t = 0
		if length2 > 0 then
			t = math.clamp(((x - a.X) * abx + (z - a.Z) * abz) / length2, 0, 1)
		end
		local dx, dz = x - (a.X + abx * t), z - (a.Z + abz * t)
		return math.max(0, math.sqrt(dx * dx + dz * dz) - shape.HalfWidth)
	end
	local cx = math.clamp(x, shape.MinX, shape.MaxX)
	local cz = math.clamp(z, shape.MinZ, shape.MaxZ)
	local dx, dz = x - cx, z - cz
	return math.sqrt(dx * dx + dz * dz)
end

-- Drivable vehicles (VehicleService). Position = ground level under the vehicle's
-- centre, Facing = its front. Type = Config/Vehicles Types.
WorldLayout.Vehicles = {
	-- the party's pickup in the driveway of the house on Maple Street
	{ Type = "Pickup", Position = Vector3.new(-2, 0.2, 175), Facing = Vector3.new(-1, 0, 0),
		Color = Color3.fromRGB(60, 66, 76) },
	-- downtown, in the parking lot behind Main Street's north side
	{ Type = "Pickup", Position = Vector3.new(174, 0.25, -74), Facing = Vector3.new(0, 0, 1),
		Color = Color3.fromRGB(120, 104, 60) },
	-- the sawmill yard on Route 9
	{ Type = "Pickup", Position = Vector3.new(372, 0.2, -30), Facing = Vector3.new(0, 0, 1),
		Color = Color3.fromRGB(130, 44, 36) },
}

-- Returns the CFrame of a house-style anchor (origin = front wall centre, LookVector = facing).
function WorldLayout.AnchorCFrame(anchor): CFrame
	return CFrame.lookAt(anchor.Position, anchor.Position + anchor.Facing)
end

-- Front-facade origin for a Main Street lot. LookVector points at the street.
function WorldLayout.LotCFrame(lot): CFrame
	local street = WorldLayout.MainStreet
	local frontZ = street.RoadHalfWidth + street.SidewalkWidth
	local centerX = (lot.MinX + lot.MaxX) / 2
	if lot.Side == "North" then
		local position = Vector3.new(centerX, 0, -frontZ)
		return CFrame.lookAt(position, position + Vector3.new(0, 0, 1))
	end
	local position = Vector3.new(centerX, 0, frontZ)
	return CFrame.lookAt(position, position + Vector3.new(0, 0, -1))
end

--[[ Chapters 2 and 3 (Phase 9a) ------------------------------------------------------------ ]]

-- Arthur's radio repair shop at the west end of Main Street (south side): a shop at the
-- front, his workshop at the back, an antenna mast in the yard. Building-local space as in
-- Structures (origin = front-wall centre at ground level, +Z = into the building); for a
-- south-side lot that is world X = centre X + x, world Z = front Z + z.
WorldLayout.Workshop = {
	Lot = { Side = "South", MinX = -264, MaxX = -212, Depth = 34 },
	Height = 12,
	FloorTop = 0.2, -- above the sidewalk (0.8), like the downtown buildings
	-- Arthur stands at his workbench (local), facing the back wall
	ArthurSpot = Vector3.new(-2, 0, 27.5),
	Bench = Vector3.new(-2, 0, 31.5), -- the middle of the workbench, against the back wall
	MastBase = Vector3.new(-14, 0, 48), -- antenna mast in the back yard
	Truck = { Position = Vector3.new(-205, 0.15, 52), Facing = Vector3.new(0, 0, -1) },
}

-- The Blackwood Gazette (Phase 9a: enterable). Front office with Dana Whitlock's desk,
-- the archive behind a locked door. North-side lot: world X = centre X - x,
-- world Z = -(front Z + z).
WorldLayout.GazetteInterior = {
	Height = 13,
	FloorTop = 0.2,
	ArchiveWallZ = 19, -- partition between the office and the archive
	DanaSpot = Vector3.new(5, 0, 12), -- behind her desk, facing the door
}

-- Officer Cole by his patrol car in front of the police department (Chapter 2).
WorldLayout.PoliceCruiser = { Position = Vector3.new(-213, 0.2, -14.5), Facing = Vector3.new(-1, 0, 0) }
WorldLayout.ColeSpot = { Position = Vector3.new(-213, 0.8, -21.5), LookAt = Vector3.new(-200, 0.8, -21.5) }

-- Laura Miller after her night shift, at the emergency entrance (Chapter 2).
WorldLayout.LauraSpot = { Position = Vector3.new(323, 0.2, 139.5), LookAt = Vector3.new(300, 0.2, 128) }

-- Where Arthur drops the party on the logging road at night (start of Chapter 3), at the
-- faint path to the hidden camp. Facing: west, along the path.
WorldLayout.DropOff = { Position = Vector3.new(229, 0, -474), Facing = Vector3.new(-1, 0, -0.45) }

-- Feet CFrames for up to four players at the drop-off, two by two, facing the path.
function WorldLayout.DropOffSpots(): { CFrame }
	local drop = WorldLayout.DropOff
	local base = CFrame.lookAt(drop.Position, drop.Position + drop.Facing)
	local spots = {}
	for _, offset in { Vector3.new(-2, 0, 0), Vector3.new(2, 0, 0), Vector3.new(-2, 0, 3.5), Vector3.new(2, 0, 3.5) } do
		table.insert(spots, base * CFrame.new(offset))
	end
	return spots
end

-- Where Dawes steps out of the trees when the party comes into his camp (Chapter 3).
WorldLayout.DawesSpot = {
	Hidden = Vector3.new(-30, 0, -616), -- behind the trailer
	Meet = Vector3.new(-26, 0, -602),
}

-- Northfield's vent compound, cut into the ridge north-east of the lookout (Chapter 3).
-- Survey stakes lead to it from the lookout clearing. MinZ is the north side; the gate is
-- in the west fence. The fence is closed: the way in is the gap a fallen tree tore into
-- the east fence. The guards (group "ridge") come with Chapter 3.
WorldLayout.RidgeSite = {
	Center = Vector3.new(348, 0, -667),
	Fence = { MinX = 320, MaxX = 376, MinZ = -694, MaxZ = -640, GateZ = -667, GateWidth = 10 },
	-- flattened into the hillside (Layout/RidgeSite); trees inside are taken out
	Pad = { MinX = 308, MaxX = 388, MinZ = -704, MaxZ = -630 },
	Gatehouse = { Center = Vector3.new(331, 0, -651), Size = Vector2.new(10, 8) }, -- door faces south
	LiftHouse = { Center = Vector3.new(359, 0, -676), Size = Vector2.new(18, 14) }, -- door faces west
	Gap = { MinZ = -660, MaxZ = -652 }, -- in the east fence
	-- survey stakes from the lookout clearing's north-east edge to the gate
	Trail = {
		Vector3.new(262, 0, -650),
		Vector3.new(282, 0, -660),
		Vector3.new(302, 0, -666),
		Vector3.new(318, 0, -667),
	},
	TrailWidth = 4,
	-- the man in a trance: from the lookout clearing, past the party, through the gate into
	-- the lift house (Chapter 3)
	ListenerPath = {
		Vector3.new(248, 0, -640),
		Vector3.new(262, 0, -650),
		Vector3.new(282, 0, -660),
		Vector3.new(302, 0, -666),
		Vector3.new(318, 0, -667),
		Vector3.new(334, 0, -669),
		Vector3.new(346, 0, -676),
	},
	ListenerTriggerRadius = 60, -- a player this close to the gate starts the scene
	LitAreas = {
		{ Position = Vector3.new(324, 0, -667), Radius = 14 },
		{ Position = Vector3.new(347, 0, -676), Radius = 12 },
	},
	-- Studio test spawn (Config/Game Debug.SpawnAtRidge): where the survey trail leaves the
	-- lookout clearing (flat ground), facing the site.
	TestSpawn = Vector3.new(258, 0, -646),
	Guards = {
		-- gate guard inside the gate, looking down the trail
		{ Type = "NorthfieldGuard", Post = Vector3.new(326, 0, -664), Facing = Vector3.new(-1, 0, 0) },
		-- patrol round the lift house and the gatehouse
		{
			Type = "NorthfieldGuard",
			Post = Vector3.new(372, 0, -688),
			Facing = Vector3.new(0, 0, 1),
			Route = {
				Vector3.new(372, 0, -688),
				Vector3.new(372, 0, -646),
				Vector3.new(342, 0, -646),
				Vector3.new(342, 0, -690),
			},
		},
	},
}

-- Every floodlit circle (guards see as well as by day inside them at night).
function WorldLayout.LitAreas(): { { Position: Vector3, Radius: number } }
	local list = {}
	for _, area in WorldLayout.NorthfieldSite.LitAreas do
		table.insert(list, area)
	end
	for _, area in WorldLayout.ResearchSite.LitAreas do
		table.insert(list, area)
	end
	for _, area in WorldLayout.RidgeSite.LitAreas do
		table.insert(list, area)
	end
	return list
end

return WorldLayout
