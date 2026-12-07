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

		t.it("die Lichtung am Turm liegt in der Zone RangerLookout", function()
			local zone = ZoneQuery.Find(Zones, WorldLayout.RangerLookout.Center + Vector3.new(0, 3, 0))
			expect(zone.Id).toBe("RangerLookout")
		end)
	end)
end
