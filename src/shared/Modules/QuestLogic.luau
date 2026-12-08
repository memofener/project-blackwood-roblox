--[[
	QuestLogic
	Pure quest rules shared by QuestService (server), the HUD / journal (client) and the
	unit tests. No Roblox services, no state of its own.

	  QuestLogic.Kind(quest)                         -> "Main" | "Side"
	  QuestLogic.EventKey("ItemFound", "crowbar")    -> "ItemFound:crowbar"
	  QuestLogic.Evaluate(step, history, met)        -> complete, metCount
	  QuestLogic.Triggered(quests, event, id, known) -> { questId } side quests to start
	  QuestLogic.ReadSides(quests, attributes, attr) -> active and finished side quests
]]

local QuestLogic = {}

function QuestLogic.Kind(quest): string
	return if quest and quest.Kind == "Side" then "Side" else "Main"
end

function QuestLogic.EventKey(event: string, id: string): string
	return event .. ":" .. id
end

-- Marks the step's requirements that `history` ("Event:Id" -> true) satisfies in `met`
-- (requirement index -> true; met entries are never removed). Returns whether every
-- requirement is met, and how many are. Scripted steps and steps without requirements
-- never complete here.
function QuestLogic.Evaluate(step, history: { [string]: boolean }, met: { [number]: boolean }): (boolean, number)
	if not step or step.Scripted or not step.Requires then
		return false, 0
	end
	local count = 0
	for index, requirement in step.Requires do
		if history[QuestLogic.EventKey(requirement.Event, requirement.Id)] then
			met[index] = true
		end
		if met[index] then
			count += 1
		end
	end
	return count >= #step.Requires, count
end

-- Side quests whose Trigger is this event and that are not running or finished yet
-- (known: questId -> true for those). Sorted by id so the order is stable.
function QuestLogic.Triggered(quests, event: string, id: string, known: { [string]: boolean }): { string }
	local list = {}
	for questId, quest in quests do
		local trigger = quest.Trigger
		if QuestLogic.Kind(quest) == "Side" and trigger and trigger.Event == event and trigger.Id == id
			and not known[questId] then
			table.insert(list, questId)
		end
	end
	table.sort(list)
	return list
end

export type SideView = {
	Id: string,
	Title: string,
	Step: number,
	Text: string?,
	Detail: string?,
	Progress: number,
	Total: number,
}

-- Reads the side quests from SessionState attributes (name -> value, e.g. from
-- GetAttributes()). attr = Constants.Attributes. Returns the running ones (with their
-- current step) and the finished ids, both sorted by id.
function QuestLogic.ReadSides(quests, attributes: { [string]: any }, attr): ({ SideView }, { string })
	local active, done = {}, {}
	for questId, quest in quests do
		if QuestLogic.Kind(quest) == "Side" then
			local stepIndex = attributes[attr.SideQuestPrefix .. questId]
			if attributes[attr.SideDonePrefix .. questId] == true then
				table.insert(done, questId)
			elseif type(stepIndex) == "number" and quest.Steps[stepIndex] then
				local step = quest.Steps[stepIndex]
				local progress = attributes[attr.SideProgressPrefix .. questId]
				local total = attributes[attr.SideTotalPrefix .. questId]
				table.insert(active, {
					Id = questId,
					Title = quest.Title,
					Step = stepIndex,
					Text = step.Text,
					Detail = step.Detail,
					Progress = if type(progress) == "number" then progress else 0,
					Total = if type(total) == "number" then total else 0,
				})
			end
		end
	end
	table.sort(active, function(a, b)
		return a.Id < b.Id
	end)
	table.sort(done)
	return active, done
end

return QuestLogic
