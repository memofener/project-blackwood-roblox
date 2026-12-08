--[[
	RigBuilder
	Builds server-owned character bodies for NPCs (NPCService) and enemies (EnemyService).

	Body: Players:CreateHumanoidModelFromDescription builds a standard R15 rig from a
	HumanoidDescription (body colours and scales only: no clothing, hair or face assets yet,
	see docs/ASSETS.md). If that fails (e.g. the asset service is unavailable) a simple
	block figure without animations is used, so nothing ever blocks on a body.

	Animations: Roblox's default R15 idle and walk animations, played on the server.
	The asset ids are the ones from Roblox's default "Animate" script; verify them in
	Studio (docs/TESTING.md). Without them the figure still works, it just slides.

	Props are primitive placeholders until real accessories exist (docs/ASSETS.md).

	  local model, animated = RigBuilder.Build("arthur", definition.Body)
	  local props = RigBuilder.AddProps(model, { "Cap", "Flashlight" })  -- props.Flashlight: SpotLight?
	  RigBuilder.StartAnimations(humanoid, trove)
]]

local Players = game:GetService("Players")

local RigBuilder = {}

local ANIMATIONS = {
	Idle = "rbxassetid://507766388",
	Walk = "rbxassetid://507777826",
}

local function decorate(part: BasePart)
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.Massless = true
	part.Anchored = false
	part.CastShadow = false
end

-- Welds a decorative prop to `to` at `offset` (relative to `to`) and parents it to `model`.
function RigBuilder.Attach(prop: BasePart, to: BasePart, offset: CFrame, model: Model)
	decorate(prop)
	prop.CFrame = to.CFrame * offset
	local weld = Instance.new("WeldConstraint")
	weld.Part0 = to
	weld.Part1 = prop
	weld.Parent = prop
	prop.Parent = model
end

function RigBuilder.FindPart(model: Model, names: { string }): BasePart?
	for _, name in names do
		local part = model:FindFirstChild(name)
		if part and part:IsA("BasePart") then
			return part
		end
	end
	return nil
end

local function cap(model: Model, color: Color3, badge: Color3?)
	local head = RigBuilder.FindPart(model, { "Head" })
	if not head then
		return
	end
	local crown = Instance.new("Part")
	crown.Name = "Cap"
	crown.Size = Vector3.new(head.Size.X * 1.08, 0.42, head.Size.Z * 1.08)
	crown.Color = color
	crown.Material = Enum.Material.Fabric
	RigBuilder.Attach(crown, head, CFrame.new(0, head.Size.Y / 2 + 0.06, 0), model)
	local brim = Instance.new("Part")
	brim.Name = "CapBrim"
	brim.Size = Vector3.new(head.Size.X * 0.95, 0.08, 0.6)
	brim.Color = color
	brim.Material = Enum.Material.Fabric
	RigBuilder.Attach(brim, head, CFrame.new(0, head.Size.Y / 2 - 0.12, -head.Size.Z / 2 - 0.22), model)
	if badge then
		local plate = Instance.new("Part")
		plate.Name = "CapBadge"
		plate.Size = Vector3.new(0.3, 0.22, 0.05)
		plate.Color = badge
		plate.Material = Enum.Material.Metal
		RigBuilder.Attach(plate, head, CFrame.new(0, head.Size.Y / 2 + 0.08, -head.Size.Z * 0.54 - 0.02), model)
	end
end

local function spotLight(parent: BasePart, face: Enum.NormalId): SpotLight
	local light = Instance.new("SpotLight")
	light.Face = face
	light.Angle = 50
	light.Range = 38
	light.Brightness = 2.2
	light.Color = Color3.fromRGB(255, 236, 200)
	light.Shadows = true
	light.Enabled = false
	light.Parent = parent
	return light
end

export type Props = {
	Flashlight: SpotLight?,
}

-- Prop names AddProps understands (DataConsistency.spec checks Data/NPCs and Data/Enemies).
RigBuilder.KnownProps = {
	Cap = true,
	GuardCap = true,
	Apron = true,
	Flashlight = true,
	ShoulderLight = true,
	Baton = true,
	Crowbar = true,
}

-- Adds primitive accessories by name:
--   Cap, Apron, Flashlight (in the right hand)                      story NPCs
--   GuardCap, Baton (right hand), ShoulderLight (lamp on the chest)  Northfield security
--   Crowbar (right hand)                         players' equipped weapon (InventoryService)
-- Every prop is one top-level part in `model` (named like the prop), so it can be removed
-- again by name; extra pieces are welded to and parented inside it.
function RigBuilder.AddProps(model: Model, propNames: { string }): Props
	local result: Props = { Flashlight = nil }
	for _, name in propNames do
		if name == "Cap" then
			cap(model, Color3.fromRGB(64, 72, 50), nil)
		elseif name == "GuardCap" then
			cap(model, Color3.fromRGB(26, 30, 40), Color3.fromRGB(196, 170, 90))
		elseif name == "Apron" then
			local torso = RigBuilder.FindPart(model, { "UpperTorso", "Torso", "Body" })
			if torso then
				local apron = Instance.new("Part")
				apron.Name = "Apron"
				apron.Size = Vector3.new(torso.Size.X * 0.8, 2.3, 0.08)
				apron.Color = Color3.fromRGB(236, 230, 218)
				apron.Material = Enum.Material.Fabric
				RigBuilder.Attach(apron, torso, CFrame.new(0, -0.55, -torso.Size.Z / 2 - 0.05), model)
			end
		elseif name == "Flashlight" then
			local hand = RigBuilder.FindPart(model, { "RightHand", "Right Arm", "Body", "HumanoidRootPart" })
			if hand then
				local body = Instance.new("Part")
				body.Name = "Flashlight"
				body.Shape = Enum.PartType.Cylinder
				body.Size = Vector3.new(0.9, 0.28, 0.28)
				body.Color = Color3.fromRGB(40, 40, 42)
				body.Material = Enum.Material.Metal
				-- cylinder axis (local X) pointing forward (-Z of the hand)
				RigBuilder.Attach(body, hand, CFrame.new(0, -0.15, -0.35) * CFrame.Angles(0, math.rad(90), 0), model)
				result.Flashlight = spotLight(body, Enum.NormalId.Right)
			end
		elseif name == "ShoulderLight" then
			local torso = RigBuilder.FindPart(model, { "UpperTorso", "Torso", "Body" })
			if torso then
				local lamp = Instance.new("Part")
				lamp.Name = "ShoulderLight"
				lamp.Size = Vector3.new(0.32, 0.32, 0.36)
				lamp.Color = Color3.fromRGB(30, 30, 32)
				lamp.Material = Enum.Material.Metal
				RigBuilder.Attach(lamp, torso, CFrame.new(-torso.Size.X * 0.28, torso.Size.Y * 0.3,
					-torso.Size.Z / 2 - 0.16), model)
				local light = spotLight(lamp, Enum.NormalId.Front)
				light.Range = 34
				light.Angle = 60
				result.Flashlight = light
			end
		elseif name == "Baton" then
			local hand = RigBuilder.FindPart(model, { "RightHand", "Right Arm", "Body" })
			if hand then
				local baton = Instance.new("Part")
				baton.Name = "Baton"
				baton.Shape = Enum.PartType.Cylinder
				baton.Size = Vector3.new(2.1, 0.22, 0.22)
				baton.Color = Color3.fromRGB(20, 20, 22)
				baton.Material = Enum.Material.SmoothPlastic
				-- hangs down from the hand along the arm (cylinder axis = local X)
				RigBuilder.Attach(baton, hand, CFrame.new(0, -0.75, -0.1) * CFrame.Angles(0, 0, math.rad(90)), model)
			end
		elseif name == "Crowbar" then
			local hand = RigBuilder.FindPart(model, { "RightHand", "Right Arm", "Body" })
			if hand then
				local bar = Instance.new("Part")
				bar.Name = "Crowbar"
				bar.Size = Vector3.new(2.5, 0.16, 0.16)
				bar.Color = Color3.fromRGB(150, 40, 36)
				bar.Material = Enum.Material.Metal
				-- hangs down from the hand along the arm (long axis = local X), like the baton
				RigBuilder.Attach(bar, hand, CFrame.new(0, -0.85, -0.1) * CFrame.Angles(0, 0, math.rad(90)), model)
				-- the bent claw at the lower end
				local claw = Instance.new("Part")
				claw.Name = "Claw"
				claw.Size = Vector3.new(0.5, 0.16, 0.16)
				claw.Color = bar.Color
				claw.Material = Enum.Material.Metal
				RigBuilder.Attach(claw, bar, CFrame.new(-1.25, 0, -0.18) * CFrame.Angles(0, math.rad(60), 0), model)
				claw.Parent = bar
			end
		else
			warn(("[RigBuilder] unknown prop '%s'"):format(tostring(name)))
		end
	end
	return result
end

-- Block figure used when the R15 rig cannot be created.
local function buildFallbackRig(body): Model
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
		RigBuilder.Attach(part, root, offset, model)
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

-- Returns the model and whether it is a real (animatable) R15 rig. Yields.
function RigBuilder.Build(id: string, body): (Model, boolean)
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
		-- the default rig ships with player scripts (Animate etc.) that do nothing here
		for _, descendant in result:GetDescendants() do
			if descendant:IsA("BaseScript") then
				descendant:Destroy()
			end
		end
		return result, true
	end
	warn(("[RigBuilder] could not build an R15 rig for %s (%s); using a block figure"):format(id, tostring(result)))
	return buildFallbackRig(body), false
end

-- Plays the idle animation and the walk animation while the humanoid moves.
-- `normalSpeed`: the walk speed at which the walk animation plays at 1x (default 12).
-- Connections are added to `trove` (Shared/Modules/Trove).
function RigBuilder.StartAnimations(humanoid: Humanoid, trove, normalSpeed: number?)
	local animator = humanoid:FindFirstChildOfClass("Animator")
	if not animator then
		animator = Instance.new("Animator")
		animator.Parent = humanoid
	end
	local function load(id: string, priority: Enum.AnimationPriority): AnimationTrack?
		local animation = Instance.new("Animation")
		animation.AnimationId = id
		local ok, track = pcall(function()
			return (animator :: Animator):LoadAnimation(animation)
		end)
		if not ok then
			warn(("[RigBuilder] animation %s failed to load: %s"):format(id, tostring(track)))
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
		local base = normalSpeed or 12
		trove:Connect(humanoid.Running, function(speed: number)
			if speed > 0.5 then
				if not walk.IsPlaying then
					walk:Play(0.2)
				end
				walk:AdjustSpeed(math.clamp(speed / base, 0.5, 1.6))
			elseif walk.IsPlaying then
				walk:Stop(0.25)
			end
		end)
	end
end

return RigBuilder
