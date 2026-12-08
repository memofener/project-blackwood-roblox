--[[
	Vehicle interaction (Phase 8a)
	The prompt on every drivable vehicle (VehicleService tags the model). Using it seats
	the player: the driver's seat if it is free, else the next free passenger seat.
	The prompt is hidden for players who already sit somewhere (VehicleController).

	Attributes (on the vehicle model): VehicleType, VehicleId, ObjectText (the vehicle's name)
]]

local VehicleService = require(script.Parent.Parent.Services.VehicleService)

local Vehicle = {}

Vehicle.ActionText = "prompt.enter_vehicle"

function Vehicle.Setup(_model: Instance, prompt: ProximityPrompt)
	-- the body would block the line of sight to the chassis the prompt sits in
	prompt.RequiresLineOfSight = false
	prompt.MaxActivationDistance = 11
end

function Vehicle.Interact(player: Player, model: Instance)
	if model:IsA("Model") then
		VehicleService.Enter(player, model)
	end
end

return Vehicle
