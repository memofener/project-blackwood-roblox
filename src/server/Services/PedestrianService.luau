--[[
	PedestrianService
	Townspeople on Blackwood's sidewalks (Phase 8b; Config/Pedestrians, Data/Walkways).

	Each pedestrian is a server-owned R15 figure (RigBuilder, random colours, sometimes a
	cap; at night a flashlight). It walks along the walkway graph (Shared/Modules/WalkGraph)
	to a spot at least MinTripLength away, stands there for a few seconds and walks on.
	They cross the streets only on the crosswalks; the traffic stops for them
	(TrafficService treats Pedestrian-tagged models as obstacles).

	How many are out follows the clock (Config Density): busy in the day, almost nobody at
	night. They appear and disappear only SpawnMinDistance from every player, so nobody sees
	them pop in or out; one that should go waits until nobody is near.

	Talking: every pedestrian has a "Sprechen" prompt (Interactions/Chat). The person stops,
	turns to the player and says a random line: attributes BarkKey (localization key) and
	BarkAt (server time); the clients show a speech bubble (PedestrianController).

	Pedestrians only exist while the game is being played (session phase Playing).
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Constants = require(Shared.Constants)
local PedestrianConfig = require(Shared.Config.Pedestrians)
local Walkways = require(Shared.Data.Walkways)
local TrafficMath = require(Shared.Modules.TrafficMath)
local Trove = require(Shared.Modules.Trove)
local WalkGraph = require(Shared.Modules.WalkGraph)

local RigBuilder = require(script.Parent.Parent.Modules.RigBuilder)
local EnvironmentService = require(script.Parent.EnvironmentService)
local PlayerService = require(script.Parent.PlayerService)
local SessionService = require(script.Parent.SessionService)
local WorldService = require(script.Parent.WorldService)

local Attr = Constants.Attributes
local Tags = Constants.Tags
local GRAPH = Walkways.Graph
local SPOTS = Walkways.Spots

local PedestrianService = {}

type Walker = {
	Id: number,
	Model: Model,
	Humanoid: Humanoid,
	Root: BasePart,
	Align: AlignOrientation,
	Flashlight: SpotLight?,
	Cleanup: any,
	State: string, -- "Walk" | "Idle" | "Chat"
	Until: number, -- os.clock(): end of Idle / Chat
	Path: { number }?,
	PathIndex: number,
	LastIssue: number,
	CheckAt: number,
	CheckPosition: Vector3,
	CooldownUntil: number,
	LastBark: string?,
}

local walkers: { Walker } = {}
local byModel: { [Model]: Walker } = {}
local folder: Folder? = nil
local spawning = false
local nextId = 0
local random = Random.new()

local function flatDistance(a: Vector3, b: Vector3): number
	return Vector2.new(a.X - b.X, a.Z - b.Z).Magnitude
end

local function playing(): boolean
	return PedestrianConfig.Enabled and SessionService.GetPhase() == Constants.Phases.Playing
end

local function playerPositions(): { Vector3 }
	local positions = {}
	for _, player in Players:GetPlayers() do
		local _, _, root = PlayerService.GetAliveCharacter(player)
		if root then
			table.insert(positions, root.Position)
		end
	end
	return positions
end

local function nearestPlayerDistance(positions: { Vector3 }, point: Vector3): number
	local best = math.huge
	for _, position in positions do
		best = math.min(best, flatDistance(position, point))
	end
	return best
end

local function pick<T>(list: { T }): T
	return list[random:NextInteger(1, #list)]
end

local function between(range): number
	return range.Min + random:NextNumber() * (range.Max - range.Min)
end

--[[ Spawning and removing ------------------------------------------------------------- ]]

local function despawn(walker: Walker)
	local index = table.find(walkers, walker)
	if index then
		table.remove(walkers, index)
	end
	byModel[walker.Model] = nil
	walker.Cleanup:Clean()
	walker.Model:Destroy()
end

local function despawnAll()
	for index = #walkers, 1, -1 do
		despawn(walkers[index])
	end
end

local function spawnNode(players: { Vector3 }): number?
	local best, bestDistance = nil, -1
	for _ = 1, 12 do
		local index = pick(SPOTS)
		local position = GRAPH.Nodes[index]
		local distance = nearestPlayerDistance(players, position)
		local free = distance >= PedestrianConfig.SpawnMinDistance
		if free then
			for _, other in walkers do
				if flatDistance(other.Root.Position, position) < PedestrianConfig.SpawnSpacing then
					free = false
					break
				end
			end
		end
		if free and distance > bestDistance then
			best, bestDistance = index, distance
		end
	end
	return best
end

local function spawnWalker(players: { Vector3 })
	local node = spawnNode(players)
	if node == nil then
		return
	end
	local body = {
		Head = pick(PedestrianConfig.Skin),
		Torso = pick(PedestrianConfig.Tops),
		Legs = pick(PedestrianConfig.Bottoms),
		HeightScale = 0.92 + random:NextNumber() * 0.14,
		WidthScale = 0.94 + random:NextNumber() * 0.12,
	}
	body.Arms = if random:NextNumber() < 0.5 then body.Torso else body.Head

	local model, animated = RigBuilder.Build("pedestrian", body) -- yields
	if not playing() or folder == nil then
		model:Destroy()
		return
	end
	local humanoid = model:FindFirstChildOfClass("Humanoid") :: Humanoid
	local root = (model.PrimaryPart or model:FindFirstChild("HumanoidRootPart")) :: BasePart
	nextId += 1
	model.Name = "Pedestrian" .. nextId
	model.PrimaryPart = root

	humanoid.WalkSpeed = between(PedestrianConfig.WalkSpeed)
	humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	humanoid.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff
	humanoid.BreakJointsOnDeath = false
	humanoid:SetStateEnabled(Enum.HumanoidStateType.Dead, false)
	humanoid:SetStateEnabled(Enum.HumanoidStateType.FallingDown, false)
	humanoid:SetStateEnabled(Enum.HumanoidStateType.Ragdoll, false)

	-- turns the person towards whoever talks to them (enabled only then)
	local attachment = Instance.new("Attachment")
	attachment.Name = "FaceAttachment"
	attachment.Parent = root
	local align = Instance.new("AlignOrientation")
	align.Mode = Enum.OrientationAlignmentMode.OneAttachment
	align.Attachment0 = attachment
	align.Responsiveness = 12
	align.MaxTorque = 1e6
	align.Enabled = false
	align.Parent = root

	local props = {}
	if random:NextNumber() < PedestrianConfig.CapChance then
		table.insert(props, "Cap")
	end
	if EnvironmentService.IsNight() then
		table.insert(props, "Flashlight")
	end
	local flashlight = RigBuilder.AddProps(model, props).Flashlight
	if flashlight then
		flashlight.Enabled = true
	end

	model:SetAttribute(Attr.InteractionType, "Chat")
	model:SetAttribute(Attr.ActionText, "prompt.talk")
	model:SetAttribute(Attr.ObjectText, "npc.passerby")
	model:AddTag(Tags.Pedestrian)
	model:AddTag(Tags.Interactable)
	model.ModelStreamingMode = Enum.ModelStreamingMode.Atomic

	local position = GRAPH.Nodes[node]
	local yaw = random:NextNumber() * math.pi * 2
	model:PivotTo(CFrame.new(position + Vector3.new(0, humanoid.HipHeight + root.Size.Y / 2, 0))
		* CFrame.Angles(0, yaw, 0))
	model.Parent = folder
	local ok, err = pcall(function()
		root:SetNetworkOwner(nil) -- server physics: everyone sees the same person
	end)
	if not ok then
		warn("[PedestrianService] SetNetworkOwner failed:", err)
	end

	local cleanup = Trove.new()
	if animated then
		RigBuilder.StartAnimations(humanoid, cleanup, 10)
	end
	local now = os.clock()
	local walker: Walker = {
		Id = nextId,
		Model = model,
		Humanoid = humanoid,
		Root = root,
		Align = align,
		Flashlight = flashlight,
		Cleanup = cleanup,
		State = "Idle",
		Until = now + random:NextNumber() * 2,
		Path = nil,
		PathIndex = 1,
		LastIssue = 0,
		CheckAt = now,
		CheckPosition = root.Position,
		CooldownUntil = 0,
		LastBark = nil,
	}
	table.insert(walkers, walker)
	byModel[model] = walker
end

local function target(): number
	return math.min(PedestrianConfig.MaxPedestrians,
		TrafficMath.CountForHour(PedestrianConfig.Density, EnvironmentService.GetClockTime()))
end

local function balance()
	if not playing() then
		if #walkers > 0 then
			despawnAll()
		end
		return
	end
	local players = playerPositions()
	if #players == 0 or spawning or #walkers >= target() then
		return -- too many go one by one when they finish a walk (update)
	end
	spawning = true
	local ok, err = pcall(spawnWalker, players)
	spawning = false
	if not ok then
		warn("[PedestrianService] spawning failed: " .. tostring(err))
	end
end

--[[ Walking --------------------------------------------------------------------------- ]]

local function stopFacing(walker: Walker)
	walker.Align.Enabled = false
	walker.Humanoid.AutoRotate = true
end

local function startWalk(walker: Walker, path: { number }, now: number)
	walker.Path = path
	walker.PathIndex = 1
	walker.State = "Walk"
	walker.LastIssue = 0
	walker.CheckAt = now + PedestrianConfig.StuckSeconds
	walker.CheckPosition = walker.Root.Position
	stopFacing(walker)
end

local function idle(walker: Walker, seconds: number, now: number)
	walker.State = "Idle"
	walker.Until = now + seconds
	walker.Path = nil
	walker.Humanoid:MoveTo(walker.Root.Position)
end

local function chooseDestination(walker: Walker, now: number)
	local from = WalkGraph.Nearest(GRAPH, walker.Root.Position)
	if from == nil then
		return
	end
	for _ = 1, 8 do
		local to = pick(SPOTS)
		if to ~= from then
			local path = WalkGraph.Path(GRAPH, from, to)
			if path and WalkGraph.Length(GRAPH, path) >= PedestrianConfig.MinTripLength then
				startWalk(walker, path, now)
				return
			end
		end
	end
	idle(walker, 2, now) -- try again in a moment
end

local function walkStep(walker: Walker, players: { Vector3 }, now: number)
	local path = walker.Path :: { number }
	local point = GRAPH.Nodes[path[walker.PathIndex]]
	local position = walker.Root.Position
	if flatDistance(position, point) <= PedestrianConfig.ArriveDistance then
		walker.PathIndex += 1
		if walker.PathIndex > #path then
			idle(walker, between(PedestrianConfig.IdleTime), now)
			return
		end
		point = GRAPH.Nodes[path[walker.PathIndex]]
		walker.LastIssue = 0
	end
	if now - walker.LastIssue >= PedestrianConfig.MoveReissue then
		walker.Humanoid:MoveTo(point)
		walker.LastIssue = now
	end

	if now >= walker.CheckAt then
		if flatDistance(position, walker.CheckPosition) < PedestrianConfig.StuckDistance then
			if nearestPlayerDistance(players, position) > PedestrianConfig.StuckTeleportDistance then
				-- nobody sees it: put it on the point it could not reach
				local height = walker.Humanoid.HipHeight + walker.Root.Size.Y / 2
				walker.Model:PivotTo(CFrame.new(point + Vector3.new(0, height, 0)) * walker.Root.CFrame.Rotation)
			else
				idle(walker, 1.5, now) -- something (someone) is in the way: wait, then go elsewhere
				return
			end
		end
		walker.CheckAt = now + PedestrianConfig.StuckSeconds
		walker.CheckPosition = walker.Root.Position
	end
end

local function update()
	local now = os.clock()
	local players = playerPositions()
	local night = EnvironmentService.IsNight()
	local tooMany = #walkers - target()
	for index = #walkers, 1, -1 do
		local walker = walkers[index]
		if walker.Model.Parent == nil or walker.Humanoid.Health <= 0 then
			despawn(walker)
			continue
		end
		if walker.Flashlight then
			walker.Flashlight.Enabled = night
		end
		if walker.State == "Walk" and walker.Path then
			walkStep(walker, players, now)
		elseif now >= walker.Until then
			if walker.State == "Chat" then
				stopFacing(walker)
				if walker.Path and walker.PathIndex <= #walker.Path then
					walker.State = "Walk"
					walker.LastIssue = 0
					walker.CheckAt = now + PedestrianConfig.StuckSeconds
					walker.CheckPosition = walker.Root.Position
				else
					idle(walker, 1, now)
				end
			elseif tooMany > 0
				and nearestPlayerDistance(players, walker.Root.Position) >= PedestrianConfig.SpawnMinDistance then
				despawn(walker) -- the clock asks for fewer and nobody is near
				tooMany -= 1
			else
				chooseDestination(walker, now)
			end
		end
	end
end

--[[ API ------------------------------------------------------------------------------- ]]

-- A player talks to a pedestrian (Interactions/Chat): it stops, turns round and answers.
function PedestrianService.Chat(model: Instance, player: Player)
	local walker = byModel[model :: Model]
	if not walker or player:GetAttribute(Attr.InGame) ~= true then
		return
	end
	local _, _, root = PlayerService.GetAliveCharacter(player)
	if not root then
		return
	end
	local now = os.clock()
	if now < walker.CooldownUntil then
		return
	end
	walker.CooldownUntil = now + PedestrianConfig.ChatCooldown

	if walker.State ~= "Chat" then
		walker.Humanoid:MoveTo(walker.Root.Position)
	end
	walker.State = "Chat"
	walker.Until = now + PedestrianConfig.ChatPause
	local from = walker.Root.Position
	local look = Vector3.new(root.Position.X, from.Y, root.Position.Z)
	if (look - from).Magnitude > 0.1 then
		walker.Humanoid.AutoRotate = false
		walker.Align.CFrame = CFrame.lookAt(from, look).Rotation
		walker.Align.Enabled = true
	end

	local barks = PedestrianConfig.Barks
	local key = pick(barks)
	if key == walker.LastBark and #barks > 1 then
		key = barks[(table.find(barks, key) :: number) % #barks + 1]
	end
	walker.LastBark = key
	walker.Model:SetAttribute(Attr.BarkKey, key)
	walker.Model:SetAttribute(Attr.BarkAt, workspace:GetServerTimeNow())
end

function PedestrianService.GetCount(): number
	return #walkers
end

function PedestrianService.ClearAll()
	despawnAll()
end

function PedestrianService.Init()
	local existing = workspace:FindFirstChild(Constants.Names.Pedestrians)
	if existing then
		existing:Destroy()
	end
	local newFolder = Instance.new("Folder")
	newFolder.Name = Constants.Names.Pedestrians
	newFolder.Parent = workspace
	folder = newFolder
end

function PedestrianService.Start()
	WorldService.WaitUntilReady()
	print(("[PedestrianService] walkways: %d points, %d places to stop"):format(#GRAPH.Nodes, #SPOTS))
	local nextBalance = 0
	while true do
		task.wait(PedestrianConfig.TickInterval)
		local ok, err = pcall(update)
		if not ok then
			warn("[PedestrianService] update failed: " .. tostring(err))
		end
		if os.clock() >= nextBalance then
			nextBalance = os.clock() + PedestrianConfig.SpawnInterval
			-- spawning yields (RigBuilder): its own thread, so walking goes on meanwhile
			task.spawn(balance)
		end
	end
end

return PedestrianService
