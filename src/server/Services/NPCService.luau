--[[
	NPCService
	Spawns and drives the story characters (Data/NPCs). NPCs are server-owned: they walk,
	face people and animate on the server, and Roblox replicates that to every client, so
	all players always see the same NPC in the same place.

	Body, props and animations come from server/Modules/RigBuilder (shared with the
	enemies): an R15 rig from a HumanoidDescription, or a block figure if that fails, so
	the story never blocks on an NPC.

	Talking: NPC models carry the Interactable tag with InteractionType "Talk". The prompt
	is only enabled while the NPC has a DialogueId (SetDialogue).

	  NPCService.Spawn("arthur", feetCFrame)
	  NPCService.WalkTo("arthur", { Vector3.new(...), ... })   -- yields
	  NPCService.FaceTowards("arthur", somePosition)
	  NPCService.SetDialogue("arthur", "arthur_intro")
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Constants = require(Shared.Constants)
local NPCs = require(Shared.Data.NPCs)
local Trove = require(Shared.Modules.Trove)

local RigBuilder = require(script.Parent.Parent.Modules.RigBuilder)
local SessionService = require(script.Parent.SessionService)

local Attr = Constants.Attributes
local Tags = Constants.Tags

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

	local model, animated = RigBuilder.Build(npcId, definition.Body)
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
	npc.Flashlight = RigBuilder.AddProps(model, definition.Props or {}).Flashlight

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
		RigBuilder.StartAnimations(humanoid, npc.Cleanup)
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
