--[[
	Remotes
	Single source of truth for every network message. NetServer creates the instances
	from this table at startup; NetClient looks them up by name.

	Direction:  "ToServer" (client -> server) or "ToClient" (server -> client)
	Kind:       "RemoteEvent" | "UnreliableRemoteEvent" | "RemoteFunction"
	Rate:       token bucket per player (ToServer only). Exceeding it drops the call.
	Args:       one Guard validator per argument (ToServer only). Any failure, or extra
	            arguments, drops the call before the handler runs.

	Security rule: clients send *intent* ("I want to sprint"), never *results*
	("I have 100 stamina"). The server decides the outcome.
]]

local Guard = require(script.Parent.Parent.Modules.Guard)
local Items = require(script.Parent.Parent.Data.Items)

-- Item ids a client may name: personal items only (party story items are never used,
-- dropped or equipped by a player), and weapons for equipping ("" = bare hands).
local personalItems = {}
local weapons = { "" }
for itemId, definition in Items do
	if not definition.Party then
		table.insert(personalItems, itemId)
	end
	if definition.Weapon then
		table.insert(weapons, itemId)
	end
end
table.sort(personalItems)
table.sort(weapons)

return {
	-- Movement -------------------------------------------------------------------------
	RequestMovementState = {
		Direction = "ToServer",
		Kind = "RemoteEvent",
		Rate = { Burst = 10, PerSecond = 8 },
		Args = { Guard.OneOf({ "Walk", "Sprint", "Crouch" }) },
	},
	ReportJump = {
		Direction = "ToServer",
		Kind = "RemoteEvent",
		Rate = { Burst = 3, PerSecond = 2 },
		Args = {},
	},

	-- Flashlight -----------------------------------------------------------------------
	ToggleFlashlight = {
		Direction = "ToServer",
		Kind = "RemoteEvent",
		Rate = { Burst = 4, PerSecond = 4 },
		Args = {},
	},
	ReportLook = {
		Direction = "ToServer",
		Kind = "UnreliableRemoteEvent",
		Rate = { Burst = 20, PerSecond = 15 },
		Args = { Guard.UnitVector(0.05) },
	},

	-- Combat (Phase 5) -------------------------------------------------------------------
	-- The aim is the camera's look direction; the server clamps it to the character's
	-- facing and runs the hit check itself (CombatService).
	CombatAttack = {
		Direction = "ToServer",
		Kind = "RemoteEvent",
		Rate = { Burst = 4, PerSecond = 4 },
		Args = { Guard.OneOf({ "Light", "Heavy" }), Guard.UnitVector(0.05) },
	},
	CombatBlock = {
		Direction = "ToServer",
		Kind = "RemoteEvent",
		Rate = { Burst = 6, PerSecond = 4 },
		Args = { Guard.Boolean() },
	},
	-- The client dashes right away (it simulates its own character); the server checks
	-- stamina and cooldown and grants the invulnerability window.
	CombatDodge = {
		Direction = "ToServer",
		Kind = "RemoteEvent",
		Rate = { Burst = 3, PerSecond = 2 },
		Args = { Guard.UnitVector(0.05) },
	},
	-- Feedback for one player: { Kind = "Hit" | "Blocked" | "BlockBroken" | "Dodged" | "Hurt", Amount }
	CombatEvent = {
		Direction = "ToClient",
		Kind = "RemoteEvent",
	},

	-- Inventory (Phase 6) ---------------------------------------------------------------
	-- The server checks that the player carries the item and may use it right now.
	InventoryUse = {
		Direction = "ToServer",
		Kind = "RemoteEvent",
		Rate = { Burst = 4, PerSecond = 2 },
		Args = { Guard.OneOf(personalItems) },
	},
	InventoryDrop = {
		Direction = "ToServer",
		Kind = "RemoteEvent",
		Rate = { Burst = 4, PerSecond = 2 },
		Args = { Guard.OneOf(personalItems), Guard.Integer(1, 99) },
	},
	InventoryEquip = {
		Direction = "ToServer",
		Kind = "RemoteEvent",
		Rate = { Burst = 4, PerSecond = 2 },
		Args = { Guard.OneOf(weapons) },
	},
	-- Uses the best medical item for the missing health (quick key).
	QuickUseMedical = {
		Direction = "ToServer",
		Kind = "RemoteEvent",
		Rate = { Burst = 3, PerSecond = 2 },
		Args = {},
	},

	-- Vehicles (Phase 8a) ----------------------------------------------------------------
	-- Entering is a prompt (Interaction "Vehicle"), leaving is the jump key (Roblox default).
	VehicleHorn = {
		Direction = "ToServer",
		Kind = "RemoteEvent",
		Rate = { Burst = 3, PerSecond = 1 },
		Args = {},
	},

	-- Lobby and session flow --------------------------------------------------------
	LobbySetReady = {
		Direction = "ToServer",
		Kind = "RemoteEvent",
		Rate = { Burst = 4, PerSecond = 2 },
		Args = { Guard.Boolean() },
	},
	-- Host only. "Continue": from the host's saved checkpoint (if any); "New": the story
	-- starts over (the host's progress, items and rewards are reset, Phase 7).
	LobbyStart = {
		Direction = "ToServer",
		Kind = "RemoteEvent",
		Rate = { Burst = 2, PerSecond = 1 },
		Args = { Guard.OneOf({ "Continue", "New" }) },
	},
	RequestJoinGame = {
		Direction = "ToServer",
		Kind = "RemoteEvent",
		Rate = { Burst = 2, PerSecond = 1 },
		Args = {},
	},
	CutsceneSkipVote = {
		Direction = "ToServer",
		Kind = "RemoteEvent",
		Rate = { Burst = 3, PerSecond = 2 },
		Args = {},
	},

	-- Save system (Phase 7) -------------------------------------------------------------
	-- The client's settings, { [settingKey] = value }; the server keeps only known keys
	-- with valid values (SaveData.SanitizeSettings).
	SaveSettings = {
		Direction = "ToServer",
		Kind = "RemoteEvent",
		Rate = { Burst = 3, PerSecond = 0.5 },
		Args = { Guard.Table(32) },
	},
	-- Asks for SaveDataSync again (the client may have missed the first one).
	RequestSaveData = {
		Direction = "ToServer",
		Kind = "RemoteEvent",
		Rate = { Burst = 2, PerSecond = 0.2 },
		Args = {},
	},
	-- The player's saved values the client applies: { Settings = { ... } }
	SaveDataSync = {
		Direction = "ToClient",
		Kind = "RemoteEvent",
	},

	-- Dialogue -------------------------------------------------------------------------
	-- The token identifies the conversation, so a late or repeated click can never
	-- affect a different conversation.
	DialogueContinue = {
		Direction = "ToServer",
		Kind = "RemoteEvent",
		Rate = { Burst = 6, PerSecond = 4 },
		Args = { Guard.Integer(1, 2 ^ 30) },
	},
	DialogueChoose = {
		Direction = "ToServer",
		Kind = "RemoteEvent",
		Rate = { Burst = 6, PerSecond = 4 },
		Args = { Guard.Integer(1, 2 ^ 30), Guard.Integer(1, 8) },
	},
	DialogueUpdate = {
		Direction = "ToClient",
		Kind = "RemoteEvent",
	},

	-- UI / feedback --------------------------------------------------------------------
	-- Payloads carry localization keys, never finished text (Shared/Localization).
	Notify = {
		Direction = "ToClient",
		Kind = "RemoteEvent",
	},
	ShowCaption = {
		Direction = "ToClient",
		Kind = "RemoteEvent",
	},
	StoryEvent = {
		Direction = "ToClient",
		Kind = "RemoteEvent",
	},
	OpenDocument = {
		Direction = "ToClient",
		Kind = "RemoteEvent",
	},
	PlaySound = {
		Direction = "ToClient",
		Kind = "RemoteEvent",
	},
}
