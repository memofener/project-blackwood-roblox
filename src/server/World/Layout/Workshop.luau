--[[
	Workshop (Phase 9a)
	Arthur Blackwell's radio and TV repair shop at the west end of Main Street (south side).
	Chapter 2 starts here: the shop at the front, his workshop at the back with the bench
	where he restores Ethan's recording, the antenna mast in the yard and his pickup.

	Both doors are locked until Chapter 2 unlocks them (StoryProps "WorkshopDoor" and
	"WorkshopBackDoor", server/Story/Chapter2). The oscilloscope on the bench is the
	StoryProp "WorkshopScope" (dark until the restoration), the photo frame beside it is
	"ArthurPhoto" (the end of Chapter 2 looks at it).

	Building-local coordinates follow Structures (origin = front-wall centre at sidewalk
	level, +Z = into the building, X = width). South-side lot: world X = -238 + x,
	world Z = 32 + z.

	BLOCKOUT: all of it is built from primitives (docs/ASSETS.md). The photo in the frame is
	a plain coloured plane, not a picture.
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
local Attr = Constants.Attributes
local Tags = Constants.Tags

local Workshop = {}

local function rgb(r, g, b)
	return Color3.fromRGB(r, g, b)
end

local SIDEWALK_TOP = 0.8
local DECOR = { CanCollide = false, CastShadow = false }
local RED = rgb(255, 50, 40)

local function point(cf: CFrame, x: number, y: number, z: number): Vector3
	return cf:PointToWorldSpace(Vector3.new(x, y, z))
end

-- The building: shop at the front (z 1..14), workshop at the back (z 14..33).
local function buildShop(parent: Instance, rng: Random): (Model, CFrame, number)
	local layout = WorldLayout.Workshop
	local lot = layout.Lot
	local cf = WorldLayout.LotCFrame(lot) * CFrame.new(0, SIDEWALK_TOP, 0)
	local width, depth = lot.MaxX - lot.MinX, lot.Depth
	local building = Structures.Enterable(parent, cf, {
		Name = "BlackwellRadio",
		Width = width,
		Depth = depth,
		Height = layout.Height,
		FloorTop = layout.FloorTop,
		WallMaterial = M.Brick,
		WallColor = rgb(108, 80, 62),
		TrimColor = rgb(64, 88, 66),
		FloorMaterial = M.WoodPlanks,
		FloorColor = rgb(118, 92, 66),
		CeilingColor = rgb(200, 192, 176),
		Roof = "Flat",
		GlassTransparency = 0.5,
		Openings = {
			Front = {
				{ X = 8, Y = 0, Width = 5, Height = 8.5, Kind = "Door" },
				{ X = -12, Y = 2.5, Width = 14, Height = 5.5, Kind = "Window" },
				{ X = 20, Y = 2.5, Width = 7, Height = 5.5, Kind = "Window" },
			},
			Back = {
				{ X = -18, Y = 0, Width = 4, Height = 8, Kind = "Door" }, -- building x = 18
				{ X = 4, Y = 5, Width = 6, Height = 3, Kind = "Window" }, -- above the bench
			},
			Left = { { X = -8, Y = 3, Width = 5, Height = 4, Kind = "Window" } }, -- building z = 25
			Right = { { X = 8, Y = 3, Width = 6, Height = 4, Kind = "Window" } }, -- building z = 25
		},
	}, rng)
	local model = building.Model
	local floor = building.FloorTop
	local ceiling = building.WallTop - 0.4

	local front = Interactive.Door(model, building.DoorFrames.Front[1], 5, 8.5, {
		Locked = true, LockedMessage = "locked.workshop", Glass = true, Color = rgb(52, 78, 56),
		ObjectText = "obj.workshop",
	})
	Interactive.StoryProp(front, "WorkshopDoor")
	local back = Interactive.Door(model, building.DoorFrames.Back[1], 4, 8, {
		Locked = true, LockedMessage = "locked.workshop", ObjectText = "obj.back_door",
	})
	Interactive.StoryProp(back, "WorkshopBackDoor")

	Structures.FacadeSign(model, cf, {
		Text = "BLACKWELL RADIO & TV - REPAIRS", Width = 34, Height = 2.4, Y = 10.3,
		Font = Enum.Font.GothamBold, TextColor = rgb(232, 224, 196), Background = rgb(40, 60, 44),
	})
	local closed = Box(model, cf * CFrame.new(20, floor + 6, 1.3), Vector3.new(3, 1.1, 0.1), M.SmoothPlastic,
		rgb(226, 220, 204), { CanCollide = false })
	Primitives.Sign(closed, Enum.NormalId.Front, "CLOSED", {
		Font = Enum.Font.GothamBold, TextColor = rgb(150, 36, 30), Background = rgb(226, 220, 204),
	})

	-- shop: two old televisions in the window (they flicker at passers-by), the counter,
	-- shelves of radios and spare parts
	for _, x in { -15.5, -9 } do
		Props.Television(model, cf * CFrame.new(x, floor, 3.8))
	end
	Props.Counter(model, cf * CFrame.new(-4, floor, 9), 14, rgb(92, 70, 52))
	Props.Radio(model, cf * CFrame.new(-8, floor + 3.4, 9))
	Box(model, cf * CFrame.new(0, floor + 4, 9.2), Vector3.new(1.8, 1.2, 1.4), M.Metal, rgb(70, 70, 66))
	Props.Shelf(model, cf * CFrame.new(-25.3, floor, 8) * CFrame.Angles(0, -math.pi / 2, 0), 9, rng)
	Props.Shelf(model, cf * CFrame.new(25.3, floor, 8) * CFrame.Angles(0, math.pi / 2, 0), 9, rng)
	Props.CeilingLight(model, point(cf, -10, ceiling, 7), { Brightness = 0.8, Range = 18, Shadows = false })
	Props.CeilingLight(model, point(cf, 12, ceiling, 7), { Brightness = 0.7, Range = 16, Shadows = false })

	-- partition between the shop and the workshop, open doorway
	Structures.Partition(model, cf, floor, layout.Height, Vector2.new(-25.5, 14), Vector2.new(25.5, 14),
		{ { X = 2, Y = 0, Width = 4.5, Height = 8, Kind = "Door" } }, rgb(196, 186, 166))

	-- workshop: the bench along the back wall
	local bench = layout.Bench
	local benchTop = floor + 3.2
	Props.Table(model, cf * CFrame.new(bench.X, floor, bench.Z), Vector3.new(14, 3.2, 3), rgb(96, 70, 50))

	-- the oscilloscope (StoryProp WorkshopScope: its screen lights up in the restoration)
	Box(model, cf * CFrame.new(bench.X, benchTop + 1, bench.Z + 0.5), Vector3.new(2.6, 2, 2), M.SmoothPlastic,
		rgb(52, 54, 52))
	local screen = Box(model, cf * CFrame.new(bench.X, benchTop + 1.1, bench.Z - 0.55), Vector3.new(1.8, 1.2, 0.1),
		M.SmoothPlastic, rgb(24, 34, 28), DECOR)
	screen.Name = "ScopeScreen"
	Primitives.Light(screen, "SurfaceLight", {
		Face = Enum.NormalId.Front, Brightness = 1.6, Range = 10, Angle = 100,
		Color = rgb(120, 255, 150), Shadows = false, Enabled = false,
	})
	Interactive.StoryProp(screen, "WorkshopScope")

	-- the tape deck the recording is played back on
	local deck = cf * CFrame.new(bench.X + 4.2, benchTop, bench.Z + 0.3)
	Box(model, deck * CFrame.new(0, 0.9, 0), Vector3.new(2.8, 1.8, 1.4), M.SmoothPlastic, rgb(160, 156, 148))
	for _, x in { -0.65, 0.65 } do
		Primitives.Cylinder(model, deck * CFrame.new(x, 1.1, -0.75) * CFrame.Angles(0, math.pi / 2, 0), 0.12, 1.1,
			M.SmoothPlastic, rgb(40, 40, 42), DECOR)
	end

	-- radio being repaired, desk lamp, the photo frame
	Props.Radio(model, cf * CFrame.new(bench.X - 5, benchTop, bench.Z + 0.3))
	Props.Lamp(model, cf * CFrame.new(bench.X + 6.4, benchTop, bench.Z + 0.6), 1.8, 0.9)
	local photo = cf * CFrame.new(bench.X - 2.6, benchTop, bench.Z + 0.6) * CFrame.Angles(0, math.rad(-14), 0)
	local frame = Box(model, photo * CFrame.new(0, 0.75, 0) * CFrame.Angles(math.rad(-10), 0, 0),
		Vector3.new(1.3, 1.5, 0.12), M.Wood, rgb(70, 48, 32), DECOR)
	frame.Name = "PhotoFrame"
	local picture = Box(model, frame.CFrame * CFrame.new(0, 0, -0.07), Vector3.new(1.05, 1.25, 0.02), M.SmoothPlastic,
		rgb(176, 168, 150), DECOR)
	picture.Name = "Photo"
	Interactive.StoryProp(frame, "ArthurPhoto")
	Props.Stool(model, cf * CFrame.new(bench.X - 7, floor, bench.Z - 4.5))

	-- shelves of radios, a television under repair, parts crates
	Props.Shelf(model, cf * CFrame.new(-25.3, floor, 18) * CFrame.Angles(0, -math.pi / 2, 0), 6, rng)
	Props.Shelf(model, cf * CFrame.new(-25.3, floor, 30) * CFrame.Angles(0, -math.pi / 2, 0), 5, rng)
	Props.Bookshelf(model, cf * CFrame.new(10, floor, 32.3), rng)
	Props.Television(model, cf * CFrame.new(22.5, floor, 19) * CFrame.Angles(0, math.pi / 2, 0))
	Props.Crate(model, cf * CFrame.new(12, floor, 18) * CFrame.Angles(0, math.rad(8), 0), "PARTS")
	Props.Crate(model, cf * CFrame.new(14.5, floor, 20.5) * CFrame.Angles(0, math.rad(-12), 0))
	Props.Rug(model, cf * CFrame.new(bench.X, floor, 26), Vector2.new(10, 6), rgb(84, 52, 44))

	Props.CeilingLight(model, point(cf, bench.X, ceiling, 27), { Brightness = 1, Range = 18 })
	Props.CeilingLight(model, point(cf, 14, ceiling, 24), { Brightness = 0.6, Range = 14, Flicker = true,
		Shadows = false })

	return model, cf, depth
end

-- The yard behind the shop: the antenna mast with its red light, a chain-link fence.
local function buildYard(model: Model, cf: CFrame, depth: number)
	local layout = WorldLayout.Workshop
	local groundY = -SIDEWALK_TOP -- the lot frame sits at sidewalk height; the yard is at ground level
	local mast = point(cf, layout.MastBase.X, groundY, layout.MastBase.Z)
	Box(model, CFrame.new(mast + Vector3.new(0, 0.5, 0)), Vector3.new(3, 1, 3), M.Concrete, rgb(150, 148, 142))
	local height = 34
	Primitives.Post(model, mast + Vector3.new(0, 1, 0), height, 0.6, M.Metal, rgb(150, 152, 150))
	-- dipole arms
	for index, y in { 20, 26, 31 } do
		local length = 10 - index * 2
		Box(model, CFrame.new(mast + Vector3.new(0, y, 0)), Vector3.new(length, 0.25, 0.25), M.Metal,
			rgb(170, 172, 170))
		Box(model, CFrame.new(mast + Vector3.new(0, y - 0.4, 0)), Vector3.new(0.25, 0.25, length * 0.6), M.Metal,
			rgb(170, 172, 170))
	end
	-- guy wires
	for _, offset in { Vector3.new(9, 0, 6), Vector3.new(-9, 0, 6), Vector3.new(0, 0, -9) } do
		Primitives.Span(model, mast + offset + Vector3.new(0, 0.2, 0), mast + Vector3.new(0, 24, 0), 0.06, M.Metal,
			rgb(60, 62, 64), DECOR)
	end
	-- the feed line to the roof
	Primitives.Span(model, mast + Vector3.new(0, 18, 0), point(cf, layout.MastBase.X + 2, layout.Height + 1.2, depth),
		0.15, M.SmoothPlastic, rgb(30, 30, 32), DECOR)
	-- aircraft warning light on top
	local beacon = Primitives.Ball(model, mast + Vector3.new(0, height + 1.4, 0), 0.8, M.Neon, RED, DECOR)
	beacon:SetAttribute(Attr.BlinkPeriod, 3)
	Primitives.Tag(beacon, Tags.BlinkLight)
	local beaconLight = Primitives.Light(beacon, "PointLight", { Brightness = 1.4, Range = 14, Color = RED,
		Shadows = false })
	beaconLight:SetAttribute(Attr.BlinkPeriod, 3)
	Primitives.Tag(beaconLight, Tags.BlinkLight)

	-- chain-link round the yard; the east side is open towards the driveway
	local half = layout.Lot.MaxX - (layout.Lot.MinX + layout.Lot.MaxX) / 2
	local yardEnd = depth + 24
	local corners = {
		point(cf, -half, groundY, depth),
		point(cf, -half, groundY, yardEnd),
		point(cf, half, groundY, yardEnd),
	}
	for index = 1, #corners - 1 do
		Props.ChainLink(model, corners[index], corners[index + 1], { Height = 6, NoBarbedWire = true })
	end
end

-- Arthur's pickup on a gravel driveway beside the shop.
local function buildDriveway(model: Model)
	local truck = WorldLayout.Workshop.Truck
	local main = WorldLayout.MainStreet
	local walkOuter = main.RoadHalfWidth + main.SidewalkWidth
	local fromZ, toZ = walkOuter, truck.Position.Z + 12
	Box(model, CFrame.new(truck.Position.X, truck.Position.Y - 0.1, (fromZ + toZ) / 2),
		Vector3.new(9, 0.2, toZ - fromZ), M.Slate, rgb(110, 106, 100))
	Props.ParkedCar(model, CFrame.lookAt(truck.Position, truck.Position + truck.Facing), rgb(70, 88, 74), "Pickup")
end

function Workshop.Build(parent: Instance, rng: Random)
	local folder = Primitives.Folder(parent, "Workshop")
	local model, cf, depth = buildShop(folder, rng)
	buildYard(model, cf, depth)
	buildDriveway(model)
	return folder
end

return Workshop
