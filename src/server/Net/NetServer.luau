--[[
	NetServer
	Creates every remote declared in Shared/Net/Remotes and wraps incoming client calls
	with the security pipeline:

	  1. per-player, per-remote rate limiting (token bucket)
	  2. argument validation (Guard validators, extra arguments rejected)
	  3. error isolation (a handler error never breaks the remote for others)

	Rejected calls are dropped silently for the client and logged (throttled) on the server.
	Usage:
	  NetServer.On("ToggleFlashlight", function(player) ... end)
	  NetServer.FireClient("Notify", player, payload)
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Constants = require(Shared.Constants)
local Guard = require(Shared.Modules.Guard)
local RateLimiter = require(Shared.Modules.RateLimiter)
local Definitions = require(Shared.Net.Remotes)

local NetServer = {}

local remotes: { [string]: Instance } = {}
local limiters: { [string]: any } = {}
local lastWarn: { [Player]: { [string]: number } } = {}
local violationCounts: { [Player]: number } = {}

local WARN_INTERVAL = 10

local function getDefinition(name: string)
	local definition = Definitions[name]
	if not definition then
		error(("[NetServer] unknown remote '%s'"):format(name), 3)
	end
	return definition
end

local function reportViolation(player: Player, name: string, reason: string)
	violationCounts[player] = (violationCounts[player] or 0) + 1
	local perPlayer = lastWarn[player]
	if not perPlayer then
		perPlayer = {}
		lastWarn[player] = perPlayer
	end
	local now = os.clock()
	if (perPlayer[name] or -math.huge) + WARN_INTERVAL <= now then
		perPlayer[name] = now
		warn(("[NetServer] dropped %s from %s (%d): %s [total violations: %d]")
			:format(name, player.Name, player.UserId, reason, violationCounts[player]))
	end
end

function NetServer.Init()
	local folder = ReplicatedStorage:FindFirstChild(Constants.Names.Remotes)
	if folder then
		folder:Destroy() -- never reuse stale remotes from a previous run in Studio
	end
	folder = Instance.new("Folder")
	folder.Name = Constants.Names.Remotes

	for name, definition in Definitions do
		local remote = Instance.new(definition.Kind)
		remote.Name = name
		remote.Parent = folder
		remotes[name] = remote
		if definition.Direction == "ToServer" then
			local rate = definition.Rate or { Burst = 5, PerSecond = 5 }
			limiters[name] = RateLimiter.new(rate.Burst, rate.PerSecond)
		end
	end
	folder.Parent = ReplicatedStorage

	Players.PlayerRemoving:Connect(function(player)
		for _, limiter in limiters do
			limiter:Reset(player)
		end
		lastWarn[player] = nil
		violationCounts[player] = nil
	end)
end

-- Registers the single handler for a ToServer remote. handler(player, ...validated args)
function NetServer.On(name: string, handler: (Player, ...any) -> ())
	local definition = getDefinition(name)
	assert(definition.Direction == "ToServer", ("remote '%s' is not ToServer"):format(name))
	local remote = remotes[name]
	assert(remote, "NetServer.Init must run before NetServer.On")
	assert(definition.Kind ~= "RemoteFunction", "use NetServer.OnInvoke for RemoteFunctions")

	local limiter = limiters[name]
	local validators = definition.Args or {}
	local event: any = remote

	event.OnServerEvent:Connect(function(player: Player, ...)
		if not limiter:Allow(player) then
			reportViolation(player, name, "rate limit")
			return
		end
		local args = table.pack(...)
		local ok, badIndex = Guard.CheckArgs(validators, args)
		if not ok then
			reportViolation(player, name, ("invalid argument #%d"):format(badIndex or 0))
			return
		end
		local success, err = pcall(handler, player, table.unpack(args, 1, args.n))
		if not success then
			warn(("[NetServer] handler for %s errored: %s"):format(name, tostring(err)))
		end
	end)
end

function NetServer.FireClient(name: string, player: Player, ...)
	local definition = getDefinition(name)
	assert(definition.Direction == "ToClient", ("remote '%s' is not ToClient"):format(name))
	if player.Parent ~= Players then
		return
	end
	local remote: any = remotes[name]
	remote:FireClient(player, ...)
end

function NetServer.FireAllClients(name: string, ...)
	local definition = getDefinition(name)
	assert(definition.Direction == "ToClient", ("remote '%s' is not ToClient"):format(name))
	local remote: any = remotes[name]
	remote:FireAllClients(...)
end

function NetServer.FireClients(name: string, players: { Player }, ...)
	for _, player in players do
		NetServer.FireClient(name, player, ...)
	end
end

function NetServer.GetViolationCount(player: Player): number
	return violationCounts[player] or 0
end

return NetServer
