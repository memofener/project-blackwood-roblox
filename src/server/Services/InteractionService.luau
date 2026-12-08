--[[
	InteractionService
	Turns every instance tagged "Interactable" into something players can use.

	For each tagged BasePart (or Model with a PrimaryPart) the server creates a
	ProximityPrompt (Style = Custom; the client draws Blackwood's own prompt UI). When a
	prompt fires, the server validates it before dispatching to a handler module from
	server/Interactions, chosen by the instance's "InteractionType" attribute:

	  - the player has a living character and is not downed
	  - the player is actually within range (+ latency tolerance)
	  - per-player cooldown
	  - the instance is not already busy (e.g. a door mid-swing)

	Prompt texts are localization keys (or proper names); the client translates them.

	Handler module contract (see server/Interactions/*.luau):
	  ActionText: string                     default prompt verb (localization key)
	  HoldDuration: number?                  seconds to hold (default 0)
	  Setup(instance, prompt)?               called once when the prompt is created
	  Interact(player, instance, prompt)     does the work (may yield)
]]

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Constants = require(Shared.Constants)
local InteractionConfig = require(Shared.Config.Interaction)

local PlayerService = require(script.Parent.PlayerService)

local Attr = Constants.Attributes
local PROMPT_NAME = "InteractionPrompt"

local InteractionService = {}

local handlers: { [string]: any } = {}
local prompts: { [Instance]: ProximityPrompt } = {}
local busy: { [Instance]: boolean } = {}
local lastInteraction: { [Player]: number } = {}

local function resolvePart(instance: Instance): BasePart?
	if instance:IsA("BasePart") then
		return instance
	elseif instance:IsA("Model") then
		return instance.PrimaryPart
	end
	return nil
end

local function onTriggered(player: Player, instance: Instance, prompt: ProximityPrompt, handler)
	local _, _, root = PlayerService.GetAliveCharacter(player)
	local part = resolvePart(instance)
	if not root or not part or instance.Parent == nil then
		return
	end
	if player:GetAttribute(Attr.Downed) == true then
		return -- downed players cannot use anything (their client hides prompts too)
	end

	local maxDistance = prompt.MaxActivationDistance + InteractionConfig.DistanceTolerance
		+ part.Size.Magnitude * 0.5
	if (root.Position - part.Position).Magnitude > maxDistance then
		return
	end

	local now = os.clock()
	if now - (lastInteraction[player] or 0) < InteractionConfig.PlayerCooldown then
		return
	end
	lastInteraction[player] = now

	if busy[instance] then
		return
	end
	busy[instance] = true
	local ok, err = pcall(handler.Interact, player, instance, prompt)
	busy[instance] = nil
	if not ok then
		warn(("[InteractionService] %s handler failed on %s: %s")
			:format(tostring(instance:GetAttribute(Attr.InteractionType)), instance:GetFullName(), tostring(err)))
	end
end

local function setup(instance: Instance)
	if prompts[instance] then
		return
	end
	local typeName = instance:GetAttribute(Attr.InteractionType)
	local handler = typeName and handlers[typeName]
	if not handler then
		warn(("[InteractionService] %s has unknown InteractionType '%s'")
			:format(instance:GetFullName(), tostring(typeName)))
		return
	end
	local part = resolvePart(instance)
	if not part then
		warn(("[InteractionService] %s needs to be a BasePart or a Model with PrimaryPart")
			:format(instance:GetFullName()))
		return
	end

	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = PROMPT_NAME
	prompt.Style = Enum.ProximityPromptStyle.Custom
	prompt.ActionText = instance:GetAttribute(Attr.ActionText) or handler.ActionText or "prompt.use"
	prompt.ObjectText = instance:GetAttribute(Attr.ObjectText) or ""
	prompt.HoldDuration = instance:GetAttribute(Attr.HoldDuration) or handler.HoldDuration or 0
	prompt.MaxActivationDistance = InteractionConfig.MaxActivationDistance
	prompt.RequiresLineOfSight = InteractionConfig.RequiresLineOfSight
	prompt.KeyboardKeyCode = InteractionConfig.KeyboardKey
	prompt.GamepadKeyCode = InteractionConfig.GamepadKey
	prompt.ClickablePrompt = true

	if handler.Setup then
		handler.Setup(instance, prompt)
	end
	prompt.Parent = part
	prompts[instance] = prompt

	prompt.Triggered:Connect(function(player)
		onTriggered(player, instance, prompt, handler)
	end)
end

local function teardown(instance: Instance)
	local prompt = prompts[instance]
	prompts[instance] = nil
	busy[instance] = nil
	if prompt then
		prompt:Destroy()
	end
end

function InteractionService.Init()
	local folder = script.Parent.Parent:WaitForChild("Interactions")
	for _, module in folder:GetChildren() do
		if module:IsA("ModuleScript") then
			handlers[module.Name] = require(module)
		end
	end
	Players.PlayerRemoving:Connect(function(player)
		lastInteraction[player] = nil
	end)
end

function InteractionService.Start()
	CollectionService:GetInstanceAddedSignal(Constants.Tags.Interactable):Connect(setup)
	CollectionService:GetInstanceRemovedSignal(Constants.Tags.Interactable):Connect(teardown)
	for _, instance in CollectionService:GetTagged(Constants.Tags.Interactable) do
		task.spawn(setup, instance)
	end
end

return InteractionService
