--[[
	Cross-checks the data tables that reference each other by id, key or name, so a typo in
	one file is caught in Studio before it becomes a silent runtime bug.
	tools/luau_check.py checks the localization keys of string literals statically; this
	spec checks the same data at runtime, including keys that are built from ids.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Documents = require(Shared.Data.Documents)
local Quests = require(Shared.Data.Quests)
local Dialogues = require(Shared.Data.Dialogues)
local Cutscenes = require(Shared.Data.Cutscenes)
local NPCs = require(Shared.Data.NPCs)
local Zones = require(Shared.Data.Zones)
local WorldLayout = require(Shared.Data.WorldLayout)
local Remotes = require(Shared.Net.Remotes)
local GameConfig = require(Shared.Config.Game)
local AudioConfig = require(Shared.Config.Audio)
local SettingsConfig = require(Shared.Config.Settings)
local Keybinds = require(Shared.Config.Keybinds)
local Constants = require(Shared.Constants)
local Localization = require(Shared.Localization)

-- Effect names handled by SessionService.ApplyEffects or registered by a service.
local KNOWN_EFFECTS = {
	SetFlag = true, -- SessionService
	SetFlags = true, -- SessionService
	AddCounter = true, -- SessionService
	QuestEvent = true, -- QuestService
	RevealName = true, -- NPCService
	Hint = true, -- StoryService -> TutorialController
}
local HINT_IDS = {
	move = true, flashlight = true, interact = true, sprint = true, journal = true,
	crouch = true, perspective = true,
}
local QUEST_EVENTS = {
	DocumentRead = true, ZoneEntered = true, ItemFound = true, DialogueFinished = true, Story = true,
}
-- Sounds the code plays by name (keep in sync with AudioController.Play / "PlaySound" calls).
local SOUNDS_USED = {
	"UIClick", "UIOpen", "Notification", "ObjectiveUpdated", "FlashlightClick", "ItemPickup",
	"SignalHum", "RadioStatic", "PadlockBreak", "DialogueBlip", "ChapterCard",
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
		end
	end
end

return function(t)
	local expect = t.expect

	t.describe("Quests", function()
		t.it("the first quest exists", function()
			expect(Quests[GameConfig.FirstQuest] ~= nil).toBe(true)
		end)
		t.it("titles, objectives and recaps are localized", function()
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
		t.it("step ids are unique and every step can complete", function()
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
		t.it("required events reference things that exist", function()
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
	end)

	t.describe("Documents", function()
		t.it("have a known style and localized title and body", function()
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

	t.describe("Dialogues", function()
		t.it("belong to an NPC and start at an existing node", function()
			for _, dialogue in Dialogues do
				expect(NPCs[dialogue.NPC] ~= nil).toBe(true)
				expect(dialogue.Mode == "Party" or dialogue.Mode == "Personal").toBe(true)
				expect(dialogue.Nodes[dialogue.Start] ~= nil).toBe(true)
			end
		end)
		t.it("every node has a speaker, a localized line and exactly one way on", function()
			for _, dialogue in Dialogues do
				for _, node in dialogue.Nodes do
					expect(NPCs[node.Speaker] ~= nil).toBe(true)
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
		t.it("every node is reachable and every path ends", function()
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

	t.describe("Cutscenes", function()
		t.it("the menu loop, the intro and the chapter 1 ending exist", function()
			expect(Cutscenes.menu ~= nil and Cutscenes.menu.Loop == true).toBe(true)
			expect(Cutscenes.intro ~= nil).toBe(true)
			expect(Cutscenes.chapter1_end ~= nil).toBe(true)
		end)
		t.it("timelines stay inside the duration and texts are localized", function()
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
		t.it("have localized names and sane values", function()
			for _, npc in NPCs do
				expect(isKey(npc.NameKey)).toBe(true)
				if npc.UnknownNameKey ~= nil then
					expect(isKey(npc.UnknownNameKey)).toBe(true)
				end
				expect(npc.WalkSpeed).toBeGreaterThan(0)
				expect(npc.TalkDistance).toBeGreaterThan(0)
			end
		end)
	end)

	t.describe("Remotes", function()
		t.it("are well formed; client->server remotes are rate limited and validated", function()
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

	t.describe("Zones and audio", function()
		t.it("zone names are localized", function()
			for _, zone in Zones do
				expect(isKey(zone.DisplayName)).toBe(true)
				if zone.Subtitle ~= nil then
					expect(isKey(zone.Subtitle)).toBe(true)
				end
			end
		end)
		t.it("every zone ambience has an audio slot", function()
			for _, zone in Zones do
				if zone.Ambience then
					expect(AudioConfig.Ambience[zone.Ambience] ~= nil).toBe(true)
				end
			end
		end)
		t.it("every sound uses an existing SoundGroup name", function()
			local groups = { Music = true, SFX = true, Ambience = true, UI = true }
			for _, sound in AudioConfig.Sounds do
				expect(groups[sound.Group]).toBe(true)
			end
		end)
		t.it("every sound the code plays has a slot", function()
			for _, name in SOUNDS_USED do
				expect(AudioConfig.Sounds[name] ~= nil).toBe(true)
			end
		end)
	end)

	t.describe("Settings and input", function()
		t.it("defaults are valid for their type", function()
			for _, definition in SettingsConfig.Definitions do
				if definition.Type == "Slider" then
					expect(definition.Default >= definition.Min and definition.Default <= definition.Max).toBe(true)
				elseif definition.Type == "Toggle" then
					expect(type(definition.Default)).toBe("boolean")
				elseif definition.Type == "Choice" then
					expect(table.find(definition.Options, definition.Default) ~= nil).toBe(true)
				else
					error("unknown setting type " .. tostring(definition.Type))
				end
			end
		end)
		t.it("labels, option labels and categories are localized", function()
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
		t.it("every key binding has a localized label and at least one input", function()
			for _, binding in Keybinds do
				expect(isKey(binding.Label)).toBe(true)
				expect(#binding.Keyboard + #binding.Gamepad).toBeGreaterThan(0)
			end
		end)
	end)

	t.describe("World layout", function()
		t.it("has a spawn point for every party slot", function()
			expect(#WorldLayout.PlayerHouse.SpawnPoints >= GameConfig.MaxPartySize).toBe(true)
		end)
		t.it("movement states match the server's accepted values", function()
			local accepted = Remotes.RequestMovementState.Args[1]
			for _, state in Constants.MovementStates do
				expect(accepted(state)).toBe(true)
			end
		end)
	end)
end
