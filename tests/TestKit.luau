--[[
	TestKit
	Minimal test framework for Studio (no external dependencies).

	A spec is a ModuleScript named "*.spec" that returns a function receiving `t`:

	  return function(t)
	      t.describe("RateLimiter", function()
	          t.it("allows the burst", function()
	              t.expect(limiter:Allow("a")).toBe(true)
	          end)
	      end)
	  end

	Matchers: toBe, toEqual (deep), toBeNear(value, epsilon), toBeTrue, toBeFalse, toBeNil,
	toBeTruthy, toBeGreaterThan, toBeLessThan, toThrow(pattern?) (for functions).
	Run by ServerScriptService.Server.TestRunner when you press Play in Studio.
]]

local TestKit = {}

local function format(value: any): string
	if type(value) == "string" then
		return ("%q"):format(value)
	end
	return tostring(value)
end

local function deepEqual(a: any, b: any): boolean
	if a == b then
		return true
	end
	if type(a) ~= "table" or type(b) ~= "table" then
		return false
	end
	for key, value in a do
		if not deepEqual(value, b[key]) then
			return false
		end
	end
	for key in b do
		if a[key] == nil then
			return false
		end
	end
	return true
end

function TestKit.expect(actual: any)
	local matchers = {}

	function matchers.toBe(expected: any)
		if actual ~= expected then
			error(("expected %s, got %s"):format(format(expected), format(actual)), 2)
		end
	end

	function matchers.toEqual(expected: any)
		if not deepEqual(actual, expected) then
			error(("expected deep equality with %s, got %s"):format(format(expected), format(actual)), 2)
		end
	end

	function matchers.toBeNear(expected: number, epsilon: number?)
		local tolerance = epsilon or 1e-6
		if type(actual) ~= "number" or math.abs(actual - expected) > tolerance then
			error(("expected %s within %s, got %s"):format(format(expected), format(tolerance), format(actual)), 2)
		end
	end

	function matchers.toBeTrue()
		if actual ~= true then
			error(("expected true, got %s"):format(format(actual)), 2)
		end
	end

	function matchers.toBeFalse()
		if actual ~= false then
			error(("expected false, got %s"):format(format(actual)), 2)
		end
	end

	function matchers.toBeNil()
		if actual ~= nil then
			error(("expected nil, got %s"):format(format(actual)), 2)
		end
	end

	function matchers.toBeTruthy()
		if not actual then
			error(("expected a truthy value, got %s"):format(format(actual)), 2)
		end
	end

	function matchers.toBeGreaterThan(limit: number)
		if type(actual) ~= "number" or actual <= limit then
			error(("expected > %s, got %s"):format(format(limit), format(actual)), 2)
		end
	end

	function matchers.toBeLessThan(limit: number)
		if type(actual) ~= "number" or actual >= limit then
			error(("expected < %s, got %s"):format(format(limit), format(actual)), 2)
		end
	end

	function matchers.toThrow(pattern: string?)
		if type(actual) ~= "function" then
			error("toThrow expects a function", 2)
		end
		local ok, err = pcall(actual)
		if ok then
			error("expected the function to throw", 2)
		end
		if pattern and not string.find(tostring(err), pattern, 1, true) then
			error(("expected an error containing %s, got %s"):format(format(pattern), format(err)), 2)
		end
	end

	return matchers
end

export type Results = { Passed: number, Failed: number, Failures: { string } }

function TestKit.RunSpecs(specs: { ModuleScript }): Results
	local results: Results = { Passed = 0, Failed = 0, Failures = {} }

	local function fail(label: string, err: any)
		results.Failed += 1
		table.insert(results.Failures, ("%s: %s"):format(label, tostring(err)))
	end

	for _, spec in specs do
		local loaded, body = pcall(require, spec)
		if not loaded or type(body) ~= "function" then
			fail(spec.Name, if loaded then "spec must return a function" else body)
			continue
		end

		local path = { spec.Name }
		local t = { expect = TestKit.expect }

		function t.describe(name: string, block: () -> ())
			table.insert(path, name)
			local ok, err = pcall(block)
			if not ok then
				fail(table.concat(path, " > "), err)
			end
			table.remove(path)
		end

		function t.it(name: string, block: () -> ())
			local label = table.concat(path, " > ") .. " > " .. name
			local ok, err = pcall(block)
			if ok then
				results.Passed += 1
			else
				fail(label, err)
			end
		end

		local ok, err = pcall(body, t)
		if not ok then
			fail(spec.Name, err)
		end
	end
	return results
end

return TestKit
