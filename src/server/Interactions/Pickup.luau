--[[
	Pickup interaction
	World items players can collect. Pickups are shared: whoever takes it first gets it and
	it disappears for the whole party (the world is the same for everyone).

	Attributes: PickupId (string), PickupAmount (number, optional)

	Milestone note: there is no inventory yet (Phase 6), so batteries charge the
	flashlight immediately. When InventoryService exists, this handler will grant an item
	instead and the player will choose when to use it.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Constants = require(Shared.Constants)
local InteractionConfig = require(Shared.Config.Interaction)

local NetServer = require(script.Parent.Parent.Net.NetServer)
local FlashlightService = require(script.Parent.Parent.Services.FlashlightService)

local Attr = Constants.Attributes

local Pickup = {}

Pickup.ActionText = "Take"

local effects = {
	Battery = function(player: Player, instance: Instance): boolean
		local amount = instance:GetAttribute(Attr.PickupAmount) or InteractionConfig.Pickup.DefaultBatteryAmount
		local added = FlashlightService.AddBattery(player, amount)
		if added <= 0 then
			NetServer.FireClient("Notify", player, {
				Text = "Your flashlight is already fully charged.",
				Kind = "Info",
			})
			return false
		end
		NetServer.FireClient("Notify", player, {
			Text = ("Batteries: flashlight +%d%%"):format(math.floor(added + 0.5)),
			Kind = "Item",
		})
		return true
	end,
}

function Pickup.Interact(player: Player, instance: Instance)
	local pickupId = instance:GetAttribute(Attr.PickupId)
	local effect = pickupId and effects[pickupId]
	if not effect then
		warn(("[Pickup] unknown PickupId '%s' on %s"):format(tostring(pickupId), instance:GetFullName()))
		return
	end
	if effect(player, instance) then
		local part = if instance:IsA("BasePart") then instance else nil
		if part then
			NetServer.FireAllClients("PlaySound", "BatteryPickup", part.Position)
		end
		instance:Destroy()
	end
end

return Pickup
