--[[
	HealthService
	Server authority for player damage, the downed state, revives and party wipes (Phase 5).

	Every damage to a player goes through HealthService.DamagePlayer (enemies via
	CombatService, falls via MovementService). A lethal hit:
	  - downs the player while at least one other player in the game is standing
	    (Shared/Modules/DownedRules): the player crawls, takes no further damage and bleeds
	    out after Config/Combat Downed.BleedOutSeconds unless a teammate revives them;
	  - otherwise kills directly (solo play, or nobody left to help).
	When nobody in the game is standing any more, every downed player dies (party wipe):
	PartyWiped fires once, enemies reset (EnemyService) and everybody respawns at the
	house through PlayerService's normal respawn.

	Reviving: a downed character carries the Interactable tag with InteractionType "Revive"
	(server/Interactions/Revive.luau, a hold prompt for teammates).

	Published on the Player (replicates to everyone, also when the character streams out):
	  Downed, BleedOutEndsAt (server time)
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Constants = require(Shared.Constants)
local CombatConfig = require(Shared.Config.Combat)
local DownedRules = require(Shared.Modules.DownedRules)
local Signal = require(Shared.Modules.Signal)

local NetServer = require(script.Parent.Parent.Net.NetServer)
local PlayerService = require(script.Parent.PlayerService)

local Attr = Constants.Attributes
local Tags = Constants.Tags
local DownedConfig = CombatConfig.Downed

local HealthService = {}

HealthService.DownedChanged = Signal.new() -- (player, downed)
HealthService.PartyWiped = Signal.new() -- ()
HealthService.Damaged = Signal.new() -- (player, amount) after damage was applied (Phase 6)

local bleedThreads: { [Player]: thread } = {}
local wiped = false

local function members(): { DownedRules.Member }
	local list = {}
	for _, player in Players:GetPlayers() do
		table.insert(list, {
			Id = player,
			InGame = player:GetAttribute(Attr.InGame) == true,
			Alive = player:GetAttribute(Attr.Alive) == true,
			Downed = player:GetAttribute(Attr.Downed) == true,
		})
	end
	return list
end

local function notifyOthers(subject: Player, key: string)
	for _, other in Players:GetPlayers() do
		if other ~= subject and other:GetAttribute(Attr.InGame) == true then
			NetServer.FireClient("Notify", other, {
				Key = key,
				Args = { player = subject.DisplayName },
				Kind = "Party",
			})
		end
	end
end

function HealthService.IsDowned(player: Player): boolean
	return player:GetAttribute(Attr.Downed) == true
end

-- In the game, alive and not downed: the only players enemies and attacks care about.
function HealthService.IsStanding(player: Player): boolean
	return player:GetAttribute(Attr.InGame) == true
		and not HealthService.IsDowned(player)
		and PlayerService.GetAliveCharacter(player) ~= nil
end

local function cancelBleed(player: Player)
	local thread = bleedThreads[player]
	bleedThreads[player] = nil
	if thread and coroutine.status(thread) == "suspended" then
		task.cancel(thread)
	end
end

-- Clears the downed state and the revive prompt (no signal).
local function clearDowned(player: Player, character: Model?)
	cancelBleed(player)
	player:SetAttribute(Attr.Downed, false)
	player:SetAttribute(Attr.BleedOutEndsAt, nil)
	if character then
		character:RemoveTag(Tags.Interactable)
	end
end

local function kill(player: Player)
	local _, humanoid = PlayerService.GetAliveCharacter(player)
	if humanoid then
		humanoid.Health = 0
	end
end

-- Called after anything that can leave the party without a standing player.
local function checkParty()
	local list = members()
	for _, victim in DownedRules.MustBleedOut(list) do
		kill(victim)
	end
	if DownedRules.IsWiped(list) then
		if not wiped then
			wiped = true
			local inGame = 0
			for _, member in list do
				if member.InGame then
					inGame += 1
				end
			end
			if inGame > 1 then
				NetServer.FireAllClients("Notify", { Key = "notify.party_wiped", Kind = "Warning" })
			end
			HealthService.PartyWiped:Fire()
		end
	end
end

local function setDowned(player: Player, character: Model, humanoid: Humanoid, root: BasePart)
	humanoid.Health = 1
	player:SetAttribute(Attr.Downed, true)
	player:SetAttribute(Attr.BleedOutEndsAt, workspace:GetServerTimeNow() + DownedConfig.BleedOutSeconds)

	-- revive prompt for teammates (InteractionService picks up the tag)
	character:SetAttribute(Attr.InteractionType, "Revive")
	character:SetAttribute(Attr.ActionText, "prompt.revive")
	character:SetAttribute(Attr.ObjectText, player.DisplayName)
	character:SetAttribute(Attr.HoldDuration, DownedConfig.ReviveHoldSeconds)
	character:AddTag(Tags.Interactable)

	cancelBleed(player)
	bleedThreads[player] = task.delay(DownedConfig.BleedOutSeconds, function()
		bleedThreads[player] = nil
		if HealthService.IsDowned(player) and player.Character == character then
			notifyOthers(player, "notify.player_bled_out")
			kill(player)
		end
	end)

	NetServer.FireAllClients("PlaySound", "PlayerDowned", root.Position)
	notifyOthers(player, "notify.player_downed")
	HealthService.DownedChanged:Fire(player, true)
	checkParty()
end

-- Applies damage to a standing player. Returns the damage actually applied.
function HealthService.DamagePlayer(player: Player, amount: number): number
	if amount <= 0 or HealthService.IsDowned(player) then
		return 0
	end
	local character, humanoid, root = PlayerService.GetAliveCharacter(player)
	if not character or not humanoid or not root then
		return 0
	end
	if humanoid.Health - amount > 0 then
		humanoid.Health -= amount
		HealthService.Damaged:Fire(player, amount)
		return amount
	end

	local applied = humanoid.Health
	if DownedRules.OnLethalDamage(DownedConfig, members(), player) == "Down" then
		setDowned(player, character, humanoid, root)
	else
		humanoid.Health = 0
	end
	HealthService.Damaged:Fire(player, applied)
	return applied
end

-- Restores health to a standing player (medical supplies, Phase 6). Never revives a
-- downed player: that takes a teammate. Returns the health actually restored.
function HealthService.Heal(player: Player, amount: number): number
	if amount <= 0 or HealthService.IsDowned(player) then
		return 0
	end
	local _, humanoid = PlayerService.GetAliveCharacter(player)
	if not humanoid then
		return 0
	end
	local healed = math.min(amount, humanoid.MaxHealth - humanoid.Health)
	if healed <= 0 then
		return 0
	end
	humanoid.Health += healed
	return healed
end

-- Health still missing (0 when full, dead or downed).
function HealthService.GetMissing(player: Player): number
	if HealthService.IsDowned(player) then
		return 0
	end
	local _, humanoid = PlayerService.GetAliveCharacter(player)
	if not humanoid then
		return 0
	end
	return math.max(0, humanoid.MaxHealth - humanoid.Health)
end

-- Revives a downed player (by: the teammate who did it, for the notifications).
function HealthService.Revive(player: Player, by: Player?): boolean
	if not HealthService.IsDowned(player) then
		return false
	end
	local character, humanoid, root = PlayerService.GetAliveCharacter(player)
	if not character or not humanoid or not root then
		return false
	end
	clearDowned(player, character)
	humanoid.Health = math.max(1, humanoid.MaxHealth * DownedConfig.ReviveHealthFraction)
	NetServer.FireAllClients("PlaySound", "Revived", root.Position)
	notifyOthers(player, "notify.player_revived")
	if by then
		NetServer.FireClient("Notify", player, {
			Key = "notify.revived_by",
			Args = { player = by.DisplayName },
			Kind = "Party",
		})
	end
	HealthService.DownedChanged:Fire(player, false)
	return true
end

function HealthService.Init()
	PlayerService.CharacterReady:Connect(function(player, character)
		clearDowned(player, character)
		wiped = false
	end)
	PlayerService.CharacterDied:Connect(function(player, character)
		local wasDowned = HealthService.IsDowned(player)
		clearDowned(player, character)
		if wasDowned then
			HealthService.DownedChanged:Fire(player, false)
		end
		checkParty()
	end)
	Players.PlayerRemoving:Connect(function(player)
		cancelBleed(player)
		-- the leaving player may have been the last one standing (checked once they are gone)
		task.delay(0.1, checkParty)
	end)
end

return HealthService
