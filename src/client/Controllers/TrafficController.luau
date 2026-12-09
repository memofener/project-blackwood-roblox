--[[
	TrafficController
	Draws the town's traffic (Phase 8b). Purely visual: TrafficService on the server decides
	how every car moves and publishes a motion plan on the car model (attribute
	TrafficPlan, route in TrafficRoute). Every frame this controller works out from the
	plan and the server time (workspace:GetServerTimeNow) how far along its route each car
	is (TrafficMath.Evaluate) and moves the model there (TrafficMath.FrameAt, a local CFrame
	change on anchored parts). All clients use the same maths, so they all see a car in the
	same place, and only the plan changes travel over the network.

	On the server the models stand at a depot far below the map; they stream to every
	client (ModelStreamingMode Persistent). A car without a valid plan stays where it is.
]]

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Constants = require(Shared.Constants)
local TrafficRoutes = require(Shared.Data.TrafficRoutes)
local TrafficMath = require(Shared.Modules.TrafficMath)

local TrafficController = {}

local Attr = Constants.Attributes

type Car = {
	Model: Model,
	Route: TrafficMath.Route?,
	Plan: TrafficMath.Plan?,
	PlanText: string?,
}

local cars: { [Model]: Car } = {}

local function readRoute(model: Model): TrafficMath.Route?
	local id = model:GetAttribute(Attr.TrafficRoute)
	return if type(id) == "string" then (TrafficRoutes :: any)[id] else nil
end

local function register(instance: Instance)
	if not instance:IsA("Model") or cars[instance] then
		return
	end
	local model = instance :: Model
	if model.PrimaryPart == nil then
		model:WaitForChild("Root", 5)
	end
	if model.Parent == nil or model.PrimaryPart == nil then
		return -- removed while waiting, or not built as expected
	end
	cars[model] = { Model = model, Route = readRoute(model), Plan = nil, PlanText = nil }
end

local function update()
	local serverNow = workspace:GetServerTimeNow()
	for model, car in cars do
		if model.Parent == nil then
			cars[model] = nil
			continue
		end
		local text = model:GetAttribute(Attr.TrafficPlan)
		if text ~= car.PlanText then
			car.PlanText = if type(text) == "string" then text else nil
			car.Plan = TrafficMath.DecodePlan(text)
			car.Route = car.Route or readRoute(model)
		end
		local route, plan = car.Route, car.Plan
		if route and plan then
			local s = TrafficMath.Evaluate(plan, serverNow)
			model:PivotTo(TrafficMath.FrameAt(route, s))
		end
	end
end

function TrafficController.GetCarCount(): number
	local count = 0
	for _ in cars do
		count += 1
	end
	return count
end

function TrafficController.Init() end

function TrafficController.Start()
	local tag = Constants.Tags.TrafficCar
	CollectionService:GetInstanceAddedSignal(tag):Connect(function(instance)
		task.spawn(register, instance)
	end)
	CollectionService:GetInstanceRemovedSignal(tag):Connect(function(instance)
		cars[instance :: Model] = nil
	end)
	for _, instance in CollectionService:GetTagged(tag) do
		task.spawn(register, instance)
	end
	RunService.RenderStepped:Connect(update)
end

return TrafficController
