--[[
	Vehicles (builder)
	Builds a drivable physics vehicle from Config/Vehicles Types (Phase 8a). VehicleService
	calls it; the world builder does not (vehicles can be reset and rebuilt at any time).

	Model layout (vehicle space: X right, Y up from the ground, -Z forward):
	  Chassis       PrimaryPart, the only heavy body part (low centre of mass)
	  body parts    deck, hood, cab, bed, bumpers, lights: welded to the chassis, massless
	  Seat_1        VehicleSeat (the driver); Seat_2.. Seat (passengers)
	  Wheel_FL ..   wheels (cylinders), each on a Motor hinge "Motor_<wheel>"
	  Knuckle_FL/FR front wheel carriers, turned by Servo hinges "Steer_FL" / "Steer_FR"
	The hinges sit in the Chassis. Every part is in the "Vehicles" collision group, so the
	wheels may overlap the body without fighting it.

	PLACEHOLDER LOOK: boxes and cylinders like the rest of the blockout (docs/ASSETS.md:
	a real vehicle mesh is an open slot). The physics setup is what matters here.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Constants = require(Shared.Constants)
local VehiclesConfig = require(Shared.Config.Vehicles)

local Primitives = require(script.Parent.Primitives)

local Attr = Constants.Attributes
local M = Enum.Material

local Vehicles = {}

local function rgb(r, g, b)
	return Color3.fromRGB(r, g, b)
end

local TIRE = rgb(26, 26, 28)
local HUB = rgb(150, 150, 146)
local GLASS = rgb(40, 50, 58)
local TRIM = rgb(48, 48, 50)

-- Wheel names with their side (-1 left, 1 right) and axle (-1 front, 1 rear).
local WHEELS = {
	{ Name = "FL", Side = -1, Axle = -1 },
	{ Name = "FR", Side = 1, Axle = -1 },
	{ Name = "RL", Side = -1, Axle = 1 },
	{ Name = "RR", Side = 1, Axle = 1 },
}

-- An attachment in `part` at a world CFrame.
local function attach(part: BasePart, name: string, world: CFrame): Attachment
	local attachment = Instance.new("Attachment")
	attachment.Name = name
	attachment.CFrame = part.CFrame:ToObjectSpace(world)
	attachment.Parent = part
	return attachment
end

local function hinge(parent: Instance, name: string, a0: Attachment, a1: Attachment): HingeConstraint
	local constraint = Instance.new("HingeConstraint")
	constraint.Name = name
	constraint.Attachment0 = a0
	constraint.Attachment1 = a1
	constraint.Visible = false
	constraint.Parent = parent
	return constraint
end

--[[
	Builds a vehicle of `typeName` standing at `base` (ground level, LookVector = front)
	into `parent`. Returns the model, still anchored: the caller parents it and calls
	Vehicles.Release once it is in place.
]]
function Vehicles.Build(parent: Instance, typeName: string, base: CFrame, color: Color3, id: number): Model
	local spec = VehiclesConfig.Types[typeName]
	assert(spec, ("[Vehicles] unknown vehicle type '%s'"):format(tostring(typeName)))

	local model = Instance.new("Model")
	model.Name = ("Vehicle_%d_%s"):format(id, typeName)
	model:SetAttribute(Attr.VehicleType, typeName)
	model:SetAttribute(Attr.VehicleId, id)

	local function at(x: number, y: number, z: number): CFrame
		return base * CFrame.new(x, y, z)
	end

	local length, width = spec.Length, spec.Width
	local radius = spec.WheelRadius
	local halfLength = length / 2
	local cabFront, cabBack = -3.8, 1.0

	-- chassis: the heavy floor between the wheels
	local chassis = Primitives.Box(model, at(0, 2.3, 0), Vector3.new(width - 2.2, 1, length - 1), M.Metal, TRIM,
		{ Name = "Chassis", CustomPhysicalProperties = PhysicalProperties.new(1.6, 0.3, 0.1) })
	model.PrimaryPart = chassis

	local body: { BasePart } = {}
	local function part(cf: CFrame, size: Vector3, material: Enum.Material, partColor: Color3, props): BasePart
		local created = Primitives.Box(model, cf, size, material, partColor, props)
		table.insert(body, created)
		return created
	end
	local decor = { CanCollide = false, CastShadow = false, CanQuery = false }

	-- deck (cab floor and load bed), hood, bumpers
	part(at(0, 3.2, 0), Vector3.new(width, 0.6, length), M.Metal, color)
	part(at(0, 4.2, (-halfLength + cabFront) / 2), Vector3.new(width - 0.2, 1.4, cabFront + halfLength), M.Metal, color,
		{ Name = "Hood" })
	part(at(0, 3.1, -halfLength - 0.25), Vector3.new(width + 0.1, 0.7, 0.5), M.Metal, HUB, { Name = "FrontBumper" })
	part(at(0, 3.1, halfLength + 0.25), Vector3.new(width + 0.1, 0.7, 0.5), M.Metal, HUB, { Name = "RearBumper" })

	-- cab: side walls with windows, back wall, roof, windscreen
	local cabLength = cabBack - cabFront
	local cabZ = (cabFront + cabBack) / 2
	for _, side in { -1, 1 } do
		part(at(side * (width / 2 - 0.15), 4.55, cabZ), Vector3.new(0.3, 2.1, cabLength), M.Metal, color)
		part(at(side * (width / 2 - 0.15), 7, cabZ), Vector3.new(0.25, 2.8, cabLength - 0.6), M.Glass, GLASS,
			{ Transparency = 0.45, CastShadow = false })
	end
	part(at(0, 5.95, cabBack - 0.15), Vector3.new(width - 0.6, 4.9, 0.3), M.Metal, color)
	part(at(0, 7.1, cabBack - 0.32), Vector3.new(width - 2, 1.6, 0.1), M.Glass, GLASS,
		{ Transparency = 0.4, CastShadow = false, CanCollide = false })
	part(at(0, 8.6, cabZ), Vector3.new(width - 0.2, 0.4, cabLength), M.Metal, color, { Name = "Roof" })
	part(at(0, 7, cabFront + 0.1), Vector3.new(width - 0.6, 2.8, 0.2), M.Glass, GLASS,
		{ Name = "Windscreen", Transparency = 0.5, CastShadow = false })
	part(at(0, 5.2, cabFront + 0.1), Vector3.new(width - 0.6, 0.6, 0.3), M.Metal, color)

	-- load bed: side walls and tailgate
	local bedLength = halfLength - cabBack
	local bedZ = (cabBack + halfLength) / 2
	for _, side in { -1, 1 } do
		part(at(side * (width / 2 - 0.15), 4.3, bedZ), Vector3.new(0.3, 1.6, bedLength), M.Metal, color)
	end
	part(at(0, 4.3, halfLength - 0.15), Vector3.new(width - 0.6, 1.6, 0.3), M.Metal, color, { Name = "Tailgate" })

	-- lights: headlights carry the SpotLights VehicleService switches
	for _, side in { -1, 1 } do
		local headlight = part(at(side * (width / 2 - 0.9), 4.3, -halfLength - 0.05), Vector3.new(1.2, 0.6, 0.15),
			M.SmoothPlastic, rgb(214, 210, 190), { Name = "Headlight", CanCollide = false, CastShadow = false })
		Primitives.Light(headlight, "SpotLight", {
			Name = "Beam",
			Face = Enum.NormalId.Front,
			Brightness = spec.Headlights.Brightness,
			Range = spec.Headlights.Range,
			Angle = spec.Headlights.Angle,
			Color = rgb(255, 240, 214),
			Shadows = false,
			Enabled = false,
		})
		part(at(side * (width / 2 - 0.7), 4.3, halfLength + 0.05), Vector3.new(0.9, 0.6, 0.15), M.SmoothPlastic,
			rgb(120, 22, 22), { Name = "Taillight", CanCollide = false, CastShadow = false })
	end
	part(at(0, 4.3, -halfLength - 0.08), Vector3.new(2.4, 0.9, 0.1), M.Metal, TRIM, decor) -- grille

	-- seats: the first is the driver's VehicleSeat
	for index, seatSpec in spec.Seats do
		local className = if index == 1 then "VehicleSeat" else "Seat"
		local seat = Instance.new(className) :: Seat
		seat.Name = "Seat_" .. index
		seat.Anchored = true
		seat.TopSurface = Enum.SurfaceType.Smooth
		seat.BottomSurface = Enum.SurfaceType.Smooth
		seat.Material = M.Fabric
		seat.Color = rgb(58, 44, 36)
		seat.Size = Vector3.new(2, 0.6, 2)
		seat.CFrame = at(seatSpec.Position.X, seatSpec.Position.Y, seatSpec.Position.Z)
		if seat:IsA("VehicleSeat") then
			seat.HeadsUpDisplay = false
			seat.MaxSpeed = 0 -- the legacy seat drive stays off: VehicleController drives
			seat.Torque = 0
			seat.TurnSpeed = 0
		end
		seat:SetAttribute(Attr.SeatIndex, index)
		seat:SetAttribute(Attr.ExitOffset, seatSpec.Exit)
		seat.Parent = model
		table.insert(body, seat)
	end

	for _, bodyPart in body do
		Primitives.Weld(chassis, bodyPart)
	end

	-- wheels: front ones on knuckles (steering), all four on motor hinges (drive)
	local wheelFriction = PhysicalProperties.new(0.9, 1.6, 0, 100, 1)
	local right = base.RightVector
	local up = base.UpVector
	for _, wheel in WHEELS do
		local x = wheel.Side * spec.Track / 2
		local z = wheel.Axle * spec.WheelBase / 2
		local center = at(x, radius, z)
		local tire = Primitives.Cylinder(model, center, spec.WheelWidth, radius * 2, M.SmoothPlastic, TIRE,
			{ Name = "Wheel_" .. wheel.Name, CustomPhysicalProperties = wheelFriction })
		local hub = Primitives.Cylinder(model, center * CFrame.new(wheel.Side * 0.05, 0, 0), spec.WheelWidth + 0.02,
			radius * 1.1, M.Metal, HUB, { CanCollide = false, CastShadow = false, CanQuery = false })
		Primitives.Weld(tire, hub)

		-- spin axis: the vehicle's right (attachment X axis)
		local spinFrame = CFrame.fromMatrix(center.Position, right, up)
		local carrier: BasePart = chassis
		if wheel.Axle < 0 then
			local knucklePosition = at(x - wheel.Side * 0.9, radius, z)
			local knuckle = Primitives.Box(model, knucklePosition, Vector3.new(0.8, 0.8, 0.8), M.Metal, TRIM, {
				Name = "Knuckle_" .. wheel.Name,
				CanCollide = false,
				CastShadow = false,
				CustomPhysicalProperties = PhysicalProperties.new(2, 0.3, 0),
			})
			-- steering axis: up (attachment X axis)
			local steerFrame = CFrame.fromMatrix(knucklePosition.Position, up, -right)
			local steer = hinge(chassis, "Steer_" .. wheel.Name, attach(chassis, "SteerA_" .. wheel.Name, steerFrame),
				attach(knuckle, "SteerB", steerFrame))
			steer.ActuatorType = Enum.ActuatorType.Servo
			steer.ServoMaxTorque = spec.SteerTorque
			steer.AngularSpeed = spec.SteerSpeed
			steer.TargetAngle = 0
			steer.LimitsEnabled = true
			steer.LowerAngle = -45
			steer.UpperAngle = 45
			carrier = knuckle
		end
		local motor = hinge(chassis, "Motor_" .. wheel.Name, attach(carrier, "SpinA_" .. wheel.Name, spinFrame),
			attach(tire, "SpinB", spinFrame))
		motor.ActuatorType = Enum.ActuatorType.Motor
		motor.AngularVelocity = 0
		motor.MotorMaxTorque = spec.BrakeTorque -- parked: held by the brake
		motor.MotorMaxAcceleration = spec.BrakeDeceleration / radius
	end

	for _, descendant in model:GetDescendants() do
		if descendant:IsA("BasePart") then
			descendant.CollisionGroup = VehiclesConfig.CollisionGroup
		end
	end
	return model
end

-- Lets physics take over (after the model is parented where it belongs).
function Vehicles.Release(model: Model)
	for _, descendant in model:GetDescendants() do
		if descendant:IsA("BasePart") then
			descendant.Anchored = false
		end
	end
end

return Vehicles
