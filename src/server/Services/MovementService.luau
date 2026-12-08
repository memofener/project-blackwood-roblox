--[[
	MovementService
	Server authority for movement state and stamina.

	Clients request a state ("Walk" | "Sprint" | "Crouch") and predict it locally for
	responsiveness. The server simulates stamina (StaminaModel), refuses sprinting while
	exhausted, forces players out of sprint when they run dry, and publishes:
	  Player.MovementState, Player.Stamina, Player.MaxStamina, Player.Exhausted

	Downed players crawl (mode "Downed", set from HealthService, never requested by the
	client). Combat spends stamina through SpendStamina and slows players while they block
	or attack, and item use slows them too (SetSpeedMultiplier per source, e.g. "Combat",
	"Item"; the product of all sources is mirrored to the character for client prediction).

	Also handles fall damage (server-measured impact speed) and a log-only plausibility
	check of horizontal speed. Characters are physically simulated by their owning client,
	so this check is the server's main defence against speed exploits; it only logs until
	thresholds are tuned in real playtests (see docs/BUGS.md / TODO).
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Constants = require(Shared.Constants)
local CombatConfig = require(Shared.Config.Combat)
local MovementConfig = require(Shared.Config.Movement)
local StaminaModel = require(Shared.Modules.StaminaModel)

local NetServer = require(script.Parent.Parent.Net.NetServer)
local HealthService = require(script.Parent.HealthService)
local PlayerService = require(script.Parent.PlayerService)

local Attr = Constants.Attributes
local States = Constants.MovementStates
local StaminaConfig = MovementConfig.Stamina

local MovementService = {}

type PlayerMovement = {
	Mode: string,
	Stamina: StaminaModel.State,
	PublishedStamina: number,
	PublishedExhausted: boolean,
	MinVerticalVelocity: number,
	LastSamplePosition: Vector3?,
	LastSampleTime: number,
	IgnoreSpeedUntil: number,
	SpeedViolations: number,
	SprintedRecently: number,
	SpeedSources: { [string]: number },
	SpeedMultiplier: number, -- product of SpeedSources
}

local movement: { [Player]: PlayerMovement } = {}

local SPEEDS = {
	[States.Walk] = MovementConfig.WalkSpeed,
	[States.Sprint] = MovementConfig.SprintSpeed,
	[States.Crouch] = MovementConfig.CrouchSpeed,
	[States.Downed] = CombatConfig.Downed.CrawlSpeed,
}

local function newMovement(): PlayerMovement
	return {
		Mode = States.Walk,
		Stamina = StaminaModel.new(StaminaConfig),
		PublishedStamina = -1,
		PublishedExhausted = false,
		MinVerticalVelocity = 0,
		LastSamplePosition = nil,
		LastSampleTime = 0,
		IgnoreSpeedUntil = 0,
		SpeedViolations = 0,
		SprintedRecently = 0,
		SpeedSources = {},
		SpeedMultiplier = 1,
	}
end

local function publishStamina(player: Player, data: PlayerMovement, force: boolean?)
	local value = data.Stamina.Stamina
	local rounded = math.floor(value * 10 + 0.5) / 10
	local changedEnough = math.abs(rounded - data.PublishedStamina) >= 0.5
		or (rounded == 0 or rounded == StaminaConfig.Max) and rounded ~= data.PublishedStamina
	if force or changedEnough then
		data.PublishedStamina = rounded
		player:SetAttribute(Attr.Stamina, rounded)
	end
	if force or data.Stamina.Exhausted ~= data.PublishedExhausted then
		data.PublishedExhausted = data.Stamina.Exhausted
		player:SetAttribute(Attr.Exhausted, data.Stamina.Exhausted)
	end
end

local function setMode(player: Player, data: PlayerMovement, mode: string)
	data.Mode = mode
	if mode == States.Sprint then
		data.SprintedRecently = os.clock()
	end
	local _, humanoid = PlayerService.GetAliveCharacter(player)
	if humanoid then
		humanoid.WalkSpeed = SPEEDS[mode] * data.SpeedMultiplier
	end
	player:SetAttribute(Attr.MovementState, mode)
end

local function onRequestState(player: Player, mode: string)
	local data = movement[player]
	local _, humanoid = PlayerService.GetAliveCharacter(player)
	if not data or not humanoid or HealthService.IsDowned(player) then
		return
	end
	if humanoid.SeatPart ~= nil and mode ~= States.Walk then
		return -- no sprinting or crouching in a seat (vehicles, Phase 8a)
	end
	if mode == States.Sprint and not StaminaModel.CanSprint(data.Stamina, StaminaConfig) then
		-- Refused: the attribute stays unchanged and the client's prediction times out.
		return
	end
	setMode(player, data, mode)
end

local function onReportJump(player: Player)
	local data = movement[player]
	if not data or not PlayerService.GetAliveCharacter(player) or HealthService.IsDowned(player) then
		return
	end
	StaminaModel.Spend(data.Stamina, StaminaConfig, StaminaConfig.JumpCost, os.clock())
	if data.Stamina.Exhausted and data.Mode == States.Sprint then
		setMode(player, data, States.Walk)
	end
	publishStamina(player, data)
end

local function applyFallDamage(player: Player, data: PlayerMovement, humanoid: Humanoid, velocityY: number)
	local fallConfig = MovementConfig.FallDamage
	if not fallConfig.Enabled then
		return
	end
	if humanoid.SeatPart ~= nil then
		-- riding a vehicle down a slope or over a bump is no fall
		data.MinVerticalVelocity = 0
		return
	end
	if velocityY < data.MinVerticalVelocity then
		data.MinVerticalVelocity = velocityY
	end
	-- Landed (or stopped falling): evaluate the strongest downward speed of this fall.
	if velocityY > -8 then
		local impact = -data.MinVerticalVelocity
		data.MinVerticalVelocity = 0
		if impact > fallConfig.MinImpactSpeed then
			local damage = (impact - fallConfig.MinImpactSpeed) * fallConfig.DamagePerSpeed
			HealthService.DamagePlayer(player, damage)
			if MovementConfig.SpeedCheck.Enabled and damage > 0 then
				data.IgnoreSpeedUntil = os.clock() + 1
			end
		end
	end
end

local function checkSpeed(player: Player, data: PlayerMovement, humanoid: Humanoid, root: BasePart, now: number)
	local check = MovementConfig.SpeedCheck
	if not check.Enabled or now - data.LastSampleTime < check.SampleInterval then
		return
	end
	local position = root.Position
	local last = data.LastSamplePosition
	local elapsed = now - data.LastSampleTime
	data.LastSamplePosition = position
	data.LastSampleTime = now
	if not last or now < data.IgnoreSpeedUntil or humanoid.SeatPart ~= nil then
		return
	end
	local delta = position - last
	local horizontalSpeed = Vector3.new(delta.X, 0, delta.Z).Magnitude / elapsed
	-- Allow sprint speed for a moment after sprinting stops (deceleration, latency).
	local allowed = SPEEDS[data.Mode]
	if now - data.SprintedRecently < 2 then
		allowed = math.max(allowed, MovementConfig.SprintSpeed)
	end
	if horizontalSpeed > allowed * check.Tolerance + 4 then
		data.SpeedViolations += 1
		if data.SpeedViolations % check.ViolationsBeforeWarn == 0 then
			warn(("[MovementService] %s moved %.1f studs/s (allowed %.1f) - %d violations")
				:format(player.Name, horizontalSpeed, allowed, data.SpeedViolations))
		end
	end
end

local function tick(dt: number)
	local now = os.clock()
	for player, data in movement do
		local _, humanoid, root = PlayerService.GetAliveCharacter(player)
		if humanoid and root then
			if humanoid.SeatPart ~= nil and (data.Mode == States.Sprint or data.Mode == States.Crouch) then
				setMode(player, data, States.Walk) -- sat down while sprinting or crouching
			end
			local velocity = root.AssemblyLinearVelocity
			local horizontal = Vector3.new(velocity.X, 0, velocity.Z).Magnitude
			local moving = horizontal > MovementConfig.MovingSpeedThreshold
			local draining = data.Mode == States.Sprint and moving

			StaminaModel.Step(data.Stamina, StaminaConfig, dt, now, draining)
			if data.Mode == States.Sprint then
				data.SprintedRecently = now
				if data.Stamina.Exhausted then
					setMode(player, data, States.Walk)
				end
			end
			publishStamina(player, data)
			applyFallDamage(player, data, humanoid, velocity.Y)
			checkSpeed(player, data, humanoid, root, now)
		end
	end
end

function MovementService.GetMode(player: Player): string
	local data = movement[player]
	return if data then data.Mode else States.Walk
end

function MovementService.GetStamina(player: Player): number
	local data = movement[player]
	return if data then data.Stamina.Stamina else 0
end

-- Spends stamina for an action (attack, dodge, blocked hit). Without allowPartial the
-- action is refused (false) when there is not enough; with it, whatever is left is spent.
function MovementService.SpendStamina(player: Player, amount: number, allowPartial: boolean?): boolean
	local data = movement[player]
	if not data then
		return false
	end
	if amount <= 0 then
		return true
	end
	if not allowPartial and data.Stamina.Stamina < amount then
		return false
	end
	StaminaModel.Spend(data.Stamina, StaminaConfig, amount, os.clock())
	if data.Stamina.Exhausted and data.Mode == States.Sprint then
		setMode(player, data, States.Walk)
	end
	publishStamina(player, data)
	return true
end

local function applySpeedSources(player: Player, data: PlayerMovement)
	local product = 1
	for _, value in data.SpeedSources do
		product *= value
	end
	local character = PlayerService.GetAliveCharacter(player)
	if character and character:GetAttribute(Attr.SpeedMultiplier) ~= product then
		character:SetAttribute(Attr.SpeedMultiplier, product)
	end
	if data.SpeedMultiplier ~= product then
		data.SpeedMultiplier = product
		setMode(player, data, data.Mode)
	end
end

-- Slows (or restores, 1 / nil) the player's movement for one source, e.g. "Combat" while
-- blocking or attacking, "Item" while using an item. Sources multiply.
function MovementService.SetSpeedMultiplier(player: Player, source: string, multiplier: number?)
	local data = movement[player]
	if not data then
		return
	end
	local value = if multiplier == nil or multiplier == 1 then nil else multiplier
	if data.SpeedSources[source] == value then
		return
	end
	data.SpeedSources[source] = value
	applySpeedSources(player, data)
end

-- Call before server-side teleports so the speed check does not flag them.
function MovementService.IgnoreSpeedCheck(player: Player, seconds: number)
	local data = movement[player]
	if data then
		data.IgnoreSpeedUntil = os.clock() + seconds
		data.LastSamplePosition = nil
	end
end

function MovementService.Init()
	NetServer.On("RequestMovementState", onRequestState)
	NetServer.On("ReportJump", onReportJump)

	PlayerService.CharacterReady:Connect(function(player)
		local data = movement[player]
		if not data then
			data = newMovement()
			movement[player] = data
		end
		-- Fresh character: full stamina, walking, no stale fall/speed samples.
		data.Stamina = StaminaModel.new(StaminaConfig)
		data.MinVerticalVelocity = 0
		data.LastSamplePosition = nil
		data.IgnoreSpeedUntil = os.clock() + 2
		table.clear(data.SpeedSources)
		data.SpeedMultiplier = 1
		player:SetAttribute(Attr.MaxStamina, StaminaConfig.Max)
		setMode(player, data, States.Walk)
		publishStamina(player, data, true)
	end)

	HealthService.DownedChanged:Connect(function(player, downed)
		local data = movement[player]
		if data then
			table.clear(data.SpeedSources)
			data.SpeedMultiplier = 1
			local character = PlayerService.GetAliveCharacter(player)
			if character then
				character:SetAttribute(Attr.SpeedMultiplier, 1)
			end
			setMode(player, data, if downed then States.Downed else States.Walk)
		end
	end)

	Players.PlayerRemoving:Connect(function(player)
		movement[player] = nil
	end)
end

function MovementService.Start()
	local interval = 1 / MovementConfig.ServerTickRate
	task.spawn(function()
		local last = os.clock()
		while true do
			task.wait(interval)
			local now = os.clock()
			tick(math.min(now - last, 0.5))
			last = now
		end
	end)
end

return MovementService
