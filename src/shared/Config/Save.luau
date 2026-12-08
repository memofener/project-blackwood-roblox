--[[
	Save system tuning (Phase 7, DataService). The data format is Shared/Modules/SaveData.
]]

return {
	-- DataStore name. Changing it starts everybody from scratch (the old data stays in
	-- the old store).
	StoreName = "BlackwoodPlayers",
	KeyPrefix = "player_",

	-- Inside Roblox Studio:
	--   "Mock"       an in-memory store; nothing survives stopping the test (default).
	--   "DataStore"  the real store of the published place. Needs Game Settings > Security >
	--                "Enable Studio Access to API Services" and a published place.
	StudioStore = "Mock",

	-- Seconds between automatic saves of every loaded player.
	AutosaveInterval = 120,

	-- A session lock that was not refreshed for this long belongs to a server that is
	-- gone (crashed); another server may take it over. Autosaves refresh it, so keep it
	-- well above AutosaveInterval.
	LockTimeout = 600,

	-- While another server still holds the lock (the player just switched servers), wait
	-- this long between attempts, this many times, before giving up.
	LockRetryDelay = 5,
	LockRetries = 5,

	-- DataStore errors: retries with exponential backoff (1 s, 2 s, 4 s, ...).
	Retries = 5,
	RetryBaseDelay = 1,

	-- Settings sent by the client: wait this long after the last change before saving.
	SettingsDebounce = 2,

	-- Story state while the party plays freely after a "Live" checkpoint (Data/Checkpoints):
	-- wait this long after the last change before writing it into the players' data.
	StoryDebounce = 3,
}
