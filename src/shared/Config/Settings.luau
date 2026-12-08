--[[
	Player-adjustable settings. SettingsController (client) owns the live values; the
	pause menu builds its controls from these definitions. Persistence through
	DataService is Phase 7 (settings currently reset when the player rejoins).

	Label and OptionLabels are localization keys (Shared/Localization); a value that is
	not a key is shown as written (e.g. the language names "Deutsch" / "English").
]]

return {
	-- Order of the categories in the settings page.
	Categories = { "General", "Controls", "Camera", "Audio", "Graphics" },

	Definitions = {
		{ Key = "Language", Label = "settings.language", Category = "General",
			Type = "Choice", Options = { "de", "en", "Auto" }, Default = "de",
			OptionLabels = { de = "Deutsch", en = "English", Auto = "settings.language.auto" } },
		{ Key = "TutorialHints", Label = "settings.tutorial_hints", Category = "General",
			Type = "Toggle", Default = true },
		{ Key = "CameraSensitivity", Label = "settings.camera_sensitivity", Category = "Controls",
			Type = "Slider", Min = 0.2, Max = 2.5, Step = 0.05, Default = 1 },
		{ Key = "DefaultPerspective", Label = "settings.perspective", Category = "Camera",
			Type = "Choice", Options = { "Third", "First" }, Default = "Third",
			OptionLabels = { Third = "settings.perspective.third", First = "settings.perspective.first" } },
		{ Key = "FieldOfView", Label = "settings.fov", Category = "Camera",
			Type = "Slider", Min = 60, Max = 90, Step = 1, Default = 72 },
		{ Key = "CameraShake", Label = "settings.camera_shake", Category = "Camera",
			Type = "Toggle", Default = true },
		{ Key = "ViewBobbing", Label = "settings.view_bobbing", Category = "Camera",
			Type = "Toggle", Default = true },
		{ Key = "ShowBodyInFirstPerson", Label = "settings.show_body", Category = "Camera",
			Type = "Toggle", Default = true },
		{ Key = "MasterVolume", Label = "settings.master_volume", Category = "Audio",
			Type = "Slider", Min = 0, Max = 1, Step = 0.05, Default = 1 },
		{ Key = "MusicVolume", Label = "settings.music_volume", Category = "Audio",
			Type = "Slider", Min = 0, Max = 1, Step = 0.05, Default = 0.6 },
		{ Key = "SFXVolume", Label = "settings.sfx_volume", Category = "Audio",
			Type = "Slider", Min = 0, Max = 1, Step = 0.05, Default = 0.8 },
		{ Key = "AmbienceVolume", Label = "settings.ambience_volume", Category = "Audio",
			Type = "Slider", Min = 0, Max = 1, Step = 0.05, Default = 0.7 },
		{ Key = "PostProcessing", Label = "settings.post_processing", Category = "Graphics",
			Type = "Toggle", Default = true },
		{ Key = "FlashlightShadows", Label = "settings.flashlight_shadows", Category = "Graphics",
			Type = "Toggle", Default = true },
		-- Phase 8a: rain particles (weaker devices can switch them off) and the bright
		-- lightning flash (photosensitivity: thunder still plays without it)
		{ Key = "RainEffects", Label = "settings.rain_effects", Category = "Graphics",
			Type = "Toggle", Default = true },
		{ Key = "LightningFlashes", Label = "settings.lightning_flashes", Category = "Graphics",
			Type = "Toggle", Default = true },
	},
}
