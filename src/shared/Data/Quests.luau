--[[
	Quests
	Party quests (one story for the whole server). QuestService runs exactly one active
	quest; its state replicates through SessionState (QuestId, QuestStep, QuestProgress,
	QuestTotal), so players who join later see the same objective.

	Quest:  Chapter, Title (key), Steps, OnComplete (effects, SessionService.ApplyEffects)
	Step:
	  Id        unique within the quest
	  Text      objective shown in the HUD (key)
	  Detail    optional second line (key)
	  Recap     what happened so far, shown to players who join at this step (key)
	  Requires  list of events that complete the step together, in any order:
	              { Event = "DocumentRead" | "ZoneEntered" | "ItemFound" | "DialogueFinished"
	                        | "Story", Id = "<id>" }
	            Events that happened earlier in the session count too (QuestService keeps
	            a history), so nobody gets stuck because they found something "too early".
	  Scripted  true: the chapter script completes the step (QuestService.CompleteStep)
	  OnComplete optional effects when the step completes
]]

return {
	find_ethan = {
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
}
