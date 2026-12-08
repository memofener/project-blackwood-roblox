--[[
	InventoryModel
	Pure inventory rules for InventoryService and the unit tests. An inventory is a table
	item id -> count. Capacity is counted in slots: a stack of up to MaxStack items of one
	kind takes one slot. Party story items (Data/Items Party = true) never take slots and
	never enter a personal inventory.

	items = Shared/Data/Items, slots = Config/Inventory.Slots
]]

local InventoryModel = {}

export type Inventory = { [string]: number }

-- Slots that `count` items of one kind occupy.
function InventoryModel.SlotsFor(definition, count: number): number
	if not definition or definition.Party or count <= 0 then
		return 0
	end
	return math.ceil(count / math.max(definition.MaxStack, 1))
end

function InventoryModel.SlotsUsed(items, inventory: Inventory): number
	local used = 0
	for itemId, count in inventory do
		used += InventoryModel.SlotsFor(items[itemId], count)
	end
	return used
end

function InventoryModel.Count(inventory: Inventory, itemId: string): number
	return inventory[itemId] or 0
end

-- How many more of `itemId` fit: the room left in its last stack plus whole free slots.
function InventoryModel.SpaceFor(items, inventory: Inventory, slots: number, itemId: string): number
	local definition = items[itemId]
	if not definition or definition.Party then
		return 0
	end
	local stack = math.max(definition.MaxStack, 1)
	local count = InventoryModel.Count(inventory, itemId)
	local roomInStacks = InventoryModel.SlotsFor(definition, count) * stack - count
	local freeSlots = math.max(0, slots - InventoryModel.SlotsUsed(items, inventory))
	return roomInStacks + freeSlots * stack
end

-- Adds as many as fit. Returns the number added (0..count).
function InventoryModel.Add(items, inventory: Inventory, slots: number, itemId: string, count: number): number
	if count <= 0 then
		return 0
	end
	local added = math.min(count, InventoryModel.SpaceFor(items, inventory, slots, itemId))
	if added > 0 then
		inventory[itemId] = InventoryModel.Count(inventory, itemId) + added
	end
	return added
end

-- Removes up to `count`. Returns the number removed.
function InventoryModel.Remove(inventory: Inventory, itemId: string, count: number): number
	local have = InventoryModel.Count(inventory, itemId)
	local removed = math.clamp(count, 0, have)
	if removed > 0 then
		local left = have - removed
		inventory[itemId] = if left > 0 then left else nil
	end
	return removed
end

function InventoryModel.CanDrop(definition): boolean
	return definition ~= nil and not definition.Party and definition.Droppable ~= false
end

-- Entries { Id, Count } sorted by category (categoryOrder), then by id.
function InventoryModel.Sorted(items, inventory: Inventory, categoryOrder: { string }): { { Id: string, Count: number } }
	local rank = {}
	for index, category in categoryOrder do
		rank[category] = index
	end
	local list = {}
	for itemId, count in inventory do
		if count > 0 and items[itemId] then
			table.insert(list, { Id = itemId, Count = count })
		end
	end
	table.sort(list, function(a, b)
		local rankA = rank[items[a.Id].Category] or math.huge
		local rankB = rank[items[b.Id].Category] or math.huge
		if rankA ~= rankB then
			return rankA < rankB
		end
		return a.Id < b.Id
	end)
	return list
end

-- The medical item to use for `missing` health: the smallest one that heals all of it,
-- otherwise the strongest one carried. nil if nothing is missing or nothing is carried.
function InventoryModel.PickMedical(items, inventory: Inventory, missing: number): string?
	if missing <= 0 then
		return nil
	end
	local best, bestAmount = nil, -math.huge
	local covering, coveringAmount = nil, math.huge
	for itemId, count in inventory do
		local definition = items[itemId]
		local use = definition and definition.Use
		if count > 0 and use and use.Kind == "Heal" then
			if use.Amount >= missing and use.Amount < coveringAmount then
				covering, coveringAmount = itemId, use.Amount
			end
			if use.Amount > bestAmount then
				best, bestAmount = itemId, use.Amount
			end
		end
	end
	return covering or best
end

return InventoryModel
