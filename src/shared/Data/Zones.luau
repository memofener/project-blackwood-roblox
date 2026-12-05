--[[
	Zones
	Named areas of Blackwood. The server tracks which zone each player is in (ZoneService)
	and publishes it as the player's "Zone" attribute. Clients use it for location titles,
	ambience and fog; the story uses ZoneEntered events (Data/Objectives).

	Priority: the highest priority zone containing a point wins.
	FogAdd:   extra Atmosphere density applied on the client while inside.
	Interior: true for indoor zones (weather fog is suppressed indoors).
]]

local WorldLayout = require(script.Parent.WorldLayout)

local house = WorldLayout.PlayerHouse
local houseCFrame = WorldLayout.AnchorCFrame(house)
local houseCenter = houseCFrame:PointToWorldSpace(Vector3.new(0, 6, house.Depth / 2))
local houseSize = houseCFrame:VectorToWorldSpace(Vector3.new(house.Width, 14, house.Depth))
houseSize = Vector3.new(math.abs(houseSize.X), math.abs(houseSize.Y), math.abs(houseSize.Z))

local lookout = WorldLayout.RangerLookout.Center
local logging = WorldLayout.LoggingRoad

return {
	{
		Id = "Blackwood",
		DisplayName = "BLACKWOOD",
		Subtitle = "Population 4,212",
		Center = Vector3.new(0, 100, -135),
		Size = Vector3.new(860, 700, 1200),
		Priority = 0,
		Ambience = "Default",
	},
	{
		Id = "Downtown",
		DisplayName = "MAIN STREET",
		Subtitle = "Downtown Blackwood",
		Center = Vector3.new(0, 60, 10),
		Size = Vector3.new(600, 220, 180),
		Priority = 1,
		Ambience = "Downtown",
	},
	{
		Id = "MapleStreet",
		DisplayName = "MAPLE STREET",
		Subtitle = "Residential district",
		Center = Vector3.new(-40, 60, 240),
		Size = Vector3.new(190, 220, 320),
		Priority = 2,
		Ambience = "MapleStreet",
	},
	{
		Id = "NorthwayGas",
		DisplayName = "NORTHWAY GAS",
		Subtitle = "Open 6 AM - 11 PM",
		Center = WorldLayout.GasStation.Center + Vector3.new(0, 40, 0),
		Size = Vector3.new(92, 100, 90),
		Priority = 3,
		Ambience = "Downtown",
	},
	{
		Id = "Forest",
		DisplayName = "BLACKWOOD FOREST",
		Subtitle = "Northfield County",
		Center = Vector3.new(0, 100, -405),
		Size = Vector3.new(860, 700, 630),
		Priority = 1,
		Ambience = "Forest",
		FogAdd = 0.06,
	},
	{
		Id = "LoggingRoad",
		DisplayName = "OLD LOGGING ROAD",
		Subtitle = "No vehicles beyond this point",
		Center = Vector3.new(logging.X, 100, (logging.StartZ + logging.EndZ) / 2 - 40),
		Size = Vector3.new(44, 700, math.abs(logging.EndZ - logging.StartZ) - 60),
		Priority = 2,
		Ambience = "LoggingRoad",
		FogAdd = 0.05,
	},
	{
		Id = "RangerLookout",
		DisplayName = "RANGER STATION 4",
		Subtitle = "Blackwood State Forest",
		Center = lookout + Vector3.new(0, 100, 0),
		Size = Vector3.new(120, 700, 120),
		Priority = 3,
		Ambience = "RangerLookout",
		FogAdd = 0.08,
	},
	{
		Id = "Home",
		DisplayName = "HOME",
		Subtitle = "Maple Street",
		Center = houseCenter,
		Size = houseSize,
		Priority = 4,
		Ambience = "Interior",
		Interior = true,
	},
	{
		Id = "MilliesDiner",
		DisplayName = "MILLIE'S DINER",
		Subtitle = "Open late",
		Center = Vector3.new(-104, 8, -49),
		Size = Vector3.new(42, 16, 32),
		Priority = 4,
		Ambience = "Interior",
		Interior = true,
	},
	{
		Id = "CornerMart",
		DisplayName = "CORNER MART",
		Subtitle = "Open 24 hours",
		Center = Vector3.new(-131, 8, 48),
		Size = Vector3.new(40, 16, 30),
		Priority = 4,
		Ambience = "Interior",
		Interior = true,
	},
}
