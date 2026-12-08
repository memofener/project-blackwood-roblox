--[[
	CombatController
	Combat input and combat visuals on the client (Phase 5). Every outcome is decided by
	the server (CombatService); this controller only asks and shows.

	Input (Config/Keybinds): LightAttack, HeavyAttack, Block (hold), Dodge.
	  - Attacks send the camera's look direction as the aim.
	  - Dodge dashes the own character right away (the client simulates it) in the move
	    direction, or backwards when standing still. It is only tried when the local copy
	    of the rules (stamina, cooldown) allows it, so a refused dodge is rare.
	  - Nothing is sent while downed, dead or in a menu (InputController blocks gameplay).

	Visuals: placeholder poses until real animations exist (docs/ASSETS.md). Every client
	poses every nearby character and enemy from their attributes (CombatAction,
	CombatActionAt, Blocking, and the players' Downed), by overriding the arm and root
	joints' Motor6D.Transform before physics each frame:
	  Light / Attack: right arm swing   Heavy: both arms overhead   Block: arms up
	  Dodge: lean     Stagger: flinch   Downed: lying on the ground

	Touch: the combat buttons appear only while an enemy is close.
]]

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Constants = require(Shared.Constants)
local CombatConfig = require(Shared.Config.Combat)
local Enemies = require(Shared.Data.Enemies)
local CombatMath = require(Shared.Modules.CombatMath)
local EnemyBrain = require(Shared.Modules.EnemyBrain)

local Client = script.Parent.Parent
local NetClient = require(Client.Net.NetClient)
local CameraController = require(script.Parent.CameraController)
local InputController = require(script.Parent.InputController)
local TutorialController = require(script.Parent.TutorialController)

local CombatController = {}

local Attr = Constants.Attributes
local Attacks = CombatConfig.Attacks
local Dodge = CombatConfig.Dodge

local POSE_DISTANCE = 150 -- only pose models this close to the camera
local COMBAT_BUTTON_RANGE = 45
local COMBAT_ACTIONS = { "LightAttack", "HeavyAttack", "Block", "Dodge" }

local player = Players.LocalPlayer
local localState = CombatMath.NewActorState()
local blockHeld = false

--[[ Input ---------------------------------------------------------------------------- ]]

local function canAct(): boolean
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	return humanoid ~= nil
		and humanoid.Health > 0
		and player:GetAttribute(Attr.InGame) == true
		and player:GetAttribute(Attr.Downed) ~= true
		and character:GetAttribute(Attr.UsingItem) == nil -- bandaging etc. (server refuses too)
		and InputController.IsGameplayEnabled()
end

local function stamina(): number
	local value = player:GetAttribute(Attr.Stamina)
	return if type(value) == "number" then value else 0
end

local function flatLook(): Vector3
	local camera = workspace.CurrentCamera
	local look = if camera then camera.CFrame.LookVector else Vector3.new(0, 0, -1)
	local flat = Vector3.new(look.X, 0, look.Z)
	if flat.Magnitude < 0.01 then
		return Vector3.new(0, 0, -1)
	end
	return flat.Unit
end

local function attack(kind: string)
	local config = Attacks[kind]
	local now = os.clock()
	if not canAct() or blockHeld or stamina() < config.StaminaCost then
		return
	end
	if not CombatMath.CanStart(localState, kind, config.Cooldown, now) then
		return
	end
	CombatMath.MarkStart(localState, kind, now, config.Windup + config.Recovery)
	NetClient.Fire("CombatAttack", kind, flatLook())
end

local function dodge()
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not canAct() or not humanoid or not root or not root:IsA("BasePart") then
		return
	end
	local now = os.clock()
	if stamina() < Dodge.StaminaCost or not CombatMath.CanStart(localState, "Dodge", Dodge.Cooldown, now) then
		return
	end
	local direction = Vector3.new(humanoid.MoveDirection.X, 0, humanoid.MoveDirection.Z)
	if direction.Magnitude < 0.1 then
		direction = -flatLook() -- standing still: hop back
	end
	direction = direction.Unit
	CombatMath.MarkStart(localState, "Dodge", now, Dodge.Duration)
	NetClient.Fire("CombatDodge", direction)

	-- horizontal dash; gravity keeps working (plane constraint)
	local attachment = root:FindFirstChild("RootAttachment")
	if not attachment or not attachment:IsA("Attachment") then
		attachment = Instance.new("Attachment")
		attachment.Name = "DodgeAttachment"
		attachment.Parent = root
	end
	local speed = Dodge.Distance / Dodge.Duration
	local dash = Instance.new("LinearVelocity")
	dash.Name = "Dodge"
	dash.Attachment0 = attachment :: Attachment
	dash.RelativeTo = Enum.ActuatorRelativeTo.World
	dash.VelocityConstraintMode = Enum.VelocityConstraintMode.Plane
	dash.PrimaryTangentAxis = Vector3.xAxis
	dash.SecondaryTangentAxis = Vector3.zAxis
	dash.PlaneVelocity = Vector2.new(direction.X, direction.Z) * speed
	dash.MaxForce = 1e5
	dash.Parent = root
	CameraController.Shake(0.12)
	task.delay(Dodge.Duration, function()
		dash:Destroy()
	end)
end

local function setBlock(held: boolean)
	if held == blockHeld then
		return
	end
	blockHeld = held
	NetClient.Fire("CombatBlock", held)
end

local function bindInput()
	InputController.Bind("LightAttack", function(state)
		if state == Enum.UserInputState.Begin then
			attack("Light")
		end
	end)
	InputController.Bind("HeavyAttack", function(state)
		if state == Enum.UserInputState.Begin then
			attack("Heavy")
		end
	end)
	InputController.Bind("Block", function(state)
		-- End also arrives when a menu opens (InputController), so the block never sticks
		setBlock(state == Enum.UserInputState.Begin and canAct())
	end)
	InputController.Bind("Dodge", function(state)
		if state == Enum.UserInputState.Begin then
			dodge()
		end
	end)
end

--[[ Poses ---------------------------------------------------------------------------- ]]

type Joints = {
	Root: Motor6D?,
	Waist: Motor6D?,
	RightShoulder: Motor6D?,
	LeftShoulder: Motor6D?,
	RightElbow: Motor6D?,
	LeftElbow: Motor6D?,
}

-- weak keys: removed characters and enemies drop out on their own
local jointCache: { [Model]: Joints } = setmetatable({}, { __mode = "k" }) :: any
local posedLastFrame: { [Motor6D]: boolean } = {}

local function motor(model: Model, partName: string, jointName: string): Motor6D?
	local part = model:FindFirstChild(partName)
	local joint = part and part:FindFirstChild(jointName)
	return if joint and joint:IsA("Motor6D") then joint else nil
end

local function jointsOf(model: Model): Joints
	local cached = jointCache[model]
	if cached and cached.Root and cached.Root.Parent then
		return cached
	end
	local joints: Joints = {
		Root = motor(model, "LowerTorso", "Root"),
		Waist = motor(model, "UpperTorso", "Waist"),
		RightShoulder = motor(model, "RightUpperArm", "RightShoulder"),
		LeftShoulder = motor(model, "LeftUpperArm", "LeftShoulder"),
		RightElbow = motor(model, "RightLowerArm", "RightElbow"),
		LeftElbow = motor(model, "LeftLowerArm", "LeftElbow"),
	}
	jointCache[model] = joints
	return joints
end

local function rad(degrees: number): number
	return math.rad(degrees)
end

-- Piecewise curve: 0 -> `peak` during the windup, `peak` -> `strike` right after it,
-- then back to 0 over the recovery.
local function swing(t: number, windup: number, recovery: number, peak: number, strike: number): number
	if t < 0 then
		return 0
	elseif t < windup then
		return peak * (t / windup)
	elseif t < windup + 0.1 then
		return peak + (strike - peak) * ((t - windup) / 0.1)
	elseif t < windup + recovery then
		return strike * (1 - (t - windup - 0.1) / math.max(recovery - 0.1, 0.01))
	end
	return 0
end

-- Rotations (radians, about the joint's X axis = raising forward) per joint for a model.
local function poseFor(model: Model, now: number, isEnemy: boolean): { [string]: CFrame }?
	local pose: { [string]: CFrame } = {}
	local any = false

	local owner = if isEnemy then nil else Players:GetPlayerFromCharacter(model)
	if owner and owner:GetAttribute(Attr.Downed) == true then
		pose.Root = CFrame.new(0, -2.3, 0) * CFrame.Angles(rad(-80), 0, 0)
		pose.RightShoulder = CFrame.Angles(rad(150), 0, 0)
		pose.LeftShoulder = CFrame.Angles(rad(150), 0, 0)
		return pose
	end
	if isEnemy and model:GetAttribute(Attr.AIState) == EnemyBrain.States.Dead then
		return nil -- the knocked-out body is physical
	end

	if model:GetAttribute(Attr.Blocking) == true then
		pose.RightShoulder = CFrame.Angles(rad(95), 0, rad(-25))
		pose.LeftShoulder = CFrame.Angles(rad(95), 0, rad(25))
		pose.RightElbow = CFrame.Angles(rad(70), 0, 0)
		pose.LeftElbow = CFrame.Angles(rad(70), 0, 0)
		any = true
	end

	local action = model:GetAttribute(Attr.CombatAction)
	local startedAt = model:GetAttribute(Attr.CombatActionAt)
	if type(action) == "string" and action ~= "" and type(startedAt) == "number" then
		local t = now - startedAt
		if action == "Light" then
			local config = Attacks.Light
			local angle = swing(t, config.Windup, config.Recovery, -25, 95)
			if angle ~= 0 then
				pose.RightShoulder = CFrame.Angles(rad(angle), 0, 0)
				pose.RightElbow = CFrame.Angles(rad(math.max(0, 40 - angle * 0.4)), 0, 0)
				any = true
			end
		elseif action == "Heavy" then
			local config = Attacks.Heavy
			local angle = swing(t, config.Windup, config.Recovery, 160, 50)
			if angle ~= 0 then
				pose.RightShoulder = CFrame.Angles(rad(angle), 0, 0)
				pose.LeftShoulder = CFrame.Angles(rad(angle), 0, 0)
				pose.Waist = CFrame.Angles(rad(-angle * 0.12), 0, 0)
				any = true
			end
		elseif action == "Attack" then
			local typeId = model:GetAttribute(Attr.EnemyType)
			local definition = if type(typeId) == "string" then Enemies[typeId] else nil
			local config = if definition then definition.Attack else Attacks.Heavy
			local angle = swing(t, config.Windup, config.Recovery, 165, 40)
			if angle ~= 0 then
				pose.RightShoulder = CFrame.Angles(rad(angle), 0, 0)
				any = true
			end
		elseif action == "Dodge" and t < Dodge.Duration + 0.1 then
			pose.Waist = CFrame.Angles(rad(18), 0, 0)
			any = true
		elseif action == "Stagger" and t < 0.4 then
			local k = 1 - t / 0.4
			pose.Waist = CFrame.Angles(rad(-20 * k), 0, 0)
			pose.RightShoulder = CFrame.Angles(rad(-15 * k), 0, rad(-20 * k))
			pose.LeftShoulder = CFrame.Angles(rad(-15 * k), 0, rad(20 * k))
			any = true
		end
	end
	return if any then pose else nil
end

local function poseModels()
	local camera = workspace.CurrentCamera
	if not camera then
		return
	end
	local origin = camera.CFrame.Position
	local now = workspace:GetServerTimeNow()
	local posedNow: { [Motor6D]: boolean } = {}

	local function apply(model: Model, isEnemy: boolean)
		local root = model.PrimaryPart
		if not root or (root.Position - origin).Magnitude > POSE_DISTANCE then
			return
		end
		local pose = poseFor(model, now, isEnemy)
		if not pose then
			return
		end
		local joints = jointsOf(model) :: any
		for name, transform in pose do
			local joint = joints[name]
			if joint then
				joint.Transform = transform
				posedNow[joint] = true
			end
		end
	end

	for _, other in Players:GetPlayers() do
		local character = other.Character
		if character then
			apply(character, false)
		end
	end
	for _, model in CollectionService:GetTagged(Constants.Tags.Enemy) do
		if model:IsA("Model") then
			apply(model, true)
		end
	end
	-- joints posed last frame but not now: hand them back to the animations
	for joint in posedLastFrame do
		if not posedNow[joint] and joint.Parent then
			joint.Transform = CFrame.identity
		end
	end
	posedLastFrame = posedNow
end

--[[ Touch buttons, hints, feedback --------------------------------------------------- ]]

local function enemyNearby(range: number): (boolean, boolean)
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not root or not root:IsA("BasePart") then
		return false, false
	end
	local near, hostile = false, false
	for _, model in CollectionService:GetTagged(Constants.Tags.Enemy) do
		local enemyRoot = model:IsA("Model") and model.PrimaryPart
		local state = model:GetAttribute(Attr.AIState)
		if enemyRoot and state ~= EnemyBrain.States.Dead
			and (enemyRoot.Position - root.Position).Magnitude <= range then
			near = true
			if type(state) == "string" and EnemyBrain.IsHostile(state) then
				hostile = true
			end
		end
	end
	return near, hostile
end

local function watchCombatState()
	local shown = false
	while true do
		task.wait(0.5)
		local near, hostile = enemyNearby(COMBAT_BUTTON_RANGE)
		local show = near and canAct()
		if show ~= shown then
			shown = show
			for _, action in COMBAT_ACTIONS do
				InputController.SetTouchButtonVisible(action, show)
			end
		end
		if near then
			TutorialController.Queue("stealth")
		end
		if hostile then
			TutorialController.Queue("attack")
		end
	end
end

local function onCombatEvent(payload)
	if type(payload) ~= "table" then
		return
	end
	if payload.Kind == "Hurt" then
		CameraController.Shake(0.35)
		TutorialController.Queue("block")
		TutorialController.Queue("dodge")
	elseif payload.Kind == "BlockBroken" then
		CameraController.Shake(0.3)
	elseif payload.Kind == "Blocked" then
		CameraController.Shake(0.12)
	elseif payload.Kind == "Hit" then
		CameraController.Shake(0.08)
		TutorialController.Queue("heavy")
	end
end

local function watchTeammates()
	local function watch(other: Player)
		if other == player then
			return
		end
		other:GetAttributeChangedSignal(Attr.Downed):Connect(function()
			if other:GetAttribute(Attr.Downed) == true then
				TutorialController.Queue("revive")
			end
		end)
	end
	Players.PlayerAdded:Connect(watch)
	for _, other in Players:GetPlayers() do
		watch(other)
	end
end

function CombatController.Start()
	bindInput()
	NetClient.On("CombatEvent", onCombatEvent)
	-- after the animations have set the joints, before physics (docs: Motor6D.Transform)
	RunService.PreSimulation:Connect(poseModels)
	player:GetAttributeChangedSignal(Attr.Downed):Connect(function()
		if player:GetAttribute(Attr.Downed) == true then
			setBlock(false)
		end
	end)
	player.CharacterAdded:Connect(function()
		localState = CombatMath.NewActorState()
		blockHeld = false
	end)
	watchTeammates()
	task.spawn(watchCombatState)
end

return CombatController
