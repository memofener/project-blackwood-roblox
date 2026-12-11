--[[
	Game configuration: global, non-system-specific values.
]]

return {
	Version = "0.8.0 (Phase 9a)",

	-- Co-op party size. The real cap is the place's Max Players setting
	-- (Studio: Game Settings > Places); keep both at 4.
	MaxPartySize = 4,

	-- Seconds between death and respawn. With teammates around, a lethal hit first
	-- downs the player (Config/Combat Downed).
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
		-- Writes every step of the flashlight (key press, input blocking, server decision,
		-- light state) to the Output window, prefixed [Flashlight].
		TraceFlashlight = false,
		-- Northfield guards are present from the start instead of after Chapter 1 (the
		-- Blackwood Research guards always are, from the start of the game).
		EnemiesFromStart = false,
		-- Everyone spawns at the lookout clearing, next to the Northfield site.
		SpawnAtNorthfield = false,
		-- Writes every guard state change to the Output window, prefixed [Enemy].
		TraceEnemies = false,
		-- A weather state name from Config/Environment (e.g. "Storm") holds that weather
		-- for the whole session; false = the normal random cycle.
		ForceWeather = false,
		-- Everyone spawns in front of the Blackwood Research gate (Phase 8a test).
		SpawnAtResearch = false,
		-- Phase 9a: start the story at a checkpoint from Data/Checkpoints instead of the
		-- beginning (or the host's save), e.g. "chapter1_done" to test Chapter 2 without
		-- playing Chapter 1. The party gets the flags a party normally has there
		-- (the checkpoint's TestFlags). false = off.
		StartAtCheckpoint = false,
		-- Everyone spawns on the survey trail in front of the ridge site (Chapter 3 test).
		SpawnAtRidge = false,
	},
}
