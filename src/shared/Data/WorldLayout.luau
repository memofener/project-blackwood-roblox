--[[
	WorldLayout
	Anchor coordinates for the Blackwood map, shared by the world builder (server) and
	zone definitions (both sides). Change a location here and both stay consistent.

	Axes: +X = east, -Z = north. Ground level is Y = 0. Units are studs.
]]

local WorldLayout = {}

WorldLayout.Bounds = {
	MinX = -420,
	MaxX = 420,
	MinZ = -720,
	MaxZ = 450,
}

WorldLayout.MainStreet = {
	Z = 0,
	MinX = -300,
	MaxX = 300,
	RoadHalfWidth = 18,
	SidewalkWidth = 14,
}

WorldLayout.MapleStreet = {
	X = -40,
	StartZ = 18, -- joins Main Street's road edge
	EndZ = 400,
	RoadHalfWidth = 12,
	SidewalkWidth = 10,
	LotSetback = 22, -- lawn depth between sidewalk and house front
	LotSpacing = 60,
	FirstLotZ = 80,
	LotsPerSide = 5,
}

WorldLayout.LoggingRoad = {
	X = 230,
	StartZ = -32,
	EndZ = -585,
	Width = 14,
}

-- The party's home base: the player's house on Maple Street (east side, third lot).
WorldLayout.PlayerHouse = {
	Position = Vector3.new(4, 0, 200), -- centre of the front wall at ground level
	Facing = Vector3.new(-1, 0, 0), -- front door faces the street (west)
	Width = 38,
	Depth = 30,
	-- Party spawn points inside the living room, in house-local space
	-- (X = right when facing the street, Y = up, +Z = deeper into the house).
	-- (Kept clear of the living-room furniture in World/Layout/Residential.)
	SpawnPoints = {
		Vector3.new(-14, 4.5, 6),
		Vector3.new(-6.5, 4.5, 6.5),
		Vector3.new(-4.5, 4.5, 10.5),
		Vector3.new(-1, 4.5, 7),
	},
}

WorldLayout.RangerLookout = {
	Center = Vector3.new(230, 0, -622),
	ClearingRadius = 48,
}

-- Commercial lots: MinX/MaxX along Main Street, Side = "North" | "South".
WorldLayout.Lots = {
	PoliceStation = { Side = "North", MinX = -244, MaxX = -184, Depth = 42 },
	Hardware = { Side = "North", MinX = -172, MaxX = -138, Depth = 30 },
	Diner = { Side = "North", MinX = -126, MaxX = -82, Depth = 34 },
	Gazette = { Side = "North", MinX = -70, MaxX = -38, Depth = 30 },
	Pharmacy = { Side = "North", MinX = -26, MaxX = 10, Depth = 30 },
	ForLease = { Side = "North", MinX = 22, MaxX = 52, Depth = 28 },
	Tavern = { Side = "North", MinX = 64, MaxX = 104, Depth = 32 },
	CornerMart = { Side = "South", MinX = -152, MaxX = -110, Depth = 32 },
	Laundromat = { Side = "South", MinX = -100, MaxX = -68, Depth = 28 },
	Bank = { Side = "South", MinX = -8, MaxX = 34, Depth = 32 },
	VideoStore = { Side = "South", MinX = 46, MaxX = 82, Depth = 28 },
}

WorldLayout.GasStation = {
	Center = Vector3.new(152, 0, 78),
}

-- Returns the CFrame of a house-style anchor (origin = front wall centre, LookVector = facing).
function WorldLayout.AnchorCFrame(anchor): CFrame
	return CFrame.lookAt(anchor.Position, anchor.Position + anchor.Facing)
end

-- Front-facade origin for a Main Street lot. LookVector points at the street.
function WorldLayout.LotCFrame(lot): CFrame
	local street = WorldLayout.MainStreet
	local frontZ = street.RoadHalfWidth + street.SidewalkWidth
	local centerX = (lot.MinX + lot.MaxX) / 2
	if lot.Side == "North" then
		local position = Vector3.new(centerX, 0, -frontZ)
		return CFrame.lookAt(position, position + Vector3.new(0, 0, 1))
	end
	local position = Vector3.new(centerX, 0, frontZ)
	return CFrame.lookAt(position, position + Vector3.new(0, 0, -1))
end

return WorldLayout
