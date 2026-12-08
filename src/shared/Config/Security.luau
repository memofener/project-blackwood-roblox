--[[
	Security cameras at Blackwood Research (Phase 8a). SecurityCameraService (server)
	decides what a camera sees; SecurityCameraController (client) turns the camera heads
	and colours their lamps. Both compute the sweep from the same server time
	(SecurityCameraMath), so every player sees the camera point where the server looks.

	A camera works like a guard's eyes without legs: it uses Shared/Modules/Perception
	(night, floodlights, flashlights, crouching, weather) with the Vision values below.
	Awareness rises while it sees someone; at SuspiciousAt its lamp turns amber and it
	beeps, at 1 it raises the alarm: the guards of Group within AlertRadius go and check
	the spot where it saw you (they still have to see you themselves to give chase).
	Cameras only work while their guard group is active (EnemyService).
]]

return {
	Group = "research",
	CheckInterval = 0.2, -- seconds between two looks of every camera
	SuspiciousAt = 0.4,
	AlarmHold = 8, -- seconds the alarm lamp stays red after the last sighting
	AlertRadius = 140, -- guards this close to the spotted player react
	RealertInterval = 2.5, -- while it keeps seeing someone in alarm, guards are updated this often

	Vision = {
		Range = 48,
		NightMultiplier = 0.6, -- infrared helps: less loss at night than a guard
		FlashlightMultiplier = 1.6,
		CrouchMultiplier = 0.85, -- crouching fools a camera less than a guard
		ConeDegrees = 50,
		CloseRange = 0, -- a camera notices nothing behind it
		GainPerSecond = 1.3,
		MinGainPerSecond = 0.3,
		DecayPerSecond = 0.25,
	},

	-- Lamp colours on the camera head per state.
	Colors = {
		Off = Color3.fromRGB(30, 30, 30),
		Scan = Color3.fromRGB(70, 200, 90),
		Suspicious = Color3.fromRGB(240, 170, 40),
		Alarm = Color3.fromRGB(230, 40, 34),
	},
}
