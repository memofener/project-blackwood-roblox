--[[
	AudioController
	One-shot sounds (UI, interaction feedback, server PlaySound events), zone ambience
	crossfades and SoundGroup volumes from settings.

	PLACEHOLDER STATUS: every SoundId in Shared/Config/Audio is empty on purpose (no audio
	asset has been verified yet, see docs/ASSETS.md). The whole pipeline runs; it simply
	plays nothing until IDs are filled in.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Constants = require(Shared.Constants)
local AudioConfig = require(Shared.Config.Audio)
local Zones = require(Shared.Data.Zones)
local ZoneQuery = require(Shared.Modules.ZoneQuery)

local Client = script.Parent.Parent
local NetClient = require(Client.Net.NetClient)
local SettingsController = require(script.Parent.SettingsController)

local AudioController = {}

local POSITIONAL_MAX_DISTANCE = 90
local MAX_HEARING_DISTANCE = 160 -- server broadcasts are ignored beyond this

local currentAmbience: Sound? = nil
local currentAmbienceKey: string? = nil

local function group(name: string?): SoundGroup?
	if not name then
		return nil
	end
	local found = SoundService:FindFirstChild(name)
	return if found and found:IsA("SoundGroup") then found else nil
end

local function applyVolumes()
	local master = SettingsController.Get("MasterVolume")
	local levels = {
		Music = SettingsController.Get("MusicVolume"),
		SFX = SettingsController.Get("SFXVolume"),
		Ambience = SettingsController.Get("AmbienceVolume"),
		UI = 0.8,
	}
	for name, level in levels do
		local soundGroup = group(name)
		if soundGroup then
			soundGroup.Volume = master * level
		end
	end
end

-- Plays a configured one-shot. position = world position for 3D sound, nil for 2D.
-- volumeScale (0..1, default 1) scales the configured volume (e.g. distant thunder).
function AudioController.Play(name: string, position: Vector3?, volumeScale: number?)
	local definition = AudioConfig.Sounds[name]
	if not definition then
		warn(("[Audio] unknown sound '%s'"):format(name))
		return
	end
	if definition.SoundId == "" then
		return -- placeholder: no verified asset yet
	end
	local sound = Instance.new("Sound")
	sound.Name = name
	sound.SoundId = definition.SoundId
	sound.Volume = definition.Volume * math.clamp(volumeScale or 1, 0, 1)
	sound.SoundGroup = group(definition.Group)
	local container: Instance = SoundService
	if position then
		local attachment = Instance.new("Attachment")
		attachment.Name = "Sound_" .. name
		attachment.Position = position -- Terrain sits at the origin, so this is world space
		attachment.Parent = workspace.Terrain
		sound.RollOffMaxDistance = POSITIONAL_MAX_DISTANCE
		container = attachment
	end
	sound.Parent = container
	sound:Play()
	local function cleanup()
		if container ~= SoundService then
			container:Destroy()
		else
			sound:Destroy()
		end
	end
	sound.Ended:Once(cleanup)
	task.delay(15, function()
		if sound.Parent then
			cleanup()
		end
	end)
end

--[[
	A looping sound from Config/Audio Loops, created silent (Volume 0) and playing; the
	caller steers Volume / PlaybackSpeed and destroys it. parent = a part or attachment
	for 3D sound, nil for 2D. Returns nil (and the configured volume) while the slot is a
	placeholder, so callers simply skip their sound work.
]]
function AudioController.CreateLoop(name: string, parent: Instance?): (Sound?, number)
	local definition = AudioConfig.Loops[name]
	if not definition then
		warn(("[Audio] unknown loop '%s'"):format(name))
		return nil, 0
	end
	if definition.SoundId == "" then
		return nil, definition.Volume
	end
	local sound = Instance.new("Sound")
	sound.Name = "Loop_" .. name
	sound.SoundId = definition.SoundId
	sound.Looped = true
	sound.Volume = 0
	sound.SoundGroup = group(definition.Group)
	if parent then
		sound.RollOffMaxDistance = POSITIONAL_MAX_DISTANCE
	end
	sound.Parent = parent or SoundService
	sound:Play()
	return sound, definition.Volume
end

local function ambienceKeyFor(zoneId: string?): string
	local zone = zoneId and ZoneQuery.ById(Zones, zoneId)
	if zone and zone.Interior then
		return "Interior"
	end
	if zone and zone.Ambience and AudioConfig.Ambience[zone.Ambience] then
		return zone.Ambience
	end
	return "Default"
end

local function setAmbience(key: string)
	if key == currentAmbienceKey then
		return
	end
	currentAmbienceKey = key
	local fade = TweenInfo.new(AudioConfig.AmbienceFadeTime)
	local old = currentAmbience
	if old then
		local tween = TweenService:Create(old, fade, { Volume = 0 })
		tween.Completed:Connect(function()
			old:Destroy()
		end)
		tween:Play()
	end
	currentAmbience = nil
	local definition = AudioConfig.Ambience[key]
	if not definition or definition.SoundId == "" then
		return -- placeholder: silent until an asset is verified
	end
	local sound = Instance.new("Sound")
	sound.Name = "Ambience_" .. key
	sound.SoundId = definition.SoundId
	sound.Looped = true
	sound.Volume = 0
	sound.SoundGroup = group("Ambience")
	sound.Parent = SoundService
	sound:Play()
	TweenService:Create(sound, fade, { Volume = definition.Volume }):Play()
	currentAmbience = sound
end

function AudioController.Start()
	local player = Players.LocalPlayer
	applyVolumes()
	SettingsController.Changed:Connect(function(key)
		if string.find(key, "Volume") then
			applyVolumes()
		end
	end)

	NetClient.On("PlaySound", function(name, position)
		if type(name) ~= "string" then
			return
		end
		if typeof(position) == "Vector3" then
			local camera = workspace.CurrentCamera
			if camera and (camera.CFrame.Position - position).Magnitude > MAX_HEARING_DISTANCE then
				return
			end
			AudioController.Play(name, position)
		else
			AudioController.Play(name)
		end
	end)

	local function onZone()
		setAmbience(ambienceKeyFor(player:GetAttribute(Constants.Attributes.Zone)))
	end
	player:GetAttributeChangedSignal(Constants.Attributes.Zone):Connect(onZone)
	onZone()
end

return AudioController
