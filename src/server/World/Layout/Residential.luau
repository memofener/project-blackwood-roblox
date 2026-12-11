--[[
	Residential
	Maple Street: nine family houses and the player's house (the party's home base and
	spawn), which is fully enterable and furnished, with working doors and light switches,
	a battery pickup and the first story clue (Ethan's note).

	House-local coordinates (Structures convention): origin = front-wall centre at ground
	level, LookVector = towards the street, +Z = deeper into the house, X = width.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local WorldLayout = require(ReplicatedStorage:WaitForChild("Shared").Data.WorldLayout)
local Builder = script.Parent.Parent.Builder
local Primitives = require(Builder.Primitives)
local Props = require(Builder.Props)
local Structures = require(Builder.Structures)
local Interactive = require(Builder.Interactive)
local Nature = require(Builder.Nature)

local Box = Primitives.Box
local M = Enum.Material

local Residential = {}

local function rgb(r, g, b)
	return Color3.fromRGB(r, g, b)
end

local SIDING = {
	rgb(150, 160, 166), rgb(160, 168, 146), rgb(196, 186, 160), rgb(188, 176, 132), rgb(206, 204, 196),
	rgb(134, 116, 100), rgb(120, 132, 140), rgb(170, 150, 140),
}
local ROOFS = { rgb(52, 50, 54), rgb(70, 58, 52), rgb(56, 64, 70), rgb(80, 74, 70) }
-- Localization keys (Shared/Localization) shown when knocking on a neighbour's door.
local KNOCK_MESSAGES = {
	"locked.knock_1",
	"locked.knock_2",
	"locked.knock_3",
	"locked.knock_4",
	"locked.knock_5",
	"locked.knock_6",
	"locked.knock_7",
	"locked.knock_8",
	"locked.knock_9",
}

local function houseFrame(lotZ: number, eastSide: boolean): CFrame
	local maple = WorldLayout.MapleStreet
	local offset = maple.RoadHalfWidth + maple.SidewalkWidth + maple.LotSetback
	local x = if eastSide then maple.X + offset else maple.X - offset
	local position = Vector3.new(x, 0, lotZ)
	local facing = if eastSide then Vector3.new(-1, 0, 0) else Vector3.new(1, 0, 0)
	return CFrame.lookAt(position, position + facing)
end

local function yardExtras(parent: Instance, cf: CFrame, width: number, doorX: number, rng: Random, withCar: boolean)
	local setback = WorldLayout.MapleStreet.LotSetback
	-- walkway from the porch steps to the sidewalk
	Box(parent, cf * CFrame.new(doorX, 0.05, -(7 + setback) / 2 - 0.5), Vector3.new(4, 0.3, setback - 7),
		M.Concrete, rgb(150, 148, 142))
	-- driveway on the right side
	local driveX = width / 2 + 6
	Box(parent, cf * CFrame.new(driveX, 0.05, -setback / 2 + 2), Vector3.new(10, 0.3, setback + 4), M.Concrete,
		rgb(140, 138, 132))
	if withCar then
		Props.ParkedCar(parent, cf * CFrame.new(driveX, 0.2, -6), Color3.fromHSV(rng:NextNumber(), 0.3, 0.45),
			if rng:NextNumber() < 0.4 then "Pickup" else nil)
	end
	Props.Mailbox(parent, cf * CFrame.new(doorX - 5, 0, -setback + 1.5))
	if rng:NextNumber() < 0.5 then
		Props.Fence(parent, (cf * CFrame.new(-width / 2 - 3, 0, -setback + 3)).Position,
			(cf * CFrame.new(doorX - 3, 0, -setback + 3)).Position)
	end
	-- back yard trees
	for _ = 1, rng:NextInteger(1, 3) do
		local position = cf:PointToWorldSpace(Vector3.new(rng:NextNumber(-width / 2, width / 2), 0, rng:NextNumber(36, 48)))
		if rng:NextNumber() < 0.8 then
			Nature.Pine(parent, position, rng:NextNumber(26, 42), rng)
		else
			Nature.DeadTree(parent, position, rng:NextNumber(16, 24), rng)
		end
	end
end

local function buildNeighbourHouse(parent: Instance, cf: CFrame, rng: Random, index: number)
	local width = rng:NextInteger(28, 34)
	local depth = rng:NextInteger(24, 30)
	local doorX = rng:NextInteger(-6, 6)
	local model = Primitives.Model(parent, "House" .. index)
	local siding = SIDING[rng:NextInteger(1, #SIDING)]

	Structures.Porch(model, cf, doorX, 10, 5, 1, 9, rgb(222, 218, 208), ROOFS[rng:NextInteger(1, #ROOFS)])
	Structures.Solid(model, cf * CFrame.new(0, 1, 0), {
		Name = "Building",
		Width = width,
		Depth = depth,
		Height = 10,
		Material = M.WoodPlanks,
		Color = siding,
		TrimColor = rgb(222, 218, 208),
		Roof = "Gable",
		RoofRise = rng:NextNumber(6, 8),
		RoofColor = ROOFS[rng:NextInteger(1, #ROOFS)],
		Door = {
			X = doorX, Width = 4, Height = 7.5,
			LockedMessage = KNOCK_MESSAGES[((index - 1) % #KNOCK_MESSAGES) + 1],
			ObjectText = "obj.front_door", Color = Color3.fromHSV(rng:NextNumber(), 0.35, 0.35),
		},
		WindowsPerFloor = 3,
		WindowWidth = 4,
		WindowHeight = 4.5,
		LitChance = 0.3,
		SideWindows = true,
	}, rng)
	yardExtras(model, cf, width, doorX, rng, rng:NextNumber() < 0.5)
end

--[[ The player's house ---------------------------------------------------------------- ]]

local function buildPlayerHouse(parent: Instance, rng: Random)
	local layout = WorldLayout.PlayerHouse
	local cf = WorldLayout.AnchorCFrame(layout)
	local width, depth = layout.Width, layout.Depth
	local building = Structures.Enterable(parent, cf, {
		Name = "PlayerHouse",
		Width = width,
		Depth = depth,
		Height = 10,
		FloorTop = 1,
		WallMaterial = M.WoodPlanks,
		WallColor = rgb(168, 172, 170),
		TrimColor = rgb(230, 228, 220),
		FoundationColor = rgb(110, 108, 104),
		FloorMaterial = M.WoodPlanks,
		FloorColor = rgb(120, 90, 64),
		CeilingColor = rgb(222, 218, 210),
		Roof = "Gable",
		RoofRise = 8,
		RoofColor = rgb(54, 52, 56),
		GlassTransparency = 0.4,
		Openings = {
			Front = {
				{ X = -6, Y = 0, Width = 4, Height = 7.5, Kind = "Door" },
				{ X = -14, Y = 3, Width = 4, Height = 4.5, Kind = "Window" },
				{ X = 6, Y = 3, Width = 5, Height = 4.5, Kind = "Window" },
				{ X = 13, Y = 3, Width = 4, Height = 4.5, Kind = "Window" },
			},
			-- Back wall X is mirrored (building x = -X).
			Back = {
				{ X = -10, Y = 0, Width = 4, Height = 7.5, Kind = "Door" },
				{ X = 10, Y = 3.5, Width = 4, Height = 4, Kind = "Window" },
				{ X = -15.5, Y = 3.5, Width = 3, Height = 4, Kind = "Window" },
			},
			-- Left wall X = depth/2 - z, right wall X = z - depth/2.
			Left = {
				{ X = -8, Y = 3.5, Width = 4, Height = 4, Kind = "Window" },
				{ X = 7, Y = 3.5, Width = 4, Height = 4, Kind = "Window" },
			},
			Right = {
				{ X = -8, Y = 3.5, Width = 4, Height = 4, Kind = "Window" },
				{ X = 9, Y = 4.5, Width = 4, Height = 3.5, Kind = "Window" },
			},
		},
	}, rng)
	local model = building.Model
	local floor = building.FloorTop
	local ceiling = building.WallTop - 0.4
	local wallColor = rgb(214, 206, 190)

	Interactive.Door(model, building.DoorFrames.Front[1], 4, 7.5, {
		Locked = false, Color = rgb(70, 44, 36), ObjectText = "obj.front_door",
	})
	Interactive.Door(model, building.DoorFrames.Back[1], 4, 7.5, {
		Locked = false, Color = rgb(200, 196, 186), ObjectText = "obj.back_door", Glass = true,
	})
	Structures.Porch(model, cf, -6, 10, 5, floor, 9, rgb(230, 228, 220), rgb(54, 52, 56))

	-- interior walls: living | kitchen (front), bedroom | laundry (back)
	Structures.Partition(model, cf, floor, 10, Vector2.new(-18, 15), Vector2.new(18, 15), {
		{ X = -5, Y = 0, Width = 4, Height = 7.5, Kind = "Door" },
		{ X = 10, Y = 0, Width = 4, Height = 7.5, Kind = "Door" },
	}, wallColor)
	Structures.Partition(model, cf, floor, 10, Vector2.new(2, 1), Vector2.new(2, 15), {
		{ X = 0, Y = 0, Width = 6, Height = 8, Kind = "Door" },
	}, wallColor)
	Structures.Partition(model, cf, floor, 10, Vector2.new(2, 15), Vector2.new(2, 29), {}, wallColor)

	local function place(x: number, z: number, yaw: number?): CFrame
		return cf * CFrame.new(x, floor, z) * CFrame.Angles(0, yaw or 0, 0)
	end

	-- living room
	Props.Rug(model, place(-12, 8.5), Vector2.new(10, 7), rgb(110, 60, 50))
	Props.Television(model, place(-12, 3, math.pi))
	Props.Couch(model, place(-12, 12.5), rgb(84, 92, 80)) -- keeps the bedroom doorway (x = -5) clear
	-- a folded blanket on the couch: "go to sleep" at the end of Chapter 1 (Phase 9a,
	-- StoryTrigger "SleepCouch": the party decides together in the conversation sleep_vote)
	local blanket = Box(model, place(-9.6, 12.3) * CFrame.new(0, 1.98, 0) * CFrame.Angles(0, math.rad(6), 0),
		Vector3.new(2.2, 0.36, 1.6), M.Fabric, rgb(150, 70, 60), { CanCollide = false, Name = "Blanket" })
	Interactive.StoryTrigger(blanket, "sleep", "sleep_vote", "prompt.sleep", "obj.couch")
	Interactive.StoryProp(blanket, "SleepCouch")
	Props.Table(model, place(-12, 8.5), Vector3.new(4, 1.6, 2.4), rgb(96, 70, 50))
	Props.Lamp(model, place(-16.5, 13.5), 5.5, 0.7)
	Props.Bookshelf(model, place(-17.2, 7, -math.pi / 2), rng)
	local livingLight, livingBulb = Props.CeilingLight(model, cf:PointToWorldSpace(Vector3.new(-8, ceiling, 8)),
		{ Brightness = 1, Range = 22 })
	Interactive.SwitchLight(livingLight, "PlayerHouse_Living")
	Interactive.SwitchLight(livingBulb, "PlayerHouse_Living")
	Interactive.LightSwitch(Box(model, cf * CFrame.new(-9.4, floor + 4.2, 1.1), Vector3.new(0.5, 0.8, 0.15),
		M.SmoothPlastic, rgb(236, 232, 222)), "PlayerHouse_Living", true)

	-- kitchen
	Props.Stove(model, place(7, 13.6))
	Props.Counter(model, place(13, 13.6), 8, rgb(190, 186, 178))
	Props.Fridge(model, place(16.6, 3, math.pi / 2))
	Props.Table(model, place(9, 6.2), Vector3.new(5, 2.6, 3.5), rgb(150, 120, 90))
	Props.Chair(model, place(9, 3.2, math.pi))
	Props.Chair(model, place(9, 9.2))
	Interactive.Pickup(Props.BatteryPack(model, place(13.5, 13.4) * CFrame.new(0, 3.4, 0)), "battery", 1, "obj.batteries")
	local kitchenLight, kitchenBulb = Props.CeilingLight(model, cf:PointToWorldSpace(Vector3.new(10, ceiling, 8)),
		{ Brightness = 1, Range = 20, Shadows = false })
	Interactive.SwitchLight(kitchenLight, "PlayerHouse_Kitchen")
	Interactive.SwitchLight(kitchenBulb, "PlayerHouse_Kitchen")
	Interactive.LightSwitch(Box(model, cf * CFrame.new(2.33, floor + 4.2, 3), Vector3.new(0.15, 0.8, 0.5),
		M.SmoothPlastic, rgb(236, 232, 222)), "PlayerHouse_Kitchen", true)

	-- bedroom: Ethan's note on the desk
	Props.Rug(model, place(-9, 22), Vector2.new(8, 6), rgb(60, 70, 96))
	Props.Bed(model, place(-13, 24.5), rgb(70, 84, 110))
	Props.Table(model, place(-3.5, 27.4), Vector3.new(5.5, 2.6, 2.4), rgb(110, 84, 60))
	Props.Chair(model, place(-3.5, 25, math.pi))
	Props.Lamp(model, place(-5.6, 27.8) * CFrame.new(0, 2.6, 0), 1.6, 0.9)
	Props.Radio(model, place(-2, 27.9) * CFrame.new(0, 2.6, 0))
	local note = Props.Paper(model, place(-4, 26.8) * CFrame.new(0, 2.6, 0), rgb(240, 220, 110))
	note.Name = "EthansNote"
	Interactive.Readable(note, "ethan_note", "prompt.read_note")
	Props.Bookshelf(model, place(-17.2, 19, -math.pi / 2), rng)

	-- laundry / back room
	for index, x in { 13.5, 16.6 } do
		Box(model, place(x, 27.2) * CFrame.new(0, 1.8, 0), Vector3.new(3, 3.6, 3), M.SmoothPlastic,
			if index == 1 then rgb(226, 226, 222) else rgb(214, 214, 210))
	end
	Props.Shelf(model, place(17.6, 19, math.pi / 2), 6, rng) -- shelves face into the room (-X)
	-- Phase 6: bandages on the washer, the crowbar on the floor by the partition
	Interactive.Pickup(Props.Bandage(model, place(13.5, 27.2) * CFrame.new(0, 3.6, 0)), "bandage", 2, "item.bandage")
	Interactive.Pickup(Props.Crowbar(model, place(4.5, 18.5)), "crowbar", 1, "item.crowbar")
	Props.CeilingLight(model, cf:PointToWorldSpace(Vector3.new(10, ceiling, 22)),
		{ Brightness = 0.5, Range = 14, Flicker = true, Shadows = false })

	-- yard
	local setback = WorldLayout.MapleStreet.LotSetback
	Box(model, cf * CFrame.new(-6, 0.05, -(7 + setback) / 2 - 0.5), Vector3.new(4, 0.3, setback - 7), M.Concrete,
		rgb(150, 148, 142))
	Box(model, cf * CFrame.new(width / 2 + 6, 0.05, -setback / 2 + 2), Vector3.new(10, 0.3, setback + 4), M.Concrete,
		rgb(140, 138, 132))
	-- the driveway's car is the party's drivable pickup (WorldLayout.Vehicles, VehicleService)
	Props.Mailbox(model, cf * CFrame.new(-11, 0, -setback + 1.5))
	Props.Fence(model, cf:PointToWorldSpace(Vector3.new(-width / 2, 0, depth + 14)),
		cf:PointToWorldSpace(Vector3.new(width / 2, 0, depth + 14)))
end

function Residential.Build(parent: Instance, rng: Random)
	local folder = Primitives.Folder(parent, "Residential")
	local maple = WorldLayout.MapleStreet
	local playerZ = WorldLayout.PlayerHouse.Position.Z
	local index = 0
	for lot = 0, maple.LotsPerSide - 1 do
		local z = maple.FirstLotZ + lot * maple.LotSpacing
		for _, eastSide in { true, false } do
			if not (eastSide and math.abs(z - playerZ) < 1) then
				index += 1
				buildNeighbourHouse(folder, houseFrame(z, eastSide), rng, index)
			end
		end
	end
	buildPlayerHouse(folder, rng)
	return folder
end

return Residential
