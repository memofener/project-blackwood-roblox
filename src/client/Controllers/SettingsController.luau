--[[
	SettingsController
	Owns the player's live settings (Shared/Config/Settings). Other controllers read
	values with Get and react to Changed.

	Saving (Phase 7): the server keeps the settings in the player's data (DataService).
	When the data is loaded it sends them (SaveDataSync; asked for again with
	RequestSaveData in case the first message came too early) and they go through Set
	like any change. Every change the player makes is sent back (SaveSettings) a moment
	after the last one, so dragging a slider sends one message, not hundreds. A setting the
	player changed before the saved ones arrived is kept, not overwritten.
	Values are checked by SaveData.CheckSetting, the same rule the server uses.

	It also applies the Language setting (Shared/Localization): "de" (default), "en", or
	"Auto" = the player's Roblox language when it is supported, otherwise English.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local SaveConfig = require(Shared.Config.Save)
local SettingsConfig = require(Shared.Config.Settings)
local Localization = require(Shared.Localization)
local SaveData = require(Shared.Modules.SaveData)
local Signal = require(Shared.Modules.Signal)

local NetClient = require(script.Parent.Parent.Net.NetClient)

local SettingsController = {}

SettingsController.Changed = Signal.new() -- (key, value)
SettingsController.Definitions = SettingsConfig.Definitions

local values: { [string]: any } = {}
local definitionsByKey = {}
local applyingSaved = false
local touched: { [string]: boolean } = {} -- changed by the player before the save arrived
local savedArrived = false
local sendThread: thread? = nil

for _, definition in SettingsConfig.Definitions do
	definitionsByKey[definition.Key] = definition
	values[definition.Key] = definition.Default
end

-- Returns the validated value, or nil if it is not acceptable for this setting.
local function validate(definition, value: any): any
	return SaveData.CheckSetting(definition, value)
end

function SettingsController.Get(key: string): any
	local definition = definitionsByKey[key]
	if not definition then
		error(("[Settings] unknown setting '%s'"):format(key), 2)
	end
	return values[key]
end

function SettingsController.Set(key: string, value: any): boolean
	local definition = definitionsByKey[key]
	if not definition then
		warn(("[Settings] unknown setting '%s'"):format(key))
		return false
	end
	local valid = validate(definition, value)
	if valid == nil then
		warn(("[Settings] rejected value for %s: %s"):format(key, tostring(value)))
		return false
	end
	if values[key] ~= valid then
		values[key] = valid
		SettingsController.Changed:Fire(key, valid)
	end
	return true
end

local function applyLanguage(value: string)
	local language = value
	if value == "Auto" then
		language = Localization.FromLocale(Players.LocalPlayer.LocaleId)
	end
	Localization.SetLanguage(language)
end

-- Sends every value to the server shortly after the last change.
local function scheduleSave()
	if sendThread then
		task.cancel(sendThread)
	end
	sendThread = task.delay(SaveConfig.SettingsDebounce, function()
		sendThread = nil
		NetClient.Fire("SaveSettings", table.clone(values))
	end)
end

local function applySaved(payload)
	if type(payload) ~= "table" or type(payload.Settings) ~= "table" then
		return
	end
	applyingSaved = true
	for key, value in payload.Settings do
		if definitionsByKey[key] and not touched[key] then
			SettingsController.Set(key, value)
		end
	end
	applyingSaved = false
	if not savedArrived then
		savedArrived = true
		-- the player changed something before the saved values came: keep it, save it
		if next(touched) ~= nil then
			scheduleSave()
		end
	end
end

function SettingsController.Init()
	applyLanguage(values.Language)
	SettingsController.Changed:Connect(function(key, value)
		if key == "Language" then
			applyLanguage(value)
		end
		if not applyingSaved then
			if not savedArrived then
				touched[key] = true
			end
			scheduleSave()
		end
	end)
end

function SettingsController.Start()
	NetClient.On("SaveDataSync", applySaved)
	NetClient.Fire("RequestSaveData")
end

return SettingsController
