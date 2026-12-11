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

	-- Chapter 2 (Phase 9a) ------------------------------------------------------------

	-- Dana Whitlock, editor of the Blackwood Gazette, at her desk in the front office.
	dana = {
		NameKey = "npc.dana.name",
		WalkSpeed = 8,
		Body = {
			Head = rgb(214, 170, 140),
			Torso = rgb(46, 52, 64), -- dark blazer
			Arms = rgb(46, 52, 64),
			Legs = rgb(36, 38, 44),
			HeightScale = 0.98,
			WidthScale = 0.96,
			DepthScale = 1,
			HeadScale = 1,
		},
		Props = {},
		Home = WorldLayout.LotCFrame(WorldLayout.Lots.Gazette)
			* CFrame.new(WorldLayout.GazetteInterior.DanaSpot + Vector3.new(0, 0.8 + WorldLayout.GazetteInterior.FloorTop, 0)),
		TalkDistance = 10,
	},

	-- Officer Cole of the Blackwood Police Department, by his patrol car.
	cole = {
		NameKey = "npc.cole.name",
		WalkSpeed = 8,
		Body = {
			Head = rgb(222, 178, 150),
			Torso = rgb(170, 150, 112), -- tan uniform shirt
			Arms = rgb(170, 150, 112),
			Legs = rgb(52, 50, 46),
			HeightScale = 1.05,
			WidthScale = 1.1,
			DepthScale = 1.05,
			HeadScale = 1,
		},
		Props = { "Cap" },
		Home = CFrame.lookAt(WorldLayout.ColeSpot.Position, WorldLayout.ColeSpot.LookAt),
		TalkDistance = 10,
	},

	-- Laura Miller, Ethan's mother, a nurse, at the emergency entrance after her night shift.
	laura = {
		NameKey = "npc.laura.name",
		WalkSpeed = 8,
		Body = {
			Head = rgb(230, 192, 162),
			Torso = rgb(74, 132, 140), -- teal scrubs
			Arms = rgb(230, 192, 162),
			Legs = rgb(74, 132, 140),
			HeightScale = 0.96,
			WidthScale = 0.95,
			DepthScale = 1,
			HeadScale = 1,
		},
		Props = {},
		Home = CFrame.lookAt(WorldLayout.LauraSpot.Position, WorldLayout.LauraSpot.LookAt),
		TalkDistance = 10,
	},

	-- Chapter 3 (Phase 9a) ------------------------------------------------------------

	-- Ray Dawes, the ranger who stayed: unshaven, in his old green ranger jacket.
	dawes = {
		NameKey = "npc.dawes.name",
		UnknownNameKey = "npc.stranger",
		WalkSpeed = 9,
		Body = {
			Head = rgb(196, 152, 120),
			Torso = rgb(66, 82, 56), -- ranger green
			Arms = rgb(66, 82, 56),
			Legs = rgb(80, 70, 56),
			HeightScale = 1.02,
			WidthScale = 0.98,
			DepthScale = 1,
			HeadScale = 1,
		},
		Props = { "Cap", "Flashlight" },
		TalkDistance = 12,
	},

	-- A man from town in his pyjamas, walking to the ridge in a trance. He does not react
	-- to anyone (no dialogue: the Talk prompt stays hidden).
	listener = {
		NameKey = "npc.listener.name",
		WalkSpeed = 5,
		Body = {
			Head = rgb(208, 168, 138),
			Torso = rgb(150, 170, 196), -- pale blue pyjamas
			Arms = rgb(150, 170, 196),
			Legs = rgb(150, 170, 196),
			HeightScale = 1,
			WidthScale = 1.02,
			DepthScale = 1,
			HeadScale = 1,
		},
		Props = {},
		TalkDistance = 8,
	},
}
