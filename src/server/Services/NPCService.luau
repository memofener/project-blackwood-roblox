--[[
	NPCService
	Spawns and drives the story characters (Data/NPCs). NPCs are server-owned: they walk,
	face people and animate on the server, and Roblox replicates that to every client, so
	all players always see the same NPC in the same place.

	Body: Players:CreateHumanoidModelFromDescription builds a standard R15 rig from a
	HumanoidDescription (body colours and scales only: no clothing, hair or face assets yet,
	see docs/ASSETS.md). If that fails (e.g. the asset service is unavailable) a simple
	block figure without animations is used, so the story never blocks on an NPC.

	Animations: Roblox's default R15 idle and walk animations, played on the server.
	The asset ids are the ones from Roblox's default "Animate" script; verify them in
	Studio (docs/TESTING.md). Without them the NPC still works, it just slides.

	Talking: NPC models carry the Interactable tag with InteractionType "Talk". The prompt
	is only enabled while the NPC has a DialogueId (SetDialogue).

	  NPCService.Spawn("arthur", feetCFrame)
	  NPCService.WalkTo("arthur", { Vector3.new(...), ... })   -- yields
	  NPCService.FaceTowards("arthur", somePosition)
	  NPCService.SetDialogue("arthur", "arthur_intro")
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Constants = require(Shared.Constants)
local NPCs = require(Shared.Data.NPCs)
local Trove = require(Shared.Modules.Trove)

local SessionService = require(script.Parent.SessionService)

local Attr = Constants.Attributes
local Tags = Constants.Tags

local ANIMATIONS = {
	Idle = "rbxassetid://507766388",
	Walk = "rbxassetid://507777826",
}
local ARRIVE_DISTANCE = 2
local MOVE_REISSUE = 3 -- Humanoid:MoveTo gives up after ~8 s; re-issue before that

local NPCService = {}

type NPC = {
	Id: string,
	Model: Model,
	Humanoid: Humanoid,
	Root: BasePart,
	Align: AlignOrientation,
	Flashlight: SpotLight?,
	Cleanup: any,
	WalkToken: any,
}

local folder: Folder
local npcs: { [string]: NPC } = {}

local function knownFlag(npcId: string): string
	return "Known_" .. npcId
end

local function decorate(part: BasePart)
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.Massless = true
	part.Anchored = false
	part.CastShadow = false
end

local function attach(prop: BasePart, to: BasePart, offset: CFrame, model: Model)
	decorate(prop)
	prop.CFrame = to.CFrame * offset
	local weld = Instance.new("WeldConstraint")
	weld.Part0 = to
	weld.Part1 = prop
	weld.Parent = prop
	prop.Parent = model
end

local function findPart(model: Model, names: { string }): BasePart?
	for _, name in names do
		local part = model:FindFirstChild(name)
		if part and part:IsA("BasePart") then
			return part
		end
	end
	return nil
end

-- Primitive accessories. Placeholders until real accessories exist (docs/ASSETS.md).
local function addProps(npc: NPC, propNames: { string })
	local model = npc.Model
	for _, name in propNames do
		if name == "Cap" then
			local head = findPart(model, { "Head" })
			if head then
				local color = Color3.fromRGB(64, 72, 50)
				local crown = Instance.new("Part")
				crown.Name = "Cap"
				crown.Size = Vector3.new(head.Size.X * 1.08, 0.42, head.Size.Z * 1.08)
				crown.Color = color
				crown.Material = Enum.Material.Fabric
				attach(crown, head, CFrame.new(0, head.Size.Y / 2 + 0.06, 0), model)
				local brim = Instance.new("Part")
				brim.Name = "CapBrim"
				brim.Size = Vector3.new(head.Size.X * 0.95, 0.08, 0.6)
				brim.Color = color
				brim.Material = Enum.Material.Fabric
				attach(brim, head, CFrame.new(0, head.Size.Y / 2 - 0.12, -head.Size.Z / 2 - 0.22), model)
			end
		elseif name == "Apron" then
			local torso = findPart(model, { "UpperTorso", "Torso", "Body" })
			if torso then
				local apron = Instance.new("Part")
				apron.Name = "Apron"
				apron.Size = Vector3.new(torso.Size.X * 0.8, 2.3, 0.08)
				apron.Color = Color3.fromRGB(236, 230, 218)
				apron.Material = Enum.Material.Fabric
				attach(apron, torso, CFrame.new(0, -0.55, -torso.Size.Z / 2 - 0.05), model)
			end
		elseif name == "Flashlight" then
			local hand = findPart(model, { "RightHand", "Right Arm", "Body", "HumanoidRootPart" })
			if hand then
				local body = Instance.new("Part")
				body.Name = "Flashlight"
				body.Shape = Enum.PartType.Cylinder
				body.Size = Vector3.new(0.9, 0.28, 0.28)
				body.Color = Color3.fromRGB(40, 40, 42)
				body.Material = Enum.Material.Metal
				-- cylinder axis (local X) pointing forward (-Z of the hand)
				attach(body, hand, CFrame.new(0, -0.15, -0.35) * CFrame.Angles(0, math.rad(90), 0), model)
				local light = Instance.new("SpotLight")
				light.Face = Enum.NormalId.Right
				light.Angle = 50
				light.Range = 38
				light.Brightness = 2.2
				light.Color = Color3.fromRGB(255, 236, 200)
				light.Shadows = true
				light.Enabled = false
				light.Parent = body
				npc.Flashlight = light
			end
		end
	end
end

-- Block figure used when the R15 rig cannot be created.
local function buildFallbackRig(definition): Model
	local body = definition.Body
	local model = Instance.new("Model")
	local root = Instance.new("Part")
	root.Name = "HumanoidRootPart"
	root.Size = Vector3.new(2, 2, 1)
	root.Transparency = 1
	root.CanCollide = true
	root.Parent = model
	model.PrimaryPart = root

	local function piece(name: string, size: Vector3, offset: CFrame, color: Color3)
		local part = Instance.new("Part")
		part.Name = name
		part.Size = size
		part.Color = color
		part.Material = Enum.Material.SmoothPlastic
		attach(part, root, offset, model)
	end
	piece("Body", Vector3.new(2, 2, 1), CFrame.new(), body.Torso)
	piece("Legs", Vector3.new(1.8, 2, 0.9), CFrame.new(0, -2, 0), body.Legs)
	piece("Head", Vector3.new(1.2, 1.2, 1.2), CFrame.new(0, 1.65, 0), body.Head)

	local humanoid = Instance.new("Humanoid")
	humanoid.RigType = Enum.HumanoidRigType.R15
	humanoid.HipHeight = 2
	humanoid.Parent = model
	return model
end

local function buildRig(npcId: string, definition): (Model, boolean)
	local body = definition.Body
	local description = Instance.new("HumanoidDescription")
	description.HeadColor = body.Head
	description.TorsoColor = body.Torso
	description.LeftArmColor = body.Arms
	description.RightArmColor = body.Arms
	description.LeftLegColor = body.Legs
	description.RightLegColor = body.Legs
	description.HeightScale = body.HeightScale or 1
	description.WidthScale = body.WidthScale or 1
	description.DepthScale = body.DepthScale or 1
	description.HeadScale = body.HeadScale or 1
	description.BodyTypeScale = 0
	description.ProportionScale = 0

	local ok, result = pcall(function()
		return Players:CreateHumanoidModelFromDescription(description, Enum.HumanoidRigType.R15)
	end)
	description:Destroy()
	if ok and result then
		-- the default rig ships with player scripts (Animate etc.) that do nothing on an NPC
		for _, descendant in result:GetDescendants() do
			if descendant:IsA("BaseScript") then
				descendant:Destroy()
			end
		end
		return result, true
	end
	warn(("[NPCService] could not build R15 rig for %s (%s); using a block figure"):format(npcId, tostring(result)))
	return buildFallbackRig(definition), false
end

local function startAnimations(npc: NPC)
	local animator = npc.Humanoid:FindFirstChildOfClass("Animator")
	if not animator then
		animator = Instance.new("Animator")
		animator.Parent = npc.Humanoid
	end
	local function load(id: string, priority: Enum.AnimationPriority): AnimationTrack?
		local animation = Instance.new("Animation")
		animation.AnimationId = id
		local ok, track = pcall(function()
			return (animator :: Animator):LoadAnimation(animation)
		end)
		if not ok then
			warn(("[NPCService] animation %s failed to load: %s"):format(id, tostring(track)))
			return nil
		end
		track.Priority = priority
		track.Looped = true
		return track
	end
	local idle = load(ANIMATIONS.Idle, Enum.AnimationPriority.Idle)
	local walk = load(ANIMATIONS.Walk, Enum.AnimationPriority.Movement)
	if idle then
		idle:Play(0.3)
	end
	if walk then
		npc.Cleanup:Connect(npc.Humanoid.Running, function(speed: number)
			if speed > 0.5 then
				if not walk.IsPlaying then
					walk:Play(0.2)
				end
				walk:AdjustSpeed(math.clamp(speed / 12, 0.5, 1.6))
			elseif walk.IsPlaying then
				walk:Stop(0.25)
			end
		end)
	end
end

function NPCService.Get(npcId: string): Model?
	local npc = npcs[npcId]
	return if npc then npc.Model else nil
end

function NPCService.GetRootPosition(npcId: string): Vector3?
	local npc = npcs[npcId]
	return if npc then npc.Root.Position else nil
end

function NPCService.Despawn(npcId: string)
	local npc = npcs[npcId]
	if not npc then
		return
	end
	npcs[npcId] = nil
	npc.WalkToken = nil
	npc.Cleanup:Clean()
	npc.Model:Destroy()
end

-- Spawns (or respawns) an NPC standing at `feet` (ground position + facing).
-- Defaults to the NPC's Home. Yields while the rig is created.
function NPCService.Spawn(npcId: string, feet: CFrame?): Model?
	local definition = NPCs[npcId]
	assert(definition, ("unknown NPC '%s'"):format(tostring(npcId)))
	local at = feet or definition.Home
	assert(at, ("NPC '%s' has no Home; pass a CFrame"):format(npcId))
	NPCService.Despawn(npcId)

	local model, animated = buildRig(npcId, definition)
	if npcs[npcId] then
		-- spawned again while the rig was being built; keep the newer one
		model:Destroy()
		return npcs[npcId].Model
	end
	local humanoid = model:FindFirstChildOfClass("Humanoid") :: Humanoid
	local root = (model.PrimaryPart or model:FindFirstChild("HumanoidRootPart")) :: BasePart
	model.Name = "NPC_" .. npcId
	model.PrimaryPart = root

	humanoid.WalkSpeed = definition.WalkSpeed or 10
	humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	humanoid.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff
	humanoid.BreakJointsOnDeath = false
	humanoid:SetStateEnabled(Enum.HumanoidStateType.Dead, false)
	humanoid:SetStateEnabled(Enum.HumanoidStateType.FallingDown, false)
	humanoid:SetStateEnabled(Enum.HumanoidStateType.Ragdoll, false)

	-- facing helper (enabled only while standing still and facing someone)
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

	local npc: NPC = {
		Id = npcId,
		Model = model,
		Humanoid = humanoid,
		Root = root,
		Align = align,
		Flashlight = nil,
		Cleanup = Trove.new(),
		WalkToken = nil,
	}
	addProps(npc, definition.Props or {})

	local known = definition.UnknownNameKey == nil or SessionService.GetFlag(knownFlag(npcId)) == true
	model:SetAttribute(Attr.NPCId, npcId)
	model:SetAttribute(Attr.NameKey, if known then definition.NameKey else definition.UnknownNameKey)
	model:SetAttribute(Attr.InteractionType, "Talk")
	model:SetAttribute(Attr.ActionText, "prompt.talk")
	model:AddTag(Tags.NPC)
	model:AddTag(Tags.Interactable)
	model.ModelStreamingMode = Enum.ModelStreamingMode.Atomic

	model:PivotTo(at * CFrame.new(0, humanoid.HipHeight + root.Size.Y / 2, 0))
	npcs[npcId] = npc
	model.Parent = folder

	local ok, err = pcall(function()
		root:SetNetworkOwner(nil) -- server physics: everyone sees the same NPC
	end)
	if not ok then
		warn("[NPCService] SetNetworkOwner failed:", err)
	end
	if animated then
		startAnimations(npc)
	end
	return model
end

-- Walks through the points in order (yields). Returns true if every point was reached on
-- foot; a stuck NPC is moved to the point instead, so the story never blocks.
function NPCService.WalkTo(npcId: string, points: { Vector3 }): boolean
	local npc = npcs[npcId]
	if not npc then
		return false
	end
	local token = {}
	npc.WalkToken = token
	npc.Align.Enabled = false
	npc.Humanoid.AutoRotate = true

	local reachedAll = true
	for _, point in points do
		local start = os.clock()
		local function flatDistance(): number
			local offset = npc.Root.Position - point
			return Vector2.new(offset.X, offset.Z).Magnitude
		end
		local timeout = flatDistance() / math.max(npc.Humanoid.WalkSpeed, 1) * 1.8 + 3
		local lastIssue = -math.huge
		while flatDistance() > ARRIVE_DISTANCE do
			if npcs[npcId] ~= npc or npc.WalkToken ~= token then
				return false
			end
			local now = os.clock()
			if now - start > timeout then
				warn(("[NPCService] %s got stuck walking; moving it to %s"):format(npcId, tostring(point)))
				local height = npc.Humanoid.HipHeight + npc.Root.Size.Y / 2
				local facing = npc.Root.CFrame.Rotation
				npc.Model:PivotTo(CFrame.new(point + Vector3.new(0, height, 0)) * facing)
				reachedAll = false
				break
			end
			if now - lastIssue > MOVE_REISSUE then
				npc.Humanoid:MoveTo(point)
				lastIssue = now
			end
			task.wait(0.15)
		end
	end
	if npcs[npcId] == npc and npc.WalkToken == token then
		npc.WalkToken = nil
	end
	return reachedAll
end

function NPCService.Stop(npcId: string)
	local npc = npcs[npcId]
	if npc then
		npc.WalkToken = nil
		npc.Humanoid:MoveTo(npc.Root.Position)
	end
end

-- Turns the NPC (standing still) towards a world position.
function NPCService.FaceTowards(npcId: string, position: Vector3)
	local npc = npcs[npcId]
	if not npc or npc.WalkToken ~= nil then
		return
	end
	local from = npc.Root.Position
	local flat = Vector3.new(position.X, from.Y, position.Z)
	if (flat - from).Magnitude < 0.1 then
		return
	end
	npc.Humanoid.AutoRotate = false
	npc.Align.CFrame = CFrame.lookAt(from, flat).Rotation
	npc.Align.Enabled = true
end

-- nil disables the Talk prompt.
function NPCService.SetDialogue(npcId: string, dialogueId: string?)
	local npc = npcs[npcId]
	if npc then
		npc.Model:SetAttribute(Attr.DialogueId, dialogueId)
	end
end

-- The party learns the NPC's name (effect "RevealName"). Persists for the session.
function NPCService.RevealName(npcId: string)
	local definition = NPCs[npcId]
	if not definition then
		warn(("[NPCService] RevealName: unknown NPC '%s'"):format(tostring(npcId)))
		return
	end
	SessionService.SetFlag(knownFlag(npcId), true)
	local npc = npcs[npcId]
	if npc then
		npc.Model:SetAttribute(Attr.NameKey, definition.NameKey)
	end
end

-- Localization key of the name the party currently knows the NPC by.
function NPCService.GetNameKey(npcId: string): string
	local definition = NPCs[npcId]
	if not definition then
		return npcId
	end
	if definition.UnknownNameKey and SessionService.GetFlag(knownFlag(npcId)) ~= true then
		return definition.UnknownNameKey
	end
	return definition.NameKey
end

function NPCService.SetFlashlight(npcId: string, on: boolean)
	local npc = npcs[npcId]
	if npc and npc.Flashlight then
		npc.Flashlight.Enabled = on
	end
end

function NPCService.Init()
	local existing = workspace:FindFirstChild(Constants.Names.NPCs)
	if existing then
		existing:Destroy()
	end
	folder = Instance.new("Folder")
	folder.Name = Constants.Names.NPCs
	folder.Parent = workspace

	SessionService.RegisterEffect("RevealName", function(npcId)
		NPCService.RevealName(npcId)
	end)
end

return NPCService
