--[[
	Audio asset configuration.

	IMPORTANT: every SoundId below is intentionally empty. No audio asset has been verified
	for availability and permissions yet, and the game must not ship with unverified IDs.
	The audio systems are implemented and simply stay silent while an ID is empty.
	See docs/ASSETS.md for what each slot should contain and where to source it.
]]

return {
	-- One-shot sounds (UI and gameplay feedback).
	Sounds = {
		UIClick = { SoundId = "", Volume = 0.5, Group = "UI" },
		UIOpen = { SoundId = "", Volume = 0.5, Group = "UI" },
		Notification = { SoundId = "", Volume = 0.45, Group = "UI" },
		ObjectiveUpdated = { SoundId = "", Volume = 0.6, Group = "UI" },
		FlashlightClick = { SoundId = "", Volume = 0.7, Group = "SFX" },
		PaperPickup = { SoundId = "", Volume = 0.6, Group = "SFX" },
		BatteryPickup = { SoundId = "", Volume = 0.6, Group = "SFX" },
		DoorOpen = { SoundId = "", Volume = 0.7, Group = "SFX" },
		DoorClose = { SoundId = "", Volume = 0.7, Group = "SFX" },
		DoorLocked = { SoundId = "", Volume = 0.7, Group = "SFX" },
		LightSwitch = { SoundId = "", Volume = 0.6, Group = "SFX" },
		HeavyBreathing = { SoundId = "", Volume = 0.5, Group = "SFX" },
		Heartbeat = { SoundId = "", Volume = 0.6, Group = "SFX" },
		ItemPickup = { SoundId = "", Volume = 0.6, Group = "SFX" },
		-- Chapter 1 signal event
		SignalHum = { SoundId = "", Volume = 0.8, Group = "SFX" },
		RadioStatic = { SoundId = "", Volume = 0.7, Group = "SFX" },
		PadlockBreak = { SoundId = "", Volume = 0.8, Group = "SFX" },
		-- dialogue / cutscenes
		DialogueBlip = { SoundId = "", Volume = 0.35, Group = "UI" },
		ChapterCard = { SoundId = "", Volume = 0.6, Group = "UI" },
	},

	-- Looping ambience per zone id (Data/Zones). Crossfaded by AudioController.
	Ambience = {
		Default = { SoundId = "", Volume = 0.5 },
		Downtown = { SoundId = "", Volume = 0.5 },
		MapleStreet = { SoundId = "", Volume = 0.45 },
		Forest = { SoundId = "", Volume = 0.6 },
		LoggingRoad = { SoundId = "", Volume = 0.6 },
		RangerLookout = { SoundId = "", Volume = 0.55 },
		Interior = { SoundId = "", Volume = 0.35 },
	},

	AmbienceFadeTime = 3,
}
