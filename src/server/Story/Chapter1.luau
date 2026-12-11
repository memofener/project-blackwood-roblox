--[[
	Chapter 1: The Disappearance
	Server script for the chapter's scripted moments. The quest (Data/Quests find_ethan)
	tracks progress; this module reacts to its steps:

	  read_note    Ethan's note in the house                  (quest data)
	  go_lookout   reach the lookout clearing                 (quest data)
	  search       Ethan's phone + the ranger's log           (quest data)
	  signal       the signal event: hum, the cab radio switches itself on, the new
	               padlock on the cab snaps open              (scripted here)
	  stranger     a flashlight comes up the logging road: Arthur  (scripted here)
	  talk_arthur  the party conversation                     (quest data)
	  -> chapter end cutscene, Arthur leaves. The party goes home: the blanket on the
	     couch (StoryTrigger "SleepCouch") starts the vote whether to sleep (quest
	     night_ends, Phase 9a). Sleeping starts Chapter 2 (server/Story/Chapter2).
	     Checkpoint "chapter1_done" (Phase 7: a party can continue from here).

	Everything here runs on the server and is seen by every player in the game. Each
	scripted step completes even if something in it fails (pcall), so the party can never
	get stuck.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Constants = require(Shared.Constants)
local GameConfig = require(Shared.Config.Game)
local WorldLayout = require(Shared.Data.WorldLayout)

local Services = script.Parent.Parent.Services
local NetServer = require(script.Parent.Parent.Net.NetServer)
local CutsceneService = require(Services.CutsceneService)
local EnemyService = require(Services.EnemyService)
local NPCService = require(Services.NPCService)
local PlayerService = require(Services.PlayerService)
local QuestService = require(Services.QuestService)

local Attr = Constants.Attributes

local QUEST = "find_ethan"
local lookout = WorldLayout.RangerLookout.Center

-- Arthur walks up the logging road into the clearing and stops in front of the cabin.
local ARTHUR_START = Vector3.new(233.5, 0, -505)
local ARTHUR_PATH = {
	Vector3.new(231, 0, -560),
	Vector3.new(230, 0, -585),
	Vector3.new(224, 0, -596),
	lookout + Vector3.new(-14, 0, 19), -- same spot as the chapter-end cutscene
}

local Chapter1 = {}

local story: any = nil -- StoryService (passed in Init to avoid a require cycle)

local function setInterference(value: number)
	workspace:SetAttribute(Attr.SignalInterference, if value > 0 then value else nil)
end

local function ramp(from: number, to: number, seconds: number)
	local steps = math.max(1, math.floor(seconds / 0.1))
	for index = 1, steps do
		setInterference(from + (to - from) * index / steps)
		task.wait(seconds / steps)
	end
end

-- Nearest player in the game to a position (for NPCs facing someone).
local function nearestPlayerPosition(position: Vector3): Vector3?
	local best, bestDistance = nil, math.huge
	for _, player in Players:GetPlayers() do
		local _, _, root = PlayerService.GetAliveCharacter(player)
		if root and player:GetAttribute(Attr.InGame) == true then
			local distance = (root.Position - position).Magnitude
			if distance < bestDistance then
				best, bestDistance = root.Position, distance
			end
		end
	end
	return best
end

local function switchRadio(on: boolean, strength: number)
	local dial = story.GetProp("LookoutRadio")
	if not dial or not dial:IsA("BasePart") then
		return
	end
	dial.Material = if on then Enum.Material.Neon else Enum.Material.SmoothPlastic
	dial.Color = if on then Color3.fromRGB(255, 70, 50) else Color3.fromRGB(30, 32, 30)
	local light = dial:FindFirstChildOfClass("PointLight")
	if light then
		light.Enabled = on
		light.Color = Color3.fromRGB(255, 70, 50)
		light.Brightness = 1.4 * strength
		light.Range = 12
	end
end

local function breakPadlock()
	local padlock = story.GetProp("LookoutPadlock")
	if padlock and padlock:IsA("BasePart") then
		NetServer.FireAllClients("PlaySound", "PadlockBreak", padlock.Position)
		padlock.Anchored = false
		padlock.CanCollide = true
		padlock.AssemblyLinearVelocity = Vector3.new(0, 4, -3)
		task.delay(20, function()
			if padlock.Parent then
				padlock:Destroy()
			end
		end)
	end
	local door = story.GetProp("LookoutCabDoor")
	if door then
		door:SetAttribute(Attr.Locked, false)
	end
end

-- About 14 seconds; the whole party experiences it, wherever they stand.
local function runSignalEvent()
	task.wait(2.5) -- let the finder read the last clue first
	local ok, err = pcall(function()
		local radio = story.GetProp("LookoutRadio")
		local radioPosition = if radio and radio:IsA("BasePart") then radio.Position else lookout
		NetServer.FireAllClients("PlaySound", "SignalHum", radioPosition)
		ramp(0, 0.6, 2)
		story.Caption("cap.signal.hum", 4.5)
		task.wait(3)

		switchRadio(true, 1)
		NetServer.FireAllClients("PlaySound", "RadioStatic", radioPosition)
		ramp(0.6, 1, 1)
		story.Caption("cap.signal.radio", 4.5)
		task.wait(4)

		breakPadlock()
		story.Caption("cap.signal.tone", 4.5)
		task.wait(3.5)

		ramp(1, 0, 2.5)
		switchRadio(true, 0.35) -- the radio keeps glowing faintly
		story.Caption("cap.signal.after", 4)
	end)
	setInterference(0)
	if not ok then
		warn("[Chapter1] signal event failed:", err)
		breakPadlock()
	end
	QuestService.CompleteStep(QUEST, "signal")
end

local function runStranger()
	task.wait(2)
	story.Caption("cap.stranger", 5)
	local ok, err = pcall(function()
		NPCService.Spawn("arthur", CFrame.lookAt(ARTHUR_START, ARTHUR_PATH[1]))
		NPCService.SetFlashlight("arthur", true)
		NPCService.WalkTo("arthur", ARTHUR_PATH)
		local target = nearestPlayerPosition(ARTHUR_PATH[#ARTHUR_PATH])
		if target then
			NPCService.FaceTowards("arthur", target)
		end
	end)
	if not ok then
		warn("[Chapter1] Arthur's arrival failed:", err)
		if not NPCService.Get("arthur") then
			local spot = ARTHUR_PATH[#ARTHUR_PATH]
			pcall(NPCService.Spawn, "arthur", CFrame.lookAt(spot, lookout))
		end
	end
	QuestService.CompleteStep(QUEST, "stranger")
end

-- The night after the tower: go home and sleep (quest night_ends). The couch's prompt
-- shows from now on; Chapter 2 switches it off again.
local function startNight()
	QuestService.StartQuest("night_ends")
	story.SetTrigger("SleepCouch", true)
	-- Northfield security guards the shaft west of the lookout (Phase 5 encounter)
	EnemyService.SetGroupActive("northfield", true)
end

local function runEnding()
	NPCService.SetDialogue("arthur", nil)
	local target = nearestPlayerPosition(ARTHUR_PATH[#ARTHUR_PATH])
	if target then
		NPCService.FaceTowards("arthur", target)
	end
	CutsceneService.Play("chapter1_end")

	-- Arthur walks back down the road and leaves; the party heads home.
	startNight()
	story.ReachCheckpoint("chapter1_done")
	local reversed = {}
	for index = #ARTHUR_PATH - 1, 1, -1 do
		table.insert(reversed, ARTHUR_PATH[index])
	end
	table.insert(reversed, ARTHUR_START)
	pcall(NPCService.WalkTo, "arthur", reversed)
	NPCService.Despawn("arthur")
end

function Chapter1.Init(storyService)
	story = storyService

	QuestService.StepStarted:Connect(function(questId: string, stepId: string)
		if questId ~= QUEST then
			return
		end
		if stepId == "search" then
			story.Caption("cap.lookout_empty", 6)
		elseif stepId == "signal" then
			task.spawn(runSignalEvent)
		elseif stepId == "stranger" then
			task.spawn(runStranger)
		elseif stepId == "talk_arthur" then
			NPCService.SetDialogue("arthur", "arthur_intro")
		end
	end)

	QuestService.QuestCompleted:Connect(function(questId: string)
		if questId == QUEST then
			task.spawn(runEnding)
		end
	end)
end

function Chapter1.Begin()
	QuestService.StartQuest(GameConfig.FirstQuest)
end

-- The world as Chapter 1 leaves it (continuing a saved game from this or a later chapter):
-- the signal broke the padlock and left the radio glowing faintly.
function Chapter1.RestoreWorld()
	QuestService.MarkCompleted(QUEST)
	local padlock = story.GetProp("LookoutPadlock")
	if padlock then
		padlock:Destroy()
	end
	local door = story.GetProp("LookoutCabDoor")
	if door then
		door:SetAttribute(Attr.Locked, false)
	end
	switchRadio(true, 0.35)
	EnemyService.SetGroupActive("northfield", true)
end

-- Continuing a saved game (StoryService): puts the world in the state the chapter left
-- it in. Returns false for checkpoints of other chapters.
function Chapter1.Resume(checkpointId: string): boolean
	if checkpointId ~= "chapter1_done" then
		return false
	end
	Chapter1.RestoreWorld()
	startNight()
	return true
end

return Chapter1
