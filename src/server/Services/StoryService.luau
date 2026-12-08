--[[
	StoryService
	Runs the story chapters (server/Story). It starts Chapter 1 when the game begins
	(LobbyService.GameStarted), places the town's ambient NPCs, and offers the chapter
	scripts a few shared tools:

	  StoryService.Caption(key, seconds, speakerKey?)  subtitle for everyone in the game
	  StoryService.Hint(hintId)                       tutorial hint (TutorialController)
	  StoryService.GetProp(propId)                    world object tagged StoryProp

	Effects registered here: Hint = "<id>" (used in dialogue data).

	Saving (Phase 7):
	  StoryService.ReachCheckpoint(id)   a chapter script reached a checkpoint
	                                     (Data/Checkpoints): the party's story state is
	                                     written into the data of every player in the game
	                                     (unless they are further along) and saved.
	  After a "Live" checkpoint the state keeps being written as it changes (flags,
	  counters, side quests), shortly after the last change and before every save.
	  Players who join a live section get it when they enter the game.
	  Continuing: LobbyService passes the host's saved story state with GameStarted; the
	  flags, counters and quests are restored, story items the party already has are taken
	  out of the world, and the chapter puts its world in place (Chapter1.Resume).
]]

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Constants = require(Shared.Constants)
local Checkpoints = require(Shared.Data.Checkpoints)
local SaveConfig = require(Shared.Config.Save)
local SaveData = require(Shared.Modules.SaveData)

local NetServer = require(script.Parent.Parent.Net.NetServer)
local DataService = require(script.Parent.DataService)
local EnemyService = require(script.Parent.EnemyService)
local LobbyService = require(script.Parent.LobbyService)
local NPCService = require(script.Parent.NPCService)
local QuestService = require(script.Parent.QuestService)
local SessionService = require(script.Parent.SessionService)
local WorldService = require(script.Parent.WorldService)
local Chapter1 = require(script.Parent.Parent.Story.Chapter1)

local Attr = Constants.Attributes

local StoryService = {}

-- Chapter scripts in story order; each may offer Resume(checkpointId) -> handled.
local CHAPTERS = { Chapter1 }

local currentCheckpoint: string? = nil
local storyDirty = false
local snapshotThread: thread? = nil

local function inGamePlayers(): { Player }
	local list = {}
	for _, player in Players:GetPlayers() do
		if player:GetAttribute(Attr.InGame) == true then
			table.insert(list, player)
		end
	end
	return list
end

function StoryService.Caption(key: string, seconds: number, speakerKey: string?)
	NetServer.FireClients("ShowCaption", inGamePlayers(), { Text = key, Speaker = speakerKey, Duration = seconds })
end

function StoryService.Hint(hintId: string)
	NetServer.FireClients("StoryEvent", inGamePlayers(), { Kind = "Hint", Id = hintId })
end

function StoryService.GetProp(propId: string): Instance?
	for _, instance in CollectionService:GetTagged(Constants.Tags.StoryProp) do
		if instance:GetAttribute(Attr.PropId) == propId then
			return instance
		end
	end
	return nil
end

--[[ Saving --------------------------------------------------------------------------------- ]]

local function buildSnapshot()
	local quests = QuestService.ExportState()
	return {
		Checkpoint = currentCheckpoint,
		Flags = SessionService.GetFlags(),
		Counters = SessionService.GetCounters(),
		Sides = quests.Sides,
		SidesDone = quests.SidesDone,
		Events = quests.Events,
	}
end

local function isLive(): boolean
	local checkpoint = SaveData.GetCheckpoint(Checkpoints, currentCheckpoint)
	return checkpoint ~= nil and checkpoint.Live == true
end

-- Writes the party's story state into the data of these players (default: everyone in
-- the game). Players who are further along keep their own (SaveData.ApplySnapshot).
local function writeSnapshot(players: { Player }?)
	if not currentCheckpoint then
		return
	end
	storyDirty = false
	local snapshot = buildSnapshot()
	for _, player in players or inGamePlayers() do
		DataService.ApplySnapshot(player, snapshot)
	end
end

local function markDirty()
	if not isLive() then
		return
	end
	storyDirty = true
	if snapshotThread then
		return
	end
	snapshotThread = task.delay(SaveConfig.StoryDebounce, function()
		snapshotThread = nil
		if storyDirty then
			writeSnapshot()
		end
	end)
end

function StoryService.GetCheckpoint(): string?
	return currentCheckpoint
end

-- A chapter script reached a checkpoint (Data/Checkpoints): store the party's state in
-- every player's data and save right away.
function StoryService.ReachCheckpoint(checkpointId: string)
	local checkpoint = SaveData.GetCheckpoint(Checkpoints, checkpointId)
	assert(checkpoint, ("unknown checkpoint '%s'"):format(tostring(checkpointId)))
	currentCheckpoint = checkpointId
	SessionService.Set(Attr.Checkpoint, checkpointId)
	writeSnapshot()
	for _, player in inGamePlayers() do
		task.spawn(DataService.SaveNow, player)
		NetServer.FireClient("Notify", player, {
			Key = "notify.checkpoint",
			Args = { checkpoint = checkpoint.Label },
			Kind = "Story",
		})
	end
end

-- Story items the party has, or that the story already took, leave the world.
local function removeCollectedItems()
	for _, instance in CollectionService:GetTagged(Constants.Tags.Interactable) do
		local itemId = instance:GetAttribute(Attr.ItemId)
		if type(itemId) == "string" then
			if SessionService.GetFlag("Item_" .. itemId) == true or SessionService.GetFlag("ItemUsed_" .. itemId) == true then
				instance:Destroy()
			end
		end
	end
end

-- Continues a saved game from the host's story state (already checked by SaveData).
local function resume(snapshot)
	currentCheckpoint = snapshot.Checkpoint
	SessionService.Set(Attr.Checkpoint, currentCheckpoint)
	SessionService.RestoreFlags(snapshot.Flags, snapshot.Counters)
	QuestService.RestoreState(snapshot)
	removeCollectedItems()

	local handled = false
	for _, chapter in CHAPTERS do
		if chapter.Resume and chapter.Resume(snapshot.Checkpoint) then
			handled = true
			break
		end
	end
	if not handled then
		warn(("[StoryService] no chapter continues from '%s'; starting from the beginning"):format(tostring(snapshot.Checkpoint)))
		currentCheckpoint = nil
		SessionService.Set(Attr.Checkpoint, nil)
		Chapter1.Begin()
		return
	end

	local checkpoint = SaveData.GetCheckpoint(Checkpoints, currentCheckpoint)
	for _, player in inGamePlayers() do
		NetServer.FireClient("Notify", player, {
			Key = "notify.continued",
			Args = { checkpoint = if checkpoint then checkpoint.Label else "" },
			Kind = "Story",
		})
	end
	-- the members' data gets the party's state too (unless they are further along)
	writeSnapshot()
end

function StoryService.Init()
	SessionService.RegisterEffect("Hint", function(hintId)
		StoryService.Hint(hintId)
	end)
	Chapter1.Init(StoryService)
	-- connected in Init: with the Studio debug shortcuts the game can start very early.
	-- snapshot: the host's saved story state when continuing, nil for a new story.
	LobbyService.GameStarted:Connect(function(snapshot)
		-- Blackwood Research is guarded from the start, new story or continued (Phase 8a):
		-- the perimeter guards and the security cameras (SecurityCameraService) watch the
		-- campus whatever the chapter. Chapter 4 (Phase 9) will take over from here.
		local ok, err = pcall(EnemyService.SetGroupActive, "research", true)
		if not ok then
			warn("[StoryService] could not post the Blackwood Research guards:", err)
		end
		if snapshot and snapshot.Checkpoint then
			resume(snapshot)
		else
			Chapter1.Begin()
		end
	end)

	-- live sections: keep the saved story state up to date
	SessionService.FlagChanged:Connect(markDirty)
	SessionService.CounterChanged:Connect(markDirty)
	QuestService.StepStarted:Connect(markDirty)
	QuestService.QuestCompleted:Connect(markDirty)
	DataService.RegisterCollector(function(player, data)
		if storyDirty and isLive() and player:GetAttribute(Attr.InGame) == true then
			SaveData.ApplySnapshot(data, buildSnapshot(), Checkpoints)
		end
	end)
	-- players who join during a live section are part of the party's progress
	local function watch(player: Player)
		player:GetAttributeChangedSignal(Attr.InGame):Connect(function()
			if player:GetAttribute(Attr.InGame) == true and isLive() then
				writeSnapshot({ player })
			end
		end)
	end
	Players.PlayerAdded:Connect(watch)
	for _, player in Players:GetPlayers() do
		watch(player)
	end
end

function StoryService.Start()
	WorldService.WaitUntilReady()
	-- Millie runs the diner every night; she is there from the start.
	local ok, err = pcall(function()
		NPCService.Spawn("millie")
		NPCService.SetDialogue("millie", "millie_talk")
	end)
	if not ok then
		warn("[StoryService] could not place Millie:", err)
	end
end

return StoryService
