local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local QuestLogic = require(Shared.Modules.QuestLogic)

return function(t)
	local expect = t.expect

	-- Fixed test quests (independent of Data/Quests). Texts are placeholders, not keys.
	local quests = {
		story = {
			Title = "STORY_TITLE",
			Steps = {
				{ Id = "a", Text = "a", Requires = { { Event = "ZoneEntered", Id = "Town" } } },
			},
		},
		errand = {
			Kind = "Side",
			Title = "ERRAND_TITLE",
			Steps = {
				{ Id = "fetch", Text = "ERRAND_FETCH", Requires = { { Event = "ItemFound", Id = "box" } } },
				{
					Id = "bring",
					Text = "ERRAND_BRING",
					Detail = "ERRAND_BRING_DETAIL",
					Requires = { { Event = "Story", Id = "delivered" } },
				},
			},
		},
		office = {
			Kind = "Side",
			Title = "OFFICE_TITLE",
			Trigger = { Event = "ZoneEntered", Id = "Site" },
			Steps = {
				{
					Id = "search",
					Text = "OFFICE_SEARCH",
					Requires = {
						{ Event = "DoorOpened", Id = "office" },
						{ Event = "DocumentRead", Id = "roster" },
					},
				},
			},
		},
	}
	local attr = {
		SideQuestPrefix = "Side_",
		SideProgressPrefix = "SideProgress_",
		SideTotalPrefix = "SideTotal_",
		SideDonePrefix = "SideDone_",
	}

	t.describe("QuestLogic: Art und Ereignisse", function()
		t.it("ohne Angabe ist eine Quest die Hauptgeschichte", function()
			expect(QuestLogic.Kind(quests.story)).toBe("Main")
			expect(QuestLogic.Kind(quests.errand)).toBe("Side")
		end)

		t.it("ein Ereignis wird als „Art:Id“ gemerkt", function()
			expect(QuestLogic.EventKey("ItemFound", "box")).toBe("ItemFound:box")
		end)
	end)

	t.describe("QuestLogic: Schritte prüfen", function()
		t.it("ein Schritt ist fertig, wenn alle Ereignisse passiert sind – egal in welcher Reihenfolge", function()
			local step = quests.office.Steps[1]
			local met = {}
			local complete, count = QuestLogic.Evaluate(step, { ["DocumentRead:roster"] = true }, met)
			expect(complete).toBeFalse()
			expect(count).toBe(1)
			complete, count = QuestLogic.Evaluate(step,
				{ ["DocumentRead:roster"] = true, ["DoorOpened:office"] = true }, met)
			expect(complete).toBeTrue()
			expect(count).toBe(2)
		end)

		t.it("einmal Erfülltes bleibt erfüllt", function()
			local step = quests.office.Steps[1]
			local met = { [1] = true }
			local _, count = QuestLogic.Evaluate(step, {}, met)
			expect(count).toBe(1)
		end)

		t.it("geskriptete Schritte und Schritte ohne Bedingungen schließen sich nie selbst ab", function()
			expect((QuestLogic.Evaluate({ Id = "x", Scripted = true }, {}, {}))).toBeFalse()
			expect((QuestLogic.Evaluate({ Id = "y" }, {}, {}))).toBeFalse()
			expect((QuestLogic.Evaluate(nil, {}, {}))).toBeFalse()
		end)
	end)

	t.describe("QuestLogic: Nebenaufgaben auslösen", function()
		t.it("startet die Nebenaufgabe, deren Auslöser passiert", function()
			expect(QuestLogic.Triggered(quests, "ZoneEntered", "Site", {})).toEqual({ "office" })
		end)

		t.it("laufende oder erledigte Nebenaufgaben starten nicht noch einmal", function()
			expect(QuestLogic.Triggered(quests, "ZoneEntered", "Site", { office = true })).toEqual({})
		end)

		t.it("andere Ereignisse und die Hauptgeschichte lösen nichts aus", function()
			expect(QuestLogic.Triggered(quests, "ZoneEntered", "Town", {})).toEqual({})
			expect(QuestLogic.Triggered(quests, "ItemFound", "Site", {})).toEqual({})
		end)
	end)

	t.describe("QuestLogic: Nebenaufgaben aus dem Sitzungszustand lesen", function()
		t.it("liest laufende Nebenaufgaben mit aktuellem Schritt und Fortschritt", function()
			local active, done = QuestLogic.ReadSides(quests, {
				Side_errand = 2,
				SideProgress_errand = 0,
				SideTotal_errand = 1,
				Side_office = 1,
				SideProgress_office = 1,
				SideTotal_office = 2,
			}, attr)
			expect(#active).toBe(2)
			expect(active[1].Id).toBe("errand")
			expect(active[1].Text).toBe("ERRAND_BRING")
			expect(active[1].Detail).toBe("ERRAND_BRING_DETAIL")
			expect(active[2].Id).toBe("office")
			expect(active[2].Progress).toBe(1)
			expect(active[2].Total).toBe(2)
			expect(#done).toBe(0)
		end)

		t.it("Erledigtes steht in der zweiten Liste, nicht bei den laufenden", function()
			local active, done = QuestLogic.ReadSides(quests, { SideDone_errand = true, Side_errand = 2 }, attr)
			expect(#active).toBe(0)
			expect(done).toEqual({ "errand" })
		end)

		t.it("unbekannte Schritte und die Hauptgeschichte werden übergangen", function()
			local active = QuestLogic.ReadSides(quests, { Side_errand = 9, Side_story = 1 }, attr)
			expect(#active).toBe(0)
		end)
	end)
end
