--[[
	Downtown
	Main Street's buildings. Millie's Diner and the Corner Mart are enterable, and since
	Phase 9a the Blackwood Gazette too (locked until Chapter 2); the rest are solid façades
	with locked, interactive doors. The gas station and the parking lot complete the strip,
	Officer Cole's patrol car stands in front of the police department.

	Building-local coordinates follow Structures (origin = front-wall centre at sidewalk
	level, +Z = into the building, X = width).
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

local Box = Primitives.Box
local M = Enum.Material
local DECOR = { CanCollide = false, CastShadow = false }

local Downtown = {}

local function rgb(r, g, b)
	return Color3.fromRGB(r, g, b)
end

local SIDEWALK_TOP = 0.8
local Lots = WorldLayout.Lots

local function lotFrame(lot): (CFrame, number, number)
	return WorldLayout.LotCFrame(lot) * CFrame.new(0, SIDEWALK_TOP, 0), lot.MaxX - lot.MinX, lot.Depth
end

local function point(cf: CFrame, x: number, y: number, z: number): Vector3
	return cf:PointToWorldSpace(Vector3.new(x, y, z))
end

--[[ Millie's Diner (enterable) -------------------------------------------------------- ]]

local function buildDiner(parent: Instance, rng: Random)
	local cf, width, depth = lotFrame(Lots.Diner)
	local building = Structures.Enterable(parent, cf, {
		Name = "MilliesDiner",
		Width = width,
		Depth = depth,
		Height = 13,
		FloorTop = 0.2,
		WallMaterial = M.Brick,
		WallColor = rgb(132, 62, 50),
		TrimColor = rgb(226, 220, 204),
		FloorMaterial = M.Marble,
		FloorColor = rgb(214, 210, 200),
		CeilingColor = rgb(222, 214, 196),
		Roof = "Flat",
		GlassTransparency = 0.45,
		Openings = {
			Front = {
				{ X = -6, Y = 0, Width = 5, Height = 8.5, Kind = "Door" },
				{ X = -15.5, Y = 2.5, Width = 9, Height = 6.5, Kind = "Window" },
				{ X = 6, Y = 2.5, Width = 10, Height = 6.5, Kind = "Window" },
				{ X = 17, Y = 2.5, Width = 7, Height = 6.5, Kind = "Window" },
			},
			Back = {
				{ X = -12, Y = 0, Width = 4, Height = 8, Kind = "Door" }, -- building x = 12
				{ X = 10, Y = 4, Width = 4, Height = 3, Kind = "Window" },
			},
			Left = { { X = 4, Y = 3, Width = 6, Height = 5, Kind = "Window" } },
			Right = { { X = -4, Y = 3, Width = 6, Height = 5, Kind = "Window" } },
		},
	}, rng)
	local model = building.Model
	local floor = building.FloorTop
	local ceiling = building.WallTop - 0.4

	Interactive.Door(model, building.DoorFrames.Front[1], 5, 8.5, {
		Locked = false, Glass = true, Color = rgb(120, 40, 34), ObjectText = "Millie's Diner",
	})
	Interactive.Door(model, building.DoorFrames.Back[1], 4, 8, {
		Locked = true, LockedMessage = "locked.diner_back", ObjectText = "obj.back_door",
	})

	Structures.FacadeSign(model, cf, {
		Text = "MILLIE'S DINER", Width = 26, Height = 3, Y = 11.2,
		Font = Enum.Font.GothamBlack, TextColor = rgb(255, 96, 84), Background = rgb(24, 22, 24), Glow = true,
	})
	local openSign = Box(model, cf * CFrame.new(17, floor + 6.5, 1.3), Vector3.new(3, 1.1, 0.1), M.SmoothPlastic,
		rgb(16, 16, 16), { CanCollide = false })
	Primitives.Sign(openSign, Enum.NormalId.Front, "OPEN", {
		Font = Enum.Font.GothamBold, TextColor = rgb(255, 70, 60), Background = rgb(16, 16, 16), Glow = true,
	})

	-- counter, stools, kitchen partition
	Props.Counter(model, cf * CFrame.new(2, floor, 22), 24, rgb(196, 70, 60))
	for x = -8, 12, 4 do
		Props.Stool(model, cf * CFrame.new(x, floor, 19.4))
	end
	Structures.Partition(model, cf, floor, 13, Vector2.new(-21, 26), Vector2.new(21, 26),
		{ { X = -16, Y = 0, Width = 4, Height = 8, Kind = "Door" } }, rgb(216, 206, 186))
	Props.Stove(model, cf * CFrame.new(4, floor, 31.5) * CFrame.Angles(0, math.pi, 0))
	Props.Fridge(model, cf * CFrame.new(18.5, floor, 30) * CFrame.Angles(0, math.pi / 2, 0))
	Props.Shelf(model, cf * CFrame.new(-6, floor, 32.6) * CFrame.Angles(0, math.pi, 0), 10, rng)

	-- booths along the front windows
	for _, x in { -15.5, 6, 16.5 } do
		Props.Booth(model, cf * CFrame.new(x, floor, 8), rgb(150, 36, 34))
	end

	-- lights: warm, one of them dying
	Props.CeilingLight(model, point(cf, -12, ceiling, 10), { Brightness = 1.1, Range = 22 })
	Props.CeilingLight(model, point(cf, 6, ceiling, 10), { Brightness = 1.1, Range = 22, Shadows = false })
	Props.CeilingLight(model, point(cf, 2, ceiling, 20), { Brightness = 1, Range = 20, Flicker = true })
	Props.CeilingLight(model, point(cf, 0, ceiling, 30), { Brightness = 0.7, Range = 14, Shadows = false })

	-- story documents
	Interactive.Readable(Props.Paper(model, cf * CFrame.new(-6, floor + 3.4, 21.6), rgb(244, 240, 226)),
		"diner_notice")
	Interactive.Readable(Props.Paper(model, cf * CFrame.new(6.5, floor + 2.6, 8), rgb(214, 208, 190)),
		"gazette_blackout", "prompt.read_newspaper")
end

--[[ Corner Mart (enterable) ----------------------------------------------------------- ]]

local function buildCornerMart(parent: Instance, rng: Random)
	local cf, width, depth = lotFrame(Lots.CornerMart)
	local building = Structures.Enterable(parent, cf, {
		Name = "CornerMart",
		Width = width,
		Depth = depth,
		Height = 12,
		FloorTop = 0.2,
		WallMaterial = M.Concrete,
		WallColor = rgb(176, 170, 158),
		TrimColor = rgb(52, 92, 120),
		FloorMaterial = M.SmoothPlastic,
		FloorColor = rgb(196, 194, 186),
		CeilingColor = rgb(226, 226, 222),
		Roof = "Flat",
		GlassTransparency = 0.5,
		Openings = {
			Front = {
				{ X = 8, Y = 0, Width = 5, Height = 8.5, Kind = "Door" },
				{ X = -9, Y = 2, Width = 16, Height = 6.5, Kind = "Window" },
				{ X = 16.5, Y = 2, Width = 6, Height = 6.5, Kind = "Window" },
			},
			Back = { { X = 10, Y = 0, Width = 4, Height = 8, Kind = "Door" } },
		},
	}, rng)
	local model = building.Model
	local floor = building.FloorTop
	local ceiling = building.WallTop - 0.4

	Interactive.Door(model, building.DoorFrames.Front[1], 5, 8.5, {
		Locked = false, Glass = true, Color = rgb(60, 66, 70), ObjectText = "Corner Mart",
	})
	Interactive.Door(model, building.DoorFrames.Back[1], 4, 8, {
		Locked = true, LockedMessage = "locked.mart_back", ObjectText = "obj.back_door",
	})
	Structures.FacadeSign(model, cf, {
		Text = "CORNER MART", Width = 24, Height = 2.6, Y = 10.4,
		Font = Enum.Font.GothamBold, TextColor = rgb(214, 240, 255), Background = rgb(30, 58, 84), Glow = true,
	})

	-- aisles
	for _, x in { -15, -8, -1 } do
		Props.Shelf(model, cf * CFrame.new(x, floor, 17) * CFrame.Angles(0, math.pi / 2, 0), 16, rng)
	end
	-- glowing drinks coolers along the back wall
	Box(model, cf * CFrame.new(-6, floor + 3.5, depth - 2.2), Vector3.new(26, 7, 2.2), M.Metal, rgb(70, 74, 78))
	local cooler = Box(model, cf * CFrame.new(-6, floor + 3.6, depth - 3.35), Vector3.new(25, 6, 0.1), M.Neon,
		rgb(196, 226, 250), { CanCollide = false, CastShadow = false })
	Primitives.Light(cooler, "SurfaceLight", {
		Face = Enum.NormalId.Front, Brightness = 0.9, Range = 12, Angle = 120, -- faces into the store
		Color = rgb(200, 226, 255), Shadows = false,
	})

	-- checkout counter by the door, with a battery pack on it
	Props.Counter(model, cf * CFrame.new(15.5, floor, 13) * CFrame.Angles(0, math.pi / 2, 0), 9, rgb(60, 64, 70))
	Box(model, cf * CFrame.new(15.5, floor + 4, 15), Vector3.new(1.6, 1.2, 1.4), M.SmoothPlastic, rgb(40, 40, 44))
	Interactive.Pickup(Props.BatteryPack(model, cf * CFrame.new(15.2, floor + 3.4, 11)), "battery", 2, "obj.batteries")
	Interactive.Pickup(Props.Bandage(model, cf * CFrame.new(15.2, floor + 3.4, 16.8)), "bandage", 1, "item.bandage")

	for _, position in {
		Vector3.new(-12, ceiling, 8), Vector3.new(4, ceiling, 8), Vector3.new(-12, ceiling, 24), Vector3.new(4, ceiling, 24),
	} do
		local flicker = position.X > 0 and position.Z > 20
		Props.CeilingLight(model, point(cf, position.X, position.Y, position.Z), {
			Brightness = 1.2, Range = 20, Color = rgb(226, 238, 255), BulbColor = rgb(236, 244, 255),
			Shadows = false, Flicker = flicker,
		})
	end
end

--[[ The Blackwood Gazette (enterable, Phase 9a) ----------------------------------------- ]]

-- Front office with Dana Whitlock's desk; the archive behind a locked door (StoryProp
-- "GazetteArchiveDoor", Dana unlocks it in Chapter 2). The front door is the StoryProp
-- "GazetteDoor": locked until Chapter 2. North-side lot: world X = -54 - x,
-- world Z = -32 - z.
local function buildGazette(parent: Instance, rng: Random)
	local interior = WorldLayout.GazetteInterior
	local cf, width, depth = lotFrame(Lots.Gazette)
	local paper = rgb(92, 60, 52)
	local trim = rgb(214, 206, 188)
	local building = Structures.Enterable(parent, cf, {
		Name = "BlackwoodGazette",
		Width = width,
		Depth = depth,
		Height = interior.Height,
		FloorTop = interior.FloorTop,
		WallMaterial = M.Brick,
		WallColor = paper,
		TrimColor = trim,
		FloorMaterial = M.WoodPlanks,
		FloorColor = rgb(110, 84, 62),
		CeilingColor = rgb(214, 208, 194),
		Roof = "Flat",
		GlassTransparency = 0.55,
		Openings = {
			Front = {
				{ X = -9, Y = 0, Width = 5, Height = 8.5, Kind = "Door" },
				{ X = 4.5, Y = 2.5, Width = 15, Height = 5.5, Kind = "Window" },
			},
			Left = { { X = -9, Y = 3, Width = 5, Height = 4, Kind = "Window" } }, -- archive (z 24)
		},
	}, rng)
	local model = building.Model
	local floor = building.FloorTop
	local ceiling = building.WallTop - 0.4

	-- the second storey (offices nobody uses any more): a shell on top of the ground floor
	local upperBottom = building.WallTop + 0.5
	local upperTop = 24
	Box(model, cf * CFrame.new(0, (upperBottom + upperTop) / 2, depth / 2),
		Vector3.new(width, upperTop - upperBottom, depth), M.Brick, paper)
	for index = 1, 3 do
		local x = -width / 2 + width * (index - 0.5) / 3
		Structures.DecorWindow(model, cf, x, upperBottom + 6, 4, 5, trim, index == 2 and rng:NextNumber() < 0.5)
	end
	Structures.FlatRoof(model, cf, width, depth, upperTop, paper, 2.5, trim, rng)

	local door = Interactive.Door(model, building.DoorFrames.Front[1], 5, 8.5, {
		Locked = true, LockedMessage = "locked.gazette", Glass = true, Color = rgb(40, 34, 30),
		ObjectText = "Blackwood Gazette",
	})
	Interactive.StoryProp(door, "GazetteDoor")
	Structures.FacadeSign(model, cf, {
		Text = "THE BLACKWOOD GAZETTE", Width = 26, Height = 2.4, Y = 10.4, Font = Enum.Font.Garamond,
		TextColor = rgb(232, 226, 210), Background = rgb(20, 20, 22),
	})

	-- front office: Dana's desk facing the door, two empty desks, filing cabinets
	local dana = interior.DanaSpot
	Props.Table(model, cf * CFrame.new(dana.X, floor, dana.Z - 2.5), Vector3.new(6, 2.8, 3), rgb(120, 92, 64))
	Box(model, cf * CFrame.new(dana.X + 1.4, floor + 3.7, dana.Z - 2.2), Vector3.new(1.8, 1.6, 1.4), M.SmoothPlastic,
		rgb(206, 200, 186))
	Box(model, cf * CFrame.new(dana.X - 1.2, floor + 2.95, dana.Z - 3), Vector3.new(1.6, 0.3, 1.2), M.SmoothPlastic,
		rgb(236, 232, 220), DECOR)
	Props.Chair(model, cf * CFrame.new(dana.X, floor, dana.Z + 1.8))
	for _, x in { -6, -12 } do
		Props.Table(model, cf * CFrame.new(x, floor, 14), Vector3.new(5, 2.8, 3), rgb(120, 92, 64))
		Props.Chair(model, cf * CFrame.new(x, floor, 16.2))
	end
	for index = 0, 2 do
		Box(model, cf * CFrame.new(14.6, floor + 2.3, 4 + index * 2.6), Vector3.new(1.8, 4.6, 2.4), M.Metal,
			rgb(120, 124, 120))
	end
	-- the corkboard with clippings behind the empty desks
	local board = Box(model, cf * CFrame.new(-15.4, floor + 5.5, 12) * CFrame.Angles(0, -math.pi / 2, 0),
		Vector3.new(7, 3.6, 0.2), M.Fabric, rgb(150, 112, 74))
	board.Name = "Corkboard"
	for index = 0, 5 do
		Box(model, board.CFrame * CFrame.new(-2.6 + (index % 3) * 2.3, if index < 3 then 0.8 else -0.8, -0.12),
			Vector3.new(1.4, 1.1, 0.04), M.SmoothPlastic, rgb(232, 226, 206), DECOR)
	end
	Props.CeilingLight(model, point(cf, 6, ceiling, 8), { Brightness = 0.9, Range = 18 })
	Props.CeilingLight(model, point(cf, -8, ceiling, 12), { Brightness = 0.7, Range = 16, Shadows = false })

	-- the archive behind its locked door
	local wallZ = interior.ArchiveWallZ
	local frames = Structures.Partition(model, cf, floor, interior.Height, Vector2.new(-15.5, wallZ),
		Vector2.new(15.5, wallZ), { { X = -10, Y = 0, Width = 4, Height = 8, Kind = "Door" } }, rgb(200, 190, 170))
	local archiveDoor = Interactive.Door(model, frames[1], 4, 8, {
		Locked = true, LockedMessage = "locked.gazette_archive", ObjectText = "obj.gazette_archive",
	})
	Interactive.StoryProp(archiveDoor, "GazetteArchiveDoor")
	for index = 0, 5 do
		Box(model, cf * CFrame.new(-1 + index * 2.6, floor + 2.3, depth - 2.2), Vector3.new(2.4, 4.6, 2.2), M.Metal,
			rgb(110, 116, 112))
	end
	Props.Bookshelf(model, cf * CFrame.new(-13.6, floor, depth - 1.7), rng)
	Props.Bookshelf(model, cf * CFrame.new(-9.4, floor, depth - 1.7), rng)
	Props.Table(model, cf * CFrame.new(-2, floor, 23.5), Vector3.new(7, 2.8, 3.5), rgb(108, 82, 58))
	Props.Chair(model, cf * CFrame.new(-2, floor, 26))
	Interactive.Readable(Props.Paper(model, cf * CFrame.new(-4, floor + 2.8, 23.4), rgb(222, 214, 190)),
		"gazette_archive", "prompt.read_newspaper")
	Interactive.Readable(Props.Paper(model, cf * CFrame.new(0.4, floor + 2.8, 23.6), rgb(236, 232, 214)),
		"northfield_memo")
	Props.CeilingLight(model, point(cf, -2, ceiling, 24), { Brightness = 0.7, Range = 14, Flicker = true })
end

--[[ Officer Cole's patrol car (Phase 9a) ----------------------------------------------- ]]

local function buildPoliceCruiser(parent: Instance)
	local spot = WorldLayout.PoliceCruiser
	local base = CFrame.lookAt(spot.Position, spot.Position + spot.Facing)
	local car = Props.ParkedCar(parent, base, rgb(226, 228, 230))
	car.Name = "PoliceCruiser"
	-- light bar (dark: parked) and the doors' lettering
	Box(car, base * CFrame.new(0, 5.25, 0.6), Vector3.new(4.6, 0.4, 1), M.SmoothPlastic, rgb(40, 40, 44))
	for _, data in { { -1.15, rgb(150, 30, 30) }, { 1.15, rgb(30, 50, 150) } } do
		Box(car, base * CFrame.new(data[1], 5.5, 0.6), Vector3.new(2, 0.3, 0.8), M.Glass, data[2],
			{ Transparency = 0.2, CanCollide = false, CastShadow = false })
	end
	for _, side in { -1, 1 } do
		local plate = Box(car, base * CFrame.new(side * 3.22, 2.2, 0.6) * CFrame.Angles(0, -side * math.pi / 2, 0),
			Vector3.new(5, 1.2, 0.05), M.SmoothPlastic, rgb(226, 228, 230), DECOR)
		Primitives.Sign(plate, Enum.NormalId.Front, "POLICE", {
			Font = Enum.Font.GothamBlack, TextColor = rgb(24, 34, 70), Background = rgb(226, 228, 230),
		})
	end
end

--[[ Solid storefronts ----------------------------------------------------------------- ]]

local SOLID_BUILDINGS = {
	{
		Lot = "PoliceStation", Height = 24, Floors = 2, Material = M.Concrete, Color = rgb(168, 158, 138),
		TrimColor = rgb(214, 208, 192), LitChance = 0.35, SideWindows = true,
		Door = { Width = 6, Height = 9, LockedMessage = "locked.police",
			ObjectText = "obj.police", Glass = true },
		Sign = { Text = "BLACKWOOD POLICE DEPARTMENT", Width = 40, Height = 2.6, Y = 10.5,
			Font = Enum.Font.Garamond, TextColor = rgb(222, 196, 120), Background = rgb(28, 32, 40) },
	},
	{
		Lot = "Hardware", Height = 14, Material = M.Brick, Color = rgb(120, 66, 52), Storefront = true,
		Door = { X = 8, LockedMessage = "locked.hardware", ObjectText = "Pine Hardware" },
		Sign = { Text = "PINE HARDWARE", Width = 22, Height = 2.4, Y = 12, TextColor = rgb(236, 228, 200),
			Background = rgb(40, 66, 44) },
		Awning = rgb(46, 84, 56),
	},
	{
		Lot = "Pharmacy", Height = 14, Material = M.Concrete, Color = rgb(190, 186, 176), Storefront = true,
		Door = { X = -10, LockedMessage = "locked.pharmacy",
			ObjectText = "obj.pharmacy", Glass = true },
		Sign = { Text = "PHARMACY", Width = 20, Height = 2.4, Y = 12, TextColor = rgb(120, 220, 140),
			Background = rgb(22, 30, 26), Glow = true },
	},
	{
		Lot = "ForLease", Height = 13, Material = M.Brick, Color = rgb(104, 92, 84), Storefront = true, LitChance = 0,
		Door = { LockedMessage = "locked.vacant", ObjectText = "obj.vacant_shop" },
		Sign = { Text = "FOR LEASE - CALL 555-0198", Width = 18, Height = 1.6, Y = 11.4, TextColor = rgb(30, 30, 30),
			Background = rgb(226, 220, 204) },
	},
	{
		Lot = "Tavern", Height = 15, Material = M.Brick, Color = rgb(70, 52, 46), LitChance = 0.1,
		Door = { X = 12, LockedMessage = "locked.tavern", ObjectText = "The Hollow Oak" },
		Sign = { Text = "THE HOLLOW OAK", Width = 22, Height = 2.6, Y = 12.2, Font = Enum.Font.Garamond,
			TextColor = rgb(255, 186, 96), Background = rgb(26, 20, 16), Glow = true },
		Awning = rgb(70, 30, 28),
	},
	{
		Lot = "Laundromat", Height = 13, Material = M.Concrete, Color = rgb(150, 160, 168), Storefront = true,
		LitChance = 0.7,
		Door = { X = 10, LockedMessage = "locked.laundromat", ObjectText = "obj.laundromat",
			Glass = true },
		Sign = { Text = "SUDS LAUNDROMAT", Width = 22, Height = 2.2, Y = 11, TextColor = rgb(140, 200, 255),
			Background = rgb(20, 28, 40), Glow = true },
	},
	{
		Lot = "Bank", Height = 22, Floors = 2, Material = M.Concrete, Color = rgb(196, 192, 182), LitChance = 0.05,
		Door = { Width = 6, Height = 9, LockedMessage = "locked.bank",
			ObjectText = "First Bank of Blackwood", Glass = true },
		Sign = { Text = "FIRST BANK OF BLACKWOOD", Width = 30, Height = 2.2, Y = 10.4, Font = Enum.Font.Garamond,
			TextColor = rgb(40, 40, 44), Background = rgb(214, 210, 198) },
	},
	{
		Lot = "VideoStore", Height = 14, Material = M.Brick, Color = rgb(84, 70, 92), Storefront = true, LitChance = 0,
		Door = { X = -10, LockedMessage = "locked.video",
			ObjectText = "Video World" },
		Sign = { Text = "VIDEO WORLD", Width = 20, Height = 2.6, Y = 12, Font = Enum.Font.GothamBlack,
			TextColor = rgb(255, 120, 200), Background = rgb(28, 20, 32) },
	},
}

local function buildSolidStorefronts(parent: Instance, rng: Random)
	for _, entry in SOLID_BUILDINGS do
		local cf, width, depth = lotFrame(Lots[entry.Lot])
		Structures.Solid(parent, cf, {
			Name = entry.Lot,
			Width = width,
			Depth = depth,
			Height = entry.Height,
			Floors = entry.Floors or 1,
			Material = entry.Material,
			Color = entry.Color,
			TrimColor = entry.TrimColor,
			Roof = "Flat",
			Door = entry.Door,
			Storefront = entry.Storefront,
			Sign = entry.Sign,
			Awning = entry.Awning,
			LitChance = entry.LitChance,
			SideWindows = entry.SideWindows,
		}, rng)
	end

	-- flagpole in front of the police station
	local police = Lots.PoliceStation
	local flagBase = Vector3.new((police.MinX + police.MaxX) / 2 + 22, SIDEWALK_TOP, -WorldLayout.MainStreet.RoadHalfWidth - 11)
	Primitives.Post(parent, flagBase, 30, 0.4, M.Metal, rgb(170, 170, 170))
	Box(parent, CFrame.new(flagBase + Vector3.new(2.6, 27, 0)), Vector3.new(5, 3, 0.1), M.Fabric, rgb(32, 44, 88),
		{ CanCollide = false })

	-- missing poster board between the diner and the Gazette
	local board = Vector3.new(-76, SIDEWALK_TOP, -WorldLayout.MainStreet.RoadHalfWidth - 11.5)
	Props.BulletinBoard(parent, CFrame.lookAt(board, board + Vector3.new(0, 0, 1)), "missing_clara")
end

--[[ Northway gas station -------------------------------------------------------------- ]]

local function buildGasStation(parent: Instance, rng: Random)
	local model = Primitives.Model(parent, "NorthwayGas")
	local center = WorldLayout.GasStation.Center
	local front = WorldLayout.MainStreet.RoadHalfWidth + WorldLayout.MainStreet.SidewalkWidth

	-- concrete apron
	Box(model, CFrame.new(center.X, 0, (front + 112) / 2), Vector3.new(88, 1, 112 - front), M.Concrete, rgb(118, 116, 110))

	-- canopy
	local canopyCenter = Vector3.new(center.X, 16.8, center.Z - 12)
	local canopy = Box(model, CFrame.new(canopyCenter), Vector3.new(44, 1.6, 26), M.Metal, rgb(206, 206, 202))
	Box(model, CFrame.new(canopyCenter + Vector3.new(0, 0.2, 0)), Vector3.new(44.6, 2.6, 26.6), M.SmoothPlastic,
		rgb(32, 62, 124), { CanCollide = false })
	local fascia = Box(model, CFrame.new(canopyCenter + Vector3.new(0, 0.2, -13.4)), Vector3.new(30, 2.4, 0.2),
		M.SmoothPlastic, rgb(32, 62, 124), { CanCollide = false })
	Primitives.Sign(fascia, Enum.NormalId.Front, "NORTHWAY", {
		Font = Enum.Font.GothamBlack, TextColor = rgb(236, 242, 255), Background = rgb(32, 62, 124), Glow = true,
	})
	local canopyLight = Primitives.Light(canopy, "SurfaceLight", {
		Face = Enum.NormalId.Bottom, Brightness = 2.2, Range = 24, Angle = 150,
		Color = rgb(226, 238, 255), Shadows = true, Enabled = false,
	})
	Primitives.Tag(canopyLight, Constants.Tags.NightLight)
	for _, offset in { Vector3.new(-10, 0, -6), Vector3.new(10, 0, -6), Vector3.new(-10, 0, 6), Vector3.new(10, 0, 6) } do
		local panel = Box(model, CFrame.new(canopyCenter + offset - Vector3.new(0, 0.85, 0)), Vector3.new(6, 0.1, 2.4),
			M.SmoothPlastic, rgb(236, 244, 255), { CanCollide = false, CastShadow = false })
		Primitives.Tag(panel, Constants.Tags.NightLamp)
	end
	for _, offset in { Vector3.new(-16, 0, -8), Vector3.new(16, 0, -8), Vector3.new(-16, 0, 8), Vector3.new(16, 0, 8) } do
		local base = canopyCenter + offset
		Box(model, CFrame.new(base.X, 8.25, base.Z), Vector3.new(1.4, 16, 1.4), M.Metal, rgb(214, 214, 210))
	end

	-- pump islands
	for _, x in { -8, 8 } do
		local islandCenter = Vector3.new(center.X + x, 0.8, canopyCenter.Z)
		Box(model, CFrame.new(islandCenter), Vector3.new(3, 0.6, 12), M.Concrete, rgb(170, 168, 160))
		for _, z in { -3, 3 } do
			local pumpPosition = islandCenter + Vector3.new(0, 3.05, z)
			Box(model, CFrame.new(pumpPosition), Vector3.new(2, 5.5, 1.6), M.SmoothPlastic, rgb(210, 208, 202))
			local display = Box(model, CFrame.new(pumpPosition + Vector3.new(0, 1.4, -0.82)), Vector3.new(1.4, 0.8, 0.05),
				M.Neon, rgb(120, 220, 150), { CanCollide = false, CastShadow = false })
			display.Name = "PumpDisplay"
		end
	end

	-- kiosk
	local kioskFront = Vector3.new(center.X, 0.5, center.Z + 18)
	Structures.Solid(model, CFrame.lookAt(kioskFront, kioskFront + Vector3.new(0, 0, -1)), {
		Name = "NorthwayKiosk", Width = 26, Depth = 14, Height = 11, Material = M.Concrete, Color = rgb(196, 194, 188),
		TrimColor = rgb(32, 62, 124), Storefront = true, LitChance = 0.9, Roof = "Flat", Parapet = 1.5,
		Door = { X = 7, LockedMessage = "locked.foodmart",
			ObjectText = "Northway Food Mart", Glass = true },
		Sign = { Text = "FOOD MART", Width = 14, Height = 1.8, Y = 9.6, TextColor = rgb(236, 242, 255),
			Background = rgb(32, 62, 124), Glow = true },
	}, rng)

	-- Millie's delivery crate, left on the apron beside the kiosk (side quest millie_delivery)
	local cratePosition = Vector3.new(center.X + 15.5, 0.5, kioskFront.Z + 2)
	Interactive.StoryItem(Props.Crate(model, CFrame.lookAt(cratePosition, cratePosition + Vector3.new(0, 0, -1)),
		"MILLIE'S DINER"), "millie_crate", nil, "obj.millie_crate")

	local priceSign = Vector3.new(center.X + 40, SIDEWALK_TOP, front + 6)
	Props.PostSign(model, CFrame.lookAt(priceSign, priceSign + Vector3.new(0, 0, -1)), "NORTHWAY\nREGULAR  3.89",
		Vector2.new(8, 5), { Background = rgb(24, 40, 80), TextColor = rgb(236, 242, 255), Glow = true, Height = 10 })
end

--[[ Parking lot ----------------------------------------------------------------------- ]]

local function buildParkingLot(parent: Instance, rng: Random)
	local model = Primitives.Model(parent, "ParkingLot")
	local front = -(WorldLayout.MainStreet.RoadHalfWidth + WorldLayout.MainStreet.SidewalkWidth)
	local minX, maxX, back = 116, 204, front - 52
	Box(model, CFrame.new((minX + maxX) / 2, -0.25, (front + back) / 2), Vector3.new(maxX - minX, 1, front - back),
		M.Asphalt, rgb(54, 54, 58))
	for x = minX + 4, maxX - 4, 10 do
		Box(model, CFrame.new(x, 0.27, back + 10), Vector3.new(0.35, 0.05, 18), M.SmoothPlastic, rgb(200, 198, 190),
			{ CanCollide = false, CastShadow = false, CanQuery = false })
	end
	for _, data in { { 129, rgb(80, 80, 84) }, { 159, rgb(110, 40, 36) }, { 189, rgb(60, 70, 60) } } do
		local position = Vector3.new(data[1], 0.25, back + 10)
		Props.ParkedCar(model, CFrame.lookAt(position, position + Vector3.new(0, 0, 1)), data[2],
			if rng:NextNumber() < 0.4 then "Pickup" else nil)
	end
	local dumpster = Vector3.new(maxX - 6, 0.25, back + 4)
	Props.Dumpster(model, CFrame.lookAt(dumpster, dumpster + Vector3.new(-1, 0, 0)))
	local lamp = Vector3.new((minX + maxX) / 2, 0.25, front - 26)
	Props.StreetLight(model, CFrame.lookAt(lamp, lamp + Vector3.new(0, 0, 1)), { Flicker = true })
end

function Downtown.Build(parent: Instance, rng: Random)
	local folder = Primitives.Folder(parent, "Downtown")
	buildDiner(folder, rng)
	buildCornerMart(folder, rng)
	buildGazette(folder, rng)
	buildSolidStorefronts(folder, rng)
	buildPoliceCruiser(folder)
	buildGasStation(folder, rng)
	buildParkingLot(folder, rng)
	return folder
end

return Downtown
