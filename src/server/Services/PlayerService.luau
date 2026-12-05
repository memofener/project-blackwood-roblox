--[[
	PlayerService
	Owns the player lifecycle: joining, spawning, death, respawning and leaving.

	- Characters are spawned manually (Players.CharacterAutoLoads = false) so nobody spawns
	  before the world exists and so death/respawn/revive stay under server control.
	- Health is mirrored to Player attributes; Player objects always replicate, so party UI
	  keeps working when a teammate's character is streamed out (StreamingEnabled).
	- Other services subscribe to CharacterReady instead of CharacterAdded so they receive
	  a fully configured character.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Constants = require(Shared.Constants)
local GameConfig = require(Shared.Config.Game)
local MovementConfig = require(Shared.Config.Movement)
local Signal = require(Shared.Modules.Signal)
local Trove = require(Shared.Modules.Trove)

local WorldService = require(script.Parent.WorldService)

local Attr = Constants.Attributes

local PlayerService = {}

-- (player, character, humanoid) fired once the character is configured and placed.
PlayerService.CharacterReady = Signal.new()
-- (player, character) fired when a character dies.
PlayerService.CharacterDied = Signal.new()

local playerTroves: { [Player]: any } = {}
local characterTroves: { [Player]: any } = {}
local respawnThreads: { [Player]: thread } = {}
local pendingSpawns: { [Player]: CFrame } = {}

local function spawnSlot(player: Player): number
	local list = Players:GetPlayers()
	table.sort(list, function(a, b)
		return a.UserId < b.UserId
	end)
	return table.find(list, player) or 1
end

local function configureHumanoid(humanoid: Humanoid)
	humanoid.WalkSpeed = MovementConfig.WalkSpeed
	humanoid.UseJumpPower = false
	humanoid.JumpHeight = MovementConfig.JumpHeight
	-- Names above heads are distracting in horror; party members are shown in the HUD.
	humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.Viewer
	humanoid.NameDisplayDistance = 40
	humanoid.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff
end

local function syncHealth(player: Player, humanoid: Humanoid)
	player:SetAttribute(Attr.Health, math.max(0, math.floor(humanoid.Health + 0.5)))
	player:SetAttribute(Attr.MaxHealth, math.floor(humanoid.MaxHealth + 0.5))
end

function PlayerService.SpawnPlayer(player: Player)
	if player.Parent ~= Players then
		return
	end
	local spawnCFrame = WorldService.GetSpawnCFrame(spawnSlot(player))

	-- Make sure the destination is streamed in before the character appears there.
	local ok, err = pcall(function()
		player:RequestStreamAroundAsync(spawnCFrame.Position, 6)
	end)
	if not ok then
		warn("[PlayerService] RequestStreamAroundAsync failed:", err)
	end
	if player.Parent ~= Players then
		return
	end

	-- onCharacterAdded consumes this and places the character before CharacterReady fires.
	pendingSpawns[player] = spawnCFrame
	local loaded, loadErr = pcall(function()
		player:LoadCharacter()
	end)
	if not loaded then
		pendingSpawns[player] = nil
		warn(("[PlayerService] LoadCharacter failed for %s: %s"):format(player.Name, tostring(loadErr)))
	end
end

local function scheduleRespawn(player: Player)
	local existing = respawnThreads[player]
	if existing then
		task.cancel(existing)
	end
	respawnThreads[player] = task.delay(GameConfig.RespawnDelay, function()
		respawnThreads[player] = nil
		PlayerService.SpawnPlayer(player)
	end)
end

local function onCharacterAdded(player: Player, character: Model)
	local previous = characterTroves[player]
	if previous then
		previous:Clean()
	end
	local trove = Trove.new()
	characterTroves[player] = trove

	local humanoid = character:WaitForChild("Humanoid", 10) :: Humanoid?
	if not humanoid or character.Parent == nil then
		return
	end
	local spawnCFrame = pendingSpawns[player]
	pendingSpawns[player] = nil
	if spawnCFrame then
		character:PivotTo(spawnCFrame)
	end

	configureHumanoid(humanoid)
	syncHealth(player, humanoid)
	player:SetAttribute(Attr.Alive, true)

	trove:Connect(humanoid.HealthChanged, function()
		syncHealth(player, humanoid)
	end)
	trove:Connect(humanoid:GetPropertyChangedSignal("MaxHealth"), function()
		syncHealth(player, humanoid)
	end)
	trove:Connect(humanoid.Died, function()
		player:SetAttribute(Attr.Alive, false)
		player:SetAttribute(Attr.Health, 0)
		PlayerService.CharacterDied:Fire(player, character)
		scheduleRespawn(player)
	end)

	PlayerService.CharacterReady:Fire(player, character, humanoid)
end

local function onPlayerAdded(player: Player)
	local trove = Trove.new()
	playerTroves[player] = trove

	player:SetAttribute(Attr.Alive, false)
	player:SetAttribute(Attr.Health, 100)
	player:SetAttribute(Attr.MaxHealth, 100)

	trove:Connect(player.CharacterAdded, function(character)
		onCharacterAdded(player, character)
	end)

	task.spawn(function()
		WorldService.WaitUntilReady()
		if player.Character == nil then
			PlayerService.SpawnPlayer(player)
		end
	end)
end

local function onPlayerRemoving(player: Player)
	pendingSpawns[player] = nil
	local thread = respawnThreads[player]
	if thread then
		task.cancel(thread)
		respawnThreads[player] = nil
	end
	local characterTrove = characterTroves[player]
	if characterTrove then
		characterTrove:Clean()
		characterTroves[player] = nil
	end
	local trove = playerTroves[player]
	if trove then
		trove:Clean()
		playerTroves[player] = nil
	end
end

-- Returns character, humanoid, root only if the player currently has a living character.
function PlayerService.GetAliveCharacter(player: Player): (Model?, Humanoid?, BasePart?)
	local character = player.Character
	if not character or character.Parent == nil then
		return nil, nil, nil
	end
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	local root = character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not humanoid or not root or humanoid.Health <= 0 then
		return nil, nil, nil
	end
	return character, humanoid, root
end

function PlayerService.Init()
	Players.CharacterAutoLoads = false
end

function PlayerService.Start()
	Players.PlayerAdded:Connect(onPlayerAdded)
	Players.PlayerRemoving:Connect(onPlayerRemoving)
	-- Players who joined before this service started (common in Studio play tests).
	for _, player in Players:GetPlayers() do
		task.spawn(onPlayerAdded, player)
	end
end

return PlayerService
