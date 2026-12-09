--[[
	Client bootstrap.

	Controllers are ModuleScripts with optional Init() and Start(), mirroring the server:
	  Init  - synchronous setup, must not yield. Runs for every controller first.
	  Start - connects input, UI and render loops. Runs in its own thread, may yield.

	Controllers only present and request; every gameplay decision is made by the server.
]]

local Controllers = script.Parent.Controllers

local modules = {
	Controllers.SettingsController,
	Controllers.InputController,
	Controllers.AudioController,
	Controllers.InteractionController,
	Controllers.UIController,
	Controllers.MovementController,
	Controllers.CameraController,
	Controllers.CinematicController,
	Controllers.MenuController,
	Controllers.DialogueController,
	Controllers.TutorialController,
	Controllers.FlashlightController,
	Controllers.EnvironmentController,
	Controllers.WeatherController,
	Controllers.CombatController,
	Controllers.EnemyController,
	Controllers.InventoryController,
	Controllers.VehicleController,
	Controllers.SecurityCameraController,
	Controllers.TrafficController,
	Controllers.PedestrianController,
}

local loaded = {}
for _, module in modules do
	local ok, controller = pcall(require, module)
	if not ok then
		error(("[Client] failed to load %s: %s"):format(module.Name, tostring(controller)))
	end
	table.insert(loaded, { Name = module.Name, Controller = controller })
end

for _, entry in loaded do
	if type(entry.Controller.Init) == "function" then
		local ok, err = pcall(entry.Controller.Init)
		if not ok then
			warn(("[Client] %s.Init failed: %s"):format(entry.Name, tostring(err)))
		end
	end
end

for _, entry in loaded do
	if type(entry.Controller.Start) == "function" then
		task.spawn(function()
			local ok, err = pcall(entry.Controller.Start)
			if not ok then
				warn(("[Client] %s.Start failed: %s"):format(entry.Name, tostring(err)))
			end
		end)
	end
end
