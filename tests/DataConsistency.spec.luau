--[[
	Cross-checks the data tables that reference each other by id/name, so a typo in one
	file is caught in Studio before it becomes a silent runtime bug.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Documents = require(Shared.Data.Documents)
local Objectives = require(Shared.Data.Objectives)
local Zones = require(Shared.Data.Zones)
local WorldLayout = require(Shared.Data.WorldLayout)
local Remotes = require(Shared.Net.Remotes)
local GameConfig = require(Shared.Config.Game)
local AudioConfig = require(Shared.Config.Audio)
local SettingsConfig = require(Shared.Config.Settings)
local Keybinds = require(Shared.Config.Keybinds)
local Constants = require(Shared.Constants)

return function(t)
	local expect = t.expect

	t.describe("Objectives", function()
		t.it("the initial objective exists", function()
			expect(Objectives[GameConfig.InitialObjective] ~= nil).toBe(true)
		end)
		t.it("every AdvanceOn points at an existing objective and zone", function()
			for id, objective in Objectives do
				expect(type(objective.Title)).toBe("string")
				local rule = objective.AdvanceOn
				if rule then
					expect(Objectives[rule.Next] ~= nil).toBe(true)
					local found = false
					for _, zone in Zones do
						found = found or zone.Id == rule.ZoneEntered
					end
					expect(found).toBe(true)
				end
				expect(type(id)).toBe("string")
			end
		end)
	end)

	t.describe("Documents", function()
		t.it("have the fields the reader needs and a known style", function()
			local styles = { Note = true, Newspaper = true, Poster = true, Log = true }
			for _, document in Documents do
				expect(type(document.Title)).toBe("string")
				expect(type(document.Body)).toBe("string")
				expect(styles[document.Style]).toBe(true)
			end
		end)
		t.it("OnRead effects reference existing objectives", function()
			for _, document in Documents do
				local effects = document.OnRead
				if effects and effects.AdvanceObjective then
					expect(Objectives[effects.AdvanceObjective.From] ~= nil).toBe(true)
					expect(Objectives[effects.AdvanceObjective.To] ~= nil).toBe(true)
				end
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
		t.it("every key binding has a label and at least one input", function()
			for _, binding in Keybinds do
				expect(type(binding.Label)).toBe("string")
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
