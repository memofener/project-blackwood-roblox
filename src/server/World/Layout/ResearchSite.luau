--[[
	ResearchSite
	Northfield Energy's Blackwood Research campus north of Route 9 (Phase 8a,
	WorldLayout.ResearchSite). Phase 8a has the outside only; the interior and the
	underground levels are Phase 9 (Chapter 4).

	  - Terrain(): mown grass round the campus and the worn patrol path outside the fence.
	    Run after Industrial.Terrain.
	  - Build(parent, rng): the access road from Route 9, the gate checkpoint (booth, canopy,
	    barrier, locked gate), the 12-stud fence with barbed wire, the main building, Lab B,
	    the car park, the radio mast, floodlights, warning signs and the security cameras.

	The fence cannot be climbed: invisible blockers rise above it to Y = ClimbBlock (so
	nobody gets over from a vehicle roof). The chain-link mesh and the blockers are
	see-through for guards and cameras (CanQuery off); the solid gate is not.

	Security cameras: one Model per WorldLayout.ResearchSite.Cameras entry, tagged
	SecurityCamera. The model's pivot is the camera's turning point; its attributes carry the
	sweep (CameraYaw, CameraSweep, CameraPeriod, CameraPhase, CameraPitch) and the state
	(CameraState, set by SecurityCameraService). "Head" and "Lamp" are built at the base
	yaw; SecurityCameraController turns them on every client from the server time.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Constants = require(Shared.Constants)
local WorldLayout = require(Shared.Data.WorldLayout)
local SecurityConfig = require(Shared.Config.Security)
local Builder = script.Parent.Parent.Builder
local Primitives = require(Builder.Primitives)
local Interactive = require(Builder.Interactive)
local Props = require(Builder.Props)
local Structures = require(Builder.Structures)
local TerrainBuilder = require(Builder.TerrainBuilder)

local Box = Primitives.Box
local M = Enum.Material
local Tags = Constants.Tags
local Attr = Constants.Attributes

local ResearchSite = {}

local site = WorldLayout.ResearchSite
local fence = site.Fence
local access = site.AccessRoad
local route = WorldLayout.Route9

local function rgb(r, g, b)
	return Color3.fromRGB(r, g, b)
end

local ASPHALT = rgb(44, 44, 48)
local STEEL = rgb(118, 122, 126)
local WHITE = rgb(214, 214, 208)
local CONCRETE = rgb(160, 160, 156)
local NORTHFIELD_BLUE = rgb(28, 44, 66)
local MARKING = { CanCollide = false, CastShadow = false, CanQuery = false }
local DECOR = { CanCollide = false, CastShadow = false }

local ROAD_TOP = 0.2
local CLIMB_BLOCK = 26 -- studs above the ground the fence blockers reach
local PATROL_OFFSET = 8 -- the guards walk this far outside the fence (WorldLayout guard routes)

--[[ Terrain --------------------------------------------------------------------------- ]]

function ResearchSite.Terrain()
	TerrainBuilder.Paint(fence.MinX - 14, fence.MaxX + 14, fence.MinZ - 14, fence.MaxZ + 14, M.Grass)
	local minX, maxX = fence.MinX - PATROL_OFFSET, fence.MaxX + PATROL_OFFSET
	local minZ, maxZ = fence.MinZ - PATROL_OFFSET, fence.MaxZ + PATROL_OFFSET
	local corners = {
		Vector3.new(minX, 0, maxZ), Vector3.new(minX, 0, minZ), Vector3.new(maxX, 0, minZ), Vector3.new(maxX, 0, maxZ),
	}
	for index, corner in corners do
		TerrainBuilder.PaintStrip(corner, corners[index % #corners + 1], 3, M.Ground)
	end
	TerrainBuilder.Paint(access.X + access.HalfWidth, access.X + access.HalfWidth + 20, fence.MaxZ, -route.RoadHalfWidth,
		M.Slate)
end

--[[ Pieces ---------------------------------------------------------------------------- ]]

local function slab(parent: Instance, minX: number, maxX: number, minZ: number, maxZ: number, top: number,
	material: Enum.Material, color: Color3)
	return Box(parent, CFrame.new((minX + maxX) / 2, top - 0.5, (minZ + maxZ) / 2), Vector3.new(maxX - minX, 1, maxZ - minZ),
		material, color)
end

-- Plate with text facing `facing` (warning signs on the fence, labels).
local function plate(parent: Instance, position: Vector3, facing: Vector3, text: string, size: Vector2,
	background: Color3, textColor: Color3)
	local part = Box(parent, CFrame.lookAt(position, position + facing), Vector3.new(size.X, size.Y, 0.08),
		M.SmoothPlastic, background, DECOR)
	Primitives.Sign(part, Enum.NormalId.Front, text, { Background = background, TextColor = textColor })
	return part
end

local function downLight(parent: Instance, position: Vector3, range: number, brightness: number)
	local lens = Box(parent, CFrame.new(position), Vector3.new(1.6, 0.15, 1.6), M.SmoothPlastic, rgb(236, 242, 255),
		DECOR)
	Primitives.Tag(lens, Tags.NightLamp)
	local light = Primitives.Light(lens, "SpotLight", {
		Face = Enum.NormalId.Bottom,
		Brightness = brightness,
		Range = range,
		Angle = 110,
		Color = rgb(226, 236, 255),
		Shadows = false,
		Enabled = false,
	})
	Primitives.Tag(light, Tags.NightLight)
	return lens
end

local function buildRoads(parent: Instance)
	local model = Primitives.Model(parent, "Roads")
	local west, eastX = access.X - access.HalfWidth, access.X + access.HalfWidth
	-- from Route 9 through the gate to the main entrance
	slab(model, west, eastX, -150, -route.RoadHalfWidth, ROAD_TOP, M.Asphalt, ASPHALT)
	Box(model, CFrame.new(access.X, ROAD_TOP + 0.02, (fence.MaxZ - route.RoadHalfWidth) / 2),
		Vector3.new(0.3, 0.05, math.abs(fence.MaxZ + route.RoadHalfWidth) - 4), M.SmoothPlastic, rgb(196, 160, 60), MARKING)
	Box(model, CFrame.new(access.X, ROAD_TOP + 0.02, site.BarrierZ + 3), Vector3.new(access.HalfWidth * 2 - 1, 0.05, 0.6),
		M.SmoothPlastic, WHITE, MARKING) -- stop line before the barrier
	-- car park and its lane
	local lot = site.ParkingLot
	slab(model, eastX, lot.MinX, -116, -100, ROAD_TOP, M.Asphalt, ASPHALT)
	slab(model, lot.MinX, lot.MaxX, lot.MinZ, lot.MaxZ, ROAD_TOP, M.Asphalt, ASPHALT)
	for x = lot.MinX + 4, lot.MaxX - 4, 9 do
		for _, row in { { lot.MinZ, lot.MinZ + 13 }, { lot.MaxZ - 13, lot.MaxZ } } do
			Box(model, CFrame.new(x, ROAD_TOP + 0.02, (row[1] + row[2]) / 2), Vector3.new(0.3, 0.05, row[2] - row[1]),
				M.SmoothPlastic, WHITE, MARKING)
		end
	end
	-- walkways: main entrance and Lab B
	local main = site.MainBuilding
	slab(model, main.MinX + 6, main.MaxX - 6, main.MaxZ, main.MaxZ + 8, 0.45, M.Concrete, CONCRETE)
	local lab = site.Lab
	slab(model, lab.MaxX, west, -121, -115, 0.45, M.Concrete, CONCRETE)
	return model
end

local function buildFence(parent: Instance)
	local model = Primitives.Model(parent, "Fence")
	local options = { Height = fence.Height, ClimbBlock = CLIMB_BLOCK }
	local gateHalf = fence.GateWidth / 2
	local sw, se = Vector3.new(fence.MinX, 0, fence.MaxZ), Vector3.new(fence.MaxX, 0, fence.MaxZ)
	local nw, ne = Vector3.new(fence.MinX, 0, fence.MinZ), Vector3.new(fence.MaxX, 0, fence.MinZ)
	Props.ChainLink(model, sw, Vector3.new(fence.GateX - gateHalf, 0, fence.MaxZ), options)
	Props.ChainLink(model, Vector3.new(fence.GateX + gateHalf, 0, fence.MaxZ), se, options)
	Props.ChainLink(model, se, ne, options)
	Props.ChainLink(model, ne, nw, options)
	Props.ChainLink(model, nw, sw, options)

	-- the gate: solid steel frame, locked (explains itself)
	for _, x in { fence.GateX - gateHalf, fence.GateX + gateHalf } do
		Primitives.Post(model, Vector3.new(x, 0, fence.MaxZ), fence.Height + 0.8, 0.9, M.Metal, rgb(70, 74, 78))
	end
	local gate = Box(model, CFrame.new(fence.GateX, (fence.Height - 1) / 2 + 0.3, fence.MaxZ),
		Vector3.new(fence.GateWidth - 1, fence.Height - 1, 0.35), M.DiamondPlate, rgb(96, 100, 104), { Name = "Gate" })
	Interactive.LockedPanel(gate, "locked.research_gate", "obj.research_gate")
	Box(model, CFrame.new(fence.GateX, (fence.Height + CLIMB_BLOCK) / 2, fence.MaxZ),
		Vector3.new(fence.GateWidth, CLIMB_BLOCK - fence.Height, 0.4), M.SmoothPlastic, rgb(0, 0, 0),
		{ Transparency = 1, CanQuery = false, CastShadow = false, Name = "ClimbBlocker" })
	plate(model, Vector3.new(fence.GateX, 6.5, fence.MaxZ + 0.22), Vector3.zAxis,
		"AUTHORIZED PERSONNEL ONLY", Vector2.new(7, 1.6), rgb(236, 236, 230), rgb(160, 30, 26))

	-- warning signs round the fence, facing out
	local warning = "PRIVATE PROPERTY\nNO TRESPASSING\nNORTHFIELD ENERGY"
	for _, data in {
		{ Vector3.new(668, 5, fence.MaxZ + 0.15), Vector3.zAxis },
		{ Vector3.new(784, 5, fence.MaxZ + 0.15), Vector3.zAxis },
		{ Vector3.new(fence.MinX - 0.15, 5, -158), -Vector3.xAxis },
		{ Vector3.new(fence.MaxX + 0.15, 5, -158), Vector3.xAxis },
		{ Vector3.new(726, 5, fence.MinZ - 0.15), -Vector3.zAxis },
	} do
		plate(model, data[1], data[2], warning, Vector2.new(4, 2.6), rgb(236, 236, 230), rgb(150, 30, 26))
	end
	return model
end

local function buildCheckpoint(parent: Instance)
	local model = Primitives.Model(parent, "Checkpoint")
	local booth = site.Booth
	local west = access.X - access.HalfWidth
	local eastX = access.X + access.HalfWidth

	-- booth: windows all round the front, faces the road (west)
	local boothFront = Vector3.new(eastX + 2, 0, booth.Z)
	local boothCFrame = CFrame.lookAt(boothFront, boothFront - Vector3.xAxis)
	Structures.Solid(model, boothCFrame, {
		Name = "GateBooth",
		Width = 8,
		Depth = 7,
		Height = 9,
		Material = M.Concrete,
		Color = rgb(196, 198, 196),
		TrimColor = rgb(60, 64, 70),
		Storefront = true,
		Parapet = 0.6,
		LitChance = 0.7,
		Door = { X = 2.2, Width = 3.4, Glass = true, LockedMessage = "locked.research_booth",
			ObjectText = "obj.research_booth" },
	}, Random.new(1))

	-- canopy over the lane with lights and the company name
	local canopyCenter = Vector3.new(access.X + 2, 10.3, booth.Z)
	Box(model, CFrame.new(canopyCenter), Vector3.new(access.HalfWidth * 2 + 10, 0.8, 14), M.SmoothPlastic, WHITE)
	for _, z in { booth.Z - 6, booth.Z + 6 } do
		Primitives.Post(model, Vector3.new(west - 2, 0, z), 9.9, 0.7, M.Metal, STEEL)
	end
	local fascia = Box(model, CFrame.lookAt(canopyCenter + Vector3.new(0, 0, 7.1), canopyCenter + Vector3.new(0, 0, 8)),
		Vector3.new(access.HalfWidth * 2 + 10, 1.6, 0.2), M.SmoothPlastic, NORTHFIELD_BLUE, DECOR)
	Primitives.Sign(fascia, Enum.NormalId.Front, "NORTHFIELD ENERGY · BLACKWOOD RESEARCH", {
		Background = NORTHFIELD_BLUE, TextColor = rgb(214, 230, 250), Glow = true,
	})
	for _, x in { access.X - 3.5, access.X + 3.5 } do
		downLight(model, Vector3.new(x, 9.82, booth.Z), 22, 1.8)
	end

	-- the boom barrier (red and white), post beside the booth
	local postX = eastX + 1.4
	local barrierZ = site.BarrierZ
	Box(model, CFrame.new(postX, 1.9, barrierZ), Vector3.new(1, 3.8, 1), M.Metal, rgb(214, 180, 40))
	local segments = 7
	local armLength = postX - 0.5 - (west - 0.5)
	for index = 0, segments - 1 do
		local length = armLength / segments
		local x = postX - 0.5 - length * (index + 0.5)
		Box(model, CFrame.new(x, 3.4, barrierZ), Vector3.new(length, 0.35, 0.35), M.SmoothPlastic,
			if index % 2 == 0 then rgb(200, 36, 30) else WHITE, { Name = "Barrier" })
	end

	-- turn-off sign on Route 9
	local signPosition = Vector3.new(eastX + 21, 0, -route.RoadHalfWidth - 8)
	Props.PostSign(model, CFrame.lookAt(signPosition, signPosition + Vector3.zAxis),
		"BLACKWOOD RESEARCH\nNORTHFIELD ENERGY\nNO PUBLIC ACCESS", Vector2.new(10, 4.4), {
			Background = NORTHFIELD_BLUE, TextColor = rgb(214, 230, 250), Height = 4,
		})
	return model
end

local function buildBuildings(parent: Instance, rng: Random)
	local model = Primitives.Model(parent, "Buildings")

	-- main building: three storeys, glass entrance where the access road arrives
	local main = site.MainBuilding
	local mainCenterX = (main.MinX + main.MaxX) / 2
	local mainFront = Vector3.new(mainCenterX, 0, main.MaxZ)
	local mainCFrame = CFrame.lookAt(mainFront, mainFront + Vector3.zAxis)
	local building = Structures.Solid(model, mainCFrame, {
		Name = "MainBuilding",
		Width = main.MaxX - main.MinX,
		Depth = main.MaxZ - main.MinZ,
		Height = main.Height,
		Floors = 3,
		Material = M.Concrete,
		Color = rgb(188, 190, 188),
		TrimColor = rgb(52, 58, 66),
		Parapet = 2,
		SideWindows = true,
		LitChance = 0.3,
		-- local +X is world -X here (the front faces south)
		Door = { X = mainCenterX - access.X, Width = 8, Height = 9, Glass = true,
			LockedMessage = "locked.research_building", ObjectText = "obj.research_entrance" },
		Sign = { Text = "BLACKWOOD RESEARCH", Width = 44, Height = 4, Y = main.Height + 4,
			Background = NORTHFIELD_BLUE, TextColor = rgb(220, 236, 255), Glow = true },
	}, rng)
	for _, x in { -18, 18 } do
		Box(building, mainCFrame * CFrame.new(x, main.Height + 1, 0.6), Vector3.new(0.5, 6, 0.5), M.Metal, STEEL)
	end
	-- rooftop units and a dish
	local roofY = main.Height
	for index = 1, 4 do
		local x = main.MinX + 18 + (index - 1) * 24
		Box(building, CFrame.new(x, roofY + 1.6, (main.MinZ + main.MaxZ) / 2 - 8), Vector3.new(8, 3.2, 6), M.Metal,
			rgb(150, 152, 150))
	end
	Primitives.Ellipsoid(building, CFrame.new(main.MaxX - 12, roofY + 4, main.MinZ + 12) * CFrame.Angles(0.6, 0.4, 0),
		Vector3.new(7, 1.2, 7), M.SmoothPlastic, rgb(220, 222, 220))

	-- Lab B: one storey, faces the access road (east)
	local lab = site.Lab
	local labFront = Vector3.new(lab.MaxX, 0, (lab.MinZ + lab.MaxZ) / 2)
	local labModel = Structures.Solid(model, CFrame.lookAt(labFront, labFront + Vector3.xAxis), {
		Name = "LabB",
		Width = lab.MaxZ - lab.MinZ,
		Depth = lab.MaxX - lab.MinX,
		Height = lab.Height,
		Material = M.Concrete,
		Color = rgb(170, 174, 176),
		TrimColor = rgb(52, 58, 66),
		WindowsPerFloor = 3,
		LitChance = 0.2,
		Door = { X = 0, Width = 5, Glass = true, LockedMessage = "locked.research_building", ObjectText = "obj.research_lab" },
		Sign = { Text = "LAB B", Width = 8, Height = 1.6, Y = 11.4, Background = NORTHFIELD_BLUE,
			TextColor = rgb(220, 236, 255) },
	}, rng)
	for index = 1, 3 do
		Primitives.Post(labModel, Vector3.new(lab.MinX + 8 + (index - 1) * 11, lab.Height, lab.MinZ + 8), 5, 1.4, M.Metal,
			rgb(140, 142, 140), { Name = "Exhaust" })
	end

	-- parked staff cars
	local lot = site.ParkingLot
	for _, data in {
		{ lot.MinX + 17.5, lot.MinZ + 7, -1, rgb(210, 212, 214), nil },
		{ lot.MinX + 44.5, lot.MinZ + 7, -1, rgb(40, 44, 52), "Pickup" },
		{ lot.MinX + 26.5, lot.MaxZ - 7, 1, rgb(150, 154, 160), nil },
	} do
		local position = Vector3.new(data[1], ROAD_TOP, data[2])
		Props.ParkedCar(model, CFrame.lookAt(position, position + Vector3.new(0, 0, data[3])), data[4], data[5])
	end

	-- street lights along the inner road (arm over the road, east)
	for _, z in { -96, -132 } do
		local position = Vector3.new(access.X - access.HalfWidth - 2, 0, z)
		Props.StreetLight(model, CFrame.lookAt(position, position + Vector3.xAxis))
	end
	return model
end

-- Lattice radio mast with a red beacon (seen from town over the trees).
local function buildMast(parent: Instance, base: Vector3)
	local model = Primitives.Model(parent, "RadioMast")
	local height = 64
	local bottomHalf, topHalf = 3.2, 0.8
	local corners = { Vector3.new(-1, 0, -1), Vector3.new(1, 0, -1), Vector3.new(1, 0, 1), Vector3.new(-1, 0, 1) }
	local function at(corner: Vector3, y: number): Vector3
		local half = bottomHalf + (topHalf - bottomHalf) * (y / height)
		return base + Vector3.new(corner.X * half, y, corner.Z * half)
	end
	for index, corner in corners do
		Primitives.Span(model, at(corner, 0), at(corner, height), 0.4, M.Metal, rgb(200, 60, 44))
		local nextCorner = corners[index % #corners + 1]
		for y = 8, height - 8, 16 do
			Primitives.Span(model, at(corner, y), at(nextCorner, y + 8), 0.18, M.Metal, STEEL, DECOR)
		end
	end
	local beacon = Box(model, CFrame.new(base + Vector3.new(0, height + 0.6, 0)), Vector3.new(1, 1, 1), M.Neon,
		rgb(255, 40, 30), DECOR)
	beacon:SetAttribute(Attr.BlinkPeriod, 2.4)
	Primitives.Tag(beacon, Tags.BlinkLight)
	local light = Primitives.Light(beacon, "PointLight", { Brightness = 2, Range = 18, Color = rgb(255, 40, 30), Shadows = false })
	light:SetAttribute(Attr.BlinkPeriod, 2.4)
	Primitives.Tag(light, Tags.BlinkLight)
	return model
end

local function buildFloodlights(parent: Instance)
	local folder = Primitives.Folder(parent, "Floodlights")
	local gate = site.LitAreas[1].Position
	Props.Floodlight(folder, Vector3.new(access.X - access.HalfWidth - 7, 0, site.BarrierZ - 8), gate)
	-- the corners, from just inside the fence, aimed out over the corner
	for _, corner in { Vector3.new(fence.MinX, 0, fence.MaxZ), Vector3.new(fence.MaxX, 0, fence.MaxZ),
		Vector3.new(fence.MinX, 0, fence.MinZ), Vector3.new(fence.MaxX, 0, fence.MinZ) } do
		local inward = Vector3.new(if corner.X < fence.GateX then 1 else -1, 0, if corner.Z > -150 then -1 else 1)
		Props.Floodlight(folder, corner + inward * 4, corner - inward * 6)
	end
	return folder
end

-- One security camera on its pole (see the header for the attributes).
local function buildCamera(parent: Instance, data, index: number): Model
	local model = Primitives.Model(parent, ("SecurityCamera_%d"):format(index))
	local position: Vector3 = data.Position
	local ground = Vector3.new(position.X, 0, position.Z)
	Primitives.Post(model, ground, position.Y - 0.5, 0.45, M.Metal, STEEL, { Name = "Pole" })
	Box(model, CFrame.new(position - Vector3.new(0, 0.35, 0)), Vector3.new(0.7, 0.3, 0.7), M.Metal, rgb(60, 62, 64),
		{ Name = "Mount" })
	local look = CFrame.new(position) * CFrame.Angles(0, math.rad(data.Yaw), 0) * CFrame.Angles(math.rad(data.Pitch), 0, 0)
	Box(model, look * CFrame.new(0, 0, -0.7), Vector3.new(0.9, 0.8, 2), M.SmoothPlastic, rgb(214, 216, 212),
		{ Name = "Head", CanCollide = false })
	Box(model, look * CFrame.new(0, 0.5, -1.4), Vector3.new(0.24, 0.24, 0.24), M.Neon, SecurityConfig.Colors.Off,
		{ Name = "Lamp", CanCollide = false, CastShadow = false, CanQuery = false })
	model.WorldPivot = CFrame.new(position)
	-- streams to clients as a whole: the controller always finds Head and Lamp
	model.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
	model:SetAttribute(Attr.CameraYaw, data.Yaw)
	model:SetAttribute(Attr.CameraPitch, data.Pitch)
	model:SetAttribute(Attr.CameraSweep, data.Sweep)
	model:SetAttribute(Attr.CameraPeriod, data.Period)
	model:SetAttribute(Attr.CameraPhase, data.Phase)
	model:SetAttribute(Attr.CameraState, "Off")
	Primitives.Tag(model, Tags.SecurityCamera)
	return model
end

--[[ Entry point ----------------------------------------------------------------------- ]]

function ResearchSite.Build(parent: Instance, rng: Random)
	local folder = Primitives.Folder(parent, "ResearchSite")
	buildRoads(folder)
	buildFence(folder)
	buildCheckpoint(folder)
	buildBuildings(folder, rng)
	buildMast(folder, Vector3.new(fence.MaxX - 14, 0, fence.MinZ + 14))
	buildFloodlights(folder)
	local cameras = Primitives.Folder(folder, "SecurityCameras")
	for index, data in site.Cameras do
		buildCamera(cameras, data, index)
	end
	return folder
end

return ResearchSite
