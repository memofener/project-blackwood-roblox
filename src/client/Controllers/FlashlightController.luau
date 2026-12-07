--[[
	FlashlightController
	The server owns every flashlight (SpotLight in Head.FlashlightAttachment, on/off,
	battery). This controller only handles presentation:

	  - toggle input -> ToggleFlashlight request (the server decides; batteries may be dead)
	  - aims the LOCAL beam every frame at what the camera centre looks at
	  - reports the aim direction (<= 10 Hz, only while the light is on and only when it
	    changed noticeably) so other players see where your beam points
	  - aims REMOTE beams from their "LookVector" attribute, smoothed, within range
	  - low-battery flicker (from the replicated battery attribute) and the shadow setting

	Attachment orientation changes made here are local visuals; they never replicate.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Constants = require(Shared.Constants)
local FlashlightConfig = require(Shared.Config.Flashlight)
local GameConfig = require(Shared.Config.Game)

local Client = script.Parent.Parent
local NetClient = require(Client.Net.NetClient)
local ClientState = require(Client.Modules.ClientState)
local SettingsController = require(script.Parent.SettingsController)
local InputController = require(script.Parent.InputController)
local AudioController = require(script.Parent.AudioController)

local FlashlightController = {}

local Attr = Constants.Attributes
local Names = Constants.Names
local Look = FlashlightConfig.Look
local Battery = FlashlightConfig.Battery

local player = Players.LocalPlayer
local lastToggle = 0
local lastReportAt = 0
local lastReported: Vector3? = nil
local remoteDirections: { [Attachment]: Vector3 } = {}
local shadowsEnabled = true

local raycastParams = RaycastParams.new()
raycastParams.FilterType = Enum.RaycastFilterType.Exclude
raycastParams.IgnoreWater = true

local function findFlashlight(character: Model?): (Attachment?, SpotLight?)
	local head = character and character:FindFirstChild("Head")
	local attachment = head and head:FindFirstChild(Names.FlashlightAttachment)
	if not attachment or not attachment:IsA("Attachment") then
		return nil, nil
	end
	local light = attachment:FindFirstChild(Names.FlashlightLight)
	return attachment, if light and light:IsA("SpotLight") then light else nil
end

--[[ Diagnostics (Studio only, Config/Game Debug.TraceFlashlight) ------------------------- ]]

local tracing = RunService:IsStudio() and GameConfig.Debug.TraceFlashlight == true

local function trace(message: string)
	if tracing then
		print("[Flashlight] " .. message)
	end
end

local function describeLight(character: Model?): string
	local attachment, light = findFlashlight(character)
	if not character then
		return "no character"
	elseif not attachment then
		return "no FlashlightAttachment in the Head"
	elseif not light then
		return "no SpotLight in the attachment"
	end
	return ("SpotLight enabled=%s brightness=%.2f range=%.0f angle=%.0f shadows=%s aim=%s"):format(
		tostring(light.Enabled), light.Brightness, light.Range, light.Angle, tostring(light.Shadows),
		tostring(attachment.WorldCFrame.LookVector))
end

local function startTracing()
	local keys = {}
	for _, keyCode in InputController.GetBindings().Flashlight.Keyboard or {} do
		keys[keyCode] = true
	end
	-- (InputBegan's gameProcessed flag is always true here: ContextActionService owns the key)
	UserInputService.InputBegan:Connect(function(input)
		if not keys[input.KeyCode] then
			return
		end
		local reasons = ClientState.GetReasons("Gameplay")
		if UserInputService:GetFocusedTextBox() then
			trace("key pressed while typing in a text box: ignored")
		elseif InputController.IsGameplayEnabled() then
			trace("key pressed: game input enabled")
		else
			trace("key pressed, but game input is BLOCKED by: " .. table.concat(reasons, ", "))
		end
	end)
	local function watch(character: Model)
		character:GetAttributeChangedSignal(Attr.FlashlightOn):Connect(function()
			task.wait() -- let the light's own properties replicate as well
			trace(("server says %s; %s"):format(
				if character:GetAttribute(Attr.FlashlightOn) == true then "ON" else "off", describeLight(character)))
		end)
		task.delay(3, function()
			if character.Parent then
				trace("character ready; " .. describeLight(character))
			end
		end)
	end
	player.CharacterAdded:Connect(watch)
	if player.Character then
		watch(player.Character)
	end
end

-- Keeps a direction away from straight up/down so CFrame.lookAt stays well defined.
local function safeDirection(direction: Vector3): Vector3
	if direction.Magnitude < 1e-3 then
		return Vector3.new(0, 0, -1)
	end
	local unit = direction.Unit
	if math.abs(unit.Y) > 0.985 then
		local flat = Vector3.new(unit.X, 0, unit.Z)
		if flat.Magnitude < 1e-3 then
			flat = Vector3.new(0, 0, -1)
		end
		unit = (flat.Unit * 0.17 + Vector3.new(0, math.sign(unit.Y) * 0.985, 0)).Unit
	end
	return unit
end

local function aim(attachment: Attachment, direction: Vector3)
	local origin = attachment.WorldPosition
	attachment.WorldCFrame = CFrame.lookAt(origin, origin + direction)
end

local function updateBrightness(light: SpotLight, owner: Player, now: number)
	local base = light:GetAttribute(Attr.BaseBrightness)
	if type(base) ~= "number" then
		return
	end
	local battery = owner:GetAttribute(Attr.FlashlightBattery)
	local brightness = base
	if type(battery) == "number" and battery < Battery.LowThreshold then
		-- dying batteries: random dips, more frequent the emptier they are
		local weakness = 1 - battery / Battery.LowThreshold
		local noise = math.noise(now * 9, owner.UserId % 1000 + 0.5)
		if noise > 0.45 - weakness * 0.5 then
			brightness = base * 0.12
		else
			brightness = base * (0.75 + 0.25 * (1 - weakness))
		end
	end
	-- the ECHO signal (Chapter 1 event) makes every flashlight stutter
	local signal = workspace:GetAttribute(Attr.SignalInterference)
	if type(signal) == "number" and signal > 0 then
		local noise = math.noise(now * 14, owner.UserId % 997 + 0.25)
		if noise > 0.5 - signal * 0.6 then
			brightness *= 0.08
		end
	end
	if math.abs(light.Brightness - brightness) > 0.01 then
		light.Brightness = brightness
	end
	if light.Shadows ~= shadowsEnabled then
		light.Shadows = shadowsEnabled
	end
end

local function updateLocal(now: number)
	local character = player.Character
	local attachment, light = findFlashlight(character)
	if not attachment or not character then
		return
	end
	local camera = workspace.CurrentCamera
	local origin = camera.CFrame.Position
	local look = camera.CFrame.LookVector
	raycastParams.FilterDescendantsInstances = { character }
	local hit = workspace:Raycast(origin, look * Look.AimRayLength, raycastParams)
	local target = if hit then hit.Position else origin + look * Look.AimRayLength
	local direction = safeDirection(target - attachment.WorldPosition)
	aim(attachment, direction)

	if light then
		updateBrightness(light, player, now)
	end

	-- report the aim direction while the light is on
	if character:GetAttribute(Attr.FlashlightOn) ~= true then
		lastReported = nil
		return
	end
	if now - lastReportAt < 1 / Look.ReportRate then
		return
	end
	local previous = lastReported
	if previous then
		local angle = math.deg(math.acos(math.clamp(previous:Dot(direction), -1, 1)))
		if angle < Look.MinAngleDelta then
			return
		end
	end
	lastReportAt = now
	lastReported = direction
	NetClient.Fire("ReportLook", direction)
end

local function updateRemote(dt: number, now: number)
	local cameraPosition = workspace.CurrentCamera.CFrame.Position
	local alpha = 1 - math.exp(-Look.RemoteBlendSpeed * dt)
	for _, other in Players:GetPlayers() do
		if other ~= player then
			local character = other.Character
			local attachment, light = findFlashlight(character)
			if attachment and character and light and light.Enabled then
				local distance = (attachment.WorldPosition - cameraPosition).Magnitude
				if distance <= Look.RemoteUpdateDistance then
					local target = character:GetAttribute(Attr.LookVector)
					if typeof(target) ~= "Vector3" then
						local head = attachment.Parent :: BasePart
						target = head.CFrame.LookVector
					end
					local current = remoteDirections[attachment] or target
					local blended = safeDirection(current:Lerp(target, alpha))
					remoteDirections[attachment] = blended
					aim(attachment, blended)
					updateBrightness(light, other, now)
				end
			end
		end
	end
	-- forget attachments of characters that are gone
	for attachment in remoteDirections do
		if not attachment.Parent then
			remoteDirections[attachment] = nil
		end
	end
end

function FlashlightController.Start()
	shadowsEnabled = SettingsController.Get("FlashlightShadows")
	SettingsController.Changed:Connect(function(key, value)
		if key == "FlashlightShadows" then
			shadowsEnabled = value
		end
	end)

	InputController.Bind("Flashlight", function(state)
		if state ~= Enum.UserInputState.Begin then
			return
		end
		local now = os.clock()
		if now - lastToggle < FlashlightConfig.ToggleCooldown then
			return
		end
		lastToggle = now
		AudioController.Play("FlashlightClick")
		NetClient.Fire("ToggleFlashlight")
		trace("toggle request sent to the server")
	end)
	if tracing then
		startTracing()
	end

	RunService:BindToRenderStep("BlackwoodFlashlight", Enum.RenderPriority.Camera.Value + 2, function(dt)
		local now = os.clock()
		updateLocal(now)
		updateRemote(dt, now)
	end)
end

return FlashlightController
