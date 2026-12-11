--[[
	Dialogues
	Conversations run by DialogueService (server). Text lives in the language tables
	(Shared/Localization); every Text below is a key.

	Dialogue:
	  NPC     the NPC that speaks (Data/NPCs); it turns to the players while talking.
	          nil only for party conversations without a character (narration and a vote,
	          e.g. sleep_vote, Phase 9a)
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

	-- Chapters 2 and 3 (Phase 9a) ---------------------------------------------------

	-- Phase 9a: the couch at home after Chapter 1. Narration and a party vote: sleep now?
	sleep_vote = {
		Mode = "Party",
		Start = "ask",
		Nodes = {
			ask = {
				Text = "dlg.sleep_vote.ask",
				Choices = {
					{
						Text = "dlg.sleep_vote.ask.c1",
						Next = "sleep",
						Effects = { QuestEvent = "slept" },
					},
					{ Text = "dlg.sleep_vote.ask.c2", Next = "later" },
				},
			},
			sleep = {
				Text = "dlg.sleep_vote.sleep",
				End = true,
			},
			later = {
				Text = "dlg.sleep_vote.later",
				End = true,
			},
		},
	},

	-- Chapter 2: the party brings Ethan's phone to Arthur's workshop
	arthur_workshop = {
		NPC = "arthur",
		Mode = "Party",
		Start = "greet",
		Nodes = {
			greet = {
				Speaker = "arthur",
				Text = "dlg.arthur_workshop.greet",
				Choices = {
					{ Text = "dlg.arthur_workshop.greet.c1", Next = "phone" },
					{
						Text = "dlg.arthur_workshop.greet.c2",
						Next = "confess",
						Requires = { Flag = "HidPhoneFromArthur" },
					},
				},
			},
			confess = {
				Speaker = "arthur",
				Text = "dlg.arthur_workshop.confess",
				Choices = {
					{
						Text = "dlg.arthur_workshop.confess.c1",
						Next = "phone",
						Effects = { AddCounter = { ArthurTrust = 1 } },
					},
					{ Text = "dlg.arthur_workshop.confess.c2", Next = "careful" },
				},
			},
			careful = {
				Speaker = "arthur",
				Text = "dlg.arthur_workshop.careful",
				Next = "phone",
			},
			phone = {
				Speaker = "arthur",
				Text = "dlg.arthur_workshop.phone",
				Next = "phone2",
			},
			phone2 = {
				Speaker = "arthur",
				Text = "dlg.arthur_workshop.phone2",
				End = true,
			},
		},
	},

	-- Chapter 2: after the recording is restored, Arthur sends the party into town
	arthur_signal = {
		NPC = "arthur",
		Mode = "Party",
		Start = "start",
		Nodes = {
			start = {
				Speaker = "arthur",
				Text = "dlg.arthur_signal.start",
				Effects = { ShareDocument = "restored_recording" },
				Choices = {
					{ Text = "dlg.arthur_signal.start.c1", Next = "who" },
					{ Text = "dlg.arthur_signal.start.c2", Next = "lights" },
				},
			},
			who = {
				Speaker = "arthur",
				Text = "dlg.arthur_signal.who",
				Next = "lights",
			},
			lights = {
				Speaker = "arthur",
				Text = "dlg.arthur_signal.lights",
				Next = "plan",
			},
			plan = {
				Speaker = "arthur",
				Text = "dlg.arthur_signal.plan",
				Next = "plan2",
			},
			plan2 = {
				Speaker = "arthur",
				Text = "dlg.arthur_signal.plan2",
				Choices = {
					{ Text = "dlg.arthur_signal.plan2.c1", Next = "bye" },
					{ Text = "dlg.arthur_signal.plan2.c2", Next = "police" },
				},
			},
			police = {
				Speaker = "arthur",
				Text = "dlg.arthur_signal.police",
				Next = "bye",
			},
			bye = {
				Speaker = "arthur",
				Text = "dlg.arthur_signal.bye",
				End = true,
			},
		},
	},

	-- Chapter 2: Dana Whitlock at the Gazette opens the archive
	dana_talk = {
		NPC = "dana",
		Mode = "Party",
		Start = "greet",
		Nodes = {
			greet = {
				Speaker = "dana",
				Text = "dlg.dana_talk.greet",
				Choices = {
					{ Text = "dlg.dana_talk.greet.c1", Next = "blackouts" },
					{ Text = "dlg.dana_talk.greet.c2", Next = "missing" },
				},
			},
			blackouts = {
				Speaker = "dana",
				Text = "dlg.dana_talk.blackouts",
				Next = "file",
			},
			missing = {
				Speaker = "dana",
				Text = "dlg.dana_talk.missing",
				Choices = {
					{
						Text = "dlg.dana_talk.missing.c1",
						Next = "tell",
						Effects = { SetFlag = "ToldDanaAboutEthan" },
					},
					{ Text = "dlg.dana_talk.missing.c2", Next = "careful" },
				},
			},
			tell = {
				Speaker = "dana",
				Text = "dlg.dana_talk.tell",
				Next = "file",
			},
			careful = {
				Speaker = "dana",
				Text = "dlg.dana_talk.careful",
				Next = "file",
			},
			file = {
				Speaker = "dana",
				Text = "dlg.dana_talk.file",
				Effects = { UnlockDoor = "GazetteArchiveDoor", SetFlag = "GazetteArchiveOpen" },
				Next = "dawes",
			},
			dawes = {
				Speaker = "dana",
				Text = "dlg.dana_talk.dawes",
				Effects = { ShareDocument = "dawes_message" },
				Choices = {
					{ Text = "dlg.dana_talk.dawes.c1", Next = "why" },
					{ Text = "dlg.dana_talk.dawes.c2", Next = "bye" },
				},
			},
			why = {
				Speaker = "dana",
				Text = "dlg.dana_talk.why",
				Effects = { SetFlag = "DanaWantsProof" },
				Next = "bye",
			},
			bye = {
				Speaker = "dana",
				Text = "dlg.dana_talk.bye",
				End = true,
			},
		},
	},

	-- Chapter 2: Officer Cole will not take a missing person report
	cole_talk = {
		NPC = "cole",
		Mode = "Party",
		Start = "greet",
		Nodes = {
			greet = {
				Speaker = "cole",
				Text = "dlg.cole_talk.greet",
				Choices = {
					{ Text = "dlg.cole_talk.greet.c1", Next = "report" },
					{ Text = "dlg.cole_talk.greet.c2", Next = "blackouts" },
				},
			},
			blackouts = {
				Speaker = "cole",
				Text = "dlg.cole_talk.blackouts",
				Choices = {
					{ Text = "dlg.cole_talk.blackouts.c1", Next = "report" },
				},
			},
			report = {
				Speaker = "cole",
				Text = "dlg.cole_talk.report",
				Choices = {
					{ Text = "dlg.cole_talk.report.c1", Next = "lookout" },
				},
			},
			lookout = {
				Speaker = "cole",
				Text = "dlg.cole_talk.lookout",
				Choices = {
					{
						Text = "dlg.cole_talk.lookout.c1",
						Next = "recording",
						Effects = { SetFlag = "ToldColeAboutRecording" },
					},
					{ Text = "dlg.cole_talk.lookout.c2", Next = "searched" },
				},
			},
			recording = {
				Speaker = "cole",
				Text = "dlg.cole_talk.recording",
				Choices = {
					{ Text = "dlg.cole_talk.recording.c1", Next = "refuse" },
				},
			},
			refuse = {
				Speaker = "cole",
				Text = "dlg.cole_talk.refuse",
				Next = "rules",
			},
			searched = {
				Speaker = "cole",
				Text = "dlg.cole_talk.searched",
				Next = "rules",
			},
			rules = {
				Speaker = "cole",
				Text = "dlg.cole_talk.rules",
				Choices = {
					{ Text = "dlg.cole_talk.rules.c1", Next = "threat" },
					{ Text = "dlg.cole_talk.rules.c2", Next = "bye" },
				},
			},
			threat = {
				Speaker = "cole",
				Text = "dlg.cole_talk.threat",
				Next = "bye",
			},
			bye = {
				Speaker = "cole",
				Text = "dlg.cole_talk.bye",
				End = true,
			},
		},
	},

	-- Chapter 2: Ethan's mother at the hospital after her night shift
	laura_talk = {
		NPC = "laura",
		Mode = "Party",
		Start = "greet",
		Nodes = {
			greet = {
				Speaker = "laura",
				Text = "dlg.laura_talk.greet",
				Choices = {
					{
						Text = "dlg.laura_talk.greet.c1",
						Next = "truth",
						Effects = { SetFlag = "ToldLaura" },
					},
					{
						Text = "dlg.laura_talk.greet.c2",
						Next = "cover",
						Effects = { SetFlag = "CoveredForEthan" },
					},
				},
			},
			truth = {
				Speaker = "laura",
				Text = "dlg.laura_talk.truth",
				Next = "truth2",
			},
			truth2 = {
				Speaker = "laura",
				Text = "dlg.laura_talk.truth2",
				Choices = {
					{ Text = "dlg.laura_talk.truth2.c1", Next = "note" },
					{ Text = "dlg.laura_talk.truth2.c2", Next = "promise" },
				},
			},
			note = {
				Speaker = "laura",
				Text = "dlg.laura_talk.note",
				Next = "wanderers",
			},
			promise = {
				Speaker = "laura",
				Text = "dlg.laura_talk.promise",
				Next = "wanderers",
			},
			cover = {
				Speaker = "laura",
				Text = "dlg.laura_talk.cover",
				Next = "wanderers",
			},
			wanderers = {
				Speaker = "laura",
				Text = "dlg.laura_talk.wanderers",
				Next = "wanderers2",
			},
			wanderers2 = {
				Speaker = "laura",
				Text = "dlg.laura_talk.wanderers2",
				Choices = {
					{ Text = "dlg.laura_talk.wanderers2.c1", Next = "rh" },
					{ Text = "dlg.laura_talk.wanderers2.c2", Next = "where" },
				},
			},
			rh = {
				Speaker = "laura",
				Text = "dlg.laura_talk.rh",
				Next = "bye",
			},
			where = {
				Speaker = "laura",
				Text = "dlg.laura_talk.where",
				Next = "bye",
			},
			bye = {
				Speaker = "laura",
				Text = "dlg.laura_talk.bye",
				End = true,
			},
		},
	},

	-- Chapter 2: back at the workshop; the plan for the night
	arthur_report = {
		NPC = "arthur",
		Mode = "Party",
		Start = "greet",
		Nodes = {
			greet = {
				Speaker = "arthur",
				Text = "dlg.arthur_report.greet",
				Choices = {
					{
						Text = "dlg.arthur_report.greet.c1",
						Next = "memo",
						Effects = { SetFlag = "ShowedArthurMemo", AddCounter = { ArthurTrust = 1 } },
					},
					{
						Text = "dlg.arthur_report.greet.c2",
						Next = "hold",
						Effects = { SetFlag = "HidMemoFromArthur" },
					},
				},
			},
			memo = {
				Speaker = "arthur",
				Text = "dlg.arthur_report.memo",
				Choices = {
					{ Text = "dlg.arthur_report.memo.c1", Next = "deny" },
					{ Text = "dlg.arthur_report.memo.c2", Next = "laura_rh" },
				},
			},
			deny = {
				Speaker = "arthur",
				Text = "dlg.arthur_report.deny",
				Next = "dawes",
			},
			laura_rh = {
				Speaker = "arthur",
				Text = "dlg.arthur_report.laura_rh",
				Next = "dawes",
			},
			hold = {
				Speaker = "arthur",
				Text = "dlg.arthur_report.hold",
				Next = "dawes",
			},
			dawes = {
				Speaker = "arthur",
				Text = "dlg.arthur_report.dawes",
				Choices = {
					{ Text = "dlg.arthur_report.dawes.c1", Next = "plan" },
				},
			},
			plan = {
				Speaker = "arthur",
				Text = "dlg.arthur_report.plan",
				Next = "plan2",
			},
			plan2 = {
				Speaker = "arthur",
				Text = "dlg.arthur_report.plan2",
				Choices = {
					{ Text = "dlg.arthur_report.plan2.c1", Next = "knees" },
					{ Text = "dlg.arthur_report.plan2.c2", Next = "bye" },
				},
			},
			knees = {
				Speaker = "arthur",
				Text = "dlg.arthur_report.knees",
				Next = "bye",
			},
			bye = {
				Speaker = "arthur",
				Text = "dlg.arthur_report.bye",
				End = true,
			},
		},
	},

	-- Chapter 3: Ray Dawes at his hidden camp
	dawes_meet = {
		NPC = "dawes",
		Mode = "Party",
		Start = "greet",
		Nodes = {
			greet = {
				Speaker = "dawes",
				Text = "dlg.dawes_meet.greet",
				Choices = {
					{ Text = "dlg.dawes_meet.greet.c1", Next = "dana" },
					{ Text = "dlg.dawes_meet.greet.c2", Next = "friend" },
				},
			},
			dana = {
				Speaker = "dawes",
				Text = "dlg.dawes_meet.dana",
				Next = "name",
			},
			friend = {
				Speaker = "dawes",
				Text = "dlg.dawes_meet.friend",
				Next = "name",
			},
			name = {
				Speaker = "dawes",
				Text = "dlg.dawes_meet.name",
				Effects = { RevealName = "dawes", SetFlag = "MetDawes" },
				Next = "what",
			},
			what = {
				Speaker = "dawes",
				Text = "dlg.dawes_meet.what",
				Choices = {
					{ Text = "dlg.dawes_meet.what.c1", Next = "seen" },
				},
			},
			seen = {
				Speaker = "dawes",
				Text = "dlg.dawes_meet.seen",
				Next = "seen2",
			},
			seen2 = {
				Speaker = "dawes",
				Text = "dlg.dawes_meet.seen2",
				Choices = {
					{ Text = "dlg.dawes_meet.seen2.c1", Next = "hayes" },
					{ Text = "dlg.dawes_meet.seen2.c2", Next = "nobody" },
				},
			},
			nobody = {
				Speaker = "dawes",
				Text = "dlg.dawes_meet.nobody",
				Next = "hayes",
			},
			hayes = {
				Speaker = "dawes",
				Text = "dlg.dawes_meet.hayes",
				Effects = { SetFlag = "KnowsHayes" },
				Choices = {
					{
						Text = "dlg.dawes_meet.hayes.c1",
						Next = "recording",
						Effects = { SetFlag = "ToldDawesAboutRecording" },
					},
					{ Text = "dlg.dawes_meet.hayes.c2", Next = "fence" },
				},
			},
			recording = {
				Speaker = "dawes",
				Text = "dlg.dawes_meet.recording",
				Next = "fence",
			},
			fence = {
				Speaker = "dawes",
				Text = "dlg.dawes_meet.fence",
				Effects = { ShareDocument = "dawes_notebook" },
				Next = "advice",
			},
			advice = {
				Speaker = "dawes",
				Text = "dlg.dawes_meet.advice",
				Effects = { Hint = "stealth" },
				Next = "bye",
			},
			bye = {
				Speaker = "dawes",
				Text = "dlg.dawes_meet.bye",
				End = true,
			},
		},
	},

	-- Chapter 3: Arthur waits at the lookout at midnight
	arthur_pickup = {
		NPC = "arthur",
		Mode = "Party",
		Start = "greet",
		Nodes = {
			greet = {
				Speaker = "arthur",
				Text = "dlg.arthur_pickup.greet",
				Choices = {
					{
						Text = "dlg.arthur_pickup.greet.c1",
						Next = "log",
						Effects = { SetFlag = "ShowedArthurIntake", AddCounter = { ArthurTrust = 1 } },
					},
					{
						Text = "dlg.arthur_pickup.greet.c2",
						Next = "hide",
						Effects = { SetFlag = "HidIntakeFromArthur" },
					},
				},
			},
			log = {
				Speaker = "arthur",
				Text = "dlg.arthur_pickup.log",
				Next = "alive",
			},
			hide = {
				Speaker = "arthur",
				Text = "dlg.arthur_pickup.hide",
				Next = "alive",
			},
			alive = {
				Speaker = "arthur",
				Text = "dlg.arthur_pickup.alive",
				Choices = {
					{ Text = "dlg.arthur_pickup.alive.c1", Next = "way" },
				},
			},
			way = {
				Speaker = "arthur",
				Text = "dlg.arthur_pickup.way",
				Next = "way2",
			},
			way2 = {
				Speaker = "arthur",
				Text = "dlg.arthur_pickup.way2",
				End = true,
			},
		},
	},
}
