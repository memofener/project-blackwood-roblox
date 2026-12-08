--[[
	DataService
	Loads and saves every player's own data (Phase 7). The format and its rules (defaults,
	migrations, cleaning, the lock) are in Shared/Modules/SaveData; tuning in Config/Save.

	One DataStore key per player ("player_<UserId>"), written only with UpdateAsync:
	  - Session lock: the record carries { JobId, Time } of the server using it. Another
	    server waits (the player is switching servers) and takes the lock over only once
	    it is older than LockTimeout (that server crashed). A server that finds its lock
	    taken never writes again and sends the player back to the menu with a message.
	  - Versioning: old formats are migrated on load; data from a newer game version is
	    never touched.
	  - Retries with exponential backoff for every DataStore call.
	  - Autosave every AutosaveInterval, a final save (releasing the lock) when the player
	    leaves, and on server shutdown (BindToClose).
	  - A load failure never overwrites stored data with defaults: the player is kicked
	    with an explanation in their language and can simply rejoin.
	  - Studio uses an in-memory mock store unless Config/Save StudioStore = "DataStore".

	Other services:
	  DataService.Loaded:Connect(function(player, data, isNew) end)  apply loaded values
	  DataService.Get(player) -> data?          nil until loaded (and after leaving)
	  DataService.WaitForData(player, timeout?) -> data?
	  DataService.Update(player, function(data) ... end) -> changed?  (no-op if not loaded)
	  DataService.RegisterCollector(function(player, data) end)  runs before every save,
	      for values that change too often to push (flashlight charge). Collectors must
	      read from the Player (attributes), never from per-player tables that another
	      service clears in PlayerRemoving.
	  DataService.MarkReward(player, rewardId) -> grant?   idempotent rewards
	  DataService.ApplySnapshot(player, snapshot)          story checkpoints (StoryService)
	  DataService.ResetProgress(player)                    "New game"

	Replicated: Player.DataLoaded = true once loaded; SessionState.SaveStore = "Mock" |
	"DataStore" (the menu tells Studio testers that nothing is kept).
	Remotes: SaveSettings (validated per setting), RequestSaveData -> SaveDataSync.
]]

local DataStoreService = game:GetService("DataStoreService")
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Constants = require(Shared.Constants)
local Checkpoints = require(Shared.Data.Checkpoints)
local FlashlightConfig = require(Shared.Config.Flashlight)
local InventoryConfig = require(Shared.Config.Inventory)
local Items = require(Shared.Data.Items)
local Localization = require(Shared.Localization)
local Quests = require(Shared.Data.Quests)
local SaveConfig = require(Shared.Config.Save)
local SaveData = require(Shared.Modules.SaveData)
local SettingsConfig = require(Shared.Config.Settings)
local Signal = require(Shared.Modules.Signal)

local NetServer = require(script.Parent.Parent.Net.NetServer)
local SessionService = require(script.Parent.SessionService)

local Attr = Constants.Attributes

local DataService = {}

DataService.Loaded = Signal.new() -- (player, data, isNew)

type Profile = {
	Data: any,
	Key: string,
	Released: boolean, -- the player left (or the server is closing): no more autosaves
	Lost: boolean, -- another server took the lock over: never write again
	Saving: boolean,
	LastTick: number, -- os.clock() of the last play-time update
}

-- Store interface: UpdateAsync(key, transform) like DataStore:UpdateAsync.
type Store = { Kind: string, UpdateAsync: (self: any, key: string, transform: (any) -> any) -> any }

local CATALOG = {
	Items = Items,
	Slots = InventoryConfig.Slots,
	SettingDefinitions = SettingsConfig.Definitions,
	Checkpoints = Checkpoints,
	Quests = Quests,
	BatteryMax = FlashlightConfig.Battery.Max,
}

local profiles: { [Player]: Profile } = {}
local loading: { [Player]: boolean } = {}
local releasing: { [string]: number } = {} -- key -> final saves still running
local collectors: { (Player, any) -> () } = {}
local store: Store
local jobId = if game.JobId ~= "" then game.JobId else "studio-" .. HttpService:GenerateGUID(false)
local activeSaves = 0
local closing = false

local function translate(player: Player, key: string): string
	local strings = Localization.GetTable(Localization.FromLocale(player.LocaleId))
	local fallback = Localization.GetTable(Localization.Primary) or {}
	return (strings and strings[key]) or fallback[key] or key
end

local function kick(player: Player, key: string)
	if player.Parent == Players then
		player:Kick(translate(player, key))
	end
end

-- SaveData.LockStatus, plus: in Studio a lock of another Studio test session belongs to
-- a test that was stopped (only one runs at a time), so it does not block for LockTimeout.
local function lockStatus(lock: any): string
	local status = SaveData.LockStatus(lock, jobId, os.time(), SaveConfig.LockTimeout)
	if status == "Taken" and RunService:IsStudio() and string.sub(lock.JobId, 1, 7) == "studio-" then
		return "Stale"
	end
	return status
end

local function keyFor(player: Player): string
	return SaveConfig.KeyPrefix .. tostring(player.UserId)
end

--[[ Stores --------------------------------------------------------------------------------- ]]

-- In-memory stand-in for Studio: same interface, kept only while this server runs.
local function mockStore(): Store
	local records = {}
	return {
		Kind = "Mock",
		UpdateAsync = function(_self, key: string, transform)
			local result = transform(SaveData.Copy(records[key]))
			if result ~= nil then
				records[key] = SaveData.Copy(result)
			end
			return result
		end,
	}
end

local function dataStore(): Store
	local real = DataStoreService:GetDataStore(SaveConfig.StoreName)
	return {
		Kind = "DataStore",
		UpdateAsync = function(_self, key: string, transform)
			return (real:UpdateAsync(key, transform))
		end,
	}
end

-- Runs fn with retries and exponential backoff. Returns ok, result or last error.
local function withRetries(label: string, attempts: number, fn: () -> any): (boolean, any)
	local lastError = nil
	for attempt = 1, attempts do
		local ok, result = pcall(fn)
		if ok then
			return true, result
		end
		lastError = result
		warn(("[DataService] %s failed (attempt %d of %d): %s"):format(label, attempt, attempts, tostring(result)))
		if attempt < attempts then
			task.wait(SaveConfig.RetryBaseDelay * 2 ^ (attempt - 1))
		end
	end
	return false, lastError
end

--[[ Saving ----------------------------------------------------------------------------------- ]]

local function runCollectors(player: Player, data)
	for _, collector in collectors do
		local ok, err = pcall(collector, player, data)
		if not ok then
			warn("[DataService] a collector failed:", err)
		end
	end
end

-- Writes the profile. release = true gives up the lock (the player left / shutdown).
local function saveAsync(player: Player, profile: Profile, release: boolean, attempts: number?): boolean
	while profile.Saving do
		task.wait(0.1)
	end
	if profile.Lost then
		return false
	end
	profile.Saving = true
	activeSaves += 1
	if release then
		releasing[profile.Key] = (releasing[profile.Key] or 0) + 1
	end

	runCollectors(player, profile.Data)
	local now = os.clock()
	local stats = profile.Data.Stats
	stats.PlaySeconds += math.floor(now - profile.LastTick)
	profile.LastTick = now
	stats.LastPlayed = os.time()
	local payload = SaveData.Copy(profile.Data)

	local lost = false
	local ok = withRetries("save " .. profile.Key, attempts or SaveConfig.Retries, function()
		lost = false
		store:UpdateAsync(profile.Key, function(record)
			local lock = if type(record) == "table" then record.Lock else nil
			if lockStatus(lock) ~= "Ours" then
				lost = true
				return nil -- cancel: the data belongs to another server now
			end
			return {
				Data = payload,
				Lock = if release then nil else { JobId = jobId, Time = os.time() },
			}
		end)
	end)

	activeSaves -= 1
	profile.Saving = false
	if release then
		local left = (releasing[profile.Key] or 1) - 1
		releasing[profile.Key] = if left > 0 then left else nil
	end
	if lost then
		profile.Lost = true
		warn(("[DataService] %s: another server took the data over; this server stops saving it"):format(profile.Key))
		kick(player, "save.error.taken")
		return false
	end
	if not ok then
		warn(("[DataService] %s: could not save; the next save tries again"):format(profile.Key))
	end
	return ok
end

--[[ Loading ---------------------------------------------------------------------------------- ]]

local function sendSync(player: Player, data)
	NetServer.FireClient("SaveDataSync", player, { Settings = SaveData.Copy(data.Settings) })
end

-- Loads (and locks) the player's data, waiting while another server still holds it.
local function loadPlayerAsync(player: Player)
	local key = keyFor(player)
	-- rejoined this same server: let the previous session's final save finish first,
	-- otherwise this load would read data that is about to be overwritten
	while releasing[key] and player.Parent == Players do
		task.wait(0.2)
	end
	local result = nil
	local attemptsLeft = SaveConfig.LockRetries + 1
	while true do
		local outcome, reason, loaded, isNew = nil, nil, nil, false
		local ok, err = withRetries("load " .. key, SaveConfig.Retries, function()
			outcome, reason, loaded, isNew = nil, nil, nil, false
			store:UpdateAsync(key, function(record)
				if record ~= nil and type(record) ~= "table" then
					outcome, reason = "Failed", "corrupt"
					return nil
				end
				local status = lockStatus(record and record.Lock)
				if status == "Taken" then
					outcome = "Locked"
					return nil
				end
				local migrated, why = SaveData.Migrate(record and record.Data)
				if not migrated then
					outcome, reason = "Failed", why
					return nil
				end
				if status == "Stale" then
					warn(("[DataService] %s: taking over an abandoned lock"):format(key))
				end
				loaded = SaveData.Sanitize(migrated, CATALOG)
				isNew = record == nil or record.Data == nil
				outcome = "Loaded"
				return { Data = loaded, Lock = { JobId = jobId, Time = os.time() } }
			end)
		end)
		if ok and outcome == "Loaded" then
			result = { Data = loaded, IsNew = isNew }
			break
		end
		if player.Parent ~= Players then
			return
		end
		if not ok then
			warn(("[DataService] %s: could not load: %s"):format(key, tostring(err)))
			kick(player, "save.error.unavailable")
			return
		end
		if outcome == "Failed" then
			warn(("[DataService] %s: stored data not usable (%s); it is left untouched"):format(key, tostring(reason)))
			kick(player, if reason == "newer" then "save.error.newer" else "save.error.corrupt")
			return
		end
		attemptsLeft -= 1
		if attemptsLeft <= 0 then
			kick(player, "save.error.locked")
			return
		end
		task.wait(SaveConfig.LockRetryDelay)
	end

	local profile: Profile = {
		Data = result.Data,
		Key = key,
		Released = false,
		Lost = false,
		Saving = false,
		LastTick = os.clock(),
	}
	if player.Parent ~= Players or closing then
		-- left while loading: give the lock back right away
		profile.Released = true
		saveAsync(player, profile, true)
		return
	end

	local stats = profile.Data.Stats
	stats.Sessions += 1
	if stats.FirstPlayed == 0 then
		stats.FirstPlayed = os.time()
	end
	profiles[player] = profile
	DataService.Loaded:Fire(player, profile.Data, result.IsNew)
	player:SetAttribute(Attr.DataLoaded, true)
	sendSync(player, profile.Data)
end

-- Runs one load per player at a time; an unexpected error kicks instead of playing on
-- with data that would never be saved.
local function loadPlayer(player: Player)
	if loading[player] or profiles[player] then
		return -- PlayerAdded and the start-up loop can both see the same player
	end
	loading[player] = true
	local ok, err = pcall(function()
		loadPlayerAsync(player)
	end)
	loading[player] = nil
	if not ok then
		warn(("[DataService] loading %s failed: %s"):format(player.Name, tostring(err)))
		kick(player, "save.error.unavailable")
	end
end

--[[ Public API ------------------------------------------------------------------------------ ]]

function DataService.Get(player: Player): any
	local profile = profiles[player]
	return if profile and not profile.Lost then profile.Data else nil
end

function DataService.IsLoaded(player: Player): boolean
	return DataService.Get(player) ~= nil
end

-- Yields until the player's data is loaded (or the player left / timeout). Returns it.
function DataService.WaitForData(player: Player, timeout: number?): any
	local deadline = os.clock() + (timeout or 60)
	while player.Parent == Players and os.clock() < deadline do
		local data = DataService.Get(player)
		if data then
			return data
		end
		task.wait(0.1)
	end
	return DataService.Get(player)
end

-- Changes loaded data in place. Returns false (and does nothing) if it is not loaded.
function DataService.Update(player: Player, change: (any) -> ()): boolean
	local data = DataService.Get(player)
	if not data then
		return false
	end
	change(data)
	return true
end

function DataService.RegisterCollector(collector: (Player, any) -> ())
	table.insert(collectors, collector)
end

-- Records a reward for the player before it is granted. false: received already (or
-- no data), so it must not be granted again.
function DataService.MarkReward(player: Player, rewardId: string): boolean
	local data = DataService.Get(player)
	if not data then
		warn(("[DataService] reward %s for %s without loaded data"):format(rewardId, player.Name))
		return false
	end
	return SaveData.MarkReward(data, rewardId)
end

-- Stores the party's story state for the player unless they are further along.
function DataService.ApplySnapshot(player: Player, snapshot): boolean
	local data = DataService.Get(player)
	return data ~= nil and SaveData.ApplySnapshot(data, snapshot, Checkpoints)
end

-- "New game": story, items and rewards start over (settings stay). The services that
-- hold the items (InventoryService) reset their own state; this only changes the data.
function DataService.ResetProgress(player: Player): boolean
	local data = DataService.Get(player)
	if not data then
		return false
	end
	SaveData.ResetProgress(data)
	return true
end

-- Saves now (e.g. after reaching a checkpoint). Yields.
function DataService.SaveNow(player: Player): boolean
	local profile = profiles[player]
	if not profile or profile.Released or profile.Lost then
		return false
	end
	return saveAsync(player, profile, false)
end

function DataService.GetStoreKind(): string
	return store and store.Kind or "None"
end

--[[ Lifecycle -------------------------------------------------------------------------------- ]]

local function onSaveSettings(player: Player, settings)
	local data = DataService.Get(player)
	if data then
		data.Settings = SaveData.SanitizeSettings(settings, SettingsConfig.Definitions)
	end
end

function DataService.Init()
	local useReal = not RunService:IsStudio() or SaveConfig.StudioStore == "DataStore"
	if useReal then
		local ok, result = pcall(dataStore)
		if ok then
			store = result
		else
			-- no API access (e.g. an unpublished place): nothing can be loaded or saved,
			-- so players are told instead of playing with data that would be lost
			warn("[DataService] DataStore not available:", result)
			store = {
				Kind = "Unavailable",
				UpdateAsync = function()
					error("DataStore not available")
				end,
			}
		end
	else
		store = mockStore()
	end
	SessionService.Set(Attr.SaveStore, store.Kind)

	NetServer.On("SaveSettings", onSaveSettings)
	NetServer.On("RequestSaveData", function(player)
		local data = DataService.Get(player)
		if data then
			sendSync(player, data)
		end
	end)

	Players.PlayerAdded:Connect(function(player)
		task.spawn(loadPlayer, player)
	end)
	Players.PlayerRemoving:Connect(function(player)
		local profile = profiles[player]
		if not profile or profile.Released then
			return
		end
		profile.Released = true
		task.spawn(function()
			saveAsync(player, profile, true)
			if profiles[player] == profile then
				profiles[player] = nil
			end
		end)
	end)
	for _, player in Players:GetPlayers() do
		task.spawn(loadPlayer, player)
	end

	game:BindToClose(function()
		closing = true
		for player, profile in profiles do
			if not profile.Released then
				profile.Released = true
				task.spawn(saveAsync, player, profile, true, 3)
			end
		end
		-- Roblox gives BindToClose about 30 seconds in total
		local deadline = os.clock() + 25
		task.wait()
		while activeSaves > 0 and os.clock() < deadline do
			task.wait(0.2)
		end
	end)
end

function DataService.Start()
	while true do
		task.wait(SaveConfig.AutosaveInterval)
		for player, profile in profiles do
			if not profile.Released and not profile.Lost then
				task.spawn(saveAsync, player, profile, false)
			end
		end
	end
end

return DataService
