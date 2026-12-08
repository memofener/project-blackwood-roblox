--[[
	Revive interaction
	HealthService tags a downed player's character with InteractionType "Revive". A
	standing teammate holds the prompt (Config/Combat Downed.ReviveHoldSeconds) to revive.

	The hold itself runs on the client (ProximityPrompt). The server also records when a
	player starts holding (PromptButtonHoldBegan) and refuses a trigger that comes much
	sooner than the hold time allows. If the server never sees a hold start for a prompt,
	it lets the revive through and warns once, so a revive never silently fails; see
	docs/BUGS.md.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local CombatConfig = require(Shared.Config.Combat)

local HealthService = require(script.Parent.Parent.Services.HealthService)

local DownedConfig = CombatConfig.Downed

local Revive = {}

Revive.ActionText = "prompt.revive"
Revive.HoldDuration = DownedConfig.ReviveHoldSeconds

local holdStarts: { [ProximityPrompt]: { [Player]: number } } = {}
local warnedNoHold = false

function Revive.Setup(_character: Instance, prompt: ProximityPrompt)
	prompt.MaxActivationDistance = DownedConfig.ReviveDistance
	prompt.RequiresLineOfSight = false
	prompt.HoldDuration = DownedConfig.ReviveHoldSeconds
	local starts = {}
	holdStarts[prompt] = starts
	prompt.PromptButtonHoldBegan:Connect(function(player: Player)
		starts[player] = os.clock()
	end)
	prompt.Destroying:Connect(function()
		holdStarts[prompt] = nil
	end)
end

function Revive.Interact(player: Player, character: Instance, prompt: ProximityPrompt)
	local target = Players:GetPlayerFromCharacter(character)
	if not target or target == player or not HealthService.IsStanding(player) then
		return
	end
	local starts = holdStarts[prompt]
	local began = starts and starts[player]
	if began then
		starts[player] = nil
		if os.clock() - began < prompt.HoldDuration * 0.75 then
			return -- triggered without holding long enough
		end
	elseif not warnedNoHold then
		warnedNoHold = true
		warn("[Revive] the server saw no hold start for a revive prompt; the hold time is not verified")
	end
	HealthService.Revive(target, player)
end

return Revive
