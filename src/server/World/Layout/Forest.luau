--[[
	Forest
	Everything north of town plus the natural framing of the map:
	  - Terrain(rng): forest floor, the old logging road, rolling mounds, rock outcrops and
	    the hills that close off the map edges. Run BEFORE trees: trees read the analytic
	    ground height that the mounds record (TerrainBuilder.GroundHeight).
	  - Build(parent, rng): the logging road entrance, a dense conifer forest, scattered
	    trees around town, Ranger Station 4 (fire lookout tower + ranger cabin, the end of
	    the Chapter 1 slice) and the invisible boundary walls.

	World axes: +X = east, -Z = north. The logging road leaves Main Street at X = 230 and
	winds north to the lookout clearing.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Constants = require(Shared.Constants)
local WorldLayout = require(Shared.Data.WorldLayout)
local Builder = script.Parent.Parent.Builder
local Primitives = require(Builder.Primitives)
local Props = require(Builder.Props)
local Structures = require(Builder.Structures)
local Interactive = require(Builder.Interactive)
local Nature = require(Builder.Nature)
local TerrainBuilder = require(Builder.TerrainBuilder)

local Box = Primitives.Box
local M = Enum.Material

local Forest = {}

local function rgb(r, g, b)
	return Color3.fromRGB(r, g, b)
end

local bounds = WorldLayout.Bounds
local road = WorldLayout.LoggingRoad
local lookout = WorldLayout.RangerLookout
local site = WorldLayout.NorthfieldSite -- built by Layout/NorthfieldSite; kept free here
local east = WorldLayout.EastBounds -- Route 9 land (Layout/Industrial), open to the east
local ROAD_HALF = road.Width / 2
local TRAIL_HALF = site.TrailWidth / 2

-- Forest band (trees). South of FOREST_EDGE the land opens up towards town.
local FOREST_MIN_Z = bounds.MinZ + 15
local FOREST_EDGE = -95
local FOREST_FULL = -140 -- full density north of this line

-- Winding centre line of the old logging road (Main Street -> lookout clearing).
local ROAD_POINTS = {
	Vector3.new(road.X, 0, road.StartZ + 2),
	Vector3.new(road.X, 0, -40),
	Vector3.new(road.X - 4, 0, -150),
	Vector3.new(road.X + 8, 0, -260),
	Vector3.new(road.X - 6, 0, -380),
	Vector3.new(road.X + 4, 0, -480),
	Vector3.new(road.X, 0, road.EndZ),
	Vector3.new(road.X, 0, lookout.Center.Z + 22),
}

-- Areas that must stay free of hills and scattered trees (town, Maple Street + yards).
local EXCLUSIONS = {
	{ MinX = -320, MaxX = 320, MinZ = -92, MaxZ = 118 },
	{ MinX = -145, MaxX = 70, MinZ = 18, MaxZ = 412 },
}

--[[ Geometry helpers ------------------------------------------------------------------ ]]

local function segmentDistance(px: number, pz: number, a: Vector3, b: Vector3): number
	local abx, abz = b.X - a.X, b.Z - a.Z
	local length2 = abx * abx + abz * abz
	local t = 0
	if length2 > 0 then
		t = math.clamp(((px - a.X) * abx + (pz - a.Z) * abz) / length2, 0, 1)
	end
	local dx, dz = px - (a.X + abx * t), pz - (a.Z + abz * t)
	return math.sqrt(dx * dx + dz * dz)
end

-- Horizontal distance from (x, z) to the logging road centre line.
function Forest.DistanceToRoad(x: number, z: number): number
	local best = math.huge
	for index = 1, #ROAD_POINTS - 1 do
		local d = segmentDistance(x, z, ROAD_POINTS[index], ROAD_POINTS[index + 1])
		if d < best then
			best = d
		end
	end
	return best
end

local function distanceToClearing(x: number, z: number): number
	local dx, dz = x - lookout.Center.X, z - lookout.Center.Z
	return math.sqrt(dx * dx + dz * dz)
end

local function distanceToSite(x: number, z: number): number
	local dx, dz = x - site.Center.X, z - site.Center.Z
	return math.sqrt(dx * dx + dz * dz)
end

-- Horizontal distance from (x, z) to the survey trail (lookout clearing -> Northfield gate).
local function distanceToTrail(x: number, z: number): number
	local best = math.huge
	for index = 1, #site.Trail - 1 do
		best = math.min(best, segmentDistance(x, z, site.Trail[index], site.Trail[index + 1]))
	end
	return best
end

-- True if a circle of `radius` around (x, z) touches any exclusion rectangle.
local function touchesExclusion(x: number, z: number, radius: number): boolean
	for _, rect in EXCLUSIONS do
		local cx = math.clamp(x, rect.MinX, rect.MaxX)
		local cz = math.clamp(z, rect.MinZ, rect.MaxZ)
		local dx, dz = x - cx, z - cz
		if dx * dx + dz * dz < radius * radius then
			return true
		end
	end
	return false
end

local function insideBounds(x: number, z: number, margin: number): boolean
	return x > bounds.MinX + margin and x < bounds.MaxX - margin and z > bounds.MinZ + margin
		and z < bounds.MaxZ - margin
end

-- Footprint radius at ground level of a mound sphere (radius r, centre r*sink below 0).
local function footprint(radius: number, sink: number): number
	return radius * math.sqrt(1 - sink * sink)
end

local function groundAt(x: number, z: number): Vector3
	return Vector3.new(x, TerrainBuilder.GroundHeight(x, z), z)
end

--[[ Terrain --------------------------------------------------------------------------- ]]

local function moundAllowed(x: number, z: number, radius: number, sink: number): boolean
	local reach = footprint(radius, sink)
	if Forest.DistanceToRoad(x, z) < reach + ROAD_HALF + 6 then
		return false
	end
	if distanceToClearing(x, z) < lookout.ClearingRadius + reach + 4 then
		return false
	end
	if distanceToSite(x, z) < site.Radius + reach + 4 or distanceToTrail(x, z) < reach + TRAIL_HALF + 4 then
		return false
	end
	if touchesExclusion(x, z, reach + 6) then
		return false
	end
	return true
end

-- Forest locations (Phase 8b: Cedar Lake, its road and trailhead, the hidden camp).
local KEEP_CLEAR = WorldLayout.ForestKeepClear()

local function touchesLocation(x: number, z: number, radius: number): boolean
	for _, shape in KEEP_CLEAR do
		if WorldLayout.DistanceToShape(shape, x, z) < radius then
			return true
		end
	end
	return false
end

local function mound(x: number, z: number, radius: number, sink: number, material: Enum.Material): boolean
	if not moundAllowed(x, z, radius, sink) then
		return false
	end
	if touchesLocation(x, z, footprint(radius, sink) + 4) then
		-- counted as placed but not built: every later random number stays the same, so
		-- the rest of the forest keeps its shape (the locations came after it, Phase 8b)
		return true
	end
	TerrainBuilder.Mound(Vector3.new(x, 0, z), radius, sink, material)
	return true
end

function Forest.Terrain(rng: Random)
	-- forest floor
	TerrainBuilder.Paint(bounds.MinX - 60, bounds.MaxX + 60, bounds.MinZ - 60, FOREST_EDGE - 5, M.LeafyGrass)
	for _ = 1, 60 do
		local center = Vector3.new(rng:NextNumber(bounds.MinX, bounds.MaxX), 0, rng:NextNumber(FOREST_MIN_Z, FOREST_EDGE - 20))
		TerrainBuilder.PaintDisc(center, rng:NextNumber(6, 16), if rng:NextNumber() < 0.7 then M.Ground else M.Mud)
	end

	-- lookout clearing: trampled grass, bare earth around the buildings
	TerrainBuilder.PaintDisc(lookout.Center, lookout.ClearingRadius, M.Grass)
	TerrainBuilder.PaintDisc(lookout.Center + Vector3.new(-8, 0, 4), 24, M.Ground)

	-- logging road: dirt with muddy tyre ruts
	for index = 1, #ROAD_POINTS - 1 do
		local a, b = ROAD_POINTS[index], ROAD_POINTS[index + 1]
		TerrainBuilder.PaintStrip(a, b, road.Width, M.Ground)
		local side = (b - a).Unit:Cross(Vector3.yAxis)
		for _, offset in { -3, 3 } do
			TerrainBuilder.PaintStrip(a + side * offset, b + side * offset, 1.8, M.Mud)
		end
	end
	for _, point in ROAD_POINTS do
		TerrainBuilder.PaintDisc(point, ROAD_HALF, M.Ground)
	end

	-- rolling forest mounds and a few rock outcrops
	local placed = 0
	for _ = 1, 140 do
		if placed >= 70 then
			break
		end
		local x = rng:NextNumber(bounds.MinX + 20, bounds.MaxX - 20)
		local z = rng:NextNumber(FOREST_MIN_Z, FOREST_FULL)
		if mound(x, z, rng:NextNumber(18, 44), rng:NextNumber(0.74, 0.9), M.LeafyGrass) then
			placed += 1
		end
	end
	for _ = 1, 30 do
		local x = rng:NextNumber(bounds.MinX + 20, bounds.MaxX - 20)
		local z = rng:NextNumber(FOREST_MIN_Z, FOREST_FULL)
		mound(x, z, rng:NextNumber(7, 13), rng:NextNumber(0.5, 0.7), M.Rock)
	end

	-- hills that close off the map edges (centres just outside the playable bounds)
	-- `outward` points away from the playable area; where a big hill would spill into town
	-- or the yards, a smaller one further out is tried instead.
	-- `skip`: the hill is not built (the east side opens to Route 9, Phase 8a), but it draws
	-- the same random numbers, so every other hill and tree stays where it was.
	local function edgeHill(x: number, z: number, outward: Vector3, material: Enum.Material, skip: boolean?)
		local jx, jz = rng:NextNumber(-12, 12), rng:NextNumber(-10, 10)
		local radius, sink = rng:NextNumber(60, 92), rng:NextNumber(0.42, 0.6)
		local placed = if skip then moundAllowed(x + jx, z + jz, radius, sink)
			else mound(x + jx, z + jz, radius, sink, material)
		if not placed then
			local far = Vector3.new(x + jx, 0, z + jz) + outward * 22
			local farRadius = rng:NextNumber(40, 55)
			if not skip then
				mound(far.X, far.Z, farRadius, 0.5, material)
			end
		end
	end
	for x = bounds.MinX - 40, bounds.MaxX + 40, 68 do
		edgeHill(x, bounds.MinZ - 15, -Vector3.zAxis, if rng:NextNumber() < 0.35 then M.Rock else M.LeafyGrass)
		edgeHill(x, bounds.MaxZ + 15, Vector3.zAxis, M.Grass)
	end
	for z = bounds.MinZ, bounds.MaxZ, 68 do
		local north = z < FOREST_EDGE
		edgeHill(bounds.MinX - 15, z, -Vector3.xAxis, if north then M.LeafyGrass else M.Grass)
		local opening = z >= east.MinZ and z <= east.MaxZ -- Layout/Industrial closes the east land
		edgeHill(bounds.MaxX + 15, z, Vector3.xAxis, if north then M.LeafyGrass else M.Grass, opening)
	end
end

--[[ Logging road dressing ------------------------------------------------------------- ]]

local function buildRoadEntrance(parent: Instance)
	local model = Primitives.Model(parent, "LoggingRoadEntrance")
	local yellow = rgb(196, 160, 44)

	-- sign beside the road, readable when walking north
	local signBase = Vector3.new(road.X + ROAD_HALF + 6, 0, -38)
	Props.PostSign(model, CFrame.lookAt(signBase, signBase + Vector3.new(0, 0, 1)),
		"OLD LOGGING RD\nNO VEHICLES BEYOND THIS POINT", Vector2.new(9, 3.6), {
			Background = rgb(92, 70, 46), TextColor = rgb(232, 220, 190), Font = Enum.Font.SourceSansBold, Height = 3.5,
		})

	-- pipe gate, left swung open against the east verge
	local gateZ = -62
	for _, side in { -1, 1 } do
		Primitives.Post(model, Vector3.new(road.X + side * (ROAD_HALF + 1), -1, gateZ), 5, 0.8, M.Metal, yellow)
	end
	local hinge = Vector3.new(road.X + ROAD_HALF + 1, 3.4, gateZ)
	local openDirection = Vector3.new(0.25, 0, 1).Unit
	Primitives.Span(model, hinge, hinge + openDirection * (road.Width + 1), 0.45, M.Metal, yellow)
	Primitives.Span(model, hinge - Vector3.new(0, 1.4, 0), hinge - Vector3.new(0, 1.4, 0) + openDirection * (road.Width + 1),
		0.3, M.Metal, yellow)

	-- foreshadowing: a newer corporate sign deeper in the woods
	local surveyBase = Vector3.new(road.X - ROAD_HALF - 4, 0, -372)
	Props.PostSign(model, CFrame.lookAt(surveyBase, surveyBase + Vector3.new(0.4, 0, 1)),
		"NORTHFIELD ENERGY\nSURVEY AREA - NO TRESPASSING", Vector2.new(8, 3.2), {
			Background = rgb(214, 218, 222), TextColor = rgb(26, 50, 92), Font = Enum.Font.GothamBold, Height = 3,
		})
end

--[[ Trees ----------------------------------------------------------------------------- ]]

local function tree(parent: Instance, x: number, z: number, rng: Random, pineChance: number)
	local ground = groundAt(x, z)
	if rng:NextNumber() < pineChance then
		Nature.Pine(parent, ground, rng:NextNumber(30, 58), rng)
	else
		Nature.DeadTree(parent, ground, rng:NextNumber(18, 30), rng)
	end
end

-- Jittered grid of trees and undergrowth north of town.
local function buildForest(parent: Instance, rng: Random)
	local folder = Primitives.Folder(parent, "Trees")
	local undergrowth = Primitives.Folder(parent, "Undergrowth")
	local cell = 18
	local trees = 0
	for gx = bounds.MinX + 4, bounds.MaxX - 4, cell do
		for gz = FOREST_MIN_Z, FOREST_EDGE, cell do
			local x = gx + rng:NextNumber(0, cell)
			local z = gz + rng:NextNumber(0, cell)
			local density = 0.9
			if z > FOREST_FULL then
				density *= math.clamp((FOREST_EDGE - z) / (FOREST_EDGE - FOREST_FULL), 0, 1)
			end
			local roadDistance = Forest.DistanceToRoad(x, z)
			local clearingDistance = distanceToClearing(x, z)
			local siteDistance = distanceToSite(x, z)
			local trailDistance = distanceToTrail(x, z)
			if roadDistance < ROAD_HALF + 4 or clearingDistance < lookout.ClearingRadius + 4
				or siteDistance < site.Radius + 4 or trailDistance < TRAIL_HALF + 3 then
				density = 0
			elseif roadDistance < ROAD_HALF + 14 or clearingDistance < lookout.ClearingRadius + 14
				or siteDistance < site.Radius + 12 or trailDistance < TRAIL_HALF + 8 then
				density *= 0.5
			end
			if not insideBounds(x, z, 2) then
				density = 0
			end
			if rng:NextNumber() < density then
				tree(folder, x, z, rng, 0.88)
				trees += 1
			end

			-- undergrowth at an independent spot in the same cell
			local ux = gx + rng:NextNumber(0, cell)
			local uz = gz + rng:NextNumber(0, cell)
			local clear = Forest.DistanceToRoad(ux, uz) > ROAD_HALF + 2
				and distanceToClearing(ux, uz) > lookout.ClearingRadius - 6
				and distanceToSite(ux, uz) > site.Radius and distanceToTrail(ux, uz) > TRAIL_HALF + 1
				and uz < FOREST_EDGE and insideBounds(ux, uz, 2)
			if clear then
				local roll = rng:NextNumber()
				local ground = groundAt(ux, uz)
				if roll < 0.38 then
					Nature.Bush(undergrowth, ground, rng:NextNumber(3, 6), rng)
				elseif roll < 0.48 then
					Nature.Rock(undergrowth, ground, rng:NextNumber(2, 5), rng)
				elseif roll < 0.53 and Forest.DistanceToRoad(ux, uz) > ROAD_HALF + 10 then
					Nature.FallenLog(undergrowth, ground, rng:NextNumber(10, 18), rng)
				elseif roll < 0.58 then
					Nature.Stump(undergrowth, ground, rng)
				end
			end
		end
	end
	return trees
end

-- Sparse trees around town; thicker towards the map edges.
local function buildOutskirts(parent: Instance, rng: Random)
	local folder = Primitives.Folder(parent, "OutskirtTrees")
	local cell = 26
	local count = 0
	for gx = bounds.MinX + 4, bounds.MaxX - 4, cell do
		for gz = FOREST_EDGE, bounds.MaxZ - 4, cell do
			local x = gx + rng:NextNumber(0, cell)
			local z = gz + rng:NextNumber(0, cell)
			if insideBounds(x, z, 3) and not touchesExclusion(x, z, 6) and Forest.DistanceToRoad(x, z) > ROAD_HALF + 5 then
				local edgeDistance = math.min(x - bounds.MinX, bounds.MaxX - x, bounds.MaxZ - z)
				local density = 0.22 + 0.55 * math.clamp(1 - edgeDistance / 70, 0, 1)
				if rng:NextNumber() < density then
					tree(folder, x, z, rng, 0.85)
					count += 1
				elseif rng:NextNumber() < 0.25 then
					Nature.Bush(folder, groundAt(x, z), rng:NextNumber(3, 5), rng)
				end
			end
		end
	end
	return count
end

--[[ Ranger Station 4 ------------------------------------------------------------------ ]]

-- Fire lookout tower: four tapered legs, cross bracing, platform, ladder, locked cab and
-- a slow red beacon that helps players find the clearing through the fog.
local function buildLookoutTower(parent: Instance, base: Vector3, rng: Random)
	local model = Primitives.Model(parent, "LookoutTower")
	local wood = rgb(92, 76, 60)
	local platformTop = 34.5
	local legBottom, legTop = 8.5, 6.5

	for _, sx in { -1, 1 } do
		for _, sz in { -1, 1 } do
			Primitives.Span(model, base + Vector3.new(sx * legBottom, -1, sz * legBottom),
				base + Vector3.new(sx * legTop, platformTop - 1, sz * legTop), 1.2, M.Wood, wood)
		end
	end
	-- X-bracing on every face, two storeys; a horizontal ring between them
	local function legPoint(sx: number, sz: number, y: number): Vector3
		local t = y / (platformTop - 1)
		local spread = legBottom + (legTop - legBottom) * t
		return base + Vector3.new(sx * spread, y, sz * spread)
	end
	local faces = { { 1, 1, 1, -1 }, { 1, -1, -1, -1 }, { -1, -1, -1, 1 }, { -1, 1, 1, 1 } }
	for _, face in faces do
		for _, span in { { 1, 16.5 }, { 16.5, 32 } } do
			local y0, y1 = span[1], span[2]
			Primitives.Span(model, legPoint(face[1], face[2], y0), legPoint(face[3], face[4], y1), 0.45, M.Wood, wood,
				{ CanCollide = false })
			Primitives.Span(model, legPoint(face[3], face[4], y0), legPoint(face[1], face[2], y1), 0.45, M.Wood, wood,
				{ CanCollide = false })
		end
		Primitives.Span(model, legPoint(face[1], face[2], 16.5), legPoint(face[3], face[4], 16.5), 0.6, M.Wood, wood)
	end

	-- platform (2 studs thick so the cab's core never pokes out below it)
	Box(model, CFrame.new(base + Vector3.new(0, platformTop - 1, 0)), Vector3.new(18, 2, 18), M.WoodPlanks,
		rgb(110, 92, 72))

	-- railing with a gap on the south side where the ladder arrives
	local railHeight = 3.4
	local function rail(from: Vector3, to: Vector3)
		Primitives.Span(model, base + from + Vector3.new(0, platformTop + railHeight, 0),
			base + to + Vector3.new(0, platformTop + railHeight, 0), 0.35, M.Wood, wood)
		Primitives.Span(model, base + from + Vector3.new(0, platformTop + railHeight / 2, 0),
			base + to + Vector3.new(0, platformTop + railHeight / 2, 0), 0.25, M.Wood, wood, { CanCollide = false })
		-- thin invisible guard: nobody slips between the rails or jumps over them
		local mid = base + (from + to) / 2 + Vector3.new(0, platformTop + 3, 0)
		local guard = Box(model, CFrame.lookAt(mid, mid + (to - from)), Vector3.new(0.4, 6, (to - from).Magnitude),
			M.SmoothPlastic, wood, { Transparency = 1, CastShadow = false, CanQuery = false })
		guard.Name = "RailGuard"
	end
	local e = 8.8
	rail(Vector3.new(-e, 0, -e), Vector3.new(e, 0, -e))
	rail(Vector3.new(-e, 0, -e), Vector3.new(-e, 0, e))
	rail(Vector3.new(e, 0, -e), Vector3.new(e, 0, e))
	rail(Vector3.new(-e, 0, e), Vector3.new(-2.2, 0, e))
	rail(Vector3.new(2.2, 0, e), Vector3.new(e, 0, e))
	for _, x in { -e, -2.2, 2.2, e } do
		for _, z in { -e, e } do
			Box(model, CFrame.new(base + Vector3.new(x, platformTop + railHeight / 2, z)),
				Vector3.new(0.4, railHeight, 0.4), M.Wood, wood)
		end
	end

	-- ladder (TrussPart sizes snap to 2-stud steps; 36 tall reaches past the deck)
	local ladder = Instance.new("TrussPart")
	ladder.Name = "Ladder"
	ladder.Anchored = true
	ladder.Size = Vector3.new(2, 36, 2)
	ladder.CFrame = CFrame.new(base + Vector3.new(0, 18, e + 1.2))
	ladder.Material = M.Metal
	ladder.Color = rgb(70, 66, 60)
	ladder.Parent = model

	-- lookout cab on the platform, door facing the ladder. Padlocked by Northfield; the
	-- Chapter 1 signal event breaks the lock and switches the radio inside on (Story/Chapter1).
	local cabFront = base + Vector3.new(0, platformTop, 5)
	local cabCFrame = CFrame.lookAt(cabFront, cabFront + Vector3.new(0, 0, 1))
	local cabFloor, cabHeight, cabRoofRise = 0.2, 7.6, 3.5
	local cab = Structures.Enterable(model, cabCFrame, {
		Name = "LookoutCab",
		Width = 10,
		Depth = 10,
		Height = cabHeight,
		FloorTop = cabFloor,
		Thickness = 0.6,
		WallMaterial = M.WoodPlanks,
		WallColor = rgb(118, 98, 78),
		TrimColor = rgb(200, 192, 176),
		FoundationColor = rgb(110, 92, 72),
		FloorMaterial = M.WoodPlanks,
		FloorColor = rgb(96, 78, 60),
		CeilingColor = rgb(120, 102, 84),
		Roof = "Gable",
		RoofRise = cabRoofRise,
		RoofColor = rgb(60, 56, 54),
		GlassTransparency = 0.5,
		Openings = {
			Front = { { X = 0, Y = 0, Width = 3.5, Height = 6.8, Kind = "Door" } },
			Back = { { X = 0, Y = 2.8, Width = 5, Height = 3.2, Kind = "Window" } },
			Left = { { X = 0, Y = 2.8, Width = 4, Height = 3.2, Kind = "Window" } },
			Right = { { X = 0, Y = 2.8, Width = 4, Height = 3.2, Kind = "Window" } },
		},
	}, rng)
	local cabDoor = Interactive.Door(cab.Model, cab.DoorFrames.Front[1], 3.5, 6.8, {
		Locked = true,
		LockedMessage = "locked.lookout_cab",
		ObjectText = "obj.lookout_cab",
		Color = rgb(96, 80, 64),
	})
	Interactive.StoryProp(cabDoor, "LookoutCabDoor")

	-- the new padlock (outside, next to the knob; welded so it can drop when it breaks)
	local lockCFrame = cab.DoorFrames.Front[1] * CFrame.new(3.5 / 2 - 0.6, 0.3, -0.27)
	local padlock = Box(cab.Model, lockCFrame, Vector3.new(0.45, 0.55, 0.2), M.Metal, rgb(196, 198, 202),
		{ CanCollide = false, CastShadow = false, Name = "Padlock" })
	padlock.Reflectance = 0.25
	Interactive.StoryProp(padlock, "LookoutPadlock")

	-- inside: desk with the radio (off until the signal event), stool
	local function cabPlace(x: number, z: number, yaw: number?): CFrame
		return cabCFrame * CFrame.new(x, cabFloor, z) * CFrame.Angles(0, yaw or 0, 0)
	end
	Props.Table(cab.Model, cabPlace(2, 7.6), Vector3.new(4, 2.6, 2.2), rgb(90, 70, 52))
	local radioDial = Props.Radio(cab.Model, cabPlace(2.4, 7.8) * CFrame.new(0, 2.6, 0))
	radioDial.Material = M.SmoothPlastic
	radioDial.Color = rgb(30, 32, 30)
	local radioLight = radioDial:FindFirstChildOfClass("PointLight")
	if radioLight then
		radioLight.Enabled = false
	end
	Interactive.StoryProp(radioDial, "LookoutRadio")
	Props.Chair(cab.Model, cabPlace(2, 5.2, math.pi))

	-- slow red beacon on a short mast above the roof ridge
	local ridge = platformTop + cabFloor + cabHeight + 0.5 + cabRoofRise
	Primitives.Post(model, base + Vector3.new(0, ridge - 0.4, 0), 1.6, 0.25, M.Metal, rgb(60, 60, 60))
	local beacon = Primitives.Ball(model, base + Vector3.new(0, ridge + 1.5, 0), 0.9, M.Neon,
		rgb(255, 40, 30), { CanCollide = false, CastShadow = false, Name = "Beacon" })
	beacon:SetAttribute(Constants.Attributes.BlinkPeriod, 2.6)
	Primitives.Tag(beacon, Constants.Tags.BlinkLight)
	local beaconLight = Primitives.Light(beacon, "PointLight", {
		Brightness = 2,
		Range = 26,
		Color = rgb(255, 50, 40),
		Shadows = false,
	})
	beaconLight:SetAttribute(Constants.Attributes.BlinkPeriod, 2.6)
	Primitives.Tag(beaconLight, Constants.Tags.BlinkLight)
	return model
end

-- Ranger cabin: enterable, with the ranger's log and a flickering lantern.
local function buildRangerCabin(parent: Instance, front: Vector3, rng: Random)
	local cf = CFrame.lookAt(front, front + Vector3.new(0, 0, 1))
	local building = Structures.Enterable(parent, cf, {
		Name = "RangerCabin",
		Width = 20,
		Depth = 16,
		Height = 9,
		FloorTop = 1.2,
		WallMaterial = M.WoodPlanks,
		WallColor = rgb(104, 80, 60),
		TrimColor = rgb(176, 160, 132),
		FoundationColor = rgb(96, 92, 86),
		FloorMaterial = M.WoodPlanks,
		FloorColor = rgb(98, 76, 56),
		CeilingColor = rgb(130, 108, 86),
		Roof = "Gable",
		RoofRise = 5,
		RoofColor = rgb(52, 58, 50),
		GlassTransparency = 0.45,
		Openings = {
			Front = {
				{ X = -4, Y = 0, Width = 4, Height = 7.5, Kind = "Door" },
				{ X = 5, Y = 3, Width = 4, Height = 3.5, Kind = "Window" },
			},
			Back = { { X = 0, Y = 3.5, Width = 4, Height = 3, Kind = "Window" } },
			Left = { { X = 0, Y = 3.5, Width = 4, Height = 3.5, Kind = "Window" } },
			Right = { { X = 0, Y = 3.5, Width = 4, Height = 3.5, Kind = "Window" } },
		},
	}, rng)
	local model = building.Model
	local floor = building.FloorTop

	Interactive.Door(model, building.DoorFrames.Front[1], 4, 7.5, {
		Locked = false, Color = rgb(72, 56, 42), ObjectText = "obj.ranger_cabin",
	})
	-- front step
	Box(model, cf * CFrame.new(-4, floor / 2 - 0.3, -1.5), Vector3.new(5, floor - 0.2, 3), M.Concrete, rgb(120, 116, 110))

	local function place(x: number, z: number, yaw: number?): CFrame
		return cf * CFrame.new(x, floor, z) * CFrame.Angles(0, yaw or 0, 0)
	end

	-- work table with the ranger's log, radio and chair
	Props.Table(model, place(-3.5, 11), Vector3.new(4.4, 2.6, 3), rgb(96, 72, 52))
	local log = Props.Paper(model, place(-2.2, 11) * CFrame.new(0, 2.6, 0), rgb(214, 204, 170))
	log.Name = "RangerLog"
	Interactive.Readable(log, "ranger_log", "prompt.read_log")
	Props.Radio(model, place(-4.4, 11.6) * CFrame.new(0, 2.6, 0))
	Props.Chair(model, place(-3.5, 8.4, math.pi))

	-- cot, nightstand with spare batteries, supply shelf
	Props.Bed(model, place(6, 10.5), rgb(70, 82, 62))
	Props.Table(model, place(1.8, 13.4), Vector3.new(2, 2.4, 2), rgb(90, 66, 48))
	local batteries = Props.BatteryPack(model, place(1.8, 13.4) * CFrame.new(0, 2.4, 0))
	Interactive.Pickup(batteries, "battery", 2, "obj.batteries")
	-- Phase 6: a first aid kit in the back corner, a crowbar by the front window
	Interactive.Pickup(Props.FirstAidKit(model, place(-8.4, 13.8)), "first_aid_kit", 1, "item.first_aid_kit")
	Interactive.Pickup(Props.Crowbar(model, place(7.5, 3)), "crowbar", 1, "item.crowbar")
	Props.Shelf(model, place(-8.6, 6.5, -math.pi / 2), 6, rng)

	-- hanging lantern (flickers)
	Props.CeilingLight(model, cf:PointToWorldSpace(Vector3.new(0, building.WallTop - 0.6, 8)), {
		Brightness = 0.9,
		Range = 18,
		Color = rgb(255, 190, 120),
		BulbColor = rgb(255, 200, 140),
		Flicker = true,
	})
	return model
end

local function buildRangerStation(parent: Instance, rng: Random)
	local model = Primitives.Model(parent, "RangerStation4")
	local center = lookout.Center

	local towerBase = center + Vector3.new(18, 0, -14)
	buildLookoutTower(model, towerBase, rng)
	buildRangerCabin(model, center + Vector3.new(-20, 0, 10), rng)

	-- Ethan's phone, dropped in the grass by the foot of the ladder (Chapter 1 story item).
	-- The faint screen glow and notification LED help players spot it with a flashlight.
	local phoneSpot = groundAt(towerBase.X + 3.5, towerBase.Z + 12.5)
	local phoneCFrame = CFrame.new(phoneSpot + Vector3.new(0, 0.06, 0)) * CFrame.Angles(0, math.rad(35), 0)
	local phone = Box(model, phoneCFrame, Vector3.new(0.42, 0.1, 0.86), M.SmoothPlastic, rgb(18, 18, 20),
		{ CanCollide = false, CastShadow = false, Name = "EthanPhone" })
	local screen = Box(phone, phoneCFrame * CFrame.new(0, 0.055, 0), Vector3.new(0.36, 0.02, 0.74), M.Neon,
		rgb(22, 34, 64), { CanCollide = false, CastShadow = false, Name = "Screen" })
	Primitives.Light(screen, "PointLight", { Brightness = 0.6, Range = 5, Color = rgb(120, 150, 255), Shadows = false })
	local led = Primitives.Ball(phone, (phoneCFrame * CFrame.new(0.12, 0.07, -0.38)).Position, 0.08, M.Neon,
		rgb(120, 255, 160), { CanCollide = false, CastShadow = false, Name = "LED" })
	led:SetAttribute(Constants.Attributes.BlinkPeriod, 3.2)
	Primitives.Tag(led, Constants.Tags.BlinkLight)
	Interactive.StoryItem(phone, "ethan_phone", "ethan_phone", "obj.ethan_phone")

	local signBase = center + Vector3.new(14, 0, lookout.ClearingRadius + 2)
	Props.PostSign(model, CFrame.lookAt(signBase, signBase + Vector3.new(0, 0, 1)),
		"RANGER STATION 4\nBLACKWOOD STATE FOREST", Vector2.new(9, 3.4), {
			Background = rgb(70, 54, 38), TextColor = rgb(236, 214, 160), Font = Enum.Font.SourceSansBold, Height = 3,
		})

	-- abandoned, rusting pickup
	local truck = center + Vector3.new(-24, 0, 30)
	Props.ParkedCar(model, CFrame.lookAt(truck, truck + Vector3.new(0.3, 0, -1)), rgb(112, 64, 40), "Pickup")

	-- fire ring and a woodpile
	local ring = center + Vector3.new(4, 0, 14)
	for index = 0, 7 do
		local angle = index / 8 * math.pi * 2
		Nature.Rock(model, ring + Vector3.new(math.cos(angle) * 2.6, 0, math.sin(angle) * 2.6), 1.3, rng)
	end
	for index = 0, 3 do
		local logBase = center + Vector3.new(-32, 0.7 + index * 0.6, 4 + (index % 2) * 0.4)
		Primitives.Cylinder(model, CFrame.new(logBase) * CFrame.Angles(0, math.pi / 2, 0), 5, 1.1, M.Wood,
			rgb(110, 84, 60))
	end
	return model
end

--[[ Boundaries ------------------------------------------------------------------------ ]]

-- Invisible walls at the playable bounds (the edge hills hide them visually).
local function buildBoundaries(parent: Instance)
	local folder = Primitives.Folder(parent, "Boundaries")
	local height, thickness = 400, 4
	local spanX = bounds.MaxX - bounds.MinX + thickness * 2
	local spanZ = bounds.MaxZ - bounds.MinZ + thickness * 2
	local midX = (bounds.MinX + bounds.MaxX) / 2
	local midZ = (bounds.MinZ + bounds.MaxZ) / 2
	local walls = {
		{ CFrame.new(midX, height / 2 - 20, bounds.MinZ - thickness / 2), Vector3.new(spanX, height, thickness) },
		{ CFrame.new(midX, height / 2 - 20, bounds.MaxZ + thickness / 2), Vector3.new(spanX, height, thickness) },
		{ CFrame.new(bounds.MinX - thickness / 2, height / 2 - 20, midZ), Vector3.new(thickness, height, spanZ) },
	}
	-- east side: open between EastBounds.MinZ and MaxZ (Layout/Industrial walls the east land)
	for _, span in { { bounds.MinZ - thickness, east.MinZ }, { east.MaxZ, bounds.MaxZ + thickness } } do
		local length = span[2] - span[1]
		table.insert(walls, { CFrame.new(bounds.MaxX + thickness / 2, height / 2 - 20, (span[1] + span[2]) / 2),
			Vector3.new(thickness, height, length) })
	end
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

function Forest.Build(parent: Instance, rng: Random)
	local folder = Primitives.Folder(parent, "Forest")
	buildRoadEntrance(folder)
	buildRangerStation(folder, rng)
	local trees = buildForest(folder, rng)
	local outskirts = buildOutskirts(folder, rng)
	buildBoundaries(parent)
	return folder, trees + outskirts
end

return Forest
