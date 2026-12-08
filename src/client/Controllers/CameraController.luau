--[[
	CameraController
	First-person / third-person camera built ON TOP of Roblox's default camera, which
	keeps its input handling (mouse, touch, gamepad), occlusion and zoom.

	  Third person: over-the-shoulder offset (camera space, collision-checked), character
	                turns with the camera, scroll zoom between Min and Max distance.
	  First person: Player.CameraMode = LockFirstPerson, eye pushed slightly forward and
	                (optionally) the player's own body stays visible.
	  Both:         crouch height, sprint FOV, view bobbing, trauma-based shake.

	Render order each frame:
	  Camera - 1  remove last frame's offset, so the default camera never builds on it
	  Camera      Roblox default camera update
	  Camera + 1  this controller: mouse lock, offsets, bobbing, shake, FOV, body parts
	  Camera + 2  FlashlightController aims at the final camera

	Perspective is the "DefaultPerspective" setting; the TogglePerspective key flips it.

	Cinematic mode (SetCinematic): CinematicController owns the camera (cutscenes, main
	menu background). This controller then only manages the mouse cursor and hands the
	camera back to the character afterwards.

	Vehicle mode (SetVehicle, Phase 8a): while seated in a vehicle the shoulder offset,
	crouch height and bobbing fade out, third person zooms further out, and the field of
	view widens with speed. The driver's camera follows the VehicleSeat (Roblox's default
	vehicle camera: it swings in behind the vehicle).
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Constants = require(Shared.Constants)
local CameraConfig = require(Shared.Config.Camera)
local MovementConfig = require(Shared.Config.Movement)
local Signal = require(Shared.Modules.Signal)

local ClientState = require(script.Parent.Parent.Modules.ClientState)
local SettingsController = require(script.Parent.SettingsController)
local InputController = require(script.Parent.InputController)
local MovementController = require(script.Parent.MovementController)

local CameraController = {}

CameraController.PerspectiveChanged = Signal.new() -- ("First" | "Third")

local Attr = Constants.Attributes
local States = Constants.MovementStates
local Third = CameraConfig.ThirdPerson
local Bobbing = CameraConfig.Bobbing
local Shake = CameraConfig.Shake

local player = Players.LocalPlayer
local gameSettings = UserSettings():GetService("UserGameSettings")

local perspective = "Third"
local zoomToken: {}? = nil
local applied = CFrame.identity
local trauma = 0
local bobPhase = 0
local bobWeight = 0
local shoulderBlend = 1
local cameraOffset = Vector3.zero
local fieldOfView = CameraConfig.FOV.Default
local bodyParts: { BasePart } = {}
local cinematic = false
local vehicleSeat: BasePart? = nil -- the seat while riding a vehicle (SetVehicle)
local vehicleDriver = false

local raycastParams = RaycastParams.new()
raycastParams.FilterType = Enum.RaycastFilterType.Exclude
raycastParams.IgnoreWater = true

local function blend(speed: number, dt: number): number
	return 1 - math.exp(-speed * dt)
end

local function isTouchOnly(): boolean
	return UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled
end

local function applyPerspective()
	if perspective == "First" then
		zoomToken = nil
		player.CameraMode = Enum.CameraMode.LockFirstPerson
		return
	end
	player.CameraMode = Enum.CameraMode.Classic
	-- pin the zoom to the default distance for a moment, then allow the normal range
	-- (further out while riding a vehicle)
	local ranges = if vehicleSeat then CameraConfig.Vehicle else Third
	player.CameraMinZoomDistance = ranges.DefaultDistance
	player.CameraMaxZoomDistance = ranges.DefaultDistance
	local token = {}
	zoomToken = token
	task.delay(0.2, function()
		if zoomToken == token then
			player.CameraMinZoomDistance = ranges.MinDistance
			player.CameraMaxZoomDistance = ranges.MaxDistance
		end
	end)
end

function CameraController.GetPerspective(): string
	return perspective
end

function CameraController.SetPerspective(mode: string)
	if mode ~= "First" and mode ~= "Third" then
		return
	end
	if mode == perspective then
		return
	end
	perspective = mode
	applyPerspective()
	CameraController.PerspectiveChanged:Fire(mode)
end

function CameraController.IsCinematic(): boolean
	return cinematic
end

-- true: another controller drives the camera (Scriptable). false: back to the character.
function CameraController.SetCinematic(active: boolean)
	if cinematic == active then
		return
	end
	cinematic = active
	applied = CFrame.identity
	local camera = workspace.CurrentCamera
	if active then
		camera.CameraType = Enum.CameraType.Scriptable
	else
		camera.CameraType = Enum.CameraType.Custom
		local character = player.Character
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		if vehicleDriver and vehicleSeat and vehicleSeat.Parent then
			camera.CameraSubject = vehicleSeat
		elseif humanoid then
			camera.CameraSubject = humanoid
		end
		applyPerspective()
	end
end

-- Adds camera trauma (0..1). Shake strength is trauma squared; it decays over time.
-- Riding a vehicle (seat = the seat sat in) or not (nil). driver: the seat is the
-- VehicleSeat, so the camera follows the vehicle.
function CameraController.SetVehicle(seat: BasePart?, driver: boolean)
	if seat == vehicleSeat and driver == vehicleDriver then
		return
	end
	vehicleSeat = seat
	vehicleDriver = driver and seat ~= nil
	if cinematic then
		return -- SetCinematic(false) restores the subject and perspective later
	end
	local camera = workspace.CurrentCamera
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if vehicleDriver and seat then
		camera.CameraSubject = seat
	elseif humanoid then
		camera.CameraSubject = humanoid
	end
	applyPerspective()
end

function CameraController.IsInVehicle(): boolean
	return vehicleSeat ~= nil
end

function CameraController.Shake(amount: number)
	trauma = math.clamp(trauma + amount, 0, 1)
end

local function collectBodyParts(character: Model)
	table.clear(bodyParts)
	for _, child in character:GetChildren() do
		if child:IsA("BasePart") and child.Name ~= "Head" and child.Name ~= "HumanoidRootPart" then
			table.insert(bodyParts, child)
		end
	end
end

local function onCharacter(character: Model)
	cameraOffset = Vector3.zero
	if not cinematic then
		local humanoid = character:WaitForChild("Humanoid", 10)
		if humanoid and not cinematic then
			workspace.CurrentCamera.CameraSubject = humanoid
		end
	end
	collectBodyParts(character)
	character.ChildAdded:Connect(function()
		collectBodyParts(character)
	end)
	character.ChildRemoved:Connect(function()
		collectBodyParts(character)
	end)
end

local function beforeCamera()
	if cinematic then
		applied = CFrame.identity
		return
	end
	if applied ~= CFrame.identity then
		local camera = workspace.CurrentCamera
		camera.CFrame = camera.CFrame * applied:Inverse()
		applied = CFrame.identity
	end
end

local function afterCamera(dt: number)
	local camera = workspace.CurrentCamera
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?

	-- cursor / mouse lock (overrides what the default camera set this frame)
	if ClientState.IsBlocked("Cursor") then
		UserInputService.MouseBehavior = Enum.MouseBehavior.Default
		UserInputService.MouseIconEnabled = true
	elseif cinematic then
		UserInputService.MouseBehavior = Enum.MouseBehavior.Default
		UserInputService.MouseIconEnabled = false
	elseif not isTouchOnly() then
		UserInputService.MouseBehavior = Enum.MouseBehavior.LockCenter
		UserInputService.MouseIconEnabled = false
		gameSettings.RotationType = Enum.RotationType.CameraRelative
	end

	if cinematic then
		return -- CinematicController sets CFrame and FieldOfView
	end

	local mode = MovementController.GetMode()
	local riding = vehicleSeat ~= nil

	-- crouch height and first-person eye position (applied by the default camera)
	if humanoid then
		local target = Vector3.new(
			0,
			if mode == States.Crouch and not riding then MovementConfig.Crouch.CameraOffsetY else 0,
			if perspective == "First" then CameraConfig.FirstPerson.ForwardOffset else 0
		)
		cameraOffset = cameraOffset:Lerp(target, blend(CameraConfig.OffsetBlendSpeed, dt))
		humanoid.CameraOffset = cameraOffset
	end

	-- over-the-shoulder offset, shortened if it would push the camera into a wall
	local shoulderTarget = if perspective == "Third" and not riding then 1 else 0
	shoulderBlend += (shoulderTarget - shoulderBlend) * blend(CameraConfig.OffsetBlendSpeed, dt)
	local offset = Vector3.zero
	if shoulderBlend > 0.01 and character then
		offset = Third.ShoulderOffset * shoulderBlend
		local worldOffset = camera.CFrame:VectorToWorldSpace(offset)
		local distance = worldOffset.Magnitude
		if distance > 0.01 then
			raycastParams.FilterDescendantsInstances = { character }
			local hit = workspace:Raycast(camera.CFrame.Position,
				worldOffset.Unit * (distance + Third.ShoulderCollisionPadding), raycastParams)
			if hit then
				local allowed = math.max(0, hit.Distance - Third.ShoulderCollisionPadding)
				offset *= allowed / distance
			end
		end
	end

	-- view bobbing
	local speed = 0
	if root then
		local velocity = root.AssemblyLinearVelocity
		speed = Vector3.new(velocity.X, 0, velocity.Z).Magnitude
	end
	local grounded = humanoid ~= nil and humanoid.FloorMaterial ~= Enum.Material.Air
	local bobbing = SettingsController.Get("ViewBobbing") and grounded and speed > 1 and not riding
	bobWeight += ((if bobbing then 1 else 0) - bobWeight) * blend(8, dt)
	local amplitude = if mode == States.Sprint then Bobbing.SprintAmplitude else Bobbing.WalkAmplitude
	if mode == States.Crouch then
		amplitude *= Bobbing.CrouchMultiplier
	end
	if perspective == "Third" then
		amplitude *= 0.4
	end
	bobPhase += dt * (speed / MovementConfig.WalkSpeed) * Bobbing.Frequency * math.pi
	amplitude *= bobWeight
	local bobOffset = Vector3.new(math.sin(bobPhase) * amplitude * 0.6, math.sin(bobPhase * 2) * amplitude, 0)
	local bobRoll = math.sin(bobPhase) * amplitude * 0.25

	-- trauma shake (the ECHO signal keeps a low tremor going while it lasts)
	trauma = math.max(0, trauma - Shake.Decay * dt)
	local signal = workspace:GetAttribute(Attr.SignalInterference)
	if type(signal) == "number" and signal > 0 then
		trauma = math.max(trauma, signal * 0.4)
	end
	local shakeOffset = Vector3.zero
	local pitch, yaw, roll = 0, 0, 0
	if trauma > 0 and SettingsController.Get("CameraShake") then
		local strength = trauma * trauma
		local t = os.clock() * Shake.Frequency
		pitch = math.rad(Shake.MaxPitch) * strength * math.noise(t, 1.3)
		yaw = math.rad(Shake.MaxYaw) * strength * math.noise(t, 7.1)
		roll = math.rad(Shake.MaxRoll) * strength * math.noise(t, 13.7)
		shakeOffset = Vector3.new(math.noise(t, 21.3), math.noise(t, 31.1), 0) * Shake.MaxOffset * strength
	end

	local delta = CFrame.new(offset + bobOffset + shakeOffset) * CFrame.Angles(pitch, yaw, roll + bobRoll)
	camera.CFrame = camera.CFrame * delta
	applied = delta

	-- field of view
	local targetFov = SettingsController.Get("FieldOfView")
	if riding then
		targetFov += CameraConfig.Vehicle.FovBoost * math.clamp(speed / CameraConfig.Vehicle.FovBoostSpeed, 0, 1)
	elseif mode == States.Sprint and speed > MovementConfig.MovingSpeedThreshold then
		targetFov += CameraConfig.FOV.SprintBoost
	end
	fieldOfView += (targetFov - fieldOfView) * blend(CameraConfig.FOV.BlendSpeed, dt)
	camera.FieldOfView = fieldOfView

	-- own body in first person (the default camera hid it this frame)
	if perspective == "First" and SettingsController.Get("ShowBodyInFirstPerson") then
		for _, part in bodyParts do
			part.LocalTransparencyModifier = 0
		end
	end
end

function CameraController.Start()
	UserInputService.MouseDeltaSensitivity = SettingsController.Get("CameraSensitivity")
	fieldOfView = SettingsController.Get("FieldOfView")
	perspective = SettingsController.Get("DefaultPerspective")
	applyPerspective()

	SettingsController.Changed:Connect(function(key, value)
		if key == "CameraSensitivity" then
			UserInputService.MouseDeltaSensitivity = value
		elseif key == "DefaultPerspective" then
			CameraController.SetPerspective(value)
		end
	end)
	InputController.Bind("TogglePerspective", function(state)
		if state == Enum.UserInputState.Begin then
			SettingsController.Set("DefaultPerspective", if perspective == "First" then "Third" else "First")
		end
	end)

	RunService:BindToRenderStep("BlackwoodCameraBefore", Enum.RenderPriority.Camera.Value - 1, beforeCamera)
	RunService:BindToRenderStep("BlackwoodCameraAfter", Enum.RenderPriority.Camera.Value + 1, afterCamera)

	player.CharacterAdded:Connect(onCharacter)
	if player.Character then
		onCharacter(player.Character)
	end
end

return CameraController
