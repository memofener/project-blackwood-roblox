--[[
	Zones
	Named areas of Blackwood. The server tracks which zone each player is in (ZoneService)
	and publishes it as the player's "Zone" attribute. Clients use it for location titles,
	ambience and fog; quests use ZoneEntered events (Data/Quests).

	Priority: the highest priority zone containing a point wins.
	FogAdd:   extra Atmosphere density applied on the client while inside.
	Interior: true for indoor zones (weather fog is suppressed indoors).
	DisplayName / Subtitle are localization keys (Shared/Localization).
]]

local WorldLayout = require(script.Parent.WorldLayout)

local house = WorldLayout.PlayerHouse
local houseCFrame = WorldLayout.AnchorCFrame(house)
local houseCenter = houseCFrame:PointToWorldSpace(Vector3.new(0, 6, house.Depth / 2))
local houseSize = houseCFrame:VectorToWorldSpace(Vector3.new(house.Width, 14, house.Depth))
houseSize = Vector3.new(math.abs(houseSize.X), math.abs(houseSize.Y), math.abs(houseSize.Z))

local lookout = WorldLayout.RangerLookout.Center
local logging = WorldLayout.LoggingRoad
local site = WorldLayout.NorthfieldSite

return {
	{
		Id = "Blackwood",
		DisplayName = "zone.blackwood.name",
		Subtitle = "zone.blackwood.subtitle",
		Center = Vector3.new(0, 100, -135),
		Size = Vector3.new(860, 700, 1200),
		Priority = 0,
		Ambience = "Default",
	},
	{
		Id = "Downtown",
		DisplayName = "zone.downtown.name",
		Subtitle = "zone.downtown.subtitle",
		Center = Vector3.new(0, 60, 10),
		Size = Vector3.new(600, 220, 180),
		Priority = 1,
		Ambience = "Downtown",
	},
	{
		Id = "MapleStreet",
		DisplayName = "zone.maple_street.name",
		Subtitle = "zone.maple_street.subtitle",
		Center = Vector3.new(-40, 60, 240),
		Size = Vector3.new(190, 220, 320),
		Priority = 2,
		Ambience = "MapleStreet",
	},
	{
		Id = "NorthwayGas",
		DisplayName = "zone.northway_gas.name",
		Subtitle = "zone.northway_gas.subtitle",
		Center = WorldLayout.GasStation.Center + Vector3.new(0, 40, 0),
		Size = Vector3.new(92, 100, 90),
		Priority = 3,
		Ambience = "Downtown",
	},
	{
		Id = "Forest",
		DisplayName = "zone.forest.name",
		Subtitle = "zone.forest.subtitle",
		Center = Vector3.new(0, 100, -405),
		Size = Vector3.new(860, 700, 630),
		Priority = 1,
		Ambience = "Forest",
		FogAdd = 0.06,
	},
	{
		Id = "LoggingRoad",
		DisplayName = "zone.logging_road.name",
		Subtitle = "zone.logging_road.subtitle",
		Center = Vector3.new(logging.X, 100, (logging.StartZ + logging.EndZ) / 2 - 40),
		Size = Vector3.new(44, 700, math.abs(logging.EndZ - logging.StartZ) - 60),
		Priority = 2,
		Ambience = "LoggingRoad",
		FogAdd = 0.05,
	},
	{
		Id = "RangerLookout",
		DisplayName = "zone.ranger_lookout.name",
		Subtitle = "zone.ranger_lookout.subtitle",
		Center = lookout + Vector3.new(0, 100, 0),
		Size = Vector3.new(120, 700, 120),
		Priority = 3,
		Ambience = "RangerLookout",
		FogAdd = 0.08,
	},
	{
		Id = "NorthfieldSite",
		DisplayName = "zone.northfield_site.name",
		Subtitle = "zone.northfield_site.subtitle",
		Center = site.Center + Vector3.new(0, 100, 0),
		Size = Vector3.new(site.Radius * 2 + 10, 700, site.Radius * 2 + 10),
		Priority = 3,
		Ambience = "NorthfieldSite",
		FogAdd = 0.04,
	},
	{
		Id = "Home",
		DisplayName = "zone.home.name",
		Subtitle = "zone.home.subtitle",
		Center = houseCenter,
		Size = houseSize,
		Priority = 4,
		Ambience = "Interior",
		Interior = true,
	},
	{
		Id = "MilliesDiner",
		DisplayName = "zone.millies_diner.name",
		Subtitle = "zone.millies_diner.subtitle",
		Center = Vector3.new(-104, 8, -49),
		Size = Vector3.new(42, 16, 32),
		Priority = 4,
		Ambience = "Interior",
		Interior = true,
	},
	{
		Id = "CornerMart",
		DisplayName = "zone.corner_mart.name",
		Subtitle = "zone.corner_mart.subtitle",
		Center = Vector3.new(-131, 8, 48),
		Size = Vector3.new(40, 16, 30),
		Priority = 4,
		Ambience = "Interior",
		Interior = true,
	},
}
