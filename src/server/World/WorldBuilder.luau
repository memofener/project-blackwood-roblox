--[[
	WorldBuilder
	Generates the Blackwood blockout (terrain + parts) from the layout modules.

	Build order matters:
	  1. Terrain first (base, forest floor, logging road, mounds, edge hills) so that tree
	     placement can read the analytic ground height recorded by TerrainBuilder. The east
	     land (Route 9, industrial district, Blackwood Research; Phase 8a) comes after the
	     forest: it flattens forest hills out of the district and removes forest trees there.
	     So do Pine Street (school, hospital) and the forest locations (Cedar Lake, the hidden
	     camp; Phase 8b): the forest keeps mounds out of the locations without changing its
	     random numbers, and the locations remove the trees that stand in them. The ridge
	     vent compound (Phase 9a) cuts itself into the north hills last and removes the
	     trees standing on the ground it took away.
	  2. Parts are built into an UNPARENTED folder and parented to Workspace once, at the
	     end: one replication burst instead of thousands, and CollectionService tag signals
	     (interactables, lights) fire only when the finished world appears.

	Each area gets its own seeded Random stream, so changing one area never reshuffles
	the trees and props of another. Same seeds -> identical world on every server.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Constants = require(Shared.Constants)
local WorldLayout = require(Shared.Data.WorldLayout)

local Builder = script.Parent.Builder
local Primitives = require(Builder.Primitives)
local TerrainBuilder = require(Builder.TerrainBuilder)
local Layout = script.Parent.Layout
local Streets = require(Layout.Streets)
local Downtown = require(Layout.Downtown)
local Residential = require(Layout.Residential)
local Forest = require(Layout.Forest)
local NorthfieldSite = require(Layout.NorthfieldSite)
local Industrial = require(Layout.Industrial)
local ResearchSite = require(Layout.ResearchSite)
local PineStreet = require(Layout.PineStreet)
local ForestLocations = require(Layout.ForestLocations)
local Workshop = require(Layout.Workshop)
local RidgeSite = require(Layout.RidgeSite)

local WorldBuilder = {}

local SEED = 1887 -- the year Blackwood was founded

function WorldBuilder.Build(): Folder
	local started = os.clock()
	local bounds = WorldLayout.Bounds

	TerrainBuilder.Reset()
	TerrainBuilder.Base(bounds.MinX - 60, bounds.MaxX + 60, bounds.MinZ - 60, bounds.MaxZ + 60, Enum.Material.Grass)
	local east = WorldLayout.EastBounds
	TerrainBuilder.Base(east.MinX - 80, east.MaxX + 80, east.MinZ - 80, east.MaxZ + 80, Enum.Material.Grass)
	Forest.Terrain(Random.new(SEED + 1))
	NorthfieldSite.Terrain()
	Industrial.Terrain(Random.new(SEED + 7)) -- after Forest: flattens its hills out of the district
	ResearchSite.Terrain()
	PineStreet.Terrain() -- Phase 8b: after Forest, like the east land
	ForestLocations.Terrain()
	RidgeSite.Terrain() -- Phase 9a: cuts the vent compound and its trail into the ridge
	local terrainTime = os.clock() - started

	local world = Instance.new("Folder")
	world.Name = Constants.Names.World
	world:SetAttribute(Constants.Attributes.Baked, false)

	local before = Primitives.GetCreatedCount()
	Streets.Build(world, Random.new(SEED + 2))
	Downtown.Build(world, Random.new(SEED + 3))
	Residential.Build(world, Random.new(SEED + 4))
	local _, treeCount = Forest.Build(world, Random.new(SEED + 5))
	NorthfieldSite.Build(world, Random.new(SEED + 6))
	local _, eastTrees = Industrial.Build(world, Random.new(SEED + 8)) -- after Forest: clears its trees
	ResearchSite.Build(world, Random.new(SEED + 9))
	PineStreet.Build(world, Random.new(SEED + 10)) -- after Forest: clears its outskirt trees
	ForestLocations.Build(world, Random.new(SEED + 11)) -- after Forest: clears trees at the locations
	Workshop.Build(world, Random.new(SEED + 12)) -- Phase 9a: Arthur's shop on Main Street
	RidgeSite.Build(world, Random.new(SEED + 13)) -- Phase 9a, after Forest: clears trees on the cuts
	treeCount += eastTrees
	local partCount = Primitives.GetCreatedCount() - before

	-- grass blades would otherwise poke through house floors, roads and sidewalks
	local footprints = TerrainBuilder.ClearGrassUnder(world, Enum.Material.LeafyGrass)
	TerrainBuilder.SetDecoration(true)
	world.Parent = workspace

	print(("[WorldBuilder] terrain %.2fs, %d parts, %d trees, %d footprints without grass, total %.2fs"):format(
		terrainTime, partCount, treeCount, footprints, os.clock() - started))
	return world
end

return WorldBuilder
