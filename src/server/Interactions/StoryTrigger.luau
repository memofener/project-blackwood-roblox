--[[
	StoryTrigger interaction (Phase 9a)
	An object the story switches on when it needs it, e.g. the couch in the party's house
	("go to sleep" at the end of Chapter 1). The prompt is only shown while the attribute
	TriggerActive is true (the chapter script sets it through StoryService.SetTrigger).

	Using it:
	  DialogueId set  starts that conversation (a party conversation: everyone in the game
	                  decides together, e.g. whether to sleep now)
	  otherwise       reports the quest event "Story" with TriggerId

	Attributes: TriggerId (string), TriggerActive (bool), DialogueId (optional),
	            ActionText, ObjectText (localization keys)
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Constants = require(Shared.Constants)

local DialogueService = require(script.Parent.Parent.Services.DialogueService)
local QuestService = require(script.Parent.Parent.Services.QuestService)

local Attr = Constants.Attributes

local StoryTrigger = {}

StoryTrigger.ActionText = "prompt.use"

function StoryTrigger.Setup(instance: Instance, prompt: ProximityPrompt)
	local function refresh()
		prompt.Enabled = instance:GetAttribute(Attr.TriggerActive) == true
	end
	instance:GetAttributeChangedSignal(Attr.TriggerActive):Connect(refresh)
	refresh()
end

function StoryTrigger.Interact(player: Player, instance: Instance)
	if instance:GetAttribute(Attr.TriggerActive) ~= true or player:GetAttribute(Attr.InGame) ~= true then
		return
	end
	local dialogueId = instance:GetAttribute(Attr.DialogueId)
	if type(dialogueId) == "string" then
		DialogueService.StartConversation(dialogueId, player)
		return
	end
	local triggerId = instance:GetAttribute(Attr.TriggerId)
	if type(triggerId) == "string" then
		QuestService.Notify("Story", triggerId, player)
	end
end

return StoryTrigger
