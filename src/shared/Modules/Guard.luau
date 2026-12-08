--[[
	Guard
	Composable runtime validators for anything that crosses the network. Each constructor
	returns a predicate `(value) -> boolean`. Remote definitions (Net/Remotes) list one
	validator per argument and NetServer rejects calls that fail any of them.

	Never trust a value from the client: it can be any type, NaN, infinite or huge.
]]

local Guard = {}

local function isFinite(n: number): boolean
	return n == n and n ~= math.huge and n ~= -math.huge
end
Guard.IsFinite = isFinite

function Guard.Number(min: number, max: number)
	return function(value)
		return type(value) == "number" and isFinite(value) and value >= min and value <= max
	end
end

function Guard.Integer(min: number, max: number)
	return function(value)
		return type(value) == "number" and isFinite(value) and math.floor(value) == value
			and value >= min and value <= max
	end
end

function Guard.Boolean()
	return function(value)
		return type(value) == "boolean"
	end
end

function Guard.String(maxLength: number)
	return function(value)
		return type(value) == "string" and #value <= maxLength
	end
end

function Guard.OneOf(options: { any })
	local set = {}
	for _, option in options do
		set[option] = true
	end
	return function(value)
		if value == nil or value ~= value then
			return false
		end
		return set[value] == true
	end
end

function Guard.Vector3(maxMagnitude: number)
	return function(value)
		return typeof(value) == "Vector3"
			and isFinite(value.X) and isFinite(value.Y) and isFinite(value.Z)
			and value.Magnitude <= maxMagnitude
	end
end

function Guard.UnitVector(tolerance: number?)
	local tol = tolerance or 0.05
	return function(value)
		return typeof(value) == "Vector3"
			and isFinite(value.X) and isFinite(value.Y) and isFinite(value.Z)
			and math.abs(value.Magnitude - 1) <= tol
	end
end

-- A flat table with at most maxEntries entries, string keys only and no nested tables.
-- The handler still has to check every value (e.g. SaveData.SanitizeSettings).
function Guard.Table(maxEntries: number)
	return function(value)
		if type(value) ~= "table" or getmetatable(value) ~= nil then
			return false
		end
		local count = 0
		for key, item in value do
			count += 1
			if count > maxEntries or type(key) ~= "string" or #key > 64 or type(item) == "table" then
				return false
			end
		end
		return true
	end
end

function Guard.InstanceOf(className: string)
	return function(value)
		return typeof(value) == "Instance" and value:IsA(className)
	end
end

function Guard.Optional(validator: (any) -> boolean)
	return function(value)
		return value == nil or validator(value)
	end
end

-- Validates a packed argument list against a validator list.
-- Returns ok, failingIndex. Extra arguments are rejected.
function Guard.CheckArgs(validators: { (any) -> boolean }, args: { n: number, [number]: any })
	if args.n > #validators then
		return false, #validators + 1
	end
	for index, validator in validators do
		if not validator(args[index]) then
			return false, index
		end
	end
	return true, nil
end

return Guard
