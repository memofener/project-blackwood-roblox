--[[
	QuestService
	Runs the party's story quest (Data/Quests). One quest is active per session; all
	players share it. Progress only ever moves forward and only through server-side
	events (documents read, zones entered, items found, dialogue finished, chapter script):
	a client can never complete a step or a quest.

	Replicated (SessionState): QuestId, QuestStep, QuestProgress, QuestTotal.

	  QuestService.StartQuest("find_ethan")
	  QuestService.Notify("DocumentRead", "ethan_note", player)   -- from interactions etc.
	  QuestService.CompleteStep("find_ethan", "signal")            -- scripted steps

	Every event is also recorded in a session history, and a new step first checks that
	history: a clue found "too early" still counts when its step comes up.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Constants = require(Shared.Constants)
local GameConfig = require(Shared.Config.Game)
local Quests = require(Shared.Data.Quests)
local Signal = require(Shared.Modules.Signal)

local SessionService = require(script.Parent.SessionService)
local ZoneService = require(script.Parent.ZoneService)

local Attr = Constants.Attributes

local QuestService = {}

QuestService.StepStarted = Signal.new() -- (questId, stepId, stepIndex)
QuestService.StepCompleted = Signal.new() -- (questId, stepId, player?)
QuestService.QuestCompleted = Signal.new() -- (questId)

local activeQuest: string? = nil
local stepIndex = 0
local met: { [number]: boolean } = {} -- requirement index -> met (current step)
local history: { [string]: boolean } = {} -- "Event:Id" -> happened this session

local function eventKey(event: string, id: string): string
	return event .. ":" .. id
end

local function currentStep()
	local quest = activeQuest and Quests[activeQuest]
	return quest and quest.Steps[stepIndex]
end

local function publish()
	local step = currentStep()
	local total = if step and step.Requires then #step.Requires else 0
	local progress = 0
	for _ in met do
		progress += 1
	end
	SessionService.Set(Attr.QuestId, activeQuest)
	SessionService.Set(Attr.QuestStep, if activeQuest then stepIndex else nil)
	SessionService.Set(Attr.QuestProgress, progress)
	SessionService.Set(Attr.QuestTotal, total)
end

local advance: (player: Player?) -> ()

-- Marks requirements of the current step that the history already satisfies.
-- Returns true if the step is complete.
local function evaluate(): boolean
	local step = currentStep()
	if not step or step.Scripted or not step.Requires then
		return false
	end
	local complete = true
	for index, requirement in step.Requires do
		if history[eventKey(requirement.Event, requirement.Id)] then
			met[index] = true
		elseif not met[index] then
			complete = false
		end
	end
	return complete
end

local function enterStep(index: number)
	local quest = Quests[activeQuest :: string]
	stepIndex = index
	table.clear(met)
	local step = quest.Steps[index]
	if GameConfig.DebugLogging then
		print(("[QuestService] %s: step %d (%s)"):format(activeQuest :: string, index, step.Id))
	end
	local complete = evaluate()
	publish()
	QuestService.StepStarted:Fire(activeQuest, step.Id, index)
	if complete then
		-- defer so StepStarted listeners see the step before it completes
		task.defer(advance, nil)
	end
end

advance = function(player: Player?)
	local questId = activeQuest
	local quest = questId and Quests[questId]
	local step = currentStep()
	if not questId or not quest or not step then
		return
	end
	SessionService.ApplyEffects(step.OnComplete, player)
	QuestService.StepCompleted:Fire(questId, step.Id, player)
	if activeQuest ~= questId then
		return -- a StepCompleted listener already moved on
	end
	if stepIndex < #quest.Steps then
		enterStep(stepIndex + 1)
	else
		activeQuest = nil
		stepIndex = 0
		table.clear(met)
		publish()
		SessionService.ApplyEffects(quest.OnComplete, player)
		QuestService.QuestCompleted:Fire(questId)
	end
end

-- Not named Start: the server bootstrap calls every service's Start() without arguments.
function QuestService.StartQuest(questId: string)
	assert(Quests[questId], ("unknown quest '%s'"):format(tostring(questId)))
	activeQuest = questId
	enterStep(1)
end

function QuestService.GetCurrent(): (string?, string?)
	local step = currentStep()
	return activeQuest, if step then step.Id else nil
end

function QuestService.HasHappened(event: string, id: string): boolean
	return history[eventKey(event, id)] == true
end

-- Reports a gameplay event. Server code only.
function QuestService.Notify(event: string, id: string, player: Player?)
	local key = eventKey(event, id)
	if history[key] then
		return
	end
	history[key] = true
	local step = currentStep()
	if not step or step.Scripted or not step.Requires then
		return
	end
	local before = 0
	for _ in met do
		before += 1
	end
	local complete = evaluate()
	if complete then
		advance(player)
	else
		local after = 0
		for _ in met do
			after += 1
		end
		if after ~= before then
			publish()
		end
	end
end

-- Completes a scripted step. Ignored unless it is the current step.
function QuestService.CompleteStep(questId: string, stepId: string)
	local step = currentStep()
	if activeQuest == questId and step and step.Id == stepId then
		advance(nil)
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
end

return QuestService
