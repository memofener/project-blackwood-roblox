--[[
	SettingsController
	Owns the player's live settings (Shared/Config/Settings). Other controllers read
	values with Get and react to Changed.

	Persistence: values currently last for the session only. Phase 7 (DataService) saves
	them per player; Set already validates every value so loaded data can go through it.

	It also applies the Language setting (Shared/Localization): "de" (default), "en", or
	"Auto" = the player's Roblox language when it is supported, otherwise English.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local SettingsConfig = require(Shared.Config.Settings)
local Localization = require(Shared.Localization)
local Signal = require(Shared.Modules.Signal)

local SettingsController = {}

SettingsController.Changed = Signal.new() -- (key, value)
SettingsController.Definitions = SettingsConfig.Definitions

local values: { [string]: any } = {}
local definitionsByKey = {}

for _, definition in SettingsConfig.Definitions do
	definitionsByKey[definition.Key] = definition
	values[definition.Key] = definition.Default
end

-- Returns the validated value, or nil if it is not acceptable for this setting.
local function validate(definition, value: any): any
	if definition.Type == "Slider" then
		if type(value) ~= "number" or value ~= value then
			return nil
		end
		return math.clamp(value, definition.Min, definition.Max)
	elseif definition.Type == "Toggle" then
		return if type(value) == "boolean" then value else nil
	elseif definition.Type == "Choice" then
		return if table.find(definition.Options, value) then value else nil
	end
	return nil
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

function SettingsController.Init()
	applyLanguage(values.Language)
	SettingsController.Changed:Connect(function(key, value)
		if key == "Language" then
			applyLanguage(value)
		end
	end)
end

return SettingsController
