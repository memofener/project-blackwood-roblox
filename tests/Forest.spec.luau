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

	t.describe("Waldorte (Phase 8b): Cedar Lake und das verlassene Lager", function()
		local shapes = WorldLayout.ForestKeepClear()
		local lake = WorldLayout.CedarLake
		local camp = WorldLayout.HiddenCamp

		local function cleared(position: Vector3): boolean
			for _, shape in shapes do
				if WorldLayout.DistanceToShape(shape, position.X, position.Z) <= 0 then
					return true
				end
			end
			return false
		end

		t.it("jede Freifläche hat eine bekannte Form", function()
			expect(#shapes).toBeGreaterThan(5)
			for _, shape in shapes do
				local known = shape.Kind == "Circle" or shape.Kind == "Segment" or shape.Kind == "Rect"
				expect(known).toBe(true)
			end
		end)
		t.it("DistanceToShape ist innen null und wächst nach außen", function()
			local circle = { Kind = "Circle", Center = Vector3.new(0, 0, 0), Radius = 10 }
			expect(WorldLayout.DistanceToShape(circle, 3, 4)).toBe(0)
			expect(WorldLayout.DistanceToShape(circle, 20, 0)).toBeNear(10, 1e-6)
			local segment = { Kind = "Segment", From = Vector3.new(0, 0, 0), To = Vector3.new(100, 0, 0), HalfWidth = 2 }
			expect(WorldLayout.DistanceToShape(segment, 50, 1)).toBe(0)
			expect(WorldLayout.DistanceToShape(segment, 50, 7)).toBeNear(5, 1e-6)
			local rect = { Kind = "Rect", MinX = 0, MaxX = 10, MinZ = 0, MaxZ = 10 }
			expect(WorldLayout.DistanceToShape(rect, 5, 5)).toBe(0)
			expect(WorldLayout.DistanceToShape(rect, 13, 14)).toBeNear(5, 1e-6)
		end)
		t.it("See, Steg, Zeltplatz, Parkplatz, Pfade und Lager bleiben frei von Bäumen und Hügeln", function()
			for _, basin in lake.Basins do
				expect(cleared(basin.Center)).toBe(true)
			end
			expect(cleared(lake.Dock.Shore)).toBe(true)
			expect(cleared(lake.Campsite.Center)).toBe(true)
			local head = lake.Trailhead
			expect(cleared(Vector3.new((head.MinX + head.MaxX) / 2, 0, (head.MinZ + head.MaxZ) / 2))).toBe(true)
			for _, point in lake.Trail do
				expect(cleared(point)).toBe(true)
			end
			expect(cleared(camp.Center)).toBe(true)
			for _, point in camp.Path do
				expect(cleared(point)).toBe(true)
			end
		end)
		t.it("der Weg zum See beginnt an der Main Street, der Pfad am Parkplatz", function()
			local main = WorldLayout.MainStreet
			expect(lake.Road.FromZ).toBe(-(main.RoadHalfWidth + main.SidewalkWidth))
			expect(lake.Road.ToZ).toBe(lake.Trailhead.MaxZ)
			expect(lake.Trail[1].Z).toBe(lake.Trailhead.MinZ)
			expect(lake.Road.X > lake.Trailhead.MinX and lake.Road.X < lake.Trailhead.MaxX).toBe(true)
		end)
		t.it("die Orte liegen im Wald, weit genug von den Randhügeln", function()
			local bounds = WorldLayout.Bounds
			for _, position in { lake.Basins[1].Center, lake.Campsite.Center, camp.Center } do
				expect(position.X - bounds.MinX).toBeGreaterThan(80)
				expect(bounds.MaxX - position.X).toBeGreaterThan(80)
				expect(position.Z - bounds.MinZ).toBeGreaterThan(80)
			end
		end)
		t.it("das Lager liegt außerhalb des Northfield-Zauns, sein Pfad beginnt am Forstweg", function()
			local fence = WorldLayout.NorthfieldSite.Fence
			local inside = camp.Center.X + camp.Radius > fence.MinX and camp.Center.X - camp.Radius < fence.MaxX
				and camp.Center.Z + camp.Radius > fence.MinZ and camp.Center.Z - camp.Radius < fence.MaxZ
			expect(inside).toBe(false)
			expect(Forest.DistanceToRoad(camp.Path[1].X, camp.Path[1].Z)).toBeLessThan(16) -- am Rand des Forstwegs
			local last = camp.Path[#camp.Path]
			expect((Vector3.new(last.X, 0, last.Z) - camp.Center).Magnitude).toBeLessThan(camp.Radius + 4)
		end)
	end)
end
