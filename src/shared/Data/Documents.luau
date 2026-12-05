--[[
	Documents
	Readable notes, newspapers and posters. The server validates that a document exists
	before telling a client to open it; the client renders it by id. Keep the content
	consistent with docs/STORY_BIBLE.md (reveal schedule!).

	Style:   "Note" (handwritten), "Newspaper", "Poster", "Log"
	OnRead:  optional session effects, applied by the server for the whole party
	         { SetFlag = "FlagName", AdvanceObjective = { From = "id", To = "id" } }
]]

return {
	ethan_note = {
		Title = "Sticky note",
		Subtitle = "Ethan's handwriting",
		Style = "Note",
		Body = "Tonight. 9 PM.\n"
			.. "The old lookout tower at the end of the logging road.\n\n"
			.. "The signal came back. Same pattern, same frequency, and it's NOT a radio station. "
			.. "I recorded it this time. You need to hear it.\n\n"
			.. "Bring flashlights. Don't tell my mom.\n\n"
			.. "- E",
		Collectible = true,
		OnRead = {
			SetFlag = "ReadEthanNote",
			AdvanceObjective = { From = "explore", To = "meet_lookout" },
		},
	},

	gazette_blackout = {
		Title = "THE BLACKWOOD GAZETTE",
		Subtitle = "Tuesday, October 15",
		Style = "Newspaper",
		Body = "THIRD BLACKOUT THIS MONTH LEAVES NORTH SIDE IN THE DARK\n\n"
			.. "Residents north of Main Street lost power for nearly four hours on Monday night, "
			.. "the third outage this month and the fifth since September. A spokesperson for "
			.. "Northfield Energy, which operates the research campus off Route 9, blamed "
			.. "\"aging distribution lines\" and declined to comment further.\n\n"
			.. "Several residents described a low humming from the direction of the forest shortly "
			.. "before the lights failed. \"It's the same every time,\" said one Maple Street resident. "
			.. "\"The dogs start first. Then the hum. Then everything goes dark.\"\n\n"
			.. "Northfield says repairs will be completed before the end of the month.",
		Collectible = true,
	},

	missing_clara = {
		Title = "MISSING",
		Subtitle = "Blackwood Police Department",
		Style = "Poster",
		Body = "CLARA REYES, 17\n\n"
			.. "Last seen October 3, 2019, near the Cedar Lake trailhead.\n"
			.. "Brown hair, green rain jacket, silver headphones.\n\n"
			.. "If you have any information, contact the Blackwood Police Department.\n\n"
			.. "(Someone has written underneath in marker:)\n"
			.. "FIVE YEARS. THEY STOPPED LOOKING AFTER TWO WEEKS.",
		Collectible = true,
	},

	diner_notice = {
		Title = "Notice",
		Subtitle = "Taped to the register",
		Style = "Note",
		Body = "Kitchen now closes at 10 PM.\n\n"
			.. "With these blackouts we can't keep the freezers running overnight. "
			.. "Coffee is still on until midnight for anybody who needs it.\n\n"
			.. "Stay safe out there, and stay off the north roads after dark.\n\n"
			.. "- Millie",
		Collectible = false,
	},

	ranger_log = {
		Title = "Ranger Station 4 - Logbook",
		Subtitle = "Last entry",
		Style = "Log",
		Body = "OCT 2\n"
			.. "Heard it again past midnight. Not elk. Not wind. Something under the ridge, like a "
			.. "dial tone held too long. The radio picked it up on every channel at once.\n\n"
			.. "Reported it to the county. County says it's \"Northfield's business\" and to log "
			.. "it and leave it alone.\n\n"
			.. "Requested transfer. Station 4 is closed until further notice.\n\n"
			.. "- R. Dawes",
		Collectible = true,
	},
}
