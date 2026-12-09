--[[
	TrafficMath
	Pure maths for the town's traffic (Phase 8b). TrafficService (server) decides how each
	car moves; TrafficController (client) draws it. Both use these functions, so every
	client puts a car where the server thinks it is without the car's position being sent.

	Route: a closed loop of points at road height. Segment i runs from Points[i] to
	Points[i + 1] (the last one back to Points[1]); Speeds[i] is its speed limit in studs
	per second. Prepare adds Starts (distance along the route where segment i begins) and
	Total (the loop length). Distances along a route ("s") wrap around.

	Plan: from server time T0 the car moves on from distance S0 at speed V0 with constant
	acceleration A until it reaches VEnd, then keeps VEnd. A plan never drives backwards.
	The server publishes a new plan only when the motion really changes; a new plan starts
	from where the old one has the car at that moment, so the motion stays smooth.

	  local route = TrafficMath.Prepare({ Id = "Loop", Points = {...}, Speeds = {...} })
	  local plan = TrafficMath.Choose(s, v, limit, stopDistance, accel, braking, now)
	  local s, v = TrafficMath.Evaluate(plan, workspace:GetServerTimeNow())
	  model:PivotTo(TrafficMath.FrameAt(route, s))
]]

local TrafficMath = {}

-- A place where a car on the route gives way. Kind "Stop": a stop sign, every car comes to
-- a stand at S, waits, then goes once the junction is clear. Kind "Yield": the car only
-- stops at S if the junction is busy (a left turn across oncoming traffic).
export type Stop = {
	S: number,
	Junction: Vector3,
	Kind: string,
}

export type Route = {
	Id: string,
	Points: { Vector3 },
	Speeds: { number },
	Starts: { number },
	Total: number,
	Stops: { Stop }?,
}

export type Plan = {
	S0: number,
	V0: number,
	A: number,
	VEnd: number,
	T0: number,
}

local EPSILON = 1e-6

local function segmentEnds(route, index: number): (Vector3, Vector3)
	local count = #route.Points
	return route.Points[index], route.Points[index % count + 1]
end

-- Adds Starts and Total to a route table (returns the same table).
function TrafficMath.Prepare(route): Route
	local starts = {}
	local total = 0
	for index = 1, #route.Points do
		starts[index] = total
		local a, b = segmentEnds(route, index)
		total += (b - a).Magnitude
	end
	route.Starts = starts
	route.Total = total
	return route
end

-- Distance along the route, wrapped into [0, Total).
function TrafficMath.Wrap(route, s: number): number
	local total = route.Total
	if total <= 0 then
		return 0
	end
	return s - math.floor(s / total) * total
end

-- Segment index at distance s and how far into that segment s is.
function TrafficMath.SegmentAt(route, s: number): (number, number)
	s = TrafficMath.Wrap(route, s)
	local starts = route.Starts
	local low, high = 1, #starts
	while low < high do
		local middle = (low + high + 1) // 2
		if starts[middle] <= s then
			low = middle
		else
			high = middle - 1
		end
	end
	return low, s - starts[low]
end

function TrafficMath.PositionAt(route, s: number): Vector3
	local index, into = TrafficMath.SegmentAt(route, s)
	local a, b = segmentEnds(route, index)
	local length = (b - a).Magnitude
	if length < EPSILON then
		return a
	end
	return a + (b - a) * math.min(into / length, 1)
end

-- Where a car stands at distance s, facing along the route. The direction is taken over
-- +-smoothing studs, so corners built from short segments turn smoothly.
function TrafficMath.FrameAt(route, s: number, smoothing: number?): CFrame
	local reach = smoothing or 2.5
	local position = TrafficMath.PositionAt(route, s)
	local direction = TrafficMath.PositionAt(route, s + reach) - TrafficMath.PositionAt(route, s - reach)
	direction = Vector3.new(direction.X, 0, direction.Z)
	if direction.Magnitude < EPSILON then
		return CFrame.new(position)
	end
	return CFrame.lookAt(position, position + direction.Unit)
end

-- How far ahead of s the route reaches distance `target` (0 <= result < Total).
function TrafficMath.Ahead(route, s: number, target: number): number
	return TrafficMath.Wrap(route, target - s)
end

-- The distance along the route of the route point closest to `point`.
function TrafficMath.ProjectDistance(route, point: Vector3): number
	local bestDistance, bestS = math.huge, 0
	for index = 1, #route.Points do
		local a, b = segmentEnds(route, index)
		local ab = b - a
		local length2 = ab:Dot(ab)
		local t = if length2 > EPSILON then math.clamp((point - a):Dot(ab) / length2, 0, 1) else 0
		local distance = (point - (a + ab * t)).Magnitude
		if distance < bestDistance then
			bestDistance = distance
			bestS = route.Starts[index] + t * math.sqrt(length2)
		end
	end
	return bestS
end

-- The highest speed a car at s may drive so that it can still slow down (at `braking`)
-- to every lower speed limit within `lookahead`.
function TrafficMath.AllowedSpeed(route, s: number, lookahead: number, braking: number): number
	local index, into = TrafficMath.SegmentAt(route, s)
	local count = #route.Points
	local allowed = route.Speeds[index]
	local a, b = segmentEnds(route, index)
	local distance = (b - a).Magnitude - into
	local current = index
	while distance < lookahead do
		current = current % count + 1
		if current == index then
			break
		end
		local limit = route.Speeds[current]
		allowed = math.min(allowed, math.sqrt(limit * limit + 2 * braking * distance))
		local p, q = segmentEnds(route, current)
		distance += (q - p).Magnitude
	end
	return allowed
end

-- How far ahead along the route (from s, at most `lookahead`) the car reaches `point`, if
-- the point is within `halfWidth` of the path there; nil if it is not in the way. Only
-- what lies ahead of s counts, nothing beside or behind the car's centre.
function TrafficMath.DistanceAhead(route, s: number, lookahead: number, point: Vector3, halfWidth: number): number?
	local index, into = TrafficMath.SegmentAt(route, s)
	local count = #route.Points
	local flatPoint = Vector3.new(point.X, 0, point.Z)
	local travelled = -into -- distance from s back to the start of the current segment
	local best: number? = nil
	for step = 0, count - 1 do
		if travelled > lookahead then
			break
		end
		local a, b = segmentEnds(route, (index - 1 + step) % count + 1)
		local length = (b - a).Magnitude
		local flatA = Vector3.new(a.X, 0, a.Z)
		local flat = Vector3.new(b.X - a.X, 0, b.Z - a.Z)
		local flatLength2 = flat:Dot(flat)
		if flatLength2 > EPSILON then
			-- a point before the start of a segment belongs to the one before it (or lies
			-- behind the car): skipping it keeps a car from "seeing" what follows it
			local raw = (flatPoint - flatA):Dot(flat) / flatLength2
			local t = math.min(raw, 1)
			local along = travelled + t * length
			if raw >= 0 and along >= 0 and along <= lookahead then
				local lateral = (flatPoint - (flatA + flat * t)).Magnitude
				if lateral <= halfWidth and (best == nil or along < (best :: number)) then
					best = along
				end
			end
		end
		travelled += length
	end
	return best
end

-- A plan that drives from (s0, v0) towards speed vEnd: speeding up at `acceleration` or
-- slowing down at `braking` (both positive).
function TrafficMath.NewPlan(s0: number, v0: number, vEnd: number, acceleration: number, braking: number,
	t0: number): Plan
	vEnd = math.max(0, vEnd)
	v0 = math.max(0, v0)
	local a = 0
	if vEnd > v0 + 1e-3 then
		a = acceleration
	elseif vEnd < v0 - 1e-3 then
		a = -braking
	end
	return { S0 = s0, V0 = v0, A = a, VEnd = if a == 0 then v0 else vEnd, T0 = t0 }
end

-- Distance and speed at time t.
function TrafficMath.Evaluate(plan: Plan, t: number): (number, number)
	local dt = math.max(0, t - plan.T0)
	if plan.A == 0 then
		return plan.S0 + plan.V0 * dt, plan.V0
	end
	local reach = math.max(0, (plan.VEnd - plan.V0) / plan.A)
	if dt < reach then
		return plan.S0 + plan.V0 * dt + 0.5 * plan.A * dt * dt, plan.V0 + plan.A * dt
	end
	local s = plan.S0 + plan.V0 * reach + 0.5 * plan.A * reach * reach
	return s + plan.VEnd * (dt - reach), plan.VEnd
end

-- The highest speed from which a car can still stop within `distance` at `braking`.
function TrafficMath.StoppingSpeed(distance: number, braking: number): number
	if distance <= 0 then
		return 0
	end
	return math.sqrt(2 * braking * distance)
end

--[[
	The next plan for a car at (s, v): drive towards `limit`, but if it has to stop within
	`stopDistance` (nil: nothing to stop for), brake so that it stands exactly there. It
	starts braking once that needs `comfort` (0..1) of the normal braking, and brakes harder
	when it has to (an obstacle that appeared close in front).
]]
function TrafficMath.Choose(s: number, v: number, limit: number, stopDistance: number?, acceleration: number,
	braking: number, t: number, comfort: number?): Plan
	local share = comfort or 0.85
	if stopDistance then
		local d = math.max(stopDistance, 0)
		if d < 0.05 or (v < 0.05 and d < 0.5) then
			return { S0 = s, V0 = 0, A = 0, VEnd = 0, T0 = t } -- stands (or stops dead)
		end
		local needed = v * v / (2 * d)
		if needed >= braking * share then
			return { S0 = s, V0 = v, A = -needed, VEnd = 0, T0 = t }
		end
		limit = math.min(limit, TrafficMath.StoppingSpeed(d, braking * share))
	end
	return TrafficMath.NewPlan(s, v, limit, acceleration, braking, t)
end

-- True if two plans put the car in clearly different places or speeds `horizon` seconds
-- after `t` (the server then publishes the new plan).
function TrafficMath.Differs(old: Plan?, new: Plan, t: number, horizon: number, tolerance: number): boolean
	if old == nil then
		return true
	end
	local oldS, oldV = TrafficMath.Evaluate(old, t + horizon)
	local newS, newV = TrafficMath.Evaluate(new, t + horizon)
	return math.abs(oldS - newS) > tolerance or math.abs(oldV - newV) > tolerance
end

function TrafficMath.EncodePlan(plan: Plan): string
	return string.format("%.3f;%.3f;%.4f;%.3f;%.3f", plan.S0, plan.V0, plan.A, plan.VEnd, plan.T0)
end

function TrafficMath.DecodePlan(text: any): Plan?
	if type(text) ~= "string" then
		return nil
	end
	local parts = string.split(text, ";")
	if #parts ~= 5 then
		return nil
	end
	local values = {}
	for index, part in parts do
		local number = tonumber(part)
		if number == nil or number ~= number then
			return nil
		end
		values[index] = number
	end
	return { S0 = values[1], V0 = values[2], A = values[3], VEnd = values[4], T0 = values[5] }
end

-- How many of something the bands ask for at `hour` (0..24). Bands: { FromHour, ToHour,
-- Count }; a band may wrap past midnight (FromHour > ToHour). The first match wins.
function TrafficMath.CountForHour(bands, hour: number): number
	for _, band in bands do
		local from, to = band.FromHour, band.ToHour
		local inside = if from <= to then hour >= from and hour < to else hour >= from or hour < to
		if inside then
			return band.Count
		end
	end
	return 0
end

return TrafficMath
