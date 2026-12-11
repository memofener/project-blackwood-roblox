--[[
	RidgeSite (Phase 9a)
	Northfield Energy's vent compound, cut into the ridge north-east of the lookout
	(WorldLayout.RidgeSite). Chapter 3 leads here: the survey stakes from the lookout
	clearing, the fenced compound with its gate, the gate house with the intake log, the
	lift house that goes down into the facility (Chapter 4), two vent stacks with red
	lights.

	  - Terrain(): cuts the compound's pad and the survey trail into the hillside (stepped
	    slopes, TerrainBuilder.Cut) and paints gravel and dirt. Run AFTER Forest.Terrain.
	  - Build(parent, rng): props and buildings. Run AFTER Forest.Build: it removes the
	    trees and bushes that stood on the ground the cuts took away.

	The compound is not in WorldLayout.ForestKeepClear on purpose: the hills at the map's
	north edge keep their shape (the cut only takes the part the compound needs).

	Story props (server/Story/Chapter3):
	  RidgeGate        the sliding gate in the west fence (opens for the man in the trance)
	  RidgeLiftDoor    the lift house's roller door
	  RidgeLiftGlow    the red glow behind the roller door (its PointLight)
	  RidgeClipboard   the intake log in the gate house (readable once Chapter 3 needs it)

	Blockout geometry (docs/ASSETS.md). Chain-link is see-through for guards (CanQuery off).
	The guards come from EnemyService (group "ridge", Chapter 3).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Constants = require(Shared.Constants)
local WorldLayout = require(Shared.Data.WorldLayout)
local Builder = script.Parent.Parent.Builder
local Primitives = require(Builder.Primitives)
local Interactive = require(Builder.Interactive)
local Props = require(Builder.Props)
local Structures = require(Builder.Structures)
local TerrainBuilder = require(Builder.TerrainBuilder)
local Wall = require(Builder.Wall)

local Box = Primitives.Box
local M = Enum.Material
local Tags = Constants.Tags
local Attr = Constants.Attributes

local RidgeSite = {}

local function rgb(r, g, b)
	return Color3.fromRGB(r, g, b)
end

local STEEL = rgb(118, 122, 126)
local CONCRETE = rgb(150, 148, 142)
local NORTHFIELD_BLUE = rgb(26, 50, 92)
local SIGN_WHITE = rgb(214, 218, 222)
local RED = rgb(255, 50, 40)
local DECOR = { CanCollide = false, CastShadow = false }

local site = WorldLayout.RidgeSite
local fence = site.Fence

-- The cuts: the pad and one per trail segment. Slopes: 6 studs up per 3 studs out.
local CUT_RISE, CUT_RUN, CUT_STEPS = 6, 3, 8
local TRAIL_CUT_WIDTH = 12

local function cuts(): { { CFrame: CFrame, Size: Vector2 } }
	local pad = site.Pad
	local list = {
		{
			CFrame = CFrame.new((pad.MinX + pad.MaxX) / 2, 0, (pad.MinZ + pad.MaxZ) / 2),
			Size = Vector2.new(pad.MaxX - pad.MinX, pad.MaxZ - pad.MinZ),
		},
	}
	local trail = site.Trail
	for index = 1, #trail - 1 do
		local a, b = trail[index], trail[index + 1]
		local length = (b - a).Magnitude
		table.insert(list, {
			CFrame = CFrame.lookAt((a + b) / 2, b),
			Size = Vector2.new(TRAIL_CUT_WIDTH, length + TRAIL_CUT_WIDTH),
		})
	end
	return list
end

local CUTS = cuts()

-- Highest the ground can be at (x, z) after the cuts (math.huge: the cuts do not reach).
local function cutSurface(x: number, z: number): number
	local surface = math.huge
	for _, cut in CUTS do
		surface = math.min(surface, TerrainBuilder.CutSurface(cut.CFrame, cut.Size, CUT_RISE, CUT_RUN, CUT_STEPS, x, z))
	end
	return surface
end

--[[ Terrain --------------------------------------------------------------------------- ]]

function RidgeSite.Terrain()
	for _, cut in CUTS do
		TerrainBuilder.Cut(cut.CFrame, cut.Size, CUT_RISE, CUT_RUN, CUT_STEPS)
	end
	local pad = site.Pad
	TerrainBuilder.Paint(pad.MinX, pad.MaxX, pad.MinZ, pad.MaxZ, M.Ground)
	TerrainBuilder.Paint(fence.MinX, fence.MaxX, fence.MinZ, fence.MaxZ, M.Slate)
	local trail = site.Trail
	for index = 1, #trail - 1 do
		TerrainBuilder.PaintStrip(trail[index], trail[index + 1], site.TrailWidth, M.Ground)
	end
end

--[[ Trees ----------------------------------------------------------------------------- ]]

-- Removes forest trees and bushes that stood in the compound, on the trail or on ground
-- the cuts took away (they would float).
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
			if part then
				local x, z = part.Position.X, part.Position.Z
				local surface = cutSurface(x, z)
				if surface <= 0 or TerrainBuilder.GroundHeight(x, z) > surface + 0.5 then
					child:Destroy()
					removed += 1
				end
			end
		end
	end
	return removed
end

--[[ Fence and gate -------------------------------------------------------------------- ]]

local function buildFence(parent: Instance)
	local model = Primitives.Model(parent, "Fence")
	local minX, maxX, minZ, maxZ = fence.MinX, fence.MaxX, fence.MinZ, fence.MaxZ
	local gateHalf = fence.GateWidth / 2
	local function run(from: Vector3, to: Vector3)
		Props.ChainLink(model, from, to, { Color = STEEL })
	end
	run(Vector3.new(minX, 0, minZ), Vector3.new(maxX, 0, minZ))
	run(Vector3.new(minX, 0, maxZ), Vector3.new(maxX, 0, maxZ))
	-- west side with the gate
	run(Vector3.new(minX, 0, minZ), Vector3.new(minX, 0, fence.GateZ - gateHalf))
	run(Vector3.new(minX, 0, fence.GateZ + gateHalf), Vector3.new(minX, 0, maxZ))
	-- east side with the gap the fallen tree tore
	run(Vector3.new(maxX, 0, minZ), Vector3.new(maxX, 0, site.Gap.MinZ))
	run(Vector3.new(maxX, 0, site.Gap.MaxZ), Vector3.new(maxX, 0, maxZ))

	-- gate posts and the sliding gate (StoryProp RidgeGate; closed, locked with a chain)
	for _, z in { fence.GateZ - gateHalf, fence.GateZ + gateHalf } do
		Primitives.Post(model, Vector3.new(minX, 0, z), 9.5, 0.6, M.Metal, STEEL)
	end
	local gateCFrame = CFrame.new(minX - 0.6, 4.2, fence.GateZ)
	local gate = Box(model, gateCFrame, Vector3.new(0.12, 7.6, fence.GateWidth), M.Metal, STEEL, {
		Transparency = 0.55, CanQuery = false, CastShadow = false, Name = "RidgeGate",
	})
	for _, data in {
		{ Vector3.new(0, 3.75, 0), Vector3.new(0.3, 0.3, fence.GateWidth) },
		{ Vector3.new(0, -3.75, 0), Vector3.new(0.3, 0.3, fence.GateWidth) },
		{ Vector3.new(0, 0, fence.GateWidth / 2 - 0.15), Vector3.new(0.3, 7.8, 0.3) },
		{ Vector3.new(0, 0, -fence.GateWidth / 2 + 0.15), Vector3.new(0.3, 7.8, 0.3) },
		{ Vector3.new(0, 0, 0), Vector3.new(0.25, 0.25, fence.GateWidth) },
	} do
		local bar = Box(model, gateCFrame * CFrame.new(data[1]), data[2], M.Metal, STEEL, { CanQuery = false })
		Primitives.Weld(gate, bar)
	end
	-- the chain and padlock on the gate's leading edge
	local lock = Box(model, gateCFrame * CFrame.new(-0.3, 0, fence.GateWidth / 2 - 0.4), Vector3.new(0.35, 0.6, 0.45),
		M.Metal, rgb(170, 150, 90), DECOR)
	Primitives.Weld(gate, lock)
	Interactive.LockedPanel(gate, "locked.ridge_gate", "obj.ridge_gate")
	Interactive.StoryProp(gate, "RidgeGate")

	-- warning sign outside the gate, facing the trail
	local signBase = Vector3.new(minX - 6, 0, fence.GateZ + gateHalf + 4)
	Props.PostSign(model, CFrame.lookAt(signBase, signBase - Vector3.xAxis),
		"NORTHFIELD ENERGY\nVENT 1 - RESTRICTED AREA\nAUTHORIZED PERSONNEL ONLY", Vector2.new(9, 4.2), {
			Background = SIGN_WHITE, TextColor = NORTHFIELD_BLUE, Font = Enum.Font.GothamBold, Height = 3,
		})
end

-- The pine that came down on the east fence: root plate on the pad, the snapped trunk
-- across the gap, the torn mesh on the ground.
local function buildFallenTree(parent: Instance)
	local model = Primitives.Model(parent, "FallenTree")
	local root = Vector3.new(387, 1.1, fence.MaxZ - 6)
	local tip = Vector3.new(374.6, 1.1, site.Gap.MinZ + 3)
	local length = (tip - root).Magnitude
	local along = CFrame.lookAt((root + tip) / 2, tip)
	Primitives.Cylinder(model, along * CFrame.Angles(0, math.pi / 2, 0), length, 2.2, M.Wood, rgb(84, 62, 44),
		{ Name = "Trunk" })
	Primitives.Ellipsoid(model, CFrame.lookAt(root, tip) * CFrame.new(0, 1.2, 1.2), Vector3.new(6, 6.5, 1.8), M.Ground,
		rgb(74, 58, 42))
	-- snapped crown: branches over the fence line (no collision, so nobody gets stuck)
	for index = 1, 5 do
		local base = root:Lerp(tip, 0.55 + index * 0.08)
		local side = if index % 2 == 0 then 1 else -1
		Primitives.Span(model, base, base + Vector3.new(side * 2, 2.6, side * 1.4 - 1), 0.35, M.Wood, rgb(84, 62, 44),
			DECOR)
		Primitives.Ellipsoid(model, CFrame.new(base + Vector3.new(side * 2.2, 2.8, side * 1.4 - 1)),
			Vector3.new(3.4, 1.6, 3.4), M.Grass, rgb(46, 66, 42), DECOR)
	end
	-- the torn mesh, flat on the ground outside the gap, and a bent post
	Box(model, CFrame.new(fence.MaxX + 4, 0.15, (site.Gap.MinZ + site.Gap.MaxZ) / 2) * CFrame.Angles(0, math.rad(14), 0),
		Vector3.new(6.5, 0.1, 7.5), M.Metal, STEEL, { Transparency = 0.55, CanCollide = false, CanQuery = false,
			CastShadow = false })
	Primitives.Span(model, Vector3.new(fence.MaxX, 0, site.Gap.MinZ + 0.5),
		Vector3.new(fence.MaxX + 3.6, 6.4, site.Gap.MinZ + 1.5), 0.35, M.Metal, STEEL, DECOR)
end

--[[ Gate house ------------------------------------------------------------------------ ]]

-- A guard booth inside the gate (door to the south). The intake log lies on its desk.
local function buildGatehouse(parent: Instance)
	local model = Primitives.Model(parent, "Gatehouse")
	local house = site.Gatehouse
	local center = house.Center
	local size = house.Size
	local floorY = 0.4
	local height = 7.6
	local thickness = 0.3
	local style = {
		Material = M.Concrete,
		Color = rgb(196, 196, 190),
		TrimColor = NORTHFIELD_BLUE,
		GlassColor = rgb(255, 226, 170),
		GlassTransparency = 0.35,
		LitWindows = true,
	}
	Box(model, CFrame.new(center.X, floorY / 2, center.Z), Vector3.new(size.X, floorY, size.Y), M.Concrete, CONCRETE)
	Box(model, CFrame.new(center.X, floorY + height + 0.15, center.Z), Vector3.new(size.X + 0.6, 0.3, size.Y + 0.6),
		M.Metal, rgb(90, 96, 100))

	local function wall(position: Vector3, outside: Vector3, length: number, openings)
		return Wall.Build(model, CFrame.lookAt(position, position + outside), length, height, thickness, openings,
			style)
	end
	local halfX, halfZ = size.X / 2, size.Y / 2
	-- front (+Z, south). Wall-local X runs along world -X here.
	local doors = wall(Vector3.new(center.X, floorY, center.Z + halfZ - thickness / 2), Vector3.zAxis, size.X, {
		{ X = -2, Y = 0, Width = 3, Height = 6.6, Kind = "Door" }, -- world x = center.X + 2
		{ X = 2.4, Y = 3.2, Width = 3, Height = 1.8, Kind = "Window" },
	})
	wall(Vector3.new(center.X, floorY, center.Z - halfZ + thickness / 2), -Vector3.zAxis, size.X, {})
	-- west: a window on the gate
	wall(Vector3.new(center.X - halfX + thickness / 2, floorY, center.Z), -Vector3.xAxis, size.Y - thickness * 2, {
		{ X = 0, Y = 3, Width = 3.6, Height = 2, Kind = "Window" },
	})
	wall(Vector3.new(center.X + halfX - thickness / 2, floorY, center.Z), Vector3.xAxis, size.Y - thickness * 2, {})
	Interactive.Door(model, doors[1], 3, 6.6, {
		Locked = false, Material = M.Metal, Color = rgb(70, 80, 90), ObjectText = "obj.gatehouse",
	})
	local plate = Box(model, CFrame.new(center.X + 2, floorY + 7.1, center.Z + halfZ + 0.06),
		Vector3.new(3.6, 0.8, 0.1), M.SmoothPlastic, SIGN_WHITE, DECOR)
	Primitives.Sign(plate, Enum.NormalId.Front, "GATE 1", { TextColor = NORTHFIELD_BLUE, Background = SIGN_WHITE })

	-- inside: the desk against the north wall, the camera monitor, a radio, the intake log
	local backZ = center.Z - halfZ + thickness
	local function floorAt(x: number, z: number): CFrame
		return CFrame.new(x, floorY, z)
	end
	Props.Table(model, floorAt(center.X, backZ + 1.2), Vector3.new(5.5, 2.6, 2.2), rgb(120, 122, 118))
	Props.Chair(model, floorAt(center.X, backZ + 3.1), rgb(50, 52, 56))
	local monitor = Box(model, floorAt(center.X - 1.6, backZ + 1) * CFrame.new(0, 3.4, 0), Vector3.new(1.8, 1.4, 1.2),
		M.SmoothPlastic, rgb(40, 42, 44))
	local screen = Box(model, monitor.CFrame * CFrame.new(0, 0.05, 0.62), Vector3.new(1.5, 1.05, 0.05), M.Neon,
		rgb(120, 150, 170), DECOR)
	Primitives.Light(screen, "SurfaceLight", { Face = Enum.NormalId.Back, Brightness = 0.6, Range = 7, Angle = 90,
		Color = rgb(160, 200, 230), Shadows = false })
	Props.Radio(model, floorAt(center.X + 1.6, backZ + 1.3) * CFrame.new(0, 2.6, 0))
	local clipboard = Props.Paper(model, floorAt(center.X + 0.2, backZ + 1.5) * CFrame.new(0, 2.6, 0),
		rgb(236, 232, 214))
	clipboard.Name = "IntakeLog"
	Box(model, clipboard.CFrame * CFrame.new(0, 0.05, -0.55), Vector3.new(0.5, 0.08, 0.2), M.Metal,
		rgb(170, 170, 170), DECOR)
	clipboard:SetAttribute(Attr.ObjectText, "obj.clipboard")
	Interactive.StoryProp(clipboard, "RidgeClipboard")
	Props.CeilingLight(model, Vector3.new(center.X, floorY + height - 0.3, center.Z), {
		Brightness = 0.8, Range = 12, Color = rgb(255, 230, 196), Shadows = false,
	})
	-- floodlight on the roof, aimed at the gate
	local gateArea = site.LitAreas[1]
	Props.Floodlight(model, Vector3.new(center.X - 3, floorY + height + 0.3, center.Z - 2), gateArea.Position, 4)
end

--[[ Lift house and vent stacks ------------------------------------------------------- ]]

local function buildLiftHouse(parent: Instance)
	local house = site.LiftHouse
	local center = house.Center
	local size = house.Size
	local height = 16
	local width, depth = size.Y, size.X
	local wallColor = rgb(170, 168, 160)
	-- front wall faces west (the door); building-local +Z runs east, +X runs north
	local front = Vector3.new(center.X - depth / 2, 0, center.Z)
	local cf = CFrame.lookAt(front, front - Vector3.xAxis)
	local model = Primitives.Model(parent, "LiftHouse")

	-- concrete block with an alcove behind the roller door: the lift cage's gate is at the
	-- back of the alcove (the lift itself comes with Chapter 4)
	local doorWidth, doorHeight, alcove = 7, 8.4, 3.5
	local function block(x0: number, x1: number, y0: number, y1: number, z0: number, z1: number)
		Box(model, cf * CFrame.new((x0 + x1) / 2, (y0 + y1) / 2, (z0 + z1) / 2),
			Vector3.new(x1 - x0, y1 - y0, z1 - z0), M.Concrete, wallColor)
	end
	local half, doorHalf = width / 2, doorWidth / 2
	block(-half, half, -2, height, alcove, depth) -- behind the alcove
	block(-half, -doorHalf, -2, height, 0, alcove) -- beside it
	block(doorHalf, half, -2, height, 0, alcove)
	block(-doorHalf, doorHalf, doorHeight, height, 0, alcove) -- above it
	Box(model, cf * CFrame.new(0, -0.45, alcove / 2), Vector3.new(doorWidth, 1.1, alcove), M.DiamondPlate,
		rgb(70, 74, 74))
	Structures.FlatRoof(model, cf, width, depth, height, wallColor, 2.5, NORTHFIELD_BLUE, nil)

	-- door frame
	for _, side in { -1, 1 } do
		Box(model, cf * CFrame.new(side * (doorHalf + 0.3), doorHeight / 2, -0.15), Vector3.new(0.6, doorHeight + 0.6, 0.3),
			M.SmoothPlastic, rgb(60, 64, 66), DECOR)
	end
	Box(model, cf * CFrame.new(0, doorHeight + 0.3, -0.15), Vector3.new(doorWidth + 1.2, 0.6, 0.3), M.SmoothPlastic,
		rgb(60, 64, 66), DECOR)

	-- the cage gate at the back of the alcove, with the red glow that comes on when the
	-- lift is in use (StoryProp RidgeLiftGlow)
	local cage = Box(model, cf * CFrame.new(0, doorHeight / 2, alcove - 0.05), Vector3.new(doorWidth - 0.4, doorHeight - 0.2,
		0.06), M.Metal, rgb(18, 18, 20), DECOR)
	cage.Name = "LiftGlow"
	for x = -doorHalf + 0.8, doorHalf - 0.8, 0.9 do
		Box(model, cf * CFrame.new(x, doorHeight / 2, alcove - 0.25), Vector3.new(0.12, doorHeight - 0.4, 0.12), M.Metal,
			rgb(80, 84, 84), DECOR)
	end
	local glowLamp = Box(model, cf * CFrame.new(0, doorHeight - 0.4, alcove / 2), Vector3.new(0.8, 0.3, 0.8), M.Neon,
		rgb(120, 20, 16), DECOR)
	glowLamp.Name = "LiftLamp"
	Primitives.Light(cage, "PointLight", { Brightness = 1.6, Range = 16, Color = rgb(255, 40, 30), Shadows = false,
		Enabled = false })
	Interactive.StoryProp(cage, "RidgeLiftGlow")

	-- roller door (StoryProp RidgeLiftDoor): rolls up in front of the wall above the opening
	local shutter = Box(model, cf * CFrame.new(0, doorHeight / 2, -0.5), Vector3.new(doorWidth, doorHeight, 0.3),
		M.DiamondPlate, rgb(96, 102, 100), { Name = "RollerDoor" })
	for index = 1, 5 do
		local rib = Box(model, shutter.CFrame * CFrame.new(0, -doorHeight / 2 + index * doorHeight / 6, -0.2),
			Vector3.new(doorWidth, 0.2, 0.12), M.Metal, rgb(80, 84, 84), DECOR)
		Primitives.Weld(shutter, rib)
	end
	Interactive.LockedPanel(shutter, "locked.ridge_lift", "obj.ridge_lift")
	Interactive.StoryProp(shutter, "RidgeLiftDoor")
	-- the sign sits on the parapet, clear of the raised roller door
	Structures.FacadeSign(model, cf, {
		Text = "VENT 1 - SERVICE LIFT", Width = 10, Height = 1.4, Y = height + 1.6,
		Font = Enum.Font.GothamBold, TextColor = NORTHFIELD_BLUE, Background = SIGN_WHITE,
	})

	-- vent grilles on the north wall (building-local +X is world north here)
	for _, z in { 4, 12 } do
		Box(model, cf * CFrame.new(half + 0.1, 10, z), Vector3.new(0.2, 3, 4), M.DiamondPlate,
			rgb(70, 74, 74), DECOR)
	end

	-- two vent stacks on the roof, with red warning lights and a thin plume
	for index, offset in { Vector3.new(4, 0, -3), Vector3.new(4, 0, 4) } do
		local base = Vector3.new(center.X, height + 0.5, center.Z) + offset
		local stackHeight = 14 + index * 2
		Primitives.Post(model, base, stackHeight, 3.4, M.Metal, rgb(130, 132, 130))
		Primitives.Post(model, base + Vector3.new(0, stackHeight, 0), 0.6, 3.8, M.Metal, rgb(90, 92, 90))
		local beacon = Primitives.Ball(model, base + Vector3.new(0, stackHeight + 1.2, 1.9), 0.6, M.Neon, RED, DECOR)
		beacon:SetAttribute(Attr.BlinkPeriod, 2 + index * 0.4)
		Primitives.Tag(beacon, Tags.BlinkLight)
		local glow = Primitives.Light(beacon, "PointLight", { Brightness = 1.2, Range = 12, Color = RED,
			Shadows = false })
		glow:SetAttribute(Attr.BlinkPeriod, 2 + index * 0.4)
		Primitives.Tag(glow, Tags.BlinkLight)
		local vent = Box(model, CFrame.new(base + Vector3.new(0, stackHeight + 0.7, 0)), Vector3.new(2, 0.2, 2),
			M.SmoothPlastic, rgb(30, 30, 30), { Transparency = 1, CanCollide = false, CastShadow = false,
				CanQuery = false, Name = "Plume" })
		local smoke = Instance.new("Smoke")
		smoke.Color = rgb(190, 192, 196)
		smoke.Opacity = 0.12
		smoke.RiseVelocity = 3
		smoke.Size = 4
		smoke.Parent = vent
	end
	-- floodlight on the roof's west edge, aimed at the lift door
	local liftArea = site.LitAreas[2]
	Props.Floodlight(model, Vector3.new(front.X + 1.5, height + 0.5, center.Z - half + 1.5), liftArea.Position, 3)
	return model
end

--[[ Yard ------------------------------------------------------------------------------ ]]

local function buildYard(parent: Instance)
	local model = Primitives.Model(parent, "Yard")
	-- generator by the lift house
	Box(model, CFrame.new(366, 1.6, -662), Vector3.new(4, 3.2, 3), M.Metal, rgb(176, 146, 40))
	-- crate stacks (cover), clear of the patrol route and the man's path
	local crateColor = rgb(132, 104, 70)
	for _, spot in { Vector3.new(358, 0, -656), Vector3.new(330, 0, -684) } do
		Box(model, CFrame.new(spot + Vector3.new(0, 2, 0)), Vector3.new(4, 4, 4), M.WoodPlanks, crateColor)
		Box(model, CFrame.new(spot + Vector3.new(0.4, 5.5, -0.3)) * CFrame.Angles(0, math.rad(12), 0),
			Vector3.new(3, 3, 3), M.WoodPlanks, crateColor)
	end
	-- pipe sections waiting to be laid
	for index = 0, 2 do
		Primitives.Cylinder(model, CFrame.new(334, 1.1, -690 + index * 2.3), 9, 2.2, M.Metal,
			rgb(70, 72, 74))
	end
	-- Northfield pickup parked outside the fence
	local truck = Vector3.new(312, 0, -690)
	Props.ParkedCar(model, CFrame.lookAt(truck, truck + Vector3.zAxis), rgb(226, 228, 230), "Pickup")
end

-- Survey stakes with orange tops from the lookout clearing to the gate.
local function buildTrail(parent: Instance, rng: Random)
	local model = Primitives.Model(parent, "SurveyLine9")
	local trail = site.Trail
	local orange = rgb(255, 110, 24)
	local side = 1
	for index = 1, #trail - 1 do
		local a, b = trail[index], trail[index + 1]
		local direction = (b - a).Unit
		local right = direction:Cross(Vector3.yAxis)
		local length = (b - a).Magnitude
		for distance = 3, length, 8 do
			local spot = a + direction * distance + right * side * (site.TrailWidth / 2 + 0.8 + rng:NextNumber(0, 0.6))
			Primitives.Post(model, spot, 2.6, 0.24, M.Wood, rgb(150, 120, 84))
			Box(model, CFrame.new(spot + Vector3.new(0, 2.75, 0)), Vector3.new(0.3, 0.3, 0.3), M.SmoothPlastic, orange,
				DECOR)
			side = -side
		end
	end
	-- (clear of the Studio test spawn, Debug.SpawnAtRidge)
	local start = trail[1] + Vector3.new(2, 0, 6)
	Props.PostSign(model, CFrame.lookAt(start, start + Vector3.new(-1, 0, 0.6)), "NORTHFIELD ENERGY\nSURVEY LINE 9",
		Vector2.new(6, 2.6), { Background = SIGN_WHITE, TextColor = NORTHFIELD_BLUE, Height = 2.5 })
end

function RidgeSite.Build(parent: Instance, rng: Random): Model
	local removed = clearForest(parent)
	print(("[RidgeSite] removed %d forest trees and bushes from the vent compound and the survey trail"):format(removed))
	local model = Primitives.Model(parent, "RidgeSite")
	buildFence(model)
	buildFallenTree(model)
	buildGatehouse(model)
	buildLiftHouse(model)
	buildYard(model)
	buildTrail(model, rng)
	return model
end

return RidgeSite
