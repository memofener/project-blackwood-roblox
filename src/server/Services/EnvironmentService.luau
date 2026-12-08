--[[
	EnvironmentService
	Authoritative clock and weather. Publishes compact state as Workspace attributes:
	  ClockTime / ClockStamp / ClockScale  - clients extrapolate the clock smoothly
	  Weather                              - current weather state name
	  LightningPosition / LightningAt      - the latest lightning strike (Phase 8)

	Clients (EnvironmentController, WeatherController) turn this into Lighting, rain,
	flashes and thunder locally, which keeps network traffic near zero and allows
	per-player visual effects on top. Story code can freeze or jump the clock (SetClock)
	for scripted scenes, and every player stays in sync.

	Weather changes on its own (weighted, Config/Environment Weather) unless story code
	locks it (LockWeather). Guards read the blended Sight / Hearing factors
	(GetWeatherFactor), so rain and storms make sneaking easier while they last.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Constants = require(Shared.Constants)
local EnvironmentConfig = require(Shared.Config.Environment)
local GameConfig = require(Shared.Config.Game)
local EnvironmentMath = require(Shared.Modules.EnvironmentMath)
local Signal = require(Shared.Modules.Signal)
local WeatherMath = require(Shared.Modules.WeatherMath)

local Attr = Constants.Attributes

local EnvironmentService = {}

EnvironmentService.WeatherChanged = Signal.new() -- (newState, oldState)

local baseClock = EnvironmentConfig.StartClockTime
local baseStamp = 0
local scale = 0
local WeatherConfig = EnvironmentConfig.Weather

local weather = WeatherConfig.Initial
local previousWeather: string? = nil
local weatherChangedAt = -math.huge
local weatherLocked = false
local random = Random.new()

local function normalScale(): number
	if EnvironmentConfig.FreezeTime then
		return 0
	end
	return 24 / (EnvironmentConfig.DayLengthMinutes * 60)
end

-- Studio only (Config/Game Debug.ForceDaylight): the published clock stands at 13:00.
local DEBUG_DAYLIGHT_HOUR = 13
local function daylightForced(): boolean
	return RunService:IsStudio() and GameConfig.Debug.ForceDaylight == true
end

local function publishClock()
	local forced = daylightForced()
	workspace:SetAttribute(Attr.ClockTime, if forced then DEBUG_DAYLIGHT_HOUR else baseClock)
	workspace:SetAttribute(Attr.ClockStamp, baseStamp)
	workspace:SetAttribute(Attr.ClockScale, if forced then 0 else scale)
end

function EnvironmentService.GetClockTime(): number
	if daylightForced() then
		return DEBUG_DAYLIGHT_HOUR
	end
	return EnvironmentMath.ClockAt(baseClock, baseStamp, scale, workspace:GetServerTimeNow())
end

function EnvironmentService.IsNight(): boolean
	local night = EnvironmentConfig.Night
	return EnvironmentMath.IsNight(EnvironmentService.GetClockTime(), night.StartHour, night.EndHour)
end

-- Sets the clock. frozen = true stops time (scripted scenes); false/nil resumes the cycle.
function EnvironmentService.SetClock(hour: number, frozen: boolean?)
	baseClock = hour % 24
	baseStamp = workspace:GetServerTimeNow()
	scale = if frozen then 0 else normalScale()
	publishClock()
end

function EnvironmentService.GetWeather(): string
	return weather
end

function EnvironmentService.SetWeather(state: string)
	assert(WeatherConfig.States[state], ("unknown weather '%s'"):format(tostring(state)))
	if state == weather then
		return
	end
	local old = weather
	previousWeather = old
	weatherChangedAt = os.clock()
	weather = state
	workspace:SetAttribute(Attr.Weather, state)
	EnvironmentService.WeatherChanged:Fire(state, old)
end

-- Story scenes (and the Studio shortcut Debug.ForceWeather) hold the weather: with a
-- state it is set and stays; nil hands the weather back to the random cycle.
function EnvironmentService.LockWeather(state: string?)
	weatherLocked = state ~= nil
	if state then
		EnvironmentService.SetWeather(state)
	end
end

function EnvironmentService.IsWeatherLocked(): boolean
	return weatherLocked
end

-- A numeric weather field (Sight, Hearing, Rain, ...) blended across the last change,
-- exactly as the clients blend the visuals.
function EnvironmentService.GetWeatherFactor(key: string, fallback: number): number
	return WeatherMath.Factor(WeatherConfig.States, previousWeather, weather, key,
		os.clock() - weatherChangedAt, WeatherConfig.BlendSeconds, fallback)
end

--[[ Lightning ------------------------------------------------------------------------ ]]

-- A strike somewhere around a random player who is in the game (nil: nobody is).
local function strikePosition(): Vector3?
	local candidates = {}
	for _, player in Players:GetPlayers() do
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		if player:GetAttribute(Attr.InGame) == true and root and root:IsA("BasePart") then
			table.insert(candidates, root.Position)
		end
	end
	if #candidates == 0 then
		return nil
	end
	local center = candidates[random:NextInteger(1, #candidates)]
	local offset = WeatherMath.StrikeOffset(WeatherConfig.Lightning, random:NextNumber(), random:NextNumber())
	return Vector3.new(center.X + offset.X, 0, center.Z + offset.Z)
end

local function lightningLoop()
	local lightning = WeatherConfig.Lightning
	while true do
		task.wait(WeatherMath.NextStrikeDelay(lightning, random:NextNumber()))
		local state = WeatherConfig.States[weather]
		-- no strikes during the first moments of a storm: the clouds blend in first
		local settled = os.clock() - weatherChangedAt > WeatherConfig.BlendSeconds * 0.5
		if state and state.Lightning == true and settled then
			local position = strikePosition()
			if position then
				workspace:SetAttribute(Attr.LightningPosition, position)
				workspace:SetAttribute(Attr.LightningAt, workspace:GetServerTimeNow())
			end
		end
	end
end

function EnvironmentService.Init()
	baseStamp = workspace:GetServerTimeNow()
	scale = normalScale()
	publishClock()
	-- Studio only: a fixed weather for testing (Config/Game Debug.ForceWeather)
	local forced = GameConfig.Debug.ForceWeather
	if RunService:IsStudio() and type(forced) == "string" then
		if WeatherConfig.States[forced] then
			weather = forced
			weatherLocked = true
		else
			warn(("[EnvironmentService] Debug.ForceWeather: unknown weather '%s'"):format(forced))
		end
	end
	workspace:SetAttribute(Attr.Weather, weather)
end

function EnvironmentService.Start()
	-- Periodically re-base the clock so clients that drifted (or just joined) resync.
	task.spawn(function()
		while true do
			task.wait(EnvironmentConfig.ClockSyncInterval)
			baseClock = EnvironmentService.GetClockTime()
			baseStamp = workspace:GetServerTimeNow()
			publishClock()
		end
	end)

	task.spawn(function()
		while true do
			task.wait(WeatherMath.Duration(WeatherConfig.States, WeatherConfig, weather, random:NextNumber()))
			if not weatherLocked then
				EnvironmentService.SetWeather(WeatherMath.PickNext(WeatherConfig.States, weather, random:NextNumber()))
			end
		end
	end)
	task.spawn(lightningLoop)
end

return EnvironmentService
