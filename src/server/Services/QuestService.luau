--[[
	QuestService
	Runs the party's quests (Data/Quests). All players share every quest. Progress only
	ever moves forward and only through server-side events (documents read, zones entered,
	items found, doors opened, dialogue finished, chapter script): a client can never
	complete a step or a quest.

	Tracks (Phase 6):
	  Main  exactly one story quest at a time (Kind "Main", the default).
	        Replicated (SessionState): QuestId, QuestStep, QuestProgress, QuestTotal.
	  Side  any number of side quests next to it, each once per session. They start through
	        their Trigger event, the "StartQuest" effect or StartQuest().
	        Replicated: Side_<id> = step, SideProgress_<id>, SideTotal_<id>, SideDone_<id>.
	        Finishing one applies its OnComplete effects and gives every player in the game
	        its Rewards (effect RewardItems, InventoryService).

	  QuestService.StartQuest("find_ethan")
	  QuestService.Notify("DocumentRead", "ethan_note", player)   -- from interactions etc.
	  QuestService.CompleteStep("find_ethan", "signal")            -- scripted steps

	Every event is also recorded in a session history, and a new step first checks that
	history: a clue found "too early" still counts when its step comes up.
	QuestService.Forget(event, id) (Phase 9a) removes one entry from that history, for a
	chapter that must see an event happen again (Chapter 3: entering a place the party
	may already have visited in free roam).

	Saving (Phase 7): StoryService saves ExportState() (running and finished side quests,
	the history) with each checkpoint and puts it back with RestoreState() when a party
	continues. Side quest rewards carry the id "quest:<questId>", so every player receives
	them only once (InventoryService, DataService.MarkReward).

	Effects registered here: QuestEvent = "<id>" (a "Story" event), StartQuest = "<questId>".
	Conditions: QuestActive / QuestDone / QuestNotStarted = "<questId>".
	The pure rules live in Shared/Modules/QuestLogic (unit tested).
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Constants = require(Shared.Constants)
local GameConfig = require(Shared.Config.Game)
local Quests = require(Shared.Data.Quests)
local QuestLogic = require(Shared.Modules.QuestLogic)
local Signal = require(Shared.Modules.Signal)

local NetServer = require(script.Parent.Parent.Net.NetServer)
local SessionService = require(script.Parent.SessionService)
local ZoneService = require(script.Parent.ZoneService)

local Attr = Constants.Attributes

local QuestService = {}

QuestService.StepStarted = Signal.new() -- (questId, stepId, stepIndex)
QuestService.StepCompleted = Signal.new() -- (questId, stepId, player?)
QuestService.QuestCompleted = Signal.new() -- (questId)

type Track = {
	QuestId: string,
	Step: number,
	Met: { [number]: boolean }, -- requirement index -> met (current step)
}

local main: Track? = nil
local sides: { [string]: Track } = {}
local completed: { [string]: boolean } = {} -- quests finished this session
local history: { [string]: boolean } = {} -- "Event:Id" -> happened this session

local function isSide(questId: string): boolean
	return QuestLogic.Kind(Quests[questId]) == "Side"
end

local function isCurrent(track: Track): boolean
	return main == track or sides[track.QuestId] == track
end

local function stepOf(track: Track)
	local quest = Quests[track.QuestId]
	return quest and quest.Steps[track.Step]
end

local function metCount(track: Track): number
	local count = 0
	for _ in track.Met do
		count += 1
	end
	return count
end

local function notifyParty(key: string, args: { [string]: any }?)
	for _, player in Players:GetPlayers() do
		if player:GetAttribute(Attr.InGame) == true then
			NetServer.FireClient("Notify", player, { Key = key, Args = args, Kind = "Story" })
		end
	end
end

local function publish(track: Track)
	local step = stepOf(track)
	local total = if step and step.Requires and not step.Scripted then #step.Requires else 0
	local progress = metCount(track)
	if isSide(track.QuestId) then
		local id = track.QuestId
		SessionService.Set(Attr.SideQuestPrefix .. id, track.Step)
		SessionService.Set(Attr.SideProgressPrefix .. id, progress)
		SessionService.Set(Attr.SideTotalPrefix .. id, total)
	else
		SessionService.Set(Attr.QuestId, track.QuestId)
		SessionService.Set(Attr.QuestStep, track.Step)
		SessionService.Set(Attr.QuestProgress, progress)
		SessionService.Set(Attr.QuestTotal, total)
	end
end

local function publishMainCleared()
	SessionService.Set(Attr.QuestId, nil)
	SessionService.Set(Attr.QuestStep, nil)
	SessionService.Set(Attr.QuestProgress, 0)
	SessionService.Set(Attr.QuestTotal, 0)
end

local function publishSideDone(questId: string)
	SessionService.Set(Attr.SideQuestPrefix .. questId, nil)
	SessionService.Set(Attr.SideProgressPrefix .. questId, nil)
	SessionService.Set(Attr.SideTotalPrefix .. questId, nil)
	SessionService.Set(Attr.SideDonePrefix .. questId, true)
end

local advance: (track: Track, player: Player?) -> ()

local function enterStep(track: Track, index: number)
	track.Step = index
	table.clear(track.Met)
	local step = stepOf(track)
	if GameConfig.DebugLogging then
		print(("[QuestService] %s: step %d (%s)"):format(track.QuestId, index, step.Id))
	end
	local complete = QuestLogic.Evaluate(step, history, track.Met)
	publish(track)
	QuestService.StepStarted:Fire(track.QuestId, step.Id, index)
	if complete then
		-- deferred so StepStarted listeners see the step before it completes; skipped if
		-- something else has moved the track on in the meantime
		task.defer(function()
			if isCurrent(track) and track.Step == index then
				advance(track, nil)
			end
		end)
	end
end

local function finish(track: Track, player: Player?)
	local questId = track.QuestId
	local quest = Quests[questId]
	completed[questId] = true
	if isSide(questId) then
		sides[questId] = nil
		publishSideDone(questId)
		notifyParty("notify.side_done", { quest = quest.Title })
		SessionService.ApplyEffects(quest.OnComplete, player)
		if quest.Rewards then
			SessionService.ApplyEffects({ RewardItems = { Id = "quest:" .. questId, Items = quest.Rewards } }, player)
		end
	else
		main = nil
		publishMainCleared()
		SessionService.ApplyEffects(quest.OnComplete, player)
	end
	QuestService.QuestCompleted:Fire(questId)
end

advance = function(track: Track, player: Player?)
	local step = stepOf(track)
	if not isCurrent(track) or not step then
		return
	end
	local index = track.Step
	SessionService.ApplyEffects(step.OnComplete, player)
	QuestService.StepCompleted:Fire(track.QuestId, step.Id, player)
	if not isCurrent(track) or track.Step ~= index then
		return -- a StepCompleted listener already moved on
	end
	if index < #Quests[track.QuestId].Steps then
		enterStep(track, index + 1)
	else
		finish(track, player)
	end
end

-- Evaluates a running track against the history; advances or publishes progress.
local function progress(track: Track, player: Player?)
	if not isCurrent(track) then
		return
	end
	local step = stepOf(track)
	if not step or step.Scripted or not step.Requires then
		return
	end
	local before = metCount(track)
	local complete, after = QuestLogic.Evaluate(step, history, track.Met)
	if complete then
		advance(track, player)
	elseif after ~= before then
		publish(track)
	end
end

-- Starts a quest. A main quest replaces the running main quest; a side quest starts only
-- once per session (returns false if it is running or finished already).
-- fromStepId (main quests only): start at that step instead of the first, e.g. when a
-- saved game continues in the middle of a chapter (Phase 9a).
-- Not named Start: the server bootstrap calls every service's Start() without arguments.
function QuestService.StartQuest(questId: string, fromStepId: string?): boolean
	local quest = Quests[questId]
	assert(quest, ("unknown quest '%s'"):format(tostring(questId)))
	local first = 1
	if fromStepId then
		assert(not isSide(questId), "only main quests can start at a later step")
		first = 0
		for index, step in quest.Steps do
			if step.Id == fromStepId then
				first = index
				break
			end
		end
		assert(first > 0, ("quest '%s' has no step '%s'"):format(questId, fromStepId))
	end
	local track: Track = { QuestId = questId, Step = 0, Met = {} }
	if isSide(questId) then
		if sides[questId] or completed[questId] then
			return false
		end
		sides[questId] = track
		notifyParty("notify.side_started", { quest = quest.Title })
	else
		main = track
	end
	enterStep(track, first)
	return true
end

-- The main quest and its current step id.
function QuestService.GetCurrent(): (string?, string?)
	local track = main
	if not track then
		return nil, nil
	end
	local step = stepOf(track)
	return track.QuestId, if step then step.Id else nil
end

function QuestService.IsActive(questId: string): boolean
	return (main ~= nil and main.QuestId == questId) or sides[questId] ~= nil
end

function QuestService.IsDone(questId: string): boolean
	return completed[questId] == true
end

function QuestService.HasHappened(event: string, id: string): boolean
	return history[QuestLogic.EventKey(event, id)] == true
end

-- Forgets that an event happened, so a step that needs it waits for it to happen again
-- (Phase 9a: Chapter 3 wants the party to reach the hidden camp in Chapter 3, not count a
-- visit from Chapter 1's free roam).
function QuestService.Forget(event: string, id: string)
	history[QuestLogic.EventKey(event, id)] = nil
end

-- Reports a gameplay event. Server code only.
function QuestService.Notify(event: string, id: string, player: Player?)
	local key = QuestLogic.EventKey(event, id)
	if history[key] then
		return
	end
	history[key] = true

	-- tracks running before this event (side quests it starts evaluate on their own)
	local running: { Track } = {}
	if main then
		table.insert(running, main)
	end
	for _, track in sides do
		table.insert(running, track)
	end

	local known = table.clone(completed)
	for questId in sides do
		known[questId] = true
	end
	for _, questId in QuestLogic.Triggered(Quests, event, id, known) do
		QuestService.StartQuest(questId)
	end

	for _, track in running do
		progress(track, player)
	end
end

-- Completes a scripted step. Ignored unless it is the quest's current step.
function QuestService.CompleteStep(questId: string, stepId: string)
	local track = if main and main.QuestId == questId then main else sides[questId]
	local step = track and stepOf(track)
	if track and step and step.Id == stepId then
		advance(track, nil)
	end
end

-- The quest state worth saving: running side quests with their step, finished side
-- quests and the event history (sorted, so saves are stable).
function QuestService.ExportState()
	local running = {}
	for questId, track in sides do
		running[questId] = track.Step
	end
	local done = {}
	for questId in completed do
		if isSide(questId) then
			done[questId] = true
		end
	end
	local events = {}
	for key in history do
		table.insert(events, key)
	end
	table.sort(events)
	return { Sides = running, SidesDone = done, Events = events }
end

-- Marks a quest as finished without running it (continuing a saved game): no effects,
-- no rewards, no notifications.
function QuestService.MarkCompleted(questId: string)
	if not Quests[questId] or completed[questId] then
		return
	end
	completed[questId] = true
	if isSide(questId) then
		sides[questId] = nil
		publishSideDone(questId)
	elseif main and main.QuestId == questId then
		main = nil
		publishMainCleared()
	end
end

-- Puts saved quest state back (StoryService, continuing a game; SaveData already checked
-- it). Finished side quests stay finished; running ones continue at their saved step.
function QuestService.RestoreState(state)
	for _, key in state.Events do
		history[key] = true
	end
	for questId in state.SidesDone do
		QuestService.MarkCompleted(questId)
	end
	for questId, step in state.Sides do
		local quest = Quests[questId]
		if quest and isSide(questId) and not completed[questId] and not sides[questId]
			and step >= 1 and step <= #quest.Steps
		then
			local track: Track = { QuestId = questId, Step = 0, Met = {} }
			sides[questId] = track
			enterStep(track, step)
		end
	end
end

function QuestService.Init()
	ZoneService.PlayerZoneChanged:Connect(function(player, zoneId)
		if zoneId and player:GetAttribute(Attr.InGame) == true then
			QuestService.Notify("ZoneEntered", zoneId, player)
		end
	end)
	SessionService.RegisterEffect("QuestEvent", function(id)
		QuestService.Notify("Story", id, nil)
	end)
	SessionService.RegisterEffect("StartQuest", function(questId)
		if Quests[questId] then
			QuestService.StartQuest(questId)
		else
			warn(("[QuestService] StartQuest: unknown quest '%s'"):format(tostring(questId)))
		end
	end)
	SessionService.RegisterCondition("QuestActive", function(questId)
		return QuestService.IsActive(questId)
	end)
	SessionService.RegisterCondition("QuestDone", function(questId)
		return QuestService.IsDone(questId)
	end)
	SessionService.RegisterCondition("QuestNotStarted", function(questId)
		return not QuestService.IsActive(questId) and not QuestService.IsDone(questId)
	end)
end

return QuestService
