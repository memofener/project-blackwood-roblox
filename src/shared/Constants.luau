--[[
	Constants
	Names shared between server and client: CollectionService tags, attribute names and
	well-known instance names. Using these constants instead of string literals keeps both
	sides in sync and makes renames safe.
]]

local Constants = {}

Constants.Tags = {
	Interactable = "Interactable", -- server creates a ProximityPrompt for these
	NightLight = "NightLight", -- Light objects the client enables only at night
	NightLamp = "NightLamp", -- BaseParts that glow (Neon) at night
	FlickerLight = "FlickerLight", -- Light objects that flicker (client-side visual)
	BlinkLight = "BlinkLight", -- Light/part pairs that blink (traffic signal)
	SwitchLight = "SwitchLight", -- Lights controlled by a LightSwitch interactable
}

Constants.Attributes = {
	-- Player (replicated to every client so party UI works even when characters stream out)
	Stamina = "Stamina",
	MaxStamina = "MaxStamina",
	Exhausted = "Exhausted",
	MovementState = "MovementState",
	FlashlightBattery = "FlashlightBattery",
	Health = "Health",
	MaxHealth = "MaxHealth",
	Alive = "Alive",
	Zone = "Zone",

	-- Character
	FlashlightOn = "FlashlightOn",
	LookVector = "LookVector",

	-- Workspace (world / environment state)
	WorldReady = "WorldReady",
	ClockTime = "ClockTime",
	ClockStamp = "ClockStamp",
	ClockScale = "ClockScale",
	Weather = "Weather",

	-- Interactables
	InteractionType = "InteractionType",
	ActionText = "ActionText",
	ObjectText = "ObjectText",
	HoldDuration = "HoldDuration",
	Locked = "Locked",
	LockedMessage = "LockedMessage",
	Open = "Open",
	DocumentId = "DocumentId",
	PickupId = "PickupId",
	PickupAmount = "PickupAmount",
	LightGroup = "LightGroup",
	LightOn = "LightOn",
	BaseBrightness = "BaseBrightness",
	BlinkPeriod = "BlinkPeriod", -- optional per-instance override for BlinkLight
	Baked = "Baked",

	-- Client-local (set and read only on the client, never replicated)
	ClientLoaded = "ClientLoaded", -- LocalPlayer: the loading screen has finished

	-- Session state (on ReplicatedStorage.SessionState)
	HostUserId = "HostUserId",
	ObjectiveId = "ObjectiveId",
	FlagPrefix = "Flag_",
}

Constants.MovementStates = {
	Walk = "Walk",
	Sprint = "Sprint",
	Crouch = "Crouch",
}

Constants.Names = {
	Remotes = "Remotes",
	SessionState = "SessionState",
	World = "World",
	FlashlightAttachment = "FlashlightAttachment",
	FlashlightLight = "Flashlight",
}

return Constants
