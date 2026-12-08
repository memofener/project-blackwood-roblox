--[[
	WeatherMath
	Pure weather rules shared by EnvironmentService (server: weather changes, lightning,
	guard perception), WeatherController (client: rain, flash, thunder) and the unit tests.
	No Roblox services: every random choice is passed in as a roll between 0 and 1.

	states  = Config/Environment Weather.States
	weather = Config/Environment Weather (MinDuration, MaxDuration, BlendSeconds, ...)
]]

local WeatherMath = {}

-- Linear blend from a to b, `elapsed` seconds into a change that takes blendSeconds.
function WeatherMath.Blend(a: number, b: number, elapsed: number, blendSeconds: number): number
	if blendSeconds <= 0 then
		return b
	end
	local t = math.clamp(elapsed / blendSeconds, 0, 1)
	return a + (b - a) * t
end

-- A numeric field (Sight, Hearing, Rain, ...) while the weather changes from `from` to
-- `to`. Missing states or fields count as `fallback`.
function WeatherMath.Factor(states, from: string?, to: string, key: string, elapsed: number, blendSeconds: number,
	fallback: number): number
	local function value(name: string?): number
		local state = name and states[name]
		local field = state and state[key]
		return if type(field) == "number" then field else fallback
	end
	return WeatherMath.Blend(value(from or to), value(to), elapsed, blendSeconds)
end

-- How long a state lasts (seconds). A state may override the global range.
function WeatherMath.Duration(states, weather, name: string, roll: number): number
	local state = states[name] or {}
	local minimum = state.MinDuration or weather.MinDuration
	local maximum = math.max(state.MaxDuration or weather.MaxDuration, minimum)
	return minimum + (maximum - minimum) * math.clamp(roll, 0, 1)
end

-- Weighted choice of the next state, never the current one. Names are walked in sorted
-- order so the same roll always gives the same answer.
function WeatherMath.PickNext(states, current: string, roll: number): string
	local names = {}
	local total = 0
	for name, state in states do
		if name ~= current and (state.Weight or 0) > 0 then
			table.insert(names, name)
			total += state.Weight
		end
	end
	if total <= 0 then
		return current
	end
	table.sort(names)
	local remaining = math.clamp(roll, 0, 1) * total
	for _, name in names do
		remaining -= states[name].Weight
		if remaining <= 0 then
			return name
		end
	end
	return names[#names]
end

-- Seconds until the next lightning strike.
function WeatherMath.NextStrikeDelay(lightning, roll: number): number
	return lightning.MinInterval + (lightning.MaxInterval - lightning.MinInterval) * math.clamp(roll, 0, 1)
end

-- Flat offset of a strike from the chosen player.
function WeatherMath.StrikeOffset(lightning, angleRoll: number, distanceRoll: number): Vector3
	local angle = math.clamp(angleRoll, 0, 1) * math.pi * 2
	local distance = lightning.MinDistance + (lightning.MaxDistance - lightning.MinDistance)
		* math.clamp(distanceRoll, 0, 1)
	return Vector3.new(math.cos(angle) * distance, 0, math.sin(angle) * distance)
end

-- Seconds between the flash and the thunder for a listener `distance` studs away.
function WeatherMath.ThunderDelay(distance: number, thunder): number
	return math.clamp(distance / thunder.SpeedOfSound, 0, thunder.MaxDelay)
end

-- Thunder loudness 0..1: full up close, fading out linearly to SilentDistance.
function WeatherMath.ThunderVolume(distance: number, thunder): number
	if distance <= thunder.FullVolumeDistance then
		return 1
	end
	if distance >= thunder.SilentDistance then
		return 0
	end
	return 1 - (distance - thunder.FullVolumeDistance) / (thunder.SilentDistance - thunder.FullVolumeDistance)
end

-- Sound slot (Config/Audio) for a strike at this distance.
function WeatherMath.ThunderSound(distance: number, thunder): string
	return if distance <= thunder.NearDistance then "ThunderNear" else "ThunderFar"
end

--[[
	Flash strength 0..1, `elapsed` seconds after a strike: a bright flash, a short dip, a
	second weaker flash, then a fade. 0 before the strike and after `duration`.
]]
function WeatherMath.FlashCurve(elapsed: number, duration: number): number
	if duration <= 0 or elapsed < 0 or elapsed >= duration then
		return 0
	end
	local t = elapsed / duration
	if t < 0.12 then
		return 1 - (t / 0.12) * 0.8
	elseif t < 0.22 then
		return 0.2
	elseif t < 0.3 then
		return 0.2 + ((t - 0.22) / 0.08) * 0.6
	end
	return 0.8 * (1 - (t - 0.3) / 0.7)
end

-- Rain particles per second. Under a roof or indoors it does not rain on the camera.
function WeatherMath.RainRate(intensity: number, covered: boolean, maxRate: number): number
	if covered then
		return 0
	end
	return math.clamp(intensity, 0, 1) * maxRate
end

return WeatherMath
