--[[
	SessionService
	Shared (party-wide) state for the current server session. In Blackwood one server is
	one co-op party of up to four players.

	State lives as attributes on ReplicatedStorage.SessionState, which replicates to every
	client automatically, including players who join mid-session (late-join safe):
	  HostUserId    the party host (earliest remaining player)
	  ObjectiveId   the current shared objective (Data/Objectives)
	  Flag_<name>   story flags shared by the party

	Individual progression (inventory, personal unlocks) is NOT stored here; it belongs to
	per-player data (DataService, Phase 7). Persisting party story progress across
	sessions is designed in docs/MULTIPLAYER.md.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Constants = require(Shared.Constants)
local GameConfig = require(Shared.Config.Game)
local Objectives = require(Shared.Data.Objectives)
local Signal = require(Shared.Modules.Signal)

local ZoneService = require(script.Parent.ZoneService)

local Attr = Constants.Attributes

local SessionService = {}

SessionService.ObjectiveChanged = Signal.new() -- (newId, oldId)
SessionService.FlagChanged = Signal.new() -- (name, value)
SessionService.HostChanged = Signal.new() -- (newHost, oldHost)

local stateFolder: Folder
local objectiveId: string? = nil
local joinOrder: { Player } = {}
local host: Player? = nil

local function updateHost()
	local newHost = joinOrder[1]
	if newHost ~= host then
		local old = host
		host = newHost
		stateFolder:SetAttribute(Attr.HostUserId, if newHost then newHost.UserId else nil)
		SessionService.HostChanged:Fire(newHost, old)
	end
end

function SessionService.GetHost(): Player?
	return host
end

function SessionService.IsHost(player: Player): boolean
	return host == player
end

function SessionService.GetFlag(name: string): any
	return stateFolder:GetAttribute(Attr.FlagPrefix .. name)
end

function SessionService.SetFlag(name: string, value: any)
	if value == nil then
		value = true
	end
	if SessionService.GetFlag(name) == value then
		return
	end
	stateFolder:SetAttribute(Attr.FlagPrefix .. name, value)
	SessionService.FlagChanged:Fire(name, value)
end

function SessionService.GetObjective(): string?
	return objectiveId
end

function SessionService.SetObjective(id: string)
	assert(Objectives[id], ("unknown objective '%s'"):format(tostring(id)))
	if objectiveId == id then
		return
	end
	local old = objectiveId
	objectiveId = id
	stateFolder:SetAttribute(Attr.ObjectiveId, id)
	SessionService.ObjectiveChanged:Fire(id, old)
	if GameConfig.DebugLogging then
		print(("[SessionService] objective %s -> %s"):format(tostring(old), id))
	end
end

-- Moves the objective forward only from the expected step, so effects can never move the
-- party backwards or skip a step that another player has not reached.
function SessionService.AdvanceObjective(fromId: string, toId: string): boolean
	if objectiveId ~= fromId then
		return false
	end
	SessionService.SetObjective(toId)
	return true
end

-- Applies a data-driven effect block (e.g. Data/Documents OnRead). Server-side only:
-- clients can never send effects, they only trigger interactions the server validates.
function SessionService.ApplyEffects(effects)
	if not effects then
		return
	end
	if effects.SetFlag then
		SessionService.SetFlag(effects.SetFlag, true)
	end
	if effects.AdvanceObjective then
		SessionService.AdvanceObjective(effects.AdvanceObjective.From, effects.AdvanceObjective.To)
	end
end

function SessionService.Init()
	local existing = ReplicatedStorage:FindFirstChild(Constants.Names.SessionState)
	if existing then
		existing:Destroy()
	end
	stateFolder = Instance.new("Folder")
	stateFolder.Name = Constants.Names.SessionState
	stateFolder.Parent = ReplicatedStorage

	Players.PlayerAdded:Connect(function(player)
		table.insert(joinOrder, player)
		updateHost()
	end)
	Players.PlayerRemoving:Connect(function(player)
		local index = table.find(joinOrder, player)
		if index then
			table.remove(joinOrder, index)
		end
		updateHost()
	end)
	for _, player in Players:GetPlayers() do
		if not table.find(joinOrder, player) then
			table.insert(joinOrder, player)
		end
	end
	updateHost()
end

function SessionService.Start()
	SessionService.SetObjective(GameConfig.InitialObjective)

	-- Zone-driven objective rules (Data/Objectives AdvanceOn.ZoneEntered).
	ZoneService.PlayerZoneChanged:Connect(function(_player, zoneId)
		local current = objectiveId and Objectives[objectiveId]
		local rule = current and current.AdvanceOn
		if rule and rule.ZoneEntered and rule.ZoneEntered == zoneId then
			SessionService.AdvanceObjective(objectiveId :: string, rule.Next)
		end
	end)
end

return SessionService
