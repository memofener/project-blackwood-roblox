--[[
	DialogueService
	Runs conversations (Data/Dialogues) on the server. Clients only display them and send
	"continue" / "I choose option n" with the conversation's token; the server decides what
	happens, applies effects and moves on.

	Party mode (story conversations, docs/STORY_BIBLE.md multiplayer rules):
	  - Everyone in the game takes part, wherever they are. Late joiners are added.
	  - A line advances by itself after a reading time, or as soon as every participant
	    pressed Continue.
	  - Choices are a vote with a timer. When everyone has voted, or the timer runs out,
	    the option with the most votes wins. A tie goes to the host's vote if the host voted
	    for one of the tied options, otherwise to the first of them. No votes at all: the
	    first option.
	Personal mode (side characters): one player talks alone, no timer on lines, the
	conversation ends if they walk away or stay idle.

	DialogueUpdate payload (per player):
	  { Token, Mode, DialogueId, NodeId, Speaker (name key | nil), Text (key),
	    Choices = { { Index, Text, Votes } }, MyVote, Deadline (server time | nil),
	    Continued, Participants, Ended }
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Constants = require(Shared.Constants)
local Dialogues = require(Shared.Data.Dialogues)
local Localization = require(Shared.Localization)
local Signal = require(Shared.Modules.Signal)

local NetServer = require(script.Parent.Parent.Net.NetServer)
local NPCService = require(script.Parent.NPCService)
local PlayerService = require(script.Parent.PlayerService)
local QuestService = require(script.Parent.QuestService)
local SessionService = require(script.Parent.SessionService)

local Attr = Constants.Attributes

local CHOICE_TIME = 30 -- seconds to vote in party conversations
local PERSONAL_IDLE_TIMEOUT = 90
local PERSONAL_MAX_DISTANCE = 18 -- studs from the NPC before a personal conversation ends

local DialogueService = {}

DialogueService.Started = Signal.new() -- (dialogueId)
DialogueService.Ended = Signal.new() -- (dialogueId, completed)

type Conversation = {
	Token: number,
	DialogueId: string,
	Definition: any,
	Mode: string,
	Starter: Player?,
	NodeId: string?,
	Participants: { Player },
	Continued: { [Player]: boolean },
	Votes: { [Player]: number },
	Choices: { any }, -- visible choices of the current node
	Deadline: number?,
	Timer: thread?,
	Watchdog: thread?,
	Finished: boolean,
}

local tokenCounter = 0
local byToken: { [number]: Conversation } = {}
local byPlayer: { [Player]: Conversation } = {}
local partyConversation: Conversation? = nil

local showNode: (conversation: Conversation, nodeId: string?) -> ()

local function now(): number
	return workspace:GetServerTimeNow()
end

-- Reading time for a line, based on the German text (the longer language).
local function lineDuration(key: string): number
	local text = Localization.GetTable(Localization.Primary)[key] or key
	local length = utf8.len(text) or #text
	return math.clamp(2.5 + length / 14, 4, 14)
end

local function currentNode(conversation: Conversation)
	return if conversation.NodeId then conversation.Definition.Nodes[conversation.NodeId] else nil
end

local function cancelTimer(conversation: Conversation)
	if conversation.Timer then
		if coroutine.status(conversation.Timer) == "suspended" then
			task.cancel(conversation.Timer)
		end
		conversation.Timer = nil
	end
end

local function send(conversation: Conversation)
	local node = currentNode(conversation)
	if not node then
		return
	end
	local voteCounts = {}
	for _, index in conversation.Votes do
		voteCounts[index] = (voteCounts[index] or 0) + 1
	end
	local choices = {}
	for index, choice in conversation.Choices do
		table.insert(choices, { Index = index, Text = choice.Text, Votes = voteCounts[index] or 0 })
	end
	local continued = 0
	for _ in conversation.Continued do
		continued += 1
	end
	for _, player in conversation.Participants do
		NetServer.FireClient("DialogueUpdate", player, {
			Token = conversation.Token,
			Mode = conversation.Mode,
			DialogueId = conversation.DialogueId,
			NodeId = conversation.NodeId,
			Speaker = if node.Speaker then NPCService.GetNameKey(node.Speaker) else nil,
			Text = node.Text,
			Choices = choices,
			MyVote = conversation.Votes[player],
			Deadline = conversation.Deadline,
			Continued = continued,
			Participants = #conversation.Participants,
			Ended = false,
		})
	end
end

local function finish(conversation: Conversation, completed: boolean)
	if conversation.Finished then
		return
	end
	conversation.Finished = true
	cancelTimer(conversation)
	if conversation.Watchdog and coroutine.status(conversation.Watchdog) == "suspended" then
		task.cancel(conversation.Watchdog)
	end
	byToken[conversation.Token] = nil
	for _, player in conversation.Participants do
		if byPlayer[player] == conversation then
			byPlayer[player] = nil
		end
		NetServer.FireClient("DialogueUpdate", player, { Token = conversation.Token, Ended = true })
	end
	if partyConversation == conversation then
		partyConversation = nil
	end
	if completed then
		QuestService.Notify("DialogueFinished", conversation.DialogueId, conversation.Starter)
	end
	DialogueService.Ended:Fire(conversation.DialogueId, completed)
end

local function startTimer(conversation: Conversation, seconds: number, callback: () -> ())
	cancelTimer(conversation)
	conversation.Timer = task.delay(seconds, function()
		conversation.Timer = nil
		if not conversation.Finished then
			callback()
		end
	end)
end

local function advanceLine(conversation: Conversation)
	local node = currentNode(conversation)
	if not node or node.End or not node.Next then
		finish(conversation, true)
	else
		showNode(conversation, node.Next)
	end
end

local function resolveChoice(conversation: Conversation)
	local counts: { [number]: number } = {}
	for _, index in conversation.Votes do
		counts[index] = (counts[index] or 0) + 1
	end
	local best = 0
	for _, count in counts do
		best = math.max(best, count)
	end
	local tied = {}
	for index = 1, #conversation.Choices do
		if best > 0 and counts[index] == best then
			table.insert(tied, index)
		end
	end
	local winner = tied[1] or 1
	if #tied > 1 then
		local host = SessionService.GetHost()
		local hostVote = host and conversation.Votes[host]
		if hostVote and table.find(tied, hostVote) then
			winner = hostVote
		end
	end
	local choice = conversation.Choices[winner]
	if not choice then
		finish(conversation, true)
		return
	end
	SessionService.ApplyEffects(choice.Effects, conversation.Starter)
	if choice.Next then
		showNode(conversation, choice.Next)
	else
		finish(conversation, true)
	end
end

showNode = function(conversation: Conversation, nodeId: string?)
	if conversation.Finished then
		return
	end
	local node = nodeId and conversation.Definition.Nodes[nodeId]
	if not node then
		if nodeId then
			warn(("[DialogueService] %s: missing node '%s'"):format(conversation.DialogueId, tostring(nodeId)))
		end
		finish(conversation, true)
		return
	end
	conversation.NodeId = nodeId
	table.clear(conversation.Continued)
	table.clear(conversation.Votes)
	conversation.Choices = {}
	for _, choice in node.Choices or {} do
		-- personal conditions (items) are checked for whoever talks; in party
		-- conversations that is the player who started it
		if SessionService.CheckCondition(choice.Requires, conversation.Starter) then
			table.insert(conversation.Choices, choice)
		end
	end
	SessionService.ApplyEffects(node.Effects, conversation.Starter)
	if conversation.Finished then
		return -- an effect ended it
	end

	local party = conversation.Mode == "Party"
	if #conversation.Choices > 0 then
		if party then
			conversation.Deadline = now() + CHOICE_TIME
			startTimer(conversation, CHOICE_TIME, function()
				resolveChoice(conversation)
			end)
		else
			conversation.Deadline = nil
			startTimer(conversation, PERSONAL_IDLE_TIMEOUT, function()
				finish(conversation, false)
			end)
		end
	elseif party then
		local duration = lineDuration(node.Text)
		conversation.Deadline = now() + duration
		startTimer(conversation, duration, function()
			advanceLine(conversation)
		end)
	else
		conversation.Deadline = nil
		startTimer(conversation, PERSONAL_IDLE_TIMEOUT, function()
			finish(conversation, false)
		end)
	end
	send(conversation)
end

local function addParticipant(conversation: Conversation, player: Player)
	if table.find(conversation.Participants, player) or byPlayer[player] then
		return
	end
	table.insert(conversation.Participants, player)
	byPlayer[player] = conversation
end

local function removeParticipant(player: Player)
	local conversation = byPlayer[player]
	if not conversation then
		return
	end
	byPlayer[player] = nil
	local index = table.find(conversation.Participants, player)
	if index then
		table.remove(conversation.Participants, index)
	end
	conversation.Continued[player] = nil
	conversation.Votes[player] = nil
	if #conversation.Participants == 0 then
		finish(conversation, false)
	else
		-- the remaining players may now all have answered
		local node = currentNode(conversation)
		if node and #conversation.Choices > 0 then
			local votes = 0
			for _ in conversation.Votes do
				votes += 1
			end
			if votes >= #conversation.Participants then
				resolveChoice(conversation)
				return
			end
		end
		send(conversation)
	end
end

function DialogueService.IsBusy(player: Player): boolean
	return byPlayer[player] ~= nil
end

function DialogueService.IsPartyActive(): boolean
	return partyConversation ~= nil
end

-- Starts a conversation. starter: the player who started it (nil for scripted party
-- conversations). Returns false if it cannot start now.
-- Not named Start: the server bootstrap calls every service's Start() without arguments.
function DialogueService.StartConversation(dialogueId: string, starter: Player?): boolean
	local definition = Dialogues[dialogueId]
	if not definition then
		warn(("[DialogueService] unknown dialogue '%s'"):format(tostring(dialogueId)))
		return false
	end
	local party = definition.Mode == "Party"
	if party and partyConversation then
		return false
	end
	if starter and byPlayer[starter] then
		return false
	end
	if not party and not starter then
		return false
	end

	tokenCounter += 1
	local conversation: Conversation = {
		Token = tokenCounter,
		DialogueId = dialogueId,
		Definition = definition,
		Mode = if party then "Party" else "Personal",
		Starter = starter,
		NodeId = nil,
		Participants = {},
		Continued = {},
		Votes = {},
		Choices = {},
		Deadline = nil,
		Timer = nil,
		Watchdog = nil,
		Finished = false,
	}
	if party then
		for _, player in Players:GetPlayers() do
			if player:GetAttribute(Attr.InGame) == true then
				addParticipant(conversation, player)
			end
		end
		partyConversation = conversation
	else
		addParticipant(conversation, starter :: Player)
	end
	if #conversation.Participants == 0 then
		if partyConversation == conversation then
			partyConversation = nil
		end
		return false
	end
	byToken[conversation.Token] = conversation

	-- the NPC turns to whoever started the conversation
	local npcId = definition.NPC
	if npcId and starter then
		local _, _, root = PlayerService.GetAliveCharacter(starter)
		if root then
			NPCService.FaceTowards(npcId, root.Position)
		end
	end
	if not party and npcId then
		conversation.Watchdog = task.spawn(function()
			while not conversation.Finished do
				task.wait(0.5)
				local _, _, root = PlayerService.GetAliveCharacter(starter :: Player)
				local npcPosition = NPCService.GetRootPosition(npcId)
				if not root or not npcPosition
					or (root.Position - npcPosition).Magnitude > PERSONAL_MAX_DISTANCE then
					finish(conversation, false)
				end
			end
		end)
	end

	DialogueService.Started:Fire(dialogueId)
	showNode(conversation, definition.Start)
	return true
end

-- Ends the party conversation (e.g. a scripted interruption). Not counted as completed.
function DialogueService.StopParty()
	if partyConversation then
		finish(partyConversation, false)
	end
end

function DialogueService.Init()
	NetServer.On("DialogueContinue", function(player, token: number)
		local conversation = byToken[token]
		if not conversation or byPlayer[player] ~= conversation or #conversation.Choices > 0 then
			return
		end
		if conversation.Mode == "Personal" then
			advanceLine(conversation)
			return
		end
		conversation.Continued[player] = true
		local continued = 0
		for _ in conversation.Continued do
			continued += 1
		end
		if continued >= #conversation.Participants then
			advanceLine(conversation)
		else
			send(conversation)
		end
	end)

	NetServer.On("DialogueChoose", function(player, token: number, index: number)
		local conversation = byToken[token]
		if not conversation or byPlayer[player] ~= conversation or not conversation.Choices[index] then
			return
		end
		if conversation.Votes[player] ~= nil then
			return -- one vote per player and choice
		end
		conversation.Votes[player] = index
		local votes = 0
		for _ in conversation.Votes do
			votes += 1
		end
		if votes >= #conversation.Participants then
			resolveChoice(conversation)
		else
			send(conversation)
		end
	end)

	-- late joiners take part in a running party conversation
	local function watch(player: Player)
		player:GetAttributeChangedSignal(Attr.InGame):Connect(function()
			local conversation = partyConversation
			if conversation and player:GetAttribute(Attr.InGame) == true and not byPlayer[player] then
				addParticipant(conversation, player)
				send(conversation)
			end
		end)
	end
	Players.PlayerAdded:Connect(watch)
	for _, player in Players:GetPlayers() do
		watch(player)
	end
	Players.PlayerRemoving:Connect(removeParticipant)
end

return DialogueService
