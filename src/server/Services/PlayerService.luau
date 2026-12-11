--[[
	PlayerService
	Owns the player lifecycle: joining, spawning, death, respawning and leaving.

	- Characters are spawned manually (Players.CharacterAutoLoads = false). Nobody spawns
	  while in the main menu: LobbyService calls EnterGame when a player joins the game.
	  Death and respawn stay under server control (downed and revive: HealthService).
	- Spawn location: the party house at the start of the game; later (late join, respawn)
	  next to a living teammate so nobody has to walk back alone, else the house.
	- Health is mirrored to Player attributes; Player objects always replicate, so party UI
	  keeps working when a teammate's character is streamed out (StreamingEnabled).
	- Other services subscribe to CharacterReady instead of CharacterAdded so they receive
	  a fully configured character.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Constants = require(Shared.Constants)
local GameConfig = require(Shared.Config.Game)
local MovementConfig = require(Shared.Config.Movement)
local WorldLayout = require(Shared.Data.WorldLayout)
local Signal = require(Shared.Modules.Signal)
local Trove = require(Shared.Modules.Trove)

local SessionService = require(script.Parent.SessionService)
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

-- Candidate spots around a teammate (studs, horizontal).
local TEAMMATE_OFFSETS = {
	Vector3.new(-4, 0, 3),
	Vector3.new(4, 0, 3),
	Vector3.new(-4, 0, -3),
	Vector3.new(4, 0, -3),
	Vector3.new(0, 0, 5),
	Vector3.new(0, 0, -5),
}
-- Height of HumanoidRootPart above the ground for a default R15 character.
local ROOT_HEIGHT = 3.2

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

local function isInGame(player: Player): boolean
	return player:GetAttribute(Attr.InGame) == true
end

-- A free spot on the ground next to a living teammate, or nil.
local function teammateSpawn(player: Player): CFrame?
	local exclude = {}
	for _, other in Players:GetPlayers() do
		if other.Character then
			table.insert(exclude, other.Character)
		end
	end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = exclude

	for _, other in Players:GetPlayers() do
		if other == player or not isInGame(other) then
			continue
		end
		local _, humanoid, root = PlayerService.GetAliveCharacter(other)
		if not humanoid or not root or humanoid.FloorMaterial == Enum.Material.Air then
			continue
		end
		local origin = root.Position
		for _, offset in TEAMMATE_OFFSETS do
			local target = origin + root.CFrame:VectorToWorldSpace(offset)
			-- nothing (a wall) between the teammate and the spot
			if workspace:Raycast(origin, target - origin, params) then
				continue
			end
			local ground = workspace:Raycast(target + Vector3.new(0, 2, 0), Vector3.new(0, -10, 0), params)
			if ground and ground.Normal.Y > 0.7 then
				local position = ground.Position + Vector3.new(0, ROOT_HEIGHT, 0)
				return CFrame.lookAt(position, Vector3.new(origin.X, position.Y, origin.Z))
			end
		end
	end
	return nil
end

-- Studio only (Config/Game Debug.SpawnAtNorthfield): next to the Northfield site.
local function northfieldTestSpawn(slot: number): CFrame?
	if not (RunService:IsStudio() and GameConfig.Debug.SpawnAtNorthfield) then
		return nil
	end
	local base = WorldLayout.NorthfieldSite.TestSpawn + Vector3.new(0, ROOT_HEIGHT, (slot - 2.5) * 3)
	return CFrame.lookAt(base, base + Vector3.new(-1, 0, 0))
end

-- Studio only (Config/Game Debug.SpawnAtResearch): on Route 9, across from the Blackwood
-- Research gate, looking at it.
local function researchTestSpawn(slot: number): CFrame?
	if not (RunService:IsStudio() and GameConfig.Debug.SpawnAtResearch) then
		return nil
	end
	local base = WorldLayout.ResearchSite.TestSpawn + Vector3.new((slot - 2.5) * 3, ROOT_HEIGHT, 0)
	return CFrame.lookAt(base, base + Vector3.new(0, 0, -1))
end

-- Studio only (Config/Game Debug.SpawnAtRidge): on the survey trail, facing the ridge site.
local function ridgeTestSpawn(slot: number): CFrame?
	if not (RunService:IsStudio() and GameConfig.Debug.SpawnAtRidge) then
		return nil
	end
	local base = WorldLayout.RidgeSite.TestSpawn + Vector3.new(0, ROOT_HEIGHT, (slot - 2.5) * 3)
	return CFrame.lookAt(base, base + Vector3.new(1, 0, 0))
end

function PlayerService.SpawnPlayer(player: Player)
	if player.Parent ~= Players or not isInGame(player) then
		return
	end
	local spawnCFrame = nil
	if SessionService.GetPhase() == Constants.Phases.Playing then
		spawnCFrame = teammateSpawn(player)
	end
	spawnCFrame = spawnCFrame or researchTestSpawn(spawnSlot(player)) or northfieldTestSpawn(spawnSlot(player))
		or ridgeTestSpawn(spawnSlot(player)) or WorldService.GetSpawnCFrame(spawnSlot(player))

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
	if existing and coroutine.status(existing) == "suspended" then
		task.cancel(existing)
	end
	player:SetAttribute(Attr.RespawnAt, workspace:GetServerTimeNow() + GameConfig.RespawnDelay)
	respawnThreads[player] = task.delay(GameConfig.RespawnDelay, function()
		respawnThreads[player] = nil
		player:SetAttribute(Attr.RespawnAt, nil)
		if isInGame(player) then
			PlayerService.SpawnPlayer(player)
		end
	end)
end

-- Player.CharacterAdded fires BEFORE the character is parented to the Workspace (Roblox
-- documents this). Waits until it is there; false if it was replaced or never arrived.
local function waitUntilInWorkspace(player: Player, character: Model, timeout: number): boolean
	local deadline = os.clock() + timeout
	while not character:IsDescendantOf(workspace) do
		if player.Character ~= character or player.Parent ~= Players or os.clock() > deadline then
			return false
		end
		task.wait()
	end
	return true
end

local function onCharacterAdded(player: Player, character: Model)
	local previous = characterTroves[player]
	if previous then
		previous:Clean()
	end
	local trove = Trove.new()
	characterTroves[player] = trove

	local humanoid = character:WaitForChild("Humanoid", 10) :: Humanoid?
	if not humanoid then
		warn(("[PlayerService] %s's character has no Humanoid; it is not set up"):format(player.Name))
		return
	end
	if not waitUntilInWorkspace(player, character, 10) then
		if player.Character == character and player.Parent == Players then
			warn(("[PlayerService] %s's character never reached the Workspace; it is not set up"):format(player.Name))
		end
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
end

-- Spawns a player who has just entered the game (LobbyService sets InGame first).
function PlayerService.EnterGame(player: Player)
	WorldService.WaitUntilReady()
	if player.Parent == Players and isInGame(player) and player.Character == nil then
		PlayerService.SpawnPlayer(player)
	end
end

local function onPlayerRemoving(player: Player)
	pendingSpawns[player] = nil
	local thread = respawnThreads[player]
	if thread then
		if coroutine.status(thread) == "suspended" then
			task.cancel(thread)
		end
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
