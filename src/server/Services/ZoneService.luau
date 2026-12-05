--[[
	ZoneService
	Tracks which named zone (Data/Zones) each player is standing in. Runs a cheap
	fixed-rate scan (players x zones box tests) instead of Touched events, which are
	unreliable for large volumes and cost physics time.

	Publishes Player attribute "Zone" (clients: location titles, ambience, fog; party HUD)
	and fires PlayerZoneChanged(player, newZoneId, oldZoneId) for story logic.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Constants = require(Shared.Constants)
local Signal = require(Shared.Modules.Signal)
local ZoneQuery = require(Shared.Modules.ZoneQuery)
local Zones = require(Shared.Data.Zones)

local SCAN_INTERVAL = 0.4

local ZoneService = {}

ZoneService.PlayerZoneChanged = Signal.new()

local currentZones: { [Player]: string? } = {}

local function scan()
	for _, player in Players:GetPlayers() do
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if root then
			local zone = ZoneQuery.Find(Zones, root.Position)
			local zoneId = zone and zone.Id or nil
			local previous = currentZones[player]
			if zoneId ~= previous then
				currentZones[player] = zoneId
				player:SetAttribute(Constants.Attributes.Zone, zoneId)
				ZoneService.PlayerZoneChanged:Fire(player, zoneId, previous)
			end
		end
	end
end

function ZoneService.GetPlayerZone(player: Player): string?
	return currentZones[player]
end

function ZoneService.GetPlayersInZone(zoneId: string): { Player }
	local result = {}
	for player, id in currentZones do
		if id == zoneId then
			table.insert(result, player)
		end
	end
	return result
end

function ZoneService.Init()
	Players.PlayerRemoving:Connect(function(player)
		currentZones[player] = nil
	end)
end

function ZoneService.Start()
	task.spawn(function()
		while true do
			scan()
			task.wait(SCAN_INTERVAL)
		end
	end)
end

return ZoneService
