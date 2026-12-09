--[[
	TrafficRoutes (Phase 8b)
	The loops the town's traffic drives (Config/Traffic, TrafficService, TrafficController).
	Built from WorldLayout; right-hand traffic: eastbound cars use the south lane (+Z),
	southbound cars the west lane. Each route is a closed loop (TrafficMath.Prepare) with a
	speed limit per segment; corners are short arcs.

	  MainRoute9  Main Street and Route 9, turning round before the west barricades and
	              before the closed bridge at the end of Route 9
	  TownLoop    Maple Street (turning before the dead end), Main Street east, Pine Street
	              round the turning circle, Main Street west, back into Maple Street.
	              Stops at the stop signs where Maple and Pine Street meet Main Street.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local TrafficMath = require(Shared.Modules.TrafficMath)
local WorldLayout = require(Shared.Data.WorldLayout)

local Y = 0.2 -- road surface (Layout/Streets ROAD_TOP)
local MAIN_SPEED = 26
local ROUTE9_SPEED = 38
local SIDE_SPEED = 20
local PINE_SPEED = 17 -- school zone
local TURN_SPEED = 9
local UTURN_SPEED = 6

local function at(x: number, z: number): Vector3
	return Vector3.new(x, Y, z)
end

local function newRoute(id: string)
	return { Id = id, Points = {}, Speeds = {} }
end

-- Appends a point; `speed` is the limit on the segment that ends at it.
local function add(route, point: Vector3, speed: number)
	if #route.Points > 0 then
		route.Speeds[#route.Points] = speed
	end
	table.insert(route.Points, point)
end

-- Appends points on a circle from fromDegrees to toDegrees (0 = +X, 90 = +Z), not
-- including the start point (it is the previous point of the route).
local function arc(route, center: Vector3, radius: number, fromDegrees: number, toDegrees: number, speed: number)
	local steps = math.max(2, math.ceil(math.abs(toDegrees - fromDegrees) / 15))
	for index = 1, steps do
		local angle = math.rad(fromDegrees + (toDegrees - fromDegrees) * index / steps)
		add(route, center + Vector3.new(math.cos(angle), 0, math.sin(angle)) * radius, speed)
	end
end

-- The last point repeats the first: drop it; its segment becomes the closing one.
local function close(route)
	local count = #route.Points
	if count > 1 and (route.Points[count] - route.Points[1]).Magnitude < 0.05 then
		table.remove(route.Points, count)
	end
	return TrafficMath.Prepare(route)
end

local main = WorldLayout.MainStreet
local maple = WorldLayout.MapleStreet
local pine = WorldLayout.PineStreet
local route9 = WorldLayout.Route9

local MAIN_LANE = 5.5 -- lane centre from the centre line (the parking lanes are outside z = +-11)
local ROUTE9_LANE = 5
local WEST_TURN = main.MinX + 28 -- before the barricades at the west end
local EAST_TURN = route9.EndX - 32 -- before the barricades at the closed bridge

local function mainRoute9()
	local route = newRoute("MainRoute9")
	add(route, at(WEST_TURN, MAIN_LANE), 0)
	add(route, at(main.MaxX - 10, MAIN_LANE), MAIN_SPEED)
	add(route, at(main.MaxX + 10, ROUTE9_LANE), MAIN_SPEED)
	add(route, at(EAST_TURN, ROUTE9_LANE), ROUTE9_SPEED)
	arc(route, at(EAST_TURN, 0), ROUTE9_LANE, 90, -90, UTURN_SPEED)
	add(route, at(main.MaxX + 10, -ROUTE9_LANE), ROUTE9_SPEED)
	add(route, at(main.MaxX - 10, -MAIN_LANE), MAIN_SPEED)
	add(route, at(WEST_TURN, -MAIN_LANE), MAIN_SPEED)
	arc(route, at(WEST_TURN, 0), MAIN_LANE, -90, -270, UTURN_SPEED)
	route.Stops = {}
	return close(route)
end

-- Round a cul-de-sac's turning circle (no island): in on the lane at x = laneIn heading +Z,
-- a short curve to the right, counterclockwise round a circle of `radius` about `center`
-- (the circle on the car's left), a short curve to the right, out on the lane at x = laneOut
-- heading -Z. The two lanes lie the same distance either side of the centre. All the
-- joins are tangential, so the car never snaps round.
local function turningCircle(route, center: Vector3, laneIn: number, laneOut: number, radius: number,
	curve: number, speed: number)
	local dx = (center.X - laneIn) + curve
	local dz = math.sqrt((radius + curve) ^ 2 - dx * dx)
	local z = center.Z - dz
	local phi = math.deg(math.atan2(dz, dx))
	add(route, at(laneIn, z), speed)
	arc(route, at(laneIn - curve, z), curve, 0, phi, TURN_SPEED)
	arc(route, Vector3.new(center.X, Y, center.Z), radius, phi - 180, -phi - 360, TURN_SPEED)
	arc(route, at(laneOut + curve, z), curve, 180 - phi, 180, TURN_SPEED)
end

local function townLoop()
	local route = newRoute("TownLoop")
	local southbound = maple.X - 6
	local northbound = maple.X + 6
	local mapleTurnZ = maple.EndZ - 28 -- before the DEAD END barricade
	local pineSouth = pine.X - 5
	local pineNorth = pine.X + 5

	add(route, at(southbound, MAIN_LANE + 1), 0)
	add(route, at(southbound, mapleTurnZ), SIDE_SPEED)
	arc(route, at(maple.X, mapleTurnZ), 6, 180, 0, UTURN_SPEED)
	add(route, at(northbound, MAIN_LANE + 12), SIDE_SPEED)
	arc(route, at(northbound + 12, MAIN_LANE + 12), 12, 180, 270, TURN_SPEED) -- right onto Main Street
	add(route, at(pineSouth - 12, MAIN_LANE), MAIN_SPEED)
	arc(route, at(pineSouth - 12, MAIN_LANE + 12), 12, -90, 0, TURN_SPEED) -- right into Pine Street
	turningCircle(route, at(pine.X, pine.EndZ), pineSouth, pineNorth, 14, 8, PINE_SPEED)
	add(route, at(pineNorth, MAIN_LANE + 5), PINE_SPEED)
	arc(route, at(pineNorth - 16, MAIN_LANE + 5), 16, 0, -90, TURN_SPEED) -- left onto Main Street
	add(route, at(northbound, -MAIN_LANE), MAIN_SPEED)
	arc(route, at(northbound, MAIN_LANE + 1), 12, -90, -180, TURN_SPEED) -- left into Maple Street
	close(route)

	-- Stop signs where Maple and Pine Street meet Main Street (the car's centre stands one
	-- half car length behind the stop line), and the left turn into Maple Street, where
	-- the car gives way to oncoming traffic. Junction = the middle of the crossing.
	local mapleStopLine = main.RoadHalfWidth + main.SidewalkWidth + 9 -- Layout/Streets
	local pineStopLine = main.RoadHalfWidth + main.SidewalkWidth + 4 -- Layout/PineStreet
	route.Stops = {
		{
			S = TrafficMath.ProjectDistance(route, at(northbound, mapleStopLine + 9)),
			Junction = at(maple.X, 0),
			Kind = "Stop",
		},
		{
			S = TrafficMath.ProjectDistance(route, at(pineNorth, pineStopLine + 9)),
			Junction = at(pine.X, 0),
			Kind = "Stop",
		},
		{
			S = TrafficMath.ProjectDistance(route, at(northbound + 7, -MAIN_LANE)),
			Junction = at(maple.X, 0),
			Kind = "Yield",
		},
	}
	return route
end

return {
	MainRoute9 = mainRoute9(),
	TownLoop = townLoop(),
}
