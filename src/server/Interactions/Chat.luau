--[[
	Chat interaction
	Talking to a passer-by (Phase 8b; PedestrianService adds this to every pedestrian). The
	person stops, turns to the player and says a random line from Config/Pedestrians Barks;
	every client shows it as a speech bubble (PedestrianController). Not a dialogue: no
	choices, nothing pauses.

	Attributes (on the pedestrian model): InteractionType "Chat", ObjectText "npc.passerby"
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local PedestrianConfig = require(Shared.Config.Pedestrians)

local PedestrianService = require(script.Parent.Parent.Services.PedestrianService)

local Chat = {}

Chat.ActionText = "prompt.talk"

function Chat.Setup(_model: Instance, prompt: ProximityPrompt)
	prompt.RequiresLineOfSight = false
	prompt.MaxActivationDistance = PedestrianConfig.ChatDistance
end

function Chat.Interact(player: Player, model: Instance)
	PedestrianService.Chat(model, player)
end

return Chat
