--[[
	VehicleController
	The local player's side of the vehicles (Phase 8a, see VehicleService).

	  Riding:   while the character sits in a vehicle seat, interaction prompts are
	            hidden (ClientState "Vehicle"), attacks / block / dodge / sprint / crouch
	            let their keys through to Roblox's vehicle controls (InputController
	            passthrough), and the camera switches to vehicle mode.
	  Driving:  in the driver's VehicleSeat this client owns the vehicle's physics. Each
	            frame before physics it reads the seat's ThrottleFloat / SteerFloat (set by
	            Roblox's vehicle controls: W/S/A/D or arrows, the gamepad's left stick and
	            triggers, the touch thumbstick) and sets the wheel hinges from VehicleMath.
	            A speedometer and the horn button show; G / R3 sounds the horn.
	  Leaving:  jump. The server puts the player beside the vehicle.
	  Engines:  every vehicle with a driver near the camera plays the Engine loop, its
	            pitch rising with speed (Config/Audio: empty slot for now, so silent).
]]

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Constants = require(Shared.Constants)
local VehiclesConfig = require(Shared.Config.Vehicles)
local Localization = require(Shared.Localization)
local VehicleMath = require(Shared.Modules.VehicleMath)

local Client = script.Parent.Parent
local NetClient = require(Client.Net.NetClient)
local ClientState = require(Client.Modules.ClientState)
local Create = require(Client.UI.Create)
local Theme = require(Client.UI.Theme)
local AudioController = require(script.Parent.AudioController)
local CameraController = require(script.Parent.CameraController)
local InputController = require(script.Parent.InputController)
local UIController = require(script.Parent.UIController)

local VehicleController = {}

local Attr = Constants.Attributes
local REASON = "Vehicle"
-- keys these actions use go to Roblox's vehicle controls while seated
local PASSTHROUGH = { "LightAttack", "HeavyAttack", "Block", "Dodge", "Sprint", "Crouch" }
local ENGINE_RANGE = 140
local ENGINE_CHECK_INTERVAL = 0.5

local player = Players.LocalPlayer

type Riding = {
	Model: Model,
	Seat: BasePart,
	Driver: boolean,
	Spec: any,
	Chassis: BasePart,
	Motors: { HingeConstraint },
	Servos: { HingeConstraint },
}

local riding: Riding? = nil
local seatConnection: RBXScriptConnection? = nil
local hintsShown: { [string]: boolean } = {}

local speedGui: ScreenGui
local speedLabel: TextLabel

-- engine loops per vehicle model (false = the slot is empty: stay silent)
local engines: { [Model]: { Sound: Sound, Volume: number } | false } = {}
local nextEngineCheck = 0

--[[ Seat changes --------------------------------------------------------------------- ]]

local function vehicleOf(seat: BasePart?): Model?
	local parent = seat and seat.Parent
	if parent and parent:IsA("Model") and CollectionService:HasTag(parent, Constants.Tags.Vehicle) then
		return parent
	end
	return nil
end

local function collect(model: Model, prefix: string): { HingeConstraint }
	local list = {}
	for _, descendant in model:GetDescendants() do
		if descendant:IsA("HingeConstraint") and descendant.Name:sub(1, #prefix) == prefix then
			table.insert(list, descendant)
		end
	end
	return list
end

-- Controls hint per role and input type (InputController.GetInputType).
local HINTS = {
	Driver = {
		KeyboardMouse = "notify.vehicle_driver.keyboard",
		Gamepad = "notify.vehicle_driver.gamepad",
		Touch = "notify.vehicle_driver.touch",
	},
	Passenger = {
		KeyboardMouse = "notify.vehicle_passenger.keyboard",
		Gamepad = "notify.vehicle_passenger.gamepad",
		Touch = "notify.vehicle_passenger.touch",
	},
}

-- Once per role and input type per session.
local function showHint(driver: boolean)
	local hints = if driver then HINTS.Driver else HINTS.Passenger
	local key = hints[InputController.GetInputType()] or hints.KeyboardMouse
	if not hintsShown[key] then
		hintsShown[key] = true
		UIController.Notify(key, nil, "Info")
	end
end

local function stopRiding()
	if not riding then
		return
	end
	riding = nil
	ClientState.Set(REASON, nil, false)
	InputController.SetPassthrough(REASON, nil, false)
	InputController.SetTouchButtonVisible("Horn", false)
	CameraController.SetVehicle(nil, false)
	speedGui.Enabled = false
end

local function onSeatPart(seat: BasePart?)
	local model = vehicleOf(seat)
	if not seat or not model then
		stopRiding()
		return
	end
	stopRiding()
	local driver = seat:IsA("VehicleSeat")
	local spec = VehiclesConfig.Types[model:GetAttribute(Attr.VehicleType) or ""]
	local chassis = model.PrimaryPart
	if not spec or not chassis then
		return
	end
	riding = {
		Model = model,
		Seat = seat,
		Driver = driver,
		Spec = spec,
		Chassis = chassis,
		Motors = collect(model, "Motor_"),
		Servos = collect(model, "Steer_"),
	}
	ClientState.Set(REASON, { "Prompts" }, true)
	InputController.SetPassthrough(REASON, PASSTHROUGH, true)
	InputController.SetTouchButtonVisible("Horn", driver)
	CameraController.SetVehicle(seat, driver)
	showHint(driver)
end

local function onCharacter(character: Model)
	if seatConnection then
		seatConnection:Disconnect()
		seatConnection = nil
	end
	stopRiding()
	local humanoid = character:WaitForChild("Humanoid", 10)
	if not humanoid or not humanoid:IsA("Humanoid") then
		return
	end
	seatConnection = humanoid:GetPropertyChangedSignal("SeatPart"):Connect(function()
		onSeatPart(humanoid.SeatPart)
	end)
	onSeatPart(humanoid.SeatPart)
end

--[[ Driving -------------------------------------------------------------------------- ]]

-- Before physics: wheel motors and steering from the seat's input.
local function drive()
	local current = riding
	if not current or not current.Driver then
		return
	end
	local seat = current.Seat :: any
	if seat.Parent == nil or current.Chassis.Parent == nil then
		stopRiding()
		return
	end
	local spec = current.Spec
	local chassis = current.Chassis
	local forward = VehicleMath.ForwardSpeed(chassis.AssemblyLinearVelocity, chassis.CFrame.LookVector)
	local command = VehicleMath.Drive(seat.ThrottleFloat, forward, spec)
	local angular = VehicleMath.WheelAngularVelocity(command.Target, spec.WheelRadius, VehiclesConfig.DriveSign)
	local acceleration = VehicleMath.WheelAcceleration(command.Acceleration, spec.WheelRadius)
	for _, motor in current.Motors do
		motor.AngularVelocity = angular
		motor.MotorMaxTorque = command.Torque
		motor.MotorMaxAcceleration = acceleration
	end
	local steer = VehicleMath.SteerAngle(seat.SteerFloat, forward, spec, VehiclesConfig.SteerSign)
	for _, servo in current.Servos do
		servo.TargetAngle = steer
	end
end

local function updateSpeedometer()
	local current = riding
	local visible = current ~= nil and current.Driver and not ClientState.IsBlocked("Hud")
	speedGui.Enabled = visible
	if visible and current then
		local velocity = current.Chassis.AssemblyLinearVelocity
		local speed = VehicleMath.DisplaySpeed(Vector3.new(velocity.X, 0, velocity.Z).Magnitude)
		speedLabel.Text = Localization.T("vehicle.speed", { speed = speed })
	end
end

--[[ Engine sounds -------------------------------------------------------------------- ]]

local function hasDriver(model: Model): boolean
	for _, child in model:GetChildren() do
		if child:IsA("VehicleSeat") then
			return child.Occupant ~= nil
		end
	end
	return false
end

local function updateEngines(now: number)
	local camera = workspace.CurrentCamera
	if not camera then
		return
	end
	local checkNow = now >= nextEngineCheck
	if checkNow then
		nextEngineCheck = now + ENGINE_CHECK_INTERVAL
		for _, model in CollectionService:GetTagged(Constants.Tags.Vehicle) do
			local chassis = model:IsA("Model") and model.PrimaryPart
			if chassis and engines[model] == nil and hasDriver(model)
				and (chassis.Position - camera.CFrame.Position).Magnitude < ENGINE_RANGE then
				local sound, volume = AudioController.CreateLoop("Engine", chassis)
				engines[model] = if sound then { Sound = sound, Volume = volume } else false
			end
		end
	end
	for model, engine in engines do
		local chassis = model.PrimaryPart
		local far = not chassis or model.Parent == nil
			or (chassis.Position - camera.CFrame.Position).Magnitude > ENGINE_RANGE * 1.2
		if checkNow and (far or not hasDriver(model)) then
			if engine then
				engine.Sound:Destroy()
			end
			engines[model] = nil
		elseif engine and chassis then
			local spec = VehiclesConfig.Types[model:GetAttribute(Attr.VehicleType) or ""]
			local maxSpeed = if spec then spec.MaxSpeed else 60
			local share = math.clamp(chassis.AssemblyLinearVelocity.Magnitude / maxSpeed, 0, 1)
			engine.Sound.PlaybackSpeed = 0.8 + share * 0.8
			engine.Sound.Volume = engine.Volume * (0.6 + share * 0.4)
		end
	end
end

--[[ Lifecycle ------------------------------------------------------------------------ ]]

local function buildSpeedometer()
	speedGui = UIController.CreateScreen("BlackwoodVehicle", 4)
	speedGui.Enabled = false
	speedLabel = Create.new("TextLabel", {
		Name = "Speed",
		AnchorPoint = Vector2.new(1, 1),
		Position = UDim2.new(1, -24, 1, -24),
		Size = UDim2.fromOffset(150, 44),
		BackgroundColor3 = Theme.Colors.Panel,
		BackgroundTransparency = Theme.PanelTransparency,
		TextColor3 = Theme.Colors.Text,
		Font = Theme.Fonts.Heading,
		TextSize = Theme.TextSize.Heading,
		Text = "",
		Parent = speedGui,
	}, { Create.Corner() })
end

function VehicleController.Start()
	buildSpeedometer()
	InputController.Bind("Horn", function(state)
		if state == Enum.UserInputState.Begin and riding and riding.Driver then
			NetClient.Fire("VehicleHorn")
		end
	end)
	player.CharacterAdded:Connect(onCharacter)
	if player.Character then
		task.spawn(onCharacter, player.Character)
	end
	RunService.Stepped:Connect(drive)
	RunService.Heartbeat:Connect(function()
		updateSpeedometer()
		updateEngines(os.clock())
	end)
end

return VehicleController
