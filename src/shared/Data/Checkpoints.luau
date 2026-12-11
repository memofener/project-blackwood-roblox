--[[
	Checkpoints
	Story positions a party can continue from (Phase 7). The order is the story order:
	a later entry is "further" than an earlier one. No checkpoint = the story starts from
	the beginning (intro, Chapter 1).

	  Id       saved in each player's data (Story.Checkpoint)
	  Chapter  chapter number shown with it
	  Label    what the main menu shows for "Continue" (key)
	  Live     true: after this checkpoint the party is in free play (no scripted sequence
	           running), so the party's story state keeps being saved as it changes
	           (flags, side quests). false or nil: only the state at the moment the
	           checkpoint was reached is saved; progress after it is lost if the party leaves
	           before the next checkpoint.

	  TestFlags  Studio testing only (Config/Game Debug.StartAtCheckpoint): the party flags
	           a party normally has when it reaches this checkpoint, so a later chapter can
	           be tested without playing the earlier ones. Never used in a live game.

	Progress inside a chapter (between two checkpoints) is not saved: the party continues
	from the last checkpoint. Items, rewards and settings are saved all the time.
]]

-- what every party has after Chapter 1 (the phone, the clues, Arthur)
local AFTER_CHAPTER_1 = {
	"Chapter1Complete", "ReadEthanNote", "ReadRangerLog", "Item_ethan_phone", "MetArthur", "Known_arthur",
	"ShowedArthurPhone",
}

local function with(base: { string }, extra: { string }): { string }
	local list = table.clone(base)
	for _, flag in extra do
		table.insert(list, flag)
	end
	return list
end

local IN_CHAPTER_2 = with(AFTER_CHAPTER_1, { "HeardRecording" })
local AFTER_CHAPTER_2 = with(IN_CHAPTER_2, {
	"Chapter2Complete", "GazetteArchiveOpen", "ReadGazetteArchive", "ReadNorthfieldMemo", "ReadDawesMessage",
	"ShowedArthurMemo",
})
local AFTER_CHAPTER_3 = with(AFTER_CHAPTER_2, {
	"Chapter3Complete", "MetDawes", "Known_dawes", "KnowsHayes", "ReadDawesNotebook", "ReadIntakeLog",
	"ShowedArthurIntake",
})

return {
	{
		Id = "chapter1_done",
		Chapter = 1,
		Label = "checkpoint.chapter1_done",
		Live = true,
		TestFlags = AFTER_CHAPTER_1,
	},
	-- Phase 9a: Chapter 2 begins (Friday morning, at home)
	{
		Id = "chapter2_started",
		Chapter = 2,
		Label = "checkpoint.chapter2_started",
		Live = true,
		TestFlags = AFTER_CHAPTER_1,
	},
	-- the recording is restored; the party asks around town
	{
		Id = "chapter2_investigation",
		Chapter = 2,
		Label = "checkpoint.chapter2_investigation",
		Live = true,
		TestFlags = IN_CHAPTER_2,
	},
	-- Chapter 3 begins (Friday night, Arthur dropped the party at the logging road)
	{
		Id = "chapter2_done",
		Chapter = 3,
		Label = "checkpoint.chapter2_done",
		Live = true,
		TestFlags = AFTER_CHAPTER_2,
	},
	{
		Id = "chapter3_done",
		Chapter = 3,
		Label = "checkpoint.chapter3_done",
		Live = true,
		TestFlags = AFTER_CHAPTER_3,
	},
}
