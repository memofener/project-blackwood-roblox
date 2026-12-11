--[[
	LobbyService
	The session flow: main menu (Lobby) -> opening cinematic (Intro) -> game (Playing).

	Lobby:
	  - Every player starts in the main menu without a character (Player.InGame = false).
	  - The host (SessionService) can start at any time (LobbyStart).
	  - Otherwise, once every player is ready (LobbySetReady), a short countdown starts
	    (SessionState.StartCountdownEndsAt). Anyone un-readying or a new player joining
	    cancels it.
	Start:
	  - Phase -> Intro, every player enters the game (character spawns in the house), the
	    intro cutscene plays for everyone, Phase -> Playing, GameStarted fires (the story
	    begins: StoryService).
	Late join:
	  - A player who joins after the start stays in the menu (with a recap of the story so
	    far) until they press "Join"; RequestJoinGame then spawns them next to the party.
	Saves (Phase 7):
	  - Nobody enters the world before their data is loaded (DataService), so the saved
	    inventory is in place before the first character spawns.
	  - The party starts from the HOST's save: LobbyStart "Continue" (also the ready
	    countdown) continues from the host's checkpoint, if there is one, and skips the
	    intro; "New" resets the host's progress, items and rewards and starts the story
	    over. SessionState.HostCheckpoint tells every menu what "Continue" means.

	Every decision is made here on the server; clients only send intent.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Constants = require(Shared.Constants)
local Checkpoints = require(Shared.Data.Checkpoints)
local SaveData = require(Shared.Modules.SaveData)
local EnvironmentConfig = require(Shared.Config.Environment)
local GameConfig = require(Shared.Config.Game)
local Signal = require(Shared.Modules.Signal)

local NetServer = require(script.Parent.Parent.Net.NetServer)
local CutsceneService = require(script.Parent.CutsceneService)
local DataService = require(script.Parent.DataService)
local EnvironmentService = require(script.Parent.EnvironmentService)
local FlashlightService = require(script.Parent.FlashlightService)
local FocusService = require(script.Parent.FocusService)
local InventoryService = require(script.Parent.InventoryService)
local PlayerService = require(script.Parent.PlayerService)
local SessionService = require(script.Parent.SessionService)
local WorldService = require(script.Parent.WorldService)

local Attr = Constants.Attributes
local Phases = Constants.Phases

local LobbyService = {}

-- Fired once, after the intro, when the party is in the world and the story can begin.
-- (snapshot) the host's saved story state when continuing, nil for a new story.
LobbyService.GameStarted = Signal.new()

-- How long a start waits for the host's data before it starts without it.
local HOST_DATA_TIMEOUT = 15
-- How long entering the game waits for the player's own data (load failures kick).
local PLAYER_DATA_TIMEOUT = 90

local starting = false
local countdownThread: thread? = nil

local function cancelCountdown()
	if countdownThread then
		if coroutine.status(countdownThread) == "suspended" then
			task.cancel(countdownThread)
		end
		countdownThread = nil
	end
	SessionService.Set(Attr.StartCountdownEndsAt, nil)
end

local function enterGame(player: Player)
	if player.Parent ~= Players or player:GetAttribute(Attr.InGame) == true then
		return
	end
	player:SetAttribute(Attr.Ready, false)
	player:SetAttribute(Attr.InGame, true)
	FocusService.Refresh(player)
	task.spawn(function()
		-- the saved inventory must be in place before the first character exists
		if DataService.WaitForData(player, PLAYER_DATA_TIMEOUT) then
			PlayerService.EnterGame(player)
		elseif player.Parent == Players then
			warn(("[LobbyService] %s entered the game without loaded data"):format(player.Name))
			PlayerService.EnterGame(player)
		end
	end)
end

local function refreshHostCheckpoint()
	local host = SessionService.GetHost()
	local data = if host then DataService.Get(host) else nil
	SessionService.Set(Attr.HostCheckpoint, if data then data.Story.Checkpoint else nil)
end

-- Studio only (Config/Game Debug.StartAtCheckpoint): a made-up saved story at that
-- checkpoint, with the flags a party normally has there (the checkpoint's TestFlags).
local function debugSnapshot()
	local checkpointId = GameConfig.Debug.StartAtCheckpoint
	if not RunService:IsStudio() or type(checkpointId) ~= "string" then
		return nil
	end
	local checkpoint = SaveData.GetCheckpoint(Checkpoints, checkpointId)
	if not checkpoint then
		warn(("[LobbyService] Debug.StartAtCheckpoint: unknown checkpoint '%s'"):format(checkpointId))
		return nil
	end
	local story = SaveData.DefaultStory()
	story.Checkpoint = checkpointId
	for _, flag in checkpoint.TestFlags or {} do
		story.Flags[flag] = true
	end
	print(("[LobbyService] Studio test: the story starts at checkpoint '%s'"):format(checkpointId))
	return story
end

-- mode: "Continue" (from the host's checkpoint, if any) or "New" (start over).
local function startGame(mode: string)
	if starting or SessionService.GetPhase() ~= Phases.Lobby then
		return
	end
	starting = true
	cancelCountdown()
	WorldService.WaitUntilReady()

	local snapshot = nil
	local host = SessionService.GetHost()
	local hostData = if host then DataService.WaitForData(host, HOST_DATA_TIMEOUT) else nil
	if host and hostData then
		if mode == "New" then
			if DataService.ResetProgress(host) then
				InventoryService.ResetForNewGame(host)
				FlashlightService.ResetForNewGame(host)
			end
		elseif hostData.Story.Checkpoint then
			snapshot = SaveData.Copy(hostData.Story)
		end
	elseif host then
		warn("[LobbyService] the host's data is not loaded; starting a new story without it")
	end
	refreshHostCheckpoint()
	snapshot = debugSnapshot() or snapshot

	-- the story always opens at the same hour, however long the lobby took
	EnvironmentService.SetClock(EnvironmentConfig.StartClockTime, false)

	SessionService.SetPhase(Phases.Intro)
	for _, player in Players:GetPlayers() do
		enterGame(player)
	end

	-- a continued story does not show the opening again
	local skipIntro = snapshot ~= nil or (RunService:IsStudio() and GameConfig.Debug.SkipIntro)
	if not skipIntro then
		CutsceneService.Play("intro")
	end

	SessionService.SetPhase(Phases.Playing)
	LobbyService.GameStarted:Fire(snapshot)
end

local function evaluateReady()
	if starting or SessionService.GetPhase() ~= Phases.Lobby then
		return
	end
	local players = Players:GetPlayers()
	local allReady = #players > 0
	for _, player in players do
		if player:GetAttribute(Attr.Ready) ~= true then
			allReady = false
			break
		end
	end
	if allReady and not countdownThread then
		SessionService.Set(Attr.StartCountdownEndsAt, workspace:GetServerTimeNow() + GameConfig.ReadyCountdown)
		countdownThread = task.delay(GameConfig.ReadyCountdown, function()
			countdownThread = nil
			startGame("Continue")
		end)
	elseif not allReady and countdownThread then
		cancelCountdown()
	end
end

local function onPlayerAdded(player: Player)
	if player:GetAttribute(Attr.InGame) == nil then
		player:SetAttribute(Attr.InGame, false)
	end
	if player:GetAttribute(Attr.Ready) == nil then
		player:SetAttribute(Attr.Ready, false)
	end
	evaluateReady()
end

function LobbyService.HasStarted(): boolean
	return starting
end

function LobbyService.Init()
	NetServer.On("LobbySetReady", function(player, ready: boolean)
		if SessionService.GetPhase() ~= Phases.Lobby or starting then
			return
		end
		player:SetAttribute(Attr.Ready, ready)
		evaluateReady()
	end)

	NetServer.On("LobbyStart", function(player, mode: string)
		if SessionService.IsHost(player) then
			startGame(mode)
		end
	end)

	SessionService.HostChanged:Connect(refreshHostCheckpoint)
	DataService.Loaded:Connect(function()
		task.defer(refreshHostCheckpoint)
	end)

	NetServer.On("RequestJoinGame", function(player)
		if SessionService.GetPhase() == Phases.Lobby or player:GetAttribute(Attr.InGame) == true then
			return
		end
		enterGame(player)
		for _, other in Players:GetPlayers() do
			if other ~= player and other:GetAttribute(Attr.InGame) == true then
				NetServer.FireClient("Notify", other, {
					Key = "notify.player_joined",
					Args = { player = player.DisplayName },
					Kind = "Party",
				})
			end
		end
	end)

	Players.PlayerAdded:Connect(onPlayerAdded)
	Players.PlayerRemoving:Connect(function(player)
		if player:GetAttribute(Attr.InGame) == true then
			for _, other in Players:GetPlayers() do
				if other ~= player and other:GetAttribute(Attr.InGame) == true then
					NetServer.FireClient("Notify", other, {
						Key = "notify.player_left",
						Args = { player = player.DisplayName },
						Kind = "Party",
					})
				end
			end
		end
		task.defer(evaluateReady)
	end)
	for _, player in Players:GetPlayers() do
		onPlayerAdded(player)
	end
end

function LobbyService.Start()
	-- the clock stands still behind the menu (night view) until the game starts
	if SessionService.GetPhase() == Phases.Lobby then
		EnvironmentService.SetClock(EnvironmentConfig.StartClockTime, true)
	end
	if RunService:IsStudio() and GameConfig.Debug.SkipLobby then
		WorldService.WaitUntilReady()
		while #Players:GetPlayers() == 0 do
			Players.PlayerAdded:Wait()
		end
		startGame("Continue")
	end
end

return LobbyService
