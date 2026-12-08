--[[
	SessionService
	Shared (party-wide) state for the current server session. In Blackwood one server is
	one co-op party of up to four players.

	State lives as attributes on ReplicatedStorage.SessionState, which replicates to every
	client automatically, including players who join mid-session (late-join safe):
	  HostUserId      the party host (earliest remaining player)
	  Phase           Lobby | Intro | Playing (Constants.Phases; LobbyService drives it)
	  Flag_<name>     story flags shared by the party
	  Counter_<name>  story counters (e.g. how much the party trusts Arthur)
	  Quest*, Cutscene*  written by QuestService / CutsceneService through Set()

	Individual progression (inventory, personal unlocks) is NOT stored here: the inventory
	lives on the Player (InventoryService). Saving (Phase 7): StoryService copies the
	flags and counters (GetFlags / GetCounters) into every player's data at checkpoints and
	puts them back (RestoreFlags) when a party continues (docs/MULTIPLAYER.md).

	Effects: data files (documents, dialogue, quests) describe story consequences as small
	tables, e.g. { SetFlag = "MetArthur", AddCounter = { ArthurTrust = 1 } }. ApplyEffects
	handles flags and counters itself; other services register handlers for their own
	effect names (RegisterEffect), so this module never depends on them. Conditions
	(CheckCondition) work the same way (RegisterCondition).
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Constants = require(Shared.Constants)
local GameConfig = require(Shared.Config.Game)
local Signal = require(Shared.Modules.Signal)

local Attr = Constants.Attributes

local SessionService = {}

SessionService.FlagChanged = Signal.new() -- (name, value)
SessionService.HostChanged = Signal.new() -- (newHost, oldHost)
SessionService.PhaseChanged = Signal.new() -- (newPhase, oldPhase)
SessionService.CounterChanged = Signal.new() -- (name, value)

local stateFolder: Folder
local joinOrder: { Player } = {}
local host: Player? = nil
local effectHandlers: { [string]: (any, Player?) -> () } = {}
local conditionHandlers: { [string]: (any, Player?) -> boolean } = {}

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

-- Generic replicated session value (used by Lobby, Cutscene and Quest services).
function SessionService.Set(name: string, value: any)
	stateFolder:SetAttribute(name, value)
end

function SessionService.Get(name: string): any
	return stateFolder:GetAttribute(name)
end

function SessionService.GetPhase(): string
	return stateFolder:GetAttribute(Attr.Phase) or Constants.Phases.Lobby
end

function SessionService.SetPhase(phase: string)
	assert(Constants.Phases[phase], ("unknown phase '%s'"):format(tostring(phase)))
	local old = SessionService.GetPhase()
	if old == phase then
		return
	end
	stateFolder:SetAttribute(Attr.Phase, phase)
	SessionService.PhaseChanged:Fire(phase, old)
	if GameConfig.DebugLogging then
		print(("[SessionService] phase %s -> %s"):format(old, phase))
	end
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

-- Removes a flag (e.g. a party item that was handed over, Phase 6).
function SessionService.ClearFlag(name: string)
	if SessionService.GetFlag(name) == nil then
		return
	end
	stateFolder:SetAttribute(Attr.FlagPrefix .. name, nil)
	SessionService.FlagChanged:Fire(name, nil)
end

function SessionService.GetCounter(name: string): number
	local value = stateFolder:GetAttribute(Attr.CounterPrefix .. name)
	return if type(value) == "number" then value else 0
end

function SessionService.AddCounter(name: string, amount: number)
	local value = SessionService.GetCounter(name) + amount
	stateFolder:SetAttribute(Attr.CounterPrefix .. name, value)
	SessionService.CounterChanged:Fire(name, value)
end

local function collect(prefix: string): { [string]: any }
	local result = {}
	for name, value in stateFolder:GetAttributes() do
		if string.sub(name, 1, #prefix) == prefix then
			result[string.sub(name, #prefix + 1)] = value
		end
	end
	return result
end

-- Every party flag, { [name] = value } (for saving).
function SessionService.GetFlags(): { [string]: any }
	return collect(Attr.FlagPrefix)
end

-- Every story counter, { [name] = number } (for saving).
function SessionService.GetCounters(): { [string]: number }
	return collect(Attr.CounterPrefix)
end

-- Continuing a saved game: sets the saved flags and counters (FlagChanged fires for each).
function SessionService.RestoreFlags(flags: { [string]: any }, counters: { [string]: number })
	for name, value in flags do
		SessionService.SetFlag(name, value)
	end
	for name, value in counters do
		stateFolder:SetAttribute(Attr.CounterPrefix .. name, value)
		SessionService.CounterChanged:Fire(name, value)
	end
end

-- Checks a data-driven condition, e.g. { Flag = "MetArthur" } or { NotFlag = "X" }.
-- Every entry must hold. Besides Flag, NotFlag and MinCounter, other services register
-- their own condition names (RegisterCondition), e.g. Item (InventoryService) or
-- QuestActive (QuestService). player: whoever acts (e.g. talks), for personal conditions.
function SessionService.CheckCondition(condition, player: Player?): boolean
	if not condition then
		return true
	end
	for name, value in condition do
		if name == "Flag" then
			if SessionService.GetFlag(value) ~= true then
				return false
			end
		elseif name == "NotFlag" then
			if SessionService.GetFlag(value) == true then
				return false
			end
		elseif name == "MinCounter" then
			for counter, minimum in value do
				if SessionService.GetCounter(counter) < minimum then
					return false
				end
			end
		else
			local handler = conditionHandlers[name]
			if not handler then
				warn(("[SessionService] unknown condition '%s'"):format(tostring(name)))
				return false
			end
			local ok, result = pcall(handler, value, player)
			if not ok then
				warn(("[SessionService] condition %s failed: %s"):format(name, tostring(result)))
				return false
			end
			if result ~= true then
				return false
			end
		end
	end
	return true
end

-- Registers a condition name used in data files. handler(value, player?) -> boolean
function SessionService.RegisterCondition(name: string, handler: (any, Player?) -> boolean)
	assert(conditionHandlers[name] == nil, ("condition '%s' registered twice"):format(name))
	conditionHandlers[name] = handler
end

-- Registers a handler for an effect name used in data files. handler(value, player?)
function SessionService.RegisterEffect(name: string, handler: (any, Player?) -> ())
	assert(effectHandlers[name] == nil, ("effect '%s' registered twice"):format(name))
	effectHandlers[name] = handler
end

-- Applies a data-driven effect block. Server-side only: clients can never send effects,
-- they only trigger interactions and choices that the server validates.
function SessionService.ApplyEffects(effects, player: Player?)
	if not effects then
		return
	end
	for name, value in effects do
		if name == "SetFlag" then
			SessionService.SetFlag(value, true)
		elseif name == "SetFlags" then
			for _, flag in value do
				SessionService.SetFlag(flag, true)
			end
		elseif name == "AddCounter" then
			for counter, amount in value do
				SessionService.AddCounter(counter, amount)
			end
		else
			local handler = effectHandlers[name]
			if handler then
				local ok, err = pcall(handler, value, player)
				if not ok then
					warn(("[SessionService] effect %s failed: %s"):format(name, tostring(err)))
				end
			else
				warn(("[SessionService] unknown effect '%s'"):format(tostring(name)))
			end
		end
	end
end

function SessionService.Init()
	local existing = ReplicatedStorage:FindFirstChild(Constants.Names.SessionState)
	if existing then
		existing:Destroy()
	end
	stateFolder = Instance.new("Folder")
	stateFolder.Name = Constants.Names.SessionState
	stateFolder:SetAttribute(Attr.Phase, Constants.Phases.Lobby)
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

return SessionService
