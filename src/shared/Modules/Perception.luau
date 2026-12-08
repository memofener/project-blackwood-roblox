--[[
	Perception
	Pure sight and hearing rules for enemies (EnemyService) and the unit tests.

	Sight: a target is seen if there is a clear line of sight and it is either very close
	(CloseRange, any direction) or inside the vision cone and the sight range. The range
	shrinks at night, grows again for a lit flashlight or a floodlit area, and shrinks for
	crouching and in bad weather (rain, storm, fog: WeatherSight). While seen, awareness rises (fast up close, slowly at the edge of the range);
	unseen, it decays.

	Hearing: every noise has a radius (footsteps per movement state, attacks, jumps). An
	enemy hears it when it is inside that radius times the enemy's hearing multiplier.
	Rain and storms drown noise out: EnemyService scales every radius by the weather's
	Hearing factor (WeatherRadius). Walls do not block sound in this version.

	vision = Data/Enemies[...].Vision, hearing = Data/Enemies[...].Hearing
]]

local Perception = {}

export type SightContext = {
	Distance: number,
	AngleDegrees: number, -- between the enemy's facing and the direction to the target
	LineOfSight: boolean,
	Crouching: boolean,
	FlashlightOn: boolean,
	Daylight: number, -- 0 (night) .. 1 (day), Perception.Daylight
	Lit: boolean, -- inside a floodlit area
	WeatherSight: number?, -- Config/Environment weather Sight factor (nil = 1)
}

-- 0 at night, 1 by day: full daylight from 07:00 to 18:00, dark from 20:00 to 05:00,
-- linear in between.
function Perception.Daylight(hour: number): number
	hour %= 24
	if hour >= 7 and hour <= 18 then
		return 1
	elseif hour > 5 and hour < 7 then
		return (hour - 5) / 2
	elseif hour > 18 and hour < 20 then
		return (20 - hour) / 2
	end
	return 0
end

function Perception.SightRange(vision, context: SightContext): number
	local light = if context.Lit then 1 else math.clamp(context.Daylight, 0, 1)
	local nightRange = vision.Range * vision.NightMultiplier
	local range = nightRange + (vision.Range - nightRange) * light
	if context.FlashlightOn then
		range = math.min(vision.Range, range * vision.FlashlightMultiplier)
	end
	if context.Crouching then
		range *= vision.CrouchMultiplier
	end
	return range * math.clamp(context.WeatherSight or 1, 0, 1)
end

function Perception.CanSee(vision, context: SightContext): boolean
	if not context.LineOfSight then
		return false
	end
	if context.Distance <= vision.CloseRange then
		return true
	end
	if context.AngleDegrees > vision.ConeDegrees / 2 then
		return false
	end
	return context.Distance <= Perception.SightRange(vision, context)
end

-- Awareness gained per second while the target is seen (0 if it is not).
function Perception.SightGain(vision, context: SightContext): number
	if not Perception.CanSee(vision, context) then
		return 0
	end
	local range = math.max(Perception.SightRange(vision, context), vision.CloseRange, 0.001)
	local t = math.clamp(context.Distance / range, 0, 1)
	return vision.GainPerSecond + (vision.MinGainPerSecond - vision.GainPerSecond) * t
end

-- New awareness after dt seconds with the strongest sight gain of this tick.
function Perception.UpdateAwareness(awareness: number, gain: number, decayPerSecond: number, dt: number): number
	if gain > 0 then
		return math.min(1, awareness + gain * dt)
	end
	return math.max(0, awareness - decayPerSecond * dt)
end

-- Footstep noise radius of a player. footsteps = Config/Combat Footsteps,
-- crouchMultiplier = Config/Movement Crouch.NoiseMultiplier.
function Perception.FootstepRadius(footsteps, movementState: string, crouchMultiplier: number, moving: boolean): number
	if not moving then
		return 0
	end
	if movementState == "Sprint" then
		return footsteps.Sprint
	elseif movementState == "Crouch" then
		return footsteps.Walk * crouchMultiplier
	elseif movementState == "Downed" then
		return footsteps.Downed
	end
	return footsteps.Walk
end

-- A noise radius in the current weather (hearingFactor = weather Hearing, 0..1).
function Perception.WeatherRadius(radius: number, hearingFactor: number): number
	return radius * math.clamp(hearingFactor, 0, 1)
end

function Perception.CanHear(hearing, radius: number, distance: number): boolean
	return radius > 0 and distance <= radius * hearing.Multiplier
end

return Perception
