--[[
	EnemyService
	Spawns and runs the enemies (Phase 5: Northfield security at the shaft site).

	Enemies are server-owned R15 rigs (RigBuilder) in Workspace.Enemies. Each thinks on
	its own staggered timer (5 Hz near players, 1 Hz asleep when nobody is within
	WAKE_RADIUS), so their work is spread over frames instead of all at once:

	  1. Perception (Shared/Modules/Perception): sight (cone, range, line of sight, night,
	     flashlights, floodlit areas, crouching) and hearing (footsteps by movement state,
	     combat noise from CombatService). Awareness rises while someone is seen.
	  2. Target choice (Shared/Modules/ThreatSelector) among the players it knows about:
	     distance, visibility, damage dealt, with hysteresis. Downed players are ignored.
	  3. State machine (Shared/Modules/EnemyBrain): Idle, Patrol, Investigate, Alert,
	     Chase, Attack, Search, Return, Dead.
	  4. Acting: walking (straight lines when clear, PathfindingService otherwise, with a
	     per-enemy throttle), facing, attacking (CombatService.HitPlayer).

	Health is shared: every player's hit lowers the same server value, published as the
	model's Health / MaxHealth attributes (all clients show the same bar). At 0 the
	enemy is knocked out (state Dead). A party wipe resets every active group: enemies
	respawn at their posts with full health.

	Groups: "northfield" = WorldLayout.NorthfieldSite.Guards. A group is spawned by
	SetGroupActive (Chapter 1's ending, or Config/Game Debug.EnemiesFromStart in Studio).

	Model attributes for the client: EnemyType, NameKey, Health, MaxHealth, AIState,
	Awareness, CombatAction, CombatActionAt.
]]

local PathfindingService = game:GetService("PathfindingService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Constants = require(Shared.Constants)
local CombatConfig = require(Shared.Config.Combat)
local GameConfig = require(Shared.Config.Game)
local MovementConfig = require(Shared.Config.Movement)
local Enemies = require(Shared.Data.Enemies)
local WorldLayout = require(Shared.Data.WorldLayout)
local CombatMath = require(Shared.Modules.CombatMath)
local EnemyBrain = require(Shared.Modules.EnemyBrain)
local Perception = require(Shared.Modules.Perception)
local ThreatSelector = require(Shared.Modules.ThreatSelector)
local Trove = require(Shared.Modules.Trove)

local NetServer = require(script.Parent.Parent.Net.NetServer)
local RigBuilder = require(script.Parent.Parent.Modules.RigBuilder)
local CombatService = require(script.Parent.CombatService)
local CutsceneService = require(script.Parent.CutsceneService)
local DialogueService = require(script.Parent.DialogueService)
local EnvironmentService = require(script.Parent.EnvironmentService)
local HealthService = require(script.Parent.HealthService)
local MovementService = require(script.Parent.MovementService)
local PlayerService = require(script.Parent.PlayerService)
local SessionService = require(script.Parent.SessionService)
local WorldService = require(script.Parent.WorldService)

local Attr = Constants.Attributes
local S = EnemyBrain.States

local THINK_INTERVAL = 0.2 -- seconds between two thinks of one enemy near players
local SLEEP_INTERVAL = 1 -- ... with nobody near
local WAKE_RADIUS = 220
local LOOP_INTERVAL = 0.05
local PATH_INTERVAL = 0.8 -- at most one path computation per enemy in this time
local PATH_GOAL_MOVED = 6 -- recompute when the goal moved this far
local DIRECT_RANGE = 40 -- walk straight (no pathfinding) up to this distance if the way is clear
local ARRIVE = 3
local MOVE_REISSUE = 3 -- Humanoid:MoveTo gives up after ~8 s
local TARGET_RADIUS = 1.2 -- enemy body radius for player attacks
local SEARCH_SPREAD = 18
local LIGHT_CHECK_INTERVAL = 5

local GROUPS = {
	northfield = WorldLayout.NorthfieldSite.Guards,
	research = WorldLayout.ResearchSite.Guards, -- Blackwood Research perimeter (Phase 8a)
	ridge = WorldLayout.RidgeSite.Guards, -- the vent compound on the ridge (Chapter 3, Phase 9a)
}

local EnemyService = {}

type Enemy = {
	Id: number,
	Group: string,
	Def: any,
	Placement: any,
	Model: Model,
	Humanoid: Humanoid,
	Root: BasePart,
	Align: AlignOrientation,
	Light: SpotLight?,
	Path: Path,
	Cleanup: any,

	State: string,
	StateSince: number,
	Health: number,
	Awareness: number,
	PublishedAwareness: number,

	Target: Player?,
	TargetLastSeen: number,
	LastKnownPosition: Vector3?,
	DamagedBy: Player?,
	Damage: { [Player]: number },
	SuspiciousPoint: Vector3?,
	Point: Vector3?,
	PointReachedAt: number?,

	NextThink: number,
	LastThink: number,
	NextLightCheck: number,
	RouteIndex: number,
	PauseUntil: number,
	NextLook: number,
	LookYaw: number,

	Combat: CombatMath.ActorState,
	AttackToken: any?,
	AttackEndsAt: number,
	StaggerUntil: number,
	KnockedOutAt: number?,

	Waypoints: { { Position: Vector3, Jump: boolean } }?,
	WaypointIndex: number,
	PathGoal: Vector3?,
	PathAt: number,
	PathBusy: boolean,
	MoveTarget: Vector3?,
	MoveIssuedAt: number,
	ProgressPosition: Vector3,
	ProgressAt: number,
	StuckCount: number, -- times in a row navigate() found no progress
}

local folder: Folder
local enemies: { [number]: Enemy } = {}
local activeGroups: { [string]: boolean } = {}
local groupGeneration: { [string]: number } = {}
local nextId = 0

local function trace(enemy: Enemy, message: string)
	if RunService:IsStudio() and GameConfig.Debug.TraceEnemies then
		print(("[Enemy] #%d %s: %s"):format(enemy.Id, enemy.Group, message))
	end
end

local function flat(vector: Vector3): Vector3
	return Vector3.new(vector.X, 0, vector.Z)
end

local function flatDistance(a: Vector3, b: Vector3): number
	return flat(a - b).Magnitude
end

-- (Not `if player then GetAliveCharacter(player) else nil`: an if-expression keeps only
-- the first of several return values.)
local function rootOf(player: Player?): BasePart?
	if not player then
		return nil
	end
	local _, _, root = PlayerService.GetAliveCharacter(player)
	return root
end

local function feetHeight(enemy: Enemy): number
	return enemy.Humanoid.HipHeight + enemy.Root.Size.Y / 2
end

--[[ Line of sight --------------------------------------------------------------------- ]]

local function sightParams(): RaycastParams
	local exclude = { folder }
	local npcs = workspace:FindFirstChild(Constants.Names.NPCs)
	if npcs then
		table.insert(exclude, npcs)
	end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = exclude
	params.RespectCanCollide = true
	return params
end

-- Clear line from `from` to `character` (other players' bodies do not block).
local function canSeeCharacter(from: Vector3, character: Model, to: Vector3): boolean
	local params = sightParams()
	for _, player in Players:GetPlayers() do
		if player.Character and player.Character ~= character then
			params:AddToFilter(player.Character)
		end
	end
	local result = workspace:Raycast(from, to - from, params)
	return result == nil or result.Instance:IsDescendantOf(character)
end

-- Clear straight walk (no wall at knee and chest height) between two points.
local function clearWalk(enemy: Enemy, to: Vector3): boolean
	local params = sightParams()
	for _, player in Players:GetPlayers() do
		if player.Character then
			params:AddToFilter(player.Character)
		end
	end
	local base = enemy.Root.Position - Vector3.new(0, feetHeight(enemy) - 1.2, 0)
	local offset = flat(to - base)
	for _, height in { 0, 2.4 } do
		local from = base + Vector3.new(0, height, 0)
		if workspace:Raycast(from, offset, params) then
			return false
		end
	end
	return true
end

local LIT_AREAS = WorldLayout.LitAreas()

local function inLitArea(position: Vector3): boolean
	for _, area in LIT_AREAS do
		if flatDistance(position, area.Position) <= area.Radius then
			return true
		end
	end
	return false
end

--[[ Movement ------------------------------------------------------------------------- ]]

local function setSpeed(enemy: Enemy, speed: number)
	if enemy.Humanoid.WalkSpeed ~= speed then
		enemy.Humanoid.WalkSpeed = speed
	end
end

local function stop(enemy: Enemy)
	enemy.MoveTarget = nil
	enemy.Waypoints = nil
	enemy.Humanoid:MoveTo(enemy.Root.Position)
end

local function face(enemy: Enemy, position: Vector3)
	local from = enemy.Root.Position
	local target = Vector3.new(position.X, from.Y, position.Z)
	if (target - from).Magnitude < 0.1 then
		return
	end
	enemy.Humanoid.AutoRotate = false
	enemy.Align.CFrame = CFrame.lookAt(from, target).Rotation
	enemy.Align.Enabled = true
end

local function faceYaw(enemy: Enemy, yaw: number)
	enemy.Humanoid.AutoRotate = false
	enemy.Align.CFrame = CFrame.Angles(0, yaw, 0)
	enemy.Align.Enabled = true
end

local function issueMove(enemy: Enemy, point: Vector3, now: number)
	local last = enemy.MoveTarget
	if last and (last - point).Magnitude < 1 and now - enemy.MoveIssuedAt < MOVE_REISSUE then
		return
	end
	enemy.MoveTarget = point
	enemy.MoveIssuedAt = now
	enemy.Align.Enabled = false
	enemy.Humanoid.AutoRotate = true
	enemy.Humanoid:MoveTo(point)
end

local function computePath(enemy: Enemy, goal: Vector3, now: number)
	enemy.PathBusy = true
	enemy.PathAt = now
	enemy.PathGoal = goal
	task.spawn(function()
		local start = enemy.Root.Position
		local ok, err = pcall(function()
			enemy.Path:ComputeAsync(start, goal)
		end)
		enemy.PathBusy = false
		if enemies[enemy.Id] ~= enemy then
			return
		end
		if ok and enemy.Path.Status == Enum.PathStatus.Success then
			local waypoints = {}
			for _, waypoint in enemy.Path:GetWaypoints() do
				table.insert(waypoints, {
					Position = waypoint.Position,
					Jump = waypoint.Action == Enum.PathWaypointAction.Jump,
				})
			end
			enemy.Waypoints = waypoints
			enemy.WaypointIndex = math.min(2, #waypoints)
		else
			enemy.Waypoints = nil
			if not ok then
				trace(enemy, "path failed: " .. tostring(err))
			end
		end
	end)
end

-- Walks towards `goal`. Returns true once there.
local function navigate(enemy: Enemy, goal: Vector3, speed: number, now: number): boolean
	setSpeed(enemy, speed)
	local position = enemy.Root.Position
	local distance = flatDistance(position, goal)
	if distance <= ARRIVE then
		if enemy.MoveTarget then
			stop(enemy)
		end
		return true
	end

	-- stuck detection: no progress for a while -> jump and plan a new path
	if (position - enemy.ProgressPosition).Magnitude > 1.5 then
		enemy.ProgressPosition = position
		enemy.ProgressAt = now
		enemy.StuckCount = 0
	elseif now - enemy.ProgressAt > 2.5 then
		enemy.ProgressAt = now
		enemy.StuckCount += 1
		enemy.Waypoints = nil
		enemy.PathAt = 0
		enemy.Humanoid.Jump = true
	end

	if distance <= DIRECT_RANGE and clearWalk(enemy, goal) then
		enemy.Waypoints = nil
		issueMove(enemy, goal, now)
		return false
	end

	local goalMoved = enemy.PathGoal == nil or (enemy.PathGoal - goal).Magnitude > PATH_GOAL_MOVED
	if (enemy.Waypoints == nil or goalMoved) and not enemy.PathBusy and now - enemy.PathAt > PATH_INTERVAL then
		computePath(enemy, goal, now)
	end

	local waypoints = enemy.Waypoints
	if waypoints and not goalMoved then
		local waypoint = waypoints[enemy.WaypointIndex]
		while waypoint and flatDistance(position, waypoint.Position) < 2.5 and enemy.WaypointIndex < #waypoints do
			enemy.WaypointIndex += 1
			waypoint = waypoints[enemy.WaypointIndex]
		end
		if waypoint then
			if waypoint.Jump then
				enemy.Humanoid.Jump = true
			end
			issueMove(enemy, waypoint.Position, now)
			return false
		end
	end
	-- no path (yet): head straight for it
	issueMove(enemy, goal, now)
	return false
end

--[[ Model ---------------------------------------------------------------------------- ]]

local function setAction(enemy: Enemy, action: string)
	enemy.Model:SetAttribute(Attr.CombatAction, action)
	enemy.Model:SetAttribute(Attr.CombatActionAt, workspace:GetServerTimeNow())
end

local function publishAwareness(enemy: Enemy)
	local rounded = math.floor(enemy.Awareness * 10 + 0.5) / 10
	if rounded ~= enemy.PublishedAwareness then
		enemy.PublishedAwareness = rounded
		enemy.Model:SetAttribute(Attr.Awareness, rounded)
	end
end

local function despawn(enemy: Enemy)
	if enemies[enemy.Id] == enemy then
		enemies[enemy.Id] = nil
	end
	enemy.AttackToken = nil
	enemy.Cleanup:Clean()
	enemy.Model:Destroy()
end

local function spawnEnemy(group: string, placement, generation: number)
	local def = Enemies[placement.Type]
	if not def then
		warn(("[EnemyService] unknown enemy type '%s'"):format(tostring(placement.Type)))
		return
	end
	local model, animated = RigBuilder.Build(placement.Type, def.Body)
	if not activeGroups[group] or groupGeneration[group] ~= generation then
		model:Destroy() -- the group was reset or deactivated while the rig was built
		return
	end
	local humanoid = model:FindFirstChildOfClass("Humanoid") :: Humanoid
	local root = (model.PrimaryPart or model:FindFirstChild("HumanoidRootPart")) :: BasePart
	model.Name = placement.Type
	model.PrimaryPart = root

	humanoid.MaxHealth = def.MaxHealth
	humanoid.Health = def.MaxHealth
	humanoid.WalkSpeed = def.WalkSpeed
	humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	humanoid.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff
	humanoid.BreakJointsOnDeath = false -- a knocked-out guard falls over in one piece
	humanoid:SetStateEnabled(Enum.HumanoidStateType.FallingDown, false)
	humanoid:SetStateEnabled(Enum.HumanoidStateType.Ragdoll, false)

	local props = RigBuilder.AddProps(model, def.Props or {})

	local attachment = Instance.new("Attachment")
	attachment.Name = "FaceAttachment"
	attachment.Parent = root
	local align = Instance.new("AlignOrientation")
	align.Mode = Enum.OrientationAlignmentMode.OneAttachment
	align.Attachment0 = attachment
	align.Responsiveness = 18
	align.MaxTorque = 1e6
	align.Enabled = false
	align.Parent = root

	nextId += 1
	local now = os.clock()
	local facing = placement.Facing or Vector3.new(0, 0, -1)
	local enemy: Enemy = {
		Id = nextId,
		Group = group,
		Def = def,
		Placement = placement,
		Model = model,
		Humanoid = humanoid,
		Root = root,
		Align = align,
		Light = props.Flashlight,
		Path = PathfindingService:CreatePath({
			AgentRadius = 2,
			AgentHeight = 5.5,
			AgentCanJump = true,
			WaypointSpacing = 6,
		}),
		Cleanup = Trove.new(),

		State = S.Idle,
		StateSince = now,
		Health = def.MaxHealth,
		Awareness = 0,
		PublishedAwareness = -1,

		Target = nil,
		TargetLastSeen = -math.huge,
		LastKnownPosition = nil,
		DamagedBy = nil,
		Damage = {},
		SuspiciousPoint = nil,
		Point = nil,
		PointReachedAt = nil,

		NextThink = now + math.random() * THINK_INTERVAL,
		LastThink = now,
		NextLightCheck = 0,
		RouteIndex = 1,
		PauseUntil = 0,
		NextLook = now + def.Behaviour.IdleTurnInterval,
		LookYaw = math.atan2(-facing.X, -facing.Z),

		Combat = CombatMath.NewActorState(),
		AttackToken = nil,
		AttackEndsAt = 0,
		StaggerUntil = 0,
		KnockedOutAt = nil,

		Waypoints = nil,
		WaypointIndex = 1,
		PathGoal = nil,
		PathAt = 0,
		PathBusy = false,
		MoveTarget = nil,
		MoveIssuedAt = 0,
		ProgressPosition = Vector3.zero,
		ProgressAt = now,
		StuckCount = 0,
	}

	model:SetAttribute(Attr.EnemyType, placement.Type)
	model:SetAttribute(Attr.NameKey, def.NameKey)
	model:SetAttribute(Attr.Health, def.MaxHealth)
	model:SetAttribute(Attr.MaxHealth, def.MaxHealth)
	model:SetAttribute(Attr.AIState, S.Idle)
	model:SetAttribute(Attr.Awareness, 0)
	model:SetAttribute(Attr.CombatAction, "")
	model:AddTag(Constants.Tags.Enemy)
	model.ModelStreamingMode = Enum.ModelStreamingMode.Atomic

	local post = placement.Post
	local feet = CFrame.lookAt(post, post + facing)
	model:PivotTo(feet * CFrame.new(0, humanoid.HipHeight + root.Size.Y / 2, 0))
	enemies[enemy.Id] = enemy
	model.Parent = folder

	local ok, err = pcall(function()
		root:SetNetworkOwner(nil) -- server physics: every player sees the same guard
	end)
	if not ok then
		warn("[EnemyService] SetNetworkOwner failed:", err)
	end
	if animated then
		RigBuilder.StartAnimations(humanoid, enemy.Cleanup, 10)
	end
	if placement.Route then
		enemy.State = S.Patrol
		model:SetAttribute(Attr.AIState, S.Patrol)
	end
	trace(enemy, "spawned at " .. tostring(post))
end

local function spawnGroup(group: string)
	local generation = (groupGeneration[group] or 0) + 1
	groupGeneration[group] = generation
	for _, placement in GROUPS[group] do
		task.spawn(spawnEnemy, group, placement, generation)
	end
end

local function despawnGroup(group: string)
	groupGeneration[group] = (groupGeneration[group] or 0) + 1
	for _, enemy in enemies do
		if enemy.Group == group then
			despawn(enemy)
		end
	end
end

--[[ States --------------------------------------------------------------------------- ]]

local function home(enemy: Enemy): Vector3
	return enemy.Placement.Post
end

local function enterState(enemy: Enemy, state: string, now: number)
	local previous = enemy.State
	enemy.State = state
	enemy.StateSince = now
	enemy.Model:SetAttribute(Attr.AIState, state)
	trace(enemy, ("%s -> %s"):format(previous, state))

	if state == S.Investigate then
		enemy.Point = enemy.SuspiciousPoint or enemy.LastKnownPosition or enemy.Root.Position
		enemy.PointReachedAt = nil
		NetServer.FireAllClients("PlaySound", "GuardSuspicious", enemy.Root.Position)
	elseif state == S.Alert then
		stop(enemy)
		if previous ~= S.Search then
			NetServer.FireAllClients("PlaySound", "GuardAlert", enemy.Root.Position)
		end
		-- call nearby guards of the same group: they come to look
		local targetRoot = rootOf(enemy.Target)
		local spot = if targetRoot then targetRoot.Position else enemy.Root.Position
		for _, other in enemies do
			if other ~= enemy and other.Group == enemy.Group and EnemyBrain.IsCalm(other.State)
				and flatDistance(other.Root.Position, enemy.Root.Position) <= enemy.Def.Behaviour.CallRadius then
				other.SuspiciousPoint = spot
				other.Awareness = math.max(other.Awareness, 0.9)
				other.NextThink = math.min(other.NextThink, now)
			end
		end
	elseif state == S.Search then
		enemy.Point = enemy.LastKnownPosition or enemy.Root.Position
		enemy.PointReachedAt = nil
	elseif state == S.Return then
		enemy.Target = nil
		enemy.Point = nil
	elseif state == S.Idle then
		stop(enemy)
	elseif state == S.Dead then
		enemy.AttackToken = nil
		enemy.KnockedOutAt = now
		enemy.Target = nil
		stop(enemy)
		enemy.Align.Enabled = false
		if enemy.Light then
			enemy.Light.Enabled = false
		end
		enemy.Model:SetAttribute(Attr.Awareness, 0)
		local animator = enemy.Humanoid:FindFirstChildOfClass("Animator")
		if animator then
			for _, track in animator:GetPlayingAnimationTracks() do
				track:Stop(0.2)
			end
		end
		enemy.Humanoid.Health = 0 -- falls over (BreakJointsOnDeath is off)
		NetServer.FireAllClients("PlaySound", "GuardKnockout", enemy.Root.Position)
	end
end

local function startAttack(enemy: Enemy, now: number)
	local attack = enemy.Def.Attack
	CombatMath.MarkStart(enemy.Combat, "Attack", now, attack.Windup + attack.Recovery)
	enemy.AttackEndsAt = now + attack.Windup + attack.Recovery
	stop(enemy)
	local targetRoot = rootOf(enemy.Target)
	if targetRoot then
		face(enemy, targetRoot.Position)
	end
	setAction(enemy, "Attack")
	NetServer.FireAllClients("PlaySound", "Swing", enemy.Root.Position)

	local token = {}
	enemy.AttackToken = token
	task.delay(attack.Windup, function()
		if enemy.AttackToken ~= token or enemies[enemy.Id] ~= enemy or enemy.State == S.Dead then
			return
		end
		enemy.AttackToken = nil
		local victim = enemy.Target
		if not victim or not HealthService.IsStanding(victim) then
			return
		end
		local character, _, victimRoot = PlayerService.GetAliveCharacter(victim)
		if not character or not victimRoot then
			return
		end
		local inside = CombatMath.InCone(enemy.Root.Position, enemy.Root.CFrame.LookVector, victimRoot.Position,
			attack.Range + TARGET_RADIUS, attack.ConeDegrees)
		if inside and canSeeCharacter(enemy.Root.Position, character, victimRoot.Position) then
			CombatService.HitPlayer(victim, attack, enemy.Root.Position)
		end
	end)
end

local function damageEnemy(enemy: Enemy, amount: number, attacker: Player, attack): boolean
	if enemy.State == S.Dead or enemies[enemy.Id] ~= enemy then
		return false
	end
	local now = os.clock()
	enemy.Health = math.max(0, enemy.Health - amount)
	enemy.Model:SetAttribute(Attr.Health, math.ceil(enemy.Health))
	enemy.Damage[attacker] = (enemy.Damage[attacker] or 0) + amount
	if enemy.Health <= 0 then
		enterState(enemy, S.Dead, now)
		return true
	end
	enemy.Humanoid.Health = math.max(1, enemy.Health)

	-- being hit gives the attacker away
	enemy.DamagedBy = attacker
	enemy.Awareness = 1
	local _, _, attackerRoot = PlayerService.GetAliveCharacter(attacker)
	if attackerRoot then
		enemy.LastKnownPosition = attackerRoot.Position
	end
	enemy.TargetLastSeen = now
	local stagger = math.max(enemy.Def.Behaviour.StaggerOnHit, attack.Stagger or 0)
	enemy.StaggerUntil = math.max(enemy.StaggerUntil, now + stagger)
	if (attack.Stagger or 0) > 0 and enemy.AttackToken then
		-- a heavy hit interrupts the guard's swing
		enemy.AttackToken = nil
		enemy.AttackEndsAt = now
		setAction(enemy, "Stagger")
	end
	enemy.NextThink = math.min(enemy.NextThink, now)
	return true
end

--[[ Thinking ------------------------------------------------------------------------- ]]

-- Weather factors of this think (Config/Environment Weather, blended by EnvironmentService).
type Weather = { Sight: number, Hearing: number }

type Seen = {
	Player: Player,
	Root: BasePart,
	Distance: number,
	Visible: boolean,
	Gain: number,
	Heard: boolean,
}

local function perceive(enemy: Enemy, daylight: number, weather: Weather): { [Player]: Seen }
	local def = enemy.Def
	local vision = def.Vision
	local root = enemy.Root
	local eye = root.Position + Vector3.new(0, vision.EyeHeight, 0)
	local facing = root.CFrame.LookVector
	local maxRange = math.max(vision.Range, CombatConfig.Footsteps.Sprint * def.Hearing.Multiplier) + 5
	local result = {}
	for _, player in Players:GetPlayers() do
		if not HealthService.IsStanding(player) then
			continue
		end
		local character, _, playerRoot = PlayerService.GetAliveCharacter(player)
		if not character or not playerRoot then
			continue
		end
		local offset = playerRoot.Position - root.Position
		local distance = offset.Magnitude
		if distance > maxRange then
			continue
		end
		local mode = MovementService.GetMode(player)
		local context: Perception.SightContext = {
			Distance = distance,
			AngleDegrees = CombatMath.AngleBetween(facing, offset),
			LineOfSight = false,
			Crouching = mode == Constants.MovementStates.Crouch,
			FlashlightOn = character:GetAttribute(Attr.FlashlightOn) == true,
			Daylight = daylight,
			Lit = inLitArea(playerRoot.Position),
			WeatherSight = weather.Sight,
		}
		-- the ray is the expensive part: only cast it when the target could be seen at all
		local inReach = distance <= vision.CloseRange
			or (context.AngleDegrees <= vision.ConeDegrees / 2 and distance <= Perception.SightRange(vision, context))
		if inReach then
			local head = character:FindFirstChild("Head")
			local aimAt = if head and head:IsA("BasePart") then head.Position else playerRoot.Position
			context.LineOfSight = canSeeCharacter(eye, character, aimAt)
		end
		local velocity = playerRoot.AssemblyLinearVelocity
		local moving = Vector3.new(velocity.X, 0, velocity.Z).Magnitude > MovementConfig.MovingSpeedThreshold
		local radius = Perception.WeatherRadius(
			Perception.FootstepRadius(CombatConfig.Footsteps, mode, MovementConfig.Crouch.NoiseMultiplier, moving),
			weather.Hearing)
		result[player] = {
			Player = player,
			Root = playerRoot,
			Distance = distance,
			Visible = Perception.CanSee(vision, context),
			Gain = Perception.SightGain(vision, context),
			Heard = Perception.CanHear(def.Hearing, radius, distance),
		}
	end
	return result
end

local function nearestPlayerDistance(enemy: Enemy): number
	local best = math.huge
	for _, player in Players:GetPlayers() do
		local _, _, root = PlayerService.GetAliveCharacter(player)
		if root then
			best = math.min(best, (root.Position - enemy.Root.Position).Magnitude)
		end
	end
	return best
end

local function updateKnowledge(enemy: Enemy, seen: { [Player]: Seen }, dt: number, now: number)
	local def = enemy.Def
	local behaviour = def.Behaviour

	-- awareness from sight; suspicious points from half-seen players and noises
	local bestGain, bestGainPosition = 0, nil
	for _, info in seen do
		if info.Gain > bestGain then
			bestGain, bestGainPosition = info.Gain, info.Root.Position
		end
		if info.Heard then
			enemy.Awareness = math.max(enemy.Awareness, def.Hearing.AwarenessOnNoise)
			if EnemyBrain.IsCalm(enemy.State) then
				enemy.SuspiciousPoint = info.Root.Position
			elseif info.Player == enemy.Target then
				enemy.LastKnownPosition = info.Root.Position -- hears where the target went
			end
		end
	end
	enemy.Awareness = Perception.UpdateAwareness(enemy.Awareness, bestGain, def.Vision.DecayPerSecond, dt)
	if bestGainPosition and enemy.Awareness >= behaviour.SuspiciousAt and enemy.Awareness < 1 then
		enemy.SuspiciousPoint = bestGainPosition
	end
	publishAwareness(enemy)

	-- target: players it knows about (spotted, the current target, or whoever just hit it)
	local hunting = not EnemyBrain.IsCalm(enemy.State)
	local candidates = {}
	for player, info in seen do
		local known = (info.Visible and (enemy.Awareness >= 1 or hunting)) or player == enemy.Target
			or player == enemy.DamagedBy
		if known then
			table.insert(candidates, {
				Id = player,
				Distance = info.Distance,
				Visible = info.Visible,
				Damage = enemy.Damage[player] or 0,
			})
		end
	end
	enemy.Target = ThreatSelector.Select(def.Threat, candidates, enemy.Target)
	local target = enemy.Target
	local info = if target then seen[target] else nil
	if info and info.Visible then
		enemy.TargetLastSeen = now
		enemy.LastKnownPosition = info.Root.Position
	end
	return info
end

local function act(enemy: Enemy, info: Seen?, now: number)
	local def = enemy.Def
	local behaviour = def.Behaviour
	local state = enemy.State

	if now < enemy.StaggerUntil then
		if enemy.MoveTarget then
			stop(enemy)
		end
		return
	end

	if state == S.Idle then
		if flatDistance(enemy.Root.Position, home(enemy)) > ARRIVE then
			navigate(enemy, home(enemy), def.WalkSpeed, now)
		elseif now >= enemy.NextLook then
			-- look around from the post
			local facing = enemy.Placement.Facing or Vector3.new(0, 0, -1)
			local base = math.atan2(-facing.X, -facing.Z)
			faceYaw(enemy, base + math.rad(math.random(-60, 60)))
			enemy.NextLook = now + behaviour.IdleTurnInterval * (0.7 + math.random() * 0.6)
		end
	elseif state == S.Patrol then
		local route = enemy.Placement.Route
		if not route then
			return
		end
		if now < enemy.PauseUntil then
			return
		end
		local point = route[enemy.RouteIndex] or route[1]
		if navigate(enemy, point, def.WalkSpeed, now) or enemy.StuckCount >= 3 then
			enemy.RouteIndex = enemy.RouteIndex % #route + 1
			enemy.PauseUntil = now + behaviour.PatrolPause
			enemy.StuckCount = 0
		end
	elseif state == S.Investigate or state == S.Search then
		if state == S.Investigate and enemy.SuspiciousPoint then
			enemy.Point = enemy.SuspiciousPoint -- a newer clue replaces the old one
			enemy.PointReachedAt = nil
		end
		local point = enemy.Point or enemy.Root.Position
		local speed = if state == S.Search then (def.WalkSpeed + def.RunSpeed) / 2 else def.WalkSpeed
		if enemy.PointReachedAt == nil then
			if navigate(enemy, point, speed, now) or enemy.StuckCount >= 3 then
				enemy.PointReachedAt = now
				enemy.StuckCount = 0
				enemy.NextLook = now + (if state == S.Search then 1.5 else 0)
			end
		elseif now >= enemy.NextLook then
			if state == S.Search then
				-- next spot around the last known position
				local center = enemy.LastKnownPosition or point
				local angle = math.random() * math.pi * 2
				local spread = math.random() * SEARCH_SPREAD
				enemy.Point = center + Vector3.new(math.cos(angle) * spread, 0, math.sin(angle) * spread)
				enemy.PointReachedAt = nil
			else
				faceYaw(enemy, math.random() * math.pi * 2)
				enemy.NextLook = now + 1.6
			end
		end
	elseif state == S.Alert then
		local target = enemy.LastKnownPosition
		if info then
			target = info.Root.Position
		end
		if target then
			face(enemy, target)
		end
	elseif state == S.Chase then
		local goal = if info and info.Visible then info.Root.Position else enemy.LastKnownPosition
		if goal then
			navigate(enemy, goal, def.RunSpeed, now)
		end
	elseif state == S.Attack then
		if info then
			face(enemy, info.Root.Position)
		end
	elseif state == S.Return then
		local reached = navigate(enemy, home(enemy), def.WalkSpeed, now)
		if not reached and enemy.StuckCount >= 6 and nearestPlayerDistance(enemy) > 80 then
			-- hopelessly stuck and nobody watching: put it back on its post
			local facing = enemy.Placement.Facing or Vector3.new(0, 0, -1)
			local post = home(enemy)
			enemy.Model:PivotTo(CFrame.lookAt(post, post + facing) * CFrame.new(0, feetHeight(enemy), 0))
			enemy.StuckCount = 0
			stop(enemy)
		end
	end
end

local function think(enemy: Enemy, now: number, daylight: number, night: boolean, weather: Weather)
	local dt = math.min(now - enemy.LastThink, 1)
	enemy.LastThink = now
	local def = enemy.Def
	local behaviour = def.Behaviour

	if enemy.State == S.Dead then
		enemy.NextThink = now + 1
		if enemy.KnockedOutAt and now - enemy.KnockedOutAt > behaviour.KnockoutRemoveAfter then
			despawn(enemy)
		end
		return
	end

	if now >= enemy.NextLightCheck and enemy.Light then
		enemy.NextLightCheck = now + LIGHT_CHECK_INTERVAL
		enemy.Light.Enabled = def.FlashlightAtNight == true and night
	end

	-- asleep: nobody near and nothing going on
	if EnemyBrain.IsCalm(enemy.State) and nearestPlayerDistance(enemy) > WAKE_RADIUS then
		enemy.NextThink = now + SLEEP_INTERVAL
		enemy.Awareness = 0
		publishAwareness(enemy)
		return
	end
	enemy.NextThink = now + THINK_INTERVAL

	local seen = perceive(enemy, daylight, weather)
	local info = updateKnowledge(enemy, seen, dt, now)

	local post = enemy.Placement.Post
	local facts: EnemyBrain.Facts = {
		Health = enemy.Health,
		StateTime = now - enemy.StateSince,
		Awareness = enemy.Awareness,
		HasTarget = enemy.Target ~= nil,
		TargetVisible = info ~= nil and info.Visible,
		TargetDistance = if info then info.Distance else math.huge,
		SinceTargetSeen = now - enemy.TargetLastSeen,
		Damaged = enemy.DamagedBy ~= nil,
		Suspicious = enemy.SuspiciousPoint ~= nil,
		PointReachedFor = if enemy.PointReachedAt then now - enemy.PointReachedAt else 0,
		AtHome = flatDistance(enemy.Root.Position, post) <= ARRIVE,
		HomeDistance = flatDistance(enemy.Root.Position, post),
		HasRoute = enemy.Placement.Route ~= nil,
		AttackRange = def.Attack.Range + TARGET_RADIUS,
		AttackReady = now >= enemy.StaggerUntil
			and (CombatMath.CanStart(enemy.Combat, "Attack", def.Attack.Cooldown, now)),
		AttackFinished = now >= enemy.AttackEndsAt,
	}
	local nextState = EnemyBrain.Next(enemy.State, facts, behaviour)
	if nextState ~= enemy.State then
		enterState(enemy, nextState, now)
		if nextState == S.Attack then
			startAttack(enemy, now)
		end
	end
	if enemy.State ~= S.Dead then
		act(enemy, info, now)
	end
	enemy.DamagedBy = nil
	enemy.SuspiciousPoint = nil
end

-- Enemies hold still while the story has the players' attention.
local function paused(): boolean
	return SessionService.GetPhase() ~= Constants.Phases.Playing
		or CutsceneService.IsPlaying()
		or DialogueService.IsPartyActive()
end

local function loop()
	local wasPaused = false
	while true do
		task.wait(LOOP_INTERVAL)
		local now = os.clock()
		if paused() then
			if not wasPaused then
				wasPaused = true
				for _, enemy in enemies do
					if enemy.State ~= S.Dead then
						stop(enemy)
					end
				end
			end
			for _, enemy in enemies do
				enemy.LastThink = now
				enemy.NextThink = math.max(enemy.NextThink, now)
			end
			continue
		end
		wasPaused = false
		local daylight = Perception.Daylight(EnvironmentService.GetClockTime())
		local night = EnvironmentService.IsNight()
		local weather: Weather = {
			Sight = EnvironmentService.GetWeatherFactor("Sight", 1),
			Hearing = EnvironmentService.GetWeatherFactor("Hearing", 1),
		}
		local due = {}
		for _, enemy in enemies do
			if now >= enemy.NextThink then
				table.insert(due, enemy)
			end
		end
		for _, enemy in due do
			if enemies[enemy.Id] == enemy then
				local ok, err = pcall(think, enemy, now, daylight, night, weather)
				if not ok then
					warn(("[EnemyService] enemy #%d failed to think: %s"):format(enemy.Id, tostring(err)))
					enemy.NextThink = now + 1
				end
			end
		end
	end
end

--[[ API ------------------------------------------------------------------------------ ]]

-- Spawns (true) or removes (false) a group of enemies.
function EnemyService.SetGroupActive(group: string, active: boolean)
	assert(GROUPS[group], ("[EnemyService] unknown group '%s'"):format(tostring(group)))
	if (activeGroups[group] == true) == active then
		return
	end
	activeGroups[group] = active or nil
	if active then
		spawnGroup(group)
	else
		despawnGroup(group)
	end
end

function EnemyService.IsGroupActive(group: string): boolean
	return activeGroups[group] == true
end

--[[
	Sends the calm guards of a group within `radius` of `position` to look at it, as if they
	had heard something there (security camera alarm, Phase 8a). Guards that are already
	chasing or searching keep doing that. Returns how many guards were sent.
]]
function EnemyService.AlertGroup(group: string, position: Vector3, radius: number): number
	local now = os.clock()
	local sent = 0
	for _, enemy in enemies do
		if enemy.Group == group and enemy.State ~= S.Dead and EnemyBrain.IsCalm(enemy.State)
			and flatDistance(enemy.Root.Position, position) <= radius then
			enemy.SuspiciousPoint = position
			enemy.Awareness = math.max(enemy.Awareness, enemy.Def.Hearing.AwarenessOnNoise)
			enemy.NextThink = math.min(enemy.NextThink, now)
			sent += 1
		end
	end
	return sent
end

-- Every active group back to its posts with full health.
function EnemyService.ResetAll()
	for group in activeGroups do
		despawnGroup(group)
		spawnGroup(group)
	end
end

function EnemyService.Init()
	local existing = workspace:FindFirstChild(Constants.Names.Enemies)
	if existing then
		existing:Destroy()
	end
	folder = Instance.new("Folder")
	folder.Name = Constants.Names.Enemies
	folder.Parent = workspace

	CombatService.RegisterTargets({
		GetTargets = function()
			local list = {}
			for id, enemy in enemies do
				if enemy.State ~= S.Dead and enemy.Model.Parent ~= nil then
					table.insert(list, { Id = id, Position = enemy.Root.Position, Radius = TARGET_RADIUS, Model = enemy.Model })
				end
			end
			return list
		end,
		Damage = function(id, amount, attacker, attack)
			local enemy = enemies[id]
			return enemy ~= nil and damageEnemy(enemy, amount, attacker, attack)
		end,
	})

	CombatService.NoiseMade:Connect(function(position: Vector3, noiseRadius: number)
		local radius = Perception.WeatherRadius(noiseRadius, EnvironmentService.GetWeatherFactor("Hearing", 1))
		for _, enemy in enemies do
			if enemy.State ~= S.Dead
				and Perception.CanHear(enemy.Def.Hearing, radius, (enemy.Root.Position - position).Magnitude) then
				enemy.Awareness = math.max(enemy.Awareness, enemy.Def.Hearing.AwarenessOnNoise)
				if EnemyBrain.IsCalm(enemy.State) then
					enemy.SuspiciousPoint = position
				end
			end
		end
	end)

	HealthService.PartyWiped:Connect(function()
		EnemyService.ResetAll()
	end)

	Players.PlayerRemoving:Connect(function(player)
		for _, enemy in enemies do
			enemy.Damage[player] = nil
			if enemy.Target == player then
				enemy.Target = nil
			end
		end
	end)
end

function EnemyService.Start()
	task.spawn(loop)
	if RunService:IsStudio() and GameConfig.Debug.EnemiesFromStart then
		WorldService.WaitUntilReady()
		EnemyService.SetGroupActive("northfield", true)
		EnemyService.SetGroupActive("research", true)
	end
end

return EnemyService
