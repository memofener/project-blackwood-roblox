local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local ZoneQuery = require(Shared.Modules.ZoneQuery)
local Zones = require(Shared.Data.Zones)
local WorldLayout = require(Shared.Data.WorldLayout)

return function(t)
	local expect = t.expect

	local zones = {
		{ Id = "World", Center = Vector3.zero, Size = Vector3.new(100, 100, 100), Priority = 0 },
		{ Id = "Town", Center = Vector3.new(10, 0, 0), Size = Vector3.new(20, 20, 20), Priority = 1 },
		{ Id = "Shop", Center = Vector3.new(12, 0, 0), Size = Vector3.new(4, 4, 4), Priority = 4 },
	}

	t.describe("ZoneQuery", function()
		t.it("Contains nutzt auf jeder Achse die halbe Größe", function()
			expect(ZoneQuery.Contains(zones[2], Vector3.new(19.9, 0, 0))).toBe(true)
			expect(ZoneQuery.Contains(zones[2], Vector3.new(20.1, 0, 0))).toBe(false)
			expect(ZoneQuery.Contains(zones[2], Vector3.new(10, 10.5, 0))).toBe(false)
		end)

		t.it("Find liefert die Zone mit der höchsten Priorität", function()
			expect(ZoneQuery.Find(zones, Vector3.new(12, 0, 0)).Id).toBe("Shop")
			expect(ZoneQuery.Find(zones, Vector3.new(5, 0, 0)).Id).toBe("Town")
			expect(ZoneQuery.Find(zones, Vector3.new(-40, 0, 0)).Id).toBe("World")
			expect(ZoneQuery.Find(zones, Vector3.new(500, 0, 0))).toBeNil()
		end)

		t.it("ById findet Zonen und liefert nil für unbekannte IDs", function()
			expect(ZoneQuery.ById(zones, "Town")).toBe(zones[2])
			expect(ZoneQuery.ById(zones, "Nowhere")).toBeNil()
		end)
	end)

	t.describe("Data/Zones", function()
		t.it("hat eindeutige IDs", function()
			local seen = {}
			for _, zone in Zones do
				expect(seen[zone.Id]).toBeNil()
				seen[zone.Id] = true
			end
		end)

		t.it("der Spawn der Gruppe liegt in der Zone Home", function()
			local house = WorldLayout.PlayerHouse
			local houseCFrame = WorldLayout.AnchorCFrame(house)
			for _, spawnPoint in house.SpawnPoints do
				local position = houseCFrame:PointToWorldSpace(spawnPoint)
				expect(ZoneQuery.Find(Zones, position).Id).toBe("Home")
			end
		end)

		t.it("die Orte im Osten liegen in ihren Zonen (Phase 8a)", function()
			local research = WorldLayout.ResearchSite
			expect(ZoneQuery.Find(Zones, research.Booth + Vector3.new(0, 3, 0)).Id).toBe("ResearchSite")
			for _, guard in research.Guards do
				expect(ZoneQuery.Find(Zones, guard.Post + Vector3.new(0, 3, 0)).Id).toBe("ResearchSite")
			end
			local mill = WorldLayout.Industrial.Sawmill
			local millCenter = Vector3.new((mill.MinX + mill.MaxX) / 2, 3, (mill.MinZ + mill.MaxZ) / 2)
			expect(ZoneQuery.Find(Zones, millCenter).Id).toBe("Industrial")
			expect(ZoneQuery.Find(Zones, Vector3.new(WorldLayout.Route9.EndX - 10, 3, 0)).Id).toBe("Route9")
		end)

		t.it("die neuen Orte liegen in ihren Zonen (Phase 8b)", function()
			local pine = WorldLayout.PineStreet
			expect(ZoneQuery.Find(Zones, Vector3.new(pine.X, 3, 200)).Id).toBe("PineStreet")
			local function center(area): Vector3
				return Vector3.new((area.MinX + area.MaxX) / 2, 3, (area.MinZ + area.MaxZ) / 2)
			end
			expect(ZoneQuery.Find(Zones, center(WorldLayout.School.Building)).Id).toBe("School")
			expect(ZoneQuery.Find(Zones, center(WorldLayout.School.Field)).Id).toBe("School")
			expect(ZoneQuery.Find(Zones, center(WorldLayout.Hospital.Building)).Id).toBe("Hospital")
			expect(ZoneQuery.Find(Zones, center(WorldLayout.Hospital.AmbulanceBay)).Id).toBe("Hospital")
			local lake = WorldLayout.CedarLake
			for _, basin in lake.Basins do
				expect(ZoneQuery.Find(Zones, basin.Center + Vector3.new(0, 3, 0)).Id).toBe("CedarLake")
			end
			expect(ZoneQuery.Find(Zones, lake.Campsite.Center + Vector3.new(0, 3, 0)).Id).toBe("CedarLake")
			expect(ZoneQuery.Find(Zones, center(lake.Trailhead)).Id).toBe("CedarLake")
			expect(ZoneQuery.Find(Zones, WorldLayout.HiddenCamp.Center + Vector3.new(0, 3, 0)).Id).toBe("HiddenCamp")
		end)

		t.it("die Orte von Kapitel 2 und 3 liegen in ihren Zonen (Phase 9a)", function()
			local up = Vector3.new(0, 3, 0)
			local workshop = WorldLayout.Workshop
			local arthur = WorldLayout.LotCFrame(workshop.Lot):PointToWorldSpace(workshop.ArthurSpot + up)
			expect(ZoneQuery.Find(Zones, arthur).Id).toBe("Workshop")
			local gazetteFrame = WorldLayout.LotCFrame(WorldLayout.Lots.Gazette)
			local dana = gazetteFrame:PointToWorldSpace(WorldLayout.GazetteInterior.DanaSpot + up)
			expect(ZoneQuery.Find(Zones, dana).Id).toBe("Gazette")

			local ridge = WorldLayout.RidgeSite
			expect(ZoneQuery.Find(Zones, ridge.Gatehouse.Center + up).Id).toBe("RidgeSite")
			expect(ZoneQuery.Find(Zones, ridge.LiftHouse.Center + up).Id).toBe("RidgeSite")
			for _, guard in ridge.Guards do
				expect(ZoneQuery.Find(Zones, guard.Post + up).Id).toBe("RidgeSite")
			end
			-- entering the zone completes "follow the survey line": the trail starts outside it
			expect(ZoneQuery.Find(Zones, ridge.Trail[1] + up).Id ~= "RidgeSite").toBe(true)
			expect(ZoneQuery.Find(Zones, ridge.TestSpawn + up).Id ~= "RidgeSite").toBe(true)
			expect(ZoneQuery.Find(Zones, WorldLayout.DawesSpot.Meet + up).Id).toBe("HiddenCamp")
		end)

		t.it("die Lichtung am Turm liegt in der Zone RangerLookout", function()
			local zone = ZoneQuery.Find(Zones, WorldLayout.RangerLookout.Center + Vector3.new(0, 3, 0))
			expect(zone.Id).toBe("RangerLookout")
		end)
	end)
end
