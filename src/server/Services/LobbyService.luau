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

	Every decision is made here on the server; clients only send intent.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Constants = require(Shared.Constants)
local EnvironmentConfig = require(Shared.Config.Environment)
local GameConfig = require(Shared.Config.Game)
local Signal = require(Shared.Modules.Signal)

local NetServer = require(script.Parent.Parent.Net.NetServer)
local CutsceneService = require(script.Parent.CutsceneService)
local EnvironmentService = require(script.Parent.EnvironmentService)
local FocusService = require(script.Parent.FocusService)
local PlayerService = require(script.Parent.PlayerService)
local SessionService = require(script.Parent.SessionService)
local WorldService = require(script.Parent.WorldService)

local Attr = Constants.Attributes
local Phases = Constants.Phases

local LobbyService = {}

-- Fired once, after the intro, when the party is in the world and the story can begin.
LobbyService.GameStarted = Signal.new()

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
	task.spawn(PlayerService.EnterGame, player)
end

local function startGame()
	if starting or SessionService.GetPhase() ~= Phases.Lobby then
		return
	end
	starting = true
	cancelCountdown()
	WorldService.WaitUntilReady()
	-- the story always opens at the same hour, however long the lobby took
	EnvironmentService.SetClock(EnvironmentConfig.StartClockTime, false)

	SessionService.SetPhase(Phases.Intro)
	for _, player in Players:GetPlayers() do
		enterGame(player)
	end

	local skipIntro = RunService:IsStudio() and GameConfig.Debug.SkipIntro
	if not skipIntro then
		CutsceneService.Play("intro")
	end

	SessionService.SetPhase(Phases.Playing)
	LobbyService.GameStarted:Fire()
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
			startGame()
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

	NetServer.On("LobbyStart", function(player)
		if SessionService.IsHost(player) then
			startGame()
		end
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
		startGame()
	end
end

return LobbyService
