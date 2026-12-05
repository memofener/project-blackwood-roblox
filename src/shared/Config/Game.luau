--[[
	Game configuration: global, non-system-specific values.
]]

return {
	Version = "0.1.0 (Milestone 1)",

	-- Co-op party size. The real cap is the place's Max Players setting
	-- (Studio: Game Settings > Places); keep both at 4.
	MaxPartySize = 4,

	-- Seconds between death and respawn. Phase 5 adds downed/revive before death.
	RespawnDelay = 6,

	-- First objective every new session starts with (see Data/Objectives).
	InitialObjective = "explore",

	-- Runs ServerStorage.Tests on server start, only inside Roblox Studio.
	RunTestsInStudio = true,

	-- Verbose server logging for development.
	DebugLogging = false,
}
