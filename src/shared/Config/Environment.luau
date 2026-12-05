--[[
	Time of day, lighting presets and weather.

	The server owns the clock and weather (EnvironmentService) and publishes them as
	Workspace attributes. Each client (EnvironmentController) samples the presets below and
	applies Lighting locally, so per-player effects (zone fog, scares) can layer on top.

	Presets are keyframes sorted by Hour; values are interpolated (wrapping at midnight).
	Night is deliberately navigable: OutdoorAmbient never drops to black.
]]

return {
	-- The story opens at 20:51 (Ethan's unsent message on his phone is from 20:47, the
	-- meeting was at 9 PM). The clock stands still in the lobby and is reset to this hour
	-- when the game starts (LobbyService).
	StartClockTime = 20.85,
	DayLengthMinutes = 120, -- real minutes for a full 24h cycle (night lasts ~45 min from the start)
	FreezeTime = false, -- story beats can freeze the clock (EnvironmentService.SetClock)
	ClockSyncInterval = 15, -- seconds between authoritative clock broadcasts

	Night = {
		StartHour = 18.7,
		EndHour = 6.4,
	},

	Presets = {
		{
			Hour = 0,
			Brightness = 0.9,
			Ambient = Color3.fromRGB(14, 16, 22),
			OutdoorAmbient = Color3.fromRGB(44, 50, 66),
			Exposure = 0.05,
			Density = 0.44,
			Haze = 2.4,
			AtmosphereColor = Color3.fromRGB(66, 74, 90),
			Decay = Color3.fromRGB(26, 30, 40),
			Tint = Color3.fromRGB(222, 230, 255),
			Saturation = -0.3,
			Contrast = 0.1,
		},
		{
			Hour = 5.2,
			Brightness = 0.8,
			Ambient = Color3.fromRGB(16, 18, 24),
			OutdoorAmbient = Color3.fromRGB(48, 54, 70),
			Exposure = 0.05,
			Density = 0.5,
			Haze = 2.6,
			AtmosphereColor = Color3.fromRGB(80, 86, 100),
			Decay = Color3.fromRGB(34, 38, 48),
			Tint = Color3.fromRGB(225, 232, 255),
			Saturation = -0.28,
			Contrast = 0.08,
		},
		{
			Hour = 7,
			Brightness = 1.6,
			Ambient = Color3.fromRGB(40, 38, 40),
			OutdoorAmbient = Color3.fromRGB(110, 104, 104),
			Exposure = 0,
			Density = 0.52,
			Haze = 2.4,
			AtmosphereColor = Color3.fromRGB(176, 164, 156),
			Decay = Color3.fromRGB(120, 96, 88),
			Tint = Color3.fromRGB(255, 240, 228),
			Saturation = -0.15,
			Contrast = 0.05,
		},
		{
			Hour = 11,
			Brightness = 2.2,
			Ambient = Color3.fromRGB(56, 56, 60),
			OutdoorAmbient = Color3.fromRGB(128, 128, 134),
			Exposure = 0,
			Density = 0.34,
			Haze = 1.7,
			AtmosphereColor = Color3.fromRGB(186, 190, 196),
			Decay = Color3.fromRGB(110, 116, 128),
			Tint = Color3.fromRGB(248, 250, 255),
			Saturation = -0.12,
			Contrast = 0.04,
		},
		{
			Hour = 16.5,
			Brightness = 1.9,
			Ambient = Color3.fromRGB(52, 50, 52),
			OutdoorAmbient = Color3.fromRGB(122, 118, 118),
			Exposure = 0,
			Density = 0.36,
			Haze = 1.8,
			AtmosphereColor = Color3.fromRGB(182, 176, 170),
			Decay = Color3.fromRGB(118, 108, 104),
			Tint = Color3.fromRGB(255, 246, 236),
			Saturation = -0.12,
			Contrast = 0.05,
		},
		{
			Hour = 18.6,
			Brightness = 1.2,
			Ambient = Color3.fromRGB(38, 32, 34),
			OutdoorAmbient = Color3.fromRGB(96, 80, 84),
			Exposure = 0,
			Density = 0.42,
			Haze = 2.2,
			AtmosphereColor = Color3.fromRGB(150, 116, 104),
			Decay = Color3.fromRGB(96, 64, 62),
			Tint = Color3.fromRGB(255, 232, 220),
			Saturation = -0.18,
			Contrast = 0.07,
		},
		{
			Hour = 20.2,
			Brightness = 0.95,
			Ambient = Color3.fromRGB(18, 18, 24),
			OutdoorAmbient = Color3.fromRGB(50, 54, 70),
			Exposure = 0.05,
			Density = 0.43,
			Haze = 2.3,
			AtmosphereColor = Color3.fromRGB(72, 78, 94),
			Decay = Color3.fromRGB(30, 32, 44),
			Tint = Color3.fromRGB(226, 232, 255),
			Saturation = -0.28,
			Contrast = 0.09,
		},
	},

	-- Weather states change fog on top of the time-of-day preset. Rain/storms are Phase 2+.
	Weather = {
		Initial = "Mist",
		MinDuration = 180,
		MaxDuration = 420,
		BlendSeconds = 25,
		States = {
			Clear = { Weight = 3, DensityAdd = 0, HazeAdd = 0 },
			Mist = { Weight = 4, DensityAdd = 0.07, HazeAdd = 0.5 },
			Fog = { Weight = 2, DensityAdd = 0.16, HazeAdd = 1.1 },
		},
	},

	-- Client-side light effects.
	Flicker = {
		ActiveDistance = 260, -- lights further from the camera are left alone
		MinOnTime = 0.6,
		MaxOnTime = 6,
		MinOffTime = 0.04,
		MaxOffTime = 0.35,
	},
	BlinkPeriod = 0.9,
	LightingUpdateRate = 10, -- Hz
}
