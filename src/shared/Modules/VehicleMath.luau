--[[
	VehicleMath
	Pure vehicle rules shared by VehicleService (server), VehicleController (client) and
	the unit tests. spec = Config/Vehicles Types[...], config = Config/Vehicles.

	Driving model: the throttle (-1..1, from the VehicleSeat) picks a mode:
	  Drive    throttle forward (and not rolling backwards): towards MaxSpeed * throttle
	  Reverse  throttle back while (nearly) stopped: towards -ReverseSpeed * |throttle|
	  Brake    the opposite pedal while moving: towards 0 with the brake torque
	  Coast    no throttle: towards 0 with a weak torque (engine braking)
	Each mode gives a target speed for the wheels, the motor torque and the acceleration
	limit; VehicleController turns them into HingeConstraint values.
]]

local VehicleMath = {}

local DEADZONE = 0.05

export type DriveCommand = {
	Mode: string, -- "Drive" | "Reverse" | "Brake" | "Coast"
	Target: number, -- studs/s, positive = forward
	Torque: number,
	Acceleration: number, -- studs/s²
}

-- Speed along the vehicle's facing (negative while rolling backwards).
function VehicleMath.ForwardSpeed(velocity: Vector3, lookVector: Vector3): number
	return velocity:Dot(lookVector)
end

function VehicleMath.Drive(throttle: number, forwardSpeed: number, spec): DriveCommand
	throttle = math.clamp(throttle, -1, 1)
	if math.abs(throttle) < DEADZONE then
		return { Mode = "Coast", Target = 0, Torque = spec.CoastTorque, Acceleration = spec.CoastDeceleration }
	end
	local brake = { Mode = "Brake", Target = 0, Torque = spec.BrakeTorque, Acceleration = spec.BrakeDeceleration }
	if throttle > 0 then
		if forwardSpeed < -spec.BrakeSwitchSpeed then
			return brake
		end
		return { Mode = "Drive", Target = spec.MaxSpeed * throttle, Torque = spec.MotorTorque,
			Acceleration = spec.Acceleration }
	end
	if forwardSpeed > spec.BrakeSwitchSpeed then
		return brake
	end
	return { Mode = "Reverse", Target = spec.ReverseSpeed * throttle, Torque = spec.MotorTorque,
		Acceleration = spec.Acceleration }
end

-- Parked (no driver): held in place.
function VehicleMath.ParkingBrake(spec): DriveCommand
	return { Mode = "Brake", Target = 0, Torque = spec.BrakeTorque, Acceleration = spec.BrakeDeceleration }
end

-- HingeConstraint.AngularVelocity (rad/s) for a wheel speed in studs/s.
function VehicleMath.WheelAngularVelocity(speed: number, radius: number, driveSign: number): number
	return driveSign * speed / radius
end

-- HingeConstraint.MotorMaxAcceleration (rad/s²) for an acceleration in studs/s².
function VehicleMath.WheelAcceleration(acceleration: number, radius: number): number
	return acceleration / radius
end

-- Front-wheel servo angle in degrees. steer: -1 (left) .. 1 (right), from the seat.
-- Steering gets gentler with speed so the vehicle does not flip in fast turns.
function VehicleMath.SteerAngle(steer: number, forwardSpeed: number, spec, steerSign: number): number
	local share = math.clamp(math.abs(forwardSpeed) / spec.MaxSpeed, 0, 1)
	local limit = spec.MaxSteerAngle * (1 + (spec.HighSpeedSteer - 1) * share)
	return steerSign * math.clamp(steer, -1, 1) * limit
end

-- Engine noise radius for the guards (0 = too slow to be heard).
function VehicleMath.NoiseRadius(speed: number, maxSpeed: number, noise): number
	speed = math.abs(speed)
	if speed < noise.MinSpeed then
		return 0
	end
	local share = math.clamp(speed / maxSpeed, 0, 1)
	return noise.MinRadius + (noise.MaxRadius - noise.MinRadius) * share
end

-- Lying on its side or roof: the up vector's Y below the threshold.
function VehicleMath.IsFlipped(upY: number, threshold: number): boolean
	return upY < threshold
end

-- Highest believable horizontal speed for this vehicle (server sanity check).
function VehicleMath.SpeedLimit(spec, check): number
	return spec.MaxSpeed * check.Tolerance + check.Slack
end

--[[
	Seat for a player who wants in. occupied[i] = true if seat i is taken; seat 1 is the
	driver's. The driver's seat comes first when it is free, then the others in order.
	Returns nil when the vehicle is full.
]]
function VehicleMath.PickSeat(occupied: { boolean }, seatCount: number): number?
	for index = 1, seatCount do
		if not occupied[index] then
			return index
		end
	end
	return nil
end

-- Headlights: only with someone at the wheel, at night or in dim weather.
function VehicleMath.HeadlightsOn(hasDriver: boolean, night: boolean, weatherDim: number, dimThreshold: number): boolean
	return hasDriver and (night or weatherDim >= dimThreshold)
end

-- Speedometer value (studs/s shown as km/h, see Config/Vehicles).
function VehicleMath.DisplaySpeed(speed: number): number
	return math.floor(math.abs(speed) + 0.5)
end

return VehicleMath
