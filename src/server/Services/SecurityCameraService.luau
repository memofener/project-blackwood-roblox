--[[
	SecurityCameraService
	The Blackwood Research security cameras (Phase 8a; Config/Security).

	Every camera model (tag SecurityCamera, built by Layout/ResearchSite) sweeps from side
	to side: its direction is SecurityCameraMath.Yaw of the server time, the same formula
	the clients use to turn the heads, so what a player sees the camera point at is what
	the server checks. Several times a second each camera looks for players with the guards'
	sight rules (Shared/Modules/Perception: night, floodlit areas, flashlights, crouching,
	weather) and a line-of-sight ray.

	States (model attribute CameraState, the clients colour the lamp from it):
	  Off        the camera's guard group is not active (or the game is paused)
	  Scan       sweeping, nobody seen
	  Suspicious awareness >= SuspiciousAt: amber lamp and a beep
	  Alarm      awareness reached 1: red lamp, siren, a warning for everyone, and the calm
	             guards of the group within AlertRadius go to check the spot (EnemyService
	             .AlertGroup). The guards still have to see a player themselves to give chase.

	Cameras only work while EnemyService has their group active ("research", started with
	the game by StoryService), and they pause like the guards (menus, cutscenes, dialogue).
]]

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Constants = require(Shared.Constants)
local SecurityConfig = require(Shared.Config.Security)
local WorldLayout = require(Shared.Data.WorldLayout)
local Perception = require(Shared.Modules.Perception)
local SecurityCameraMath = require(Shared.Modules.SecurityCameraMath)

local NetServer = require(script.Parent.Parent.Net.NetServer)
local CutsceneService = require(script.Parent.CutsceneService)
local DialogueService = require(script.Parent.DialogueService)
local EnemyService = require(script.Parent.EnemyService)
local EnvironmentService = require(script.Parent.EnvironmentService)
local HealthService = require(script.Parent.HealthService)
local MovementService = require(script.Parent.MovementService)
local PlayerService = require(script.Parent.PlayerService)
local SessionService = require(script.Parent.SessionService)
local WorldService = require(script.Parent.WorldService)

local Attr = Constants.Attributes
local VISION = SecurityConfig.Vision

local SecurityCameraService = {}

type Camera = {
	Model: Model,
	Position: Vector3,
	Yaw: number,
	Pitch: number,
	Sweep: number,
	Period: number,
	Phase: number,
	Awareness: number,
	State: string,
	AlarmUntil: number, -- server time
	NextAlert: number, -- os.clock()
}

local cameras: { [Model]: Camera } = {}
local LIT_AREAS = WorldLayout.LitAreas()

local function numberAttribute(model: Model, name: string, default: number): number
	local value = model:GetAttribute(name)
	return if type(value) == "number" then value else default
end

local function inLitArea(position: Vector3): boolean
	for _, area in LIT_AREAS do
		local offset = position - area.Position
		if Vector3.new(offset.X, 0, offset.Z).Magnitude <= area.Radius then
			return true
		end
	end
	return false
end

local function paused(): boolean
	return SessionService.GetPhase() ~= Constants.Phases.Playing
		or CutsceneService.IsPlaying()
		or DialogueService.IsPartyActive()
end

-- Clear line from the camera to `aim` (other players, guards, NPCs and the cameras
-- themselves do not block; chain-link and the fence blockers are CanQuery off).
local function clearLine(from: Vector3, character: Model, aim: Vector3): boolean
	local exclude: { Instance } = {}
	for _, name in { Constants.Names.Enemies, Constants.Names.NPCs } do
		local folder = workspace:FindFirstChild(name)
		if folder then
			table.insert(exclude, folder)
		end
	end
	for model in cameras do
		table.insert(exclude, model)
	end
	for _, player in Players:GetPlayers() do
		if player.Character and player.Character ~= character then
			table.insert(exclude, player.Character)
		end
	end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = exclude
	params.RespectCanCollide = true
	local result = workspace:Raycast(from, aim - from, params)
	return result == nil or result.Instance:IsDescendantOf(character)
end

local function setState(camera: Camera, state: string)
	if camera.State == state then
		return
	end
	local previous = camera.State
	camera.State = state
	camera.Model:SetAttribute(Attr.CameraState, state)
	if state == "Suspicious" and previous == "Scan" then
		NetServer.FireAllClients("PlaySound", "CameraSpotted", camera.Position)
	elseif state == "Alarm" then
		NetServer.FireAllClients("PlaySound", "CameraAlarm", camera.Position)
	end
end

-- The strongest sighting of this look: gain per second and where the player stands.
local function look(camera: Camera, serverNow: number, daylight: number, weatherSight: number): (number, Vector3?)
	local yaw = SecurityCameraMath.Yaw(camera.Yaw, camera.Sweep, camera.Period, camera.Phase, serverNow)
	local direction = SecurityCameraMath.Look(yaw, camera.Pitch)
	local bestGain, bestPosition = 0, nil
	for _, player in Players:GetPlayers() do
		if not HealthService.IsStanding(player) then
			continue
		end
		local character, _, root = PlayerService.GetAliveCharacter(player)
		if not character or not root then
			continue
		end
		local head = character:FindFirstChild("Head")
		local aim = if head and head:IsA("BasePart") then head.Position else root.Position
		local distance = (aim - camera.Position).Magnitude
		if distance > VISION.Range + 2 then
			continue
		end
		local context: Perception.SightContext = {
			Distance = distance,
			AngleDegrees = SecurityCameraMath.AngleTo(direction, camera.Position, aim),
			LineOfSight = false,
			Crouching = MovementService.GetMode(player) == Constants.MovementStates.Crouch,
			FlashlightOn = character:GetAttribute(Attr.FlashlightOn) == true,
			Daylight = daylight,
			Lit = inLitArea(root.Position),
			WeatherSight = weatherSight,
		}
		-- the ray is the expensive part: only when the player is inside the cone and range
		if context.AngleDegrees <= VISION.ConeDegrees / 2 and distance <= Perception.SightRange(VISION, context) then
			context.LineOfSight = clearLine(camera.Position, character, aim)
		end
		local gain = Perception.SightGain(VISION, context)
		if gain > bestGain then
			bestGain, bestPosition = gain, root.Position
		end
	end
	return bestGain, bestPosition
end

local function raiseAlarm(camera: Camera, position: Vector3, serverNow: number, now: number)
	local first = serverNow >= camera.AlarmUntil
	camera.AlarmUntil = serverNow + SecurityConfig.AlarmHold
	if first or now >= camera.NextAlert then
		camera.NextAlert = now + SecurityConfig.RealertInterval
		local sent = EnemyService.AlertGroup(SecurityConfig.Group, position, SecurityConfig.AlertRadius)
		if first then
			NetServer.FireAllClients("Notify", { Key = "notify.camera_alarm", Kind = "Warning" })
			print(("[SecurityCameraService] %s raised the alarm, %d guard(s) sent"):format(camera.Model.Name, sent))
		end
	end
end

local function update(dt: number)
	local now = os.clock()
	local serverNow = workspace:GetServerTimeNow()
	local daylight = Perception.Daylight(EnvironmentService.GetClockTime())
	local weatherSight = EnvironmentService.GetWeatherFactor("Sight", 1)
	for _, camera in cameras do
		local gain, position = look(camera, serverNow, daylight, weatherSight)
		camera.Awareness = Perception.UpdateAwareness(camera.Awareness, gain, VISION.DecayPerSecond, dt)
		if camera.Awareness >= 1 and position then
			raiseAlarm(camera, position, serverNow, now)
		end
		setState(camera, SecurityCameraMath.State(camera.Awareness, SecurityConfig.SuspiciousAt,
			serverNow < camera.AlarmUntil))
	end
end

local function switchOff()
	for _, camera in cameras do
		camera.Awareness = 0
		camera.AlarmUntil = 0
		setState(camera, "Off")
	end
end

local function register(instance: Instance)
	if not instance:IsA("Model") or cameras[instance] then
		return
	end
	local model = instance :: Model
	cameras[model] = {
		Model = model,
		Position = model:GetPivot().Position,
		Yaw = numberAttribute(model, Attr.CameraYaw, 0),
		Pitch = numberAttribute(model, Attr.CameraPitch, 0),
		Sweep = numberAttribute(model, Attr.CameraSweep, 0),
		Period = numberAttribute(model, Attr.CameraPeriod, 0),
		Phase = numberAttribute(model, Attr.CameraPhase, 0),
		Awareness = 0,
		State = "Off",
		AlarmUntil = 0,
		NextAlert = 0,
	}
	model:SetAttribute(Attr.CameraState, "Off")
end

--[[ API ------------------------------------------------------------------------------ ]]

function SecurityCameraService.GetCameraCount(): number
	local count = 0
	for _ in cameras do
		count += 1
	end
	return count
end

function SecurityCameraService.Init() end

function SecurityCameraService.Start()
	WorldService.WaitUntilReady()
	CollectionService:GetInstanceAddedSignal(Constants.Tags.SecurityCamera):Connect(register)
	CollectionService:GetInstanceRemovedSignal(Constants.Tags.SecurityCamera):Connect(function(instance)
		cameras[instance :: Model] = nil
	end)
	for _, instance in CollectionService:GetTagged(Constants.Tags.SecurityCamera) do
		register(instance)
	end
	print(("[SecurityCameraService] %d camera(s)"):format(SecurityCameraService.GetCameraCount()))

	local last = os.clock()
	local wasOff = true
	while true do
		task.wait(SecurityConfig.CheckInterval)
		local now = os.clock()
		local dt = math.min(now - last, 1)
		last = now
		if not EnemyService.IsGroupActive(SecurityConfig.Group) then
			if not wasOff then
				wasOff = true
				switchOff()
			end
			continue
		end
		wasOff = false
		if paused() then
			continue -- frozen like the guards: lamps keep their colour, awareness holds
		end
		local ok, err = pcall(update, dt)
		if not ok then
			warn("[SecurityCameraService] update failed: " .. tostring(err))
		end
	end
end

return SecurityCameraService
