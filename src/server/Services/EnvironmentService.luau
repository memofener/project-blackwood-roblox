--[[
	EnvironmentService
	Authoritative clock and weather. Publishes compact state as Workspace attributes:
	  ClockTime / ClockStamp / ClockScale  - clients extrapolate the clock smoothly
	  Weather                              - current weather state name

	Clients (EnvironmentController) turn this into Lighting locally, which keeps network
	traffic near zero and allows per-player visual effects on top. Story code can freeze
	or jump the clock (SetClock) for scripted scenes, and every player stays in sync.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Constants = require(Shared.Constants)
local EnvironmentConfig = require(Shared.Config.Environment)
local GameConfig = require(Shared.Config.Game)
local EnvironmentMath = require(Shared.Modules.EnvironmentMath)
local Signal = require(Shared.Modules.Signal)

local Attr = Constants.Attributes

local EnvironmentService = {}

EnvironmentService.WeatherChanged = Signal.new() -- (newState, oldState)

local baseClock = EnvironmentConfig.StartClockTime
local baseStamp = 0
local scale = 0
local weather = EnvironmentConfig.Weather.Initial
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
	assert(EnvironmentConfig.Weather.States[state], ("unknown weather '%s'"):format(tostring(state)))
	if state == weather then
		return
	end
	local old = weather
	weather = state
	workspace:SetAttribute(Attr.Weather, state)
	EnvironmentService.WeatherChanged:Fire(state, old)
end

local function pickNextWeather(): string
	local states = EnvironmentConfig.Weather.States
	local total = 0
	for name, data in states do
		if name ~= weather then
			total += data.Weight
		end
	end
	local roll = random:NextNumber(0, total)
	for name, data in states do
		if name ~= weather then
			roll -= data.Weight
			if roll <= 0 then
				return name
			end
		end
	end
	return weather
end

function EnvironmentService.Init()
	baseStamp = workspace:GetServerTimeNow()
	scale = normalScale()
	publishClock()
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
		local weatherConfig = EnvironmentConfig.Weather
		while true do
			task.wait(random:NextNumber(weatherConfig.MinDuration, weatherConfig.MaxDuration))
			EnvironmentService.SetWeather(pickNextWeather())
		end
	end)
end

return EnvironmentService
