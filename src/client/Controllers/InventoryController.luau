--[[
	InventoryController
	Client side of the inventory (Phase 6). The inventory screen itself is a tab of the
	pause menu (UIController / PauseMenu); this controller adds:

	  - the quick heal key (UseMedical): asks the server to use the best medical item
	    for the missing health (the server picks and decides, QuickUseMedical);
	  - the on-screen heal button on touch devices, shown only while it is useful
	    (hurt, standing, carrying something medical);
	  - tutorial hints: the inventory key when the first item is picked up, the heal key
	    when hurt with medicine, equipping when a weapon is found.

	Everything is read from replicated attributes (Inv_<id>, Health, Downed, ...).
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Constants = require(Shared.Constants)
local Items = require(Shared.Data.Items)

local NetClient = require(script.Parent.Parent.Net.NetClient)
local InputController = require(script.Parent.InputController)
local TutorialController = require(script.Parent.TutorialController)

local InventoryController = {}

local Attr = Constants.Attributes
local MEDICAL_HINT_FRACTION = 0.6 -- health share below which the heal hint appears
local STARTER_GRACE = 5 -- seconds after entering in which new items are the starter items

local player = Players.LocalPlayer
local enteredAt: number? = nil

local function count(itemId: string): number
	local value = player:GetAttribute(Attr.InventoryPrefix .. itemId)
	return if type(value) == "number" then value else 0
end

local function hasMedical(): boolean
	for itemId, definition in Items do
		if definition.Use and definition.Use.Kind == "Heal" and count(itemId) > 0 then
			return true
		end
	end
	return false
end

local function healthFraction(): number
	local health = player:GetAttribute(Attr.Health)
	local maxHealth = player:GetAttribute(Attr.MaxHealth)
	if type(health) ~= "number" or type(maxHealth) ~= "number" or maxHealth <= 0 then
		return 1
	end
	return health / maxHealth
end

local function standing(): boolean
	return player:GetAttribute(Attr.InGame) == true
		and player:GetAttribute(Attr.Alive) == true
		and player:GetAttribute(Attr.Downed) ~= true
end

local function refresh()
	local hurt = healthFraction() < 0.999
	local medical = hasMedical()
	InputController.SetTouchButtonVisible("UseMedical", standing() and hurt and medical)
	if standing() and medical and healthFraction() < MEDICAL_HINT_FRACTION then
		TutorialController.Queue("medical")
	end
end

local function onInventoryChanged(itemId: string, newCount: number, oldCount: number)
	refresh()
	if newCount <= oldCount then
		return
	end
	-- the starter items (Config/Inventory) arrive right after entering: not "found"
	if enteredAt == nil or os.clock() - enteredAt < STARTER_GRACE then
		return
	end
	TutorialController.Queue("inventory")
	local definition = Items[itemId]
	if definition and definition.Weapon and player:GetAttribute(Attr.EquippedItem) == nil then
		TutorialController.Queue("weapon")
	end
end

function InventoryController.Start()
	InputController.Bind("UseMedical", function(state)
		if state == Enum.UserInputState.Begin and standing() then
			NetClient.Fire("QuickUseMedical")
		end
	end)

	local known: { [string]: number } = {}
	for itemId in Items do
		known[itemId] = count(itemId)
	end
	player.AttributeChanged:Connect(function(attribute: string)
		local prefix = Attr.InventoryPrefix
		if string.sub(attribute, 1, #prefix) == prefix then
			local itemId = string.sub(attribute, #prefix + 1)
			if Items[itemId] then
				local newCount = count(itemId)
				local oldCount = known[itemId] or 0
				known[itemId] = newCount
				onInventoryChanged(itemId, newCount, oldCount)
			end
		end
	end)
	for _, name in { Attr.Health, Attr.MaxHealth, Attr.Alive, Attr.Downed } do
		player:GetAttributeChangedSignal(name):Connect(refresh)
	end
	player:GetAttributeChangedSignal(Attr.InGame):Connect(function()
		if player:GetAttribute(Attr.InGame) == true and not enteredAt then
			enteredAt = os.clock()
		end
		refresh()
	end)
	if player:GetAttribute(Attr.InGame) == true then
		enteredAt = os.clock()
	end
	refresh()
end

return InventoryController
