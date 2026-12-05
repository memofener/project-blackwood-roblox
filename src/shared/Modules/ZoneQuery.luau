--[[
	ZoneQuery
	Axis-aligned box lookups over zone definitions (Data/Zones). The highest Priority
	zone containing the point wins, so small zones (a diner) can sit inside big ones
	(Downtown) which sit inside the whole map (Blackwood).
]]

local ZoneQuery = {}

function ZoneQuery.Contains(zone, position: Vector3): boolean
	local delta = position - zone.Center
	local half = zone.Size * 0.5
	return math.abs(delta.X) <= half.X and math.abs(delta.Y) <= half.Y and math.abs(delta.Z) <= half.Z
end

function ZoneQuery.Find(zones, position: Vector3)
	local best = nil
	for _, zone in zones do
		if ZoneQuery.Contains(zone, position) and (best == nil or zone.Priority > best.Priority) then
			best = zone
		end
	end
	return best
end

function ZoneQuery.ById(zones, id: string)
	for _, zone in zones do
		if zone.Id == id then
			return zone
		end
	end
	return nil
end

return ZoneQuery
