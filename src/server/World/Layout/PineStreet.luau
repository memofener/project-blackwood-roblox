--[[
	PineStreet
	The south side of town (Phase 8b; WorldLayout.PineStreet, School and Hospital): Pine
	Street leaves Main Street opposite the old logging road and ends in a turning circle.
	  - Terrain(): flattens the built area (the forest's edge hills must not reach into it)
	    and paints the service yard and the field's worn patches. Run AFTER Forest.Terrain.
	  - Build(parent, rng): the street (asphalt, sidewalks, turning circle, markings, lights,
	    signs), Blackwood High School (main building, gym, parking lot with school buses,
	    football field with bleachers) and the county hospital (main block, emergency
	    department with the ambulance bay, parking lot, service yard, rooftop helipad). Run
	    AFTER Forest.Build: outskirt trees that stand in the built area are removed here.

	Exteriors only, like every building in town: the doors are locked and explain why
	(docs/ROADMAP.md). Blockout geometry (docs/ASSETS.md).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Constants = require(Shared.Constants)
local WorldLayout = require(Shared.Data.WorldLayout)
local Builder = script.Parent.Parent.Builder
local Primitives = require(Builder.Primitives)
local Props = require(Builder.Props)
local Structures = require(Builder.Structures)
local TerrainBuilder = require(Builder.TerrainBuilder)

local Box = Primitives.Box
local M = Enum.Material
local Tags = Constants.Tags

local PineStreet = {}

local function rgb(r, g, b)
	return Color3.fromRGB(r, g, b)
end

local ASPHALT = rgb(48, 48, 52)
local CONCRETE = rgb(146, 144, 138)
local WHITE = rgb(210, 208, 200)
local YELLOW = rgb(196, 160, 60)
local MARKING = { CanCollide = false, CastShadow = false, CanQuery = false }
local DECOR = { CanCollide = false, CastShadow = false }

local ROAD_TOP = 0.2 -- same as Layout/Streets
local SIDEWALK_TOP = 0.8

local pine = WorldLayout.PineStreet
local school = WorldLayout.School
local hospital = WorldLayout.Hospital
local main = WorldLayout.MainStreet

local ROAD_WEST = pine.X - pine.RoadHalfWidth
local ROAD_EAST = pine.X + pine.RoadHalfWidth
local WALK_WEST = ROAD_WEST - pine.SidewalkWidth
local WALK_EAST = ROAD_EAST + pine.SidewalkWidth
local MAIN_FRONT = main.RoadHalfWidth + main.SidewalkWidth -- back of Main Street's sidewalk
local CIRCLE = Vector3.new(pine.X, 0, pine.EndZ)
local RING_OUTER = pine.TurnRadius + pine.SidewalkWidth

local SCHOOL_DRIVE = { MinZ = 126, MaxZ = 144 } -- parking lot entrance from Pine Street
local STALL_DEPTH = 18 -- a parked car is 15 to 17 studs long
local HOSPITAL_DRIVE = { MinZ = hospital.EmergencyDriveZ - 8, MaxZ = hospital.EmergencyDriveZ + 8 }
local HOSPITAL_EXIT = { MinZ = 284, MaxZ = 298 }

type Rect = { MinX: number, MaxX: number, MinZ: number, MaxZ: number }

-- Built areas: no hills, no outskirt trees.
local KEEP_CLEAR: { Rect } = {
	{ MinX = WALK_WEST - 2, MaxX = WALK_EAST + 2, MinZ = MAIN_FRONT, MaxZ = pine.EndZ },
	{ MinX = pine.X - RING_OUTER - 2, MaxX = pine.X + RING_OUTER + 2, MinZ = pine.EndZ - RING_OUTER,
		MaxZ = pine.EndZ + RING_OUTER + 2 },
	{ MinX = school.Field.MinX - 8, MaxX = WALK_WEST, MinZ = school.ParkingLot.MinZ - 4, MaxZ = school.Field.MaxZ + 12 },
	{ MinX = WALK_EAST, MaxX = hospital.Building.MaxX + 4, MinZ = hospital.AmbulanceBay.MinZ - 8,
		MaxZ = hospital.ServiceYard.MaxZ + 4 },
}

local function nearBuilt(x: number, z: number, margin: number): boolean
	for _, area in KEEP_CLEAR do
		local cx = math.clamp(x, area.MinX, area.MaxX)
		local cz = math.clamp(z, area.MinZ, area.MaxZ)
		local dx, dz = x - cx, z - cz
		if dx * dx + dz * dz <= margin * margin then
			return true
		end
	end
	return false
end

local function slab(parent: Instance, rect: Rect, top: number, material: Enum.Material, color: Color3, name: string?)
	local part = Box(parent, CFrame.new((rect.MinX + rect.MaxX) / 2, top - 0.5, (rect.MinZ + rect.MaxZ) / 2),
		Vector3.new(rect.MaxX - rect.MinX, 1, rect.MaxZ - rect.MinZ), material, color)
	if name then
		part.Name = name
	end
	return part
end

local function line(parent: Instance, from: Vector3, to: Vector3, width: number, color: Color3, y: number?)
	local a = Vector3.new(from.X, (y or ROAD_TOP) + 0.02, from.Z)
	local b = Vector3.new(to.X, (y or ROAD_TOP) + 0.02, to.Z)
	Box(parent, CFrame.lookAt((a + b) / 2, b), Vector3.new(width, 0.05, (b - a).Magnitude), M.SmoothPlastic, color,
		MARKING)
end

-- Flat disc (vertical cylinder) whose top is at `top`.
local function disc(parent: Instance, center: Vector3, radius: number, top: number, material: Enum.Material,
	color: Color3, props)
	local cf = CFrame.new(center.X, top - 0.5, center.Z) * CFrame.Angles(0, 0, math.pi / 2)
	return Primitives.Cylinder(parent, cf, 1, radius * 2, material, color, props)
end

-- Parking stall lines along Z (cars park facing east or west).
local function stalls(parent: Instance, x: number, minZ: number, maxZ: number, depth: number, spacing: number,
	top: number)
	local z = minZ
	while z <= maxZ do
		line(parent, Vector3.new(x, 0, z), Vector3.new(x + depth, 0, z), 0.35, WHITE, top)
		z += spacing
	end
end

--[[ Terrain --------------------------------------------------------------------------- ]]

function PineStreet.Terrain()
	for _, area in KEEP_CLEAR do
		TerrainBuilder.Flatten(area.MinX - 6, area.MaxX + 6, area.MinZ - 6, area.MaxZ + 6)
	end
	local yard = hospital.ServiceYard
	TerrainBuilder.Paint(yard.MinX, yard.MaxX, yard.MinZ, yard.MaxZ, M.Slate)
	-- worn grass in front of both goals and along the bleachers
	local field = school.Field
	for _, z in { field.MinZ + 12, field.MaxZ - 12 } do
		TerrainBuilder.PaintDisc(Vector3.new((field.MinX + field.MaxX) / 2, 0, z), 7, M.Ground)
	end
	TerrainBuilder.PaintStrip(Vector3.new(field.MaxX + 4, 0, 270), Vector3.new(field.MaxX + 4, 0, 326), 4, M.Ground)
end

--[[ Pine Street ----------------------------------------------------------------------- ]]

local function streetLight(parent: Instance, x: number, z: number, facing: Vector3, flicker: boolean?)
	local position = Vector3.new(x, SIDEWALK_TOP, z)
	Props.StreetLight(parent, CFrame.lookAt(position, position + facing), { Flicker = flicker })
end

local function buildStreet(parent: Instance)
	local model = Primitives.Model(parent, "PineStreet")

	-- asphalt and the turning circle
	slab(model, { MinX = ROAD_WEST, MaxX = ROAD_EAST, MinZ = main.RoadHalfWidth, MaxZ = pine.EndZ }, ROAD_TOP,
		M.Asphalt, ASPHALT, "Road")
	disc(model, CIRCLE, pine.TurnRadius, ROAD_TOP, M.Asphalt, ASPHALT)

	-- sidewalks, broken where the driveways cross them
	local function walk(minX: number, maxX: number, minZ: number, maxZ: number)
		if maxZ - minZ > 0.5 then
			slab(model, { MinX = minX, MaxX = maxX, MinZ = minZ, MaxZ = maxZ }, SIDEWALK_TOP, M.Concrete, CONCRETE,
				"Sidewalk")
		end
	end
	local ringStart = pine.EndZ - math.sqrt(pine.TurnRadius ^ 2 - pine.RoadHalfWidth ^ 2)
	walk(WALK_WEST, ROAD_WEST, MAIN_FRONT, SCHOOL_DRIVE.MinZ)
	walk(WALK_WEST, ROAD_WEST, SCHOOL_DRIVE.MaxZ, ringStart + 2)
	walk(ROAD_EAST, WALK_EAST, MAIN_FRONT, HOSPITAL_DRIVE.MinZ)
	walk(ROAD_EAST, WALK_EAST, HOSPITAL_DRIVE.MaxZ, HOSPITAL_EXIT.MinZ)
	walk(ROAD_EAST, WALK_EAST, HOSPITAL_EXIT.MaxZ, ringStart + 2)
	-- the sidewalk ring round the turning circle: short segments
	local mid = (pine.TurnRadius + RING_OUTER) / 2
	local segments = 28
	local segmentLength = 2 * math.pi * RING_OUTER / segments + 0.6
	for index = 0, segments - 1 do
		local angle = (index + 0.5) / segments * 2 * math.pi
		local direction = Vector3.new(math.cos(angle), 0, math.sin(angle))
		-- skip the part where the street enters the circle (north side)
		if direction.Z < -0.9 then
			continue
		end
		local center = CIRCLE + direction * mid + Vector3.new(0, SIDEWALK_TOP - 1, 0)
		Box(model, CFrame.lookAt(center, center + direction), Vector3.new(segmentLength, 2, pine.SidewalkWidth),
			M.Concrete, CONCRETE, { Name = "Sidewalk" })
	end

	-- markings: dashed centre line, crosswalks at Main Street and at the school, stop line
	local z = main.RoadHalfWidth + 16
	while z < ringStart - 4 do
		line(model, Vector3.new(pine.X, 0, z), Vector3.new(pine.X, 0, z + 6), 0.3, YELLOW)
		z += 12
	end
	for _, crossZ in { (main.RoadHalfWidth + MAIN_FRONT) / 2, 220 } do
		local x = ROAD_WEST + 1.5
		while x < ROAD_EAST - 1 do
			Box(model, CFrame.new(x, ROAD_TOP + 0.02, crossZ), Vector3.new(1.6, 0.05, 7), M.SmoothPlastic, WHITE,
				MARKING)
			x += 3.2
		end
	end
	line(model, Vector3.new(pine.X + 0.3, 0, MAIN_FRONT + 4), Vector3.new(ROAD_EAST - 0.5, 0, MAIN_FRONT + 4), 0.8,
		WHITE)

	-- signs at the corner
	local corner = Vector3.new(ROAD_EAST + 3, SIDEWALK_TOP, MAIN_FRONT + 2)
	Props.StreetSign(model, CFrame.lookAt(corner, corner + Vector3.new(0, 0, -1)), "MAIN ST", "PINE ST")
	local stop = Vector3.new(ROAD_EAST + 2, SIDEWALK_TOP, MAIN_FRONT + 8)
	Props.PostSign(model, CFrame.lookAt(stop, stop + Vector3.new(0, 0, 1)), "STOP", Vector2.new(2.6, 2.6), {
		Background = rgb(170, 30, 30), TextColor = rgb(240, 240, 240), Height = 6,
	})
	local outlet = Vector3.new(ROAD_WEST - 2, SIDEWALK_TOP, MAIN_FRONT + 10)
	Props.PostSign(model, CFrame.lookAt(outlet, outlet + Vector3.new(0, 0, -1)), "NO OUTLET", Vector2.new(4, 1.4), {
		Background = rgb(222, 180, 40), TextColor = rgb(20, 20, 20), Height = 6,
	})
	-- blue hospital signs on Main Street, one for each direction
	for _, data in { { Vector3.new(196, SIDEWALK_TOP, main.RoadHalfWidth + 3), Vector3.new(-1, 0, 0) },
		{ Vector3.new(264, SIDEWALK_TOP, -main.RoadHalfWidth - 3), Vector3.new(1, 0, 0) } } do
		Props.PostSign(model, CFrame.lookAt(data[1], data[1] + data[2]), "H\nHOSPITAL - PINE ST", Vector2.new(4.4, 3.4),
			{ Background = rgb(28, 70, 150), TextColor = rgb(240, 244, 250), Height = 6 })
	end
	local schoolZone = Vector3.new(ROAD_WEST - 2, SIDEWALK_TOP, 156)
	Props.PostSign(model, CFrame.lookAt(schoolZone, schoolZone + Vector3.new(0, 0, -1)),
		"SCHOOL ZONE\nSPEED LIMIT 15", Vector2.new(3.4, 4), {
			Background = rgb(214, 220, 60), TextColor = rgb(20, 20, 20), Height = 6,
		})

	-- street lights on alternating sides, clear of the driveways
	for _, data in { { false, 62 }, { true, 108 }, { false, 170 }, { true, 200 }, { false, 246 }, { true, 272 } } do
		local east, lightZ = data[1], data[2]
		streetLight(model, if east then ROAD_EAST + 2 else ROAD_WEST - 2, lightZ,
			if east then Vector3.new(-1, 0, 0) else Vector3.new(1, 0, 0), lightZ == 200)
	end
	streetLight(model, pine.X, pine.EndZ + RING_OUTER - 4, Vector3.new(0, 0, -1))
end

--[[ Blackwood High School ------------------------------------------------------------- ]]

local function buildSchoolBuildings(model: Model, rng: Random)
	local building = school.Building
	local brick = rgb(142, 76, 60)
	local trim = rgb(214, 206, 190)
	local entranceZ = (building.MinZ + building.MaxZ) / 2
	local front = Vector3.new(building.MaxX, 0, entranceZ)
	Structures.Solid(model, CFrame.lookAt(front, front + Vector3.xAxis), {
		Name = "SchoolMain", Width = building.MaxZ - building.MinZ, Depth = building.MaxX - building.MinX,
		Height = building.Height, Floors = 2, Material = M.Brick, Color = brick, TrimColor = trim, Roof = "Flat",
		Parapet = 2, WindowsPerFloor = 12, WindowWidth = 5, LitChance = 0.05,
		Door = { X = 0, Width = 8, Height = 9, Glass = true, LockedMessage = "locked.school", ObjectText = "obj.school" },
	}, rng)
	-- entrance portico with the school's name
	local portico = Vector3.new(building.MaxX + 5, 11.2, entranceZ)
	Box(model, CFrame.new(portico), Vector3.new(10, 1, 22), M.Concrete, trim)
	for _, dz in { -10, 10 } do
		Primitives.Post(model, Vector3.new(building.MaxX + 9, 0, entranceZ + dz), 10.7, 1.2, M.Concrete, trim)
	end
	local fascia = Box(model, CFrame.lookAt(portico + Vector3.new(5.1, 0.9, 0), portico + Vector3.new(10, 0.9, 0)),
		Vector3.new(21, 2.2, 0.2), M.SmoothPlastic, rgb(30, 52, 40), DECOR)
	Primitives.Sign(fascia, Enum.NormalId.Front, "BLACKWOOD HIGH SCHOOL", {
		Font = Enum.Font.Garamond, TextColor = rgb(232, 222, 190), Background = rgb(30, 52, 40),
	})
	local lamp = Box(model, CFrame.new(portico - Vector3.new(0, 0.6, 0)), Vector3.new(3, 0.2, 3), M.SmoothPlastic,
		rgb(255, 236, 200), DECOR)
	Primitives.Tag(lamp, Tags.NightLamp)
	local light = Primitives.Light(lamp, "PointLight", { Brightness = 1.2, Range = 16, Color = rgb(255, 226, 180),
		Enabled = false })
	Primitives.Tag(light, Tags.NightLight)

	-- gymnasium behind the north half, doors towards the parking lot
	local gym = school.Gym
	local gymFront = Vector3.new((gym.MinX + gym.MaxX) / 2, 0, gym.MinZ)
	Structures.Solid(model, CFrame.lookAt(gymFront, gymFront - Vector3.zAxis), {
		Name = "SchoolGym", Width = gym.MaxX - gym.MinX, Depth = gym.MaxZ - gym.MinZ, Height = gym.Height,
		Floors = 1, Material = M.Brick, Color = rgb(132, 70, 56), TrimColor = trim, Roof = "Flat", Parapet = 1.5,
		WindowsPerFloor = 5, WindowWidth = 6, WindowHeight = 4, LitChance = 0,
		Door = { X = 8, Width = 8, Height = 9, LockedMessage = "locked.school_gym", ObjectText = "obj.school_gym",
			Color = rgb(40, 62, 48) },
		Sign = { Text = "HOME OF THE TIMBERWOLVES", Width = 30, Height = 2.6, Y = 23, TextColor = rgb(232, 222, 190),
			Background = rgb(30, 52, 40), Font = Enum.Font.GothamBlack },
	}, rng)

	-- front lawn: walk, flagpole, name sign and the letter board
	slab(model, { MinX = building.MaxX, MaxX = WALK_WEST, MinZ = entranceZ - 4, MaxZ = entranceZ + 4 }, 0.5, M.Concrete,
		CONCRETE)
	Props.Flagpole(model, Vector3.new(WALK_WEST - 7, 0, entranceZ + 18), 28, rgb(32, 44, 88))
	local monument = Vector3.new(WALK_WEST - 6, 0, building.MinZ + 18)
	Box(model, CFrame.new(monument + Vector3.new(0, 2.4, 0)), Vector3.new(2, 4.8, 14), M.Brick, rgb(120, 66, 52))
	local name = Box(model, CFrame.lookAt(monument + Vector3.new(1.05, 2.8, 0), monument + Vector3.new(5, 2.8, 0)),
		Vector3.new(12, 3, 0.1), M.SmoothPlastic, rgb(30, 52, 40), DECOR)
	Primitives.Sign(name, Enum.NormalId.Front, "BLACKWOOD HIGH SCHOOL\nHOME OF THE TIMBERWOLVES", {
		Font = Enum.Font.Garamond, TextColor = rgb(232, 222, 190), Background = rgb(30, 52, 40),
	})
	local board = Vector3.new(WALK_WEST - 6, 0, building.MaxZ - 16)
	Props.PostSign(model, CFrame.lookAt(board, board + Vector3.xAxis), "NO CLASSES THIS WEEK\nPOWER OUTAGES\nSTAY SAFE",
		Vector2.new(10, 4.4), { Background = rgb(236, 236, 230), TextColor = rgb(20, 20, 20), Height = 3.5,
			Font = Enum.Font.Arcade })
	-- bike rack and benches by the entrance
	for index = 0, 5 do
		local z = entranceZ - 22 + index * 1.4
		Primitives.Span(model, Vector3.new(building.MaxX + 6, 0.3, z), Vector3.new(building.MaxX + 6, 2.6, z), 0.2,
			M.Metal, rgb(120, 120, 124))
	end
	Box(model, CFrame.new(building.MaxX + 6, 2.6, entranceZ - 18.5), Vector3.new(0.2, 0.2, 7.4), M.Metal,
		rgb(120, 120, 124))
	for _, dz in { -14, 14 } do
		local bench = Vector3.new(building.MaxX + 2.5, 0, entranceZ + dz)
		Props.Bench(model, CFrame.lookAt(bench, bench + Vector3.xAxis))
	end
	-- dumpsters behind the gym
	for _, x in { gym.MinX + 6, gym.MinX + 14 } do
		local position = Vector3.new(x, 0, gym.MaxZ + 4)
		Props.Dumpster(model, CFrame.lookAt(position, position + Vector3.zAxis))
	end
end

local function buildSchoolParking(model: Model, rng: Random)
	local lot = school.ParkingLot
	slab(model, lot, ROAD_TOP, M.Asphalt, ASPHALT, "ParkingLot")
	slab(model, { MinX = lot.MaxX, MaxX = ROAD_WEST, MinZ = SCHOOL_DRIVE.MinZ, MaxZ = SCHOOL_DRIVE.MaxZ }, ROAD_TOP,
		M.Asphalt, ASPHALT, "Driveway")
	-- two buses parked nose to the exit, cars in the stalls along the south edge
	for _, z in { lot.MinZ + 6, lot.MinZ + 15 } do
		local position = Vector3.new(lot.MinX + 26, ROAD_TOP, z)
		Props.SchoolBus(model, CFrame.lookAt(position, position + Vector3.xAxis))
	end
	local x = lot.MinX + 48
	while x <= lot.MaxX - 4 do
		line(model, Vector3.new(x, 0, lot.MaxZ - 18), Vector3.new(x, 0, lot.MaxZ), 0.35, WHITE)
		x += 9
	end
	local colors = { rgb(92, 30, 30), rgb(60, 72, 88), rgb(150, 148, 140), rgb(40, 44, 40) }
	for _, carX in { lot.MinX + 52.5, lot.MinX + 70.5 } do
		local position = Vector3.new(carX, ROAD_TOP, lot.MaxZ - 8.5)
		Props.ParkedCar(model, CFrame.lookAt(position, position - Vector3.zAxis), colors[rng:NextInteger(1, #colors)])
	end
	local lamp = Vector3.new(lot.MinX + 44, ROAD_TOP, lot.MaxZ - 1)
	Props.StreetLight(model, CFrame.lookAt(lamp, lamp - Vector3.zAxis), { Flicker = true })
	local sign = Vector3.new(lot.MaxX - 2, 0, lot.MinZ - 2)
	Props.PostSign(model, CFrame.lookAt(sign, sign + Vector3.xAxis), "BUSES ONLY\n7:30 - 8:15  2:45 - 3:30",
		Vector2.new(4.6, 2.4), { Background = rgb(236, 236, 230), TextColor = rgb(20, 20, 20), Height = 5 })
end

local function goalpost(model: Model, z: number, x: number)
	local yellow = rgb(222, 190, 40)
	Primitives.Post(model, Vector3.new(x, 0, z), 10, 0.5, M.Metal, yellow)
	Box(model, CFrame.new(x, 10, z), Vector3.new(18.5, 0.45, 0.45), M.Metal, yellow)
	for _, dx in { -9, 9 } do
		Primitives.Post(model, Vector3.new(x + dx, 10, z), 14, 0.35, M.Metal, yellow)
	end
end

local function buildSchoolField(model: Model, rng: Random)
	local field = school.Field
	local centerX = (field.MinX + field.MaxX) / 2
	local playMinZ, playMaxZ = field.MinZ + 6, field.MaxZ - 6
	-- chalk lines: sidelines, end lines, every 10 yards (here every 10 studs) and midfield
	line(model, Vector3.new(field.MinX + 4, 0, playMinZ), Vector3.new(field.MinX + 4, 0, playMaxZ), 0.5, WHITE, 0)
	line(model, Vector3.new(field.MaxX - 4, 0, playMinZ), Vector3.new(field.MaxX - 4, 0, playMaxZ), 0.5, WHITE, 0)
	local z = playMinZ
	while z <= playMaxZ + 0.01 do
		line(model, Vector3.new(field.MinX + 4, 0, z), Vector3.new(field.MaxX - 4, 0, z), 0.4, WHITE, 0)
		z += (playMaxZ - playMinZ) / 10
	end
	goalpost(model, field.MinZ + 2, centerX)
	goalpost(model, field.MaxZ - 2, centerX)

	-- fence round the field (no barbed wire), open towards the bleachers
	local fenceOptions = { Height = 7, NoBarbedWire = true, Color = rgb(130, 134, 136) }
	local minX, maxX, minZ, maxZ = field.MinX - 3, field.MaxX + 3, field.MinZ - 3, field.MaxZ + 4
	Props.ChainLink(model, Vector3.new(minX, 0, minZ), Vector3.new(maxX, 0, minZ), fenceOptions)
	Props.ChainLink(model, Vector3.new(minX, 0, minZ), Vector3.new(minX, 0, maxZ), fenceOptions)
	Props.ChainLink(model, Vector3.new(minX, 0, maxZ), Vector3.new(maxX, 0, maxZ), fenceOptions)
	Props.ChainLink(model, Vector3.new(maxX, 0, minZ), Vector3.new(maxX, 0, 262), fenceOptions)
	Props.ChainLink(model, Vector3.new(maxX, 0, 274), Vector3.new(maxX, 0, maxZ), fenceOptions)

	-- bleachers on the east side, facing the field
	local bleachers = Vector3.new(maxX + 3, 0, 298)
	Props.Bleachers(model, CFrame.lookAt(bleachers, bleachers - Vector3.xAxis), 44, 6)

	-- scoreboard behind the south goal
	local board = Vector3.new(centerX, 0, maxZ + 6)
	for _, dx in { -6, 6 } do
		Primitives.Post(model, board + Vector3.new(dx, 0, 0), 14, 0.6, M.Metal, rgb(70, 72, 74))
	end
	local panel = Box(model, CFrame.lookAt(board + Vector3.new(0, 16, 0), board + Vector3.new(0, 16, -1)),
		Vector3.new(18, 6, 0.8), M.Metal, rgb(26, 28, 30))
	Primitives.Sign(panel, Enum.NormalId.Front, "TIMBERWOLVES\nHOME 0    GUEST 0", {
		Font = Enum.Font.Arcade, TextColor = rgb(200, 160, 60), Background = rgb(26, 28, 30),
	})
	-- light masts (the field lights stay off; the season is over)
	for _, corner in { Vector3.new(minX - 3, 0, minZ + 10), Vector3.new(minX - 3, 0, maxZ - 10),
		Vector3.new(maxX + 3, 0, minZ + 10) } do
		Primitives.Post(model, corner, 34, 0.9, M.Metal, rgb(110, 112, 114))
		local head = corner + Vector3.new(0, 34, 0)
		Box(model, CFrame.lookAt(head, Vector3.new(centerX, 0, (minZ + maxZ) / 2)), Vector3.new(6, 3, 1), M.Metal,
			rgb(60, 62, 64))
	end
	-- a forgotten ball and a tackling dummy
	Primitives.Ellipsoid(model, CFrame.new(centerX + rng:NextNumber(-12, 12), 0.45, 268) * CFrame.Angles(0, 0.6, 0),
		Vector3.new(0.9, 0.9, 1.4), M.Leather, rgb(110, 60, 36))
	local dummy = Vector3.new(field.MinX + 10, 0, field.MinZ + 22)
	Primitives.Post(model, dummy, 5, 1.6, M.Fabric, rgb(150, 30, 30))
end

local function buildSchool(parent: Instance, rng: Random)
	local model = Primitives.Model(parent, "BlackwoodHigh")
	buildSchoolBuildings(model, rng)
	buildSchoolParking(model, rng)
	buildSchoolField(model, rng)
end

--[[ County hospital ------------------------------------------------------------------- ]]

local HOSPITAL_WALL = rgb(206, 202, 192)
local HOSPITAL_TRIM = rgb(70, 110, 140)
local RED = rgb(176, 32, 32)

local function downlight(model: Model, position: Vector3, range: number)
	local lamp = Box(model, CFrame.new(position), Vector3.new(2.4, 0.15, 2.4), M.SmoothPlastic, rgb(236, 244, 255),
		DECOR)
	Primitives.Tag(lamp, Tags.NightLamp)
	local light = Primitives.Light(lamp, "SpotLight", {
		Face = Enum.NormalId.Bottom, Brightness = 2, Range = range, Angle = 120, Color = rgb(226, 238, 255),
		Shadows = false, Enabled = false,
	})
	Primitives.Tag(light, Tags.NightLight)
end

local function buildHospitalBuildings(model: Model, rng: Random)
	local building = hospital.Building
	local entranceZ = (building.MinZ + building.MaxZ) / 2
	local front = Vector3.new(building.MinX, 0, entranceZ)
	Structures.Solid(model, CFrame.lookAt(front, front - Vector3.xAxis), {
		Name = "HospitalMain", Width = building.MaxZ - building.MinZ, Depth = building.MaxX - building.MinX,
		Height = building.Height, Floors = 3, Material = M.Concrete, Color = HOSPITAL_WALL, TrimColor = HOSPITAL_TRIM,
		Roof = "Flat", Parapet = 1.5, WindowsPerFloor = 12, WindowWidth = 5, WindowHeight = 4.5, LitChance = 0.5,
		SideWindows = true, NoRoofUnit = true, -- the helipad needs the roof
		Door = { X = 0, Width = 10, Height = 9, Glass = true, LockedMessage = "locked.hospital_main",
			ObjectText = "obj.hospital_main" },
	}, rng)
	-- name on the roof edge
	local top = building.Height + 0.5
	for _, dz in { -14, 14 } do
		Box(model, CFrame.new(building.MinX + 2, top + 2.5, entranceZ + dz), Vector3.new(0.4, 5, 0.4), M.Metal,
			rgb(60, 62, 64))
	end
	local letters = Box(model, CFrame.lookAt(Vector3.new(building.MinX + 1.6, top + 4.4, entranceZ),
		Vector3.new(building.MinX - 5, top + 4.4, entranceZ)), Vector3.new(34, 3.4, 0.3), M.SmoothPlastic,
		rgb(30, 36, 44))
	Primitives.Sign(letters, Enum.NormalId.Front, "NORTHFIELD COUNTY HOSPITAL", {
		Font = Enum.Font.GothamBold, TextColor = rgb(236, 244, 255), Background = rgb(30, 36, 44), Glow = true,
	})
	-- helipad on the roof
	local pad = Vector3.new((building.MinX + building.MaxX) / 2 + 2, 0, entranceZ)
	disc(model, pad, 14, top + 0.06, M.SmoothPlastic, rgb(60, 62, 66), MARKING)
	disc(model, pad, 13, top + 0.08, M.SmoothPlastic, rgb(214, 180, 40), MARKING)
	disc(model, pad, 12, top + 0.1, M.SmoothPlastic, rgb(60, 62, 66), MARKING)
	for _, dz in { -3.2, 3.2 } do
		Box(model, CFrame.new(pad.X, top + 0.14, pad.Z + dz), Vector3.new(10, 0.05, 1.4), M.SmoothPlastic, WHITE,
			MARKING)
	end
	Box(model, CFrame.new(pad.X, top + 0.14, pad.Z), Vector3.new(1.4, 0.05, 6.4), M.SmoothPlastic, WHITE, MARKING)
	for _, dz in { -36, -26, 30 } do
		Box(model, CFrame.new(building.MaxX - 5, top + 1.5, entranceZ + dz), Vector3.new(5, 3, 6), M.Metal,
			rgb(150, 150, 148))
	end
	-- aircraft warning beacon above the roof edge, blinking red
	local mast = Vector3.new(building.MaxX - 3, top, building.MinZ + 3)
	Primitives.Post(model, mast, 6, 0.3, M.Metal, rgb(60, 62, 64))
	local beacon = Primitives.Ball(model, mast + Vector3.new(0, 6.3, 0), 0.7, M.Neon, RED, DECOR)
	beacon:SetAttribute(Constants.Attributes.BlinkPeriod, 2.4)
	Primitives.Tag(beacon, Tags.BlinkLight)
	local beaconLight = Primitives.Light(beacon, "PointLight", { Brightness = 1.5, Range = 12, Color = RED,
		Shadows = false })
	beaconLight:SetAttribute(Constants.Attributes.BlinkPeriod, 2.4)
	Primitives.Tag(beaconLight, Tags.BlinkLight)

	-- main entrance canopy over the drop-off
	local canopy = Vector3.new(building.MinX - 8, 11.5, entranceZ)
	Box(model, CFrame.new(canopy), Vector3.new(16, 1, 20), M.Concrete, HOSPITAL_WALL)
	for _, dz in { -9, 9 } do
		Primitives.Post(model, Vector3.new(building.MinX - 13, 0.2, entranceZ + dz), 10.8, 1, M.Metal, HOSPITAL_TRIM)
	end
	local fascia = Box(model, CFrame.lookAt(canopy + Vector3.new(-8.1, 0, 0), canopy + Vector3.new(-12, 0, 0)),
		Vector3.new(19, 1, 0.2), M.SmoothPlastic, HOSPITAL_TRIM, DECOR)
	Primitives.Sign(fascia, Enum.NormalId.Front, "MAIN ENTRANCE", {
		Font = Enum.Font.GothamBold, TextColor = rgb(236, 244, 255), Background = HOSPITAL_TRIM,
	})
	downlight(model, canopy - Vector3.new(0, 0.6, 0), 18)
	slab(model, { MinX = hospital.ParkingLot.MaxX, MaxX = building.MinX, MinZ = building.MinZ, MaxZ = building.MaxZ },
		0.5, M.Concrete, CONCRETE, "EntranceWalk")
	for _, dz in { -16, 16 } do
		local bench = Vector3.new(building.MinX - 2.5, 0.5, entranceZ + dz)
		Props.Bench(model, CFrame.lookAt(bench, bench - Vector3.xAxis))
	end
	Props.TrashCan(model, CFrame.new(building.MinX - 2, 0.5, entranceZ + 12))

	-- emergency department with its own sign and doors towards the ambulance bay
	local er = hospital.Emergency
	local erFront = Vector3.new((er.MinX + er.MaxX) / 2, 0, er.MinZ)
	Structures.Solid(model, CFrame.lookAt(erFront, erFront - Vector3.zAxis), {
		Name = "HospitalEmergency", Width = er.MaxX - er.MinX, Depth = er.MaxZ - er.MinZ, Height = er.Height,
		Floors = 1, Material = M.Concrete, Color = rgb(196, 192, 182), TrimColor = HOSPITAL_TRIM, Roof = "Flat",
		Parapet = 1, WindowsPerFloor = 4, LitChance = 0.9,
		Door = { X = 0, Width = 8, Height = 8.5, Glass = true, LockedMessage = "locked.hospital_er",
			ObjectText = "obj.hospital_er" },
		Sign = { Text = "EMERGENCY", Width = 18, Height = 2.6, Y = 11.4, TextColor = RED,
			Background = rgb(240, 240, 236), Glow = true, Font = Enum.Font.GothamBlack },
	}, rng)
end

local function buildAmbulanceBay(model: Model)
	local bay = hospital.AmbulanceBay
	local center = Vector3.new((bay.MinX + bay.MaxX) / 2, 0, (bay.MinZ + bay.MaxZ) / 2)
	slab(model, bay, ROAD_TOP, M.Asphalt, ASPHALT, "AmbulanceBay")
	Box(model, CFrame.new(center.X, 14, center.Z + 1), Vector3.new(bay.MaxX - bay.MinX, 1, bay.MaxZ - bay.MinZ + 2),
		M.Concrete, rgb(196, 192, 182))
	for _, x in { bay.MinX + 1, bay.MaxX - 1 } do
		Primitives.Post(model, Vector3.new(x, 0, bay.MinZ + 1), 13.5, 1, M.Metal, HOSPITAL_TRIM)
	end
	local fascia = Box(model, CFrame.lookAt(Vector3.new(center.X, 14, bay.MinZ - 0.1), Vector3.new(center.X, 14, -1000)),
		Vector3.new(16, 1, 0.2), M.SmoothPlastic, RED, DECOR)
	Primitives.Sign(fascia, Enum.NormalId.Front, "AMBULANCE ONLY", {
		Font = Enum.Font.GothamBlack, TextColor = rgb(240, 240, 236), Background = RED,
	})
	for _, dx in { -8, 8 } do
		downlight(model, Vector3.new(center.X + dx, 13.4, center.Z), 20)
	end
	-- one ambulance ready to leave, one bay empty
	local position = Vector3.new(center.X - 8, ROAD_TOP, center.Z - 2)
	Props.Ambulance(model, CFrame.lookAt(position, position - Vector3.zAxis))
	line(model, Vector3.new(center.X, 0, bay.MinZ + 2), Vector3.new(center.X, 0, bay.MaxZ - 1), 0.35, YELLOW)

	-- the drive from Pine Street
	local driveZ = hospital.EmergencyDriveZ
	slab(model, { MinX = ROAD_EAST, MaxX = bay.MinX, MinZ = driveZ - 8, MaxZ = driveZ + 8 }, ROAD_TOP, M.Asphalt,
		ASPHALT, "EmergencyDrive")
	local sign = Vector3.new(WALK_EAST + 2, 0, driveZ - 10)
	Props.PostSign(model, CFrame.lookAt(sign, sign - Vector3.xAxis), "EMERGENCY\n24 HOURS", Vector2.new(5, 2.6), {
		Background = RED, TextColor = rgb(240, 240, 236), Height = 5, Glow = true,
	})
end

local function buildHospitalParking(model: Model, rng: Random)
	local lot = hospital.ParkingLot
	local drive = hospital.EmergencyDriveZ
	slab(model, { MinX = lot.MinX, MaxX = lot.MaxX, MinZ = drive + 8, MaxZ = lot.MaxZ }, ROAD_TOP, M.Asphalt, ASPHALT,
		"ParkingLot")
	slab(model, { MinX = ROAD_EAST, MaxX = lot.MinX, MinZ = HOSPITAL_EXIT.MinZ, MaxZ = HOSPITAL_EXIT.MaxZ }, ROAD_TOP,
		M.Asphalt, ASPHALT, "Driveway")
	-- one row of stalls along the west side; the aisle and the drop-off lane are east of it
	stalls(model, lot.MinX, lot.MinZ + 4, HOSPITAL_EXIT.MinZ - 4, STALL_DEPTH, 9, ROAD_TOP)
	local colors = { rgb(92, 30, 30), rgb(48, 58, 70), rgb(170, 168, 160), rgb(40, 44, 40), rgb(110, 96, 70),
		rgb(26, 28, 32) }
	for _, stall in { 0, 2, 5, 9, 10, 13 } do
		local position = Vector3.new(lot.MinX + STALL_DEPTH / 2, ROAD_TOP, lot.MinZ + 8.5 + stall * 9)
		Props.ParkedCar(model, CFrame.lookAt(position, position - Vector3.xAxis), colors[rng:NextInteger(1, #colors)],
			if rng:NextNumber() < 0.3 then "Pickup" else nil)
	end
	-- crosswalk from the sidewalk to the entrance
	local entranceZ = (hospital.Building.MinZ + hospital.Building.MaxZ) / 2
	local x = lot.MinX + 1
	while x < lot.MaxX do
		Box(model, CFrame.new(x, ROAD_TOP + 0.02, entranceZ), Vector3.new(1.6, 0.05, 6), M.SmoothPlastic, WHITE,
			MARKING)
		x += 3.2
	end
	slab(model, { MinX = WALK_EAST, MaxX = lot.MinX, MinZ = entranceZ - 3, MaxZ = entranceZ + 3 }, 0.5, M.Concrete,
		CONCRETE)
	for _, z in { lot.MinZ + 44, lot.MaxZ - 44 } do
		local lamp = Vector3.new(lot.MinX - 1, 0, z)
		Props.StreetLight(model, CFrame.lookAt(lamp, lamp + Vector3.xAxis), nil)
	end
	local staff = Vector3.new(lot.MinX - 1, 0, lot.MaxZ - 24)
	Props.PostSign(model, CFrame.lookAt(staff, staff - Vector3.xAxis), "STAFF PARKING\nNIGHT SHIFT",
		Vector2.new(4.4, 2.2), { Background = rgb(28, 70, 150), TextColor = rgb(240, 244, 250), Height = 4.5 })
end

local function buildServiceYard(model: Model)
	local yard = hospital.ServiceYard
	local fenceOptions = { Height = 8, Color = rgb(120, 124, 126) }
	Props.ChainLink(model, Vector3.new(yard.MinX, 0, yard.MaxZ), Vector3.new(yard.MaxX, 0, yard.MaxZ), fenceOptions)
	Props.ChainLink(model, Vector3.new(yard.MinX, 0, yard.MinZ), Vector3.new(yard.MinX, 0, yard.MaxZ - 12), fenceOptions)
	-- backup generator, humming: the hospital runs on it during the blackouts
	local generatorCenter = Vector3.new(yard.MinX + 14, 3.5, yard.MaxZ - 9)
	local generator = Box(model, CFrame.lookAt(generatorCenter, generatorCenter - Vector3.xAxis), Vector3.new(7, 7, 14),
		M.Metal, rgb(196, 186, 150))
	Primitives.Sign(generator, Enum.NormalId.Front, "EMERGENCY GENERATOR\nDANGER - HIGH VOLTAGE", {
		Font = Enum.Font.GothamBold, TextColor = rgb(20, 20, 20), Background = rgb(214, 190, 60), Padding = 0.3,
	})
	Primitives.Post(model, Vector3.new(yard.MinX + 18, 7, yard.MaxZ - 10), 5, 0.7, M.Metal, rgb(60, 60, 62))
	local tank = Primitives.Post(model, Vector3.new(yard.MaxX - 8, 0, yard.MaxZ - 9), 16, 5, M.Metal,
		rgb(226, 226, 222))
	tank.Name = "OxygenTank"
	local label = Box(model, CFrame.new(yard.MaxX - 8, 8, yard.MaxZ - 11.55), Vector3.new(3, 1, 0.1), M.SmoothPlastic,
		rgb(40, 120, 60), DECOR)
	Primitives.Sign(label, Enum.NormalId.Front, "OXYGEN", {
		Font = Enum.Font.GothamBold, TextColor = rgb(240, 240, 236), Background = rgb(40, 120, 60),
	})
	for _, x in { yard.MinX + 28, yard.MinX + 35 } do
		local position = Vector3.new(x, 0, yard.MinZ + 4)
		Props.Dumpster(model, CFrame.lookAt(position, position - Vector3.zAxis))
	end
end

local function buildHospital(parent: Instance, rng: Random)
	local model = Primitives.Model(parent, "CountyHospital")
	buildHospitalBuildings(model, rng)
	buildAmbulanceBay(model)
	buildHospitalParking(model, rng)
	buildServiceYard(model)
end

--[[ Forest trees ---------------------------------------------------------------------- ]]

-- Removes outskirt trees and bushes (Layout/Forest) standing in the built area.
local function clearForest(world: Instance): number
	local forest = world:FindFirstChild("Forest")
	if not forest then
		return 0
	end
	local removed = 0
	for _, name in { "Trees", "Undergrowth", "OutskirtTrees" } do
		local group = forest:FindFirstChild(name)
		if not group then
			continue
		end
		for _, child in group:GetChildren() do
			local part = if child:IsA("BasePart") then child else child:FindFirstChildWhichIsA("BasePart")
			if part and nearBuilt(part.Position.X, part.Position.Z, 5) then
				child:Destroy()
				removed += 1
			end
		end
	end
	return removed
end

function PineStreet.Build(parent: Instance, rng: Random)
	local folder = Primitives.Folder(parent, "PineStreet")
	local removed = clearForest(parent)
	if removed > 0 then
		print(("[PineStreet] removed %d trees and bushes from the street, the school and the hospital"):format(removed))
	end
	buildStreet(folder)
	buildSchool(folder, rng)
	buildHospital(folder, rng)
	return folder
end

return PineStreet
