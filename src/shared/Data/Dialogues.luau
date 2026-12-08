--[[
	Dialogues
	Conversations run by DialogueService (server). Text lives in the language tables
	(Shared/Localization); every Text below is a key.

	Dialogue:
	  NPC     the NPC that speaks (Data/NPCs); it turns to the players while talking
	  Mode    "Party":    a story conversation for everyone in the game at once. Lines advance
	                      automatically (or when everyone pressed Continue); choices are a
	                      vote with a timer, majority wins, a tie goes to the host
	                      (docs/STORY_BIBLE.md, multiplayer story rules)
	          "Personal": one player talks alone (side characters); others are not
	                      interrupted
	  Start   first node
	Node:
	  Speaker   NPC id, or nil for narration
	  Text      key
	  Effects   applied when the node is shown (SessionService.ApplyEffects), e.g.
	            { SetFlag = "MetArthur", RevealName = "arthur", Hint = "crouch" }
	  Next      following node (lines without choices)
	  Choices   { Text, Next, Effects?, Requires? (SessionService.CheckCondition) }
	            Requires can also check items (Item / NoItem = "<itemId>", the player who
	            talks or the party) and side quests (QuestActive / QuestDone /
	            QuestNotStarted = "<questId>"); these are registered by InventoryService
	            and QuestService.
	  End       true: the conversation ends after this node
]]

return {
	arthur_intro = {
		NPC = "arthur",
		Mode = "Party",
		Start = "greet",
		Nodes = {
			greet = {
				Speaker = "arthur",
				Text = "dlg.arthur_intro.greet",
				Choices = {
					{ Text = "dlg.arthur_intro.greet.c1", Next = "name" },
					{ Text = "dlg.arthur_intro.greet.c2", Next = "ethan_first" },
					{ Text = "dlg.arthur_intro.greet.c3", Next = "northfield_first" },
				},
			},
			northfield_first = {
				Speaker = "arthur",
				Text = "dlg.arthur_intro.northfield_first",
				Next = "name",
			},
			name = {
				Speaker = "arthur",
				Text = "dlg.arthur_intro.name",
				Effects = { RevealName = "arthur", SetFlag = "MetArthur" },
				Choices = {
					{ Text = "dlg.arthur_intro.name.c1", Next = "ethan" },
					{
						Text = "dlg.arthur_intro.name.c2",
						Next = "rude",
						Effects = { AddCounter = { ArthurTrust = -1 } },
					},
				},
			},
			rude = {
				Speaker = "arthur",
				Text = "dlg.arthur_intro.rude",
				Next = "ethan",
			},
			ethan_first = {
				Speaker = "arthur",
				Text = "dlg.arthur_intro.ethan_first",
				Effects = { RevealName = "arthur", SetFlag = "MetArthur" },
				Next = "ethan",
			},
			ethan = {
				Speaker = "arthur",
				Text = "dlg.arthur_intro.ethan",
				Next = "phone_question",
			},
			phone_question = {
				Speaker = "arthur",
				Text = "dlg.arthur_intro.phone_question",
				Choices = {
					{
						Text = "dlg.arthur_intro.phone_question.c1",
						Next = "show_phone",
						Effects = { SetFlag = "ShowedArthurPhone", AddCounter = { ArthurTrust = 1 } },
					},
					{
						Text = "dlg.arthur_intro.phone_question.c2",
						Next = "lie",
						Effects = { SetFlag = "HidPhoneFromArthur" },
					},
				},
			},
			show_phone = {
				Speaker = "arthur",
				Text = "dlg.arthur_intro.show_phone",
				Next = "warning",
			},
			lie = {
				Speaker = "arthur",
				Text = "dlg.arthur_intro.lie",
				Next = "warning",
			},
			warning = {
				Speaker = "arthur",
				Text = "dlg.arthur_intro.warning",
				Next = "advice",
			},
			advice = {
				Speaker = "arthur",
				Text = "dlg.arthur_intro.advice",
				Effects = { Hint = "crouch" },
				Next = "advice2",
			},
			advice2 = {
				Speaker = "arthur",
				Text = "dlg.arthur_intro.advice2",
				Next = "plan",
			},
			plan = {
				Speaker = "arthur",
				Text = "dlg.arthur_intro.plan",
				Choices = {
					{ Text = "dlg.arthur_intro.plan.c1", Next = "stubborn" },
					{
						Text = "dlg.arthur_intro.plan.c2",
						Next = "agree",
						Effects = { AddCounter = { ArthurTrust = 1 } },
					},
				},
			},
			stubborn = {
				Speaker = "arthur",
				Text = "dlg.arthur_intro.stubborn",
				Next = "goodbye",
			},
			agree = {
				Speaker = "arthur",
				Text = "dlg.arthur_intro.agree",
				Next = "goodbye",
			},
			goodbye = {
				Speaker = "arthur",
				Text = "dlg.arthur_intro.goodbye",
				End = true,
			},
		},
	},

	millie_talk = {
		NPC = "millie",
		Mode = "Personal",
		Start = "greet",
		Nodes = {
			greet = {
				Speaker = "millie",
				Text = "dlg.millie_talk.greet",
				Next = "menu",
			},
			menu = {
				Speaker = "millie",
				Text = "dlg.millie_talk.menu",
				Choices = {
					{ Text = "dlg.millie_talk.menu.c1", Next = "ethan" },
					{ Text = "dlg.millie_talk.menu.c2", Next = "blackouts" },
					{ Text = "dlg.millie_talk.menu.c3", Next = "arthur", Requires = { Flag = "MetArthur" } },
					-- side quest millie_delivery (Phase 6)
					{
						Text = "dlg.millie_talk.menu.c5",
						Next = "crate_offer",
						Requires = { QuestNotStarted = "millie_delivery", NoItem = "millie_crate" },
					},
					-- the party found the crate before Millie asked for it
					{
						Text = "dlg.millie_talk.menu.c7",
						Next = "crate_early",
						Requires = { QuestNotStarted = "millie_delivery", Item = "millie_crate" },
						Effects = {
							StartQuest = "millie_delivery",
							TakeItem = { millie_crate = 1 },
							QuestEvent = "millie_crate_delivered",
						},
					},
					{
						Text = "dlg.millie_talk.menu.c6",
						Next = "crate_thanks",
						Requires = { QuestActive = "millie_delivery", Item = "millie_crate" },
						Effects = { TakeItem = { millie_crate = 1 }, QuestEvent = "millie_crate_delivered" },
					},
					{ Text = "dlg.millie_talk.menu.c4", Next = "bye" },
				},
			},
			ethan = {
				Speaker = "millie",
				Text = "dlg.millie_talk.ethan",
				Next = "ethan2",
			},
			ethan2 = {
				Speaker = "millie",
				Text = "dlg.millie_talk.ethan2",
				Next = "menu",
			},
			blackouts = {
				Speaker = "millie",
				Text = "dlg.millie_talk.blackouts",
				Next = "menu",
			},
			arthur = {
				Speaker = "millie",
				Text = "dlg.millie_talk.arthur",
				Next = "menu",
			},
			crate_offer = {
				Speaker = "millie",
				Text = "dlg.millie_talk.crate_offer",
				Next = "crate_ask",
			},
			crate_ask = {
				Speaker = "millie",
				Text = "dlg.millie_talk.crate_ask",
				Choices = {
					{
						Text = "dlg.millie_talk.crate_ask.c1",
						Next = "crate_accepted",
						Effects = { StartQuest = "millie_delivery" },
					},
					{ Text = "dlg.millie_talk.crate_ask.c2", Next = "crate_declined" },
				},
			},
			crate_accepted = {
				Speaker = "millie",
				Text = "dlg.millie_talk.crate_accepted",
				Next = "menu",
			},
			crate_declined = {
				Speaker = "millie",
				Text = "dlg.millie_talk.crate_declined",
				Next = "menu",
			},
			crate_early = {
				Speaker = "millie",
				Text = "dlg.millie_talk.crate_early",
				Next = "crate_thanks",
			},
			crate_thanks = {
				Speaker = "millie",
				Text = "dlg.millie_talk.crate_thanks",
				Next = "menu",
			},
			bye = {
				Speaker = "millie",
				Text = "dlg.millie_talk.bye",
				End = true,
			},
		},
	},
}
