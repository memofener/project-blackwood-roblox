--[[
	SecurityCameraController
	Turns the Blackwood Research camera heads and colours their lamps (Phase 8a). Purely
	visual: SecurityCameraService on the server decides what a camera sees.

	The direction comes from SecurityCameraMath.Yaw of the server time
	(workspace:GetServerTimeNow), the same formula the server uses, so the head points
	where the server looks without any network traffic. The lamp colour follows the
	model's CameraState attribute (Config/Security Colors); in Alarm it flashes.

	The server builds "Head" and "Lamp" at the camera's base yaw: their offsets from that
	base orientation are taken once, and every frame the parts are placed at the same
	offsets from the current orientation (a local CFrame change on anchored parts).
	Cameras further away than UPDATE_DISTANCE are not turned. With StreamingEnabled a camera
	model appears and disappears as a whole (ModelStreamingMode Atomic); the tag signals
	register and drop it.
]]

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Constants = require(Shared.Constants)
local SecurityConfig = require(Shared.Config.Security)
local SecurityCameraMath = require(Shared.Modules.SecurityCameraMath)

local SecurityCameraController = {}

local Attr = Constants.Attributes
local UPDATE_DISTANCE = 320
local ALARM_FLASH_PERIOD = 0.5

type Camera = {
	Model: Model,
	Pivot: Vector3,
	Head: BasePart,
	Lamp: BasePart,
	HeadOffset: CFrame,
	LampOffset: CFrame,
}

local cameras: { [Model]: Camera } = {}

local function attribute(model: Model, name: string): number
	local value = model:GetAttribute(name)
	return if type(value) == "number" then value else 0
end

local function orientation(pivot: Vector3, yaw: number, pitch: number): CFrame
	return CFrame.new(pivot) * CFrame.Angles(0, math.rad(yaw), 0) * CFrame.Angles(math.rad(pitch), 0, 0)
end

local function register(instance: Instance)
	if not instance:IsA("Model") or cameras[instance] then
		return
	end
	local model = instance :: Model
	-- the models stream atomically (Layout/ResearchSite), so the parts are normally there
	local head = model:FindFirstChild("Head") or model:WaitForChild("Head", 5)
	local lamp = model:FindFirstChild("Lamp") or model:WaitForChild("Lamp", 5)
	if not (head and head:IsA("BasePart") and lamp and lamp:IsA("BasePart")) then
		warn(("[SecurityCameraController] %s has no Head/Lamp part"):format(model:GetFullName()))
		return
	end
	if model.Parent == nil then
		return -- removed while waiting
	end
	local pivot = model:GetPivot().Position
	local base = orientation(pivot, attribute(model, Attr.CameraYaw), attribute(model, Attr.CameraPitch))
	cameras[model] = {
		Model = model,
		Pivot = pivot,
		Head = head,
		Lamp = lamp,
		HeadOffset = base:ToObjectSpace(head.CFrame),
		LampOffset = base:ToObjectSpace(lamp.CFrame),
	}
end

local function lampColor(state: string, clock: number): Color3
	local colors = SecurityConfig.Colors
	if state == "Alarm" then
		return if (clock % ALARM_FLASH_PERIOD) < ALARM_FLASH_PERIOD / 2 then colors.Alarm else colors.Off
	end
	return colors[state] or colors.Off
end

local function update()
	local view = workspace.CurrentCamera
	if not view then
		return
	end
	local eye = view.CFrame.Position
	local serverNow = workspace:GetServerTimeNow()
	local clock = os.clock()
	for model, camera in cameras do
		if model.Parent == nil then
			cameras[model] = nil
			continue
		end
		if (camera.Pivot - eye).Magnitude > UPDATE_DISTANCE then
			continue
		end
		local yaw = SecurityCameraMath.Yaw(attribute(model, Attr.CameraYaw), attribute(model, Attr.CameraSweep),
			attribute(model, Attr.CameraPeriod), attribute(model, Attr.CameraPhase), serverNow)
		local cf = orientation(camera.Pivot, yaw, attribute(model, Attr.CameraPitch))
		camera.Head.CFrame = cf * camera.HeadOffset
		camera.Lamp.CFrame = cf * camera.LampOffset
		local state = model:GetAttribute(Attr.CameraState)
		local color = lampColor(if type(state) == "string" then state else "Off", clock)
		if camera.Lamp.Color ~= color then
			camera.Lamp.Color = color
		end
	end
end

function SecurityCameraController.Init() end

function SecurityCameraController.Start()
	local tag = Constants.Tags.SecurityCamera
	CollectionService:GetInstanceAddedSignal(tag):Connect(function(instance)
		task.spawn(register, instance)
	end)
	CollectionService:GetInstanceRemovedSignal(tag):Connect(function(instance)
		cameras[instance :: Model] = nil
	end)
	for _, instance in CollectionService:GetTagged(tag) do
		task.spawn(register, instance)
	end
	RunService.RenderStepped:Connect(update)
end

return SecurityCameraController
