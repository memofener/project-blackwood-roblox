--[[
	WeatherController
	Rain, lightning flashes and thunder on this client (Phase 8a). Fog and cloud dimming
	stay in EnvironmentController; both read the same Workspace "Weather" attribute.

	  Rain:      one ParticleEmitter in a flat, invisible box that follows the camera
	             (placed slightly ahead of it, so driving does not outrun the rain). It
	             stops indoors (interior zones) and under a roof (a ray straight up from
	             the camera). Intensity blends with the weather like the fog does.
	             PLACEHOLDER: the streaks use the engine's default particle texture
	             (Config/Environment Weather.Rain.Texture, docs/ASSETS.md).
	  Lightning: the server publishes LightningPosition / LightningAt. Every client
	             flashes at the same moment and plays thunder after the sound delay for
	             its own distance (Shared/Modules/WeatherMath). The flash is a
	             ColorCorrectionEffect of its own under the camera, so it never fights
	             EnvironmentController over Lighting.
	  Sounds:    the Rain loop and ThunderNear / ThunderFar (Config/Audio, empty slots
	             for now: the code runs, nothing is heard).

	Settings: "RainEffects" (rain particles) and "LightningFlashes" (the flash; thunder
	still plays) are in the Graphics page.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Constants = require(Shared.Constants)
local EnvironmentConfig = require(Shared.Config.Environment)
local Zones = require(Shared.Data.Zones)
local WeatherMath = require(Shared.Modules.WeatherMath)
local ZoneQuery = require(Shared.Modules.ZoneQuery)

local AudioController = require(script.Parent.AudioController)
local CameraController = require(script.Parent.CameraController)
local SettingsController = require(script.Parent.SettingsController)

local WeatherController = {}

local Attr = Constants.Attributes
local Weather = EnvironmentConfig.Weather
local Rain = Weather.Rain
local Lightning = Weather.Lightning
local Thunder = Weather.Thunder

local STALE_STRIKE = 3 -- seconds: an older strike (e.g. seen on joining) is ignored
local NEAR_SHAKE_DISTANCE = 160
local WIND_DIRECTION = Vector3.new(1, 0, 0.35).Unit

local player = Players.LocalPlayer

local rainIntensity = 0
local wind = 0
local covered = false
local coveredBlend = 0
local nextRoofCheck = 0
local lastCameraPosition: Vector3? = nil
local cameraVelocity = Vector3.zero
local flashStartedAt: number? = nil -- os.clock() of the strike on this client
local flashIndoors = false

local emitterPart: Part
local emitter: ParticleEmitter
local flash: ColorCorrectionEffect
local rainSound: Sound? = nil
local rainVolume = 0

local roofParams = RaycastParams.new()
roofParams.FilterType = Enum.RaycastFilterType.Exclude
roofParams.IgnoreWater = true
roofParams.RespectCanCollide = true -- leaves and decoration do not keep the rain off

local function currentState()
	return Weather.States[workspace:GetAttribute(Attr.Weather)] or Weather.States.Clear
end

local function isIndoors(): boolean
	local zone = ZoneQuery.ById(Zones, player:GetAttribute(Attr.Zone) or "")
	return zone ~= nil and zone.Interior == true
end

local function checkRoof(cameraPosition: Vector3): boolean
	local exclude: { Instance } = { emitterPart }
	if player.Character then
		table.insert(exclude, player.Character)
	end
	roofParams.FilterDescendantsInstances = exclude
	return workspace:Raycast(cameraPosition, Vector3.new(0, Rain.RoofCheckHeight, 0), roofParams) ~= nil
end

local function createEmitter()
	emitterPart = Instance.new("Part")
	emitterPart.Name = "RainEmitter"
	emitterPart.Anchored = true
	emitterPart.CanCollide = false
	emitterPart.CanQuery = false
	emitterPart.CanTouch = false
	emitterPart.CastShadow = false
	emitterPart.Transparency = 1
	emitterPart.Size = Vector3.new(Rain.AreaSize, 1, Rain.AreaSize)

	emitter = Instance.new("ParticleEmitter")
	emitter.Name = "Rain"
	emitter.Texture = Rain.Texture
	emitter.Rate = 0
	emitter.Lifetime = NumberRange.new(0.55, 0.75)
	emitter.Speed = NumberRange.new(Rain.FallSpeed * 0.9, Rain.FallSpeed * 1.1)
	emitter.EmissionDirection = Enum.NormalId.Bottom
	emitter.SpreadAngle = Vector2.new(2, 2)
	emitter.Shape = Enum.ParticleEmitterShape.Box
	emitter.ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume
	emitter.Orientation = Enum.ParticleOrientation.VelocityParallel
	emitter.Size = NumberSequence.new(0.09)
	emitter.Squash = NumberSequence.new(2.5) -- stretched along the fall: streaks
	emitter.Transparency = NumberSequence.new(0.55)
	emitter.Color = ColorSequence.new(Color3.fromRGB(190, 200, 215))
	emitter.LightInfluence = 0.7
	emitter.LightEmission = 0.05
	emitter.LockedToPart = false
	emitter.Parent = emitterPart

	flash = Instance.new("ColorCorrectionEffect")
	flash.Name = "LightningFlash"
	flash.Brightness = 0
	flash.Enabled = true
end

-- The camera can be replaced (e.g. after a respawn): keep the effects parented to it.
local function attachToCamera()
	local camera = workspace.CurrentCamera
	if camera then
		emitterPart.Parent = camera
		flash.Parent = camera
	end
end

--[[ Lightning ------------------------------------------------------------------------ ]]

local function onStrike()
	local at = workspace:GetAttribute(Attr.LightningAt)
	local position = workspace:GetAttribute(Attr.LightningPosition)
	if type(at) ~= "number" or typeof(position) ~= "Vector3" then
		return
	end
	local age = workspace:GetServerTimeNow() - at
	if age < 0 or age > STALE_STRIKE then
		return
	end
	local camera = workspace.CurrentCamera
	if not camera then
		return
	end
	local listener = camera.CFrame.Position
	local distance = Vector3.new(position.X - listener.X, 0, position.Z - listener.Z).Magnitude

	flashStartedAt = os.clock() - age
	flashIndoors = covered or isIndoors()

	task.delay(math.max(0, WeatherMath.ThunderDelay(distance, Thunder) - age), function()
		local volume = WeatherMath.ThunderVolume(distance, Thunder)
		if volume > 0 then
			AudioController.Play(WeatherMath.ThunderSound(distance, Thunder), nil, volume)
		end
		if distance < NEAR_SHAKE_DISTANCE then
			CameraController.Shake(0.35)
		end
	end)
end

--[[ Frame update --------------------------------------------------------------------- ]]

local function update(dt: number)
	local camera = workspace.CurrentCamera
	if not camera then
		return
	end
	if emitterPart.Parent ~= camera then
		attachToCamera()
	end
	local cameraPosition = camera.CFrame.Position

	-- camera speed (smoothed), so the rain area can be placed ahead of a moving camera
	if lastCameraPosition and dt > 0 then
		local velocity = (cameraPosition - lastCameraPosition) / dt
		if velocity.Magnitude > 400 then
			velocity = Vector3.zero -- a cut or teleport, not movement
		end
		cameraVelocity = cameraVelocity:Lerp(velocity, math.min(1, dt * 4))
	end
	lastCameraPosition = cameraPosition

	-- intensity and wind blend like the fog (EnvironmentController)
	local state = currentState()
	local alpha = 1 - math.exp(-dt * 3 / Weather.BlendSeconds)
	rainIntensity += ((state.Rain or 0) - rainIntensity) * alpha
	wind += ((state.Wind or 0) - wind) * alpha

	local now = os.clock()
	if now >= nextRoofCheck then
		nextRoofCheck = now + Rain.RoofCheckInterval
		covered = isIndoors() or (rainIntensity > 0.01 and checkRoof(cameraPosition))
	end
	coveredBlend += ((if covered then 1 else 0) - coveredBlend) * math.min(1, dt * 4)

	-- rain particles
	local lead = Vector3.new(cameraVelocity.X, 0, cameraVelocity.Z) * Rain.Lead
	emitterPart.CFrame = CFrame.new(cameraPosition + lead + Vector3.new(0, Rain.Height, 0))
	local particles = SettingsController.Get("RainEffects") ~= false
	emitter.Rate = if particles then WeatherMath.RainRate(rainIntensity, covered, Rain.MaxRate) else 0
	emitter.Acceleration = WIND_DIRECTION * wind

	-- rain loop: quieter under a roof
	if rainSound then
		local share = 1 - coveredBlend * (1 - Rain.IndoorVolume)
		rainSound.Volume = rainVolume * math.clamp(rainIntensity, 0, 1) * share
	end

	-- lightning flash
	local brightness = 0
	if flashStartedAt and SettingsController.Get("LightningFlashes") ~= false then
		local strength = WeatherMath.FlashCurve(now - flashStartedAt, Lightning.FlashDuration)
		if strength <= 0 and now - flashStartedAt > Lightning.FlashDuration then
			flashStartedAt = nil
		end
		brightness = strength * Lightning.FlashBrightness * (if flashIndoors then Lightning.IndoorFlash else 1)
	end
	flash.Brightness = brightness
end

function WeatherController.Init()
	createEmitter()
end

function WeatherController.Start()
	attachToCamera()
	workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(attachToCamera)
	rainSound, rainVolume = AudioController.CreateLoop("Rain")
	workspace:GetAttributeChangedSignal(Attr.LightningAt):Connect(onStrike)
	RunService.RenderStepped:Connect(update)
end

return WeatherController
