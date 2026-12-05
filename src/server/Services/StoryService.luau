--[[
	StoryService
	Runs the story chapters (server/Story). It starts Chapter 1 when the game begins
	(LobbyService.GameStarted), places the town's ambient NPCs, and offers the chapter
	scripts a few shared tools:

	  StoryService.Caption(key, seconds, speakerKey?)  subtitle for everyone in the game
	  StoryService.Hint(hintId)                       tutorial hint (TutorialController)
	  StoryService.GetProp(propId)                    world object tagged StoryProp

	Effects registered here: Hint = "<id>" (used in dialogue data).
]]

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Constants = require(Shared.Constants)

local NetServer = require(script.Parent.Parent.Net.NetServer)
local LobbyService = require(script.Parent.LobbyService)
local NPCService = require(script.Parent.NPCService)
local SessionService = require(script.Parent.SessionService)
local WorldService = require(script.Parent.WorldService)
local Chapter1 = require(script.Parent.Parent.Story.Chapter1)

local Attr = Constants.Attributes

local StoryService = {}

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

function StoryService.Init()
	SessionService.RegisterEffect("Hint", function(hintId)
		StoryService.Hint(hintId)
	end)
	Chapter1.Init(StoryService)
	-- connected in Init: with the Studio debug shortcuts the game can start very early
	LobbyService.GameStarted:Connect(function()
		Chapter1.Begin()
	end)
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
