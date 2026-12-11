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

	-- After Chapter 1 (Phase 9a): the night goes on until the party goes to sleep on the
	-- couch at home (a party vote, dialogue sleep_vote). Then Chapter 2 starts.
	night_ends = {
		Kind = "Main",
		Chapter = 1,
		Title = "quest.night_ends.title",
		Steps = {
			{
				Id = "sleep",
				Text = "quest.night_ends.sleep",
				Detail = "quest.night_ends.sleep.detail",
				Recap = "recap.night_ends.sleep",
				Requires = { { Event = "Story", Id = "slept" } },
			},
		},
	},

	-- Chapter 2: The First Clue (Phase 9a). Friday morning: Arthur restores Ethan's
	-- recording, the party asks around town (Gazette, police, Ethan's mother).
	first_clue = {
		Kind = "Main",
		Chapter = 2,
		Title = "quest.first_clue.title",
		Steps = {
			{
				Id = "go_workshop",
				Text = "quest.first_clue.go_workshop",
				Detail = "quest.first_clue.go_workshop.detail",
				Recap = "recap.first_clue.go_workshop",
				Requires = { { Event = "ZoneEntered", Id = "Workshop" } },
			},
			{
				Id = "talk_arthur",
				Text = "quest.first_clue.talk_arthur",
				Recap = "recap.first_clue.talk_arthur",
				Requires = { { Event = "DialogueFinished", Id = "arthur_workshop" } },
			},
			{
				Id = "restore",
				Text = "quest.first_clue.restore",
				Recap = "recap.first_clue.restore",
				Scripted = true,
			},
			{
				Id = "listen",
				Text = "quest.first_clue.listen",
				Recap = "recap.first_clue.listen",
				Requires = { { Event = "DialogueFinished", Id = "arthur_signal" } },
			},
			{
				Id = "investigate",
				Text = "quest.first_clue.investigate",
				Detail = "quest.first_clue.investigate.detail",
				Recap = "recap.first_clue.investigate",
				Requires = {
					{ Event = "DocumentRead", Id = "northfield_memo" },
					{ Event = "DialogueFinished", Id = "cole_talk" },
					{ Event = "DialogueFinished", Id = "laura_talk" },
				},
			},
			{
				Id = "report",
				Text = "quest.first_clue.report",
				Detail = "quest.first_clue.report.detail",
				Recap = "recap.first_clue.report",
				Requires = { { Event = "DialogueFinished", Id = "arthur_report" } },
			},
		},
		OnComplete = { SetFlag = "Chapter2Complete" },
	},

	-- Chapter 3: The Forest (Phase 9a). Friday night: Dawes at his hidden camp, the survey
	-- stakes to the vent compound on the ridge, a man in a trance, the intake list.
	the_forest = {
		Kind = "Main",
		Chapter = 3,
		Title = "quest.the_forest.title",
		Steps = {
			{
				Id = "find_camp",
				Text = "quest.the_forest.find_camp",
				Detail = "quest.the_forest.find_camp.detail",
				Recap = "recap.the_forest.find_camp",
				Requires = { { Event = "ZoneEntered", Id = "HiddenCamp" } },
			},
			{
				Id = "meet_dawes",
				Text = "quest.the_forest.meet_dawes",
				Recap = "recap.the_forest.meet_dawes",
				Requires = { { Event = "DialogueFinished", Id = "dawes_meet" } },
			},
			{
				Id = "survey_line",
				Text = "quest.the_forest.survey_line",
				Detail = "quest.the_forest.survey_line.detail",
				Recap = "recap.the_forest.survey_line",
				Requires = { { Event = "ZoneEntered", Id = "RidgeSite" } },
			},
			{
				Id = "watch",
				Text = "quest.the_forest.watch",
				Detail = "quest.the_forest.watch.detail",
				Recap = "recap.the_forest.watch",
				Scripted = true,
			},
			{
				Id = "intake_log",
				Text = "quest.the_forest.intake_log",
				Detail = "quest.the_forest.intake_log.detail",
				Recap = "recap.the_forest.intake_log",
				Requires = { { Event = "DocumentRead", Id = "intake_log" } },
			},
			{
				Id = "meet_arthur",
				Text = "quest.the_forest.meet_arthur",
				Detail = "quest.the_forest.meet_arthur.detail",
				Recap = "recap.the_forest.meet_arthur",
				Requires = { { Event = "DialogueFinished", Id = "arthur_pickup" } },
			},
		},
		OnComplete = { SetFlag = "Chapter3Complete" },
	},

	-- After Chapter 3: free exploration until Chapter 4 exists (Phase 9b). Never completes.
	free_roam = {
		Kind = "Main",
		Chapter = 3,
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
