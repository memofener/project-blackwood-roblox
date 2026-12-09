--[[
	Walkways (Phase 8b)
	Where Blackwood's pedestrians walk (PedestrianService): one line along the middle of each
	sidewalk, joined at the corners and by the crosswalks (Main Street west of the Maple
	Street junction, across Maple Street at the corner, across Pine Street at Main Street
	and at the school). Built from WorldLayout, so the lines follow the streets.

	  Walkways.Graph   WalkGraph (nodes at sidewalk height, at most Spacing apart)
	  Walkways.Spots   the nodes on the sidewalks (not on a crosswalk): where pedestrians
	                   appear and where they stop for a while
	  Walkways.Spacing
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local WalkGraph = require(Shared.Modules.WalkGraph)
local WorldLayout = require(Shared.Data.WorldLayout)

local Y = 0.8 -- sidewalk top (Layout/Streets SIDEWALK_TOP)
local SPACING = 24

local main = WorldLayout.MainStreet
local maple = WorldLayout.MapleStreet
local pine = WorldLayout.PineStreet

local function p(x: number, z: number): Vector3
	return Vector3.new(x, Y, z)
end

-- the middle of each sidewalk
local mainLine = main.RoadHalfWidth + main.SidewalkWidth / 2 -- z = +-25
local mainEnd = main.MaxX - 10
local mainStart = main.MinX + 10
local mapleWest = maple.X - maple.RoadHalfWidth - maple.SidewalkWidth / 2
local mapleEast = maple.X + maple.RoadHalfWidth + maple.SidewalkWidth / 2
local mapleEnd = maple.EndZ - 8
local mapleCross = main.RoadHalfWidth + main.SidewalkWidth + 4 -- Layout/Streets crosswalk
local mainCrossX = maple.X - maple.RoadHalfWidth - 8 -- Layout/Streets crosswalk over Main Street
local pineWest = pine.X - pine.RoadHalfWidth - pine.SidewalkWidth / 2
local pineEast = pine.X + pine.RoadHalfWidth + pine.SidewalkWidth / 2
local pineEnd = pine.EndZ - 24 -- before the sidewalk ring of the turning circle
local pineSchoolCross = 220 -- Layout/PineStreet crosswalk at the school

local graph = WalkGraph.new()
local sidewalks = {
	-- Main Street, north side
	{ p(mainStart, -mainLine), p(mainCrossX, -mainLine), p(mainEnd, -mainLine) },
	-- Main Street, south side west of Maple Street, round the corner into Maple Street
	{ p(mainStart, mainLine), p(mainCrossX, mainLine), p(mapleWest, mainLine) },
	-- Maple Street, both sides
	{ p(mapleWest, mainLine), p(mapleWest, mapleCross), p(mapleWest, mapleEnd) },
	{ p(mapleEast, mainLine), p(mapleEast, mapleCross), p(mapleEast, mapleEnd) },
	-- Main Street, south side east of Maple Street (broken by Pine Street)
	{ p(mapleEast, mainLine), p(pineWest, mainLine) },
	{ p(pineEast, mainLine), p(mainEnd, mainLine) },
	-- Pine Street, both sides
	{ p(pineWest, mainLine), p(pineWest, pineSchoolCross), p(pineWest, pineEnd) },
	{ p(pineEast, mainLine), p(pineEast, pineSchoolCross), p(pineEast, pineEnd) },
}
local crosswalks = {
	{ p(mainCrossX, -mainLine), p(mainCrossX, mainLine) }, -- over Main Street
	{ p(mapleWest, mapleCross), p(mapleEast, mapleCross) }, -- over Maple Street at the corner
	{ p(pineWest, mainLine), p(pineEast, mainLine) }, -- over Pine Street at Main Street
	{ p(pineWest, pineSchoolCross), p(pineEast, pineSchoolCross) }, -- over Pine Street at the school
}
for _, line in sidewalks do
	WalkGraph.AddPolyline(graph, line, SPACING)
end
-- the nodes inside a crosswalk lie on the road: walked over, never a place to stand
local onRoad: { [number]: boolean } = {}
for _, line in crosswalks do
	local indices = WalkGraph.AddPolyline(graph, line, SPACING)
	for index = 2, #indices - 1 do
		onRoad[indices[index]] = true
	end
end
local spots = {}
for index = 1, #graph.Nodes do
	if not onRoad[index] then
		table.insert(spots, index)
	end
end

return {
	Graph = graph,
	Spots = spots, -- node indices on the sidewalks: where pedestrians appear and stop
	Spacing = SPACING,
}
