--[[
	CombatService
	Server-authoritative melee for players (Phase 5): light and heavy attacks, block and
	dodge, cooldowns, stamina costs and hit validation. Also the one place where enemy
	attacks meet a player's defence (HitPlayer).

	Clients only send intent (CombatAttack / CombatBlock / CombatDodge). The server:
	  - checks that the player is standing (HealthService), the cooldown and busy time
	    (Shared/Modules/CombatMath) and the stamina (MovementService);
	  - waits for the windup, then picks the targets itself: inside the attack cone around
	    the aim (clamped to the character's facing), within reach, with a clear line;
	  - applies the damage through the registered target providers (EnemyService).
	Players cannot hurt each other.

	Weapons (Phase 6): the player's EquippedItem attribute (InventoryService) names a weapon
	from Shared/Data/Items; its DamageMultiplier and RangeBonus apply to both attacks and
	its HitSound replaces the punch sound. While an item is being used (UsingItem on the
	character, e.g. bandaging) the player cannot attack, block or dodge.

	Clients animate from character attributes (CombatAction, CombatActionAt, Blocking), so
	every player sees every swing, block and dodge (CombatController).

	The physical dodge dash is done by the owning client (it simulates its own character);
	the server grants the invulnerability window and excuses the speed check.

	  CombatService.RegisterTargets({ GetTargets = fn, Damage = fn })   -- EnemyService
	  CombatService.HitPlayer(player, attack, fromPosition) -> outcome   -- enemies
	  CombatService.NoiseMade:Connect(function(position, radius, player) end)
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Constants = require(Shared.Constants)
local CombatConfig = require(Shared.Config.Combat)
local CombatMath = require(Shared.Modules.CombatMath)
local Items = require(Shared.Data.Items)
local Signal = require(Shared.Modules.Signal)

local NetServer = require(script.Parent.Parent.Net.NetServer)
local HealthService = require(script.Parent.HealthService)
local MovementService = require(script.Parent.MovementService)
local PlayerService = require(script.Parent.PlayerService)

local Attr = Constants.Attributes
local Block = CombatConfig.Block
local Dodge = CombatConfig.Dodge

-- Requests may arrive a little early after a previous action (latency, bunched packets).
local LATENCY_SLACK = 0.1

local CombatService = {}

CombatService.NoiseMade = Signal.new() -- (position, radius, player?)

type Fighter = {
	State: CombatMath.ActorState,
	Blocking: boolean,
	WantsBlock: boolean,
	InvulnerableUntil: number,
	Attack: any?, -- config of the attack in progress
	AttackToken: any?,
}

export type Target = {
	Id: any,
	Position: Vector3,
	Radius: number?,
	Model: Instance?,
}

export type TargetProvider = {
	GetTargets: () -> { Target },
	-- applies `amount` damage from `attacker`; returns true if the target was hit
	Damage: (id: any, amount: number, attacker: Player, attack: any) -> boolean,
}

local fighters: { [Player]: Fighter } = {}
local providers: { TargetProvider } = {}

local function newFighter(): Fighter
	return {
		State = CombatMath.NewActorState(),
		Blocking = false,
		WantsBlock = false,
		InvulnerableUntil = 0,
		Attack = nil,
		AttackToken = nil,
	}
end

-- A noise guards may hear (vehicles, horns; Phase 8a). Attacks fire NoiseMade themselves.
function CombatService.MakeNoise(position: Vector3, radius: number, player: Player?)
	CombatService.NoiseMade:Fire(position, radius, player)
end

function CombatService.RegisterTargets(provider: TargetProvider)
	table.insert(providers, provider)
end

local function setAction(model: Instance, action: string)
	model:SetAttribute(Attr.CombatAction, action)
	model:SetAttribute(Attr.CombatActionAt, workspace:GetServerTimeNow())
end

-- Everything that can stand between two fighters, minus the fighters themselves.
local function lineParams(): RaycastParams
	local exclude = {}
	for _, player in Players:GetPlayers() do
		if player.Character then
			table.insert(exclude, player.Character)
		end
	end
	for _, name in { Constants.Names.Enemies, Constants.Names.NPCs } do
		local folder = workspace:FindFirstChild(name)
		if folder then
			table.insert(exclude, folder)
		end
	end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = exclude
	params.RespectCanCollide = true -- leaves, signs' text and other decoration do not block
	return params
end

-- True if nothing solid lies between the two points.
function CombatService.ClearLine(from: Vector3, to: Vector3): boolean
	return workspace:Raycast(from, to - from, lineParams()) == nil
end

-- The equipped weapon's definition (Data/Items Weapon), or nil for bare hands.
local function weaponOf(player: Player)
	local itemId = player:GetAttribute(Attr.EquippedItem)
	local definition = if type(itemId) == "string" then Items[itemId] else nil
	return if definition then definition.Weapon else nil
end

-- The attack as this player performs it right now (weapon applied).
local function effectiveAttack(player: Player, attack)
	local weapon = weaponOf(player)
	if not weapon then
		return attack
	end
	local result = table.clone(attack)
	result.Damage = math.floor(attack.Damage * (weapon.DamageMultiplier or 1) + 0.5)
	result.Range = attack.Range + (weapon.RangeBonus or 0)
	result.HitSound = weapon.HitSound
	return result
end

-- True while the character is busy using an item (InventoryService).
local function isUsingItem(character: Model): boolean
	local using = character:GetAttribute(Attr.UsingItem)
	return type(using) == "string" and using ~= ""
end

local function refreshSpeed(player: Player, fighter: Fighter)
	local multiplier = 1
	if fighter.Blocking then
		multiplier = Block.SpeedMultiplier
	elseif fighter.Attack then
		multiplier = fighter.Attack.SpeedMultiplier or 1
	end
	MovementService.SetSpeedMultiplier(player, "Combat", multiplier)
end

local function setBlocking(player: Player, fighter: Fighter, blocking: boolean)
	fighter.Blocking = blocking
	local character = PlayerService.GetAliveCharacter(player)
	if character then
		character:SetAttribute(Attr.Blocking, blocking)
	end
	refreshSpeed(player, fighter)
end

-- Raises or lowers the block to match what the player wants, if allowed right now.
local function applyBlock(player: Player, fighter: Fighter)
	if not fighter.WantsBlock then
		if fighter.Blocking then
			setBlocking(player, fighter, false)
		end
		return
	end
	if fighter.Blocking or fighter.Attack or not HealthService.IsStanding(player) then
		return
	end
	local character = PlayerService.GetAliveCharacter(player)
	if not character or isUsingItem(character) then
		return
	end
	if os.clock() < fighter.State.StaggerUntil then
		return
	end
	if MovementService.GetStamina(player) < Block.MinStamina then
		return
	end
	setBlocking(player, fighter, true)
end

local function endAttack(player: Player, fighter: Fighter)
	fighter.Attack = nil
	fighter.AttackToken = nil
	refreshSpeed(player, fighter)
	applyBlock(player, fighter)
end

local function resolveAttack(player: Player, attack, aim: Vector3)
	local _, _, root = PlayerService.GetAliveCharacter(player)
	if not root or not HealthService.IsStanding(player) then
		return
	end
	local direction = CombatMath.ClampAim(aim, root.CFrame.LookVector, CombatConfig.HitCheck.MaxAimDeviationDegrees)

	local candidates = {}
	for _, provider in providers do
		for _, target in provider.GetTargets() do
			table.insert(candidates, {
				Id = target.Id,
				Position = target.Position,
				Radius = target.Radius,
				Provider = provider,
			})
		end
	end
	local hits = CombatMath.SelectTargets(root.Position, direction, candidates, attack,
		CombatConfig.HitCheck.RangeTolerance)

	local landed = 0
	for _, hit in hits do
		local candidate = hit :: any
		if CombatService.ClearLine(root.Position, candidate.Position) then
			if candidate.Provider.Damage(candidate.Id, attack.Damage, player, attack) then
				landed += 1
				local sound = attack.HitSound or (if attack.Stagger > 0 then "HeavyHit" else "PunchHit")
				NetServer.FireAllClients("PlaySound", sound, candidate.Position)
			end
		end
	end
	if landed > 0 then
		NetServer.FireClient("CombatEvent", player, { Kind = "Hit", Amount = attack.Damage })
	end
end

-- Seated players (vehicles, Phase 8a) do not fight.
local function isSeated(humanoid: Humanoid?): boolean
	return humanoid ~= nil and humanoid.SeatPart ~= nil
end

local function onAttack(player: Player, kind: string, aim: Vector3)
	local fighter = fighters[player]
	local baseAttack = CombatConfig.Attacks[kind]
	local character, humanoid, root = PlayerService.GetAliveCharacter(player)
	if not fighter or not baseAttack or not character or not root or not HealthService.IsStanding(player) then
		return
	end
	if isSeated(humanoid) then
		return
	end
	if fighter.Blocking or isUsingItem(character) then
		return -- lower the block / finish the bandage first
	end
	local attack = effectiveAttack(player, baseAttack)
	local now = os.clock()
	if not CombatMath.CanStart(fighter.State, kind, attack.Cooldown, now, LATENCY_SLACK) then
		return
	end
	if not MovementService.SpendStamina(player, attack.StaminaCost) then
		return
	end
	CombatMath.MarkStart(fighter.State, kind, now, attack.Windup + attack.Recovery)
	fighter.Attack = attack
	local token = {}
	fighter.AttackToken = token
	setAction(character, kind)
	refreshSpeed(player, fighter)
	NetServer.FireAllClients("PlaySound", if kind == "Heavy" then "HeavySwing" else "Swing", root.Position)
	CombatService.NoiseMade:Fire(root.Position, attack.Noise, player)

	task.delay(attack.Windup, function()
		if fighters[player] ~= fighter or fighter.AttackToken ~= token then
			return -- interrupted (staggered, downed, respawned)
		end
		resolveAttack(player, attack, aim)
		task.delay(attack.Recovery, function()
			if fighters[player] == fighter and fighter.AttackToken == token then
				endAttack(player, fighter)
			end
		end)
	end)
end

local function onBlock(player: Player, wanted: boolean)
	local fighter = fighters[player]
	if not fighter then
		return
	end
	local _, humanoid = PlayerService.GetAliveCharacter(player)
	fighter.WantsBlock = wanted and not isSeated(humanoid)
	applyBlock(player, fighter)
end

-- (the direction is only validated by the remote's Guard: the owning client moves the character)
local function onDodge(player: Player, _direction: Vector3)
	local fighter = fighters[player]
	local character, humanoid, root = PlayerService.GetAliveCharacter(player)
	if not fighter or not character or not root or not HealthService.IsStanding(player) then
		return
	end
	if isSeated(humanoid) then
		return
	end
	if isUsingItem(character) then
		return
	end
	local now = os.clock()
	if not CombatMath.CanStart(fighter.State, "Dodge", Dodge.Cooldown, now, LATENCY_SLACK) then
		return
	end
	if not MovementService.SpendStamina(player, Dodge.StaminaCost) then
		return
	end
	CombatMath.MarkStart(fighter.State, "Dodge", now, Dodge.Duration)
	fighter.InvulnerableUntil = now + Dodge.Invulnerable
	MovementService.IgnoreSpeedCheck(player, Dodge.Duration + 1)
	setAction(character, "Dodge")
	NetServer.FireAllClients("PlaySound", "Dodge", root.Position)
end

local function stagger(player: Player, fighter: Fighter, seconds: number)
	fighter.State.StaggerUntil = math.max(fighter.State.StaggerUntil, os.clock() + seconds)
	if fighter.Attack then
		endAttack(player, fighter)
	end
	local character = PlayerService.GetAliveCharacter(player)
	if character then
		setAction(character, "Stagger")
	end
	-- raise the block again (if still held) once the stagger is over
	task.delay(seconds + 0.05, function()
		if fighters[player] == fighter then
			applyBlock(player, fighter)
		end
	end)
end

-- True while the player attacks, blocks, dodges or is staggered (InventoryService refuses
-- to start an item use then).
function CombatService.IsBusy(player: Player): boolean
	local fighter = fighters[player]
	if not fighter then
		return false
	end
	local now = os.clock()
	return fighter.Attack ~= nil or fighter.Blocking or now < fighter.State.BusyUntil
		or now < fighter.State.StaggerUntil
end

-- An enemy's attack lands on a player: dodge and block are applied, then the damage.
-- attack: { Damage, Stagger?, BreaksBlock?, HitSound? }. Returns the outcome
-- ("Hit" | "Blocked" | "BlockBroken" | "Dodged"), or nil if the player cannot be hit.
function CombatService.HitPlayer(player: Player, attack, fromPosition: Vector3): string?
	local fighter = fighters[player]
	local _, _, root = PlayerService.GetAliveCharacter(player)
	if not fighter or not root or not HealthService.IsStanding(player) then
		return nil
	end
	local result = CombatMath.ResolveHit(attack, {
		Invulnerable = os.clock() < fighter.InvulnerableUntil,
		Blocking = fighter.Blocking,
		Frontal = CombatMath.IsFrontal(root.Position, root.CFrame.LookVector, fromPosition, Block.ArcDegrees),
		Stamina = MovementService.GetStamina(player),
	}, Block)

	if result.StaminaCost > 0 then
		MovementService.SpendStamina(player, result.StaminaCost, true)
	end
	if result.Outcome == "BlockBroken" then
		setBlocking(player, fighter, false)
	end
	if result.Stagger > 0 then
		stagger(player, fighter, result.Stagger)
	end
	if result.Damage > 0 then
		HealthService.DamagePlayer(player, result.Damage)
	end

	local sound = if result.Outcome == "Blocked" then "BlockImpact"
		elseif result.Outcome == "BlockBroken" then "BlockBreak"
		elseif result.Outcome == "Hit" then (attack.HitSound or "PunchHit")
		else nil
	if sound then
		NetServer.FireAllClients("PlaySound", sound, root.Position)
	end
	NetServer.FireClient("CombatEvent", player, {
		Kind = if result.Outcome == "Hit" then "Hurt" else result.Outcome,
		Amount = result.Damage,
	})
	return result.Outcome
end

local function reset(player: Player, character: Model?)
	local fighter = fighters[player]
	if fighter then
		fighter.AttackToken = nil -- cancels a pending hit
	end
	fighters[player] = newFighter()
	if character then
		character:SetAttribute(Attr.CombatAction, "")
		character:SetAttribute(Attr.Blocking, false)
	end
end

function CombatService.Init()
	NetServer.On("CombatAttack", onAttack)
	NetServer.On("CombatBlock", onBlock)
	NetServer.On("CombatDodge", onDodge)

	PlayerService.CharacterReady:Connect(function(player, character)
		reset(player, character)
	end)
	PlayerService.CharacterDied:Connect(function(player)
		reset(player, nil)
	end)
	HealthService.DownedChanged:Connect(function(player, downed)
		if downed then
			local character = PlayerService.GetAliveCharacter(player)
			reset(player, character)
		end
	end)
	Players.PlayerRemoving:Connect(function(player)
		local fighter = fighters[player]
		if fighter then
			fighter.AttackToken = nil
		end
		fighters[player] = nil
	end)
end

return CombatService
