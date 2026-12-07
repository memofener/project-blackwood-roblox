--[[
	ClientState
	Reason-based blockers for the local player. Several systems can block the same thing at
	once (main menu, cutscene, dialogue, pause menu, document reader); each releases only
	its own reason, so closing one never re-enables what another still needs blocked.

	Kinds:
	  Gameplay   gameplay actions (sprint, crouch, flashlight, perspective)   InputController
	  Movement   walking / jumping (Roblox PlayerModule controls)             MovementController
	  Prompts    interaction prompts                                          InteractionController
	  Cursor     free mouse cursor                                            CameraController
	  Hud        hide the HUD                                                 UIController

	  ClientState.Set("Dialogue", { "Gameplay", "Movement", "Prompts", "Cursor" }, true)
	  ClientState.Set("Dialogue", nil, false)   -- releases every kind for that reason
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Signal = require(ReplicatedStorage:WaitForChild("Shared").Modules.Signal)

local ClientState = {}

ClientState.Changed = Signal.new() -- (kind, blocked)

local KINDS = { "Gameplay", "Movement", "Prompts", "Cursor", "Hud" }
local blocks: { [string]: { [string]: boolean } } = {}
for _, kind in KINDS do
	blocks[kind] = {}
end

function ClientState.IsBlocked(kind: string): boolean
	local reasons = blocks[kind]
	assert(reasons, ("[ClientState] unknown kind '%s'"):format(tostring(kind)))
	return next(reasons) ~= nil
end

-- The reasons currently blocking a kind, sorted (for diagnostics).
function ClientState.GetReasons(kind: string): { string }
	local reasons = blocks[kind]
	assert(reasons, ("[ClientState] unknown kind '%s'"):format(tostring(kind)))
	local list = {}
	for reason in reasons do
		table.insert(list, reason)
	end
	table.sort(list)
	return list
end

-- kinds: the kinds to block (ignored when releasing: a release clears every kind).
function ClientState.Set(reason: string, kinds: { string }?, active: boolean)
	local wanted = {}
	if active then
		for _, kind in kinds or {} do
			assert(blocks[kind], ("[ClientState] unknown kind '%s'"):format(tostring(kind)))
			wanted[kind] = true
		end
	end
	for _, kind in KINDS do
		local reasons = blocks[kind]
		local before = next(reasons) ~= nil
		reasons[reason] = if wanted[kind] then true else nil
		local after = next(reasons) ~= nil
		if before ~= after then
			ClientState.Changed:Fire(kind, after)
		end
	end
end

return ClientState
