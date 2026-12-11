--[[
	Chapter 3: The Forest (Phase 9a)
	Friday night. Server script for the chapter's scripted moments. The quest
	(Data/Quests the_forest) tracks progress; this module reacts to its steps:

	  (start)      Chapter 2's ending drops the party on the logging road (Begin)
	  find_camp    reach the hidden camp west of the logging road     (quest data)
	  meet_dawes   when someone comes close, Dawes steps out from behind his trailer and
	               talks to the party (conversation dawes_meet)       (scripted here)
	  survey_line  follow the survey stakes to the vent compound      (quest data)
	  watch        a man in a trance walks up the trail; the gate and the lift door open
	               for him, he goes in, everything closes again       (scripted here)
	  intake_log   the clipboard in the gate house (readable from now on)  (quest data)
	  meet_arthur  Arthur waits at the lookout: conversation arthur_pickup  (quest data)
	  -> cutscene chapter3_end, home, free roam until Chapter 4 exists (Phase 9b)
	     (checkpoint "chapter3_done")

	The Northfield guards at the compound (EnemyService group "ridge") are on duty from the
	start of the chapter. Scenes that wait for the party (Dawes, the man in the trance)
	watch the players' distance; they stop when their step is no longer the current one.
	Each scripted step completes even if something in it fails (pcall).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared.Config.Game)
local Constants = require(Shared.Constants)
local WorldLayout = require(Shared.Data.WorldLayout)

local Services = script.Parent.Parent.Services
local NetServer = require(script.Parent.Parent.Net.NetServer)
local DialogueService = require(Services.DialogueService)
local EnemyService = require(Services.EnemyService)
local EnvironmentService = require(Services.EnvironmentService)
local NPCService = require(Services.NPCService)
local PlayerService = require(Services.PlayerService)
local QuestService = require(Services.QuestService)
local SessionService = require(Services.SessionService)
local Interactive = require(script.Parent.Parent.World.Builder.Interactive)
local Chapter1 = require(script.Parent.Chapter1)
local Chapter2 = require(script.Parent.Chapter2)

local Attr = Constants.Attributes

local QUEST = "the_forest"

local MORNING_HOUR = 8.5 -- the morning after: free roam

local camp = WorldLayout.HiddenCamp
local dawesSpot = WorldLayout.DawesSpot
local ridge = WorldLayout.RidgeSite
local GATE = Vector3.new(ridge.Fence.MinX, 0, ridge.Fence.GateZ)
local DAWES_RADIUS = 28 -- a player this close to the camp's centre brings Dawes out
local ARTHUR_SPOT = WorldLayout.RangerLookout.Center + Vector3.new(-14, 0, 19)
local LIFT_INSIDE = Vector3.new(ridge.LiftHouse.Center.X - ridge.LiftHouse.Size.X / 2 + 2.2, 0,
	ridge.LiftHouse.Center.Z) -- in the alcove behind the roller door (Layout/RidgeSite)

local Chapter3 = {}

local story: any = nil -- StoryService (passed in Init to avoid a require cycle)
local scenes: { [string]: boolean } = {} -- scenes running now (never twice at once)
local closedFrames: { [BasePart]: CFrame } = {} -- the gate and the lift door, closed

local function isCurrent(stepId: string): boolean
	local questId, current = QuestService.GetCurrent()
	return questId == QUEST and current == stepId
end

local function setInterference(value: number)
	workspace:SetAttribute(Attr.SignalInterference, if value > 0 then value else nil)
end

-- Waits until a living player is within `radius` of `position` while the step lasts.
-- Returns false if the step ended first.
local function waitForPlayerNear(position: Vector3, radius: number, stepId: string): boolean
	while isCurrent(stepId) do
		local _, distance = story.NearestPlayer(position)
		if distance <= radius then
			return true
		end
		task.wait(0.5)
	end
	return false
end

local function faceNearestPlayer(npcId: string)
	local position = NPCService.GetRootPosition(npcId)
	local player = position and story.NearestPlayer(position)
	local character = player and player.Character
	if character then
		NPCService.FaceTowards(npcId, character:GetPivot().Position)
	end
end

-- Runs a scene once at a time; a failing scene only warns.
local function runScene(name: string, scene: () -> ())
	if scenes[name] then
		return
	end
	scenes[name] = true
	local ok, err = pcall(scene)
	scenes[name] = nil
	if not ok then
		warn(("[Chapter3] scene '%s' failed: %s"):format(name, tostring(err)))
	end
end

--[[ Dawes ---------------------------------------------------------------------------------- ]]

local function runDawes()
	if not waitForPlayerNear(camp.Center, DAWES_RADIUS, "meet_dawes") then
		return
	end
	NetServer.FireAllClients("PlaySound", "TinCans", camp.Center)
	story.Caption("cap.ch3.dawes", 4, "npc.stranger")
	NPCService.Spawn("dawes", CFrame.lookAt(dawesSpot.Hidden, dawesSpot.Meet))
	NPCService.SetFlashlight("dawes", false)
	NPCService.WalkTo("dawes", { dawesSpot.Meet })
	faceNearestPlayer("dawes")
	NPCService.SetDialogue("dawes", "dawes_meet")
	if isCurrent("meet_dawes") then
		-- if it cannot start now (another party conversation), the party talks to him
		DialogueService.StartConversation("dawes_meet", nil)
	end
end

-- After the conversation Dawes goes back behind his trailer and is gone.
local function dawesLeaves()
	if not NPCService.Get("dawes") then
		return
	end
	NPCService.SetDialogue("dawes", nil)
	story.WaitForPartyConversation(10)
	NPCService.WalkTo("dawes", { dawesSpot.Hidden })
	NPCService.Despawn("dawes")
end

--[[ The man in the trance -------------------------------------------------------------------- ]]

-- Where a moving prop sits when closed (remembered the first time it moves).
local function closedFrame(part: BasePart): CFrame
	local frame = closedFrames[part]
	if not frame then
		frame = part.CFrame
		closedFrames[part] = frame
	end
	return frame
end

local function tween(instance: Instance, seconds: number, goal: { [string]: any })
	local animation = TweenService:Create(instance, TweenInfo.new(seconds, Enum.EasingStyle.Sine,
		Enum.EasingDirection.InOut), goal)
	animation:Play()
	return animation
end

-- Slides the gate in the west fence open (north) or closed. Yields `seconds`.
local function moveGate(open: boolean, seconds: number)
	local gate = story.GetProp("RidgeGate")
	if not gate or not gate:IsA("BasePart") then
		return
	end
	local closed = closedFrame(gate)
	NetServer.FireAllClients("PlaySound", "GateMotor", gate.Position)
	tween(gate, seconds, { CFrame = if open then closed * CFrame.new(0, 0, -(ridge.Fence.GateWidth + 0.5)) else closed })
	task.wait(seconds)
end

-- Rolls the lift house door up or down, with the red glow behind it. Yields `seconds`.
local function moveLiftDoor(open: boolean, seconds: number)
	local door = story.GetProp("RidgeLiftDoor")
	local glow = story.GetProp("RidgeLiftGlow")
	local light = glow and glow:FindFirstChildOfClass("PointLight")
	if open and light then
		light.Enabled = true
	end
	if door and door:IsA("BasePart") then
		local closed = closedFrame(door)
		NetServer.FireAllClients("PlaySound", "GateMotor", door.Position)
		tween(door, seconds, { CFrame = if open then closed + Vector3.new(0, door.Size.Y, 0) else closed })
	end
	task.wait(seconds)
	if not open and light then
		light.Enabled = false
	end
end

-- Nobody stays shut in the alcove behind the roller door: players in it are put outside.
local function clearAlcove()
	local house = ridge.LiftHouse
	local front = house.Center.X - house.Size.X / 2
	for _, player in story.InGamePlayers() do
		local character, _, root = PlayerService.GetAliveCharacter(player)
		if character and root then
			local position = root.Position
			if position.X > front - 0.5 and position.X < front + 4
				and math.abs(position.Z - house.Center.Z) < 4.5 then
				local outside = Vector3.new(front - 4, position.Y, house.Center.Z)
				character:PivotTo(CFrame.lookAt(outside, outside - Vector3.xAxis))
			end
		end
	end
end

local function runListener()
	if SessionService.GetFlag("SawListener") == true then
		QuestService.CompleteStep(QUEST, "watch")
		return
	end
	if not waitForPlayerNear(GATE, ridge.ListenerTriggerRadius, "watch") then
		return
	end
	local path = ridge.ListenerPath
	local ok, err = pcall(function()
		NPCService.Spawn("listener", CFrame.lookAt(path[1], path[2]))
		story.Caption("cap.ch3.listener.1", 6)
		setInterference(0.25)
		-- up the survey trail to the gate
		NPCService.WalkTo("listener", { path[2], path[3], path[4] })
		setInterference(0.45)
		story.Caption("cap.ch3.listener.2", 5)
		task.spawn(moveGate, true, 3.5)
		NPCService.WalkTo("listener", { path[5], path[6], path[7] })
		NPCService.FaceTowards("listener", LIFT_INSIDE)
		task.spawn(moveGate, false, 4)
		moveLiftDoor(true, 3.5)
		story.Caption("cap.ch3.listener.3", 6)
		NPCService.WalkTo("listener", { LIFT_INSIDE })
		task.wait(1)
		moveLiftDoor(false, 3.5)
		NPCService.Despawn("listener")
		clearAlcove()
		setInterference(0)
		story.Caption("cap.ch3.listener.4", 6)
	end)
	-- whatever happened: the compound is closed again and the step completes
	setInterference(0)
	NPCService.Despawn("listener")
	if not ok then
		warn("[Chapter3] the man in the trance:", err)
		pcall(moveGate, false, 0.5)
		pcall(moveLiftDoor, false, 0.5)
		clearAlcove()
	end
	SessionService.SetFlag("SawListener", true)
	QuestService.CompleteStep(QUEST, "watch")
end

--[[ The intake log and Arthur ------------------------------------------------------------- ]]

-- The clipboard in the gate house becomes readable when the party needs it.
local function openIntakeLog()
	local clipboard = story.GetProp("RidgeClipboard")
	if clipboard and clipboard:IsA("BasePart") and clipboard:GetAttribute(Attr.DocumentId) == nil then
		Interactive.Readable(clipboard, "intake_log", "prompt.read")
	end
end

local function placeArthur()
	local clearing = WorldLayout.RangerLookout.Center
	NPCService.Spawn("arthur", CFrame.lookAt(ARTHUR_SPOT, clearing))
	NPCService.SetFlashlight("arthur", true)
	NPCService.SetDialogue("arthur", "arthur_pickup")
end

--[[ The end of the chapter ---------------------------------------------------------------- ]]

-- The world after Chapter 3: free roam, the compound stays guarded.
local function startFreeRoam()
	QuestService.StartQuest("free_roam")
	EnemyService.SetGroupActive("ridge", true)
end

local function runEnding()
	NPCService.SetDialogue("arthur", nil)
	story.WaitForPartyConversation(10)
	story.PlayCutscene("chapter3_end", {
		{
			-- home, the next morning
			At = 13,
			Run = function()
				NPCService.Despawn("arthur")
				EnvironmentService.SetClock(MORNING_HOUR)
				story.MovePartyHome()
			end,
		},
	})
	startFreeRoam()
	story.ReachCheckpoint("chapter3_done")
end

--[[ Chapter interface ------------------------------------------------------------------------ ]]

function Chapter3.Init(storyService)
	story = storyService

	QuestService.StepStarted:Connect(function(questId: string, stepId: string)
		if questId ~= QUEST then
			return
		end
		if stepId == "meet_dawes" then
			runScene("dawes", runDawes)
		elseif stepId == "survey_line" then
			runScene("dawes_leaves", dawesLeaves)
		elseif stepId == "watch" then
			runScene("listener", runListener)
		elseif stepId == "intake_log" then
			openIntakeLog()
		elseif stepId == "meet_arthur" then
			story.Caption("cap.ch3.arthur_radio", 6, "npc.arthur.name")
			runScene("arthur", placeArthur)
		end
	end)

	QuestService.QuestCompleted:Connect(function(questId: string)
		if questId == QUEST then
			task.spawn(runEnding)
		end
	end)
end

-- Called by Chapter 2's ending while the screen is black. The hidden camp and the compound
-- may have been visited in free roam already: those visits do not count for this chapter.
function Chapter3.Begin()
	QuestService.Forget("ZoneEntered", "HiddenCamp")
	QuestService.Forget("ZoneEntered", "RidgeSite")
	EnemyService.SetGroupActive("ridge", true)
	QuestService.StartQuest(QUEST)
end

-- Continuing at the start of the chapter: Arthur dropped the party at the logging road, so
-- that is where it goes once everyone has a character (waits at most 15 s; players without
-- one by then start at home). Not with the Studio test spawn at the ridge.
local function movePartyToDropOff()
	if RunService:IsStudio() and GameConfig.Debug.SpawnAtRidge then
		return
	end
	local deadline = os.clock() + 15
	while os.clock() < deadline do
		local players = story.InGamePlayers()
		local ready = #players > 0
		for _, player in players do
			if not PlayerService.GetAliveCharacter(player) then
				ready = false
			end
		end
		if ready then
			break
		end
		task.wait(0.5)
	end
	story.MoveParty(WorldLayout.DropOffSpots())
end

-- Continuing a saved game from the start of Chapter 3 (at night, at the logging road) or
-- after it (free roam, the next morning, at home).
function Chapter3.Resume(checkpointId: string): boolean
	if checkpointId ~= "chapter2_done" and checkpointId ~= "chapter3_done" then
		return false
	end
	Chapter1.RestoreWorld()
	Chapter2.RestoreWorld()
	if checkpointId == "chapter2_done" then
		-- events saved since the checkpoint are this chapter's progress: they count
		EnvironmentService.SetClock(21.5)
		EnemyService.SetGroupActive("ridge", true)
		task.spawn(movePartyToDropOff)
		QuestService.StartQuest(QUEST)
	else
		QuestService.MarkCompleted(QUEST)
		EnvironmentService.SetClock(MORNING_HOUR)
		startFreeRoam()
	end
	return true
end

return Chapter3
