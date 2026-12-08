local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local InventoryModel = require(Shared.Modules.InventoryModel)

return function(t)
	local expect = t.expect

	-- Fixed test items (independent of tuning changes in Data/Items).
	local items = {
		lamp = { Category = "Tool", MaxStack = 1, Droppable = false },
		cell = { Category = "Supply", MaxStack = 4, Use = { Kind = "Battery", Charge = 30 } },
		gauze = { Category = "Medical", MaxStack = 5, Use = { Kind = "Heal", Amount = 20 } },
		kit = { Category = "Medical", MaxStack = 2, Use = { Kind = "Heal", Amount = 60 } },
		bar = { Category = "Weapon", MaxStack = 1, Weapon = { DamageMultiplier = 1.5 } },
		relic = { Category = "Quest", MaxStack = 1, Party = true },
	}
	local order = { "Weapon", "Tool", "Medical", "Supply", "Quest" }

	t.describe("InventoryModel: Plätze und Stapel", function()
		t.it("ein Stapel belegt einen Platz, bis er voll ist", function()
			expect(InventoryModel.SlotsFor(items.cell, 1)).toBe(1)
			expect(InventoryModel.SlotsFor(items.cell, 4)).toBe(1)
			expect(InventoryModel.SlotsFor(items.cell, 5)).toBe(2)
			expect(InventoryModel.SlotsFor(items.cell, 0)).toBe(0)
		end)

		t.it("Gruppen-Gegenstände belegen nie einen Platz", function()
			expect(InventoryModel.SlotsFor(items.relic, 1)).toBe(0)
		end)

		t.it("zählt die belegten Plätze über alle Gegenstände", function()
			expect(InventoryModel.SlotsUsed(items, { lamp = 1, cell = 6, gauze = 1 })).toBe(4)
			expect(InventoryModel.SlotsUsed(items, {})).toBe(0)
		end)

		t.it("Platz für mehr: Rest im letzten Stapel plus freie Plätze", function()
			local inventory = { cell = 3 }
			-- 1 more fits into the started stack, 2 free slots hold 4 each
			expect(InventoryModel.SpaceFor(items, inventory, 3, "cell")).toBe(9)
			expect(InventoryModel.SpaceFor(items, { lamp = 1, bar = 1 }, 2, "gauze")).toBe(0)
		end)

		t.it("für Gruppen-Gegenstände und Unbekanntes gibt es keinen Platz", function()
			expect(InventoryModel.SpaceFor(items, {}, 8, "relic")).toBe(0)
			expect(InventoryModel.SpaceFor(items, {}, 8, "unknown")).toBe(0)
		end)
	end)

	t.describe("InventoryModel: Hinzufügen und Entfernen", function()
		t.it("fügt hinzu, so viel passt, und meldet die Menge", function()
			local inventory = { lamp = 1 }
			expect(InventoryModel.Add(items, inventory, 2, "cell", 6)).toBe(4)
			expect(inventory.cell).toBe(4)
			expect(InventoryModel.Add(items, inventory, 2, "cell", 1)).toBe(0)
		end)

		t.it("ein voller Stapel nimmt im nächsten Platz weiter auf", function()
			local inventory = { gauze = 5 }
			expect(InventoryModel.Add(items, inventory, 2, "gauze", 3)).toBe(3)
			expect(inventory.gauze).toBe(8)
			expect(InventoryModel.SlotsUsed(items, inventory)).toBe(2)
		end)

		t.it("null oder negative Mengen ändern nichts", function()
			local inventory = {}
			expect(InventoryModel.Add(items, inventory, 8, "gauze", 0)).toBe(0)
			expect(InventoryModel.Add(items, inventory, 8, "gauze", -3)).toBe(0)
			expect(inventory.gauze).toBeNil()
		end)

		t.it("entfernt höchstens, was da ist, und räumt leere Einträge weg", function()
			local inventory = { cell = 2 }
			expect(InventoryModel.Remove(inventory, "cell", 5)).toBe(2)
			expect(inventory.cell).toBeNil()
			expect(InventoryModel.Remove(inventory, "cell", 1)).toBe(0)
		end)

		t.it("nur persönliche, ablegbare Gegenstände dürfen fallen gelassen werden", function()
			expect(InventoryModel.CanDrop(items.cell)).toBeTrue()
			expect(InventoryModel.CanDrop(items.lamp)).toBeFalse()
			expect(InventoryModel.CanDrop(items.relic)).toBeFalse()
			expect(InventoryModel.CanDrop(nil)).toBeFalse()
		end)
	end)

	t.describe("InventoryModel: Anzeige und Heilmittel", function()
		t.it("sortiert nach Kategorie, dann nach Name", function()
			local sorted = InventoryModel.Sorted(items, { cell = 2, kit = 1, bar = 1, gauze = 3, lamp = 1 }, order)
			local ids = {}
			for _, entry in sorted do
				table.insert(ids, entry.Id)
			end
			expect(ids).toEqual({ "bar", "lamp", "gauze", "kit", "cell" })
			expect(sorted[3].Count).toBe(3)
		end)

		t.it("nimmt das kleinste Heilmittel, das alles heilt", function()
			expect(InventoryModel.PickMedical(items, { gauze = 2, kit = 1 }, 15)).toBe("gauze")
			expect(InventoryModel.PickMedical(items, { gauze = 2, kit = 1 }, 45)).toBe("kit")
		end)

		t.it("reicht keines, wird das stärkste genommen", function()
			expect(InventoryModel.PickMedical(items, { gauze = 2, kit = 1 }, 90)).toBe("kit")
			expect(InventoryModel.PickMedical(items, { gauze = 1 }, 90)).toBe("gauze")
		end)

		t.it("ohne Verletzung oder ohne Heilmittel gibt es nichts zu benutzen", function()
			expect(InventoryModel.PickMedical(items, { gauze = 2 }, 0)).toBeNil()
			expect(InventoryModel.PickMedical(items, { cell = 2, bar = 1 }, 40)).toBeNil()
		end)
	end)
end
