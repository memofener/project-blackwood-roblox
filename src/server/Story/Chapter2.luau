--[[
	Chapter 2: The First Clue (Phase 9a)
	Friday, 18 October, morning. Server script for the chapter's scripted moments. The quest
	(Data/Quests first_clue) tracks progress; this module reacts to its steps:

	  (start)      the party slept (quest night_ends, the couch in the house): cutscene
	               chapter2_intro, morning, the shops open, checkpoint "chapter2_started"
	  go_workshop  reach Arthur's workshop on Main Street          (quest data)
	  talk_arthur  conversation arthur_workshop                    (quest data)
	  restore      Arthur restores Ethan's recording: cutscene "restoration"  (scripted)
	  listen       conversation arthur_signal, started right away  (quest data)
	  investigate  the Gazette archive (Dana unlocks it), Officer Cole, Ethan's mother
	               Laura at the hospital; checkpoint "chapter2_investigation"  (quest data)
	  report       back to Arthur: conversation arthur_report      (quest data)
	  -> cutscene chapter2_end: Arthur alone with an old photo; at night Arthur drives the
	     party to the logging road and Chapter 3 begins (checkpoint "chapter2_done").

	Chapter 2 has no Begin(): it starts when the party sleeps (quest night_ends, which
	Chapter 1 starts).

	Everything here runs on the server and is seen by every player in the game. Each
	scripted step completes even if something in it fails (pcall), so the party can never
	get stuck. Quest steps can complete the moment they start (an event that already
	happened); the handlers check that their step is still the current one.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Constants = require(Shared.Constants)
local WorldLayout = require(Shared.Data.WorldLayout)

local Services = script.Parent.Parent.Services
local NetServer = require(script.Parent.Parent.Net.NetServer)
local DialogueService = require(Services.DialogueService)
local EnvironmentService = require(Services.EnvironmentService)
local NPCService = require(Services.NPCService)
local QuestService = require(Services.QuestService)
local SessionService = require(Services.SessionService)
local Chapter1 = require(script.Parent.Chapter1)

local Attr = Constants.Attributes

local QUEST = "first_clue"

local MORNING_HOUR = 8.2
local EVENING_HOUR = 19.4
local NIGHT_HOUR = 21.5

-- Arthur's workshop (World/Layout/Workshop): building-local points to world space
local workshop = WorldLayout.Workshop
local workshopFrame = WorldLayout.LotCFrame(workshop.Lot) * CFrame.new(0, 0.8 + workshop.FloorTop, 0)
local ARTHUR_SPOT = workshopFrame:PointToWorldSpace(workshop.ArthurSpot)
local BENCH = workshopFrame:PointToWorldSpace(workshop.Bench)

-- town NPCs of this chapter and their conversations (from the investigate step on)
local TOWN_NPCS = {
	dana = "dana_talk",
	cole = "cole_talk",
	laura = "laura_talk",
}

local Chapter2 = {}

local story: any = nil -- StoryService (passed in Init to avoid a require cycle)

local function isCurrent(stepId: string): boolean
	local questId, current = QuestService.GetCurrent()
	return questId == QUEST and current == stepId
end

local function setInterference(value: number)
	workspace:SetAttribute(Attr.SignalInterference, if value > 0 then value else nil)
end

-- The oscilloscope on Arthur's bench: dark, or showing the restored signal.
local function setScope(on: boolean)
	local screen = story.GetProp("WorkshopScope")
	if not screen or not screen:IsA("BasePart") then
		return
	end
	screen.Material = if on then Enum.Material.Neon else Enum.Material.SmoothPlastic
	screen.Color = if on then Color3.fromRGB(90, 255, 140) else Color3.fromRGB(24, 34, 28)
	local light = screen:FindFirstChildOfClass("SurfaceLight")
	if light then
		light.Enabled = on
	end
end

local function faceNearestPlayer(npcId: string)
	local position = NPCService.GetRootPosition(npcId)
	local player = position and story.NearestPlayer(position)
	local character = player and player.Character
	if character then
		NPCService.FaceTowards(npcId, character:GetPivot().Position)
	end
end

-- Arthur at his bench, facing the doorway from the shop.
local function placeArthur()
	if not NPCService.Get("arthur") then
		NPCService.Spawn("arthur", CFrame.lookAt(ARTHUR_SPOT, ARTHUR_SPOT - Vector3.zAxis))
	end
	NPCService.SetFlashlight("arthur", false)
end

local function placeTownNpcs()
	for npcId in TOWN_NPCS do
		local ok, err = pcall(NPCService.Spawn, npcId)
		if not ok then
			warn(("[Chapter2] could not place %s: %s"):format(npcId, tostring(err)))
		end
	end
end

local function openTownNpcs()
	for npcId, dialogueId in TOWN_NPCS do
		NPCService.SetDialogue(npcId, dialogueId)
	end
end

-- The town in the morning: the workshop and the Gazette open, Arthur and the people the
-- party will ask are in place, the couch has done its job.
local function setupMorning()
	EnvironmentService.SetClock(MORNING_HOUR)
	story.SetTrigger("SleepCouch", false)
	story.SetDoorLocked("WorkshopDoor", false)
	story.SetDoorLocked("WorkshopBackDoor", false)
	story.SetDoorLocked("GazetteDoor", false)
	if SessionService.GetFlag("GazetteArchiveOpen") == true then
		story.SetDoorLocked("GazetteArchiveDoor", false)
	end
	placeArthur()
	placeTownNpcs()
end

--[[ Morning ----------------------------------------------------------------------------- ]]

local function runMorning()
	story.WaitForPartyConversation(10) -- the vote's last line
	story.PlayCutscene("chapter2_intro", {
		{
			At = 1,
			Run = function()
				setupMorning()
				story.MovePartyHome()
			end,
		},
	})
	QuestService.StartQuest(QUEST)
	story.ReachCheckpoint("chapter2_started")
end

--[[ The restoration ----------------------------------------------------------------------- ]]

local function runRestoration()
	local ok, err = pcall(function()
		NPCService.SetDialogue("arthur", nil)
		NPCService.FaceTowards("arthur", BENCH)
		story.Caption("cap.ch2.restore", 4, "npc.arthur.name")
		task.wait(2.5)
		local scope = story.GetProp("WorkshopScope")
		local soundAt = if scope and scope:IsA("BasePart") then scope.Position else BENCH
		story.PlayCutscene("restoration", {
			{
				At = 1.5,
				Run = function()
					setScope(true)
					NetServer.FireAllClients("PlaySound", "RestoredSignal", soundAt)
				end,
			},
			{ At = 9.5, Run = function()
				setInterference(0.35)
			end },
			{ At = 13.5, Run = function()
				setInterference(0)
			end },
		})
	end)
	setInterference(0)
	setScope(true)
	if not ok then
		warn("[Chapter2] the restoration failed:", err)
	end
	QuestService.CompleteStep(QUEST, "restore")
end

local function startListening()
	NPCService.SetDialogue("arthur", "arthur_signal")
	faceNearestPlayer("arthur")
	task.wait(1)
	if isCurrent("listen") then
		-- a party conversation: everyone hears what is on the tape together. If it cannot
		-- start now (another party conversation), the party talks to Arthur themselves.
		DialogueService.StartConversation("arthur_signal", nil)
	end
end

--[[ The end of the chapter ---------------------------------------------------------------- ]]

-- In front of the workshop, on the sidewalk (while Arthur sits alone inside).
local function sidewalkSpots(): { CFrame }
	local spots = {}
	for _, x in { -4, 0, 4, 8 } do
		local position = workshopFrame:PointToWorldSpace(Vector3.new(x, 0, 0)) + Vector3.new(0, 0, -6)
		position = Vector3.new(position.X, 0.8, position.Z)
		table.insert(spots, CFrame.lookAt(position, position - Vector3.zAxis))
	end
	return spots
end

local function runEnding()
	NPCService.SetDialogue("arthur", nil)
	story.WaitForPartyConversation(10)
	story.PlayCutscene("chapter2_end", {
		{
			-- evening: the party has gone, Arthur looks at the photo on his bench
			At = 0.8,
			Run = function()
				EnvironmentService.SetClock(EVENING_HOUR)
				story.MoveParty(sidewalkSpots())
				local photo = story.GetProp("ArthurPhoto")
				if photo and photo:IsA("BasePart") then
					NPCService.FaceTowards("arthur", photo.Position)
				end
				for npcId in TOWN_NPCS do
					NPCService.Despawn(npcId)
				end
			end,
		},
		{
			-- night: Arthur has driven the party to the logging road and left
			At = 12.8,
			Run = function()
				EnvironmentService.SetClock(NIGHT_HOUR)
				NPCService.Despawn("arthur")
				story.MoveParty(WorldLayout.DropOffSpots()) -- at the path to the hidden camp
				story.BeginChapter(3)
			end,
		},
	})
	story.ReachCheckpoint("chapter2_done")
end

--[[ Chapter interface ------------------------------------------------------------------------ ]]

function Chapter2.Init(storyService)
	story = storyService

	QuestService.StepStarted:Connect(function(questId: string, stepId: string)
		if questId ~= QUEST then
			return
		end
		if stepId == "talk_arthur" then
			NPCService.SetDialogue("arthur", "arthur_workshop")
		elseif stepId == "restore" then
			task.spawn(runRestoration)
		elseif stepId == "listen" then
			task.spawn(startListening)
		elseif stepId == "investigate" then
			NPCService.SetDialogue("arthur", nil)
			openTownNpcs()
			story.Caption("cap.ch2.investigate", 6, "npc.arthur.name")
			if story.GetCheckpoint() ~= "chapter2_investigation" then -- not when continuing from it
				story.ReachCheckpoint("chapter2_investigation")
			end
		elseif stepId == "report" then
			NPCService.SetDialogue("arthur", "arthur_report")
			story.Caption("cap.ch2.report", 5)
		end
	end)

	QuestService.QuestCompleted:Connect(function(questId: string)
		if questId == "night_ends" then
			task.spawn(runMorning)
		elseif questId == QUEST then
			task.spawn(runEnding)
		end
	end)
end

-- The world as Chapter 2 leaves it (continuing from a later chapter): the shop and the
-- Gazette are open, the scope shows the restored signal.
function Chapter2.RestoreWorld()
	QuestService.MarkCompleted("night_ends")
	QuestService.MarkCompleted(QUEST)
	story.SetTrigger("SleepCouch", false)
	story.SetDoorLocked("WorkshopDoor", false)
	story.SetDoorLocked("WorkshopBackDoor", false)
	story.SetDoorLocked("GazetteDoor", false)
	if SessionService.GetFlag("GazetteArchiveOpen") == true then
		story.SetDoorLocked("GazetteArchiveDoor", false)
	end
	setScope(true)
end

-- Continuing a saved game in Chapter 2 (the party starts at home, in the morning).
function Chapter2.Resume(checkpointId: string): boolean
	if checkpointId ~= "chapter2_started" and checkpointId ~= "chapter2_investigation" then
		return false
	end
	Chapter1.RestoreWorld()
	QuestService.MarkCompleted("night_ends")
	setupMorning()
	if checkpointId == "chapter2_investigation" then
		setScope(true)
		QuestService.StartQuest(QUEST, "investigate")
	else
		QuestService.StartQuest(QUEST)
	end
	return true
end

return Chapter2
