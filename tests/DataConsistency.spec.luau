--[[
	Cross-checks the data tables that reference each other by id, key or name, so a typo in
	one file is caught in Studio before it becomes a silent runtime bug.
	tools/luau_check.py checks the localization keys of string literals statically; this
	spec checks the same data at runtime, including keys that are built from ids.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Documents = require(Shared.Data.Documents)
local Quests = require(Shared.Data.Quests)
local Dialogues = require(Shared.Data.Dialogues)
local Cutscenes = require(Shared.Data.Cutscenes)
local NPCs = require(Shared.Data.NPCs)
local Enemies = require(Shared.Data.Enemies)
local Items = require(Shared.Data.Items)
local Checkpoints = require(Shared.Data.Checkpoints)
local Zones = require(Shared.Data.Zones)
local WorldLayout = require(Shared.Data.WorldLayout)
local Remotes = require(Shared.Net.Remotes)
local GameConfig = require(Shared.Config.Game)
local AudioConfig = require(Shared.Config.Audio)
local SettingsConfig = require(Shared.Config.Settings)
local Keybinds = require(Shared.Config.Keybinds)
local CombatConfig = require(Shared.Config.Combat)
local MovementConfig = require(Shared.Config.Movement)
local InventoryConfig = require(Shared.Config.Inventory)
local SaveConfig = require(Shared.Config.Save)
local SecurityConfig = require(Shared.Config.Security)
local VehiclesConfig = require(Shared.Config.Vehicles)
local PedestrianConfig = require(Shared.Config.Pedestrians)
local InventoryModel = require(Shared.Modules.InventoryModel)
local Constants = require(Shared.Constants)
local Localization = require(Shared.Localization)
local RigBuilder = require(ServerScriptService:WaitForChild("Server").Modules.RigBuilder)

-- Effect names handled by SessionService.ApplyEffects or registered by a service.
local KNOWN_EFFECTS = {
	SetFlag = true, -- SessionService
	SetFlags = true, -- SessionService
	AddCounter = true, -- SessionService
	QuestEvent = true, -- QuestService
	RevealName = true, -- NPCService
	Hint = true, -- StoryService -> TutorialController
	StartQuest = true, -- QuestService (Phase 6)
	GiveItem = true, -- InventoryService
	TakeItem = true, -- InventoryService
	RewardItems = true, -- InventoryService
	ShareDocument = true, -- StoryService (Phase 9a)
	UnlockDoor = true, -- StoryService (Phase 9a)
}
-- Condition names SessionService.CheckCondition understands (built in or registered).
local KNOWN_CONDITIONS = {
	Flag = true, NotFlag = true, MinCounter = true, -- SessionService
	Item = true, NoItem = true, -- InventoryService
	QuestActive = true, QuestDone = true, QuestNotStarted = true, -- QuestService
}
local HINT_IDS = {
	move = true, flashlight = true, interact = true, sprint = true, journal = true,
	crouch = true, perspective = true,
	stealth = true, attack = true, heavy = true, block = true, dodge = true, revive = true,
	inventory = true, medical = true, weapon = true,
}
-- Movement states only the server sets (never requested by a client).
local SERVER_ONLY_STATES = { Downed = true }
local QUEST_EVENTS = {
	DocumentRead = true, ZoneEntered = true, ItemFound = true, DialogueFinished = true, Story = true,
	DoorOpened = true,
}
-- Sounds the code plays by name (keep in sync with AudioController.Play / "PlaySound" calls).
local SOUNDS_USED = {
	"UIClick", "UIOpen", "Notification", "ObjectiveUpdated", "FlashlightClick", "ItemPickup",
	"SignalHum", "RadioStatic", "PadlockBreak", "DialogueBlip", "ChapterCard",
	-- Phase 5: combat, guards, downed
	"Swing", "HeavySwing", "PunchHit", "HeavyHit", "BlockImpact", "BlockBreak", "Dodge",
	"GuardSuspicious", "GuardAlert", "GuardKnockout", "PlayerDowned", "Revived",
	-- Phase 6: inventory
	"BatteryPickup", "PryOpen", "ItemEquip", "UseMedical", "DoorLocked", "DoorOpen", "DoorClose",
	-- Phase 9a: Chapters 2 and 3
	"RestoredSignal", "TinCans", "GateMotor",
}

local function isKey(key: any): boolean
	return type(key) == "string" and Localization.Has(key)
end

local function zoneExists(id: string): boolean
	for _, zone in Zones do
		if zone.Id == id then
			return true
		end
	end
	return false
end

local function checkItemCounts(expect, value)
	expect(type(value)).toBe("table")
	for itemId, count in value do
		expect(Items[itemId] ~= nil).toBe(true)
		expect(type(count) == "number" and count >= 1 and count % 1 == 0).toBe(true)
	end
end

local function checkEffects(expect, effects)
	if effects == nil then
		return
	end
	expect(type(effects)).toBe("table")
	for name, value in effects do
		expect(KNOWN_EFFECTS[name]).toBe(true)
		if name == "RevealName" then
			expect(NPCs[value] ~= nil).toBe(true)
		elseif name == "Hint" then
			expect(HINT_IDS[value]).toBe(true)
		elseif name == "StartQuest" then
			expect(Quests[value] ~= nil).toBe(true)
		elseif name == "GiveItem" or name == "TakeItem" or name == "RewardItems" then
			checkItemCounts(expect, value)
		elseif name == "ShareDocument" then
			expect(Documents[value] ~= nil).toBe(true)
		elseif name == "UnlockDoor" then
			expect(type(value) == "string" and #value > 0).toBe(true)
		end
	end
end

local function checkCondition(expect, condition)
	if condition == nil then
		return
	end
	expect(type(condition)).toBe("table")
	for name, value in condition do
		expect(KNOWN_CONDITIONS[name]).toBe(true)
		if name == "Item" or name == "NoItem" then
			expect(Items[value] ~= nil).toBe(true)
		elseif name == "QuestActive" or name == "QuestDone" or name == "QuestNotStarted" then
			expect(Quests[value] ~= nil).toBe(true)
		end
	end
end

return function(t)
	local expect = t.expect

	t.describe("Quests", function()
		t.it("die erste Quest existiert", function()
			expect(Quests[GameConfig.FirstQuest] ~= nil).toBe(true)
		end)
		t.it("Titel, Aufgaben und Rückblicke sind übersetzt", function()
			for _, quest in Quests do
				expect(isKey(quest.Title)).toBe(true)
				expect(#quest.Steps).toBeGreaterThan(0)
				for _, step in quest.Steps do
					expect(isKey(step.Text)).toBe(true)
					expect(isKey(step.Recap)).toBe(true)
					if step.Detail ~= nil then
						expect(isKey(step.Detail)).toBe(true)
					end
				end
			end
		end)
		t.it("Schritt-IDs sind eindeutig und jeder Schritt kann abgeschlossen werden", function()
			for _, quest in Quests do
				local seen = {}
				for _, step in quest.Steps do
					expect(seen[step.Id]).toBeNil()
					seen[step.Id] = true
					local requires = step.Requires or {}
					-- exactly one way to complete: a script or a list of events
					expect(step.Scripted == true or #requires > 0).toBe(true)
					expect(step.Scripted == true and #requires > 0).toBe(false)
					checkEffects(expect, step.OnComplete)
				end
				checkEffects(expect, quest.OnComplete)
			end
		end)
		t.it("benötigte Ereignisse verweisen auf Vorhandenes", function()
			for _, quest in Quests do
				for _, step in quest.Steps do
					for _, requirement in step.Requires or {} do
						expect(QUEST_EVENTS[requirement.Event]).toBe(true)
						local id = requirement.Id
						if requirement.Event == "DocumentRead" then
							expect(Documents[id] ~= nil).toBe(true)
						elseif requirement.Event == "ZoneEntered" then
							expect(zoneExists(id)).toBe(true)
						elseif requirement.Event == "ItemFound" then
							expect(isKey("item." .. id)).toBe(true)
						elseif requirement.Event == "DialogueFinished" then
							expect(Dialogues[id] ~= nil).toBe(true)
						end
					end
				end
			end
		end)
		t.it("Nebenaufgaben haben Zusammenfassung, gültigen Auslöser und gültige Belohnungen", function()
			local sides = 0
			for _, quest in Quests do
				local kind = quest.Kind or "Main"
				expect(kind == "Main" or kind == "Side").toBe(true)
				if kind == "Side" then
					sides += 1
					expect(isKey(quest.Summary)).toBe(true)
					if quest.Trigger then
						expect(QUEST_EVENTS[quest.Trigger.Event]).toBe(true)
						expect(type(quest.Trigger.Id)).toBe("string")
						if quest.Trigger.Event == "ZoneEntered" then
							expect(zoneExists(quest.Trigger.Id)).toBe(true)
						end
					end
					if quest.Rewards then
						checkItemCounts(expect, quest.Rewards)
						for itemId in quest.Rewards do
							expect(Items[itemId].Party ~= true).toBe(true)
						end
					end
				else
					-- the main story is started by the chapter scripts and gives no items
					expect(quest.Trigger).toBeNil()
					expect(quest.Rewards).toBeNil()
				end
			end
			expect(sides).toBeGreaterThan(0)
		end)
		t.it("jede Nebenaufgabe lässt sich starten (Auslöser oder StartQuest-Effekt im Dialog)", function()
			local startedByDialogue = {}
			for _, dialogue in Dialogues do
				for _, node in dialogue.Nodes do
					for _, choice in node.Choices or {} do
						if choice.Effects and choice.Effects.StartQuest then
							startedByDialogue[choice.Effects.StartQuest] = true
						end
					end
					if node.Effects and node.Effects.StartQuest then
						startedByDialogue[node.Effects.StartQuest] = true
					end
				end
			end
			for questId, quest in Quests do
				if quest.Kind == "Side" then
					expect(quest.Trigger ~= nil or startedByDialogue[questId] == true).toBe(true)
				end
			end
		end)
	end)

	t.describe("Gegenstände und Inventar", function()
		t.it("jeder Gegenstand hat Namen, Beschreibung, Kategorie und Stapelgröße", function()
			for itemId, item in Items do
				expect(isKey("item." .. itemId)).toBe(true)
				expect(isKey("item." .. itemId .. ".desc")).toBe(true)
				expect(table.find(InventoryConfig.CategoryOrder, item.Category) ~= nil).toBe(true)
				expect(type(item.MaxStack) == "number" and item.MaxStack >= 1 and item.MaxStack % 1 == 0).toBe(true)
				if item.Party then
					expect(item.Category).toBe("Quest")
					expect(item.Use).toBeNil()
					expect(item.Weapon).toBeNil()
				else
					-- personal items can be dropped into the world: they need a colour
					expect(typeof(item.Color)).toBe("Color3")
				end
			end
		end)
		t.it("jede Kategorie hat eine übersetzte Überschrift", function()
			for _, category in InventoryConfig.CategoryOrder do
				expect(isKey("inv.category." .. string.lower(category))).toBe(true)
			end
		end)
		t.it("Verwendungen und Waffen haben gültige Werte", function()
			for _, item in Items do
				local use = item.Use
				if use then
					expect(use.Kind == "Heal" or use.Kind == "Battery").toBe(true)
					expect((use.Time or 0) >= 0).toBe(true)
					if use.Kind == "Heal" then
						expect(use.Amount).toBeGreaterThan(0)
					else
						expect(use.Charge).toBeGreaterThan(0)
					end
				end
				local weapon = item.Weapon
				if weapon then
					expect(weapon.DamageMultiplier >= 1).toBe(true)
					expect((weapon.RangeBonus or 0) >= 0).toBe(true)
					if weapon.HitSound then
						expect(AudioConfig.Sounds[weapon.HitSound] ~= nil).toBe(true)
					end
					if weapon.Prop then
						expect(RigBuilder.KnownProps[weapon.Prop]).toBe(true)
					end
				end
			end
		end)
		t.it("die Taschenlampe ist ein Gegenstand, den man nicht verlieren kann", function()
			-- InventoryService and FlashlightService rely on the id "flashlight"
			expect(Items.flashlight ~= nil).toBe(true)
			expect(InventoryModel.CanDrop(Items.flashlight)).toBe(false)
		end)
		t.it("die Startausrüstung existiert und passt ins Inventar", function()
			for itemId, count in InventoryConfig.StarterItems do
				expect(Items[itemId] ~= nil).toBe(true)
				expect(Items[itemId].Party ~= true).toBe(true)
				expect(count <= Items[itemId].MaxStack).toBe(true)
			end
			expect(InventoryModel.SlotsUsed(Items, InventoryConfig.StarterItems) <= InventoryConfig.Slots).toBe(true)
		end)
		t.it("das Netzwerk akzeptiert nur persönliche Gegenstände und nur Waffen zum Ausrüsten", function()
			local use = Remotes.InventoryUse.Args[1]
			local equip = Remotes.InventoryEquip.Args[1]
			for itemId, item in Items do
				expect(use(itemId)).toBe(item.Party ~= true)
				expect(equip(itemId)).toBe(item.Weapon ~= nil)
			end
			expect(equip("")).toBe(true)
			expect(use("unknown_item")).toBe(false)
		end)
		t.it("Inventar und Heilen haben eine Tastenbelegung", function()
			expect(Keybinds.Inventory ~= nil).toBe(true)
			expect(Keybinds.UseMedical ~= nil).toBe(true)
		end)
	end)

	t.describe("Dokumente", function()
		t.it("haben einen bekannten Stil sowie übersetzten Titel und Text", function()
			local styles = { Note = true, Newspaper = true, Poster = true, Log = true, Phone = true }
			for id, document in Documents do
				expect(styles[document.Style]).toBe(true)
				expect(type(document.Collectible)).toBe("boolean")
				expect(isKey("doc." .. id .. ".title")).toBe(true)
				expect(isKey("doc." .. id .. ".body")).toBe(true)
				if document.JournalFlag ~= nil then
					expect(type(document.JournalFlag)).toBe("string")
				end
				checkEffects(expect, document.OnRead)
			end
		end)
	end)

	t.describe("Dialoge", function()
		t.it("gehören zu einem NPC (oder sind Erzählung für die Gruppe) und beginnen bei einem vorhandenen Knoten", function()
			for _, dialogue in Dialogues do
				expect(dialogue.Mode == "Party" or dialogue.Mode == "Personal").toBe(true)
				if dialogue.NPC == nil then
					-- narration without an NPC (e.g. sleep_vote) is only possible for the whole party
					expect(dialogue.Mode).toBe("Party")
				else
					expect(NPCs[dialogue.NPC] ~= nil).toBe(true)
				end
				expect(dialogue.Nodes[dialogue.Start] ~= nil).toBe(true)
			end
		end)
		t.it("jeder Knoten hat einen gültigen Sprecher (oder keinen), eine übersetzte Zeile und genau einen Weg weiter", function()
			for _, dialogue in Dialogues do
				for _, node in dialogue.Nodes do
					-- no speaker = narration (shown without a name)
					if node.Speaker ~= nil then
						expect(NPCs[node.Speaker] ~= nil).toBe(true)
					end
					expect(isKey(node.Text)).toBe(true)
					local ways = (if node.End then 1 else 0) + (if node.Next then 1 else 0)
						+ (if node.Choices then 1 else 0)
					expect(ways).toBe(1)
					if node.Next then
						expect(dialogue.Nodes[node.Next] ~= nil).toBe(true)
					end
					if node.Choices then
						expect(#node.Choices >= 1 and #node.Choices <= 4).toBe(true)
						local unconditional = 0
						for _, choice in node.Choices do
							expect(isKey(choice.Text)).toBe(true)
							expect(dialogue.Nodes[choice.Next] ~= nil).toBe(true)
							checkEffects(expect, choice.Effects)
							checkCondition(expect, choice.Requires)
							if choice.Requires == nil then
								unconditional += 1
							end
						end
						-- a conversation can never dead-end because every choice is hidden
						expect(unconditional).toBeGreaterThan(0)
					end
					checkEffects(expect, node.Effects)
				end
			end
		end)
		t.it("jeder Knoten ist erreichbar und jeder Weg endet", function()
			for _, dialogue in Dialogues do
				local reached = {}
				local queue = { dialogue.Start }
				local hasEnd = false
				while #queue > 0 do
					local id = table.remove(queue)
					if not reached[id] then
						reached[id] = true
						local node = dialogue.Nodes[id]
						hasEnd = hasEnd or node.End == true
						if node.Next then
							table.insert(queue, node.Next)
						end
						for _, choice in node.Choices or {} do
							table.insert(queue, choice.Next)
						end
					end
				end
				for id in dialogue.Nodes do
					expect(reached[id]).toBe(true)
				end
				expect(hasEnd).toBe(true)
			end
		end)
	end)

	t.describe("Zwischensequenzen", function()
		t.it("Menü-Schleife, Intro und Ende von Kapitel 1 existieren", function()
			expect(Cutscenes.menu ~= nil and Cutscenes.menu.Loop == true).toBe(true)
			expect(Cutscenes.intro ~= nil).toBe(true)
			expect(Cutscenes.chapter1_end ~= nil).toBe(true)
		end)
		t.it("die Zwischensequenzen von Kapitel 2 und 3 existieren und lassen sich überspringen (Phase 9a)", function()
			for _, id in { "chapter2_intro", "restoration", "chapter2_end", "chapter3_end" } do
				local cutscene = Cutscenes[id]
				expect(cutscene ~= nil).toBe(true)
				expect(cutscene.Skippable).toBe(true)
				expect(cutscene.Loop == true).toBe(false)
			end
		end)
		t.it("Zeitleisten bleiben innerhalb der Dauer und Texte sind übersetzt", function()
			for _, cutscene in Cutscenes do
				expect(cutscene.Duration).toBeGreaterThan(0)
				expect(#cutscene.Focus).toBeGreaterThan(0)
				expect(#cutscene.Shots).toBeGreaterThan(0)
				local lastShot = -1
				for _, shot in cutscene.Shots do
					expect(shot.At >= lastShot).toBe(true)
					expect(shot.At + shot.Duration <= cutscene.Duration + 0.01).toBe(true)
					lastShot = shot.At
				end
				for _, fade in cutscene.Fades do
					expect(fade.At + fade.Duration <= cutscene.Duration + 0.01).toBe(true)
				end
				for _, caption in cutscene.Captions do
					expect(isKey(caption.Text)).toBe(true)
					if caption.Speaker ~= nil then
						expect(isKey(caption.Speaker)).toBe(true)
					end
					expect(caption.At + caption.Duration <= cutscene.Duration + 0.01).toBe(true)
				end
				for _, card in cutscene.Cards do
					expect(isKey(card.Label)).toBe(true)
					expect(isKey(card.Title)).toBe(true)
				end
			end
		end)
	end)

	t.describe("NPCs", function()
		t.it("haben übersetzte Namen und sinnvolle Werte", function()
			for _, npc in NPCs do
				expect(isKey(npc.NameKey)).toBe(true)
				for _, prop in npc.Props or {} do
					expect(RigBuilder.KnownProps[prop]).toBe(true)
				end
				if npc.UnknownNameKey ~= nil then
					expect(isKey(npc.UnknownNameKey)).toBe(true)
				end
				expect(npc.WalkSpeed).toBeGreaterThan(0)
				expect(npc.TalkDistance).toBeGreaterThan(0)
			end
		end)
	end)

	t.describe("Remotes (Netzwerk)", function()
		t.it("sind korrekt aufgebaut; Client→Server-Remotes sind begrenzt und werden geprüft", function()
			local kinds = { RemoteEvent = true, UnreliableRemoteEvent = true, RemoteFunction = true }
			for _, definition in Remotes do
				expect(kinds[definition.Kind]).toBe(true)
				expect(definition.Direction == "ToServer" or definition.Direction == "ToClient").toBe(true)
				if definition.Direction == "ToServer" then
					expect(type(definition.Rate)).toBe("table")
					expect(definition.Rate.Burst).toBeGreaterThan(0)
					expect(definition.Rate.PerSecond).toBeGreaterThan(0)
					expect(type(definition.Args)).toBe("table")
				end
			end
		end)
	end)

	t.describe("Zonen und Audio", function()
		t.it("Zonennamen sind übersetzt", function()
			for _, zone in Zones do
				expect(isKey(zone.DisplayName)).toBe(true)
				if zone.Subtitle ~= nil then
					expect(isKey(zone.Subtitle)).toBe(true)
				end
			end
		end)
		t.it("jede Zonen-Atmosphäre hat einen Audio-Eintrag", function()
			for _, zone in Zones do
				if zone.Ambience then
					expect(AudioConfig.Ambience[zone.Ambience] ~= nil).toBe(true)
				end
			end
		end)
		t.it("jeder Sound nutzt eine vorhandene SoundGroup", function()
			local groups = { Music = true, SFX = true, Ambience = true, UI = true }
			for _, sound in AudioConfig.Sounds do
				expect(groups[sound.Group]).toBe(true)
			end
		end)
		t.it("jeder Sound, den der Code abspielt, hat einen Eintrag", function()
			for _, name in SOUNDS_USED do
				expect(AudioConfig.Sounds[name] ~= nil).toBe(true)
			end
		end)
	end)

	t.describe("Einstellungen und Eingabe", function()
		t.it("Standardwerte passen zu ihrem Typ", function()
			for _, definition in SettingsConfig.Definitions do
				if definition.Type == "Slider" then
					expect(definition.Default >= definition.Min and definition.Default <= definition.Max).toBe(true)
				elseif definition.Type == "Toggle" then
					expect(type(definition.Default)).toBe("boolean")
				elseif definition.Type == "Choice" then
					expect(table.find(definition.Options, definition.Default) ~= nil).toBe(true)
				else
					error("unbekannter Einstellungstyp " .. tostring(definition.Type))
				end
			end
		end)
		t.it("Beschriftungen, Optionen und Kategorien sind übersetzt", function()
			for _, definition in SettingsConfig.Definitions do
				expect(isKey(definition.Label)).toBe(true)
				expect(table.find(SettingsConfig.Categories, definition.Category) ~= nil).toBe(true)
				for _, label in definition.OptionLabels or {} do
					-- a key must exist; anything else is shown as written ("Deutsch")
					if Localization.LooksLikeKey(label) then
						expect(isKey(label)).toBe(true)
					end
				end
			end
			for _, category in SettingsConfig.Categories do
				expect(isKey("settings.category." .. string.lower(category))).toBe(true)
			end
		end)
		t.it("jede Tastenbelegung hat eine übersetzte Beschriftung und mindestens eine Eingabe", function()
			for _, binding in Keybinds do
				expect(isKey(binding.Label)).toBe(true)
				expect(#binding.Keyboard + #binding.Gamepad).toBeGreaterThan(0)
			end
		end)
	end)

	t.describe("Weltaufbau", function()
		t.it("hat einen Spawnpunkt für jeden Gruppenplatz", function()
			expect(#WorldLayout.PlayerHouse.SpawnPoints >= GameConfig.MaxPartySize).toBe(true)
		end)
		t.it("Bewegungszustände entsprechen den Werten, die der Server akzeptiert", function()
			local accepted = Remotes.RequestMovementState.Args[1]
			for _, state in Constants.MovementStates do
				-- "Downed" setzt nur der Server; ein Client darf ihn nie anfordern
				expect(accepted(state)).toBe(not SERVER_ONLY_STATES[state])
			end
		end)
	end)

	t.describe("Gegner und Kampf", function()
		t.it("jeder Gegnertyp hat einen übersetzten Namen, bekannte Requisiten und sinnvolle Werte", function()
			for _, enemy in Enemies do
				expect(isKey(enemy.NameKey)).toBe(true)
				expect(enemy.MaxHealth).toBeGreaterThan(0)
				expect(enemy.RunSpeed).toBeGreaterThan(enemy.WalkSpeed)
				for _, prop in enemy.Props or {} do
					expect(RigBuilder.KnownProps[prop]).toBe(true)
				end
				expect(enemy.Vision.CloseRange).toBeLessThan(enemy.Vision.Range)
				expect(enemy.Behaviour.SuspiciousAt).toBeLessThan(1)
				expect(enemy.Attack.Damage).toBeGreaterThan(0)
				expect(enemy.Attack.Cooldown >= enemy.Attack.Windup).toBe(true)
				if enemy.Attack.HitSound then
					expect(AudioConfig.Sounds[enemy.Attack.HitSound] ~= nil).toBe(true)
				end
			end
		end)

		t.it("jeder Wachposten nutzt einen vorhandenen Gegnertyp und eine gültige Route", function()
			local site = WorldLayout.NorthfieldSite
			expect(#site.Guards).toBeGreaterThan(0)
			for _, guard in site.Guards do
				expect(Enemies[guard.Type] ~= nil).toBe(true)
				expect(typeof(guard.Post)).toBe("Vector3")
				if guard.Route then
					expect(#guard.Route >= 2).toBe(true)
				end
				-- Posten liegen am Gelände (Wachen werden um ihren Posten geleint)
				local offset = Vector3.new(guard.Post.X - site.Center.X, 0, guard.Post.Z - site.Center.Z)
				expect(offset.Magnitude).toBeLessThan(site.Radius * 2)
			end
		end)

		t.it("Angriffe sind schneller wieder bereit, als sie dauern, und bezahlbar", function()
			local accepted = Remotes.CombatAttack.Args[1]
			for kind, attack in CombatConfig.Attacks do
				expect(accepted(kind)).toBe(true)
				expect(attack.Damage).toBeGreaterThan(0)
				expect(attack.Cooldown >= attack.Windup + attack.Recovery).toBe(true)
				expect(attack.StaminaCost).toBeLessThan(MovementConfig.Stamina.Max)
			end
		end)

		t.it("Block, Ausweichen und Am-Boden-Werte liegen im erlaubten Bereich", function()
			local block = CombatConfig.Block
			expect(block.DamageMultiplier >= 0 and block.DamageMultiplier < 1).toBe(true)
			expect(CombatConfig.Dodge.Invulnerable > 0).toBe(true)
			expect(CombatConfig.Dodge.Cooldown >= CombatConfig.Dodge.Duration).toBe(true)
			local downed = CombatConfig.Downed
			expect(downed.ReviveHoldSeconds).toBeLessThan(downed.BleedOutSeconds)
			expect(downed.ReviveHealthFraction > 0 and downed.ReviveHealthFraction <= 1).toBe(true)
		end)

		t.it("die Kampftasten gibt es auf jedem Gerät", function()
			for _, action in { "LightAttack", "HeavyAttack", "Block", "Dodge" } do
				local binding = Keybinds[action]
				expect(binding ~= nil).toBe(true)
				expect(#binding.Keyboard).toBeGreaterThan(0)
				expect(#binding.Gamepad).toBeGreaterThan(0)
				expect(binding.Touch).toBe(true)
			end
		end)
	end)

	t.describe("Der Osten: Route 9, Industriegebiet, Blackwood Research (Phase 8a)", function()
		local east = WorldLayout.EastBounds
		local bounds = WorldLayout.Bounds
		local research = WorldLayout.ResearchSite
		local fence = research.Fence

		local function onMap(position: Vector3): boolean
			local inTown = position.X >= bounds.MinX and position.X <= bounds.MaxX and position.Z >= bounds.MinZ
				and position.Z <= bounds.MaxZ
			local inEast = position.X >= east.MinX and position.X <= east.MaxX and position.Z >= east.MinZ
				and position.Z <= east.MaxZ
			return inTown or inEast
		end

		t.it("der Osten schließt an die Stadt an, und Route 9 setzt die Main Street fort", function()
			expect(east.MinX).toBe(bounds.MaxX)
			expect(east.MinZ >= bounds.MinZ and east.MaxZ <= bounds.MaxZ).toBe(true)
			expect(WorldLayout.Route9.StartX).toBe(WorldLayout.MainStreet.MaxX)
			expect(WorldLayout.Route9.EndX).toBeLessThan(east.MaxX)
		end)
		t.it("das Forschungsgelände samt Streifenweg liegt im Osten", function()
			expect(fence.MinX - 8).toBeGreaterThan(east.MinX)
			expect(fence.MaxX + 8).toBeLessThan(east.MaxX)
			expect(fence.MinZ - 8).toBeGreaterThan(east.MinZ)
			expect(fence.GateX - fence.GateWidth / 2).toBeGreaterThan(fence.MinX)
			expect(fence.GateX + fence.GateWidth / 2).toBeLessThan(fence.MaxX)
			expect(research.AccessRoad.X).toBe(fence.GateX)
		end)
		t.it("jede Wache am Forschungsgelände nutzt einen vorhandenen Gegnertyp und bleibt auf der Karte", function()
			expect(#research.Guards).toBeGreaterThan(0)
			for _, guard in research.Guards do
				expect(Enemies[guard.Type] ~= nil).toBe(true)
				expect(onMap(guard.Post)).toBe(true)
				for _, point in guard.Route or {} do
					expect(onMap(point)).toBe(true)
					-- Streifen laufen außerhalb des Zauns
					local inside = point.X > fence.MinX and point.X < fence.MaxX and point.Z > fence.MinZ
						and point.Z < fence.MaxZ
					expect(inside).toBe(false)
				end
			end
		end)
		t.it("jede Kamera hat einen gültigen Schwenk und schaut nach unten", function()
			expect(#research.Cameras).toBeGreaterThan(0)
			for _, camera in research.Cameras do
				expect(onMap(camera.Position)).toBe(true)
				expect(camera.Position.Y).toBeGreaterThan(3)
				expect(camera.Pitch).toBeLessThan(0)
				expect(camera.Sweep > 0 and camera.Sweep < 180).toBe(true)
				expect(camera.Period).toBeGreaterThan(0)
				expect(camera.Phase >= 0 and camera.Phase < 1).toBe(true)
			end
		end)
		t.it("die Kameras gehören zu einer vorhandenen Wachgruppe", function()
			expect(SecurityConfig.Group).toBe("research")
			expect(#research.Guards).toBeGreaterThan(0)
		end)
		t.it("Flutlichtbereiche und der Teststart liegen auf der Karte", function()
			for _, area in WorldLayout.LitAreas() do
				expect(onMap(area.Position)).toBe(true)
				expect(area.Radius).toBeGreaterThan(0)
			end
			expect(onMap(research.TestSpawn)).toBe(true)
		end)
		t.it("jedes Fahrzeug hat einen bekannten Typ und steht auf der Karte", function()
			expect(#WorldLayout.Vehicles).toBeGreaterThan(0)
			for _, vehicle in WorldLayout.Vehicles do
				expect(VehiclesConfig.Types[vehicle.Type] ~= nil).toBe(true)
				expect(onMap(vehicle.Position)).toBe(true)
				expect(vehicle.Facing.Magnitude).toBeGreaterThan(0)
			end
		end)
		t.it("die Gebäude des Industriegebiets überschneiden die Route 9 nicht", function()
			local edge = WorldLayout.Route9.RoadHalfWidth + WorldLayout.Route9.ShoulderWidth
			local industrial = WorldLayout.Industrial
			expect(industrial.Sawmill.MaxZ).toBeLessThan(-edge)
			expect(industrial.Substation.MaxZ).toBeLessThan(-edge)
			for _, warehouse in industrial.Warehouses do
				expect(warehouse.Center.Z - warehouse.Size.Y / 2).toBeGreaterThan(edge)
			end
			expect(fence.MaxZ).toBeLessThan(-edge)
		end)
	end)

	t.describe("Pine Street, Schule, Krankenhaus und Passanten (Phase 8b)", function()
		local pine = WorldLayout.PineStreet
		local school = WorldLayout.School
		local hospital = WorldLayout.Hospital
		local main = WorldLayout.MainStreet
		local westEdge = pine.X - pine.RoadHalfWidth - pine.SidewalkWidth
		local eastEdge = pine.X + pine.RoadHalfWidth + pine.SidewalkWidth

		t.it("die Pine Street beginnt an der Main Street und endet in der Stadt", function()
			expect(pine.StartZ).toBe(main.RoadHalfWidth)
			expect(pine.EndZ + pine.TurnRadius + pine.SidewalkWidth).toBeLessThan(WorldLayout.Bounds.MaxZ - 60)
			expect(eastEdge).toBeLessThan(WorldLayout.Bounds.MaxX)
		end)
		t.it("Schule und Krankenhaus stehen neben der Straße, nicht auf Fahrbahn oder Gehweg", function()
			for _, area in { school.Building, school.Gym, school.ParkingLot, school.Field } do
				expect(area.MaxX <= westEdge).toBe(true)
			end
			for _, area in { hospital.Building, hospital.Emergency, hospital.AmbulanceBay, hospital.ParkingLot,
				hospital.ServiceYard } do
				expect(area.MinX >= eastEdge).toBe(true)
				expect(area.MaxX).toBeLessThan(WorldLayout.Bounds.MaxX - 60)
			end
		end)
		t.it("die Teile von Schule und Krankenhaus überschneiden sich nicht", function()
			local function overlap(a, b): boolean
				return a.MinX < b.MaxX and b.MinX < a.MaxX and a.MinZ < b.MaxZ and b.MinZ < a.MaxZ
			end
			local schoolParts = { school.Building, school.Gym, school.ParkingLot, school.Field }
			local hospitalParts = { hospital.Building, hospital.Emergency, hospital.AmbulanceBay, hospital.ServiceYard,
				hospital.ParkingLot }
			for _, parts in { schoolParts, hospitalParts } do
				for i = 1, #parts do
					for j = i + 1, #parts do
						expect(overlap(parts[i], parts[j])).toBe(false)
					end
				end
			end
		end)
		t.it("Passanten haben übersetzte Sätze und sinnvolle Werte", function()
			expect(isKey("npc.passerby")).toBe(true)
			expect(#PedestrianConfig.Barks).toBeGreaterThan(3)
			for _, key in PedestrianConfig.Barks do
				expect(isKey(key)).toBe(true)
			end
			expect(PedestrianConfig.WalkSpeed.Min > 0 and PedestrianConfig.WalkSpeed.Min <= PedestrianConfig.WalkSpeed.Max)
				.toBe(true)
			expect(PedestrianConfig.IdleTime.Min <= PedestrianConfig.IdleTime.Max).toBe(true)
			expect(#PedestrianConfig.Skin * #PedestrianConfig.Tops * #PedestrianConfig.Bottoms).toBeGreaterThan(0)
			for _, band in PedestrianConfig.Density do
				expect(band.Count >= 0).toBe(true)
			end
		end)
		t.it("die Interaktionen für Passanten und Autos-Ordner sind vorhanden", function()
			local interactions = ServerScriptService:WaitForChild("Server"):WaitForChild("Interactions")
			expect(interactions:FindFirstChild("Chat") ~= nil).toBe(true)
			expect(Constants.Names.Traffic ~= Constants.Names.Pedestrians).toBe(true)
		end)
	end)

	t.describe("Spielstände (Phase 7)", function()
		t.it("jeder Kontrollpunkt hat eine eindeutige Kennung, ein Kapitel und eine übersetzte Beschriftung", function()
			local seen = {}
			for _, checkpoint in Checkpoints do
				expect(type(checkpoint.Id)).toBe("string")
				expect(seen[checkpoint.Id]).toBeNil()
				seen[checkpoint.Id] = true
				expect(type(checkpoint.Chapter)).toBe("number")
				for _, language in Localization.Languages do
					expect(Localization.Has(checkpoint.Label, language)).toBe(true)
				end
			end
		end)

		t.it("die Sperre läuft erst nach mehreren verpassten automatischen Speicherungen ab", function()
			expect(SaveConfig.LockTimeout >= SaveConfig.AutosaveInterval * 3).toBe(true)
			expect(SaveConfig.Retries).toBeGreaterThan(0)
			expect(SaveConfig.LockRetries).toBeGreaterThan(0)
		end)

		t.it("der Start akzeptiert Fortsetzen und Neues Spiel", function()
			local accepted = Remotes.LobbyStart.Args[1]
			expect(accepted("Continue")).toBe(true)
			expect(accepted("New")).toBe(true)
			expect(accepted("Cheat")).toBe(false)
		end)

		t.it("alle Einstellungen passen in eine Speichernachricht", function()
			local values = {}
			for _, definition in SettingsConfig.Definitions do
				values[definition.Key] = definition.Default
			end
			expect(Remotes.SaveSettings.Args[1](values)).toBe(true)
		end)

		t.it("die Startgegenstände passen in die Plätze, die Taschenlampe kann nie verloren gehen", function()
			expect(InventoryModel.SlotsUsed(Items, InventoryConfig.StarterItems) <= InventoryConfig.Slots).toBe(true)
			expect(Items.flashlight.Droppable).toBe(false)
		end)
	end)

	t.describe("Kapitel 2 und 3 (Phase 9a)", function()
		local ridge = WorldLayout.RidgeSite
		local fence = ridge.Fence
		local bounds = WorldLayout.Bounds
		local STORY_YEAR = 2024 -- docs/STORY_BIBLE.md: the game starts on Thu Oct 17, 2024

		local function inRect(rect, position: Vector3, margin: number?): boolean
			local m = margin or 0
			return position.X >= rect.MinX + m and position.X <= rect.MaxX - m
				and position.Z >= rect.MinZ + m and position.Z <= rect.MaxZ - m
		end
		local function boxRect(center: Vector3, size: Vector2)
			return {
				MinX = center.X - size.X / 2,
				MaxX = center.X + size.X / 2,
				MinZ = center.Z - size.Y / 2,
				MaxZ = center.Z + size.Y / 2,
			}
		end
		local function overlap(a, b): boolean
			return a.MinX < b.MaxX and b.MinX < a.MaxX and a.MinZ < b.MaxZ and b.MinZ < a.MaxZ
		end
		local function flat(position: Vector3): Vector3
			return Vector3.new(position.X, 0, position.Z)
		end
		-- Sakamoto's method: 0 = Sunday, 4 = Thursday, 5 = Friday
		local MONTH_OFFSET = { 0, 3, 2, 5, 0, 3, 5, 1, 4, 6, 2, 4 }
		local function weekday(year: number, month: number, day: number): number
			if month < 3 then
				year -= 1
			end
			return (year + math.floor(year / 4) - math.floor(year / 100) + math.floor(year / 400)
				+ MONTH_OFFSET[month] + day) % 7
		end

		t.it("die Wochentagsrechnung stimmt (bekannte Daten)", function()
			expect(weekday(2024, 10, 17)).toBe(4) -- Spielbeginn, Donnerstag
			expect(weekday(2024, 10, 18)).toBe(5) -- Freitag
			expect(weekday(2024, 10, 14)).toBe(1) -- Montag (dritter Stromausfall)
			expect(weekday(2019, 10, 3)).toBe(4) -- Clara Reyes
			expect(weekday(2000, 1, 1)).toBe(6) -- Samstag
		end)

		t.it("die Hauptgeschichte führt ohne Lücke von Kapitel 1 bis 3", function()
			local chain = { { "night_ends", 1 }, { "first_clue", 2 }, { "the_forest", 3 }, { "free_roam", 3 } }
			for _, entry in chain do
				local quest = Quests[entry[1]]
				expect(quest ~= nil).toBe(true)
				expect(quest.Kind or "Main").toBe("Main")
				expect(quest.Chapter).toBe(entry[2])
			end
			expect(Quests.first_clue.OnComplete.SetFlag).toBe("Chapter2Complete")
			expect(Quests.the_forest.OnComplete.SetFlag).toBe("Chapter3Complete")
			-- free play after Chapter 3 never completes on its own
			expect(#Quests.free_roam.Steps).toBe(1)
			expect(Quests.free_roam.Steps[1].Scripted).toBe(true)
		end)

		t.it("die Kontrollpunkte folgen der Geschichte, und jedes Test-Flag wird im Spiel wirklich gesetzt", function()
			local setFlags = {}
			local function collect(effects)
				if effects == nil then
					return
				end
				if effects.SetFlag then
					setFlags[effects.SetFlag] = true
				end
				for _, flag in effects.SetFlags or {} do
					setFlags[flag] = true
				end
			end
			for _, dialogue in Dialogues do
				for _, node in dialogue.Nodes do
					collect(node.Effects)
					for _, choice in node.Choices or {} do
						collect(choice.Effects)
					end
				end
			end
			for _, document in Documents do
				collect(document.OnRead)
				if document.JournalFlag then
					setFlags[document.JournalFlag] = true
				end
			end
			for _, quest in Quests do
				collect(quest.OnComplete)
				for _, step in quest.Steps do
					collect(step.OnComplete)
				end
			end

			local lastChapter = 0
			for _, checkpoint in Checkpoints do
				expect(checkpoint.Chapter >= lastChapter).toBe(true)
				lastChapter = checkpoint.Chapter
				expect(type(checkpoint.TestFlags)).toBe("table")
				local seen = {}
				for _, flag in checkpoint.TestFlags do
					expect(seen[flag]).toBeNil()
					seen[flag] = true
					local npcId = string.match(flag, "^Known_(.+)$")
					local itemId = string.match(flag, "^Item_(.+)$")
					if npcId then
						expect(NPCs[npcId] ~= nil).toBe(true)
					elseif itemId then
						expect(Items[itemId] ~= nil).toBe(true)
					else
						expect(setFlags[flag]).toBe(true)
					end
				end
			end
		end)

		t.it("die Kamm-Anlage liegt auf der Karte, mit dem Tor im Westzaun und der Lücke im Ostzaun", function()
			local pad = ridge.Pad
			expect(pad.MinX >= bounds.MinX and pad.MaxX <= bounds.MaxX).toBe(true)
			expect(pad.MinZ >= bounds.MinZ and pad.MaxZ <= bounds.MaxZ).toBe(true)
			-- the levelled pad reaches past the fence on every side
			expect(pad.MinX < fence.MinX and pad.MaxX > fence.MaxX).toBe(true)
			expect(pad.MinZ < fence.MinZ and pad.MaxZ > fence.MaxZ).toBe(true)
			expect(inRect(fence, ridge.Center)).toBe(true)
			expect(fence.GateZ - fence.GateWidth / 2 > fence.MinZ).toBe(true)
			expect(fence.GateZ + fence.GateWidth / 2 < fence.MaxZ).toBe(true)
			expect(ridge.Gap.MinZ < ridge.Gap.MaxZ).toBe(true)
			expect(ridge.Gap.MinZ > fence.MinZ and ridge.Gap.MaxZ < fence.MaxZ).toBe(true)
		end)

		t.it("Wachhaus, Aufzugshaus und Wachen stehen im Zaun; keine Wachrunde läuft durch ein Gebäude", function()
			local gatehouse = boxRect(ridge.Gatehouse.Center, ridge.Gatehouse.Size)
			local lift = boxRect(ridge.LiftHouse.Center, ridge.LiftHouse.Size)
			for _, rect in { gatehouse, lift } do
				expect(rect.MinX > fence.MinX and rect.MaxX < fence.MaxX).toBe(true)
				expect(rect.MinZ > fence.MinZ and rect.MaxZ < fence.MaxZ).toBe(true)
			end
			expect(overlap(gatehouse, lift)).toBe(false)
			local function clear(position: Vector3): boolean
				return inRect(fence, position, 1) and not inRect(gatehouse, position) and not inRect(lift, position)
			end
			expect(#ridge.Guards).toBeGreaterThan(0)
			for _, guard in ridge.Guards do
				expect(Enemies[guard.Type] ~= nil).toBe(true)
				expect(clear(guard.Post)).toBe(true)
				local route = guard.Route or {}
				for index, point in route do
					local nextPoint = route[index % #route + 1]
					local length = (nextPoint - point).Magnitude
					for step = 0, math.ceil(length) do
						local sample = point:Lerp(nextPoint, if length > 0 then math.min(step / length, 1) else 0)
						expect(clear(sample)).toBe(true)
					end
				end
			end
		end)

		t.it("der Pfad beginnt auf der Lichtung am Turm und endet am Tor; der Mann im Schlafanzug geht bis vor den Aufzug", function()
			local lookout = WorldLayout.RangerLookout
			local function onClearing(position: Vector3): boolean
				return (flat(position) - flat(lookout.Center)).Magnitude <= lookout.ClearingRadius
			end
			local function atGate(position: Vector3): boolean
				return math.abs(position.X - fence.MinX) <= 3 and math.abs(position.Z - fence.GateZ) <= fence.GateWidth / 2
			end
			expect(onClearing(ridge.Trail[1])).toBe(true)
			expect(atGate(ridge.Trail[#ridge.Trail])).toBe(true)
			expect(onClearing(ridge.TestSpawn)).toBe(true)

			local path = ridge.ListenerPath
			expect(onClearing(path[1])).toBe(true)
			local throughGate = false
			for _, point in path do
				throughGate = throughGate or atGate(point)
			end
			expect(throughGate).toBe(true)
			-- the last point is in front of the lift house's west wall (the alcove door)
			local lift = boxRect(ridge.LiftHouse.Center, ridge.LiftHouse.Size)
			local last = path[#path]
			expect(last.X < lift.MinX and lift.MinX - last.X <= 6).toBe(true)
			expect(math.abs(last.Z - ridge.LiftHouse.Center.Z) <= 3.5).toBe(true)
			-- the scene starts before the party can reach the gate
			expect(ridge.ListenerTriggerRadius).toBeGreaterThan(20)
		end)

		t.it("Arthur setzt die Gruppe am Forstweg ab, wo der Pfad zum Lager beginnt; Dawes wartet im Lager", function()
			local road = WorldLayout.LoggingRoad
			local drop = WorldLayout.DropOff.Position
			expect(math.abs(drop.X - road.X) <= road.Width / 2).toBe(true)
			expect(drop.Z <= road.StartZ and drop.Z >= road.EndZ).toBe(true)
			local camp = WorldLayout.HiddenCamp
			expect((flat(drop) - flat(camp.Path[1])).Magnitude).toBeLessThan(12)
			expect((flat(WorldLayout.DawesSpot.Meet) - flat(camp.Center)).Magnitude <= camp.Radius).toBe(true)
			expect((flat(WorldLayout.DawesSpot.Hidden) - flat(camp.Center)).Magnitude <= camp.Radius + 4).toBe(true)
		end)

		t.it("die Daten im Gazette-Archiv fallen auf einen Donnerstag, auf Deutsch wie auf Englisch", function()
			local de = Localization.GetTable("de") :: { [string]: string }
			local en = Localization.GetTable("en") :: { [string]: string }
			local function dates(text: string, pattern: string)
				local list = {}
				for day, year in string.gmatch(text, pattern) do
					table.insert(list, { tonumber(year), tonumber(day) })
				end
				return list
			end
			local german = dates(de["doc.gazette_archive.body"], "Do%., (%d+)%. Oktober (%d+)")
			local english = dates(en["doc.gazette_archive.body"], "Thu, October (%d+), (%d+)")
			expect(#german).toBeGreaterThan(3)
			expect(#english).toBe(#german)
			local hasClara = false
			for index, date in german do
				expect(weekday(date[1], 10, date[2])).toBe(4)
				expect(english[index][1]).toBe(date[1])
				expect(english[index][2]).toBe(date[2])
				hasClara = hasClara or (date[1] == 2019 and date[2] == 3)
			end
			-- Clara Reyes disappeared on Thu Oct 3, 2019 (doc.missing_clara)
			expect(hasClara).toBe(true)
		end)

		t.it("die Wochentage im Übergabeprotokoll passen zum Oktober 2024", function()
			local de = Localization.GetTable("de") :: { [string]: string }
			local en = Localization.GetTable("en") :: { [string]: string }
			local germanDays = { Do = 4, Fr = 5 }
			local englishDays = { Thu = 4, Fri = 5 }
			local germanCount, englishCount = 0, 0
			for name, day in string.gmatch(de["doc.intake_log.body"], "(%a%a)%. (%d+)%.10%.") do
				germanCount += 1
				expect(germanDays[name] ~= nil).toBe(true)
				expect(weekday(STORY_YEAR, 10, tonumber(day) :: number)).toBe(germanDays[name])
			end
			for name, day in string.gmatch(en["doc.intake_log.body"], "(%a%a%a) 10/(%d+)") do
				englishCount += 1
				expect(englishDays[name] ~= nil).toBe(true)
				expect(weekday(STORY_YEAR, 10, tonumber(day) :: number)).toBe(englishDays[name])
			end
			expect(germanCount).toBeGreaterThan(0)
			expect(englishCount).toBe(germanCount)
		end)

		t.it("die Dokumente von Kapitel 2 und 3 haben Titel und Text in beiden Sprachen", function()
			local ids = { "restored_recording", "gazette_archive", "northfield_memo", "dawes_message", "dawes_notebook",
				"intake_log" }
			for _, id in ids do
				expect(Documents[id] ~= nil).toBe(true)
				for _, language in Localization.Languages do
					expect(Localization.Has("doc." .. id .. ".title", language)).toBe(true)
					expect(Localization.Has("doc." .. id .. ".body", language)).toBe(true)
				end
			end
		end)

		t.it("die Interaktion für Story-Auslöser ist vorhanden", function()
			local interactions = ServerScriptService:WaitForChild("Server"):WaitForChild("Interactions")
			expect(interactions:FindFirstChild("StoryTrigger") ~= nil).toBe(true)
		end)
	end)
end
