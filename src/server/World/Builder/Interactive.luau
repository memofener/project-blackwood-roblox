--[[
	Interactive
	Helpers that create tagged interactables for InteractionService. Builders only
	describe WHAT is interactive; behaviour lives in server/Interactions.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Constants = require(ReplicatedStorage:WaitForChild("Shared").Constants)
local Primitives = require(script.Parent.Primitives)

local Attr = Constants.Attributes
local Tags = Constants.Tags

local Interactive = {}

local function tag(instance: Instance, interactionType: string, attributes)
	instance:SetAttribute(Attr.InteractionType, interactionType)
	if attributes then
		for key, value in attributes do
			instance:SetAttribute(key, value)
		end
	end
	Primitives.Tag(instance, Tags.Interactable)
end

--[[
	Hinged door filling an opening. `centre` is the opening centre with LookVector pointing
	outside (as returned by Wall.Build). The hinge is the panel's local -X edge.
	options = { Locked, LockedMessage, Color, Material, ObjectText, Glass (bool),
	            KeyItem (item id that pries the lock open), DoorId (quest event DoorOpened) }
	ObjectText / LockedMessage are localization keys or proper names (Shared/Localization).
]]
function Interactive.Door(parent: Instance, centre: CFrame, width: number, height: number, options)
	options = options or {}
	local panel = Primitives.Box(parent, centre, Vector3.new(width - 0.1, height - 0.05, 0.35),
		options.Material or Enum.Material.Wood, options.Color or Color3.fromRGB(92, 64, 46),
		{ Name = "Door" })
	panel.CanTouch = false

	-- knob on both sides, welded so it follows the swing
	local knobColor = Color3.fromRGB(190, 172, 120)
	for _, side in { -1, 1 } do
		local knob = Primitives.Ball(parent, (centre * CFrame.new(width / 2 - 0.6, -0.4, side * 0.3)).Position,
			0.35, Enum.Material.Metal, knobColor, { CanCollide = false, CastShadow = false })
		knob.Parent = panel
		Primitives.Weld(panel, knob)
	end

	if options.Glass then
		local glass = Primitives.Box(parent, centre * CFrame.new(0, height * 0.18, 0),
			Vector3.new(width * 0.55, height * 0.35, 0.4), Enum.Material.Glass, Color3.fromRGB(80, 90, 96),
			{ Transparency = 0.4, CanCollide = false, CastShadow = false })
		glass.Parent = panel
		Primitives.Weld(panel, glass)
	end

	tag(panel, "Door", {
		[Attr.Locked] = options.Locked == true,
		[Attr.LockedMessage] = options.LockedMessage,
		[Attr.ObjectText] = options.ObjectText or "obj.door",
		[Attr.KeyItem] = options.KeyItem,
		[Attr.DoorId] = options.DoorId,
	})
	return panel
end

-- A paper / poster / book part the player can read.
function Interactive.Readable(part: BasePart, documentId: string, actionText: string?)
	tag(part, "Readable", {
		[Attr.DocumentId] = documentId,
		[Attr.ActionText] = actionText,
	})
	return part
end

-- itemId: Shared/Data/Items id; amount: how many (default 1)
function Interactive.Pickup(part: BasePart, itemId: string, amount: number?, objectText: string?)
	tag(part, "Pickup", {
		[Attr.PickupId] = itemId,
		[Attr.PickupAmount] = amount,
		[Attr.ObjectText] = objectText,
	})
	return part
end

function Interactive.LightSwitch(part: BasePart, group: string, initiallyOn: boolean)
	tag(part, "LightSwitch", {
		[Attr.LightGroup] = group,
		[Attr.LightOn] = initiallyOn,
		[Attr.ObjectText] = "obj.light_switch",
	})
	return part
end

--[[
	A story item: picked up once for the whole party (server/Interactions/StoryItem).
	documentId: optional document opened for the finder (e.g. Ethan's phone screen).
]]
function Interactive.StoryItem(part: BasePart, itemId: string, documentId: string?, objectText: string)
	tag(part, "StoryItem", {
		[Attr.ItemId] = itemId,
		[Attr.DocumentId] = documentId,
		[Attr.ObjectText] = objectText,
	})
	return part
end

--[[
	An object the story switches on when it needs it (server/Interactions/StoryTrigger,
	Phase 9a). Its prompt only shows while TriggerActive is true (StoryService.SetTrigger).
	dialogueId: the party conversation using it starts; otherwise it reports the quest
	event "Story" with triggerId.
]]
function Interactive.StoryTrigger(part: BasePart, triggerId: string, dialogueId: string?, actionText: string?,
	objectText: string?)
	tag(part, "StoryTrigger", {
		[Attr.TriggerId] = triggerId,
		[Attr.TriggerActive] = false,
		[Attr.DialogueId] = dialogueId,
		[Attr.ActionText] = actionText,
		[Attr.ObjectText] = objectText,
	})
	return part
end

-- Marks an instance the chapter scripts control (found by StoryService.GetProp(propId)).
-- A locked gate or door that never opens in this version (it only explains itself):
-- handled by the Door interaction, which shows lockedMessage. Phase 8a.
function Interactive.LockedPanel(part: BasePart, lockedMessage: string, objectText: string?)
	part.CanTouch = false
	tag(part, "Door", {
		[Attr.Locked] = true,
		[Attr.LockedMessage] = lockedMessage,
		[Attr.ObjectText] = objectText,
	})
	return part
end

function Interactive.StoryProp(instance: Instance, propId: string)
	instance:SetAttribute(Attr.PropId, propId)
	Primitives.Tag(instance, Tags.StoryProp)
	return instance
end

-- Marks a light (or glowing part) as controlled by a LightSwitch group.
function Interactive.SwitchLight(instance: Instance, group: string)
	instance:SetAttribute(Attr.LightGroup, group)
	Primitives.Tag(instance, Tags.SwitchLight)
	return instance
end

return Interactive
