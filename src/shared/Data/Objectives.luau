--[[
	Objectives (milestone 1)
	Shared party objective shown in every player's HUD. SessionService owns the current
	objective; documents (Data/Documents OnRead) and zones (AdvanceOn) move it forward.

	This is deliberately small: the full multi-step, party-aware QuestService arrives in
	Phase 6 and will drive SessionService.SetObjective instead of these rules.
]]

return {
	explore = {
		Title = "Get your bearings",
		Detail = "Look around the house. Ethan said he'd leave you something.",
	},
	meet_lookout = {
		Title = "Meet Ethan at the old lookout",
		Detail = "Take the logging road north from the east end of Main Street.",
		AdvanceOn = { ZoneEntered = "RangerLookout", Next = "lookout_empty" },
	},
	lookout_empty = {
		Title = "Ethan isn't here",
		Detail = "Search the ranger station for any sign of him.",
	},
}
