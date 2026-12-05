local ReplicatedStorage = game:GetService("ReplicatedStorage")

local RateLimiter = require(ReplicatedStorage:WaitForChild("Shared").Modules.RateLimiter)

return function(t)
	local expect = t.expect

	local function fakeClock()
		local now = 0
		return function()
			return now
		end, function(seconds: number)
			now += seconds
		end
	end

	t.describe("RateLimiter", function()
		t.it("allows exactly the burst, then blocks", function()
			local clock = fakeClock()
			local limiter = RateLimiter.new(3, 1, clock)
			expect(limiter:Allow("a")).toBe(true)
			expect(limiter:Allow("a")).toBe(true)
			expect(limiter:Allow("a")).toBe(true)
			expect(limiter:Allow("a")).toBe(false)
		end)

		t.it("refills at the configured rate", function()
			local clock, advance = fakeClock()
			local limiter = RateLimiter.new(2, 4, clock)
			limiter:Allow("a")
			limiter:Allow("a")
			expect(limiter:Allow("a")).toBe(false)
			advance(0.25) -- one token at 4/s
			expect(limiter:Allow("a")).toBe(true)
			expect(limiter:Allow("a")).toBe(false)
		end)

		t.it("never refills beyond the burst", function()
			local clock, advance = fakeClock()
			local limiter = RateLimiter.new(2, 10, clock)
			advance(100)
			expect(limiter:Allow("a")).toBe(true)
			expect(limiter:Allow("a")).toBe(true)
			expect(limiter:Allow("a")).toBe(false)
		end)

		t.it("keeps keys independent", function()
			local clock = fakeClock()
			local limiter = RateLimiter.new(1, 1, clock)
			expect(limiter:Allow("a")).toBe(true)
			expect(limiter:Allow("a")).toBe(false)
			expect(limiter:Allow("b")).toBe(true)
		end)

		t.it("Reset restores a full bucket", function()
			local clock = fakeClock()
			local limiter = RateLimiter.new(1, 0.001, clock)
			limiter:Allow("a")
			expect(limiter:Allow("a")).toBe(false)
			limiter:Reset("a")
			expect(limiter:Allow("a")).toBe(true)
		end)

		t.it("rejects invalid construction", function()
			expect(function()
				RateLimiter.new(0, 1)
			end).toThrow("burst")
			expect(function()
				RateLimiter.new(1, 0)
			end).toThrow("perSecond")
		end)
	end)
end
