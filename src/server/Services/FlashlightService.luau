--[[
	FlashlightService
	Server-owned flashlight state per player: on/off and battery charge.

	The SpotLight lives in an Attachment on the character's head and is created here, so it
	replicates to every client: teammates see each other's beams. Clients aim the beam
	locally (FlashlightController); the owner reports its look direction at <= 10 Hz and the
	server republishes it as the character's "LookVector" attribute so other clients can
	aim remote beams.

	Published: Player.FlashlightBattery (0-100), Character.FlashlightOn, Character.LookVector
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Constants = require(Shared.Constants)
local FlashlightConfig = require(Shared.Config.Flashlight)

local NetServer = require(script.Parent.Parent.Net.NetServer)
local PlayerService = require(script.Parent.PlayerService)

local Attr = Constants.Attributes
local Names = Constants.Names
local BatteryConfig = FlashlightConfig.Battery

local FlashlightService = {}

type FlashlightState = {
	Battery: number,
	On: boolean,
	HasFlashlight: boolean,
	LastToggle: number,
	Light: SpotLight?,
	LastLook: Vector3?,
}

local states: { [Player]: FlashlightState } = {}

local function getState(player: Player): FlashlightState
	local state = states[player]
	if not state then
		state = {
			Battery = BatteryConfig.Start,
			On = false,
			HasFlashlight = FlashlightConfig.StartsEquipped,
			LastToggle = 0,
			Light = nil,
			LastLook = nil,
		}
		states[player] = state
		player:SetAttribute(Attr.FlashlightBattery, state.Battery)
	end
	return state
end

local function publishBattery(player: Player, state: FlashlightState)
	player:SetAttribute(Attr.FlashlightBattery, math.floor(state.Battery * 10 + 0.5) / 10)
end

local function setOn(player: Player, state: FlashlightState, on: boolean)
	state.On = on
	local light = state.Light
	if light and light.Parent then
		light.Enabled = on
	end
	local character = player.Character
	if character then
		character:SetAttribute(Attr.FlashlightOn, on)
	end
end

local function attachLight(player: Player, character: Model)
	local state = getState(player)
	local head = character:WaitForChild("Head", 5) :: BasePart?
	if not head or character.Parent == nil then
		return
	end

	local attachment = Instance.new("Attachment")
	attachment.Name = Names.FlashlightAttachment
	attachment.Position = FlashlightConfig.HeadOffset

	local lightConfig = FlashlightConfig.Light
	local light = Instance.new("SpotLight")
	light.Name = Names.FlashlightLight
	light.Brightness = lightConfig.Brightness
	light.Range = lightConfig.Range
	light.Angle = lightConfig.Angle
	light.Color = lightConfig.Color
	light.Shadows = lightConfig.Shadows
	light.Face = Enum.NormalId.Front
	light.Enabled = false
	light:SetAttribute(Attr.BaseBrightness, lightConfig.Brightness)
	light.Parent = attachment
	attachment.Parent = head

	state.Light = light
	state.LastLook = nil
	-- Respawned players start with the light off; battery charge carries over.
	setOn(player, state, false)
end

local function onToggle(player: Player)
	local state = getState(player)
	local now = os.clock()
	if now - state.LastToggle < FlashlightConfig.ToggleCooldown then
		return
	end
	state.LastToggle = now
	if not state.HasFlashlight or not state.Light or not PlayerService.GetAliveCharacter(player) then
		return
	end
	if not state.On and state.Battery <= 0 then
		NetServer.FireClient("Notify", player, { Text = "The batteries are dead.", Kind = "Warning" })
		return
	end
	setOn(player, state, not state.On)
end

local function onReportLook(player: Player, look: Vector3)
	local character = player.Character
	if not character then
		return
	end
	-- Quantize to cut attribute churn; 0.02 is well below what the eye can notice.
	local quantized = Vector3.new(
		math.floor(look.X * 50 + 0.5) / 50,
		math.floor(look.Y * 50 + 0.5) / 50,
		math.floor(look.Z * 50 + 0.5) / 50
	)
	local state = getState(player)
	if state.LastLook ~= quantized then
		state.LastLook = quantized
		character:SetAttribute(Attr.LookVector, quantized)
	end
end

local function drainLoop()
	local interval = BatteryConfig.ServerTickInterval
	while true do
		task.wait(interval)
		for player, state in states do
			if state.On then
				state.Battery = math.max(0, state.Battery - BatteryConfig.DrainPerSecond * interval)
				publishBattery(player, state)
				if state.Battery <= 0 then
					setOn(player, state, false)
					NetServer.FireClient("Notify", player, {
						Text = "Your flashlight died. You need batteries.",
						Kind = "Warning",
					})
				end
			end
		end
	end
end

function FlashlightService.GetBattery(player: Player): number
	return getState(player).Battery
end

function FlashlightService.IsOn(player: Player): boolean
	return getState(player).On
end

-- Adds charge (e.g. from a battery pickup). Returns the amount actually added.
function FlashlightService.AddBattery(player: Player, amount: number): number
	local state = getState(player)
	local before = state.Battery
	state.Battery = math.clamp(before + amount, 0, BatteryConfig.Max)
	publishBattery(player, state)
	return state.Battery - before
end

function FlashlightService.SetHasFlashlight(player: Player, has: boolean)
	local state = getState(player)
	state.HasFlashlight = has
	if not has and state.On then
		setOn(player, state, false)
	end
end

function FlashlightService.Init()
	NetServer.On("ToggleFlashlight", onToggle)
	NetServer.On("ReportLook", onReportLook)

	PlayerService.CharacterReady:Connect(function(player, character)
		attachLight(player, character)
	end)
	PlayerService.CharacterDied:Connect(function(player)
		local state = states[player]
		if state then
			setOn(player, state, false)
		end
	end)
	Players.PlayerRemoving:Connect(function(player)
		states[player] = nil
	end)
end

function FlashlightService.Start()
	task.spawn(drainLoop)
end

return FlashlightService
