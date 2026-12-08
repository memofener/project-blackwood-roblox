--[[
	Quests
	Party quests (one story for the whole server). Every quest is shared by the whole party;
	its state replicates through SessionState, so players who join later see the same
	objectives.

	Kind = "Main" (default): the story track. Exactly one main quest runs at a time
	  (SessionState: QuestId, QuestStep, QuestProgress, QuestTotal).
	Kind = "Side": optional side quests (Phase 6). Any number can run next to the main quest
	  (SessionState: Side_<id> = step, SideProgress_<id>, SideTotal_<id>, SideDone_<id>).
	  A side quest starts through its Trigger, a "StartQuest" effect (e.g. a dialogue
	  choice) or QuestService.StartQuest. It runs once per session.

	Quest:
	  Chapter, Title (key), Steps, OnComplete (effects, SessionService.ApplyEffects)
	  Kind        "Main" | "Side"
	  Summary     side quests: one line for the journal (key)
	  Trigger     side quests: { Event, Id } that starts the quest when it happens
	  Rewards     side quests: { [itemId] = count } every player in the game receives
	Step:
	  Id        unique within the quest
	  Text      objective shown in the HUD (key)
	  Detail    optional second line (key)
	  Recap     what happened so far, shown to players who join at this step (key)
	  Requires  list of events that complete the step together, in any order:
	              { Event = "DocumentRead" | "ZoneEntered" | "ItemFound" | "DialogueFinished"
	                        | "DoorOpened" | "Story", Id = "<id>" }
	            Events that happened earlier in the session count too (QuestService keeps
	            a history), so nobody gets stuck because they found something "too early".
	  Scripted  true: the chapter script completes the step (QuestService.CompleteStep)
	  OnComplete optional effects when the step completes
]]

return {
	find_ethan = {
		Kind = "Main",
		Chapter = 1,
		Title = "quest.find_ethan.title",
		Steps = {
			{
				Id = "read_note",
				Text = "quest.find_ethan.read_note",
				Detail = "quest.find_ethan.read_note.detail",
				Recap = "recap.find_ethan.read_note",
				Requires = { { Event = "DocumentRead", Id = "ethan_note" } },
			},
			{
				Id = "go_lookout",
				Text = "quest.find_ethan.go_lookout",
				Detail = "quest.find_ethan.go_lookout.detail",
				Recap = "recap.find_ethan.go_lookout",
				Requires = { { Event = "ZoneEntered", Id = "RangerLookout" } },
			},
			{
				Id = "search",
				Text = "quest.find_ethan.search",
				Detail = "quest.find_ethan.search.detail",
				Recap = "recap.find_ethan.search",
				Requires = {
					{ Event = "ItemFound", Id = "ethan_phone" },
					{ Event = "DocumentRead", Id = "ranger_log" },
				},
			},
			{
				Id = "signal",
				Text = "quest.find_ethan.signal",
				Recap = "recap.find_ethan.signal",
				Scripted = true,
			},
			{
				Id = "stranger",
				Text = "quest.find_ethan.stranger",
				Detail = "quest.find_ethan.stranger.detail",
				Recap = "recap.find_ethan.stranger",
				Scripted = true,
			},
			{
				Id = "talk_arthur",
				Text = "quest.find_ethan.talk_arthur",
				Detail = "quest.find_ethan.talk_arthur.detail",
				Recap = "recap.find_ethan.talk_arthur",
				Requires = { { Event = "DialogueFinished", Id = "arthur_intro" } },
			},
		},
		OnComplete = { SetFlag = "Chapter1Complete" },
	},

	-- After Chapter 1: free exploration until Chapter 2 exists (Phase 9). Never completes.
	free_roam = {
		Kind = "Main",
		Chapter = 1,
		Title = "quest.free_roam.title",
		Steps = {
			{
				Id = "explore",
				Text = "quest.free_roam.explore",
				Detail = "quest.free_roam.explore.detail",
				Recap = "recap.free_roam.explore",
				Scripted = true,
			},
		},
	},

	-- Side quests (Phase 6) ------------------------------------------------------------

	-- Millie asks for the crate her supplier left at the Northway gas station.
	-- Started by a choice in millie_talk; the crate is a party item (anyone can carry it).
	millie_delivery = {
		Kind = "Side",
		Chapter = 1,
		Title = "quest.millie_delivery.title",
		Summary = "quest.millie_delivery.summary",
		Steps = {
			{
				Id = "fetch",
				Text = "quest.millie_delivery.fetch",
				Detail = "quest.millie_delivery.fetch.detail",
				Recap = "recap.millie_delivery.fetch",
				Requires = { { Event = "ItemFound", Id = "millie_crate" } },
			},
			{
				Id = "deliver",
				Text = "quest.millie_delivery.deliver",
				Detail = "quest.millie_delivery.deliver.detail",
				Recap = "recap.millie_delivery.deliver",
				Requires = { { Event = "Story", Id = "millie_crate_delivered" } },
			},
		},
		Rewards = { bandage = 2 },
		OnComplete = { SetFlag = "HelpedMillie" },
	},

	-- The locked site office at SCHACHT 2. Starts when someone first enters the site.
	northfield_office = {
		Kind = "Side",
		Chapter = 1,
		Title = "quest.northfield_office.title",
		Summary = "quest.northfield_office.summary",
		Trigger = { Event = "ZoneEntered", Id = "NorthfieldSite" },
		Steps = {
			{
				Id = "get_in",
				Text = "quest.northfield_office.get_in",
				Detail = "quest.northfield_office.get_in.detail",
				Recap = "recap.northfield_office.get_in",
				Requires = { { Event = "DoorOpened", Id = "northfield_office" } },
			},
			{
				Id = "search",
				Text = "quest.northfield_office.search",
				Detail = "quest.northfield_office.search.detail",
				Recap = "recap.northfield_office.search",
				Requires = { { Event = "DocumentRead", Id = "northfield_roster" } },
			},
		},
		Rewards = { battery = 2 },
		OnComplete = { SetFlag = "SearchedNorthfieldOffice" },
	},
}
