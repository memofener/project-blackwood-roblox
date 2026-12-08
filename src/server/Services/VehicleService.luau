--[[
	VehicleService
	Drivable vehicles (Phase 8a): spawning, seats, ownership and supervision.

	Vehicles are physics models (World/Builder/Vehicles) placed from
	WorldLayout.Vehicles into Workspace.Vehicles once the world is ready.

	  Enter:     the "Vehicle" interaction (prompt on the vehicle) calls Enter: the server
	             seats the player in the driver's seat if it is free, else in the next
	             free passenger seat (VehicleMath.PickSeat). Sitting down by walking into a
	             seat works too: everything below reacts to the seats' Occupant changes,
	             however someone got there.
	  Driving:   the driver becomes the network owner of the vehicle and drives it from
	             their client (VehicleController). Without a driver the server owns it and
	             holds it with the brake.
	  Exit:      jumping (Space / A / the jump button) leaves the seat (Roblox default).
	             The server then puts the player beside the vehicle at the seat's exit
	             point (or the nearest free spot) and hands their character back to them.
	  Rules:     only during play, never while downed or during a cutscene (players are
	             put out). NPCs and guards cannot sit in vehicles.
	  Checks:    a vehicle faster than VehicleMath.SpeedLimit for several checks in a row
	             is taken back by the server for a moment (speed hack / physics glitch).
	             A vehicle on its side or roof is set back on its wheels after a few
	             seconds at rest. One that fell out of the world, or stood abandoned far
	             from its spot, goes back to its spot.
	  Extras:    headlights at night and in dim weather, a horn (VehicleHorn remote), and
	             engine noise that guards can hear (CombatService.MakeNoise).

	Vehicles never hurt anyone: running into people only pushes (no damage code).
]]

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local PhysicsService = game:GetService("PhysicsService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Constants = require(Shared.Constants)
local VehiclesConfig = require(Shared.Config.Vehicles)
local WorldLayout = require(Shared.Data.WorldLayout)
local Signal = require(Shared.Modules.Signal)
local VehicleMath = require(Shared.Modules.VehicleMath)

local NetServer = require(script.Parent.Parent.Net.NetServer)
local VehicleBuilder = require(script.Parent.Parent.World.Builder.Vehicles)
local CombatService = require(script.Parent.CombatService)
local CutsceneService = require(script.Parent.CutsceneService)
local EnvironmentService = require(script.Parent.EnvironmentService)
local HealthService = require(script.Parent.HealthService)
local MovementService = require(script.Parent.MovementService)
local PlayerService = require(script.Parent.PlayerService)
local SessionService = require(script.Parent.SessionService)
local WorldService = require(script.Parent.WorldService)

local Attr = Constants.Attributes
local Config = VehiclesConfig

local HEADLIGHT_INTERVAL = 1
local ROOT_HEIGHT = 3 -- HumanoidRootPart height above the ground
local EXIT_BOX = Vector3.new(2.6, 4.6, 2.6)

local VehicleService = {}

VehicleService.Entered = Signal.new() -- (player, model, seatIndex)
VehicleService.Exited = Signal.new() -- (player, model)

type Vehicle = {
	Id: number,
	Placement: any,
	Spec: any,
	Model: Model,
	Chassis: BasePart,
	PivotOffset: CFrame, -- the chassis in vehicle space
	SpawnBase: CFrame,
	Seats: { any }, -- Seat_1 is a VehicleSeat, the others are Seats
	Occupants: { [number]: Player },
	Motors: { HingeConstraint },
	Servos: { HingeConstraint },
	Roots: { BasePart }, -- assembly roots: chassis, wheels, knuckles
	Beams: { Light },
	HeadlightParts: { BasePart },
	Driver: Player?,
	HeadlightsOn: boolean,

	LastPosition: Vector3,
	LastSampleAt: number,
	Speed: number, -- horizontal studs/s from the last check
	Violations: number,
	Reclaimed: boolean, -- the server took it back from the driver for a moment
	ReclaimUntil: number,
	FlippedSince: number?,
	IdleSince: number?,
	NextNoise: number,
	Busy: boolean, -- being reset or set upright
	Connections: { RBXScriptConnection },
}

local folder: Folder
local vehicles: { [number]: Vehicle } = {}
local byModel: { [Model]: Vehicle } = {}
local lastEnter: { [Player]: number } = {}
local lastHorn: { [Player]: number } = {}

--[[ Helpers -------------------------------------------------------------------------- ]]

local function flat(vector: Vector3): Vector3
	return Vector3.new(vector.X, 0, vector.Z)
end

local function setOwner(vehicle: Vehicle, player: Player?)
	for _, root in vehicle.Roots do
		if root.Parent and not root.Anchored then
			pcall(root.SetNetworkOwner, root, player)
		end
	end
end

-- The server's own hinge values: used whenever the server simulates the vehicle.
local function applyParkingBrake(vehicle: Vehicle)
	local command = VehicleMath.ParkingBrake(vehicle.Spec)
	local radius = vehicle.Spec.WheelRadius
	for _, motor in vehicle.Motors do
		motor.AngularVelocity = 0
		motor.MotorMaxTorque = command.Torque
		motor.MotorMaxAcceleration = VehicleMath.WheelAcceleration(command.Acceleration, radius)
	end
	for _, servo in vehicle.Servos do
		servo.TargetAngle = 0
	end
end

local function canRide(player: Player): boolean
	return SessionService.GetPhase() == Constants.Phases.Playing
		and HealthService.IsStanding(player)
		and player:GetAttribute(Attr.Downed) ~= true
		and not CutsceneService.IsPlaying()
end

-- Removes whoever sits in the seat (the SeatWeld is what keeps them there).
local function clearSeat(seat: any)
	local weld = seat:FindFirstChild("SeatWeld")
	if weld then
		weld:Destroy()
	end
	local occupant = seat.Occupant
	if occupant then
		occupant.Sit = false
	end
end

local function groundBelow(position: Vector3, exclude: { Instance }): Vector3?
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = exclude
	params.RespectCanCollide = true
	local hit = workspace:Raycast(position + Vector3.new(0, 6, 0), Vector3.new(0, -40, 0), params)
	return if hit then hit.Position else nil
end

-- The vehicle's ground origin right now (yaw only, so a tilted vehicle still gives a level frame).
local function levelBase(vehicle: Vehicle): CFrame
	local base = vehicle.Chassis.CFrame * vehicle.PivotOffset:Inverse()
	local look = flat(base.LookVector)
	if look.Magnitude < 0.1 then
		look = flat(base.UpVector)
	end
	if look.Magnitude < 0.1 then
		look = Vector3.new(0, 0, -1)
	end
	return CFrame.lookAt(base.Position, base.Position + look.Unit)
end

--[[ Getting out ---------------------------------------------------------------------- ]]

-- Puts a player who just left a seat beside the vehicle and gives their character back.
local function placeOutside(vehicle: Vehicle, player: Player, seat: BasePart)
	local character, humanoid, root = PlayerService.GetAliveCharacter(player)
	if not character or not humanoid or not root or humanoid.SeatPart ~= nil then
		return
	end
	pcall(root.SetNetworkOwner, root, player)

	local base = levelBase(vehicle)
	local exit = seat:GetAttribute(Attr.ExitOffset)
	local offset = if typeof(exit) == "Vector3" then exit else Vector3.new(-6.5, 3, 0)
	local halfLength = vehicle.Spec.Length / 2
	local candidates = {
		offset,
		Vector3.new(-offset.X, offset.Y, offset.Z),
		Vector3.new(0, 3, halfLength + 4),
		Vector3.new(0, 3, -halfLength - 4),
		Vector3.new(0, 11, 0), -- on the roof, if everything around is blocked
	}
	local overlap = OverlapParams.new()
	overlap.FilterType = Enum.RaycastFilterType.Exclude
	overlap.FilterDescendantsInstances = { vehicle.Model, character }
	overlap.RespectCanCollide = true
	local exclude = { vehicle.Model, character }

	for _, candidate in candidates do
		local point = base:PointToWorldSpace(candidate)
		local ground = groundBelow(point, exclude)
		if ground then
			local position = ground + Vector3.new(0, ROOT_HEIGHT, 0)
			if #workspace:GetPartBoundsInBox(CFrame.new(position), EXIT_BOX, overlap) == 0 then
				MovementService.IgnoreSpeedCheck(player, 2)
				character:PivotTo(CFrame.lookAt(position, position + base.LookVector))
				return
			end
		end
	end
	-- nowhere free: Roblox's own jump-out position stays
	MovementService.IgnoreSpeedCheck(player, 2)
end

--[[ Seats ---------------------------------------------------------------------------- ]]

local function setDriver(vehicle: Vehicle, player: Player?)
	vehicle.Driver = player
	vehicle.Violations = 0
	if player then
		if not vehicle.Reclaimed and not vehicle.Busy then
			setOwner(vehicle, player)
		end
	else
		applyParkingBrake(vehicle)
		setOwner(vehicle, nil)
	end
end

local function onOccupantChanged(vehicle: Vehicle, index: number)
	local seat = vehicle.Seats[index]
	local humanoid = seat.Occupant
	local player = if humanoid then Players:GetPlayerFromCharacter(humanoid.Parent) else nil
	local previous = vehicle.Occupants[index]

	if previous and previous ~= player then
		vehicle.Occupants[index] = nil
		if index == 1 then
			setDriver(vehicle, nil)
		end
		task.defer(placeOutside, vehicle, previous, seat)
		VehicleService.Exited:Fire(previous, vehicle.Model)
	end

	if humanoid and not player then
		-- an NPC or a guard walked into the seat: never again
		humanoid:SetStateEnabled(Enum.HumanoidStateType.Seated, false)
		task.defer(clearSeat, seat)
		return
	end
	if player and previous ~= player then
		if not canRide(player) or vehicle.Busy then
			task.defer(clearSeat, seat)
			return
		end
		vehicle.Occupants[index] = player
		if index == 1 then
			setDriver(vehicle, player)
		end
		NetServer.FireAllClients("PlaySound", "VehicleDoor", seat.Position)
		VehicleService.Entered:Fire(player, vehicle.Model, index)
	end
end

local function ejectAll(vehicle: Vehicle)
	for _, seat in vehicle.Seats do
		if seat.Occupant then
			clearSeat(seat)
		end
	end
end

--[[ Recovery ------------------------------------------------------------------------- ]]

local function stopMotion(vehicle: Vehicle)
	for _, root in vehicle.Roots do
		root.AssemblyLinearVelocity = Vector3.zero
		root.AssemblyAngularVelocity = Vector3.zero
	end
end

-- Moves the vehicle (server-owned for the moment) so its ground origin is at `base`.
local function moveTo(vehicle: Vehicle, base: CFrame)
	vehicle.Busy = true
	setOwner(vehicle, nil)
	applyParkingBrake(vehicle)
	vehicle.Model:PivotTo(base * vehicle.PivotOffset)
	stopMotion(vehicle)
	vehicle.LastPosition = vehicle.Chassis.Position
	vehicle.FlippedSince = nil
	vehicle.IdleSince = nil
	task.delay(0.4, function()
		vehicle.Busy = false
		if vehicle.Driver and not vehicle.Reclaimed then
			setOwner(vehicle, vehicle.Driver)
		end
	end)
end

local function resetToSpawn(vehicle: Vehicle, reason: string)
	ejectAll(vehicle)
	moveTo(vehicle, vehicle.SpawnBase)
	print(("[VehicleService] vehicle #%d back to its spot (%s)"):format(vehicle.Id, reason))
end

local function setUpright(vehicle: Vehicle)
	local base = levelBase(vehicle)
	local ground = groundBelow(base.Position, { vehicle.Model }) or base.Position
	local upright = CFrame.lookAt(ground, ground + base.LookVector) * CFrame.new(0, Config.FlipRecovery.Lift, 0)
	moveTo(vehicle, upright)
end

--[[ Supervision ---------------------------------------------------------------------- ]]

local function nearestPlayerDistance(position: Vector3): number
	local best = math.huge
	for _, player in Players:GetPlayers() do
		local _, _, root = PlayerService.GetAliveCharacter(player)
		if root then
			best = math.min(best, (root.Position - position).Magnitude)
		end
	end
	return best
end

local function setHeadlights(vehicle: Vehicle, on: boolean)
	if vehicle.HeadlightsOn == on then
		return
	end
	vehicle.HeadlightsOn = on
	vehicle.Model:SetAttribute(Attr.Headlights, on)
	for _, beam in vehicle.Beams do
		beam.Enabled = on
	end
	for _, part in vehicle.HeadlightParts do
		part.Material = if on then Enum.Material.Neon else Enum.Material.SmoothPlastic
	end
end

local function check(vehicle: Vehicle, now: number, updateLights: boolean)
	local chassis = vehicle.Chassis
	if vehicle.Busy or chassis.Parent == nil then
		return
	end
	local position = chassis.Position
	local elapsed = math.max(now - vehicle.LastSampleAt, 1e-3)
	vehicle.Speed = flat(position - vehicle.LastPosition).Magnitude / elapsed
	vehicle.LastPosition = position
	vehicle.LastSampleAt = now

	if position.Y < Config.Respawn.FallY then
		resetToSpawn(vehicle, "fell out of the world")
		return
	end

	-- nobody rides who should not (downed, cutscene, lobby)
	for index, player in vehicle.Occupants do
		if not canRide(player) then
			clearSeat(vehicle.Seats[index])
		end
	end

	-- speed sanity check (only a driver's client can push it this fast)
	local driver = vehicle.Driver
	if vehicle.Reclaimed then
		if now >= vehicle.ReclaimUntil then
			vehicle.Reclaimed = false
			if driver then
				setOwner(vehicle, driver) -- the pause is over: back to the driver
			end
		end
	elseif driver then
		local limit = VehicleMath.SpeedLimit(vehicle.Spec, Config.SpeedCheck)
		if vehicle.Speed > limit then
			vehicle.Violations += 1
			if vehicle.Violations >= Config.SpeedCheck.ViolationsBeforeReclaim then
				warn(("[VehicleService] vehicle #%d driven by %s moved %.0f studs/s (limit %.0f): taken back")
					:format(vehicle.Id, driver.Name, vehicle.Speed, limit))
				vehicle.Violations = 0
				vehicle.Reclaimed = true
				vehicle.ReclaimUntil = now + Config.SpeedCheck.ReclaimSeconds
				setOwner(vehicle, nil)
				applyParkingBrake(vehicle)
				stopMotion(vehicle)
			end
		else
			vehicle.Violations = 0
		end
	end

	-- on its side or roof: set upright once it has come to rest
	if VehicleMath.IsFlipped(chassis.CFrame.UpVector.Y, Config.FlipRecovery.UpDot)
		and vehicle.Speed < Config.FlipRecovery.MaxSpeed then
		vehicle.FlippedSince = vehicle.FlippedSince or now
		if now - vehicle.FlippedSince >= Config.FlipRecovery.Seconds then
			setUpright(vehicle)
			return
		end
	else
		vehicle.FlippedSince = nil
	end

	-- abandoned far from its spot: back to the spot
	if next(vehicle.Occupants) == nil then
		local away = flat(position - vehicle.SpawnBase.Position).Magnitude > Config.Respawn.Distance
		if away and nearestPlayerDistance(position) > Config.Respawn.NearbyRadius then
			vehicle.IdleSince = vehicle.IdleSince or now
			if now - vehicle.IdleSince >= Config.Respawn.IdleSeconds then
				resetToSpawn(vehicle, "abandoned")
				return
			end
		else
			vehicle.IdleSince = nil
		end
	else
		vehicle.IdleSince = nil
	end

	-- engine noise for the guards
	if driver and now >= vehicle.NextNoise then
		vehicle.NextNoise = now + Config.Noise.Interval
		local radius = VehicleMath.NoiseRadius(vehicle.Speed, vehicle.Spec.MaxSpeed, Config.Noise)
		if radius > 0 then
			CombatService.MakeNoise(position, radius, driver)
		end
	end

	if updateLights then
		setHeadlights(vehicle, VehicleMath.HeadlightsOn(driver ~= nil, EnvironmentService.IsNight(),
			EnvironmentService.GetWeatherFactor("Dim", 0), Config.HeadlightDim))
	end
end

--[[ Spawning ------------------------------------------------------------------------- ]]

local function spawnVehicle(id: number, placement)
	local position = placement.Position
	local base = CFrame.lookAt(position, position + placement.Facing)
	local model = VehicleBuilder.Build(folder, placement.Type, base, placement.Color, id)
	local spec = Config.Types[placement.Type]
	local chassis = model.PrimaryPart :: BasePart

	local vehicle: Vehicle = {
		Id = id,
		Placement = placement,
		Spec = spec,
		Model = model,
		Chassis = chassis,
		PivotOffset = base:ToObjectSpace(chassis.CFrame),
		SpawnBase = base,
		Seats = {},
		Occupants = {},
		Motors = {},
		Servos = {},
		Roots = { chassis },
		Beams = {},
		HeadlightParts = {},
		Driver = nil,
		HeadlightsOn = false,
		LastPosition = chassis.Position,
		LastSampleAt = os.clock(),
		Speed = 0,
		Violations = 0,
		Reclaimed = false,
		ReclaimUntil = 0,
		FlippedSince = nil,
		IdleSince = nil,
		NextNoise = 0,
		Busy = false,
		Connections = {},
	}
	for _, descendant in model:GetDescendants() do
		if descendant:IsA("Seat") or descendant:IsA("VehicleSeat") then
			local index = descendant:GetAttribute(Attr.SeatIndex)
			if type(index) == "number" then
				vehicle.Seats[index] = descendant :: any
			end
		elseif descendant:IsA("HingeConstraint") then
			if descendant.Name:sub(1, 6) == "Motor_" then
				table.insert(vehicle.Motors, descendant)
			elseif descendant.Name:sub(1, 6) == "Steer_" then
				table.insert(vehicle.Servos, descendant)
			end
		elseif descendant:IsA("BasePart") and (descendant.Name:sub(1, 6) == "Wheel_"
			or descendant.Name:sub(1, 8) == "Knuckle_") then
			table.insert(vehicle.Roots, descendant)
		elseif descendant:IsA("SpotLight") then
			table.insert(vehicle.Beams, descendant)
		end
		if descendant:IsA("BasePart") and descendant.Name == "Headlight" then
			table.insert(vehicle.HeadlightParts, descendant)
		end
	end

	-- the "Vehicle" interaction: a prompt on the chassis
	model:SetAttribute(Attr.InteractionType, "Vehicle")
	model:SetAttribute(Attr.ObjectText, spec.NameKey)
	CollectionService:AddTag(model, Constants.Tags.Interactable)
	CollectionService:AddTag(model, Constants.Tags.Vehicle)

	model.Parent = folder
	VehicleBuilder.Release(model)
	setDriver(vehicle, nil)

	for index, seat in vehicle.Seats do
		table.insert(vehicle.Connections, seat:GetPropertyChangedSignal("Occupant"):Connect(function()
			onOccupantChanged(vehicle, index)
		end))
	end
	vehicles[id] = vehicle
	byModel[model] = vehicle
end

--[[ API ------------------------------------------------------------------------------ ]]

-- Seats the player in `model` (driver first). Called by the Vehicle interaction.
function VehicleService.Enter(player: Player, model: Model)
	local vehicle = byModel[model]
	local _, humanoid = PlayerService.GetAliveCharacter(player)
	if not vehicle or not humanoid or vehicle.Busy or humanoid.SeatPart ~= nil then
		return
	end
	if not canRide(player) then
		return
	end
	local now = os.clock()
	if now - (lastEnter[player] or 0) < Config.EnterCooldown then
		return
	end
	lastEnter[player] = now
	local occupied = {}
	for index, seat in vehicle.Seats do
		occupied[index] = seat.Occupant ~= nil
	end
	local index = VehicleMath.PickSeat(occupied, #vehicle.Seats)
	if not index then
		NetServer.FireClient("Notify", player, { Key = "notify.vehicle_full", Kind = "Info" })
		return
	end
	vehicle.Seats[index]:Sit(humanoid)
end

-- The vehicle model the player sits in (and whether they drive it), or nil.
function VehicleService.GetVehicleOf(player: Player): (Model?, boolean)
	for _, vehicle in vehicles do
		for index, occupant in vehicle.Occupants do
			if occupant == player then
				return vehicle.Model, index == 1
			end
		end
	end
	return nil, false
end

-- Everyone out of every vehicle (story scenes that move the party).
function VehicleService.EjectAll()
	for _, vehicle in vehicles do
		ejectAll(vehicle)
	end
end

-- Every vehicle back to its spot (e.g. a new game).
function VehicleService.ResetAll()
	for _, vehicle in vehicles do
		resetToSpawn(vehicle, "reset")
	end
end

local function onHorn(player: Player)
	local model, driving = VehicleService.GetVehicleOf(player)
	if not model or not driving then
		return
	end
	local now = os.clock()
	if now - (lastHorn[player] or 0) < Config.Horn.Cooldown then
		return
	end
	lastHorn[player] = now
	local vehicle = byModel[model]
	NetServer.FireAllClients("PlaySound", "VehicleHorn", vehicle.Chassis.Position)
	CombatService.MakeNoise(vehicle.Chassis.Position, Config.Horn.NoiseRadius, player)
end

function VehicleService.Init()
	if not PhysicsService:IsCollisionGroupRegistered(Config.CollisionGroup) then
		PhysicsService:RegisterCollisionGroup(Config.CollisionGroup)
	end
	PhysicsService:CollisionGroupSetCollidable(Config.CollisionGroup, Config.CollisionGroup, false)

	local existing = workspace:FindFirstChild(Constants.Names.Vehicles)
	if existing then
		existing:Destroy()
	end
	folder = Instance.new("Folder")
	folder.Name = Constants.Names.Vehicles
	folder.Parent = workspace

	NetServer.On("VehicleHorn", onHorn)
	CutsceneService.Started:Connect(function()
		VehicleService.EjectAll()
	end)
	Players.PlayerRemoving:Connect(function(player)
		lastEnter[player] = nil
		lastHorn[player] = nil
	end)
end

function VehicleService.Start()
	WorldService.WaitUntilReady()
	for id, placement in WorldLayout.Vehicles do
		local ok, err = pcall(spawnVehicle, id, placement)
		if not ok then
			warn(("[VehicleService] vehicle #%d could not be built: %s"):format(id, tostring(err)))
		end
	end

	local nextLights = 0
	while true do
		task.wait(Config.CheckInterval)
		local now = os.clock()
		local updateLights = now >= nextLights
		if updateLights then
			nextLights = now + HEADLIGHT_INTERVAL
		end
		for _, vehicle in vehicles do
			local ok, err = pcall(check, vehicle, now, updateLights)
			if not ok then
				warn(("[VehicleService] check of vehicle #%d failed: %s"):format(vehicle.Id, tostring(err)))
			end
		end
	end
end

return VehicleService
