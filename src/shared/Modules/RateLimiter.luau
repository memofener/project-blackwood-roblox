--[[
	RateLimiter (token bucket)
	Each key (usually a Player) owns a bucket holding up to `burst` tokens that refills
	at `perSecond`. Allow(key) consumes one token. Used by NetServer for every remote.

	The clock can be injected for deterministic unit tests.
]]

local RateLimiter = {}
RateLimiter.__index = RateLimiter

function RateLimiter.new(burst: number, perSecond: number, clock: (() -> number)?)
	assert(burst >= 1, "burst must be >= 1")
	assert(perSecond > 0, "perSecond must be > 0")
	return setmetatable({
		_burst = burst,
		_rate = perSecond,
		_clock = clock or os.clock,
		_buckets = {},
	}, RateLimiter)
end

function RateLimiter:Allow(key: any): boolean
	local now = self._clock()
	local bucket = self._buckets[key]
	if not bucket then
		bucket = { tokens = self._burst, last = now }
		self._buckets[key] = bucket
	end
	bucket.tokens = math.min(self._burst, bucket.tokens + (now - bucket.last) * self._rate)
	bucket.last = now
	if bucket.tokens >= 1 then
		bucket.tokens -= 1
		return true
	end
	return false
end

function RateLimiter:Reset(key: any)
	self._buckets[key] = nil
end

return RateLimiter
