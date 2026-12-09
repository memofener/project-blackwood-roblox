--[[
	TrafficService
	Cars driving round Blackwood (Phase 8b; Config/Traffic, Data/TrafficRoutes,
	Shared/Modules/TrafficMath).

	Every car belongs to a route (a closed loop through town) and the server decides how it
	moves: several times a second each driver looks ahead along its route for players,
	parked player vehicles, pedestrians, NPCs, enemies and other traffic, for slower speed
	limits (corners) and for stop signs and give-way points, and picks a plan: speed up,
	keep the speed or brake to stand at a given spot (TrafficMath.Choose). A plan is only
	published (model attribute TrafficPlan) when the motion really changes.

	The clients draw the cars (TrafficController): from the plan and the server time they
	work out where each car is every frame and move the model there locally. On the server
	the car models stay parked at a depot far below the map (ModelStreamingMode Persistent,
	so every client always has every car); their parts never move on the server, so the
	clients' positions are never overwritten. Players collide with the car where their own
	client draws it.

	Junctions: at a stop sign the car stands for StopTime and goes once the junction is
	clear; at a give-way point (the left turn into Maple Street) it only stops while the
	junction is busy. Where routes cross, two cars can block each other: after
	DeadlockSeconds one of them ignores other traffic for a moment (it drives through).

	How many cars are out follows the clock (Config Density). Cars appear and disappear only
	SpawnMinDistance from every player, so nobody sees them pop in. Traffic runs only while
	the game is being played (session phase Playing).
]]

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Constants = require(Shared.Constants)
local TrafficConfig = require(Shared.Config.Traffic)
local TrafficRoutes = require(Shared.Data.TrafficRoutes)
local TrafficMath = require(Shared.Modules.TrafficMath)

local Builder = script.Parent.Parent.World.Builder
local Primitives = require(Builder.Primitives)
local Props = require(Builder.Props)

local EnvironmentService = require(script.Parent.EnvironmentService)
local PlayerService = require(script.Parent.PlayerService)
local SessionService = require(script.Parent.SessionService)
local WorldService = require(script.Parent.WorldService)

local Attr = Constants.Attributes
local Tags = Constants.Tags

local TrafficService = {}

local DEPOT = CFrame.new(0, -400, 0) -- where the car models stand on the server
local HALF_LENGTH = TrafficConfig.CarHalfLength
local LOOKAHEAD = TrafficConfig.LookAhead
local BRAKING = TrafficConfig.Braking
local STAND_SPEED = 0.1

type Obstacle = { Position: Vector3, Radius: number }

type Car = {
	Id: number,
	Route: TrafficMath.Route,
	Model: Model,
	Plan: TrafficMath.Plan,
	-- state at the current tick
	S: number,
	Speed: number,
	Position: Vector3,
	Heading: Vector3,
	-- junctions
	StopDone: { [number]: boolean },
	WaitingAt: number?,
	WaitSince: number,
	-- what keeps it standing
	BlockReason: string?, -- "Car" | "Other" | "Stop" | nil
	BlockedBy: Car?,
	CycleSince: number?,
	IgnoreCarsUntil: number,
	StandingSince: number?,
}

local routes: { TrafficMath.Route } = {}
local cars: { Car } = {}
local folder: Folder? = nil
local nextId = 0
local random = Random.new()

for _, route in TrafficRoutes do
	table.insert(routes, route)
end
table.sort(routes, function(a, b)
	return a.Id < b.Id
end)

local function flat(vector: Vector3): Vector3
	return Vector3.new(vector.X, 0, vector.Z)
end

local function playerPositions(): { Vector3 }
	local positions = {}
	for _, player in Players:GetPlayers() do
		local _, _, root = PlayerService.GetAliveCharacter(player)
		if root then
			table.insert(positions, root.Position)
		end
	end
	return positions
end

local function nearestPlayerDistance(positions: { Vector3 }, point: Vector3): number
	local best = math.huge
	for _, position in positions do
		best = math.min(best, (flat(position) - flat(point)).Magnitude)
	end
	return best
end

--[[ Car models ------------------------------------------------------------------------ ]]

local function buildModel(route: TrafficMath.Route, id: number): Model
	local model = Instance.new("Model")
	model.Name = "TrafficCar" .. id
	model.ModelStreamingMode = Enum.ModelStreamingMode.Persistent

	local root = Primitives.Box(model, DEPOT, Vector3.new(1, 1, 1), Enum.Material.SmoothPlastic,
		Color3.new(0, 0, 0), { Name = "Root", Transparency = 1, CanCollide = false, CanQuery = false })
	model.PrimaryPart = root

	local colors = TrafficConfig.Colors
	local pickup = random:NextNumber() < TrafficConfig.PickupChance
	local body = Props.ParkedCar(model, DEPOT, colors[random:NextInteger(1, #colors)],
		if pickup then "Pickup" else nil)
	body.Name = "Body"
	local length = if pickup then 17 else 15

	-- lenses that glow at night (EnvironmentController) and one headlight beam
	local decor = { CanCollide = false, CastShadow = false, CanQuery = false }
	for _, x in { -2.3, 2.3 } do
		local head = Primitives.Box(model, DEPOT * CFrame.new(x, 2.6, -length / 2 - 0.08), Vector3.new(1.1, 0.5, 0.06),
			Enum.Material.SmoothPlastic, Color3.fromRGB(255, 236, 200), decor)
		Primitives.Tag(head, Tags.NightLamp)
		local tail = Primitives.Box(model, DEPOT * CFrame.new(x, 2.6, length / 2 + 0.08), Vector3.new(1.1, 0.4, 0.06),
			Enum.Material.SmoothPlastic, Color3.fromRGB(200, 30, 30), decor)
		Primitives.Tag(tail, Tags.NightLamp)
	end
	local beamHolder = Primitives.Box(model, DEPOT * CFrame.new(0, 2.6, -length / 2 - 0.1), Vector3.new(0.2, 0.2, 0.2),
		Enum.Material.SmoothPlastic, Color3.new(0, 0, 0), {
			Name = "Headlight",
			Transparency = 1,
			CanCollide = false,
			CanQuery = false,
			CastShadow = false,
		})
	local beam = Primitives.Light(beamHolder, "SpotLight", {
		Face = Enum.NormalId.Front,
		Brightness = 2.4,
		Range = 46,
		Angle = 70,
		Color = Color3.fromRGB(255, 236, 200),
		Shadows = false,
		Enabled = false,
	})
	Primitives.Tag(beam, Tags.NightLight)

	model:SetAttribute(Attr.TrafficRoute, route.Id)
	return model
end

--[[ Spawning -------------------------------------------------------------------------- ]]

local function publish(car: Car, plan: TrafficMath.Plan)
	-- the clients wrap s themselves; wrapping here only keeps the numbers small
	local wrapped = table.clone(plan)
	wrapped.S0 = TrafficMath.Wrap(car.Route, plan.S0)
	car.Plan = wrapped
	car.Model:SetAttribute(Attr.TrafficPlan, TrafficMath.EncodePlan(wrapped))
end

local function despawn(car: Car)
	local index = table.find(cars, car)
	if index then
		table.remove(cars, index)
	end
	car.Model:Destroy()
end

local function despawnAll()
	for index = #cars, 1, -1 do
		despawn(cars[index])
	end
end

local function spawnPoint(route: TrafficMath.Route, players: { Vector3 }): number?
	local bestS, bestDistance = nil, -1
	for _ = 1, 10 do
		local s = random:NextNumber() * route.Total
		local position = TrafficMath.PositionAt(route, s)
		local distance = nearestPlayerDistance(players, position)
		local free = distance >= TrafficConfig.SpawnMinDistance
		if free then
			for _, other in cars do
				if (other.Position - position).Magnitude < TrafficConfig.SpawnSpacing then
					free = false
					break
				end
				if other.Route == route then
					local ahead = TrafficMath.Ahead(route, s, other.S)
					if ahead < TrafficConfig.SpawnSpacing or route.Total - ahead < TrafficConfig.SpawnSpacing then
						free = false
						break
					end
				end
			end
		end
		if free and route.Stops then
			for _, stop in route.Stops do
				if TrafficMath.Ahead(route, s, stop.S) < 30 then
					free = false -- not right in front of a junction
					break
				end
			end
		end
		if free and distance > bestDistance then
			bestS, bestDistance = s, distance
		end
	end
	return bestS
end

local function spawnCar(players: { Vector3 }, now: number): boolean
	-- the longer a route, the more cars on it
	local total = 0
	for _, route in routes do
		total += route.Total
	end
	local pick = random:NextNumber() * total
	local chosen = routes[#routes]
	for _, route in routes do
		pick -= route.Total
		if pick <= 0 then
			chosen = route
			break
		end
	end

	local s = spawnPoint(chosen, players)
	if s == nil or folder == nil then
		return false
	end
	nextId += 1
	local speed = TrafficMath.AllowedSpeed(chosen, s, LOOKAHEAD, BRAKING)
	local frame = TrafficMath.FrameAt(chosen, s)
	local car: Car = {
		Id = nextId,
		Route = chosen,
		Model = buildModel(chosen, nextId),
		Plan = TrafficMath.NewPlan(s, speed, speed, TrafficConfig.Acceleration, BRAKING, now),
		S = s,
		Speed = speed,
		Position = frame.Position,
		Heading = frame.LookVector,
		StopDone = {},
		WaitingAt = nil,
		WaitSince = 0,
		BlockReason = nil,
		BlockedBy = nil,
		CycleSince = nil,
		IgnoreCarsUntil = 0,
		StandingSince = nil,
	}
	CollectionService:AddTag(car.Model, Tags.TrafficCar)
	publish(car, car.Plan)
	car.Model.Parent = folder
	table.insert(cars, car)
	return true
end

-- One car more or less per call, towards the number the clock asks for.
local function balance(now: number)
	if SessionService.GetPhase() ~= Constants.Phases.Playing or not TrafficConfig.Enabled then
		if #cars > 0 then
			despawnAll()
		end
		return
	end
	local players = playerPositions()
	if #players == 0 then
		return
	end
	local target = math.min(TrafficConfig.MaxCars,
		TrafficMath.CountForHour(TrafficConfig.Density, EnvironmentService.GetClockTime()))

	-- cars that have stood for a long time (a vehicle left across the road) go away
	for index = #cars, 1, -1 do
		local car = cars[index]
		if car.StandingSince and now - car.StandingSince > TrafficConfig.StuckDespawnSeconds
			and nearestPlayerDistance(players, car.Position) >= TrafficConfig.SpawnMinDistance * 0.6 then
			despawn(car)
		end
	end

	if #cars > target then
		local farthest, farthestDistance = nil, TrafficConfig.SpawnMinDistance
		for _, car in cars do
			local distance = nearestPlayerDistance(players, car.Position)
			if distance >= farthestDistance then
				farthest, farthestDistance = car, distance
			end
		end
		if farthest then
			despawn(farthest)
		end
	elseif #cars < target then
		spawnCar(players, now)
	end
end

--[[ Driving --------------------------------------------------------------------------- ]]

local function gatherObstacles(): { Obstacle }
	local obstacles: { Obstacle } = {}
	for _, player in Players:GetPlayers() do
		if player:GetAttribute(Attr.InGame) == true then
			local _, _, root = PlayerService.GetAliveCharacter(player)
			if root then
				table.insert(obstacles, { Position = root.Position, Radius = TrafficConfig.PlayerRadius })
			end
		end
	end
	for _, instance in CollectionService:GetTagged(Tags.Vehicle) do
		if instance:IsA("Model") and instance:IsDescendantOf(workspace) then
			table.insert(obstacles, { Position = instance:GetPivot().Position, Radius = TrafficConfig.VehicleRadius })
		end
	end
	for _, tag in { Tags.Pedestrian, Tags.NPC, Tags.Enemy } do
		for _, instance in CollectionService:GetTagged(tag) do
			if instance:IsA("Model") and instance:IsDescendantOf(workspace) then
				local part = instance.PrimaryPart or instance:FindFirstChild("HumanoidRootPart")
				if part and part:IsA("BasePart") then
					table.insert(obstacles, { Position = part.Position, Radius = TrafficConfig.PedestrianRadius })
				end
			end
		end
	end
	return obstacles
end

-- True if no other car is in the junction or driving towards it.
local function junctionClear(stop: TrafficMath.Stop, self: Car): boolean
	for _, other in cars do
		if other ~= self then
			local offset = flat(stop.Junction - other.Position)
			local distance = offset.Magnitude
			if distance < TrafficConfig.JunctionRadius then
				return false
			end
			if distance < TrafficConfig.JunctionApproach and other.Speed > 1
				and other.Heading:Dot(offset.Unit) > 0.5 then
				return false
			end
		end
	end
	return true
end

local function decide(car: Car, obstacles: { Obstacle }, now: number)
	local route = car.Route
	local s, v = car.S, car.Speed
	local limit = TrafficMath.AllowedSpeed(route, s, LOOKAHEAD, BRAKING)
	local halfWidth = TrafficConfig.LaneHalfWidth
	local reach = LOOKAHEAD + HALF_LENGTH + 10
	local stopDistance: number? = nil
	local reason: string? = nil
	local blocker: Car? = nil

	local function consider(distance: number, why: string, who: Car?)
		if stopDistance == nil or distance < stopDistance then
			stopDistance, reason, blocker = distance, why, who
		end
	end

	for _, obstacle in obstacles do
		if (obstacle.Position - car.Position).Magnitude <= reach then
			local along = TrafficMath.DistanceAhead(route, s, LOOKAHEAD, obstacle.Position, halfWidth + obstacle.Radius)
			if along then
				consider(along - HALF_LENGTH - obstacle.Radius - TrafficConfig.StopGap, "Other")
			end
		end
	end

	if now >= car.IgnoreCarsUntil then
		for _, other in cars do
			if other ~= car and (other.Position - car.Position).Magnitude <= reach then
				local along = TrafficMath.DistanceAhead(route, s, LOOKAHEAD, other.Position,
					halfWidth + TrafficConfig.TrafficCarRadius)
				if along then
					-- oncoming traffic on the other lane is not in the way; traffic going the same
					-- way or crossing is
					local pathHeading = TrafficMath.FrameAt(route, s + along).LookVector
					local dot = pathHeading:Dot(other.Heading)
					if dot > -0.7 then
						local extent = if dot > 0.7 then HALF_LENGTH else TrafficConfig.TrafficCarRadius
						consider(along - HALF_LENGTH - extent - TrafficConfig.StopGap, "Car", other)
					end
				end
			end
		end
	end

	if route.Stops then
		for index, stop in route.Stops do
			local distance = TrafficMath.Ahead(route, s, stop.S)
			if distance > LOOKAHEAD + 5 then
				-- passed (or still far ahead): it counts again next time round
				car.StopDone[index] = nil
				if car.WaitingAt == index then
					car.WaitingAt = nil
				end
			elseif not car.StopDone[index] then
				if stop.Kind == "Yield" then
					if junctionClear(stop, car) then
						if distance < TrafficConfig.YieldCommitDistance then
							car.StopDone[index] = true
						end
					else
						consider(distance, "Stop")
					end
				else
					if distance < 1.5 and v < STAND_SPEED then
						if car.WaitingAt ~= index then
							car.WaitingAt = index
							car.WaitSince = now
						end
						if now - car.WaitSince >= TrafficConfig.StopTime and junctionClear(stop, car) then
							car.StopDone[index] = true
							car.WaitingAt = nil
						end
					end
					if not car.StopDone[index] then
						consider(distance, "Stop")
					end
				end
			end
		end
	end

	local standing = v < STAND_SPEED and stopDistance ~= nil and stopDistance < 1
	car.BlockReason = if standing then reason else nil
	car.BlockedBy = if standing and reason == "Car" then blocker else nil
	if v < STAND_SPEED then
		car.StandingSince = car.StandingSince or now
	else
		car.StandingSince = nil
	end

	local plan = TrafficMath.Choose(s, v, limit, stopDistance, TrafficConfig.Acceleration, BRAKING, now)
	if TrafficMath.Differs(car.Plan, plan, now, TrafficConfig.ReplanHorizon, TrafficConfig.ReplanTolerance) then
		publish(car, plan)
	end
end

-- Cars that wait for each other in a circle: after DeadlockSeconds the one with the lowest
-- id ignores other traffic for a moment.
local function breakDeadlocks(now: number)
	for _, car in cars do
		local inCycle = false
		local lowest = car.Id
		local current = car.BlockedBy
		for _ = 1, #cars do
			if current == nil or current.BlockReason ~= "Car" then
				break
			end
			if current == car then
				inCycle = true
				break
			end
			lowest = math.min(lowest, current.Id)
			current = current.BlockedBy
		end
		if inCycle and car.BlockReason == "Car" then
			car.CycleSince = car.CycleSince or now
			if now - (car.CycleSince :: number) >= TrafficConfig.DeadlockSeconds and lowest == car.Id then
				car.IgnoreCarsUntil = now + TrafficConfig.DeadlockIgnoreSeconds
				car.CycleSince = nil
			end
		else
			car.CycleSince = nil
		end
	end
end

local function update(now: number)
	for _, car in cars do
		local s, v = TrafficMath.Evaluate(car.Plan, now)
		local frame = TrafficMath.FrameAt(car.Route, s)
		car.S, car.Speed = s, v
		car.Position, car.Heading = frame.Position, frame.LookVector
	end
	if #cars == 0 then
		return
	end
	local obstacles = gatherObstacles()
	for _, car in cars do
		decide(car, obstacles, now)
	end
	breakDeadlocks(now)
end

--[[ API ------------------------------------------------------------------------------- ]]

function TrafficService.GetCarCount(): number
	return #cars
end

function TrafficService.ClearAll()
	despawnAll()
end

function TrafficService.Init()
	local existing = workspace:FindFirstChild(Constants.Names.Traffic)
	if existing then
		existing:Destroy()
	end
	local newFolder = Instance.new("Folder")
	newFolder.Name = Constants.Names.Traffic
	newFolder.Parent = workspace
	folder = newFolder
end

function TrafficService.Start()
	WorldService.WaitUntilReady()
	local names = {}
	for _, route in routes do
		table.insert(names, ("%s %d studs"):format(route.Id, math.floor(route.Total)))
	end
	print(("[TrafficService] %d route(s): %s"):format(#routes, table.concat(names, ", ")))
	local nextBalance = 0
	while true do
		task.wait(TrafficConfig.TickInterval)
		local now = workspace:GetServerTimeNow()
		local ok, err = pcall(update, now)
		if not ok then
			warn("[TrafficService] update failed: " .. tostring(err))
		end
		if os.clock() >= nextBalance then
			nextBalance = os.clock() + TrafficConfig.SpawnInterval
			local balanced, balanceErr = pcall(balance, now)
			if not balanced then
				warn("[TrafficService] spawning failed: " .. tostring(balanceErr))
			end
		end
	end
end

return TrafficService
