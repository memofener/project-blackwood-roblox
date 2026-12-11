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
local east = WorldLayout.EastBounds
local research = WorldLayout.ResearchSite.Fence
local hiddenCamp = WorldLayout.HiddenCamp
local ridge = WorldLayout.RidgeSite
local workshopLot = WorldLayout.Workshop.Lot
local gazetteLot = WorldLayout.Lots.Gazette
local lotFront = WorldLayout.MainStreet.RoadHalfWidth + WorldLayout.MainStreet.SidewalkWidth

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
	-- Phase 8a: the east land along Route 9
	{
		Id = "Route9",
		DisplayName = "zone.route9.name",
		Subtitle = "zone.route9.subtitle",
		Center = Vector3.new((east.MinX + east.MaxX) / 2, 100, (east.MinZ + east.MaxZ) / 2),
		Size = Vector3.new(east.MaxX - east.MinX, 700, east.MaxZ - east.MinZ),
		Priority = 1,
		Ambience = "Forest",
		FogAdd = 0.03,
	},
	{
		Id = "Industrial",
		DisplayName = "zone.industrial.name",
		Subtitle = "zone.industrial.subtitle",
		Center = Vector3.new(475, 100, -5),
		Size = Vector3.new(290, 700, 260), -- sawmill to rail yard (X 330..620, Z -135..125)
		Priority = 2,
		Ambience = "Industrial",
	},
	{
		Id = "ResearchSite",
		DisplayName = "zone.research_site.name",
		Subtitle = "zone.research_site.subtitle",
		-- the fenced campus, the patrol path round it and the gate checkpoint
		Center = Vector3.new((research.MinX + research.MaxX) / 2, 100, (research.MinZ - 16 + research.MaxZ + 30) / 2),
		Size = Vector3.new(research.MaxX - research.MinX + 32, 700, research.MaxZ + 30 - (research.MinZ - 16)),
		Priority = 3,
		Ambience = "ResearchSite",
	},
	-- Phase 8b: Pine Street (school, hospital) and the forest locations
	{
		Id = "PineStreet",
		DisplayName = "zone.pine_street.name",
		Subtitle = "zone.pine_street.subtitle",
		Center = Vector3.new(207, 100, 235), -- south of Downtown (X 70..345, Z 100..370)
		Size = Vector3.new(275, 700, 270),
		Priority = 1,
		Ambience = "Downtown",
	},
	{
		Id = "School",
		DisplayName = "zone.school.name",
		Subtitle = "zone.school.subtitle",
		Center = Vector3.new(144, 100, 230), -- buildings, parking lot and field (X 76..212, Z 112..348)
		Size = Vector3.new(136, 700, 236),
		Priority = 2,
		Ambience = "Downtown",
	},
	{
		Id = "Hospital",
		DisplayName = "zone.hospital.name",
		Subtitle = "zone.hospital.subtitle",
		Center = Vector3.new(294, 100, 212), -- X 248..340, Z 116..308
		Size = Vector3.new(92, 700, 192),
		Priority = 2,
		Ambience = "Downtown",
	},
	{
		Id = "CedarLake",
		DisplayName = "zone.cedar_lake.name",
		Subtitle = "zone.cedar_lake.subtitle",
		Center = Vector3.new(-235, 100, -308), -- trailhead, lake and campsite (X -320..-150, Z -440..-176)
		Size = Vector3.new(170, 700, 264),
		Priority = 2,
		Ambience = "Lake",
		FogAdd = 0.05,
	},
	{
		Id = "HiddenCamp",
		DisplayName = "zone.hidden_camp.name",
		Subtitle = "zone.hidden_camp.subtitle",
		Center = hiddenCamp.Center + Vector3.new(0, 100, 0),
		Size = Vector3.new(hiddenCamp.Radius * 2 + 16, 700, hiddenCamp.Radius * 2 + 16),
		Priority = 3,
		Ambience = "Forest",
		FogAdd = 0.06,
	},
	-- Phase 9a: the vent compound on the ridge (the trail from the lookout starts outside it)
	{
		Id = "RidgeSite",
		DisplayName = "zone.ridge_site.name",
		Subtitle = "zone.ridge_site.subtitle",
		Center = Vector3.new(344, 100, ridge.Center.Z - 1),
		Size = Vector3.new(96, 700, 80),
		Priority = 3,
		Ambience = "RidgeSite",
		FogAdd = 0.06,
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
	-- Phase 9a: Arthur's shop and workshop (inside only), the Gazette (inside only)
	{
		Id = "Workshop",
		DisplayName = "zone.workshop.name",
		Subtitle = "zone.workshop.subtitle",
		Center = Vector3.new((workshopLot.MinX + workshopLot.MaxX) / 2, 7, lotFront + workshopLot.Depth / 2),
		Size = Vector3.new(workshopLot.MaxX - workshopLot.MinX - 2, 14, workshopLot.Depth - 2),
		Priority = 4,
		Ambience = "Interior",
		Interior = true,
	},
	{
		Id = "Gazette",
		DisplayName = "zone.gazette.name",
		Subtitle = "zone.gazette.subtitle",
		Center = Vector3.new((gazetteLot.MinX + gazetteLot.MaxX) / 2, 8, -(lotFront + gazetteLot.Depth / 2)),
		Size = Vector3.new(gazetteLot.MaxX - gazetteLot.MinX - 2, 16, gazetteLot.Depth - 2),
		Priority = 4,
		Ambience = "Interior",
		Interior = true,
	},
}
