--[[
	CutsceneService
	Starts story cutscenes (Data/Cutscenes) for the whole party, in sync.

	The server never moves cameras. It publishes which cutscene runs and when it started
	(SessionState: CutsceneId, CutsceneStartedAt in server time); every client renders the
	same timeline from that start time (CinematicController). A player who joins or
	finishes loading in the middle of a cutscene therefore jumps straight to the right
	moment (late-join safe).

	Skipping is a vote: every player in the game has to agree (CutsceneSkipVote).
	SessionState also carries CutsceneSkipVotes / CutsceneSkipNeeded for the UI.

	  local skipped = CutsceneService.Play("intro")   -- yields until it has ended
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Constants = require(Shared.Constants)
local Cutscenes = require(Shared.Data.Cutscenes)
local Signal = require(Shared.Modules.Signal)

local NetServer = require(script.Parent.Parent.Net.NetServer)
local FocusService = require(script.Parent.FocusService)
local SessionService = require(script.Parent.SessionService)

local Attr = Constants.Attributes

-- Clients start rendering slightly in the future, so the attribute change reaches them
-- before the first frame of the cutscene is due.
local START_LEAD = 0.35

local CutsceneService = {}

-- seconds between Play() and the cutscene's time 0 (clients start in sync)
CutsceneService.StartLead = START_LEAD

CutsceneService.Started = Signal.new() -- (cutsceneId)
CutsceneService.Ended = Signal.new() -- (cutsceneId, skipped)

type Running = {
	Id: string,
	Token: number,
	Skippable: boolean,
	Votes: { [Player]: boolean },
	Done: any, -- Signal fired once with (skipped)
	Finished: boolean,
}

local current: Running? = nil
local tokenCounter = 0

local function viewers(): { Player }
	local list = {}
	for _, player in Players:GetPlayers() do
		if player:GetAttribute(Attr.InGame) == true then
			table.insert(list, player)
		end
	end
	return list
end

local function finish(running: Running, skipped: boolean)
	if running.Finished then
		return
	end
	running.Finished = true
	running.Done:Fire(skipped)
end

-- Recounts votes (players leave, late joiners enter) and ends the cutscene if everyone
-- in the game has voted to skip.
local function updateVotes()
	local running = current
	if not running then
		return
	end
	local watching = viewers()
	local votes = 0
	for player in running.Votes do
		if player.Parent == Players and table.find(watching, player) then
			votes += 1
		else
			running.Votes[player] = nil
		end
	end
	SessionService.Set(Attr.CutsceneSkipVotes, votes)
	SessionService.Set(Attr.CutsceneSkipNeeded, #watching)
	if running.Skippable and votes > 0 and votes >= #watching then
		finish(running, true)
	end
end

function CutsceneService.IsPlaying(): boolean
	return current ~= nil
end

function CutsceneService.GetCurrent(): string?
	return if current then current.Id else nil
end

-- Plays a cutscene for everyone in the game. Yields until it ends; returns true if it
-- was skipped. A cutscene that is already running is ended first.
function CutsceneService.Play(cutsceneId: string): boolean
	local definition = Cutscenes[cutsceneId]
	assert(definition and not definition.Loop, ("unknown or looping cutscene '%s'"):format(tostring(cutsceneId)))
	if current then
		finish(current, true)
	end

	tokenCounter += 1
	local running: Running = {
		Id = cutsceneId,
		Token = tokenCounter,
		Skippable = definition.Skippable == true,
		Votes = {},
		Done = Signal.new(),
		Finished = false,
	}
	current = running

	local startTime = workspace:GetServerTimeNow() + START_LEAD
	SessionService.Set(Attr.CutsceneId, cutsceneId)
	SessionService.Set(Attr.CutsceneStartedAt, startTime)
	updateVotes()
	CutsceneService.Started:Fire(cutsceneId)

	-- streaming focus follows the cutscene
	local focusThread = task.spawn(function()
		for _, point in definition.Focus or {} do
			local delay = startTime + point.At - workspace:GetServerTimeNow()
			if delay > 0 then
				task.wait(delay)
			end
			if running.Finished then
				return
			end
			FocusService.SetCutsceneFocus(point.Position)
		end
	end)
	local timer = task.delay(START_LEAD + definition.Duration, finish, running, false)

	local skipped = if running.Finished then true else running.Done:Wait()

	-- Done can fire from inside the timer thread (Signal resumes us synchronously), and a
	-- thread that is not suspended cannot be cancelled: cancel only what is still waiting.
	for _, thread in { timer, focusThread } do
		if coroutine.status(thread) == "suspended" then
			task.cancel(thread)
		end
	end
	running.Done:DisconnectAll()
	if current == running then
		current = nil
		SessionService.Set(Attr.CutsceneId, nil)
		SessionService.Set(Attr.CutsceneStartedAt, nil)
		SessionService.Set(Attr.CutsceneSkipVotes, nil)
		SessionService.Set(Attr.CutsceneSkipNeeded, nil)
		FocusService.SetCutsceneFocus(nil)
	end
	CutsceneService.Ended:Fire(cutsceneId, skipped)
	return skipped
end

function CutsceneService.Init()
	NetServer.On("CutsceneSkipVote", function(player)
		local running = current
		if not running or not running.Skippable or player:GetAttribute(Attr.InGame) ~= true then
			return
		end
		running.Votes[player] = true
		updateVotes()
	end)

	local function watch(player: Player)
		player:GetAttributeChangedSignal(Attr.InGame):Connect(updateVotes)
	end
	Players.PlayerAdded:Connect(watch)
	for _, player in Players:GetPlayers() do
		watch(player)
	end
	Players.PlayerRemoving:Connect(function()
		task.defer(updateVotes)
	end)
end

return CutsceneService
