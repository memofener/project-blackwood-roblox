local ServerScriptService = game:GetService("ServerScriptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Forest = require(ServerScriptService:WaitForChild("Server").World.Layout.Forest)
local WorldLayout = require(ReplicatedStorage:WaitForChild("Shared").Data.WorldLayout)

return function(t)
	local expect = t.expect
	local road = WorldLayout.LoggingRoad

	t.describe("Forest.DistanceToRoad", function()
		t.it("ist null auf der Mittellinie des Forstwegs", function()
			expect(Forest.DistanceToRoad(road.X, -40)).toBeNear(0, 1e-6)
			expect(Forest.DistanceToRoad(road.X, road.EndZ)).toBeNear(0, 1e-6)
		end)

		t.it("wächst mit dem seitlichen Abstand", function()
			local near = Forest.DistanceToRoad(road.X + 10, -42)
			local far = Forest.DistanceToRoad(road.X + 60, -42)
			expect(near).toBeNear(10, 0.5)
			expect(far).toBeGreaterThan(near)
		end)

		t.it("reicht bis zur Lichtung am Aussichtsturm", function()
			local lookout = WorldLayout.RangerLookout
			local distance = Forest.DistanceToRoad(lookout.Center.X, lookout.Center.Z)
			expect(distance).toBeLessThan(lookout.ClearingRadius)
		end)
	end)
end
