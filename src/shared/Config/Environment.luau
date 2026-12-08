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

	-- Weather states change fog on top of the time-of-day preset (EnvironmentController),
	-- rain and lightning (WeatherController) and what guards notice (EnemyService):
	--   Weight            chance to be picked next (relative)
	--   DensityAdd/HazeAdd extra Atmosphere fog
	--   Dim               0..1, darkens the sky light (heavy clouds)
	--   Rain              0..1, rain intensity (particles and the rain loop)
	--   Wind              studs/s² sideways push on the rain streaks
	--   Sight / Hearing   multipliers on guard sight range and on noise radii
	--   Lightning         true: strikes happen (Weather.Lightning)
	--   MinDuration/MaxDuration optional per-state override of how long it lasts
	-- Changes blend over BlendSeconds on the clients and for the guards alike.
	Weather = {
		Initial = "Mist",
		MinDuration = 180,
		MaxDuration = 420,
		BlendSeconds = 25,
		States = {
			Clear = { Weight = 3, DensityAdd = 0, HazeAdd = 0, Dim = 0, Rain = 0, Wind = 0, Sight = 1, Hearing = 1 },
			Mist = { Weight = 4, DensityAdd = 0.07, HazeAdd = 0.5, Dim = 0, Rain = 0, Wind = 0, Sight = 1, Hearing = 1 },
			Fog = { Weight = 2, DensityAdd = 0.16, HazeAdd = 1.1, Dim = 0.05, Rain = 0, Wind = 0, Sight = 0.8,
				Hearing = 1 },
			Rain = { Weight = 2, DensityAdd = 0.06, HazeAdd = 0.6, Dim = 0.15, Rain = 0.55, Wind = 4, Sight = 0.85,
				Hearing = 0.8 },
			Storm = { Weight = 1, DensityAdd = 0.1, HazeAdd = 0.9, Dim = 0.3, Rain = 1, Wind = 14, Sight = 0.7,
				Hearing = 0.65, Lightning = true, MinDuration = 120, MaxDuration = 260 },
		},

		-- Lightning during "Lightning" states. The server picks a strike point around a
		-- random player in the game and publishes it (Workspace LightningPosition /
		-- LightningAt); every client flashes and plays thunder after the sound delay.
		-- Strikes never hurt anyone.
		Lightning = {
			MinInterval = 7, -- seconds between strikes
			MaxInterval = 24,
			MinDistance = 60, -- studs from the chosen player
			MaxDistance = 650,
			FlashDuration = 0.45, -- seconds
			FlashBrightness = 0.55, -- ColorCorrection brightness at the peak, outdoors
			IndoorFlash = 0.3, -- share of the flash that reaches indoors
		},
		Thunder = {
			SpeedOfSound = 340, -- studs per second; slower than real sound so the delay is felt
			MaxDelay = 6, -- seconds
			NearDistance = 220, -- closer strikes play ThunderNear, further ones ThunderFar
			FullVolumeDistance = 120,
			SilentDistance = 1400,
		},
		Rain = {
			-- PLACEHOLDER: the engine's default particle texture, squashed into streaks.
			-- A real rain-streak texture is an open asset slot (docs/ASSETS.md).
			Texture = "rbxasset://textures/particles/sparkles_main.dds",
			MaxRate = 650, -- particles per second at Rain = 1
			AreaSize = 90, -- studs, square emitter centred above the camera
			Height = 32, -- emitter height above the camera
			FallSpeed = 95,
			Lead = 0.45, -- seconds of camera movement the emitter is placed ahead (vehicles)
			RoofCheckInterval = 0.25, -- seconds between "is there a roof above me" rays
			RoofCheckHeight = 60,
			IndoorVolume = 0.3, -- rain loop volume share under a roof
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
