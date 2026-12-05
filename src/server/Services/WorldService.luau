--[[
	WorldService
	Builds (or adopts) the Blackwood world and publishes Workspace.WorldReady.

	Workflow:
	- By default the world is generated at server start by World/WorldBuilder from the
	  layout modules. This keeps the blockout in source control and reviewable as code.
	- Designers can "bake" it in Studio edit mode (see docs/SETUP.md): the generated
	  Workspace.World folder is saved into the place with attribute Baked = true, after which
	  this service adopts it instead of regenerating, so it can be hand-polished in Studio.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Constants = require(Shared.Constants)
local Signal = require(Shared.Modules.Signal)
local WorldLayout = require(Shared.Data.WorldLayout)

local WorldBuilder = require(script.Parent.Parent.World.WorldBuilder)

local Attr = Constants.Attributes

local WorldService = {}

WorldService.ReadySignal = Signal.new()

local ready = false

function WorldService.IsReady(): boolean
	return ready
end

function WorldService.WaitUntilReady()
	if not ready then
		WorldService.ReadySignal:Wait()
	end
end

-- Party spawn slot (1-based, wraps around). Faces deeper into the house.
function WorldService.GetSpawnCFrame(slot: number): CFrame
	local house = WorldLayout.PlayerHouse
	local points = house.SpawnPoints
	local localPosition = points[((slot - 1) % #points) + 1]
	local houseCFrame = WorldLayout.AnchorCFrame(house)
	return houseCFrame * CFrame.new(localPosition) * CFrame.Angles(0, math.pi, 0)
end

function WorldService.Init()
	workspace:SetAttribute(Attr.WorldReady, false)
end

function WorldService.Start()
	local existing = workspace:FindFirstChild(Constants.Names.World)
	if existing and existing:GetAttribute(Attr.Baked) == true then
		print("[WorldService] using baked world from the place file")
	else
		if existing then
			existing:Destroy()
		end
		local startTime = os.clock()
		local ok, err = pcall(WorldBuilder.Build)
		if ok then
			print(("[WorldService] world generated in %.2fs"):format(os.clock() - startTime))
		else
			-- Still mark ready so players are not stuck on the loading screen; the error is
			-- loud in the output and the bug list should get an entry.
			warn("[WorldService] world generation FAILED:", err)
		end
	end

	ready = true
	workspace:SetAttribute(Attr.WorldReady, true)
	WorldService.ReadySignal:Fire()
end

return WorldService
