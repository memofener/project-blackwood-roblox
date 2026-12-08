--[[
	Items
	Everything a player can carry (Phase 6). Texts follow the item id:
	  item.<id>        name          item.<id>.desc   one-line description

	  Category   "Weapon" | "Tool" | "Medical" | "Supply" | "Quest" (Config/Inventory.CategoryOrder)
	  MaxStack   how many fit into one inventory slot
	  Droppable  false: can never leave the inventory (the flashlight)
	  Party      true: a story item that belongs to the whole party. It is not in anyone's
	             slots; the party flag Item_<id> says the party has it (StoryItem interaction),
	             so late joiners have it too. Party items are protected: nobody can drop or
	             use them up; only the story takes them (effect TakeItem).
	  Use        what using the item does (server: InventoryService):
	               { Kind = "Heal", Amount = health, Time = seconds }
	               { Kind = "Battery", Charge = flashlight %, Time = seconds }
	  Weapon     equippable melee weapon (CombatService): DamageMultiplier on both attacks,
	             RangeBonus in studs, HitSound (Config/Audio), Prop (RigBuilder prop shown
	             in the hand while equipped)
	  Color      colour of a dropped item lying in the world
]]

local function rgb(r: number, g: number, b: number): Color3
	return Color3.fromRGB(r, g, b)
end

return {
	flashlight = {
		Category = "Tool",
		MaxStack = 1,
		Droppable = false,
		Color = rgb(40, 40, 42),
	},

	battery = {
		Category = "Supply",
		MaxStack = 6,
		Use = { Kind = "Battery", Charge = 35, Time = 1 },
		Color = rgb(214, 176, 82),
	},

	bandage = {
		Category = "Medical",
		MaxStack = 5,
		Use = { Kind = "Heal", Amount = 25, Time = 2.5 },
		Color = rgb(236, 230, 218),
	},

	first_aid_kit = {
		Category = "Medical",
		MaxStack = 2,
		Use = { Kind = "Heal", Amount = 60, Time = 4.5 },
		Color = rgb(186, 48, 44),
	},

	crowbar = {
		Category = "Weapon",
		MaxStack = 1,
		Weapon = { DamageMultiplier = 1.6, RangeBonus = 1, HitSound = "CrowbarHit", Prop = "Crowbar" },
		Color = rgb(150, 40, 36),
	},

	-- party story items
	ethan_phone = {
		Category = "Quest",
		MaxStack = 1,
		Party = true,
	},

	millie_crate = {
		Category = "Quest",
		MaxStack = 1,
		Party = true,
	},
}
