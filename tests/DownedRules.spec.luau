local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local DownedRules = require(Shared.Modules.DownedRules)

return function(t)
	local expect = t.expect

	local enabled = { Enabled = true }

	local function member(id, overrides)
		local value = { Id = id, InGame = true, Alive = true, Downed = false }
		for key, item in overrides or {} do
			value[key] = item
		end
		return value
	end

	t.describe("DownedRules: am Boden oder tot", function()
		t.it("allein führt ein tödlicher Treffer zum Tod (niemand kann helfen)", function()
			expect(DownedRules.OnLethalDamage(enabled, { member(1) }, 1)).toBe("Die")
		end)

		t.it("mit einem stehenden Mitspieler geht man zu Boden", function()
			expect(DownedRules.OnLethalDamage(enabled, { member(1), member(2) }, 1)).toBe("Down")
		end)

		t.it("Mitspieler am Boden, tot oder noch im Menü zählen nicht als Hilfe", function()
			local members = {
				member(1),
				member(2, { Downed = true }),
				member(3, { Alive = false }),
				member(4, { InGame = false }),
			}
			expect(DownedRules.OnLethalDamage(enabled, members, 1)).toBe("Die")
		end)

		t.it("ist die Regel abgeschaltet, tötet jeder tödliche Treffer", function()
			expect(DownedRules.OnLethalDamage({ Enabled = false }, { member(1), member(2) }, 1)).toBe("Die")
		end)
	end)

	t.describe("DownedRules: die ganze Gruppe", function()
		t.it("zählt nur stehende Spieler", function()
			local members = { member(1), member(2, { Downed = true }), member(3, { Alive = false }) }
			expect(DownedRules.CountStanding(members)).toBe(1)
		end)

		t.it("solange jemand steht, muss niemand am Boden sterben", function()
			local members = { member(1), member(2, { Downed = true }) }
			expect(#DownedRules.MustBleedOut(members)).toBe(0)
			expect(DownedRules.IsWiped(members)).toBeFalse()
		end)

		t.it("steht niemand mehr, sterben alle am Boden und die Gruppe ist ausgelöscht", function()
			local members = {
				member(1, { Downed = true }),
				member(2, { Downed = true }),
				member(3, { Alive = false }),
			}
			local ids = DownedRules.MustBleedOut(members)
			table.sort(ids)
			expect(ids).toEqual({ 1, 2 })
			expect(DownedRules.IsWiped(members)).toBeTrue()
		end)

		t.it("ohne Spieler im Spiel ist die Gruppe nicht ausgelöscht (z. B. alle im Menü)", function()
			expect(DownedRules.IsWiped({ member(1, { InGame = false }) })).toBeFalse()
			expect(DownedRules.IsWiped({})).toBeFalse()
		end)
	end)
end
