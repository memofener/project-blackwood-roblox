--[[
	Talk interaction
	Talking to an NPC (NPCService adds this to every NPC model). The prompt is only enabled
	while the NPC has a DialogueId and shows the name the party currently knows the NPC by
	(e.g. "Fremder" until Arthur introduces himself).

	Attributes (on the NPC model): NPCId, NameKey, DialogueId
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Constants = require(Shared.Constants)
local NPCs = require(Shared.Data.NPCs)

local DialogueService = require(script.Parent.Parent.Services.DialogueService)

local Attr = Constants.Attributes

local Talk = {}

Talk.ActionText = "prompt.talk"

function Talk.Setup(model: Instance, prompt: ProximityPrompt)
	local definition = NPCs[model:GetAttribute(Attr.NPCId) or ""]
	prompt.RequiresLineOfSight = false
	if definition and definition.TalkDistance then
		prompt.MaxActivationDistance = definition.TalkDistance
	end
	local function refresh()
		prompt.ObjectText = model:GetAttribute(Attr.NameKey) or ""
		prompt.Enabled = model:GetAttribute(Attr.DialogueId) ~= nil
	end
	model:GetAttributeChangedSignal(Attr.NameKey):Connect(refresh)
	model:GetAttributeChangedSignal(Attr.DialogueId):Connect(refresh)
	refresh()
end

function Talk.Interact(player: Player, model: Instance)
	local dialogueId = model:GetAttribute(Attr.DialogueId)
	if type(dialogueId) ~= "string" or player:GetAttribute(Attr.InGame) ~= true then
		return
	end
	DialogueService.StartConversation(dialogueId, player)
end

return Talk
