--[[
	StoryItem interaction
	Unique story objects (Ethan's phone, Millie's crate): party items in Shared/Data/Items.
	The first player to pick one up takes it for the whole party: the item disappears from
	the world, the party flag Item_<ItemId> is set (journal entry and inventory screen for
	everyone, also for late joiners), QuestService hears "ItemFound", the finder sees the
	item's document (or a notification) and the others are told who found it.

	Attributes: ItemId (string), DocumentId (optional, Data/Documents)
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Constants = require(Shared.Constants)
local Documents = require(Shared.Data.Documents)

local NetServer = require(script.Parent.Parent.Net.NetServer)
local QuestService = require(script.Parent.Parent.Services.QuestService)
local SessionService = require(script.Parent.Parent.Services.SessionService)

local Attr = Constants.Attributes

local StoryItem = {}

StoryItem.ActionText = "prompt.examine"

function StoryItem.Setup(_instance: Instance, prompt: ProximityPrompt)
	-- small items lie in grass: the camera's line of sight to them is easily blocked
	prompt.RequiresLineOfSight = false
end

function StoryItem.Interact(player: Player, instance: Instance)
	local itemId = instance:GetAttribute(Attr.ItemId)
	if type(itemId) ~= "string" then
		warn(("[StoryItem] %s has no ItemId"):format(instance:GetFullName()))
		return
	end
	local flag = "Item_" .. itemId
	-- the party has it already, or the story took it (a continued game)
	if SessionService.GetFlag(flag) == true or SessionService.GetFlag("ItemUsed_" .. itemId) == true then
		instance:Destroy()
		return
	end
	SessionService.SetFlag(flag, true)

	local documentId = instance:GetAttribute(Attr.DocumentId)
	local hasDocument = type(documentId) == "string" and Documents[documentId] ~= nil
	if hasDocument then
		NetServer.FireClient("OpenDocument", player, documentId)
	else
		NetServer.FireClient("Notify", player, {
			Key = "notify.item_added",
			Args = { count = 1, item = "item." .. itemId },
			Kind = "Item",
		})
	end
	local part = if instance:IsA("BasePart") then instance else nil
	if part then
		NetServer.FireAllClients("PlaySound", "ItemPickup", part.Position)
	end
	for _, other in Players:GetPlayers() do
		if other ~= player and other:GetAttribute(Attr.InGame) == true then
			NetServer.FireClient("Notify", other, {
				Key = "notify.party_found",
				Args = { player = player.DisplayName, item = "item." .. itemId },
				Kind = "Party",
			})
		end
	end
	instance:Destroy()
	QuestService.Notify("ItemFound", itemId, player)
end

return StoryItem
