--[[
	Streets
	Main Street and Maple Street: road surfaces, sidewalks, markings, crosswalks, street
	lights, utility poles with sagging wires, the blinking signal and street furniture.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local WorldLayout = require(ReplicatedStorage:WaitForChild("Shared").Data.WorldLayout)
local Builder = script.Parent.Parent.Builder
local Primitives = require(Builder.Primitives)
local Props = require(Builder.Props)

local Box = Primitives.Box
local M = Enum.Material

local Streets = {}

local function rgb(r, g, b)
	return Color3.fromRGB(r, g, b)
end

local ASPHALT = rgb(46, 46, 50)
local CONCRETE = rgb(146, 144, 138)
local YELLOW = rgb(196, 160, 60)
local WHITE = rgb(210, 208, 200)
local MARKING = { CanCollide = false, CastShadow = false, CanQuery = false }

local ROAD_TOP = 0.2
local SIDEWALK_TOP = 0.8

local function road(parent: Instance, minX: number, maxX: number, minZ: number, maxZ: number)
	Box(parent, CFrame.new((minX + maxX) / 2, ROAD_TOP - 0.5, (minZ + maxZ) / 2),
		Vector3.new(maxX - minX, 1, maxZ - minZ), M.Asphalt, ASPHALT)
end

local function sidewalk(parent: Instance, minX: number, maxX: number, minZ: number, maxZ: number)
	Box(parent, CFrame.new((minX + maxX) / 2, SIDEWALK_TOP - 1, (minZ + maxZ) / 2),
		Vector3.new(maxX - minX, 2, maxZ - minZ), M.Concrete, CONCRETE)
end

-- Line marking along X between minX and maxX at z.
local function lineX(parent: Instance, minX: number, maxX: number, z: number, width: number, color: Color3)
	Box(parent, CFrame.new((minX + maxX) / 2, ROAD_TOP + 0.02, z), Vector3.new(maxX - minX, 0.05, width),
		M.SmoothPlastic, color, MARKING)
end

local function lineZ(parent: Instance, minZ: number, maxZ: number, x: number, width: number, color: Color3)
	Box(parent, CFrame.new(x, ROAD_TOP + 0.02, (minZ + maxZ) / 2), Vector3.new(width, 0.05, maxZ - minZ),
		M.SmoothPlastic, color, MARKING)
end

local function buildMainStreet(parent: Instance, rng: Random)
	local main = WorldLayout.MainStreet
	local maple = WorldLayout.MapleStreet
	local half = main.RoadHalfWidth
	local walkOuter = half + main.SidewalkWidth
	local mapleWest = maple.X - maple.RoadHalfWidth
	local mapleEast = maple.X + maple.RoadHalfWidth

	road(parent, main.MinX, main.MaxX, -half, half)
	sidewalk(parent, main.MinX, main.MaxX, -walkOuter, -half)
	sidewalk(parent, main.MinX, mapleWest, half, walkOuter)
	-- the south sidewalk is broken where Pine Street joins (Layout/PineStreet, Phase 8b)
	local pine = WorldLayout.PineStreet
	sidewalk(parent, mapleEast, pine.X - pine.RoadHalfWidth, half, walkOuter)
	sidewalk(parent, pine.X + pine.RoadHalfWidth, main.MaxX, half, walkOuter)

	-- markings: double yellow centre line and parking-lane edge lines, broken at the
	-- intersection and its crosswalk
	local gapMin, gapMax = mapleWest - 12, mapleEast + 4
	for _, segment in { { main.MinX, gapMin }, { gapMax, main.MaxX } } do
		lineX(parent, segment[1], segment[2], -0.35, 0.3, YELLOW)
		lineX(parent, segment[1], segment[2], 0.35, 0.3, YELLOW)
		lineX(parent, segment[1], segment[2], 11, 0.35, WHITE)
	end
	lineX(parent, main.MinX, gapMin, -11, 0.35, WHITE)
	lineX(parent, gapMax, main.MaxX, -11, 0.35, WHITE)

	-- crosswalk across Main Street, west of the intersection
	local crossX = mapleWest - 8
	local z = -half + 1.6
	while z < half - 1 do
		Box(parent, CFrame.new(crossX, ROAD_TOP + 0.02, z), Vector3.new(7, 0.05, 1.6), M.SmoothPlastic, WHITE, MARKING)
		z += 3.2
	end

	-- street lights, alternating sides; one flickers near the diner
	local x = main.MinX + 30
	local index = 0
	while x < main.MaxX - 10 do
		local nearIntersection = x > mapleWest - 14 and x < mapleEast + 8
		local nearLoggingRoad = math.abs(x - WorldLayout.LoggingRoad.X) < 14
		if not nearIntersection and not nearLoggingRoad then
			local north = index % 2 == 0
			local zPos = if north then -half - 2 else half + 2
			local position = Vector3.new(x, SIDEWALK_TOP, zPos)
			local facing = if north then Vector3.new(0, 0, 1) else Vector3.new(0, 0, -1)
			Props.StreetLight(parent, CFrame.lookAt(position, position + facing), {
				Flicker = math.abs(x + 104) < 30 or math.abs(x - 140) < 30,
			})
		end
		index += 1
		x += 34
	end

	-- utility poles with wires along the north curb (clear of shop awnings)
	local previous = nil
	x = main.MinX + 20
	while x < main.MaxX do
		if math.abs(x - WorldLayout.LoggingRoad.X) > 12 then
			local attachments = Props.UtilityPole(parent, Vector3.new(x, SIDEWALK_TOP, -half - 1),
				Vector3.new(0, 0, 1))
			if previous then
				for i = 1, math.min(#previous, #attachments) do
					Props.Wire(previous[i], attachments[i], parent)
				end
			end
			previous = attachments
		end
		x += 72
	end

	-- parked cars in the parking lanes
	local carColors = { rgb(92, 30, 30), rgb(48, 58, 70), rgb(170, 168, 160), rgb(40, 44, 40), rgb(110, 96, 70),
		rgb(26, 28, 32), rgb(60, 72, 88) }
	for _, data in {
		{ -230, -1 }, { -196, -1 }, { -150, 1 }, { -96, -1 }, { -2, 1 }, { 30, -1 }, { 64, 1 }, { 90, -1 }, { 178, -1 },
		{ -262, 1 }, { 250, 1 },
	} do
		local carX, side = data[1], data[2]
		local position = Vector3.new(carX, ROAD_TOP, side * 14.5)
		-- right-hand traffic: the north lane (side -1) faces west, the south lane faces east
		local facing = Vector3.new(side, 0, 0)
		Props.ParkedCar(parent, CFrame.lookAt(position, position + facing),
			carColors[rng:NextInteger(1, #carColors)], if rng:NextNumber() < 0.25 then "Pickup" else nil)
	end

	-- sidewalk furniture
	for _, data in {
		{ "Hydrant", -160, -1 }, { "Hydrant", 40, 1 }, { "Hydrant", 200, -1 },
		{ "Bench", -100, -1 }, { "Bench", -128, 1 }, { "Bench", 14, -1 },
		{ "TrashCan", -86, -1 }, { "TrashCan", -116, 1 }, { "TrashCan", 54, -1 }, { "TrashCan", -2, 1 },
		{ "NewspaperBox", -92, -1 }, { "NewspaperBox", -112, 1 },
	} do
		local kind, propX, side = data[1], data[2], data[3]
		local zPos = side * (half + 3)
		local position = Vector3.new(propX, SIDEWALK_TOP, zPos)
		local base = CFrame.lookAt(position, position + Vector3.new(0, 0, -side))
		if kind == "Hydrant" then
			Props.Hydrant(parent, base)
		elseif kind == "Bench" then
			-- benches sit at the back of the sidewalk facing the street
			local benchPosition = Vector3.new(propX, SIDEWALK_TOP, side * (walkOuter - 2))
			Props.Bench(parent, CFrame.lookAt(benchPosition, benchPosition + Vector3.new(0, 0, -side)))
		elseif kind == "TrashCan" then
			Props.TrashCan(parent, base)
		else
			Props.NewspaperBox(parent, base, if propX < -100 then rgb(40, 70, 120) else rgb(150, 40, 34))
		end
	end

	-- west town limit: the road out of Blackwood is closed (the bridge is out). East, Main
	-- Street goes on as Route 9 (Layout/Industrial), which ends at the other washed-out bridge.
	for _, data in { { main.MinX + 6, 1 } } do
		local position = Vector3.new(data[1], ROAD_TOP, 0)
		Props.Barricade(parent, CFrame.lookAt(position, position + Vector3.new(data[2], 0, 0)),
			"ROAD CLOSED\nBRIDGE OUT")
		Props.Barricade(parent, CFrame.lookAt(position + Vector3.new(0, 0, 10), position + Vector3.new(data[2], 0, 10)))
		Props.Barricade(parent, CFrame.lookAt(position + Vector3.new(0, 0, -10), position + Vector3.new(data[2], 0, -10)))
	end
	local welcome = Vector3.new(main.MinX + 26, SIDEWALK_TOP, half + 8)
	Props.PostSign(parent, CFrame.lookAt(welcome, welcome + Vector3.new(1, 0, 0)),
		"WELCOME TO BLACKWOOD\nEst. 1887", Vector2.new(12, 5), {
			Background = rgb(36, 64, 46), TextColor = rgb(230, 222, 196), Font = Enum.Font.Garamond, Height = 4,
		})
end

local function buildMapleStreet(parent: Instance)
	local maple = WorldLayout.MapleStreet
	local main = WorldLayout.MainStreet
	local walkStart = main.RoadHalfWidth + main.SidewalkWidth
	local west = maple.X - maple.RoadHalfWidth
	local east = maple.X + maple.RoadHalfWidth

	road(parent, west, east, maple.StartZ, maple.EndZ)
	sidewalk(parent, west - maple.SidewalkWidth, west, walkStart, maple.EndZ)
	sidewalk(parent, east, east + maple.SidewalkWidth, walkStart, maple.EndZ)

	-- crosswalk across Maple at the corner + stop line
	local x = west + 1.5
	while x < east - 1 do
		Box(parent, CFrame.new(x, ROAD_TOP + 0.02, walkStart + 4), Vector3.new(1.6, 0.05, 6), M.SmoothPlastic, WHITE,
			MARKING)
		x += 3.2
	end
	lineX(parent, maple.X, east - 0.5, walkStart + 9, 0.8, WHITE)

	local corner = Vector3.new(east + 3, SIDEWALK_TOP, walkStart + 2)
	Props.StreetSign(parent, CFrame.lookAt(corner, corner + Vector3.new(0, 0, -1)), "MAIN ST", "MAPLE ST")
	local stop = Vector3.new(east + 2, SIDEWALK_TOP, walkStart + 10)
	Props.PostSign(parent, CFrame.lookAt(stop, stop + Vector3.new(0, 0, 1)), "STOP", Vector2.new(2.6, 2.6), {
		Background = rgb(170, 30, 30), TextColor = rgb(240, 240, 240), Height = 6,
	})

	-- street lights on alternating sides
	local z = walkStart + 30
	local index = 0
	while z < maple.EndZ - 10 do
		local onEast = index % 2 == 0
		local position = Vector3.new(if onEast then east + 2 else west - 2, SIDEWALK_TOP, z)
		local facing = if onEast then Vector3.new(-1, 0, 0) else Vector3.new(1, 0, 0)
		Props.StreetLight(parent, CFrame.lookAt(position, position + facing), {
			-- the light in front of the house is the one that keeps flickering
			Flicker = math.abs(z - WorldLayout.PlayerHouse.Position.Z) < 30,
		})
		index += 1
		z += 46
	end

	local deadEnd = Vector3.new(maple.X, ROAD_TOP, maple.EndZ - 6)
	Props.Barricade(parent, CFrame.lookAt(deadEnd, deadEnd + Vector3.new(0, 0, -1)), "DEAD END")

	-- blinking amber signal hung on a wire over the intersection
	local signal = Vector3.new(maple.X, 19, main.RoadHalfWidth - 6)
	Props.BlinkingSignal(parent, signal)
	local holder = Box(parent, CFrame.new(signal + Vector3.new(0, 2, 0)), Vector3.new(0.3, 0.3, 0.3), M.Metal,
		rgb(30, 30, 30), { Transparency = 1, CanCollide = false })
	local centre = Instance.new("Attachment")
	centre.Parent = holder
	for _, polePosition in { Vector3.new(west - 6, SIDEWALK_TOP, -main.RoadHalfWidth - 4),
		Vector3.new(east + 6, SIDEWALK_TOP, main.RoadHalfWidth + 4) } do
		local pole = Primitives.Post(parent, polePosition, 24, 0.8, M.Metal, rgb(62, 64, 66))
		local top = Instance.new("Attachment")
		top.Position = Vector3.new(11.5, 0, 0) -- cylinder axis is the pole's X axis
		top.Parent = pole
		local wire = Instance.new("Beam")
		wire.Attachment0 = top
		wire.Attachment1 = centre
		wire.Color = ColorSequence.new(rgb(18, 18, 18))
		wire.Width0 = 0.12
		wire.Width1 = 0.12
		wire.FaceCamera = true
		wire.Parent = parent
	end
end

function Streets.Build(parent: Instance, rng: Random)
	local folder = Primitives.Folder(parent, "Streets")
	buildMainStreet(folder, rng)
	buildMapleStreet(folder)
	return folder
end

return Streets
