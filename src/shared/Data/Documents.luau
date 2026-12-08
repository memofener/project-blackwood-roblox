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
}
