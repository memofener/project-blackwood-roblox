--[[
	InventoryService
	Server authority for every player's personal inventory (Phase 6). Items are defined in
	Shared/Data/Items, the rules (slots, stacks) in Shared/Modules/InventoryModel.

	Replicated on the Player (everyone sees it, also late joiners and the party UI):
	  Inv_<itemId> = count (nil when none), EquippedItem = weapon item id (nil = fists)
	While an item is being used (bandaging, loading batteries), on the character:
	  UsingItem = item id, UseStartedAt / UseEndsAt = server time (progress bar for all)

	Party story items (Items Party = true, e.g. Ethan's phone) are not in anyone's slots:
	the party flag Item_<id> says the party has them (StoryItem interaction). Has() and the
	"Item" dialogue condition count them for every player; only the story takes them away
	(effect TakeItem).

	Clients send intent only (InventoryUse / InventoryDrop / InventoryEquip /
	QuickUseMedical, validated by their Guards); the server checks that the player has the
	item and may use it right now, and decides the outcome.

	Using takes time (Use.Time): the player is slowed, cannot fight, and the use is
	interrupted by damage, going down or dying. The item is consumed when the use completes.
	Items stay with the player through death and party wipes.

	Saving (Phase 7, DataService): the inventory, the equipped weapon and whether the
	starter items were given are loaded with the player's data (DataService.Loaded) and
	written into it on every change. Rewards with an id (side quests) are recorded in the
	player's data before they are granted, so each player receives each reward only once.
	A party item the story took (TakeItem) also sets the party flag ItemUsed_<id>, so a
	continued game does not put it back into the world.

	  InventoryService.Give(player, "battery", 2) -> given (notifies the player)
	  InventoryService.Take(player, "bandage", 1) -> taken
	  InventoryService.Has(player, "crowbar")

	Effects registered here (data files): GiveItem = { [id] = n } (the acting player),
	TakeItem = { [id] = n }, RewardItems = { [id] = n } or { Id = "<rewardId>", Items = { [id] = n } }
	(every player in the game; with an Id once per player).
	Conditions: Item = "<id>", NoItem = "<id>" (the acting player, or the party for party
	items).
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Constants = require(Shared.Constants)
local InventoryConfig = require(Shared.Config.Inventory)
local Items = require(Shared.Data.Items)
local InventoryModel = require(Shared.Modules.InventoryModel)
local Signal = require(Shared.Modules.Signal)

local NetServer = require(script.Parent.Parent.Net.NetServer)
local RigBuilder = require(script.Parent.Parent.Modules.RigBuilder)
local CombatService = require(script.Parent.CombatService)
local DataService = require(script.Parent.DataService)
local FlashlightService = require(script.Parent.FlashlightService)
local HealthService = require(script.Parent.HealthService)
local MovementService = require(script.Parent.MovementService)
local PlayerService = require(script.Parent.PlayerService)
local SessionService = require(script.Parent.SessionService)

local Attr = Constants.Attributes
local Tags = Constants.Tags

local FLASHLIGHT_ITEM = "flashlight"
local PARTY_FLAG_PREFIX = "Item_"
local USED_FLAG_PREFIX = "ItemUsed_"

-- Size of an item lying in the world, by category.
local DROP_SIZES = {
	Weapon = Vector3.new(2.5, 0.2, 0.3),
	Tool = Vector3.new(1.2, 0.35, 0.35),
	Medical = Vector3.new(1, 0.5, 0.8),
	Supply = Vector3.new(0.8, 0.4, 0.5),
	Quest = Vector3.new(1, 1, 1),
}

local InventoryService = {}

InventoryService.Changed = Signal.new() -- (player, itemId, count)

type ActiveUse = {
	ItemId: string,
	Token: {},
}

local inventories: { [Player]: InventoryModel.Inventory } = {}
local activeUses: { [Player]: ActiveUse } = {}
local starterGiven: { [Player]: boolean } = {}
local dropsFolder: Folder? = nil

local function notify(player: Player, key: string, args: { [string]: any }?, kind: string?)
	NetServer.FireClient("Notify", player, { Key = key, Args = args, Kind = kind or "Info" })
end

local function itemKey(itemId: string): string
	return "item." .. itemId
end

local function inventoryOf(player: Player): InventoryModel.Inventory
	local inventory = inventories[player]
	if not inventory then
		inventory = {}
		inventories[player] = inventory
	end
	return inventory
end

local function publish(player: Player, itemId: string)
	local count = InventoryModel.Count(inventoryOf(player), itemId)
	player:SetAttribute(Attr.InventoryPrefix .. itemId, if count > 0 then count else nil)
	DataService.Update(player, function(data)
		data.Inventory[itemId] = if count > 0 then count else nil
	end)
	if itemId == FLASHLIGHT_ITEM then
		FlashlightService.SetHasFlashlight(player, count > 0)
	end
	InventoryService.Changed:Fire(player, itemId, count)
end

--[[ Queries ---------------------------------------------------------------------------- ]]

function InventoryService.PartyHas(itemId: string): boolean
	return SessionService.GetFlag(PARTY_FLAG_PREFIX .. itemId) == true
end

-- Personal count; party items count 1 for everybody once the party has them.
function InventoryService.Count(player: Player, itemId: string): number
	local definition = Items[itemId]
	if definition and definition.Party then
		return if InventoryService.PartyHas(itemId) then 1 else 0
	end
	return InventoryModel.Count(inventoryOf(player), itemId)
end

function InventoryService.Has(player: Player, itemId: string): boolean
	return InventoryService.Count(player, itemId) > 0
end

function InventoryService.GetEquipped(player: Player): string?
	local itemId = player:GetAttribute(Attr.EquippedItem)
	return if type(itemId) == "string" then itemId else nil
end

function InventoryService.GetItems(player: Player): { [string]: number }
	return table.clone(inventoryOf(player))
end

--[[ Equipment -------------------------------------------------------------------------- ]]

local function removeWeaponProps(character: Model)
	for itemId, definition in Items do
		if definition.Weapon then
			local propName = definition.Weapon.Prop or itemId
			for _, child in character:GetChildren() do
				if child.Name == propName and child:IsA("BasePart") then
					child:Destroy()
				end
			end
		end
	end
end

local function attachWeaponProp(player: Player)
	local character = PlayerService.GetAliveCharacter(player)
	if not character then
		return
	end
	removeWeaponProps(character)
	local itemId = InventoryService.GetEquipped(player)
	local definition = itemId and Items[itemId]
	if definition and definition.Weapon then
		local propName = definition.Weapon.Prop
		if propName and RigBuilder.KnownProps[propName] then
			RigBuilder.AddProps(character, { propName })
		end
	end
end

local function setEquipped(player: Player, itemId: string?)
	if InventoryService.GetEquipped(player) == itemId then
		return
	end
	player:SetAttribute(Attr.EquippedItem, itemId)
	DataService.Update(player, function(data)
		data.Equipped = itemId
	end)
	attachWeaponProp(player)
	local _, _, root = PlayerService.GetAliveCharacter(player)
	if root then
		NetServer.FireAllClients("PlaySound", "ItemEquip", root.Position)
	end
end

--[[ Give / take ------------------------------------------------------------------------- ]]

-- Gives up to `count`. Returns how many the player actually received. Unless quiet, the
-- player is told what they got and whether something did not fit.
function InventoryService.Give(player: Player, itemId: string, count: number, quiet: boolean?): number
	local definition = Items[itemId]
	if not definition or count <= 0 then
		return 0
	end
	if definition.Party then
		if InventoryService.PartyHas(itemId) then
			return 0
		end
		SessionService.SetFlag(PARTY_FLAG_PREFIX .. itemId, true)
		return 1
	end
	local given = InventoryModel.Add(Items, inventoryOf(player), InventoryConfig.Slots, itemId, count)
	if given > 0 then
		publish(player, itemId)
	end
	if not quiet then
		if given <= 0 then
			notify(player, "notify.inventory_full", { item = itemKey(itemId) }, "Warning")
		elseif given < count then
			notify(player, "notify.inventory_partial", { count = given, item = itemKey(itemId) }, "Warning")
		else
			notify(player, "notify.item_added", { count = given, item = itemKey(itemId) }, "Item")
		end
	end
	return given
end

local cancelUse: (player: Player, notifyPlayer: boolean) -> ()

-- Takes up to `count`. Party items are taken from the whole party. Returns how many.
function InventoryService.Take(player: Player, itemId: string, count: number): number
	local definition = Items[itemId]
	if not definition or count <= 0 then
		return 0
	end
	if definition.Party then
		if not InventoryService.PartyHas(itemId) then
			return 0
		end
		SessionService.ClearFlag(PARTY_FLAG_PREFIX .. itemId)
		SessionService.SetFlag(USED_FLAG_PREFIX .. itemId, true)
		return 1
	end
	local inventory = inventoryOf(player)
	local taken = InventoryModel.Remove(inventory, itemId, count)
	if taken > 0 then
		publish(player, itemId)
		if InventoryModel.Count(inventory, itemId) == 0 then
			if InventoryService.GetEquipped(player) == itemId then
				setEquipped(player, nil)
			end
			local use = activeUses[player]
			if use and use.ItemId == itemId then
				cancelUse(player, false)
			end
		end
	end
	return taken
end

--[[ Dropping ------------------------------------------------------------------------------ ]]

local function dropPosition(player: Player): Vector3?
	local character, _, root = PlayerService.GetAliveCharacter(player)
	if not character or not root then
		return nil
	end
	local look = root.CFrame.LookVector
	local flat = Vector3.new(look.X, 0, look.Z)
	flat = if flat.Magnitude > 0.01 then flat.Unit else Vector3.new(0, 0, -1)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	local exclude: { Instance } = {}
	for _, other in Players:GetPlayers() do
		if other.Character then
			table.insert(exclude, other.Character)
		end
	end
	if dropsFolder then
		table.insert(exclude, dropsFolder)
	end
	params.FilterDescendantsInstances = exclude
	params.RespectCanCollide = true

	-- in front of the player unless a wall is in the way, then at their feet
	local wanted = root.Position + flat * InventoryConfig.DropDistance
	local blocked = workspace:Raycast(root.Position, wanted - root.Position, params)
	local origin = if blocked then root.Position else wanted
	local ground = workspace:Raycast(origin + Vector3.new(0, 1, 0), Vector3.new(0, -12, 0), params)
	if ground then
		return ground.Position
	end
	return root.Position - Vector3.new(0, 3, 0)
end

-- Puts `count` items into the world near the player as a pickup anyone can take.
-- The items must already be out of the inventory. Returns false if there was no place.
function InventoryService.DropNear(player: Player, itemId: string, count: number): boolean
	local definition = Items[itemId]
	local folder = dropsFolder
	local position = dropPosition(player)
	if not definition or definition.Party or count <= 0 or not folder or not position then
		return false
	end
	local size = DROP_SIZES[definition.Category] or Vector3.new(0.8, 0.4, 0.8)
	local part = Instance.new("Part")
	part.Name = "Drop_" .. itemId
	part.Size = size
	part.Anchored = true
	part.CanCollide = false
	part.CanTouch = false
	part.Color = definition.Color or Color3.fromRGB(200, 200, 200)
	part.Material = if definition.Category == "Weapon" or definition.Category == "Tool"
		then Enum.Material.Metal
		else Enum.Material.SmoothPlastic
	part.CFrame = CFrame.new(position + Vector3.new(0, size.Y / 2, 0))
		* CFrame.Angles(0, math.rad(math.random(0, 359)), 0)
	local expiresAt = workspace:GetServerTimeNow() + InventoryConfig.DropDespawnSeconds
	part:SetAttribute(Attr.InteractionType, "Pickup")
	part:SetAttribute(Attr.PickupId, itemId)
	part:SetAttribute(Attr.PickupAmount, count)
	part:SetAttribute(Attr.ObjectText, itemKey(itemId))
	part:SetAttribute(Attr.DropExpiresAt, expiresAt)
	part.Parent = folder
	part:AddTag(Tags.Interactable)
	task.delay(InventoryConfig.DropDespawnSeconds, function()
		if part.Parent then
			part:Destroy()
		end
	end)
	return true
end

local function onDrop(player: Player, itemId: string, amount: number)
	local definition = Items[itemId]
	if not InventoryModel.CanDrop(definition) or not PlayerService.GetAliveCharacter(player) then
		return
	end
	if HealthService.IsDowned(player) then
		return
	end
	local count = math.min(amount, InventoryConfig.MaxDropAmount, InventoryService.Count(player, itemId))
	if count <= 0 then
		return
	end
	local taken = InventoryService.Take(player, itemId, count)
	if taken <= 0 then
		return
	end
	if InventoryService.DropNear(player, itemId, taken) then
		notify(player, "notify.item_dropped", { count = taken, item = itemKey(itemId) }, "Item")
	else
		-- nowhere to put it: give it back rather than losing it
		InventoryModel.Add(Items, inventoryOf(player), math.huge, itemId, taken)
		publish(player, itemId)
	end
end

--[[ Using ---------------------------------------------------------------------------------- ]]

local function clearUseAttributes(player: Player)
	local character = player.Character
	if character then
		character:SetAttribute(Attr.UsingItem, nil)
		character:SetAttribute(Attr.UseStartedAt, nil)
		character:SetAttribute(Attr.UseEndsAt, nil)
	end
	MovementService.SetSpeedMultiplier(player, "Item", nil)
end

cancelUse = function(player: Player, notifyPlayer: boolean)
	local use = activeUses[player]
	if not use then
		return
	end
	activeUses[player] = nil
	clearUseAttributes(player)
	if notifyPlayer then
		notify(player, "notify.use_cancelled", { item = itemKey(use.ItemId) }, "Warning")
	end
end

-- What using the item would do right now. Returns an error key if it would do nothing.
local function useBlockedReason(player: Player, use): string?
	if use.Kind == "Heal" then
		if HealthService.GetMissing(player) <= 0 then
			return "notify.health_full"
		end
	elseif use.Kind == "Battery" then
		if not FlashlightService.HasFlashlight(player) then
			return "notify.no_flashlight"
		end
		if FlashlightService.IsFull(player) then
			return "notify.battery_full"
		end
	else
		return "notify.cannot_use_now"
	end
	return nil
end

local function applyUse(player: Player, itemId: string, use)
	if use.Kind == "Heal" then
		local healed = HealthService.Heal(player, use.Amount)
		if healed > 0 then
			notify(player, "notify.healed", { amount = math.floor(healed + 0.5) }, "Item")
		end
	elseif use.Kind == "Battery" then
		local added = FlashlightService.AddBattery(player, use.Charge)
		if added > 0 then
			notify(player, "notify.battery_added", { amount = math.floor(added + 0.5) }, "Item")
		end
	end
	InventoryService.Take(player, itemId, 1)
end

local function startUse(player: Player, itemId: string)
	local definition = Items[itemId]
	local use = definition and definition.Use
	if not use or definition.Party or InventoryService.Count(player, itemId) <= 0 then
		return
	end
	if activeUses[player] then
		return -- one thing at a time
	end
	local character, _, root = PlayerService.GetAliveCharacter(player)
	if not character or not root or not HealthService.IsStanding(player) or CombatService.IsBusy(player) then
		notify(player, "notify.cannot_use_now", nil, "Info")
		return
	end
	local reason = useBlockedReason(player, use)
	if reason then
		notify(player, reason, nil, "Info")
		return
	end

	local token = {}
	activeUses[player] = { ItemId = itemId, Token = token }
	local now = workspace:GetServerTimeNow()
	local duration = math.max(use.Time or 0, 0)
	character:SetAttribute(Attr.UsingItem, itemId)
	character:SetAttribute(Attr.UseStartedAt, now)
	character:SetAttribute(Attr.UseEndsAt, now + duration)
	MovementService.SetSpeedMultiplier(player, "Item", InventoryConfig.UseSpeedMultiplier)
	NetServer.FireAllClients("PlaySound", if use.Kind == "Heal" then "UseMedical" else "BatteryPickup",
		root.Position)

	task.delay(duration, function()
		local active = activeUses[player]
		if not active or active.Token ~= token then
			return -- cancelled or replaced
		end
		activeUses[player] = nil
		clearUseAttributes(player)
		if player.Parent ~= Players or not HealthService.IsStanding(player) then
			return
		end
		if InventoryService.Count(player, itemId) <= 0 then
			return
		end
		-- the situation may have changed while bandaging (e.g. someone else healed)
		local late = useBlockedReason(player, use)
		if late then
			notify(player, late, nil, "Info")
			return
		end
		applyUse(player, itemId, use)
	end)
end

function InventoryService.IsUsing(player: Player): boolean
	return activeUses[player] ~= nil
end

local function onQuickUseMedical(player: Player)
	if activeUses[player] then
		return
	end
	local missing = HealthService.GetMissing(player)
	if missing <= 0 then
		notify(player, "notify.health_full", nil, "Info")
		return
	end
	local itemId = InventoryModel.PickMedical(Items, inventoryOf(player), missing)
	if not itemId then
		notify(player, "notify.no_medical", nil, "Info")
		return
	end
	startUse(player, itemId)
end

local function onEquip(player: Player, itemId: string)
	if itemId == "" then
		if InventoryService.GetEquipped(player) then
			setEquipped(player, nil)
			notify(player, "notify.unequipped", nil, "Item")
		end
		return
	end
	local definition = Items[itemId]
	if not definition or not definition.Weapon or InventoryService.Count(player, itemId) <= 0 then
		return
	end
	if InventoryService.GetEquipped(player) == itemId then
		return
	end
	setEquipped(player, itemId)
	notify(player, "notify.equipped", { item = itemKey(itemId) }, "Item")
end

-- Flashlight auto-reload (FlashlightService asks when switched on with an empty battery):
-- loads the first battery item at once, without the use time.
local function rechargeFromInventory(player: Player): boolean
	for itemId, count in inventoryOf(player) do
		local definition = Items[itemId]
		local use = definition and definition.Use
		if count > 0 and use and use.Kind == "Battery" then
			if FlashlightService.AddBattery(player, use.Charge) > 0 then
				InventoryService.Take(player, itemId, 1)
				return true
			end
		end
	end
	return false
end

--[[ Effects and conditions for data files ------------------------------------------------ ]]

local function inGamePlayers(): { Player }
	local list = {}
	for _, player in Players:GetPlayers() do
		if player:GetAttribute(Attr.InGame) == true then
			table.insert(list, player)
		end
	end
	return list
end

-- Gives every player in the game the reward; what does not fit lands at their feet.
-- rewardId: each player receives it only once (recorded in their data first).
local function reward(items: { [string]: number }, rewardId: string?)
	for _, player in inGamePlayers() do
		if rewardId and not DataService.MarkReward(player, rewardId) then
			notify(player, "notify.reward_already", nil, "Info")
			continue
		end
		for itemId, count in items do
			local given = InventoryService.Give(player, itemId, count, true)
			if given > 0 then
				notify(player, "notify.reward", { count = given, item = itemKey(itemId) }, "Item")
			end
			local left = count - given
			if left > 0 and not (Items[itemId] and Items[itemId].Party) then
				if InventoryService.DropNear(player, itemId, left) then
					notify(player, "notify.reward_dropped", { item = itemKey(itemId) }, "Warning")
				end
			end
		end
	end
end

local function registerEffects()
	SessionService.RegisterEffect("GiveItem", function(value, player)
		if player then
			for itemId, count in value do
				InventoryService.Give(player, itemId, count)
			end
		end
	end)
	SessionService.RegisterEffect("TakeItem", function(value, player)
		for itemId, count in value do
			local definition = Items[itemId]
			if definition and definition.Party then
				if InventoryService.Take(player :: any, itemId, count) > 0 then
					for _, other in inGamePlayers() do
						notify(other, "notify.item_handed_over", { item = itemKey(itemId) }, "Item")
					end
				end
			elseif player then
				if InventoryService.Take(player, itemId, count) > 0 then
					notify(player, "notify.item_handed_over", { item = itemKey(itemId) }, "Item")
				end
			end
		end
	end)
	SessionService.RegisterEffect("RewardItems", function(value)
		if type(value.Items) == "table" then
			reward(value.Items, if type(value.Id) == "string" then value.Id else nil)
		else
			reward(value, nil)
		end
	end)

	SessionService.RegisterCondition("Item", function(itemId, player)
		local definition = Items[itemId]
		if definition and definition.Party then
			return InventoryService.PartyHas(itemId)
		end
		return player ~= nil and InventoryService.Has(player, itemId)
	end)
	SessionService.RegisterCondition("NoItem", function(itemId, player)
		local definition = Items[itemId]
		if definition and definition.Party then
			return not InventoryService.PartyHas(itemId)
		end
		return player == nil or not InventoryService.Has(player, itemId)
	end)
end

--[[ Lifecycle ------------------------------------------------------------------------------ ]]

local function onCharacterReady(player: Player)
	cancelUse(player, false)
	if not starterGiven[player] then
		starterGiven[player] = true
		local data = DataService.Get(player)
		if not (data and data.StarterGiven) then
			for itemId, count in InventoryConfig.StarterItems do
				InventoryService.Give(player, itemId, count, true)
			end
			DataService.Update(player, function(saved)
				saved.StarterGiven = true
			end)
		end
	end
	-- the flashlight follows the item (also after a respawn)
	FlashlightService.SetHasFlashlight(player, InventoryService.Count(player, FLASHLIGHT_ITEM) > 0)
	attachWeaponProp(player)
end

-- Puts the saved inventory in place (DataService.Loaded; the player is still in the menu).
local function applySaved(player: Player, data)
	local inventory = inventoryOf(player)
	table.clear(inventory)
	for itemId, count in data.Inventory do
		inventory[itemId] = count
	end
	local equipped = data.Equipped
	for itemId, definition in Items do
		if not definition.Party then
			publish(player, itemId)
		end
	end
	setEquipped(player, equipped)
	-- given only if the data says so (a new player gets them with the first character)
	starterGiven[player] = nil
end

-- "New game" for this player (LobbyService, after DataService.ResetProgress): empty
-- inventory, bare hands; the starter items come again with the next character.
function InventoryService.ResetForNewGame(player: Player)
	cancelUse(player, false)
	local inventory = inventoryOf(player)
	table.clear(inventory)
	for itemId, definition in Items do
		if not definition.Party then
			publish(player, itemId)
		end
	end
	setEquipped(player, nil)
	starterGiven[player] = nil
end

function InventoryService.Init()
	local existing = workspace:FindFirstChild(Constants.Names.Drops)
	if existing then
		existing:Destroy()
	end
	local folder = Instance.new("Folder")
	folder.Name = Constants.Names.Drops
	folder.Parent = workspace
	dropsFolder = folder

	NetServer.On("InventoryUse", function(player, itemId: string)
		local definition = Items[itemId]
		if definition and definition.Weapon and not definition.Use then
			onEquip(player, if InventoryService.GetEquipped(player) == itemId then "" else itemId)
		else
			startUse(player, itemId)
		end
	end)
	NetServer.On("InventoryDrop", onDrop)
	NetServer.On("InventoryEquip", onEquip)
	NetServer.On("QuickUseMedical", onQuickUseMedical)

	FlashlightService.SetRechargeProvider(rechargeFromInventory)
	registerEffects()

	PlayerService.CharacterReady:Connect(onCharacterReady)
	DataService.Loaded:Connect(applySaved)
	PlayerService.CharacterDied:Connect(function(player)
		cancelUse(player, false)
	end)
	HealthService.Damaged:Connect(function(player)
		cancelUse(player, true)
	end)
	HealthService.DownedChanged:Connect(function(player, downed)
		if downed then
			cancelUse(player, false)
		end
	end)
	Players.PlayerRemoving:Connect(function(player)
		activeUses[player] = nil
		inventories[player] = nil
		starterGiven[player] = nil
	end)
end

return InventoryService
