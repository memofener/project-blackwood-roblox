--[[
	Pedestrians (Phase 8b)
	Townspeople walking Blackwood's sidewalks (PedestrianService, Data/Walkways). They walk
	from one spot to another, stand there for a while (a shop window, a bench) and walk on;
	players can talk to them (Interactions/Chat): the person stops, turns round and says a
	line (a speech bubble, PedestrianController).
]]

local function rgb(r, g, b)
	return Color3.fromRGB(r, g, b)
end

return {
	Enabled = true,
	TickInterval = 0.25,
	SpawnInterval = 3,

	-- How many are out, by hour (TrafficMath.CountForHour). Blackwood empties after dark.
	Density = {
		{ FromHour = 7, ToHour = 10, Count = 5 },
		{ FromHour = 10, ToHour = 17, Count = 7 },
		{ FromHour = 17, ToHour = 20, Count = 5 },
		{ FromHour = 20, ToHour = 22.5, Count = 3 },
		{ FromHour = 22.5, ToHour = 7, Count = 1 },
	},
	MaxPedestrians = 8,

	-- They appear and disappear only this far from every player.
	SpawnMinDistance = 110,
	SpawnSpacing = 30, -- distance to other pedestrians when appearing

	WalkSpeed = { Min = 6, Max = 8.5 },
	IdleTime = { Min = 3, Max = 9 }, -- standing at a spot
	MinTripLength = 60, -- a new destination is at least this far away (walking distance)
	ArriveDistance = 2,
	MoveReissue = 2.5, -- seconds between Humanoid:MoveTo calls (MoveTo gives up after 8 s)
	StuckSeconds = 5, -- moved less than StuckDistance in that time: stuck
	StuckDistance = 1.5,
	StuckTeleportDistance = 60, -- a stuck pedestrian is moved on only if no player is this close

	-- Talking (Interactions/Chat)
	ChatDistance = 9,
	ChatPause = 5, -- seconds the person stands facing the player
	ChatCooldown = 3, -- seconds before the same person answers again
	BarkSeconds = 5, -- how long the speech bubble stays (client)
	Barks = {
		"bark.passerby_1",
		"bark.passerby_2",
		"bark.passerby_3",
		"bark.passerby_4",
		"bark.passerby_5",
		"bark.passerby_6",
		"bark.passerby_7",
		"bark.passerby_8",
		"bark.passerby_9",
		"bark.passerby_10",
	},

	-- Body colours (RigBuilder.Build): picked at random per person
	Skin = { rgb(236, 196, 164), rgb(214, 170, 136), rgb(176, 126, 92), rgb(120, 82, 58), rgb(90, 60, 44) },
	Tops = {
		rgb(70, 82, 96), rgb(110, 46, 40), rgb(60, 74, 56), rgb(140, 128, 104), rgb(44, 44, 50),
		rgb(96, 72, 110), rgb(150, 110, 60), rgb(180, 176, 166),
	},
	Bottoms = { rgb(48, 54, 66), rgb(58, 52, 44), rgb(36, 36, 40), rgb(84, 80, 72), rgb(60, 66, 80) },
	CapChance = 0.25,
}
