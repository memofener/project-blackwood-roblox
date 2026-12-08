local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local ThreatSelector = require(Shared.Modules.ThreatSelector)

return function(t)
	local expect = t.expect

	-- Fixed test weights (independent of tuning changes in Data/Enemies).
	local weights = { Distance = 1, Visible = 40, Damage = 0.6, Hysteresis = 15 }

	local function candidate(id, distance, visible, damage)
		return { Id = id, Distance = distance, Visible = visible, Damage = damage or 0 }
	end

	t.describe("ThreatSelector (Zielauswahl bei mehreren Spielern)", function()
		t.it("ohne Kandidaten gibt es kein Ziel", function()
			expect(ThreatSelector.Select(weights, {}, nil)).toBeNil()
		end)

		t.it("wählt den nächsten Spieler, wenn sonst alles gleich ist", function()
			local id = ThreatSelector.Select(weights, {
				candidate("A", 30, true),
				candidate("B", 10, true),
			}, nil)
			expect(id).toBe("B")
		end)

		t.it("ein sichtbarer Spieler zählt mehr als ein etwas näherer unsichtbarer", function()
			local id = ThreatSelector.Select(weights, {
				candidate("versteckt", 10, false),
				candidate("sichtbar", 30, true),
			}, nil)
			expect(id).toBe("sichtbar")
		end)

		t.it("wer viel Schaden macht, zieht die Wache auf sich", function()
			local id = ThreatSelector.Select(weights, {
				candidate("nah", 8, true, 0),
				candidate("Angreifer", 20, true, 30),
			}, nil)
			expect(id).toBe("Angreifer")
		end)

		t.it("bleibt beim bisherigen Ziel, solange ein anderes nur knapp besser ist", function()
			local candidates = {
				candidate("bisher", 18, true),
				candidate("neu", 10, true),
			}
			expect(ThreatSelector.Select(weights, candidates, "bisher")).toBe("bisher")
			expect(ThreatSelector.Select(weights, candidates, nil)).toBe("neu")
		end)

		t.it("wechselt, wenn ein anderes Ziel deutlich besser ist", function()
			local id = ThreatSelector.Select(weights, {
				candidate("bisher", 40, true),
				candidate("neu", 5, true),
			}, "bisher")
			expect(id).toBe("neu")
		end)
	end)
end
