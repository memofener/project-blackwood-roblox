--[[
	FlashlightService
	Server-owned flashlight state per player: on/off and battery charge.

	The SpotLight lives in an Attachment on the character's head and is created here, so it
	replicates to every client: teammates see each other's beams. Clients aim the beam
	locally (FlashlightController); the owner reports its look direction at <= 10 Hz and the
	server republishes it as the character's "LookVector" attribute so other clients can
	aim remote beams.

	Published: Player.FlashlightBattery (0-100), Character.FlashlightOn, Character.LookVector

	Inventory (Phase 6): InventoryService decides whether the player has a flashlight
	(SetHasFlashlight) and registers a recharge provider: switching on with an empty
	battery asks it to load a battery item from the inventory first. The provider keeps
	this service independent of the inventory (no require cycle).

	Saving (Phase 7): the charge comes from the player's data (DataService.Loaded) and is
	read back from Player.FlashlightBattery before every save (a collector), because it
	changes too often to push each change.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Constants = require(Shared.Constants)
local FlashlightConfig = require(Shared.Config.Flashlight)
local GameConfig = require(Shared.Config.Game)

local NetServer = require(script.Parent.Parent.Net.NetServer)
local DataService = require(script.Parent.DataService)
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
local rechargeProvider: ((Player) -> boolean)? = nil

-- Studio only (Config/Game Debug.TraceFlashlight): explains every decision in the Output.
local tracing = RunService:IsStudio() and GameConfig.Debug.TraceFlashlight == true
local function trace(player: Player, message: string)
	if tracing then
		print(("[Flashlight] %s: %s"):format(player.Name, message))
	end
end

-- Hair, hats and glasses sit right next to the beam; as shadow casters they could block it.
local function isAccessoryPart(instance: Instance): boolean
	return instance:IsA("BasePart") and instance:FindFirstAncestorOfClass("Accessory") ~= nil
end

local function clearShadow(instance: Instance)
	if isAccessoryPart(instance) then
		local part = instance :: BasePart
		part.CastShadow = false
	end
end

local function keepAccessoriesOutOfBeam(character: Model)
	for _, descendant in character:GetDescendants() do
		clearShadow(descendant)
	end
	-- accessories keep loading after the character appears
	character.DescendantAdded:Connect(clearShadow)
end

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
		if character.Parent ~= nil then
			warn(("[FlashlightService] %s's character has no Head; flashlight not attached"):format(player.Name))
		else
			trace(player, "character left the world before the light was attached")
		end
		return
	end
	local old = head:FindFirstChild(Names.FlashlightAttachment)
	if old then
		old:Destroy()
	end

	local mount = FlashlightConfig.Mount
	local attachment = Instance.new("Attachment")
	attachment.Name = Names.FlashlightAttachment
	attachment.Position = Vector3.new(head.Size.X * mount.SideFraction, mount.Up, -(head.Size.Z / 2 + mount.InFront))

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
	keepAccessoriesOutOfBeam(character)
	trace(player, ("light attached (head %.1f x %.1f x %.1f, mount %s)"):format(head.Size.X, head.Size.Y,
		head.Size.Z, tostring(attachment.Position)))
end

local function onToggle(player: Player)
	local state = getState(player)
	local now = os.clock()
	if now - state.LastToggle < FlashlightConfig.ToggleCooldown then
		trace(player, "request ignored (pressed again within the cooldown)")
		return
	end
	state.LastToggle = now
	if not state.HasFlashlight then
		trace(player, "refused: the player has no flashlight")
		return
	end
	local character = PlayerService.GetAliveCharacter(player)
	if not character then
		trace(player, "refused: no living character")
		return
	end
	local light = state.Light
	if not light or not light:IsDescendantOf(character) then
		-- the head was replaced or the light removed: put a new one on
		warn(("[FlashlightService] %s's flashlight was missing; attaching a new one"):format(player.Name))
		attachLight(player, character)
		if not state.Light or not state.Light:IsDescendantOf(character) then
			trace(player, "refused: could not attach a light to the character")
			return
		end
	end
	if not state.On and state.Battery <= 0 then
		local recharged = false
		if rechargeProvider then
			local ok, result = pcall(rechargeProvider, player)
			if not ok then
				warn(("[FlashlightService] recharge provider failed: %s"):format(tostring(result)))
			end
			recharged = ok and result == true and state.Battery > 0
		end
		if not recharged then
			trace(player, "refused: battery empty")
			NetServer.FireClient("Notify", player, { Key = "notify.battery_dead", Kind = "Warning" })
			return
		end
		trace(player, "battery was empty: loaded a battery from the inventory")
		NetServer.FireClient("Notify", player, { Key = "notify.battery_inserted", Kind = "Item" })
	end
	setOn(player, state, not state.On)
	trace(player, ("switched %s (battery %.0f%%)"):format(if state.On then "ON" else "off", state.Battery))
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
					NetServer.FireClient("Notify", player, { Key = "notify.flashlight_died", Kind = "Warning" })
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

-- "New game" (LobbyService): the charge starts over.
function FlashlightService.ResetForNewGame(player: Player)
	local state = getState(player)
	state.Battery = BatteryConfig.Start
	publishBattery(player, state)
end

function FlashlightService.IsFull(player: Player): boolean
	return getState(player).Battery >= BatteryConfig.Max
end

function FlashlightService.HasFlashlight(player: Player): boolean
	return getState(player).HasFlashlight
end

-- provider(player) -> true if it loaded charge (AddBattery) from the player's inventory.
function FlashlightService.SetRechargeProvider(provider: (Player) -> boolean)
	rechargeProvider = provider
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

	DataService.Loaded:Connect(function(player, data)
		if type(data.Battery) == "number" then
			local state = getState(player)
			state.Battery = math.clamp(data.Battery, 0, BatteryConfig.Max)
			publishBattery(player, state)
		end
	end)
	DataService.RegisterCollector(function(player, data)
		local battery = player:GetAttribute(Attr.FlashlightBattery)
		if type(battery) == "number" then
			data.Battery = battery
		end
	end)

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
