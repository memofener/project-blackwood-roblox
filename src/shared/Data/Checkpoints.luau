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

	Progress inside a chapter (before its checkpoint) is not saved: the chapter restarts
	from its beginning. Items, rewards and settings are saved all the time.
]]

return {
	{
		Id = "chapter1_done",
		Chapter = 1,
		Label = "checkpoint.chapter1_done",
		Live = true,
	},
}
