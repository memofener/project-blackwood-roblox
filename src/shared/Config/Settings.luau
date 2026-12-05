--[[
	Player-adjustable settings. SettingsController (client) owns the live values; the
	pause menu builds its controls from these definitions. Persistence through
	DataService is Phase 7 (settings currently reset when the player rejoins).
]]

return {
	Definitions = {
		{ Key = "CameraSensitivity", Label = "Camera sensitivity", Category = "Controls",
			Type = "Slider", Min = 0.2, Max = 2.5, Step = 0.05, Default = 1 },
		{ Key = "DefaultPerspective", Label = "Camera perspective", Category = "Camera",
			Type = "Choice", Options = { "Third", "First" }, Default = "Third",
			OptionLabels = { Third = "Third person", First = "First person" } },
		{ Key = "FieldOfView", Label = "Field of view", Category = "Camera",
			Type = "Slider", Min = 60, Max = 90, Step = 1, Default = 72 },
		{ Key = "CameraShake", Label = "Camera shake", Category = "Camera",
			Type = "Toggle", Default = true },
		{ Key = "ViewBobbing", Label = "View bobbing", Category = "Camera",
			Type = "Toggle", Default = true },
		{ Key = "ShowBodyInFirstPerson", Label = "Show body in first person", Category = "Camera",
			Type = "Toggle", Default = true },
		{ Key = "MasterVolume", Label = "Master volume", Category = "Audio",
			Type = "Slider", Min = 0, Max = 1, Step = 0.05, Default = 1 },
		{ Key = "MusicVolume", Label = "Music volume", Category = "Audio",
			Type = "Slider", Min = 0, Max = 1, Step = 0.05, Default = 0.6 },
		{ Key = "SFXVolume", Label = "Effects volume", Category = "Audio",
			Type = "Slider", Min = 0, Max = 1, Step = 0.05, Default = 0.8 },
		{ Key = "AmbienceVolume", Label = "Ambience volume", Category = "Audio",
			Type = "Slider", Min = 0, Max = 1, Step = 0.05, Default = 0.7 },
		{ Key = "PostProcessing", Label = "Post-processing", Category = "Graphics",
			Type = "Toggle", Default = true },
		{ Key = "FlashlightShadows", Label = "Flashlight shadows", Category = "Graphics",
			Type = "Toggle", Default = true },
	},
}
