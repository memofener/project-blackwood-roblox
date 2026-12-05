--[[
	NPCs
	Story characters spawned by NPCService (server). There are no floating name tags: the
	Talk prompt shows the name (model attribute NameKey), so a stranger stays nameless
	until the party learns who he is.

	  NameKey         localization key of the name
	  UnknownNameKey  optional: shown until the party learns the name (effect RevealName)
	  WalkSpeed       studs per second
	  Body            HumanoidDescription values: colours and scales. No clothing or face
	                  assets are referenced yet (placeholder look, docs/ASSETS.md): body part
	                  colours stand in for clothes.
	  Props           simple primitive accessories built by NPCService ("Cap", "Apron",
	                  "Flashlight")
	  Home            optional feet CFrame for NPCs that stand at a fixed place; the story
	                  script decides when an NPC exists
	  TalkDistance    prompt range in studs
]]

local WorldLayout = require(script.Parent.WorldLayout)

local function rgb(r: number, g: number, b: number): Color3
	return Color3.fromRGB(r, g, b)
end

return {
	arthur = {
		NameKey = "npc.arthur.name",
		UnknownNameKey = "npc.stranger",
		WalkSpeed = 9,
		Body = {
			Head = rgb(204, 164, 132),
			Torso = rgb(92, 70, 48), -- brown canvas work jacket
			Arms = rgb(92, 70, 48),
			Legs = rgb(58, 64, 74), -- worn dark jeans
			HeightScale = 1.03,
			WidthScale = 1.02,
			DepthScale = 1,
			HeadScale = 1,
		},
		Props = { "Cap", "Flashlight" },
		TalkDistance = 10,
	},

	millie = {
		NameKey = "npc.millie.name",
		WalkSpeed = 7,
		Body = {
			Head = rgb(226, 186, 156),
			Torso = rgb(170, 52, 48), -- red diner uniform
			Arms = rgb(226, 186, 156),
			Legs = rgb(60, 56, 64),
			HeightScale = 0.95,
			WidthScale = 0.98,
			DepthScale = 1,
			HeadScale = 1,
		},
		Props = { "Apron" },
		-- behind the diner counter, facing the guests (World/Layout/Downtown)
		Home = WorldLayout.LotCFrame(WorldLayout.Lots.Diner) * CFrame.new(4, 1.0, 24.6),
		TalkDistance = 9,
	},
}
