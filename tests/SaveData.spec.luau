local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local SaveData = require(Shared.Modules.SaveData)

return function(t)
	local expect = t.expect
	local nan = 0 / 0

	-- Fixed test content (independent of tuning changes in the real data).
	local items = {
		lamp = { Category = "Tool", MaxStack = 1, Droppable = false },
		cell = { Category = "Supply", MaxStack = 4 },
		gauze = { Category = "Medical", MaxStack = 5 },
		bar = { Category = "Weapon", MaxStack = 1, Weapon = { DamageMultiplier = 1.5 } },
		relic = { Category = "Quest", MaxStack = 1, Party = true },
	}
	local settings = {
		{ Key = "Language", Type = "Choice", Options = { "de", "en", "Auto" }, Default = "de" },
		{ Key = "Hints", Type = "Toggle", Default = true },
		{ Key = "Volume", Type = "Slider", Min = 0, Max = 1, Default = 0.8 },
	}
	local checkpoints = {
		{ Id = "first", Chapter = 1, Live = true },
		{ Id = "second", Chapter = 2 },
	}
	local quests = {
		main = { Kind = "Main", Steps = { { Id = "a" } } },
		errand = { Kind = "Side", Steps = { { Id = "a" }, { Id = "b" } } },
		other = { Kind = "Side", Steps = { { Id = "a" } } },
	}
	local catalog = {
		Items = items,
		Slots = 3,
		SettingDefinitions = settings,
		Checkpoints = checkpoints,
		Quests = quests,
		BatteryMax = 100,
	}

	t.describe("SaveData: neue Spielstände und Versionen", function()
		t.it("ein neuer Spieler bekommt vollständige Standardwerte", function()
			local data, reason = SaveData.Migrate(nil)
			expect(reason).toBeNil()
			expect(data.Version).toBe(SaveData.Version)
			expect(data.Inventory).toEqual({})
			expect(data.Rewards).toEqual({})
			expect(data.StarterGiven).toBe(false)
			expect(data.Story.Checkpoint).toBeNil()
		end)

		t.it("Daten ohne Versionsnummer werden auf die aktuelle Version gebracht", function()
			local data, reason = SaveData.Migrate({ Inventory = { cell = 2 } })
			expect(reason).toBeNil()
			expect(data.Version).toBe(SaveData.Version)
			expect(data.Inventory.cell).toBe(2)
		end)

		t.it("kaputte Daten werden gemeldet statt durch Standardwerte ersetzt", function()
			local data, reason = SaveData.Migrate("kaputt")
			expect(data).toBeNil()
			expect(reason).toBe("corrupt")
			expect(select(2, SaveData.Migrate({ Version = -1 }))).toBe("corrupt")
			expect(select(2, SaveData.Migrate({ Version = 1.5 }))).toBe("corrupt")
			expect(select(2, SaveData.Migrate({ Version = nan }))).toBe("corrupt")
		end)

		t.it("Daten aus einer neueren Spielversion werden nicht angefasst", function()
			local data, reason = SaveData.Migrate({ Version = SaveData.Version + 1 })
			expect(data).toBeNil()
			expect(reason).toBe("newer")
		end)

		t.it("die Umwandlung verändert die geladenen Rohdaten nicht", function()
			local raw = { Inventory = { cell = 2 } }
			SaveData.Migrate(raw)
			expect(raw.Version).toBeNil()
		end)
	end)

	t.describe("SaveData: Einstellungen", function()
		t.it("Schieberegler werden begrenzt, ungültige Zahlen abgelehnt", function()
			expect(SaveData.CheckSetting(settings[3], 0.5)).toBe(0.5)
			expect(SaveData.CheckSetting(settings[3], 7)).toBe(1)
			expect(SaveData.CheckSetting(settings[3], -3)).toBe(0)
			expect(SaveData.CheckSetting(settings[3], nan)).toBeNil()
			expect(SaveData.CheckSetting(settings[3], math.huge)).toBeNil()
			expect(SaveData.CheckSetting(settings[3], "0.5")).toBeNil()
		end)

		t.it("Schalter nur mit Wahrheitswerten, Auswahl nur mit erlaubten Optionen", function()
			expect(SaveData.CheckSetting(settings[2], false)).toBe(false)
			expect(SaveData.CheckSetting(settings[2], "true")).toBeNil()
			expect(SaveData.CheckSetting(settings[1], "en")).toBe("en")
			expect(SaveData.CheckSetting(settings[1], "fr")).toBeNil()
		end)

		t.it("unbekannte und ungültige Einstellungen fallen weg", function()
			local clean = SaveData.SanitizeSettings({ Language = "en", Hints = 1, Volume = 2, Cheat = true }, settings)
			expect(clean).toEqual({ Language = "en", Volume = 1 })
			expect(SaveData.SanitizeSettings("nichts", settings)).toEqual({})
		end)
	end)

	t.describe("SaveData: Inventar", function()
		t.it("unbekannte Gegenstände, Gruppen-Gegenstände und ungültige Anzahlen fallen weg", function()
			local clean = SaveData.SanitizeInventory({
				cell = 3,
				ghost = 1,
				relic = 1,
				gauze = 0,
				bar = nan,
			}, items, 3)
			expect(clean).toEqual({ cell = 3 })
		end)

		t.it("Kommazahlen werden abgerundet", function()
			expect(SaveData.SanitizeInventory({ cell = 2.7 }, items, 3)).toEqual({ cell = 2 })
		end)

		t.it("was nicht in die Plätze passt, fällt weg – nie die Lampe", function()
			-- 3 slots: the lamp (never droppable) first, then by id: bar, cell (4 + 4 = 2 slots)
			local clean = SaveData.SanitizeInventory({ lamp = 1, cell = 8, bar = 1, gauze = 5 }, items, 3)
			expect(clean.lamp).toBe(1)
			expect(clean.bar).toBe(1)
			expect(clean.cell).toBe(4)
			expect(clean.gauze).toBeNil()
		end)

		t.it("ausgerüstet bleibt nur eine Waffe, die der Spieler noch trägt", function()
			expect(SaveData.SanitizeEquipped("bar", items, { bar = 1 })).toBe("bar")
			expect(SaveData.SanitizeEquipped("bar", items, {})).toBeNil()
			expect(SaveData.SanitizeEquipped("cell", items, { cell = 1 })).toBeNil()
			expect(SaveData.SanitizeEquipped(42, items, {})).toBeNil()
		end)
	end)

	t.describe("SaveData: Geschichte und Kontrollpunkte", function()
		t.it("Kontrollpunkte haben eine Reihenfolge; unbekannte zählen nicht", function()
			expect(SaveData.CheckpointRank(checkpoints, "first")).toBe(1)
			expect(SaveData.CheckpointRank(checkpoints, "second")).toBe(2)
			expect(SaveData.CheckpointRank(checkpoints, "nope")).toBe(0)
			expect(SaveData.CheckpointRank(checkpoints, nil)).toBe(0)
		end)

		t.it("ohne Kontrollpunkt wird nichts von der Geschichte übernommen", function()
			local story = SaveData.SanitizeStory({ Flags = { MetArthur = true } }, checkpoints, quests)
			expect(story.Checkpoint).toBeNil()
			expect(story.Flags).toEqual({})
		end)

		t.it("Flags und Zähler werden geprüft", function()
			local story = SaveData.SanitizeStory({
				Checkpoint = "first",
				Flags = { MetArthur = true, Mood = "calm", ["bad name"] = true, Big = nan, Table = {} },
				Counters = { Trust = 3, Broken = "x", Huge = 1e9 },
			}, checkpoints, quests)
			expect(story.Flags).toEqual({ MetArthur = true, Mood = "calm" })
			expect(story.Counters).toEqual({ Trust = 3, Huge = 1e6 })
		end)

		t.it("Nebenaufgaben: nur bekannte, Schritte im gültigen Bereich, erledigte laufen nicht", function()
			local story = SaveData.SanitizeStory({
				Checkpoint = "first",
				Sides = { errand = 2, other = 1, main = 1, ghost = 1 },
				SidesDone = { other = true, main = true },
			}, checkpoints, quests)
			expect(story.Sides).toEqual({ errand = 2 })
			expect(story.SidesDone).toEqual({ other = true })
			local tooFar = SaveData.SanitizeStory({ Checkpoint = "first", Sides = { errand = 3 } }, checkpoints, quests)
			expect(tooFar.Sides).toEqual({})
		end)

		t.it("Ereignisse ohne Doppelte und ohne ungültige Einträge", function()
			local story = SaveData.SanitizeStory({
				Checkpoint = "first",
				Events = { "ItemFound:phone", "ItemFound:phone", 5, "", "DocumentRead:note" },
			}, checkpoints, quests)
			expect(story.Events).toEqual({ "ItemFound:phone", "DocumentRead:note" })
		end)

		t.it("der Stand der Gruppe wird übernommen, wenn der Spieler nicht weiter ist", function()
			local data = SaveData.Default()
			local snapshot = { Checkpoint = "first", Flags = { A = true } }
			expect(SaveData.ApplySnapshot(data, snapshot, checkpoints)).toBe(true)
			expect(data.Story.Flags.A).toBe(true)
			-- a copy: later changes to the party state do not leak into the saved data
			snapshot.Flags.A = false
			expect(data.Story.Flags.A).toBe(true)
		end)

		t.it("wer schon weiter ist, behält seinen eigenen Stand", function()
			local data = SaveData.Default()
			data.Story = { Checkpoint = "second", Flags = { Mine = true } }
			expect(SaveData.ApplySnapshot(data, { Checkpoint = "first", Flags = {} }, checkpoints)).toBe(false)
			expect(data.Story.Flags.Mine).toBe(true)
			expect(SaveData.ApplySnapshot(data, { Checkpoint = nil }, checkpoints)).toBe(false)
		end)

		t.it("ein neues Spiel setzt Geschichte, Gegenstände und Belohnungen zurück, nicht die Einstellungen", function()
			local data = SaveData.Default()
			data.Settings = { Language = "en" }
			data.Inventory = { cell = 2 }
			data.Equipped = "bar"
			data.Battery = 20
			data.StarterGiven = true
			data.Rewards = { ["quest:errand"] = true }
			data.Story.Checkpoint = "first"
			SaveData.ResetProgress(data)
			expect(data.Settings.Language).toBe("en")
			expect(data.Inventory).toEqual({})
			expect(data.Equipped).toBeNil()
			expect(data.Battery).toBeNil()
			expect(data.StarterGiven).toBe(false)
			expect(data.Rewards).toEqual({})
			expect(data.Story.Checkpoint).toBeNil()
		end)
	end)

	t.describe("SaveData: Belohnungen nur einmal", function()
		t.it("eine Belohnung wird vor dem Vergeben vermerkt und danach abgelehnt", function()
			local data = SaveData.Default()
			expect(SaveData.HasReward(data, "quest:errand")).toBe(false)
			expect(SaveData.MarkReward(data, "quest:errand")).toBe(true)
			expect(SaveData.HasReward(data, "quest:errand")).toBe(true)
			expect(SaveData.MarkReward(data, "quest:errand")).toBe(false)
		end)

		t.it("ungültige Belohnungs-Kennungen werden nie vergeben", function()
			local data = SaveData.Default()
			expect(SaveData.MarkReward(data, "")).toBe(false)
			expect(SaveData.MarkReward(data, "mit leerzeichen")).toBe(false)
		end)
	end)

	t.describe("SaveData: ganzer Spielstand", function()
		t.it("jedes Feld ist danach vorhanden und geprüft", function()
			local clean = SaveData.Sanitize({
				Settings = { Language = "en" },
				Inventory = { bar = 1, cell = 2 },
				Equipped = "bar",
				Battery = 250,
				StarterGiven = true,
				Rewards = { ["quest:errand"] = true, ["kaputt id"] = true, other = false },
				Stats = { Sessions = 3, PlaySeconds = -5 },
			}, catalog)
			expect(clean.Version).toBe(SaveData.Version)
			expect(clean.Settings).toEqual({ Language = "en" })
			expect(clean.Inventory).toEqual({ bar = 1, cell = 2 })
			expect(clean.Equipped).toBe("bar")
			expect(clean.Battery).toBe(100)
			expect(clean.StarterGiven).toBe(true)
			expect(clean.Rewards).toEqual({ ["quest:errand"] = true })
			expect(clean.Stats.Sessions).toBe(3)
			expect(clean.Stats.PlaySeconds).toBe(0)
			expect(clean.Story.Checkpoint).toBeNil()
		end)

		t.it("ein leerer oder falscher Spielstand ergibt die Standardwerte", function()
			local clean = SaveData.Sanitize("falsch", catalog)
			expect(clean.Inventory).toEqual({})
			expect(clean.Battery).toBeNil()
			expect(clean.StarterGiven).toBe(false)
		end)
	end)

	t.describe("SaveData: Sitzungssperre", function()
		t.it("frei, eigene, verlassene und belegte Sperren werden unterschieden", function()
			expect(SaveData.LockStatus(nil, "A", 1000, 600)).toBe("Free")
			expect(SaveData.LockStatus({ JobId = "A", Time = 900 }, "A", 1000, 600)).toBe("Ours")
			expect(SaveData.LockStatus({ JobId = "B", Time = 900 }, "A", 1000, 600)).toBe("Taken")
			expect(SaveData.LockStatus({ JobId = "B", Time = 100 }, "A", 1000, 600)).toBe("Stale")
			expect(SaveData.LockStatus({ JobId = "B" }, "A", 1000, 600)).toBe("Stale")
			expect(SaveData.LockStatus({ JobId = 7 }, "A", 1000, 600)).toBe("Free")
		end)
	end)
end
