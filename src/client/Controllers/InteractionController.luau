--[[
	InteractionController
	Draws Blackwood's own prompt UI for the server's ProximityPrompts (Style = Custom).

	ProximityPromptService decides WHICH prompt is shown (distance, line of sight, one per
	key) and still handles the keyboard / gamepad key. This controller only renders the
	prompt and forwards touch / click presses with InputHoldBegin / InputHoldEnd.
	Whether anything happens is decided by the server (InteractionService).
	Prompt texts are localization keys or proper names (Localization.Resolve).
]]

local ProximityPromptService = game:GetService("ProximityPromptService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Constants = require(Shared.Constants)
local Localization = require(Shared.Localization)

local Client = script.Parent.Parent
local ClientState = require(Client.Modules.ClientState)
local Theme = require(Client.UI.Theme)
local Create = require(Client.UI.Create)

local InteractionController = {}

local Attr = Constants.Attributes
local Colors = Theme.Colors

local player = Players.LocalPlayer
local active: { [ProximityPrompt]: { Gui: BillboardGui, Cleanup: () -> () } } = {}

local function keyLabel(prompt: ProximityPrompt, inputType: Enum.ProximityPromptInputType): string
	if inputType == Enum.ProximityPromptInputType.Touch then
		return Localization.T("prompt.tap")
	elseif inputType == Enum.ProximityPromptInputType.Gamepad then
		return (prompt.GamepadKeyCode.Name:gsub("^Button", ""))
	end
	local text = UserInputService:GetStringForKeyCode(prompt.KeyboardKeyCode)
	return if text and text ~= "" then text else prompt.KeyboardKeyCode.Name
end

local function adorneeFor(prompt: ProximityPrompt): Instance?
	local parent = prompt.Parent
	if parent and (parent:IsA("BasePart") or parent:IsA("Attachment")) then
		return parent
	end
	if parent and parent:IsA("Model") then
		return parent.PrimaryPart
	end
	return nil
end

local function createPrompt(prompt: ProximityPrompt, inputType: Enum.ProximityPromptInputType)
	local connections: { any } = {}
	local gui = Create.new("BillboardGui", {
		Name = "BlackwoodPrompt",
		Adornee = adorneeFor(prompt),
		AlwaysOnTop = true,
		Active = true,
		ResetOnSpawn = false,
		LightInfluence = 0,
		Size = UDim2.fromOffset(260, 58),
		SizeOffset = Vector2.new(0.4, 0),
		ClipsDescendants = false,
	})
	local holder = Create.new("Frame", {
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		Parent = gui,
	})
	local button = Create.new("TextButton", {
		Name = "Press",
		Text = "",
		AutoButtonColor = false,
		BackgroundTransparency = 1,
		Size = UDim2.fromScale(1, 1),
		Parent = holder,
	})
	local key = Create.new("Frame", {
		Name = "Key",
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.new(0, 4, 0.5, 0),
		Size = UDim2.fromOffset(42, 42),
		BackgroundColor3 = Colors.Panel,
		BackgroundTransparency = 0.1,
		Parent = holder,
	}, { Create.Corner(UDim.new(0, 8)), Create.Stroke(Colors.Text, 1.5, 0.3) })
	local keyText = Create.Text({
		Text = keyLabel(prompt, inputType),
		Font = Theme.Fonts.Heading,
		TextSize = if inputType == Enum.ProximityPromptInputType.Touch then 12 else 18,
		TextXAlignment = Enum.TextXAlignment.Center,
		Size = UDim2.fromScale(1, 1),
		Parent = key,
	})
	local progress = Create.new("Frame", {
		Name = "Progress",
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.fromScale(0, 1),
		Size = UDim2.fromScale(0, 0.1),
		BackgroundColor3 = Colors.Accent,
		BorderSizePixel = 0,
		Parent = key,
	})
	local objectText = Create.Text({
		Name = "Object",
		Font = Theme.Fonts.Small,
		TextSize = Theme.TextSize.Small,
		TextColor3 = Colors.TextMuted,
		Position = UDim2.fromOffset(56, 6),
		Size = UDim2.new(1, -56, 0, 16),
		TextWrapped = false,
		TextTruncate = Enum.TextTruncate.AtEnd,
		TextStrokeTransparency = 0.6,
		Parent = holder,
	})
	local actionText = Create.Text({
		Name = "Action",
		Font = Theme.Fonts.Heading,
		TextSize = Theme.TextSize.Body + 2,
		Position = UDim2.fromOffset(56, 22),
		Size = UDim2.new(1, -56, 0, 26),
		TextWrapped = false,
		TextTruncate = Enum.TextTruncate.AtEnd,
		TextStrokeTransparency = 0.5,
		Parent = holder,
	})

	local function refresh()
		local target = prompt.Parent
		local locked = target ~= nil and target:GetAttribute(Attr.Locked) == true
		local object = Localization.Resolve(prompt.ObjectText)
		objectText.Text = if locked then Localization.T("prompt.locked_suffix", { object = object }) else object
		actionText.Text = Localization.Resolve(prompt.ActionText)
		actionText.TextColor3 = if locked then Colors.TextMuted else Colors.Text
	end
	refresh()
	table.insert(connections, prompt:GetPropertyChangedSignal("ActionText"):Connect(refresh))
	table.insert(connections, prompt:GetPropertyChangedSignal("ObjectText"):Connect(refresh))
	table.insert(connections, Localization.LanguageChanged:Connect(refresh))
	if prompt.Parent then
		table.insert(connections, prompt.Parent:GetAttributeChangedSignal(Attr.Locked):Connect(refresh))
	end

	-- hold progress
	local progressTween: Tween? = nil
	table.insert(connections, prompt.PromptButtonHoldBegan:Connect(function()
		if prompt.HoldDuration > 0 then
			progress.Size = UDim2.fromScale(0, 0.1)
			progressTween = TweenService:Create(progress, TweenInfo.new(prompt.HoldDuration, Enum.EasingStyle.Linear),
				{ Size = UDim2.fromScale(1, 0.1) })
			progressTween:Play()
		end
	end))
	table.insert(connections, prompt.PromptButtonHoldEnded:Connect(function()
		if progressTween then
			progressTween:Cancel()
		end
		progress.Size = UDim2.fromScale(0, 0.1)
	end))
	table.insert(connections, prompt.Triggered:Connect(function()
		key.BackgroundColor3 = Colors.Accent
		keyText.TextColor3 = Colors.Background
		TweenService:Create(key, TweenInfo.new(0.35), { BackgroundColor3 = Colors.Panel }):Play()
		TweenService:Create(keyText, TweenInfo.new(0.35), { TextColor3 = Colors.Text }):Play()
	end))

	-- touch / mouse presses
	local pressing = false
	table.insert(connections, button.InputBegan:Connect(function(input)
		local kind = input.UserInputType
		if (kind == Enum.UserInputType.Touch or kind == Enum.UserInputType.MouseButton1)
			and input.UserInputState ~= Enum.UserInputState.Change then
			pressing = true
			prompt:InputHoldBegin()
		end
	end))
	table.insert(connections, button.InputEnded:Connect(function(input)
		local kind = input.UserInputType
		if pressing and (kind == Enum.UserInputType.Touch or kind == Enum.UserInputType.MouseButton1) then
			pressing = false
			prompt:InputHoldEnd()
		end
	end))

	gui.Parent = player:WaitForChild("PlayerGui")

	local function cleanup()
		for _, connection in connections do
			connection:Disconnect()
		end
		if pressing then
			pressing = false
			prompt:InputHoldEnd()
		end
		gui:Destroy()
	end
	return gui, cleanup
end

local function onShown(prompt: ProximityPrompt, inputType: Enum.ProximityPromptInputType)
	if prompt.Style ~= Enum.ProximityPromptStyle.Custom then
		return
	end
	local existing = active[prompt]
	if existing then
		existing.Cleanup()
	end
	local gui, cleanup = createPrompt(prompt, inputType)
	active[prompt] = { Gui = gui, Cleanup = cleanup }
end

local function onHidden(prompt: ProximityPrompt)
	local entry = active[prompt]
	if entry then
		active[prompt] = nil
		entry.Cleanup()
	end
end

function InteractionController.Start()
	-- Hides every prompt while something blocks them (menus, documents, cutscenes,
	-- dialogue: ClientState "Prompts"); this also stops E from interacting.
	ProximityPromptService.Enabled = not ClientState.IsBlocked("Prompts")
	ClientState.Changed:Connect(function(kind, blocked)
		if kind == "Prompts" then
			ProximityPromptService.Enabled = not blocked
		end
	end)
	ProximityPromptService.PromptShown:Connect(onShown)
	ProximityPromptService.PromptHidden:Connect(onHidden)
end

return InteractionController
