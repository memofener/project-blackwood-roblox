--[[
	Pickup interaction
	World items players can collect into their inventory (Phase 6). Pickups are shared:
	whoever takes them first gets them and they disappear for the whole party (the world is
	the same for everyone). Items players drop (InventoryService.DropNear) are pickups too.

	Attributes: PickupId (item id, Shared/Data/Items), PickupAmount (count, default 1)

	If not everything fits into the player's inventory, the rest stays in the world.
	QuestService hears "ItemFound" with the item id.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Constants = require(Shared.Constants)
local Items = require(Shared.Data.Items)

local NetServer = require(script.Parent.Parent.Net.NetServer)
local InventoryService = require(script.Parent.Parent.Services.InventoryService)
local QuestService = require(script.Parent.Parent.Services.QuestService)

local Attr = Constants.Attributes

local Pickup = {}

Pickup.ActionText = "prompt.take"

function Pickup.Setup(instance: Instance, prompt: ProximityPrompt)
	-- dropped items lie on the ground, often half in the grass: like story items, they do
	-- not need a clear camera line
	if instance:GetAttribute(Attr.DropExpiresAt) ~= nil then
		prompt.RequiresLineOfSight = false
	end
end

function Pickup.Interact(player: Player, instance: Instance)
	local itemId = instance:GetAttribute(Attr.PickupId)
	local definition = if type(itemId) == "string" then Items[itemId] else nil
	if not definition or definition.Party then
		warn(("[Pickup] unknown or party item '%s' on %s (party items use StoryItem)")
			:format(tostring(itemId), instance:GetFullName()))
		return
	end
	local amount = instance:GetAttribute(Attr.PickupAmount)
	amount = if type(amount) == "number" and amount >= 1 then math.floor(amount) else 1

	local given = InventoryService.Give(player, itemId, amount) -- tells the player
	if given <= 0 then
		return
	end
	local part = if instance:IsA("BasePart") then instance else nil
	if part then
		NetServer.FireAllClients("PlaySound", if itemId == "battery" then "BatteryPickup" else "ItemPickup",
			part.Position)
	end
	if given >= amount then
		instance:Destroy()
	else
		instance:SetAttribute(Attr.PickupAmount, amount - given)
	end
	QuestService.Notify("ItemFound", itemId, player)
end

return Pickup
