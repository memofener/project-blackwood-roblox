--[[
	SaveData
	The format of a player's saved data (Phase 7) and the pure rules around it: defaults,
	migrations between format versions, cleaning loaded or client-sent values, the session
	lock and the story checkpoint ranking. No Roblox services and no state of its own:
	DataService (server) stores the data, the unit tests check these rules.

	Saved per player (DataStore key "player_<UserId>"):
	  Version       format version (SaveData.Version); older data is migrated on load
	  Settings      { [settingKey] = value }   Config/Settings, checked per definition
	  Inventory     { [itemId] = count }       personal items only (never party items)
	  Equipped      weapon item id, or nil (bare hands)
	  Battery       flashlight charge 0..Max, or nil (new player: the configured start)
	  StarterGiven  the starter items were given (they are never given twice)
	  Rewards       { [rewardId] = true }      rewards this player already received
	  Story         the party's story state at the player's furthest checkpoint:
	                  Checkpoint  id in Data/Checkpoints, nil = never reached one
	                  Flags, Counters          SessionState flags and counters
	                  Sides { [questId] = step }, SidesDone { [questId] = true }
	                  Events { "Event:Id" }    QuestService history
	  Stats         Sessions, FirstPlayed, LastPlayed (os.time), PlaySeconds

	Stored record (what UpdateAsync sees): { Data = <the above>, Lock = { JobId, Time }? }

	  SaveData.Migrate(raw)                    -> data | nil, "corrupt" | "newer"
	  SaveData.Sanitize(data, catalog)         -> clean copy (catalog: see below)
	  SaveData.ApplySnapshot(data, snapshot, checkpoints) -> stored?
	  SaveData.LockStatus(lock, jobId, now, timeout) -> "Free" | "Ours" | "Stale" | "Taken"

	catalog = { Items, Slots, SettingDefinitions, Checkpoints, Quests, BatteryMax }
]]

local InventoryModel = require(script.Parent.InventoryModel)
local QuestLogic = require(script.Parent.QuestLogic)

local SaveData = {}

SaveData.Version = 1

local MAX_NAME = 96
local MAX_VALUE_LENGTH = 64
local MAX_FLAGS = 256
local MAX_COUNTERS = 64
local MAX_EVENTS = 400
local MAX_REWARDS = 500
local COUNTER_LIMIT = 1e6

local function isFinite(value: any): boolean
	return type(value) == "number" and value == value and value ~= math.huge and value ~= -math.huge
end

local function isInteger(value: any): boolean
	return isFinite(value) and value % 1 == 0
end

-- Identifiers in saved data: flag names, quest ids, reward ids, "Event:Id".
local function isName(value: any): boolean
	return type(value) == "string" and #value > 0 and #value <= MAX_NAME and value:match("^[%w_:%.%-]+$") ~= nil
end
SaveData.IsName = isName

-- Flag and counter names become attribute names again (Flag_<name>): letters, digits
-- and underscores only, short enough for the prefix.
local function isAttributeName(value: any): boolean
	return type(value) == "string" and #value > 0 and #value <= 80 and value:match("^[%w_]+$") ~= nil
end

-- Deep copy of plain data (tables, strings, numbers, booleans).
function SaveData.Copy(value: any): any
	if type(value) ~= "table" then
		return value
	end
	local copy = {}
	for key, item in value do
		copy[key] = SaveData.Copy(item)
	end
	return copy
end

function SaveData.DefaultStory()
	return {
		Checkpoint = nil,
		Flags = {},
		Counters = {},
		Sides = {},
		SidesDone = {},
		Events = {},
	}
end

function SaveData.Default()
	return {
		Version = SaveData.Version,
		Settings = {},
		Inventory = {},
		Equipped = nil,
		Battery = nil,
		StarterGiven = false,
		Rewards = {},
		Story = SaveData.DefaultStory(),
		Stats = { Sessions = 0, FirstPlayed = 0, LastPlayed = 0, PlaySeconds = 0 },
	}
end

--[[ Migrations ------------------------------------------------------------------------ ]]

-- MIGRATIONS[n] turns data of format version n into version n + 1. Version 0 is data
-- without a version field (never released; it shows the pattern for later formats).
local MIGRATIONS: { [number]: (any) -> any } = {
	[0] = function(data)
		return data
	end,
}

-- raw: what the DataStore returned (nil for a new player). Returns the data in the
-- current format (not yet sanitized), or nil and a reason:
--   "corrupt"  not a table or an impossible version: never overwrite it with defaults
--   "newer"    saved by a newer game version: this server must not touch it
function SaveData.Migrate(raw: any): (any?, string?)
	if raw == nil then
		return SaveData.Default(), nil
	end
	if type(raw) ~= "table" then
		return nil, "corrupt"
	end
	local data = SaveData.Copy(raw)
	local version = data.Version
	if version == nil then
		version = 0
	end
	if not isInteger(version) or version < 0 then
		return nil, "corrupt"
	end
	if version > SaveData.Version then
		return nil, "newer"
	end
	while version < SaveData.Version do
		local migrate = MIGRATIONS[version]
		if not migrate then
			return nil, "corrupt"
		end
		data = migrate(data)
		if type(data) ~= "table" then
			return nil, "corrupt"
		end
		version += 1
		data.Version = version
	end
	return data, nil
end

--[[ Settings ---------------------------------------------------------------------------- ]]

-- One setting value checked against its definition (Config/Settings). Returns the value
-- to use (sliders are clamped), or nil if it is not acceptable.
function SaveData.CheckSetting(definition, value: any): any
	if definition.Type == "Slider" then
		if not isFinite(value) then
			return nil
		end
		return math.clamp(value, definition.Min, definition.Max)
	elseif definition.Type == "Toggle" then
		return if type(value) == "boolean" then value else nil
	elseif definition.Type == "Choice" then
		return if value ~= nil and table.find(definition.Options, value) then value else nil
	end
	return nil
end

-- Keeps only known settings with acceptable values (also used for what a client sends).
function SaveData.SanitizeSettings(raw: any, definitions): { [string]: any }
	local result = {}
	if type(raw) ~= "table" then
		return result
	end
	for _, definition in definitions do
		local value = SaveData.CheckSetting(definition, raw[definition.Key])
		if value ~= nil then
			result[definition.Key] = value
		end
	end
	return result
end

--[[ Inventory ----------------------------------------------------------------------------- ]]

-- Known personal items with whole counts that fit the slots. Items that can never be
-- dropped (the flashlight) are placed first, so they are never the ones that do not fit.
function SaveData.SanitizeInventory(raw: any, items, slots: number): { [string]: number }
	local inventory = {}
	if type(raw) ~= "table" then
		return inventory
	end
	local ids = {}
	for itemId, count in raw do
		local definition = if type(itemId) == "string" then items[itemId] else nil
		if definition and not definition.Party and isFinite(count) and count >= 1 then
			table.insert(ids, itemId)
		end
	end
	table.sort(ids, function(a, b)
		local keepA = items[a].Droppable == false
		local keepB = items[b].Droppable == false
		if keepA ~= keepB then
			return keepA
		end
		return a < b
	end)
	for _, itemId in ids do
		InventoryModel.Add(items, inventory, slots, itemId, math.floor(raw[itemId]))
	end
	return inventory
end

-- The equipped weapon only if it is a weapon the player still carries.
function SaveData.SanitizeEquipped(value: any, items, inventory: { [string]: number }): string?
	if type(value) ~= "string" then
		return nil
	end
	local definition = items[value]
	if definition and definition.Weapon and (inventory[value] or 0) > 0 then
		return value
	end
	return nil
end

--[[ Story ------------------------------------------------------------------------------------ ]]

-- Position of a checkpoint in the story (1 = first); 0 for none or an unknown id.
function SaveData.CheckpointRank(checkpoints, id: any): number
	if type(id) ~= "string" then
		return 0
	end
	for index, checkpoint in checkpoints do
		if checkpoint.Id == id then
			return index
		end
	end
	return 0
end

function SaveData.GetCheckpoint(checkpoints, id: any)
	local rank = SaveData.CheckpointRank(checkpoints, id)
	return if rank > 0 then checkpoints[rank] else nil
end

local function isSideQuest(quests, questId: any): boolean
	return type(questId) == "string" and quests[questId] ~= nil and QuestLogic.Kind(quests[questId]) == "Side"
end

function SaveData.SanitizeStory(raw: any, checkpoints, quests)
	local story = SaveData.DefaultStory()
	-- without a checkpoint there is nothing to continue from: the rest is meaningless
	if type(raw) ~= "table" or SaveData.CheckpointRank(checkpoints, raw.Checkpoint) == 0 then
		return story
	end
	story.Checkpoint = raw.Checkpoint

	if type(raw.Flags) == "table" then
		local count = 0
		for name, value in raw.Flags do
			if count >= MAX_FLAGS then
				break
			end
			local valid = type(value) == "boolean"
				or isFinite(value)
				or (type(value) == "string" and #value <= MAX_VALUE_LENGTH)
			if isAttributeName(name) and valid then
				story.Flags[name] = value
				count += 1
			end
		end
	end

	if type(raw.Counters) == "table" then
		local count = 0
		for name, value in raw.Counters do
			if count >= MAX_COUNTERS then
				break
			end
			if isAttributeName(name) and isFinite(value) then
				story.Counters[name] = math.clamp(value, -COUNTER_LIMIT, COUNTER_LIMIT)
				count += 1
			end
		end
	end

	if type(raw.SidesDone) == "table" then
		for questId, done in raw.SidesDone do
			if done == true and isSideQuest(quests, questId) then
				story.SidesDone[questId] = true
			end
		end
	end
	if type(raw.Sides) == "table" then
		for questId, step in raw.Sides do
			if isSideQuest(quests, questId) and not story.SidesDone[questId] and isInteger(step)
				and step >= 1 and step <= #quests[questId].Steps
			then
				story.Sides[questId] = step
			end
		end
	end

	if type(raw.Events) == "table" then
		local seen = {}
		for _, key in raw.Events do
			if #story.Events >= MAX_EVENTS then
				break
			end
			if isName(key) and not seen[key] then
				seen[key] = true
				table.insert(story.Events, key)
			end
		end
	end
	return story
end

-- Stores the party's story state (snapshot) in one player's data, unless that player is
-- further along: members who are ahead keep their own progress for their own sessions.
-- Returns whether it was stored.
function SaveData.ApplySnapshot(data, snapshot, checkpoints): boolean
	local partyRank = SaveData.CheckpointRank(checkpoints, snapshot and snapshot.Checkpoint)
	if partyRank == 0 then
		return false
	end
	local ownRank = SaveData.CheckpointRank(checkpoints, data.Story and data.Story.Checkpoint)
	if partyRank < ownRank then
		return false
	end
	data.Story = SaveData.Copy(snapshot)
	return true
end

-- "New game": the story, the items and the rewards start over; settings and stats stay.
function SaveData.ResetProgress(data)
	data.Story = SaveData.DefaultStory()
	data.Inventory = {}
	data.Equipped = nil
	data.Battery = nil
	data.StarterGiven = false
	data.Rewards = {}
end

--[[ Rewards ---------------------------------------------------------------------------------- ]]

function SaveData.HasReward(data, rewardId: string): boolean
	return data.Rewards[rewardId] == true
end

-- Records a reward before it is granted. Returns false if it was received already (or the
-- id is not acceptable), so the caller must not grant it.
function SaveData.MarkReward(data, rewardId: string): boolean
	if not isName(rewardId) or data.Rewards[rewardId] == true then
		return false
	end
	data.Rewards[rewardId] = true
	return true
end

--[[ Whole record --------------------------------------------------------------------------- ]]

-- A clean copy of migrated data: every field present, every value checked against the
-- game's current content (removed items, settings or quests are dropped).
function SaveData.Sanitize(data: any, catalog)
	local raw = if type(data) == "table" then data else {}
	local clean = SaveData.Default()
	clean.Settings = SaveData.SanitizeSettings(raw.Settings, catalog.SettingDefinitions)
	clean.Inventory = SaveData.SanitizeInventory(raw.Inventory, catalog.Items, catalog.Slots)
	clean.Equipped = SaveData.SanitizeEquipped(raw.Equipped, catalog.Items, clean.Inventory)
	if isFinite(raw.Battery) then
		clean.Battery = math.clamp(raw.Battery, 0, catalog.BatteryMax)
	end
	clean.StarterGiven = raw.StarterGiven == true

	if type(raw.Rewards) == "table" then
		local count = 0
		for rewardId, received in raw.Rewards do
			if count >= MAX_REWARDS then
				break
			end
			if received == true and isName(rewardId) then
				clean.Rewards[rewardId] = true
				count += 1
			end
		end
	end

	clean.Story = SaveData.SanitizeStory(raw.Story, catalog.Checkpoints, catalog.Quests)

	local stats = if type(raw.Stats) == "table" then raw.Stats else {}
	for _, key in { "Sessions", "FirstPlayed", "LastPlayed", "PlaySeconds" } do
		local value = stats[key]
		clean.Stats[key] = if isFinite(value) and value >= 0 then math.floor(value) else 0
	end
	return clean
end

--[[ Session lock ------------------------------------------------------------------------------ ]]

-- lock: the Lock field of the stored record. now: os.time(). timeout: seconds after which
-- a lock that was not refreshed counts as abandoned (its server crashed).
--   "Free"   nobody holds it        "Ours"   this server (jobId) holds it
--   "Stale"  abandoned, may be taken over       "Taken"  another server is using the data
function SaveData.LockStatus(lock: any, jobId: string, now: number, timeout: number): string
	if type(lock) ~= "table" or type(lock.JobId) ~= "string" then
		return "Free"
	end
	if lock.JobId == jobId then
		return "Ours"
	end
	if not isFinite(lock.Time) or now - lock.Time > timeout then
		return "Stale"
	end
	return "Taken"
end

return SaveData
