--[[
	ForestLocations
	Places in Blackwood Forest beyond the logging road (Phase 8b; WorldLayout.CedarLake and
	HiddenCamp):
	  - Cedar Lake: a gravel road from Main Street's west end to the trailhead (parking, info
	    kiosk with Clara Reyes' missing poster, a locked vault toilet), a marked footpath to
	    the lake, the dock with a rowboat and a campsite on the east shore. Clara was last
	    seen near this trailhead in 2019 (docs/STORY_BIBLE.md).
	  - The hidden camp west of the Northfield fence: an old travel trailer, a tarp, a radio
	    mast and tin-can trip lines. Somebody has been living here and watching (Dawes'
	    hideout in Chapter 3). A faint path leads to it from the logging road.

	  - Terrain(): carves the lake, paints the road, the trailhead, paths and clearings. Run
	    AFTER Forest.Terrain (the forest keeps its mounds out of these places).
	  - Build(parent, rng): props and buildings. Run AFTER Forest.Build: it removes the trees
	    and undergrowth standing in these places.

	Exteriors only; locked doors explain themselves. Blockout geometry (docs/ASSETS.md).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local WorldLayout = require(Shared.Data.WorldLayout)
local Builder = script.Parent.Parent.Builder
local Primitives = require(Builder.Primitives)
local Nature = require(Builder.Nature)
local Props = require(Builder.Props)
local Structures = require(Builder.Structures)
local TerrainBuilder = require(Builder.TerrainBuilder)

local Box = Primitives.Box
local M = Enum.Material

local ForestLocations = {}

local function rgb(r, g, b)
	return Color3.fromRGB(r, g, b)
end

local WOOD = rgb(96, 74, 52)
local PLANKS = rgb(120, 96, 70)
local BROWN_SIGN = rgb(92, 70, 46)
local SIGN_TEXT = rgb(232, 220, 190)
local DECOR = { CanCollide = false, CastShadow = false }

local lake = WorldLayout.CedarLake
local camp = WorldLayout.HiddenCamp
local KEEP_CLEAR = WorldLayout.ForestKeepClear()

local function ground(x: number, z: number): Vector3
	return Vector3.new(x, TerrainBuilder.GroundHeight(x, z), z)
end

local function facing(position: Vector3, direction: Vector3): CFrame
	return CFrame.lookAt(position, position + direction)
end

local function brownSign(parent: Instance, position: Vector3, direction: Vector3, text: string, size: Vector2,
	height: number?)
	return Props.PostSign(parent, facing(position, direction), text, size, {
		Background = BROWN_SIGN, TextColor = SIGN_TEXT, Font = Enum.Font.SourceSansBold, Height = height or 3.5,
	})
end

--[[ Terrain --------------------------------------------------------------------------- ]]

function ForestLocations.Terrain()
	-- Cedar Lake Road and the trailhead: gravel
	local road = lake.Road
	TerrainBuilder.PaintStrip(Vector3.new(road.X, 0, road.FromZ), Vector3.new(road.X, 0, road.ToZ), road.Width, M.Slate)
	for _, offset in { -2.6, 2.6 } do
		local from = Vector3.new(road.X + offset, 0, road.FromZ - 30)
		TerrainBuilder.PaintStrip(from, Vector3.new(road.X + offset, 0, road.ToZ), 1.6, M.Ground)
	end
	local head = lake.Trailhead
	TerrainBuilder.Paint(head.MinX, head.MaxX, head.MinZ, head.MaxZ, M.Slate)

	-- footpath to the dock, the lake, the shore by the dock and the campsite
	for index = 1, #lake.Trail - 1 do
		TerrainBuilder.PaintStrip(lake.Trail[index], lake.Trail[index + 1], lake.TrailWidth, M.Ground)
	end
	for _, basin in lake.Basins do
		TerrainBuilder.Lake(basin.Center, basin.Radius, lake.Depth)
	end
	TerrainBuilder.PaintDisc(lake.Dock.Shore + Vector3.new(0, 0, 4), 7, M.Sand)
	TerrainBuilder.PaintDisc(lake.Campsite.Center, lake.Campsite.Radius, M.Ground)
	TerrainBuilder.PaintDisc(lake.Campsite.Center + Vector3.new(-14, 0, -6), 6, M.Sand)

	-- the hidden camp: trampled earth, mud by the trailer, a faint path
	TerrainBuilder.PaintDisc(camp.Center, camp.Radius - 4, M.Ground)
	TerrainBuilder.PaintDisc(camp.Center + Vector3.new(4, 0, -3), 6, M.Mud)
	for index = 1, #camp.Path - 1 do
		TerrainBuilder.PaintStrip(camp.Path[index], camp.Path[index + 1], camp.PathWidth, M.Ground)
	end
end

--[[ Cedar Lake ------------------------------------------------------------------------ ]]

local function buildLakeRoad(parent: Instance)
	local model = Primitives.Model(parent, "CedarLakeRoad")
	local road = lake.Road
	local half = road.Width / 2
	local entry = Vector3.new(road.X + half + 3, 0, road.FromZ - 8)
	brownSign(model, entry, Vector3.new(0, 0, 1), "CEDAR LAKE\nTRAILHEAD  1/4 MI", Vector2.new(6.4, 2.8), 4)
	-- pipe gate, swung open, like the logging road's
	local yellow = rgb(196, 160, 44)
	local gateZ = road.FromZ - 40
	for _, side in { -1, 1 } do
		Primitives.Post(model, Vector3.new(road.X + side * (half + 1), -1, gateZ), 5, 0.8, M.Metal, yellow)
	end
	local hinge = Vector3.new(road.X - half - 1, 3.4, gateZ)
	local open = Vector3.new(-0.3, 0, -1).Unit
	Primitives.Span(model, hinge, hinge + open * (road.Width + 1), 0.45, M.Metal, yellow)
	local hours = Vector3.new(road.X + half + 3, 0, gateZ - 4)
	brownSign(model, hours, Vector3.new(0, 0, 1), "DAY USE ONLY\nGATE CLOSES AT DUSK", Vector2.new(5.6, 2.4), 3)
end

local function buildTrailhead(parent: Instance, rng: Random)
	local model = Primitives.Model(parent, "CedarLakeTrailhead")
	local head = lake.Trailhead
	local centerX = (head.MinX + head.MaxX) / 2
	-- log bumpers along the north edge
	for x = head.MinX + 4, head.MaxX - 4, 9 do
		if math.abs(x + 3 - lake.Trail[1].X) > 6 then -- leave the trail start open
			Primitives.Cylinder(model, CFrame.new(x + 3, 0.5, head.MinZ + 2), 7, 1, M.Wood, WOOD)
		end
	end
	-- info kiosk: a small roofed board with the trail map and the town's notices
	local kiosk = Vector3.new(head.MinX + 6, 0, head.MinZ + 6)
	local kioskFrame = facing(kiosk, Vector3.new(1, 0, 0.3).Unit)
	for _, x in { -3.4, 3.4 } do
		Box(model, kioskFrame * CFrame.new(x, 4, 0), Vector3.new(0.5, 8, 0.5), M.Wood, WOOD)
	end
	Box(model, kioskFrame * CFrame.new(0, 8.3, 0.3) * CFrame.Angles(math.rad(-18), 0, 0), Vector3.new(8.4, 0.3, 3),
		M.WoodPlanks, rgb(70, 54, 40))
	local map = Box(model, kioskFrame * CFrame.new(-1.6, 5, 0.1), Vector3.new(3.4, 2.6, 0.2), M.SmoothPlastic,
		rgb(214, 204, 170))
	Primitives.Sign(map, Enum.NormalId.Front, "CEDAR LAKE TRAIL\n0.3 MI - EASY\n\nX = YOU ARE HERE", {
		Font = Enum.Font.SourceSansBold, TextColor = rgb(40, 50, 36), Background = rgb(214, 204, 170), Padding = 0.2,
	})
	-- the town's bulletin board stands beside it: Clara's poster has hung here for five years
	Props.BulletinBoard(model, kioskFrame * CFrame.new(7.2, 0, 0), "missing_clara")

	-- vault toilet (locked for the season) and a bear-proof bin
	local toilet = Vector3.new(head.MaxX - 6, 0, head.MinZ + 4)
	Structures.Solid(model, facing(toilet, Vector3.new(0, 0, 1)), {
		Name = "VaultToilet", Width = 7, Depth = 7, Height = 8, Material = M.WoodPlanks, Color = rgb(110, 86, 62),
		TrimColor = rgb(70, 54, 40), Roof = "Gable", RoofRise = 2, RoofColor = rgb(60, 66, 58), WindowsPerFloor = 0,
		Door = { X = 0, Width = 3, Height = 6.5, LockedMessage = "locked.vault_toilet", ObjectText = "obj.vault_toilet" },
	}, rng)
	local bin = Vector3.new(head.MaxX - 14, 0, head.MaxZ - 3)
	Box(model, CFrame.new(bin + Vector3.new(0, 2, 0)), Vector3.new(3.4, 4, 3), M.Metal, rgb(70, 84, 60))
	Box(model, CFrame.new(bin + Vector3.new(0, 4.1, 0)), Vector3.new(3.6, 0.3, 3.2), M.Metal, rgb(56, 66, 48))

	-- trail start
	local start = lake.Trail[1]
	brownSign(model, Vector3.new(start.X + 5, 0, start.Z - 2), Vector3.new(0, 0, 1), "CEDAR LAKE  0.3 MI\nNO SWIMMING",
		Vector2.new(5, 2.2), 3)
	-- the register box where hikers sign in
	local register = Vector3.new(start.X - 5, 0, start.Z - 1)
	Primitives.Post(model, register, 3.6, 0.5, M.Wood, WOOD)
	Box(model, CFrame.new(register + Vector3.new(0, 4.2, 0)), Vector3.new(1.6, 1.2, 1), M.Wood, rgb(84, 104, 70))
	-- a few gravel-dusted boulders keep cars off the grass
	local rocks = { Vector3.new(-26, 0, 6), Vector3.new(26, 0, 10), Vector3.new(-26, 0, 22), Vector3.new(26, 0, 26) }
	for _, offset in rocks do
		Nature.Rock(model, Vector3.new(centerX, 0, head.MinZ) + offset, rng:NextNumber(2.4, 3.4), rng)
	end
end

local function buildTrailMarkers(parent: Instance)
	local model = Primitives.Model(parent, "CedarLakeTrail")
	local points = lake.Trail
	for index = 1, #points - 1 do
		local a, b = points[index], points[index + 1]
		local direction = (b - a).Unit
		local side = direction:Cross(Vector3.yAxis)
		local length = (b - a).Magnitude
		local distance = 14
		while distance < length do
			local base = a + direction * distance + side * (lake.TrailWidth / 2 + 1)
			Primitives.Post(model, ground(base.X, base.Z), 3.2, 0.45, M.Wood, WOOD)
			Box(model, CFrame.lookAt(base + Vector3.new(0, 2.8, 0), base + Vector3.new(0, 2.8, 0) - direction),
				Vector3.new(0.3, 0.3, 0.05), M.SmoothPlastic, rgb(60, 110, 190), DECOR)
			distance += 22
		end
	end
end

local function buildDock(parent: Instance, rng: Random)
	local model = Primitives.Model(parent, "CedarLakeDock")
	local shore = lake.Dock.Shore
	local length = lake.Dock.Length
	local deckY = 1.1
	local from = shore + Vector3.new(0, 0, 4) -- starts on land
	local center = from + Vector3.new(0, deckY, -length / 2)
	Box(model, CFrame.new(center), Vector3.new(6, 0.4, length), M.WoodPlanks, PLANKS)
	for z = 0, length, 6 do
		for _, x in { -2.8, 2.8 } do
			Primitives.Post(model, from + Vector3.new(x, -6, -z), 6 + deckY - 0.2, 0.6, M.Wood, WOOD)
		end
	end
	-- T end with a bench
	local tee = from + Vector3.new(0, deckY, -length - 2)
	Box(model, CFrame.new(tee), Vector3.new(16, 0.4, 4), M.WoodPlanks, PLANKS)
	Props.Bench(model, facing(tee + Vector3.new(4, 0.2, 0.6), Vector3.new(0, 0, -1)))
	-- life ring post and the rowboat tied to the west side
	local post = tee + Vector3.new(-7, 0.2, 0)
	Primitives.Post(model, post, 4.4, 0.35, M.Wood, WOOD)
	local ringFrame = CFrame.new(post + Vector3.new(0, 3.2, 0.35)) * CFrame.Angles(0, math.pi / 2, 0)
	local ring = Primitives.Cylinder(model, ringFrame, 0.4, 2.4, M.SmoothPlastic, rgb(220, 90, 40), DECOR)
	ring.Name = "LifeRing"
	local boat = from + Vector3.new(-6.4, -0.6, -length / 2 - 2)
	local hull = rgb(176, 172, 160)
	Box(model, CFrame.new(boat), Vector3.new(4, 1.2, 11), M.WoodPlanks, hull)
	for _, x in { -1.9, 1.9 } do
		Box(model, CFrame.new(boat + Vector3.new(x, 0.9, 0)), Vector3.new(0.25, 1, 11), M.WoodPlanks, hull)
	end
	Primitives.Wedge(model, CFrame.new(boat + Vector3.new(0, 0.3, -6.5)) * CFrame.Angles(0, math.pi, 0),
		Vector3.new(4, 1.8, 2.2), M.WoodPlanks, hull)
	Box(model, CFrame.new(boat + Vector3.new(0, 0.8, 1)), Vector3.new(3.6, 0.2, 1), M.WoodPlanks, PLANKS)
	local cleat = from + Vector3.new(-2.8, deckY + 0.2, -length / 2 - 6)
	Primitives.Span(model, boat + Vector3.new(1.6, 0.9, -5), cleat, 0.08, M.Fabric, rgb(170, 160, 130), DECOR)
	brownSign(model, from + Vector3.new(4.5, 0, 2), Vector3.new(0, 0, 1), "NO SWIMMING\nNO LIFEGUARD ON DUTY",
		Vector2.new(4.6, 2), 2.6)
	-- reeds along the shore
	for _ = 1, 24 do
		local basin = lake.Basins[rng:NextInteger(1, #lake.Basins)]
		local angle = rng:NextNumber(0, math.pi * 2)
		local outward = Vector3.new(math.cos(angle), 0, math.sin(angle))
		local position = basin.Center + outward * (basin.Radius + rng:NextNumber(0, 2))
		if (position - shore).Magnitude > 12 then
			for _ = 1, 4 do
				local tip = position + Vector3.new(rng:NextNumber(-1, 1), 0, rng:NextNumber(-1, 1))
				local top = tip + Vector3.new(rng:NextNumber(-0.4, 0.4), rng:NextNumber(3, 5), rng:NextNumber(-0.4, 0.4))
				Primitives.Span(model, tip - Vector3.new(0, 1, 0), top, 0.15, M.Grass, rgb(96, 108, 60), DECOR)
			end
		end
	end
end

local function buildCampsite(parent: Instance, rng: Random)
	local model = Primitives.Model(parent, "CedarLakeCampsite")
	local center = lake.Campsite.Center
	Props.FireRing(model, center, rng, true)
	Props.PicnicTable(model, facing(center + Vector3.new(6, 0, 7), Vector3.new(1, 0, 0.2).Unit))
	Props.PicnicTable(model, facing(center + Vector3.new(-7, 0, 8), Vector3.new(1, 0, -0.3).Unit))
	-- a tent somebody left behind; it has sagged in the rain
	Props.Tent(model, facing(center + Vector3.new(4, 0, -10), Vector3.new(-1, 0, 0.6).Unit), rgb(150, 96, 44))
	local post = center + Vector3.new(12, 0, 4)
	Primitives.Post(model, post, 4, 0.5, M.Wood, WOOD)
	local number = Box(model, facing(post + Vector3.new(0, 3.4, 0), Vector3.new(-1, 0, 0)), Vector3.new(1, 1, 0.1),
		M.SmoothPlastic, BROWN_SIGN, DECOR)
	Primitives.Sign(number, Enum.NormalId.Front, "3", { Font = Enum.Font.SourceSansBold, TextColor = SIGN_TEXT,
		Background = BROWN_SIGN })
	-- bear box and stacked firewood
	Box(model, CFrame.new(center + Vector3.new(-12, 1.6, -4)), Vector3.new(4, 3.2, 2.4), M.Metal, rgb(70, 84, 60))
	for row = 0, 2 do
		for index = 0, 3 - row do
			Primitives.Cylinder(model, CFrame.new(center + Vector3.new(10 + index * 0.9 + row * 0.45, 0.45 + row * 0.8, -6))
				* CFrame.Angles(0, math.pi / 2, 0), 3, 0.85, M.Wood, rgb(110, 84, 58))
		end
	end
end

--[[ The hidden camp ------------------------------------------------------------------- ]]

local function buildHiddenCamp(parent: Instance, rng: Random)
	local model = Primitives.Model(parent, "HiddenCamp")
	local center = camp.Center
	-- the trailer, door towards the fire
	local trailerBase = center + Vector3.new(-2, 0, -8)
	Props.TravelTrailer(model, facing(trailerBase, Vector3.new(0, 0, 1)), {
		Color = rgb(196, 190, 170),
		LockedMessage = "locked.hidden_trailer",
		ObjectText = "obj.hidden_trailer",
	})
	-- tarp lean-to with a cot and a camp chair under it
	local tarpCenter = center + Vector3.new(12, 0, 2)
	for _, dz in { -4, 4 } do
		Primitives.Post(model, tarpCenter + Vector3.new(-3, 0, dz), 6.5, 0.3, M.Wood, WOOD)
	end
	local tarpFrame = CFrame.new(tarpCenter + Vector3.new(0, 5, 0)) * CFrame.Angles(0, 0, math.rad(-24))
	Box(model, tarpFrame, Vector3.new(7.4, 0.08, 9.4), M.Fabric, rgb(56, 74, 52))
	Box(model, CFrame.new(tarpCenter + Vector3.new(1, 1, 0)), Vector3.new(2.6, 0.4, 6.4), M.Fabric, rgb(70, 76, 60))
	Props.Chair(model, facing(center + Vector3.new(4, 0, 6), Vector3.new(-1, 0, -0.4).Unit), rgb(60, 66, 50))
	-- a cold fire, a cooking grate and empty cans
	local fire = center + Vector3.new(0, 0, 6)
	Props.FireRing(model, fire, rng, true)
	Box(model, CFrame.new(fire + Vector3.new(0, 1.1, 0)), Vector3.new(2.6, 0.1, 2), M.Metal, rgb(40, 40, 42), DECOR)
	for _ = 1, 7 do
		local position = fire + Vector3.new(rng:NextNumber(-5, 5), 0.3, rng:NextNumber(2.5, 6))
		local tilt = CFrame.Angles(0, rng:NextNumber(0, 3), math.pi / 2 * rng:NextInteger(0, 1))
		Primitives.Cylinder(model, CFrame.new(position) * tilt, 0.6, 0.45, M.Metal, rgb(150, 150, 146), DECOR)
	end
	-- radio mast: a tall pole with a wire antenna; somebody listens here
	local mastBase = center + Vector3.new(-12, 0, 4)
	Primitives.Post(model, mastBase, 22, 0.35, M.Metal, rgb(120, 122, 124))
	for _, cross in { 14, 18, 21 } do
		Box(model, CFrame.new(mastBase + Vector3.new(0, cross, 0)), Vector3.new(3.2 - cross * 0.08, 0.12, 0.12), M.Metal,
			rgb(120, 122, 124))
	end
	for _, anchor in { Vector3.new(-6, 0, -5), Vector3.new(6, 0, -4), Vector3.new(0, 0, 7) } do
		Primitives.Span(model, mastBase + Vector3.new(0, 16, 0), mastBase + anchor, 0.06, M.Metal, rgb(40, 40, 42), DECOR)
	end
	Primitives.Span(model, mastBase + Vector3.new(0, 20, 0), trailerBase + Vector3.new(-8, 9.3, -4), 0.06, M.Metal,
		rgb(30, 30, 32), DECOR)
	-- clothesline with a faded green uniform shirt
	local lineA, lineB = center + Vector3.new(14, 5.2, -14), center + Vector3.new(22, 5.2, -6)
	Primitives.Post(model, lineA - Vector3.new(0, 5.2, 0), 5.4, 0.3, M.Wood, WOOD)
	Primitives.Post(model, lineB - Vector3.new(0, 5.2, 0), 5.4, 0.3, M.Wood, WOOD)
	Primitives.Span(model, lineA, lineB, 0.05, M.Fabric, rgb(200, 196, 180), DECOR)
	local shirtAt = lineA:Lerp(lineB, 0.45) - Vector3.new(0, 1.1, 0)
	Box(model, CFrame.lookAt(shirtAt, shirtAt + (lineB - lineA):Cross(Vector3.yAxis)), Vector3.new(2.2, 2.2, 0.08),
		M.Fabric, rgb(84, 96, 66), DECOR)
	-- jerry cans, a generator under a tarp, stacked firewood
	for index = 0, 1 do
		Box(model, CFrame.new(trailerBase + Vector3.new(15 + index * 1.4, 1, 3)), Vector3.new(1.1, 2, 1.6), M.Metal,
			rgb(46, 66, 40))
	end
	Box(model, CFrame.new(trailerBase + Vector3.new(-16, 1.1, 2)), Vector3.new(3.2, 2.2, 2.2), M.Fabric, rgb(56, 74, 52))
	-- the warning line: tin cans on a string between two trees across the path
	local entry = camp.Path[#camp.Path]
	local direction = (entry - camp.Path[#camp.Path - 1]).Unit
	local across = direction:Cross(Vector3.yAxis)
	local left, right = entry + across * 5 + Vector3.new(0, 1.2, 0), entry - across * 5 + Vector3.new(0, 1.2, 0)
	for _, stake in { left, right } do
		Primitives.Post(model, stake - Vector3.new(0, 1.2, 0), 1.6, 0.25, M.Wood, WOOD)
	end
	Primitives.Span(model, left, right, 0.04, M.Fabric, rgb(200, 196, 180), DECOR)
	for index = 1, 4 do
		local hang = left:Lerp(right, index / 5) - Vector3.new(0, 0.45, 0)
		Primitives.Cylinder(model, CFrame.new(hang) * CFrame.Angles(0, 0, math.pi / 2), 0.6, 0.45, M.Metal,
			rgb(160, 160, 156), DECOR)
	end
	-- handmade warning sign
	local signBase = entry + direction * -2 + across * 7
	Props.PostSign(model, facing(signBase, -direction), "PRIVATE\nKEEP OUT", Vector2.new(3, 2), {
		Background = rgb(150, 126, 96), TextColor = rgb(30, 26, 22), Font = Enum.Font.PermanentMarker, Height = 2.6,
	})
	-- orange flagging tape on a stake where the path leaves the logging road
	local start = camp.Path[1]
	Primitives.Post(model, start + Vector3.new(-3, 0, 3), 3, 0.3, M.Wood, WOOD)
	Box(model, CFrame.new(start + Vector3.new(-3, 2.8, 3)), Vector3.new(0.5, 0.9, 0.05), M.Fabric, rgb(230, 110, 30),
		DECOR)
end

--[[ Forest trees ---------------------------------------------------------------------- ]]

local function insideLocation(x: number, z: number): boolean
	for _, shape in KEEP_CLEAR do
		if WorldLayout.DistanceToShape(shape, x, z) <= 0 then
			return true
		end
	end
	return false
end

-- Removes forest trees and undergrowth (Layout/Forest) standing in the locations.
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
			if part and insideLocation(part.Position.X, part.Position.Z) then
				child:Destroy()
				removed += 1
			end
		end
	end
	return removed
end

function ForestLocations.Build(parent: Instance, rng: Random)
	local folder = Primitives.Folder(parent, "ForestLocations")
	local removed = clearForest(parent)
	print(("[ForestLocations] removed %d forest trees and bushes from Cedar Lake and the camp"):format(removed))
	buildLakeRoad(folder)
	buildTrailhead(folder, rng)
	buildTrailMarkers(folder)
	buildDock(folder, rng)
	buildCampsite(folder, rng)
	buildHiddenCamp(folder, rng)
	return folder
end

return ForestLocations
