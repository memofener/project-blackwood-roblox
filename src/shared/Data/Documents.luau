--[[
	Documents
	Readable notes, newspapers, posters, logs and Ethan's phone. The server validates that
	a document exists before telling a client to open it; the client renders it by id.

	Text lives in the language tables (Shared/Localization) under
	  doc.<id>.title   doc.<id>.subtitle   doc.<id>.body
	Keep the content consistent with docs/STORY_BIBLE.md (reveal schedule!).

	Style:        "Note" (handwritten), "Newspaper", "Poster", "Log", "Phone"
	Collectible:  false = not kept in the journal (e.g. a shop notice)
	JournalFlag:  party flag that puts the document into EVERY player's journal once set,
	              including players who join later (shared clues in co-op)
	OnRead:       session effects applied by the server for the whole party
	              (SessionService.ApplyEffects, e.g. { SetFlag = "FlagName" })
]]

return {
	ethan_note = {
		Style = "Note",
		Collectible = true,
		JournalFlag = "ReadEthanNote",
		OnRead = { SetFlag = "ReadEthanNote" },
	},

	gazette_blackout = {
		Style = "Newspaper",
		Collectible = true,
	},

	missing_clara = {
		Style = "Poster",
		Collectible = true,
	},

	diner_notice = {
		Style = "Note",
		Collectible = false,
	},

	ranger_log = {
		Style = "Log",
		Collectible = true,
		JournalFlag = "ReadRangerLog",
		OnRead = { SetFlag = "ReadRangerLog" },
	},

	-- Opened by the StoryItem interaction when the phone is picked up (party item).
	ethan_phone = {
		Style = "Phone",
		Collectible = true,
		JournalFlag = "Item_ethan_phone",
	},

	-- Phase 6: inside the locked site office at SCHACHT 2 (side quest northfield_office).
	northfield_roster = {
		Style = "Log",
		Collectible = true,
		JournalFlag = "ReadNorthfieldRoster",
		OnRead = { SetFlag = "ReadNorthfieldRoster" },
	},

	-- Chapter 2 (Phase 9a) -------------------------------------------------------------

	-- Arthur's printout of the restored recording (handed over in arthur_signal).
	restored_recording = {
		Style = "Log",
		Collectible = true,
		JournalFlag = "HeardRecording",
		OnRead = { SetFlag = "HeardRecording" },
	},

	-- The Gazette archive: the "North side" file of blackouts and disappearances.
	gazette_archive = {
		Style = "Newspaper",
		Collectible = true,
		JournalFlag = "ReadGazetteArchive",
		OnRead = { SetFlag = "ReadGazetteArchive" },
	},

	-- A Northfield memo signed R.H., sent to the Gazette anonymously in 2019 (archive).
	northfield_memo = {
		Style = "Log",
		Collectible = true,
		JournalFlag = "ReadNorthfieldMemo",
		OnRead = { SetFlag = "ReadNorthfieldMemo" },
	},

	-- Dana's phone note about Ranger Dawes' call (on her desk; she also hands it over).
	dawes_message = {
		Style = "Note",
		Collectible = true,
		JournalFlag = "ReadDawesMessage",
		OnRead = { SetFlag = "ReadDawesMessage" },
	},

	-- Chapter 3 (Phase 9a) -------------------------------------------------------------

	-- Dawes' field notebook (handed over in dawes_meet).
	dawes_notebook = {
		Style = "Log",
		Collectible = true,
		JournalFlag = "ReadDawesNotebook",
		OnRead = { SetFlag = "ReadDawesNotebook" },
	},

	-- The intake list on the clipboard in the ridge site's gatehouse.
	intake_log = {
		Style = "Log",
		Collectible = true,
		JournalFlag = "ReadIntakeLog",
		OnRead = { SetFlag = "ReadIntakeLog" },
	},
}
