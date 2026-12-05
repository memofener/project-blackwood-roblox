--[[
	EnvironmentMath
	Pure helpers for the day/night cycle: clock extrapolation and preset interpolation.
	Used by EnvironmentService (server) and EnvironmentController (client).
]]

local EnvironmentMath = {}

function EnvironmentMath.WrapHour(hour: number): number
	return hour % 24
end

-- Clock value at `now`, given the last authoritative sync.
function EnvironmentMath.ClockAt(baseClock: number, baseStamp: number, scale: number, now: number): number
	return (baseClock + (now - baseStamp) * scale) % 24
end

function EnvironmentMath.IsNight(hour: number, startHour: number, endHour: number): boolean
	hour = hour % 24
	if startHour > endHour then
		return hour >= startHour or hour < endHour
	end
	return hour >= startHour and hour < endHour
end

-- Linear blend of two flat tables of numbers / Color3 values.
function EnvironmentMath.Lerp(a, b, t: number)
	local result = {}
	for key, valueA in a do
		local valueB = b[key]
		if type(valueA) == "number" and type(valueB) == "number" then
			result[key] = valueA + (valueB - valueA) * t
		elseif typeof(valueA) == "Color3" and typeof(valueB) == "Color3" then
			result[key] = valueA:Lerp(valueB, t)
		else
			result[key] = valueA
		end
	end
	return result
end

-- Finds the keyframes surrounding `hour` (presets sorted by Hour, wrapping at 24).
-- Returns previous keyframe, next keyframe and the 0..1 blend between them.
function EnvironmentMath.Neighbors(presets, hour: number)
	local count = #presets
	hour = hour % 24
	local previous, following = presets[count], presets[1]
	for index = 1, count do
		if presets[index].Hour > hour then
			following = presets[index]
			previous = if index == 1 then presets[count] else presets[index - 1]
			break
		end
	end
	local span = (following.Hour - previous.Hour) % 24
	if span == 0 then
		span = 24
	end
	local t = ((hour - previous.Hour) % 24) / span
	return previous, following, math.clamp(t, 0, 1)
end

function EnvironmentMath.Sample(presets, hour: number)
	local previous, following, t = EnvironmentMath.Neighbors(presets, hour)
	return EnvironmentMath.Lerp(previous, following, t)
end

return EnvironmentMath
