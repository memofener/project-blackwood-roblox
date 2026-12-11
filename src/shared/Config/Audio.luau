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
		-- Phase 9a: Chapters 2 and 3
		RestoredSignal = { SoundId = "", Volume = 0.8, Group = "SFX" }, -- the recording on Arthur's speakers
		TinCans = { SoundId = "", Volume = 0.8, Group = "SFX" }, -- Dawes' trip line rattles
		GateMotor = { SoundId = "", Volume = 0.7, Group = "SFX" }, -- the ridge gate and lift door
		-- dialogue / cutscenes
		DialogueBlip = { SoundId = "", Volume = 0.35, Group = "UI" },
		ChapterCard = { SoundId = "", Volume = 0.6, Group = "UI" },
		-- combat (Phase 5); played at a world position
		Swing = { SoundId = "", Volume = 0.6, Group = "SFX" },
		HeavySwing = { SoundId = "", Volume = 0.7, Group = "SFX" },
		PunchHit = { SoundId = "", Volume = 0.8, Group = "SFX" },
		HeavyHit = { SoundId = "", Volume = 0.9, Group = "SFX" },
		BlockImpact = { SoundId = "", Volume = 0.8, Group = "SFX" },
		BlockBreak = { SoundId = "", Volume = 0.9, Group = "SFX" },
		Dodge = { SoundId = "", Volume = 0.5, Group = "SFX" },
		BatonHit = { SoundId = "", Volume = 0.9, Group = "SFX" },
		GuardSuspicious = { SoundId = "", Volume = 0.8, Group = "SFX" },
		GuardAlert = { SoundId = "", Volume = 0.9, Group = "SFX" },
		GuardKnockout = { SoundId = "", Volume = 0.8, Group = "SFX" },
		PlayerDowned = { SoundId = "", Volume = 0.8, Group = "SFX" },
		Revived = { SoundId = "", Volume = 0.7, Group = "SFX" },
		-- inventory (Phase 6)
		CrowbarHit = { SoundId = "", Volume = 0.9, Group = "SFX" },
		PryOpen = { SoundId = "", Volume = 0.8, Group = "SFX" },
		ItemEquip = { SoundId = "", Volume = 0.5, Group = "SFX" },
		UseMedical = { SoundId = "", Volume = 0.6, Group = "SFX" },
		-- weather (Phase 8a): thunder plays without a position, loudness by distance
		ThunderNear = { SoundId = "", Volume = 0.9, Group = "Ambience" },
		ThunderFar = { SoundId = "", Volume = 0.7, Group = "Ambience" },
		-- vehicles (Phase 8a)
		VehicleHorn = { SoundId = "", Volume = 0.9, Group = "SFX" },
		VehicleDoor = { SoundId = "", Volume = 0.6, Group = "SFX" },
		-- Blackwood Research security cameras (Phase 8a)
		CameraSpotted = { SoundId = "", Volume = 0.7, Group = "SFX" },
		CameraAlarm = { SoundId = "", Volume = 0.9, Group = "SFX" },
	},

	-- Looping sounds that controllers start and steer themselves (AudioController.CreateLoop).
	Loops = {
		Rain = { SoundId = "", Volume = 0.6, Group = "Ambience" }, -- WeatherController
		Engine = { SoundId = "", Volume = 0.55, Group = "SFX" }, -- VehicleController, per vehicle
	},

	-- Looping ambience per zone id (Data/Zones). Crossfaded by AudioController.
	Ambience = {
		Default = { SoundId = "", Volume = 0.5 },
		Downtown = { SoundId = "", Volume = 0.5 },
		MapleStreet = { SoundId = "", Volume = 0.45 },
		Forest = { SoundId = "", Volume = 0.6 },
		LoggingRoad = { SoundId = "", Volume = 0.6 },
		RangerLookout = { SoundId = "", Volume = 0.55 },
		NorthfieldSite = { SoundId = "", Volume = 0.55 },
		Industrial = { SoundId = "", Volume = 0.5 },
		ResearchSite = { SoundId = "", Volume = 0.5 },
		Lake = { SoundId = "", Volume = 0.5 }, -- Cedar Lake (Phase 8b)
		RidgeSite = { SoundId = "", Volume = 0.55 }, -- the vent compound's hum (Phase 9a)
		Interior = { SoundId = "", Volume = 0.35 },
	},

	AmbienceFadeTime = 3,
}
