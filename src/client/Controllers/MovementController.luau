--[[
	MovementController
	Sprint (hold), crouch (toggle) and jump stamina, with client-side prediction.

	Flow (server-authoritative):
	  1. Input changes the DESIRED mode. If it differs, the client applies the new
	     WalkSpeed immediately (responsiveness) and sends RequestMovementState(mode).
	  2. MovementService validates it (stamina!) and publishes the result as the player's
	     "MovementState" attribute, also setting the authoritative WalkSpeed.
	  3. If the server does not confirm in time, the prediction is dropped and the
	     server's mode is restored; the rejected mode is not re-requested until the input
	     changes or a short back-off passes, so a refused sprint cannot spam the server.

	Stamina itself is never computed here for gameplay: the HUD shows the server value.

	While the player is downed (Player.Downed) the server sets the mode "Downed" (crawl):
	nothing is requested or predicted and jumping is off. Combat slows the character via
	the character's SpeedMultiplier attribute (blocking, attacking), applied on top.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Constants = require(Shared.Constants)
local CombatConfig = require(Shared.Config.Combat)
local MovementConfig = require(Shared.Config.Movement)
local Signal = require(Shared.Modules.Signal)

local Client = script.Parent.Parent
local NetClient = require(Client.Net.NetClient)
local ClientState = require(Client.Modules.ClientState)
local InputController = require(script.Parent.InputController)

local MovementController = {}

MovementController.ModeChanged = Signal.new() -- (mode)

local Attr = Constants.Attributes
local States = Constants.MovementStates
local Stamina = MovementConfig.Stamina

local SPEEDS = {
	[States.Walk] = MovementConfig.WalkSpeed,
	[States.Sprint] = MovementConfig.SprintSpeed,
	[States.Crouch] = MovementConfig.CrouchSpeed,
	[States.Downed] = CombatConfig.Downed.CrawlSpeed,
}

local player = Players.LocalPlayer
local humanoid: Humanoid? = nil
local rootPart: BasePart? = nil

local sprintHeld = false
local crouchToggled = false
local predicted: string? = nil
local predictedAt = 0
local rejected: string? = nil
local rejectedAt = 0
local RETRY_REJECTED_AFTER = 1.5 -- seconds before a refused mode may be requested again
local lastMode = States.Walk

local function isDowned(): boolean
	return player:GetAttribute(Attr.Downed) == true
end

local function serverMode(): string
	local mode = player:GetAttribute(Attr.MovementState)
	return if type(mode) == "string" and SPEEDS[mode] then mode else States.Walk
end

function MovementController.GetMode(): string
	return predicted or serverMode()
end

function MovementController.IsMoving(): boolean
	if not rootPart then
		return false
	end
	local velocity = rootPart.AssemblyLinearVelocity
	return Vector3.new(velocity.X, 0, velocity.Z).Magnitude > MovementConfig.MovingSpeedThreshold
end

local function stamina(): number
	local value = player:GetAttribute(Attr.Stamina)
	return if type(value) == "number" then value else Stamina.Max
end

local function canSprint(): boolean
	if player:GetAttribute(Attr.Exhausted) == true then
		return false
	end
	local current = stamina()
	return current >= Stamina.MinToStartSprint or (MovementController.GetMode() == States.Sprint and current > 0)
end

local function desiredMode(): string
	if sprintHeld and canSprint() then
		return States.Sprint
	end
	if crouchToggled then
		return States.Crouch
	end
	return States.Walk
end

local function speedMultiplier(): number
	local character = player.Character
	local value = if character then character:GetAttribute(Attr.SpeedMultiplier) else nil
	return if type(value) == "number" then value else 1
end

local function applySpeed(mode: string)
	if humanoid then
		humanoid.WalkSpeed = SPEEDS[mode] * speedMultiplier()
	end
end

local function publishMode()
	local mode = MovementController.GetMode()
	applySpeed(mode)
	if mode ~= lastMode then
		lastMode = mode
		MovementController.ModeChanged:Fire(mode)
	end
end

local function update()
	if isDowned() then
		predicted = nil
		publishMode()
		return
	end
	local desired = desiredMode()
	if desired == MovementController.GetMode() then
		return
	end
	if desired == rejected and os.clock() - rejectedAt < RETRY_REJECTED_AFTER then
		return
	end
	predicted = desired
	predictedAt = os.clock()
	NetClient.Fire("RequestMovementState", desired)
	publishMode()
end

local function predictionTimeout(): number
	local ok, ping = pcall(function()
		return player:GetNetworkPing()
	end)
	return math.max(0.5, (if ok and type(ping) == "number" then ping else 0.1) * 2 + 0.3)
end

local function onServerState()
	local mode = serverMode()
	if predicted == mode then
		predicted = nil
	end
	rejected = nil
	publishMode()
	update()
end

local function refreshJumpAllowed()
	if humanoid then
		humanoid:SetStateEnabled(Enum.HumanoidStateType.Jumping, stamina() >= Stamina.JumpCost and not isDowned())
	end
end

local function onCharacter(character: Model)
	humanoid = character:WaitForChild("Humanoid", 10) :: Humanoid?
	rootPart = character:WaitForChild("HumanoidRootPart", 10) :: BasePart?
	predicted = nil
	rejected = nil
	crouchToggled = false
	if not humanoid then
		return
	end
	local current = humanoid
	current.StateChanged:Connect(function(_, newState)
		if newState == Enum.HumanoidStateType.Jumping then
			NetClient.Fire("ReportJump")
		end
	end)
	character:GetAttributeChangedSignal(Attr.SpeedMultiplier):Connect(function()
		applySpeed(MovementController.GetMode())
	end)
	refreshJumpAllowed()
	publishMode()
	update()
end

-- Walking and jumping come from Roblox's PlayerModule; it is switched off while the
-- main menu, a cutscene, a dialogue or a menu blocks movement (ClientState "Movement").
local function watchControls()
	local playerScripts = player:WaitForChild("PlayerScripts")
	local module = playerScripts:WaitForChild("PlayerModule", 30)
	if not module then
		warn("[Movement] PlayerModule not found; movement cannot be blocked during menus")
		return
	end
	local ok, controls = pcall(function()
		return (require(module :: ModuleScript) :: any):GetControls()
	end)
	if not ok or not controls then
		warn("[Movement] could not access PlayerModule controls:", controls)
		return
	end
	local function apply()
		if ClientState.IsBlocked("Movement") then
			-- Disable() also stops the character with Player:Move, which warns while there
			-- is no character (main menu); CharacterAdded below applies the block later.
			if player.Character then
				controls:Disable()
			end
		else
			controls:Enable()
		end
	end
	ClientState.Changed:Connect(function(kind)
		if kind == "Movement" then
			apply()
		end
	end)
	player.CharacterAdded:Connect(function()
		task.defer(apply) -- after the PlayerModule has picked up the new character
	end)
	apply()
end

function MovementController.Start()
	task.spawn(watchControls)
	InputController.Bind("Sprint", function(state)
		sprintHeld = state == Enum.UserInputState.Begin
		if sprintHeld then
			crouchToggled = false -- sprinting stands you up
		end
		rejected = nil
		update()
	end)
	InputController.Bind("Crouch", function(state)
		if state == Enum.UserInputState.Begin then
			crouchToggled = not crouchToggled
			rejected = nil
			update()
		end
	end)

	player:GetAttributeChangedSignal(Attr.MovementState):Connect(onServerState)
	player:GetAttributeChangedSignal(Attr.Stamina):Connect(function()
		refreshJumpAllowed()
		update()
	end)
	player:GetAttributeChangedSignal(Attr.Exhausted):Connect(function()
		rejected = nil
		update()
	end)
	player:GetAttributeChangedSignal(Attr.Downed):Connect(function()
		rejected = nil
		crouchToggled = false
		refreshJumpAllowed()
		update()
	end)

	RunService.Heartbeat:Connect(function()
		if predicted and os.clock() - predictedAt > predictionTimeout() then
			rejected = predicted
			rejectedAt = os.clock()
			predicted = nil
			publishMode()
		end
	end)

	player.CharacterAdded:Connect(onCharacter)
	if player.Character then
		task.spawn(onCharacter, player.Character)
	end
end

return MovementController
