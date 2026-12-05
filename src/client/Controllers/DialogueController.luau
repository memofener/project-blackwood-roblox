--[[
	DialogueController
	Shows conversations run by the server (DialogueService) and sends the player's input:

	  continue   E / Space / Enter / gamepad A / tap   -> DialogueContinue(token)
	             (the first press only finishes the typewriter)
	  choose     1-4, click / tap, or gamepad selection -> DialogueChoose(token, index)

	The token identifies the conversation, so a late click can never affect another one.
	While a conversation is open, gameplay, movement and prompts are blocked and the cursor
	is free (ClientState reason "Dialogue").
]]

local ContextActionService = game:GetService("ContextActionService")
local GuiService = game:GetService("GuiService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Localization = require(Shared.Localization)

local Client = script.Parent.Parent
local NetClient = require(Client.Net.NetClient)
local ClientState = require(Client.Modules.ClientState)
local DialogueBox = require(Client.UI.DialogueBox)

local AudioController = require(script.Parent.AudioController)
local InputController = require(script.Parent.InputController)
local UIController = require(script.Parent.UIController)

local DialogueController = {}

local CONTINUE_ACTION = "Blackwood_DialogueContinue"
local CHOICE_ACTION = "Blackwood_DialogueChoice"
local DIALOGUE_BLOCKS = { "Gameplay", "Movement", "Prompts", "Cursor" }
local CHOICE_KEYS = {
	[Enum.KeyCode.One] = 1,
	[Enum.KeyCode.Two] = 2,
	[Enum.KeyCode.Three] = 3,
	[Enum.KeyCode.Four] = 4,
}

local box = nil
local current = nil -- last payload
local renderConnection: RBXScriptConnection? = nil

local function hasChoices(): boolean
	return current ~= nil and #(current.Choices or {}) > 0
end

local function continueLine()
	if not current or hasChoices() then
		return
	end
	if box:IsTyping() then
		box:FinishTyping()
		return
	end
	NetClient.Fire("DialogueContinue", current.Token)
end

local function choose(index: number)
	if not current or current.MyVote ~= nil then
		return
	end
	for _, choice in current.Choices or {} do
		if choice.Index == index then
			box:FinishTyping()
			NetClient.Fire("DialogueChoose", current.Token, index)
			return
		end
	end
end

local function bindInput()
	ContextActionService:UnbindAction(CONTINUE_ACTION)
	ContextActionService:UnbindAction(CHOICE_ACTION)
	if not current then
		return
	end
	if hasChoices() then
		ContextActionService:BindActionAtPriority(CHOICE_ACTION, function(_, state, input)
			if state == Enum.UserInputState.Begin then
				local index = CHOICE_KEYS[input.KeyCode]
				if index then
					choose(index)
				end
			end
			return Enum.ContextActionResult.Sink
		end, false, Enum.ContextActionPriority.High.Value, Enum.KeyCode.One, Enum.KeyCode.Two,
			Enum.KeyCode.Three, Enum.KeyCode.Four)
	else
		ContextActionService:BindActionAtPriority(CONTINUE_ACTION, function(_, state)
			if state == Enum.UserInputState.Begin then
				continueLine()
			end
			return Enum.ContextActionResult.Sink
		end, false, Enum.ContextActionPriority.High.Value, Enum.KeyCode.E, Enum.KeyCode.Space,
			Enum.KeyCode.Return, Enum.KeyCode.ButtonA)
	end
end

local function close()
	if not current then
		return
	end
	current = nil
	box:Hide()
	bindInput()
	ClientState.Set("Dialogue", nil, false)
	if renderConnection then
		renderConnection:Disconnect()
		renderConnection = nil
	end
	local selected = GuiService.SelectedObject
	if selected and selected:IsDescendantOf(box.Frame) then
		GuiService.SelectedObject = nil
	end
end

local function onUpdate(payload)
	if type(payload) ~= "table" or type(payload.Token) ~= "number" then
		return
	end
	if payload.Ended then
		if current and current.Token == payload.Token then
			close()
		end
		return
	end
	if type(payload.Text) ~= "string" then
		return
	end
	local newLine = current == nil or current.Token ~= payload.Token or current.NodeId ~= payload.NodeId
	local hadChoices = hasChoices()
	current = payload
	box:Show(payload, InputController.GetInputType())
	ClientState.Set("Dialogue", DIALOGUE_BLOCKS, true)
	if newLine then
		AudioController.Play("DialogueBlip")
	end
	if newLine or hadChoices ~= hasChoices() then
		bindInput()
	end
	if hasChoices() and payload.MyVote == nil and InputController.GetInputType() == "Gamepad" then
		GuiService.SelectedObject = box:GetFirstChoice()
	end
	if not renderConnection then
		renderConnection = RunService.RenderStepped:Connect(function()
			box:Update()
		end)
	end
end

function DialogueController.Start()
	local gui = UIController.CreateScreen("BlackwoodDialogue", 7)
	box = DialogueBox.new(gui, { Choose = choose })

	-- tapping the panel continues (touch and mouse)
	box.Frame.InputBegan:Connect(function(input)
		local kind = input.UserInputType
		if kind == Enum.UserInputType.Touch or kind == Enum.UserInputType.MouseButton1 then
			continueLine()
		end
	end)

	NetClient.On("DialogueUpdate", onUpdate)
	InputController.InputTypeChanged:Connect(function(kind)
		if box and current then
			box:RefreshHint(kind)
		end
	end)
	Localization.LanguageChanged:Connect(function()
		if current then
			box:Show(current, InputController.GetInputType())
		end
	end)
end

return DialogueController
