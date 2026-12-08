--[[
	EnvironmentController
	Applies the server's clock and weather to Lighting on this client, and runs the
	client-side light effects.

	  Clock:    Workspace ClockTime/ClockStamp/ClockScale (EnvironmentService) are
	            extrapolated with the synchronised server time, so every client shows
	            the same time of day without per-frame network traffic.
	  Lighting: Config/Environment presets sampled by hour, plus weather fog and cloud
	            dimming (blended), plus per-zone fog (Data/Zones FogAdd). Indoors, weather
	            fog is removed. Rain, lightning and thunder: WeatherController.
	  Lights:   NightLight (Light.Enabled at night), NightLamp (part glows at night),
	            FlickerLight (random dropouts near the camera), BlinkLight (synchronised
	            blinking). All tag-driven, so they work with StreamingEnabled: instances
	            register as they stream in and are forgotten when they stream out.
]]

local CollectionService = game:GetService("CollectionService")
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Constants = require(Shared.Constants)
local EnvironmentConfig = require(Shared.Config.Environment)
local EnvironmentMath = require(Shared.Modules.EnvironmentMath)
local Zones = require(Shared.Data.Zones)
local ZoneQuery = require(Shared.Modules.ZoneQuery)

local SettingsController = require(script.Parent.SettingsController)

local EnvironmentController = {}

local Attr = Constants.Attributes
local Tags = Constants.Tags
local Flicker = EnvironmentConfig.Flicker

local player = Players.LocalPlayer
local random = Random.new()

local atmosphere = Lighting:FindFirstChildOfClass("Atmosphere")
local colorCorrection = Lighting:FindFirstChildOfClass("ColorCorrectionEffect")

local isNight: boolean? = nil
local weatherDensity = 0
local weatherHaze = 0
local weatherDim = 0
local zoneFog = 0
local indoorBlend = 0
local accumulator = 0

local nightLights: { [Light]: boolean } = {}
local nightLamps: { [BasePart]: Enum.Material } = {}
local flickerLights: { [Light]: { Base: number, On: boolean, NextSwitch: number } } = {}
local blinkers: { [Instance]: { Material: Enum.Material?, On: boolean?, Seed: number } } = {}

--[[ Clock ----------------------------------------------------------------------------- ]]

local function currentClock(): number
	local base = workspace:GetAttribute(Attr.ClockTime)
	local stamp = workspace:GetAttribute(Attr.ClockStamp)
	local scale = workspace:GetAttribute(Attr.ClockScale)
	if type(base) ~= "number" or type(stamp) ~= "number" or type(scale) ~= "number" then
		return EnvironmentConfig.StartClockTime
	end
	return EnvironmentMath.ClockAt(base, stamp, scale, workspace:GetServerTimeNow())
end

function EnvironmentController.GetClockTime(): number
	return currentClock()
end

--[[ Night lights ---------------------------------------------------------------------- ]]

local function applyNightLight(light: Light)
	light.Enabled = isNight == true
end

local function applyNightLamp(part: BasePart)
	local original = nightLamps[part]
	if original then
		part.Material = if isNight then Enum.Material.Neon else original
	end
end

local function setNight(night: boolean)
	if night == isNight then
		return
	end
	isNight = night
	for light in nightLights do
		applyNightLight(light)
	end
	for part in nightLamps do
		applyNightLamp(part)
	end
end

--[[ Lighting -------------------------------------------------------------------------- ]]

local function updateLighting(dt: number)
	local clock = currentClock()
	Lighting.ClockTime = clock
	setNight(EnvironmentMath.IsNight(clock, EnvironmentConfig.Night.StartHour, EnvironmentConfig.Night.EndHour))

	local preset = EnvironmentMath.Sample(EnvironmentConfig.Presets, clock)

	-- weather and zone fog blend in smoothly
	local weatherName = workspace:GetAttribute(Attr.Weather)
	local weather = EnvironmentConfig.Weather.States[weatherName] or EnvironmentConfig.Weather.States.Clear
	local zone = ZoneQuery.ById(Zones, player:GetAttribute(Attr.Zone) or "")
	local indoors = zone ~= nil and zone.Interior == true
	local weatherAlpha = 1 - math.exp(-dt * 3 / EnvironmentConfig.Weather.BlendSeconds)
	local fastAlpha = 1 - math.exp(-dt * 1.5)
	weatherDensity += (weather.DensityAdd - weatherDensity) * weatherAlpha
	weatherHaze += (weather.HazeAdd - weatherHaze) * weatherAlpha
	weatherDim += ((weather.Dim or 0) - weatherDim) * weatherAlpha
	zoneFog += ((if zone and zone.FogAdd then zone.FogAdd else 0) - zoneFog) * fastAlpha
	indoorBlend += ((if indoors then 1 else 0) - indoorBlend) * fastAlpha

	-- heavy clouds take light away outdoors (the outdoor ambient keeps half of it, so
	-- storms stay navigable)
	Lighting.Brightness = preset.Brightness * (1 - weatherDim)
	Lighting.Ambient = preset.Ambient
	Lighting.OutdoorAmbient = preset.OutdoorAmbient:Lerp(Color3.new(0, 0, 0), weatherDim * 0.5)
	Lighting.ExposureCompensation = preset.Exposure

	if atmosphere then
		local outdoorDensity = preset.Density + weatherDensity + zoneFog
		local indoorDensity = preset.Density * 0.7
		atmosphere.Density = math.clamp(outdoorDensity + (indoorDensity - outdoorDensity) * indoorBlend, 0, 1)
		atmosphere.Haze = math.clamp(preset.Haze + weatherHaze * (1 - indoorBlend), 0, 10)
		atmosphere.Color = preset.AtmosphereColor
		atmosphere.Decay = preset.Decay
	end
	if colorCorrection then
		-- the ECHO signal drains colour and hardens contrast while it lasts
		local value = workspace:GetAttribute(Attr.SignalInterference)
		local signal = if type(value) == "number" then value else 0
		colorCorrection.TintColor = preset.Tint
		colorCorrection.Saturation = preset.Saturation - signal * 0.5
		colorCorrection.Contrast = preset.Contrast + signal * 0.15
	end
end

local function applyPostProcessing()
	local enabled = SettingsController.Get("PostProcessing")
	for _, effect in Lighting:GetChildren() do
		if effect:IsA("PostEffect") then
			effect.Enabled = enabled
		end
	end
end

--[[ Flicker and blink ----------------------------------------------------------------- ]]

local function updateFlicker(now: number)
	local cameraPosition = workspace.CurrentCamera.CFrame.Position
	for light, state in flickerLights do
		local parent = light.Parent
		local position = if parent and parent:IsA("BasePart") then parent.Position
			elseif parent and parent:IsA("Attachment") then parent.WorldPosition
			else nil
		if not position or (position - cameraPosition).Magnitude > Flicker.ActiveDistance then
			if not state.On then
				state.On = true
				light.Brightness = state.Base
			end
		elseif now >= state.NextSwitch then
			state.On = not state.On
			if state.On then
				state.NextSwitch = now + random:NextNumber(Flicker.MinOnTime, Flicker.MaxOnTime)
				light.Brightness = state.Base
			else
				state.NextSwitch = now + random:NextNumber(Flicker.MinOffTime, Flicker.MaxOffTime)
				light.Brightness = state.Base * random:NextNumber(0, 0.15)
			end
		end
	end
end

local function updateBlink(now: number)
	local value = workspace:GetAttribute(Attr.SignalInterference)
	local signal = if type(value) == "number" then value else 0
	for instance, state in blinkers do
		local period = instance:GetAttribute(Attr.BlinkPeriod)
		if type(period) ~= "number" or period <= 0 then
			period = EnvironmentConfig.BlinkPeriod
		end
		local on = (now % period) < period / 2
		if signal > 0 then
			-- the ECHO signal throws every blinking light out of rhythm
			on = math.noise(now * 7, state.Seed) > 0.35 - signal * 0.7
		end
		if on ~= state.On then
			state.On = on
			if instance:IsA("Light") then
				instance.Enabled = on
			elseif instance:IsA("BasePart") then
				instance.Material = if on then state.Material or Enum.Material.Neon else Enum.Material.SmoothPlastic
			end
		end
	end
end

--[[ Tag registration ------------------------------------------------------------------ ]]

local function watchTag(tag: string, added: (Instance) -> (), removed: (Instance) -> ())
	CollectionService:GetInstanceAddedSignal(tag):Connect(added)
	CollectionService:GetInstanceRemovedSignal(tag):Connect(removed)
	for _, instance in CollectionService:GetTagged(tag) do
		added(instance)
	end
end

function EnvironmentController.Start()
	applyPostProcessing()
	SettingsController.Changed:Connect(function(key)
		if key == "PostProcessing" then
			applyPostProcessing()
		end
	end)

	watchTag(Tags.NightLight, function(instance)
		if instance:IsA("Light") then
			nightLights[instance] = true
			applyNightLight(instance)
		end
	end, function(instance)
		nightLights[instance :: Light] = nil
	end)

	watchTag(Tags.NightLamp, function(instance)
		if instance:IsA("BasePart") and not nightLamps[instance] then
			nightLamps[instance] = instance.Material
			applyNightLamp(instance)
		end
	end, function(instance)
		nightLamps[instance :: BasePart] = nil
	end)

	watchTag(Tags.FlickerLight, function(instance)
		if instance:IsA("Light") and not flickerLights[instance] then
			flickerLights[instance] = {
				Base = instance.Brightness,
				On = true,
				NextSwitch = os.clock() + random:NextNumber(Flicker.MinOnTime, Flicker.MaxOnTime),
			}
		end
	end, function(instance)
		flickerLights[instance :: Light] = nil
	end)

	watchTag(Tags.BlinkLight, function(instance)
		if instance:IsA("Light") or instance:IsA("BasePart") then
			blinkers[instance] = {
				Material = if instance:IsA("BasePart") then instance.Material else nil,
				On = nil,
				Seed = random:NextNumber(0, 1000),
			}
		end
	end, function(instance)
		blinkers[instance] = nil
	end)

	updateLighting(1)
	local interval = 1 / EnvironmentConfig.LightingUpdateRate
	RunService.Heartbeat:Connect(function(dt)
		local now = os.clock()
		updateFlicker(now)
		updateBlink(now)
		accumulator += dt
		if accumulator >= interval then
			updateLighting(accumulator)
			accumulator = 0
		end
	end)
end

return EnvironmentController
