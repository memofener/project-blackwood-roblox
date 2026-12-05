--[[
	Readable interaction
	Notes, newspapers, posters and logs (Data/Documents). Reading opens the document for
	the reader; story effects (OnRead) apply to the whole party through SessionService, the
	read is reported to QuestService, and the rest of the party is told who found what.

	Attributes: DocumentId (string)
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Constants = require(Shared.Constants)
local Documents = require(Shared.Data.Documents)

local NetServer = require(script.Parent.Parent.Net.NetServer)
local SessionService = require(script.Parent.Parent.Services.SessionService)
local QuestService = require(script.Parent.Parent.Services.QuestService)

local Attr = Constants.Attributes

local Readable = {}

Readable.ActionText = "prompt.read"

function Readable.Setup(instance: Instance, prompt: ProximityPrompt)
	local documentId = instance:GetAttribute(Attr.DocumentId)
	if type(documentId) == "string" and Documents[documentId] and prompt.ObjectText == "" then
		prompt.ObjectText = "doc." .. documentId .. ".title"
	end
end

function Readable.Interact(player: Player, instance: Instance)
	local documentId = instance:GetAttribute(Attr.DocumentId)
	local document = if type(documentId) == "string" then Documents[documentId] else nil
	if not document then
		warn(("[Readable] unknown DocumentId '%s' on %s"):format(tostring(documentId), instance:GetFullName()))
		return
	end

	NetServer.FireClient("OpenDocument", player, documentId)
	local part = if instance:IsA("BasePart") then instance else nil
	if part then
		NetServer.FireAllClients("PlaySound", "PaperPickup", part.Position)
	end
	QuestService.Notify("DocumentRead", documentId, player)

	if document.OnRead then
		local flag = document.OnRead.SetFlag
		local firstTime = flag == nil or SessionService.GetFlag(flag) ~= true
		SessionService.ApplyEffects(document.OnRead)
		if firstTime then
			for _, other in Players:GetPlayers() do
				if other ~= player then
					NetServer.FireClient("Notify", other, {
						Key = "notify.party_found",
						Args = { player = player.DisplayName, item = "doc." .. documentId .. ".title" },
						Kind = "Party",
					})
				end
			end
		end
	end
end

return Readable
