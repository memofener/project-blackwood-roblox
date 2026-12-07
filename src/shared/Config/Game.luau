--[[
	Game configuration: global, non-system-specific values.
]]

return {
	Version = "0.2.0 (Phase 4)",

	-- Co-op party size. The real cap is the place's Max Players setting
	-- (Studio: Game Settings > Places); keep both at 4.
	MaxPartySize = 4,

	-- Seconds between death and respawn. Phase 5 adds downed/revive before death.
	RespawnDelay = 6,

	-- Lobby: when every player is ready, the game starts after this many seconds.
	ReadyCountdown = 5,

	-- Story quest each new session starts with after the intro (Data/Quests).
	FirstQuest = "find_ethan",

	-- Runs ServerStorage.Tests on server start, only inside Roblox Studio.
	RunTestsInStudio = true,

	-- Verbose server logging for development.
	DebugLogging = false,

	-- Shortcuts for testing. Only honoured inside Roblox Studio; live servers ignore them.
	Debug = {
		SkipLobby = false, -- start the game as soon as the first player has loaded
		SkipIntro = false, -- no opening cinematic
		ForceDaylight = false, -- clock fixed at 13:00: shows the world without night and fog
		-- Temporary (docs/BUGS.md B-016): writes every step of the flashlight (key press,
		-- server decision, light state) to the Output window. Switch off once it works.
		TraceFlashlight = true,
	},
}
