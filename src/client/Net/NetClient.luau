--[[
	NetClient
	Client side of Shared/Net/Remotes.

	  NetClient.Fire("ToggleFlashlight")             -- client -> server (intent only)
	  NetClient.On("Notify", function(payload) end)  -- server -> client

	Direction mistakes (firing a ToClient remote, listening to a ToServer one) raise an
	error so they surface during development. Fire never yields: it is called from input
	handlers, which must return immediately. If the server has not created the remote yet
	the call is dropped with a warning.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Constants = require(Shared.Constants)
local Definitions = require(Shared.Net.Remotes)

local NetClient = {}

local cache: { [string]: any } = {}
local warned: { [string]: boolean } = {}

local function definitionFor(name: string, direction: string)
	local definition = Definitions[name]
	if not definition then
		error(("[NetClient] unknown remote '%s'"):format(name), 3)
	end
	if definition.Direction ~= direction then
		error(("[NetClient] remote '%s' is %s; it cannot be used for %s"):format(name, definition.Direction, direction), 3)
	end
	return definition
end

local function findRemote(name: string): any
	local remote = cache[name]
	if remote and remote.Parent then
		return remote
	end
	local folder = ReplicatedStorage:FindFirstChild(Constants.Names.Remotes)
	remote = folder and folder:FindFirstChild(name)
	cache[name] = remote
	return remote
end

local function waitForRemote(name: string): any
	local folder = ReplicatedStorage:WaitForChild(Constants.Names.Remotes)
	local remote = folder:WaitForChild(name, 20)
	if not remote then
		warn(("[NetClient] still waiting for remote '%s'"):format(name))
		remote = folder:WaitForChild(name)
	end
	cache[name] = remote
	return remote
end

function NetClient.Fire(name: string, ...)
	definitionFor(name, "ToServer")
	local remote = findRemote(name)
	if not remote then
		if not warned[name] then
			warned[name] = true
			warn(("[NetClient] remote '%s' is not available yet; call dropped"):format(name))
		end
		return
	end
	remote:FireServer(...)
end

-- Connects a handler to a server -> client remote. May yield until the remote exists,
-- so call it from Start(), not from Init().
function NetClient.On(name: string, handler: (...any) -> ()): RBXScriptConnection
	definitionFor(name, "ToClient")
	local remote = findRemote(name) or waitForRemote(name)
	return remote.OnClientEvent:Connect(handler)
end

return NetClient
