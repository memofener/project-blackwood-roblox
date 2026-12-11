--[[
	StoryService
	Runs the story chapters (server/Story). It starts Chapter 1 when the game begins
	(LobbyService.GameStarted), places the town's ambient NPCs, and offers the chapter
	scripts a few shared tools:

	  StoryService.Caption(key, seconds, speakerKey?)  subtitle for everyone in the game
	  StoryService.Hint(hintId)                       tutorial hint (TutorialController)
	  StoryService.GetProp(propId)                    world object tagged StoryProp
	Phase 9a (Chapters 2 and 3):
	  StoryService.InGamePlayers()                     players in the game
	  StoryService.NearestPlayer(position)             closest living player and distance
	  StoryService.MoveParty(cframes)                  puts everyone at these spots (scene
	                                                   changes; vehicles are left first)
	  StoryService.MovePartyHome()                     everyone into the party's house
	  StoryService.ShareDocument(documentId)           a document someone hands the party:
	                                                   journal entry for everyone
	  StoryService.SetDoorLocked(propId, locked)       a door tagged StoryProp
	  StoryService.SetTrigger(propId, active)          a StoryTrigger tagged StoryProp
	  StoryService.PlayCutscene(id, changes?)          plays a cutscene; scene changes run
	                                                   while it holds the screen black
	  StoryService.WaitForPartyConversation(seconds)   until no party conversation runs
	  StoryService.BeginChapter(number)                hands over to the next chapter

	Effects registered here (used in dialogue data): Hint = "<id>",
	ShareDocument = "<documentId>", UnlockDoor = "<propId>".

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
local Documents = require(Shared.Data.Documents)
local SaveConfig = require(Shared.Config.Save)
local SaveData = require(Shared.Modules.SaveData)

local NetServer = require(script.Parent.Parent.Net.NetServer)
local CutsceneService = require(script.Parent.CutsceneService)
local DialogueService = require(script.Parent.DialogueService)
local DataService = require(script.Parent.DataService)
local EnemyService = require(script.Parent.EnemyService)
local LobbyService = require(script.Parent.LobbyService)
local NPCService = require(script.Parent.NPCService)
local PlayerService = require(script.Parent.PlayerService)
local QuestService = require(script.Parent.QuestService)
local SessionService = require(script.Parent.SessionService)
local VehicleService = require(script.Parent.VehicleService)
local WorldService = require(script.Parent.WorldService)
local Story = script.Parent.Parent.Story
local Chapter1 = require(Story.Chapter1)
local Chapter2 = require(Story.Chapter2)
local Chapter3 = require(Story.Chapter3)

local Attr = Constants.Attributes

local StoryService = {}

-- Chapter scripts in story order; each may offer Resume(checkpointId) -> handled.
local CHAPTERS = { Chapter1, Chapter2, Chapter3 }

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

--[[ Tools for the chapter scripts (Phase 9a) ------------------------------------------------ ]]

-- Starts a chapter. A chapter hands over to the next one through this (later chapters
-- require the earlier ones for their RestoreWorld, so not the other way round).
function StoryService.BeginChapter(number: number)
	local chapter = CHAPTERS[number]
	assert(chapter and chapter.Begin, ("no chapter %s"):format(tostring(number)))
	chapter.Begin()
end

function StoryService.InGamePlayers(): { Player }
	return inGamePlayers()
end

-- The living player in the game closest to a position, and the distance (math.huge if none).
function StoryService.NearestPlayer(position: Vector3): (Player?, number)
	local best, bestDistance = nil, math.huge
	for _, player in inGamePlayers() do
		local _, _, root = PlayerService.GetAliveCharacter(player)
		if root then
			local distance = (root.Position - position).Magnitude
			if distance < bestDistance then
				best, bestDistance = player, distance
			end
		end
	end
	return best, bestDistance
end

-- Puts every living player in the game at one of these spots (feet CFrames, cycled when
-- there are more players than spots). For scene changes, best while the screen is black.
function StoryService.MoveParty(spots: { CFrame })
	if #spots == 0 then
		return
	end
	pcall(VehicleService.EjectAll)
	for index, player in inGamePlayers() do
		local character, humanoid, root = PlayerService.GetAliveCharacter(player)
		if character and humanoid and root then
			local spot = spots[(index - 1) % #spots + 1]
			local target = spot * CFrame.new(0, humanoid.HipHeight + root.Size.Y / 2, 0)
			local ok, err = pcall(function()
				player:RequestStreamAroundAsync(target.Position, 5)
			end)
			if not ok then
				warn("[StoryService] RequestStreamAroundAsync failed:", err)
			end
			if character.Parent then
				humanoid.Sit = false
				root.AssemblyLinearVelocity = Vector3.zero
				character:PivotTo(target)
			end
		end
	end
end

-- Everyone back into the party's house (the spawn points in the living room).
function StoryService.MovePartyHome()
	local spots = {}
	for slot = 1, 4 do
		-- spawn CFrames are root positions; MoveParty wants the feet
		local spawn = WorldService.GetSpawnCFrame(slot)
		table.insert(spots, spawn * CFrame.new(0, -3, 0))
	end
	StoryService.MoveParty(spots)
end

-- Someone hands the party a document (a notebook, a printout): it goes into every
-- player's journal (its JournalFlag), the party is told, and quests hear DocumentRead.
function StoryService.ShareDocument(documentId: string)
	local document = Documents[documentId]
	if not document then
		warn(("[StoryService] ShareDocument: unknown document '%s'"):format(tostring(documentId)))
		return
	end
	if document.JournalFlag then
		SessionService.SetFlag(document.JournalFlag, true)
	end
	if document.OnRead then
		SessionService.ApplyEffects(document.OnRead)
	end
	for _, player in inGamePlayers() do
		NetServer.FireClient("Notify", player, {
			Key = "notify.journal_entry",
			Args = { item = "doc." .. documentId .. ".title" },
			Kind = "Story",
		})
	end
	QuestService.Notify("DocumentRead", documentId, nil)
end

-- Locks or unlocks a door tagged StoryProp (Interactive.Door + Interactive.StoryProp).
function StoryService.SetDoorLocked(propId: string, locked: boolean)
	local door = StoryService.GetProp(propId)
	if door then
		door:SetAttribute(Attr.Locked, locked)
	else
		warn(("[StoryService] no door '%s'"):format(propId))
	end
end

-- Shows or hides a StoryTrigger's prompt.
function StoryService.SetTrigger(propId: string, active: boolean)
	local trigger = StoryService.GetProp(propId)
	if trigger then
		trigger:SetAttribute(Attr.TriggerActive, active)
	else
		warn(("[StoryService] no trigger '%s'"):format(propId))
	end
end

--[[
	Plays a cutscene (yields until it ends) and runs scene changes during it: each change
	{ At = seconds, Run = function } runs at its time in the cutscene, when the cutscene
	holds the screen black (moving the party, setting the clock, placing NPCs). If the
	party skips the cutscene, the changes that have not run yet run right after it, in
	order, so the story always ends up in the same state. A failing change only warns.
]]
function StoryService.PlayCutscene(cutsceneId: string, changes: { { At: number, Run: () -> () } }?)
	local list = changes or {}
	local nextIndex = 1
	local busy = false
	local function runUpTo(limit: number)
		while nextIndex <= limit do
			local change = list[nextIndex]
			nextIndex += 1
			local ok, err = pcall(change.Run)
			if not ok then
				warn(("[StoryService] cutscene '%s': scene change %d failed: %s"):format(cutsceneId, nextIndex - 1,
					tostring(err)))
			end
		end
	end
	local started = os.clock()
	local runner = task.spawn(function()
		for index, change in list do
			local delay = CutsceneService.StartLead + change.At - (os.clock() - started)
			if delay > 0 then
				task.wait(delay)
			end
			busy = true
			runUpTo(index)
			busy = false
		end
	end)
	CutsceneService.Play(cutsceneId)
	while busy do
		task.wait()
	end
	if coroutine.status(runner) == "suspended" then
		task.cancel(runner)
	end
	runUpTo(#list)
end

-- Waits until no party conversation is running (at most `seconds`). Scenes that follow a
-- conversation's last line use it, so the cutscene does not cut the line off.
function StoryService.WaitForPartyConversation(seconds: number)
	local deadline = os.clock() + seconds
	while DialogueService.IsPartyActive() and os.clock() < deadline do
		task.wait(0.25)
	end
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
	SessionService.RegisterEffect("ShareDocument", function(documentId)
		StoryService.ShareDocument(documentId)
	end)
	SessionService.RegisterEffect("UnlockDoor", function(propId)
		StoryService.SetDoorLocked(propId, false)
	end)
	for _, chapter in CHAPTERS do
		chapter.Init(StoryService)
	end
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
