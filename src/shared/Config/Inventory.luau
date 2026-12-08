--[[
	Inventory tuning (Phase 6). Items themselves are in Shared/Data/Items.
]]

return {
	-- Slots per player. A stack of up to MaxStack items takes one slot; party story items
	-- take none.
	Slots = 8,

	-- Given once, when a player first enters the game.
	StarterItems = { flashlight = 1, battery = 1 },

	-- Order of the categories in the inventory screen.
	CategoryOrder = { "Weapon", "Tool", "Medical", "Supply", "Quest" },

	-- Walking speed while using an item (bandaging), as a multiplier.
	UseSpeedMultiplier = 0.4,

	-- Dropped items lie in the world for anyone to take, then disappear.
	DropDespawnSeconds = 600,
	DropDistance = 3, -- studs in front of the player
	MaxDropAmount = 99,
}
