--[[
	Industrial
	Route 9 and the industrial district east of town (Phase 8a; WorldLayout.EastBounds,
	Route9 and Industrial):
	  - Terrain(rng): flattens the built areas, paints roads, yards and the rail bed, and
	    closes the east land with its own edge hills. Run AFTER Forest.Terrain: it removes
	    forest hills that reach into the district.
	  - Build(parent, rng): Route 9 (asphalt, markings, utility poles, street lights, signs and
	    the closed road at the washed-out bridge), the old sawmill (locked office and hall, log
	    piles, the rusty burner), the fenced substation (locked gate), two warehouses, the rail
	    siding with freight cars and the signal box, scattered pines across the east land and
	    the invisible boundary walls round it. Run AFTER Forest.Build: forest trees that stand
	    in the district are removed here.

	Blockout geometry like the rest of the world (docs/ASSETS.md). Every building is locked
	in Phase 8a; its door explains why. Layout/ResearchSite builds the Blackwood Research
	campus north of Route 9.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Constants = require(Shared.Constants)
local WorldLayout = require(Shared.Data.WorldLayout)
local Builder = script.Parent.Parent.Builder
local Primitives = require(Builder.Primitives)
local Interactive = require(Builder.Interactive)
local Nature = require(Builder.Nature)
local Props = require(Builder.Props)
local Structures = require(Builder.Structures)
local TerrainBuilder = require(Builder.TerrainBuilder)

local Box = Primitives.Box
local M = Enum.Material
local Tags = Constants.Tags

local Industrial = {}

local route = WorldLayout.Route9
local industrial = WorldLayout.Industrial
local east = WorldLayout.EastBounds
local research = WorldLayout.ResearchSite

local function rgb(r, g, b)
	return Color3.fromRGB(r, g, b)
end

local ASPHALT = rgb(50, 50, 54)
local YELLOW = rgb(196, 160, 60)
local WHITE = rgb(210, 208, 200)
local STEEL = rgb(118, 122, 126)
local RUST = rgb(132, 74, 44)
local CONCRETE = rgb(150, 148, 142)
local MARKING = { CanCollide = false, CastShadow = false, CanQuery = false }
local DECOR = { CanCollide = false, CastShadow = false }

local ROAD_TOP = 0.2 -- same as Layout/Streets, so Main Street runs straight into Route 9
local ROAD_EDGE = route.RoadHalfWidth + route.ShoulderWidth

type Rect = { MinX: number, MaxX: number, MinZ: number, MaxZ: number }

local function rectAround(center: Vector3, size: Vector2): Rect
	return {
		MinX = center.X - size.X / 2,
		MaxX = center.X + size.X / 2,
		MinZ = center.Z - size.Y / 2,
		MaxZ = center.Z + size.Y / 2,
	}
end

local fence = research.Fence
local rail = industrial.Rail

-- Built areas: no hills, no trees. The research rect includes the guards' patrol path,
-- 8 studs outside the fence.
local KEEP_CLEAR: { Rect } = {
	{ MinX = route.StartX, MaxX = route.EndX + 8, MinZ = -ROAD_EDGE - 4, MaxZ = ROAD_EDGE + 4 },
	industrial.Sawmill,
	industrial.Substation,
	rectAround(industrial.Warehouses[1].Center, industrial.Warehouses[1].Size + Vector2.new(8, 8)),
	rectAround(industrial.Warehouses[2].Center, industrial.Warehouses[2].Size + Vector2.new(8, 8)),
	{ MinX = rail.MinX - 4, MaxX = rail.MaxX + 6, MinZ = rail.TrackZ[1] - 8, MaxZ = rail.TrackZ[2] + 8 },
	rectAround(industrial.SignalBox, Vector2.new(26, 26)),
	{ MinX = 402, MaxX = 422, MinZ = ROAD_EDGE, MaxZ = rail.TrackZ[1] }, -- gravel lane to the yard
	{ MinX = fence.MinX - 16, MaxX = fence.MaxX + 16, MinZ = fence.MinZ - 16, MaxZ = fence.MaxZ + 4 },
	{ MinX = 700, MaxX = 746, MinZ = fence.MaxZ, MaxZ = -ROAD_EDGE }, -- gate checkpoint
}

-- True if (x, z) is within `margin` of a built area.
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

local function insideEast(x: number, z: number, margin: number): boolean
	return x > east.MinX + margin and x < east.MaxX - margin and z > east.MinZ + margin and z < east.MaxZ - margin
end

--[[ Terrain --------------------------------------------------------------------------- ]]

-- Edge hill just outside the east land; moves further out (smaller) until it keeps clear
-- of the built areas.
local function edgeHill(rng: Random, x: number, z: number, outward: Vector3, material: Enum.Material)
	local jx, jz = rng:NextNumber(-10, 10), rng:NextNumber(-10, 10)
	for attempt = 0, 2 do
		local radius = rng:NextNumber(48, 70) * (1 - attempt * 0.2)
		local sink = rng:NextNumber(0.5, 0.6)
		local center = Vector3.new(x + jx, 0, z + jz) + outward * (attempt * 22)
		local reach = radius * math.sqrt(1 - sink * sink)
		if not nearBuilt(center.X, center.Z, reach + 8) then
			TerrainBuilder.Mound(center, radius, sink, material)
			return
		end
	end
end

function Industrial.Terrain(rng: Random)
	-- no forest hill may reach into a built area
	for _, area in KEEP_CLEAR do
		TerrainBuilder.Flatten(area.MinX - 6, area.MaxX + 6, area.MinZ - 6, area.MaxZ + 6)
	end

	-- forest floor north of the road, patches of bare earth
	TerrainBuilder.Paint(east.MinX, east.MaxX + 80, east.MinZ - 80, -95, M.LeafyGrass)
	for _ = 1, 24 do
		local center = Vector3.new(rng:NextNumber(east.MinX, east.MaxX), 0, rng:NextNumber(east.MinZ, east.MaxZ))
		TerrainBuilder.PaintDisc(center, rng:NextNumber(6, 14), if rng:NextNumber() < 0.7 then M.Ground else M.Mud)
	end

	-- gravel shoulders (the asphalt is a part on top), yards, rail bed
	TerrainBuilder.Paint(route.StartX, route.EndX + 6, -ROAD_EDGE, ROAD_EDGE, M.Slate)
	local mill = industrial.Sawmill
	TerrainBuilder.Paint(mill.MinX, mill.MaxX, mill.MinZ, mill.MaxZ, M.Ground)
	for _ = 1, 8 do
		local center = Vector3.new(rng:NextNumber(mill.MinX + 8, mill.MaxX - 8), 0, rng:NextNumber(mill.MinZ + 8, mill.MaxZ - 8))
		TerrainBuilder.PaintDisc(center, rng:NextNumber(4, 9), M.Mud)
	end
	local sub = industrial.Substation
	TerrainBuilder.Paint(sub.MinX, sub.MaxX, sub.MinZ, sub.MaxZ, M.Slate)
	for _, warehouse in industrial.Warehouses do
		local area = rectAround(warehouse.Center, warehouse.Size + Vector2.new(10, 10))
		TerrainBuilder.Paint(area.MinX, area.MaxX, ROAD_EDGE, area.MaxZ, M.Concrete)
	end
	TerrainBuilder.Paint(402, 422, ROAD_EDGE, rail.TrackZ[1], M.Slate)
	TerrainBuilder.Paint(rail.MinX - 4, rail.MaxX + 6, rail.TrackZ[1] - 6, rail.TrackZ[2] + 6, M.Slate)
	local box = industrial.SignalBox
	TerrainBuilder.PaintDisc(box, 12, M.Slate)

	-- hills closing off the east land (north, east, south)
	for x = east.MinX + 20, east.MaxX + 60, 64 do
		edgeHill(rng, x, east.MinZ - 15, -Vector3.zAxis, if rng:NextNumber() < 0.3 then M.Rock else M.LeafyGrass)
		edgeHill(rng, x, east.MaxZ + 15, Vector3.zAxis, M.Grass)
	end
	for z = east.MinZ, east.MaxZ, 64 do
		edgeHill(rng, east.MaxX + 15, z, Vector3.xAxis, if z < -95 then M.LeafyGrass else M.Grass)
	end
end

--[[ Route 9 --------------------------------------------------------------------------- ]]

local function sign(parent: Instance, position: Vector3, facing: Vector3, text: string, size: Vector2, options)
	return Props.PostSign(parent, CFrame.lookAt(position, position + facing), text, size, options)
end

local function buildRoute9(parent: Instance)
	local model = Primitives.Model(parent, "Route9")
	local half = route.RoadHalfWidth
	local length = route.EndX - route.StartX
	local midX = (route.StartX + route.EndX) / 2
	Box(model, CFrame.new(midX, ROAD_TOP - 0.5, 0), Vector3.new(length, 1, half * 2), M.Asphalt, ASPHALT)

	-- dashed centre line, solid edge lines
	local x = route.StartX + 6
	while x + 10 < route.EndX - 6 do
		Box(model, CFrame.new(x + 5, ROAD_TOP + 0.02, 0), Vector3.new(10, 0.05, 0.35), M.SmoothPlastic, YELLOW, MARKING)
		x += 22
	end
	for _, z in { -(half - 0.8), half - 0.8 } do
		Box(model, CFrame.new(midX, ROAD_TOP + 0.02, z), Vector3.new(length - 4, 0.05, 0.3), M.SmoothPlastic,
			WHITE, MARKING)
	end

	-- utility poles along the south shoulder (the sawmill fence runs along the north one)
	local previous
	for poleX = route.StartX + 30, route.EndX - 20, 64 do
		local attachments = Props.UtilityPole(model, Vector3.new(poleX, 0, ROAD_EDGE + 3), Vector3.zAxis)
		if previous then
			for index, attachment in attachments do
				Props.Wire(previous[index], attachment, model)
			end
		end
		previous = attachments
	end

	-- street lights at the yard entrances and the research turn-off (LookVector = over the road)
	for _, data in { { 376, -1 }, { 412, 1 }, { 513, -1 }, { 704, -1 }, { 738, -1 } } do
		local side = data[2] -- -1: north shoulder, arm reaching south
		local position = Vector3.new(data[1], 0, side * (ROAD_EDGE + 1))
		Props.StreetLight(model, CFrame.lookAt(position, position - Vector3.new(0, 0, side)), {
			Flicker = data[1] == 513,
		})
	end

	-- signs (world text is English like the rest of the town's signage)
	local green = { Background = rgb(28, 84, 52), TextColor = rgb(236, 236, 228), Height = 5 }
	sign(model, Vector3.new(route.StartX + 26, 0, ROAD_EDGE + 2), -Vector3.xAxis,
		"ROUTE 9 EAST\nSAWMILL · RAIL YARD\nBLACKWOOD RESEARCH", Vector2.new(11, 5), green)
	sign(model, Vector3.new(route.StartX + 60, 0, -ROAD_EDGE - 2), -Vector3.xAxis, "SPEED\nLIMIT\n45",
		Vector2.new(3, 4), { Background = rgb(236, 236, 230), Height = 5 })
	local orange = { Background = rgb(196, 92, 36), TextColor = rgb(20, 20, 20), Height = 4.5 }
	sign(model, Vector3.new(620, 0, ROAD_EDGE + 2), -Vector3.xAxis, "BRIDGE OUT\nAHEAD", Vector2.new(5, 4), orange)
	sign(model, Vector3.new(route.EndX - 40, 0, -ROAD_EDGE - 2), -Vector3.xAxis, "ROAD CLOSED\nLOCAL TRAFFIC ONLY",
		Vector2.new(6, 3.5), orange)

	-- the end of the road: barricades, then jersey barriers before the washed-out bridge
	local endX = route.EndX
	for _, z in { -5, 5 } do
		local position = Vector3.new(endX, ROAD_TOP, z)
		Props.Barricade(model, CFrame.lookAt(position, position - Vector3.xAxis), "ROAD CLOSED\nBRIDGE OUT")
	end
	for z = -ROAD_EDGE, ROAD_EDGE - 1, 9.5 do
		Box(model, CFrame.new(endX + 5, ROAD_TOP + 1.3, z + 4.75), Vector3.new(1.8, 2.8, 9), M.Concrete, CONCRETE)
	end
	return model
end

--[[ Sawmill --------------------------------------------------------------------------- ]]

-- Pile of logs lying along the base's X axis.
local function logPile(parent: Instance, base: CFrame, length: number, rows: number, rng: Random)
	for row = 0, rows - 1 do
		local count = rows - row
		for index = 1, count do
			local z = (index - (count + 1) / 2) * 1.9
			local color = rgb(108 + rng:NextInteger(-10, 10), 82 + rng:NextInteger(-8, 8), 58)
			Primitives.Cylinder(parent, base * CFrame.new(rng:NextNumber(-0.6, 0.6), 0.95 + row * 1.62, z), length,
				1.9, M.Wood, color)
		end
	end
end

local function buildSawmill(parent: Instance, rng: Random)
	local mill = industrial.Sawmill
	local model = Primitives.Model(parent, "Sawmill")
	local frontZ = mill.MaxZ
	local gateWest, gateEast = 358, 394 -- open gateway; the yard's pickup drives out here

	-- chain-link along Route 9 and the east side
	Props.ChainLink(model, Vector3.new(mill.MinX, 0, frontZ), Vector3.new(gateWest, 0, frontZ), { Height = 7 })
	Props.ChainLink(model, Vector3.new(gateEast, 0, frontZ), Vector3.new(mill.MaxX, 0, frontZ), { Height = 7 })
	Props.ChainLink(model, Vector3.new(mill.MaxX, 0, frontZ), Vector3.new(mill.MaxX, 0, mill.MinZ), { Height = 7 })
	local entrance = Vector3.new(gateEast + 6, 0, frontZ + 3)
	Props.PostSign(model, CFrame.lookAt(entrance, entrance + Vector3.zAxis), "BLACKWOOD LUMBER CO.\nEST. 1921",
		Vector2.new(9, 3.4), { Background = rgb(64, 48, 34), TextColor = rgb(232, 214, 176), Height = 4,
			Font = Enum.Font.Garamond })

	local south = Vector3.zAxis
	local function facingSouth(x: number, z: number): CFrame
		local position = Vector3.new(x, 0, z)
		return CFrame.lookAt(position, position + south)
	end

	-- the mill hall (gable roof, big roll-up door)
	local hallFront = facingSouth(410, -78)
	local hall = Structures.Solid(model, hallFront, {
		Name = "SawmillHall",
		Width = 56,
		Depth = 40,
		Height = 20,
		Material = M.WoodPlanks,
		Color = rgb(104, 84, 64),
		TrimColor = rgb(70, 58, 46),
		Roof = "Gable",
		RoofRise = 9,
		RoofMaterial = M.CorrodedMetal,
		RoofColor = rgb(96, 70, 52),
		WindowsPerFloor = 2,
		SideWindows = true,
		LitChance = 0,
		Door = { X = 14, LockedMessage = "locked.sawmill", ObjectText = "obj.sawmill_hall" },
		Sign = { Text = "BLACKWOOD LUMBER CO.", Width = 28, Height = 3, Y = 17.2,
			Background = rgb(36, 58, 40), TextColor = rgb(232, 222, 190) },
	}, rng)
	Box(hall, hallFront * CFrame.new(-2, 6.6, -0.25), Vector3.new(16, 13, 0.3), M.CorrodedMetal, rgb(120, 96, 70),
		{ Name = "RollUpDoor" })

	-- office (locked; the hall and the office open in a later phase)
	Structures.Solid(model, facingSouth(352, -34), {
		Name = "SawmillOffice",
		Width = 16,
		Depth = 12,
		Height = 10,
		Material = M.WoodPlanks,
		Color = rgb(150, 138, 116),
		TrimColor = rgb(88, 74, 60),
		Roof = "Gable",
		RoofRise = 4,
		WindowsPerFloor = 2,
		LitChance = 0,
		Door = { X = 3, LockedMessage = "locked.sawmill_office", ObjectText = "obj.sawmill_office" },
	}, rng)
	Props.Dumpster(model, CFrame.lookAt(Vector3.new(342, 0, -24), Vector3.new(342, 0, -20)))

	-- the rusty wigwam burner (old sawmills burned their offcuts in these)
	local burner = Primitives.Model(model, "Burner")
	local burnerBase = Vector3.new(350, 0, -104)
	for ring = 0, 5 do
		Primitives.Post(burner, burnerBase + Vector3.new(0, ring * 4, 0), 4.2, 22 - ring * 3.2, M.CorrodedMetal,
			Color3.new(RUST.R * (1 - ring * 0.03), RUST.G, RUST.B))
	end
	Primitives.Ball(burner, burnerBase + Vector3.new(0, 24.5, 0), 6, M.Metal, rgb(70, 60, 54), { Transparency = 0.3 })
	Primitives.Post(burner, burnerBase + Vector3.new(0, 26, 0), 6, 1.6, M.CorrodedMetal, RUST)

	-- log piles and sawn lumber
	logPile(model, CFrame.new(424, 0, -46), 18, 4, rng)
	logPile(model, CFrame.new(426, 0, -60) * CFrame.Angles(0, 0.08, 0), 16, 3, rng)
	logPile(model, CFrame.new(350, 0, -72) * CFrame.Angles(0, math.pi / 2, 0), 14, 3, rng)
	for index, z in { -24, -36 } do
		Box(model, CFrame.new(446, 1.6 + index * 0.2, z), Vector3.new(5, 3.2 + index * 0.4, 9), M.WoodPlanks,
			rgb(170, 140, 100))
	end
	return model
end

--[[ Substation ------------------------------------------------------------------------ ]]

local function plate(parent: Instance, position: Vector3, facing: Vector3, text: string, size: Vector2,
	background: Color3, textColor: Color3)
	local part = Box(parent, CFrame.lookAt(position, position + facing), Vector3.new(size.X, size.Y, 0.08),
		M.SmoothPlastic, background, DECOR)
	Primitives.Sign(part, Enum.NormalId.Front, text, { Background = background, TextColor = textColor })
	return part
end

local function buildSubstation(parent: Instance, rng: Random)
	local sub = industrial.Substation
	local model = Primitives.Model(parent, "Substation")
	local options = { Height = 9 }
	local gateHalf = 4
	local sw, se = Vector3.new(sub.MinX, 0, sub.MaxZ), Vector3.new(sub.MaxX, 0, sub.MaxZ)
	local nw, ne = Vector3.new(sub.MinX, 0, sub.MinZ), Vector3.new(sub.MaxX, 0, sub.MinZ)
	Props.ChainLink(model, sw, Vector3.new(sub.GateX - gateHalf, 0, sub.MaxZ), options)
	Props.ChainLink(model, Vector3.new(sub.GateX + gateHalf, 0, sub.MaxZ), se, options)
	Props.ChainLink(model, se, ne, options)
	Props.ChainLink(model, ne, nw, options)
	Props.ChainLink(model, nw, sw, options)

	-- locked gate (explains itself)
	local gate = Box(model, CFrame.new(sub.GateX, 4.5, sub.MaxZ), Vector3.new(gateHalf * 2, 8.6, 0.25), M.Metal,
		STEEL, { Transparency = 0.45, Name = "Gate" })
	Interactive.LockedPanel(gate, "locked.substation", "obj.substation_gate")
	plate(model, Vector3.new(sub.GateX - 9, 5, sub.MaxZ + 0.2), Vector3.zAxis,
		"DANGER\nHIGH VOLTAGE\nKEEP OUT", Vector2.new(3.4, 2.4), rgb(236, 236, 230), rgb(170, 28, 24))

	-- transformers with insulators
	for index, x in { 492, 513, 534 } do
		local base = Vector3.new(x, 0, -66)
		Box(model, CFrame.new(base + Vector3.new(0, 0.4, 0)), Vector3.new(10, 0.8, 8), M.Concrete, CONCRETE)
		Box(model, CFrame.new(base + Vector3.new(0, 4.3, 0)), Vector3.new(7, 7, 5.4), M.Metal, rgb(88, 104, 92))
		for _, side in { -1, 1 } do
			Box(model, CFrame.new(base + Vector3.new(side * 3.9, 4, 0)), Vector3.new(0.8, 5.6, 5), M.Metal,
				rgb(78, 92, 82), { Name = "Radiator" })
		end
		for _, offset in { -2, 0, 2 } do
			Primitives.Post(model, base + Vector3.new(offset, 7.8, 0), 2.6 + (index % 2) * 0.4, 0.55,
				M.SmoothPlastic, rgb(214, 206, 190), { Name = "Insulator" })
		end
	end

	-- steel portal gantry the lines come in on
	for _, x in { sub.MinX + 8, sub.MaxX - 8 } do
		Primitives.Post(model, Vector3.new(x, 0, -86), 17, 0.9, M.Metal, STEEL)
	end
	Primitives.Span(model, Vector3.new(sub.MinX + 8, 16.6, -86), Vector3.new(sub.MaxX - 8, 16.6, -86), 0.8, M.Metal,
		STEEL)
	for _, x in { 492, 513, 534 } do
		Primitives.Span(model, Vector3.new(x, 16.2, -86), Vector3.new(x, 10.6, -66), 0.12, M.Metal, rgb(30, 30, 30),
			{ CanCollide = false, CastShadow = false, Name = "Line" })
	end

	-- control hut (no door on the outside: it is behind the fence)
	local hutPosition = Vector3.new(536, 0, -38)
	Structures.Solid(model, CFrame.lookAt(hutPosition, hutPosition + Vector3.zAxis), {
		Name = "ControlHut",
		Width = 10,
		Depth = 8,
		Height = 9,
		Material = M.Concrete,
		Color = rgb(170, 168, 160),
		TrimColor = rgb(90, 92, 94),
		WindowsPerFloor = 1,
		LitChance = 0.2,
	}, rng)
	return model
end

--[[ Warehouses ------------------------------------------------------------------------ ]]

local WAREHOUSES = {
	{ Sign = "BLACKWOOD FREIGHT", Color = rgb(122, 128, 126), Accent = rgb(44, 74, 110) },
	{ Sign = "NORTHFIELD SUPPLY DEPOT", Color = rgb(146, 116, 86), Accent = rgb(140, 40, 34) },
}

local function buildWarehouses(parent: Instance, rng: Random)
	local folder = Primitives.Folder(parent, "Warehouses")
	for index, data in industrial.Warehouses do
		local style = WAREHOUSES[index] or WAREHOUSES[1]
		local front = Vector3.new(data.Center.X, 0, data.Center.Z - data.Size.Y / 2)
		local cf = CFrame.lookAt(front, front - Vector3.zAxis) -- faces Route 9 (north)
		local model = Structures.Solid(folder, cf, {
			Name = "Warehouse",
			Width = data.Size.X,
			Depth = data.Size.Y,
			Height = 16,
			Material = M.Metal,
			Color = style.Color,
			TrimColor = rgb(60, 62, 64),
			WindowsPerFloor = 0,
			Parapet = 1.2,
			Door = { X = 20, LockedMessage = "locked.warehouse", ObjectText = "obj.warehouse" },
			Sign = { Text = style.Sign, Width = 24, Height = 3, Y = 13, Background = style.Accent,
				TextColor = rgb(236, 236, 230) },
		}, rng)
		-- loading dock: two roll-up doors behind a concrete platform
		Box(model, cf * CFrame.new(-8, 0.6, -2.2), Vector3.new(34, 1.4, 4.4), M.Concrete, CONCRETE)
		for _, x in { -16, 0 } do
			Box(model, cf * CFrame.new(x, 7, -0.22), Vector3.new(12, 11, 0.3), M.CorrodedMetal, rgb(150, 150, 146),
				{ Name = "RollUpDoor" })
		end
		-- lamp over the side door
		local lamp = Box(model, cf * CFrame.new(20, 9.4, -0.6), Vector3.new(1.4, 0.4, 1), M.SmoothPlastic,
			rgb(255, 214, 150), DECOR)
		Primitives.Tag(lamp, Tags.NightLamp)
		local light = Primitives.Light(lamp, "SpotLight", {
			Face = Enum.NormalId.Bottom,
			Brightness = 1.6,
			Range = 18,
			Angle = 100,
			Color = rgb(255, 204, 140),
			Shadows = false,
			Enabled = false,
		})
		Primitives.Tag(light, Tags.NightLight)
		-- yard clutter
		-- dumpster on the outer side (the gravel lane to the rail yard runs between the two)
		local outward = if index == 1 then -1 else 1
		local side = front + Vector3.new(outward * (data.Size.X / 2 + 3), 0, 6)
		Props.Dumpster(folder, CFrame.lookAt(side, side - Vector3.new(outward, 0, 0)))
		for crate = 0, 2 do
			local position = front + Vector3.new(-data.Size.X / 2 + 4 + crate * 2.8, 0, -6)
			Props.Crate(folder, CFrame.lookAt(position, position - Vector3.zAxis) * CFrame.Angles(0, rng:NextNumber(-0.2, 0.2), 0))
		end
	end
	return folder
end

--[[ Rail siding ----------------------------------------------------------------------- ]]

local TIE = rgb(70, 58, 48)
local RAIL_STEEL = rgb(92, 86, 80)

local function boxcar(parent: Instance, center: Vector3, length: number, color: Color3, label: string)
	local model = Primitives.Model(parent, "Boxcar")
	Box(model, CFrame.new(center + Vector3.new(0, 2.8, 0)), Vector3.new(length, 1, 8.4), M.Metal, rgb(40, 38, 36))
	Box(model, CFrame.new(center + Vector3.new(0, 8.3, 0)), Vector3.new(length, 10, 9), M.CorrodedMetal, color)
	for _, side in { -1, 1 } do
		Box(model, CFrame.new(center + Vector3.new(-length / 4, 7.8, side * 4.6)), Vector3.new(8, 8.6, 0.25), M.Metal,
			color:Lerp(Color3.new(0, 0, 0), 0.2), { Name = "SlidingDoor" })
		local platePosition = center + Vector3.new(length / 4 - 0.5, 9.4, side * 4.53)
		local labelPlate = Box(model, CFrame.lookAt(platePosition, platePosition + Vector3.new(0, 0, side)),
			Vector3.new(length / 2 - 3, 3.4, 0.05), M.SmoothPlastic, color, DECOR)
		Primitives.Sign(labelPlate, Enum.NormalId.Front, label, { Background = color, TextColor = rgb(226, 220, 204) })
	end
	for _, x in { -length / 2 + 5, length / 2 - 5 } do
		Box(model, CFrame.new(center + Vector3.new(x, 1.7, 0)), Vector3.new(6, 1.4, 6.6), M.Metal, rgb(34, 32, 30))
		for _, axle in { -1.6, 1.6 } do
			for _, side in { -2.35, 2.35 } do
				Primitives.Cylinder(model, CFrame.new(center + Vector3.new(x + axle, 1.6, side))
					* CFrame.Angles(0, math.pi / 2, 0), 0.4, 2.2, M.Metal, rgb(46, 42, 40))
			end
		end
	end
	return model
end

local function flatcar(parent: Instance, center: Vector3, length: number, rng: Random)
	local model = Primitives.Model(parent, "Flatcar")
	Box(model, CFrame.new(center + Vector3.new(0, 2.9, 0)), Vector3.new(length, 1.2, 8.4), M.Metal, rgb(58, 52, 46))
	for _, x in { -length / 2 + 5, length / 2 - 5 } do
		Box(model, CFrame.new(center + Vector3.new(x, 1.7, 0)), Vector3.new(6, 1.4, 6.6), M.Metal, rgb(34, 32, 30))
	end
	logPile(model, CFrame.new(center + Vector3.new(0, 3.5, 0)), length - 4, 3, rng)
	return model
end

local function buildRail(parent: Instance, rng: Random)
	local model = Primitives.Model(parent, "RailYard")
	local midX = (rail.MinX + rail.MaxX) / 2
	for _, z in rail.TrackZ do
		local x = rail.MinX + 2
		while x <= rail.MaxX - 2 do
			Box(model, CFrame.new(x, 0.15, z), Vector3.new(1.2, 0.5, 8), M.Wood, TIE)
			x += 4
		end
		for _, offset in { -2.35, 2.35 } do
			Box(model, CFrame.new(midX, 0.65, z + offset), Vector3.new(rail.MaxX - rail.MinX, 0.5, 0.35), M.Metal,
				RAIL_STEEL)
		end
		for _, endX in { rail.MinX + 1, rail.MaxX - 1 } do
			Box(model, CFrame.new(endX, 1.6, z), Vector3.new(1.4, 3.2, 7), M.Metal, rgb(150, 36, 30), { Name = "BufferStop" })
		end
	end

	local north, south = rail.TrackZ[1], rail.TrackZ[2]
	boxcar(model, Vector3.new(470, 0, south), 30, rgb(120, 52, 40), "BLACKWOOD & NORTHERN\nBN 40217")
	boxcar(model, Vector3.new(504, 0, south), 30, rgb(78, 74, 66), "BLACKWOOD & NORTHERN\nBN 40388")
	flatcar(model, Vector3.new(390, 0, north), 32, rng)

	-- signal box over the yard
	local box = industrial.SignalBox
	Structures.Solid(model, CFrame.lookAt(box, box + Vector3.zAxis), {
		Name = "SignalBox",
		Width = 12,
		Depth = 9,
		Height = 15,
		Floors = 2,
		Material = M.Brick,
		Color = rgb(120, 62, 48),
		TrimColor = rgb(220, 212, 196),
		Roof = "Gable",
		RoofRise = 4,
		WindowsPerFloor = 2,
		LitChance = 0,
		Door = { X = -3.5, Width = 3.6, LockedMessage = "locked.signal_box", ObjectText = "obj.signal_box" },
	}, rng)
	-- semaphore signals
	for _, data in { { 560, north - 5 }, { 360, south + 5 } } do
		local base = Vector3.new(data[1], 0, data[2])
		Primitives.Post(model, base, 14, 0.4, M.Metal, rgb(60, 60, 60))
		Box(model, CFrame.new(base + Vector3.new(0.9, 12.6, 0)) * CFrame.Angles(0, 0, -0.5), Vector3.new(3, 0.5, 0.15),
			M.SmoothPlastic, rgb(170, 34, 30))
	end
	return model
end

--[[ Trees, clearing, boundaries ----------------------------------------------------- ]]

-- Forest trees (Layout/Forest) standing in the district or on Route 9 go.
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
			if part and nearBuilt(part.Position.X, part.Position.Z, 6) then
				child:Destroy()
				removed += 1
			end
		end
	end
	return removed
end

-- Scattered pines over the east land, thicker towards its edges and north of the road.
local function buildEastTrees(parent: Instance, rng: Random): number
	local folder = Primitives.Folder(parent, "EastTrees")
	local cell = 24
	local count = 0
	for gx = east.MinX + 2, east.MaxX - 6, cell do
		for gz = east.MinZ + 4, east.MaxZ - 6, cell do
			local x = gx + rng:NextNumber(0, cell)
			local z = gz + rng:NextNumber(0, cell)
			local edge = math.min(z - east.MinZ, east.MaxZ - z, east.MaxX - x)
			local density = 0.25 + 0.5 * math.clamp(1 - edge / 80, 0, 1) + (if z < -110 then 0.25 else 0)
			local roll = rng:NextNumber()
			if insideEast(x, z, 3) and not nearBuilt(x, z, 7) then
				local ground = Vector3.new(x, TerrainBuilder.GroundHeight(x, z), z)
				if roll < density then
					if rng:NextNumber() < 0.85 then
						Nature.Pine(folder, ground, rng:NextNumber(28, 54), rng)
					else
						Nature.DeadTree(folder, ground, rng:NextNumber(18, 28), rng)
					end
					count += 1
				elseif roll > 0.9 then
					Nature.Bush(folder, ground, rng:NextNumber(3, 5), rng)
				end
			end
		end
	end
	return count
end

-- Invisible walls round the east land (Layout/Forest leaves the town's east wall open here).
local function buildBoundaries(parent: Instance)
	local folder = Primitives.Folder(parent, "EastBoundaries")
	local height, thickness = 400, 4
	local spanX = east.MaxX - east.MinX + thickness
	local midX = (east.MinX + east.MaxX + thickness) / 2
	local walls = {
		{ CFrame.new(midX, height / 2 - 20, east.MinZ - thickness / 2), Vector3.new(spanX, height, thickness) },
		{ CFrame.new(midX, height / 2 - 20, east.MaxZ + thickness / 2), Vector3.new(spanX, height, thickness) },
		{ CFrame.new(east.MaxX + thickness / 2, height / 2 - 20, (east.MinZ + east.MaxZ) / 2),
			Vector3.new(thickness, height, east.MaxZ - east.MinZ + thickness * 2) },
	}
	for _, wall in walls do
		local part = Box(folder, wall[1], wall[2], M.SmoothPlastic, rgb(0, 0, 0), {
			Transparency = 1,
			CastShadow = false,
			CanQuery = false,
			Name = "BoundaryWall",
		})
		part.Locked = true
	end
	return folder
end

--[[ Entry point ----------------------------------------------------------------------- ]]

-- Returns the district's folder and the number of trees planted in the east land.
function Industrial.Build(parent: Instance, rng: Random): (Folder, number)
	local folder = Primitives.Folder(parent, "Industrial")
	local removed = clearForest(parent)
	buildRoute9(folder)
	buildSawmill(folder, rng)
	buildSubstation(folder, rng)
	buildWarehouses(folder, rng)
	buildRail(folder, rng)
	local trees = buildEastTrees(folder, rng)
	buildBoundaries(parent)
	if removed > 0 then
		print(("[Industrial] removed %d forest trees and bushes from Route 9 and the district"):format(removed))
	end
	return folder, trees
end

return Industrial
