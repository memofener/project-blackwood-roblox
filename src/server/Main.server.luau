--[[
	Server bootstrap.

	Services are plain ModuleScripts with optional Init() and Start():
	  Init  - synchronous setup: create instances, register remotes, connect signals.
	          Must not yield. Runs for every service before any Start.
	  Start - begin work (loops, world generation). Runs in its own thread, may yield.

	The order below matters only for Init (e.g. NetServer creates remotes first).
]]

local ServerRoot = script.Parent
local Services = ServerRoot.Services

local modules = {
	ServerRoot.Net.NetServer,
	Services.ZoneService,
	Services.SessionService,
	Services.DataService,
	Services.WorldService,
	Services.EnvironmentService,
	Services.FocusService,
	Services.PlayerService,
	Services.HealthService,
	Services.MovementService,
	Services.CombatService,
	Services.FlashlightService,
	Services.InventoryService,
	Services.QuestService,
	Services.CutsceneService,
	Services.NPCService,
	Services.DialogueService,
	Services.EnemyService,
	Services.VehicleService,
	Services.SecurityCameraService,
	Services.TrafficService,
	Services.PedestrianService,
	Services.LobbyService,
	Services.InteractionService,
	Services.StoryService,
}

local loaded = {}
for _, module in modules do
	local ok, service = pcall(require, module)
	if not ok then
		error(("[Server] failed to load %s: %s"):format(module.Name, tostring(service)))
	end
	table.insert(loaded, { Name = module.Name, Service = service })
end

for _, entry in loaded do
	if type(entry.Service.Init) == "function" then
		local ok, err = pcall(entry.Service.Init)
		if not ok then
			warn(("[Server] %s.Init failed: %s"):format(entry.Name, tostring(err)))
		end
	end
end

for _, entry in loaded do
	if type(entry.Service.Start) == "function" then
		task.spawn(function()
			local ok, err = pcall(entry.Service.Start)
			if not ok then
				warn(("[Server] %s.Start failed: %s"):format(entry.Name, tostring(err)))
			end
		end)
	end
end

print("[Server] Blackwood server started")
