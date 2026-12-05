--[[
	DialogueBox
	Conversation panel at the bottom of the screen: speaker, the line (typewriter), the
	choices with live party votes, a timer bar and a hint line. Display only:
	DialogueController feeds it the server's DialogueUpdate payloads.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Localization = require(ReplicatedStorage:WaitForChild("Shared").Localization)

local UI = script.Parent
local Theme = require(UI.Theme)
local Create = require(UI.Create)
local Button = require(UI.Components.Button)

local DialogueBox = {}
DialogueBox.__index = DialogueBox

local Colors = Theme.Colors
local TYPE_SPEED = 48 -- characters per second

--[[
	callbacks = { Choose(index) }
]]
function DialogueBox.new(root: Instance, callbacks)
	local self = setmetatable({}, DialogueBox)
	self.Callbacks = callbacks
	self.TypeStart = 0
	self.TypeLength = 0
	self.Payload = nil
	self.ChoiceButtons = {}

	self.Frame = Create.Panel({
		Name = "Dialogue",
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -28),
		Size = UDim2.new(0, 780, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundTransparency = 0.12,
		Visible = false,
		Parent = root,
	})
	Create.Padding(16, 22).Parent = self.Frame
	Create.List(8).Parent = self.Frame

	self.Speaker = Create.Text({
		Text = "",
		Font = Theme.Fonts.Heading,
		TextSize = Theme.TextSize.Body,
		TextColor3 = Colors.Accent,
		Size = UDim2.new(1, 0, 0, 20),
		LayoutOrder = 1,
		Parent = self.Frame,
	})
	self.Line = Create.Text({
		Text = "",
		Font = Theme.Fonts.Body,
		TextSize = Theme.TextSize.Body + 2,
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		LayoutOrder = 2,
		Parent = self.Frame,
	})
	self.Choices = Create.new("Frame", {
		Name = "Choices",
		BackgroundTransparency = 1,
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		LayoutOrder = 3,
		Parent = self.Frame,
	}, { Create.List(6) })

	local timerTrack = Create.new("Frame", {
		Name = "Timer",
		Size = UDim2.new(1, 0, 0, 3),
		BackgroundColor3 = Colors.Background,
		BorderSizePixel = 0,
		LayoutOrder = 4,
		Parent = self.Frame,
	})
	self.TimerFill = Create.new("Frame", {
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Colors.Accent,
		BorderSizePixel = 0,
		Parent = timerTrack,
	})
	self.TimerTrack = timerTrack

	self.Hint = Create.Text({
		Text = "",
		TextSize = Theme.TextSize.Small,
		TextColor3 = Colors.TextMuted,
		TextXAlignment = Enum.TextXAlignment.Right,
		Size = UDim2.new(1, 0, 0, 16),
		LayoutOrder = 5,
		Parent = self.Frame,
	})
	return self
end

function DialogueBox:IsTyping(): boolean
	return os.clock() - self.TypeStart < self.TypeLength / TYPE_SPEED
end

function DialogueBox:FinishTyping()
	self.TypeStart = -math.huge
end

function DialogueBox:GetFirstChoice(): GuiObject?
	return self.ChoiceButtons[1]
end

-- payload: the server's DialogueUpdate; inputType: "KeyboardMouse" | "Gamepad" | "Touch"
function DialogueBox:Show(payload, inputType: string)
	local previous = self.Payload
	local newLine = previous == nil or previous.Token ~= payload.Token or previous.NodeId ~= payload.NodeId
	self.Payload = payload
	self.ReceivedAt = if newLine or not self.ReceivedAt then workspace:GetServerTimeNow() else self.ReceivedAt
	self.Frame.Visible = true

	self.Speaker.Visible = payload.Speaker ~= nil
	self.Speaker.Text = if payload.Speaker then Localization.T(payload.Speaker) else ""
	local text = Localization.T(payload.Text)
	self.Line.Text = text
	if newLine then
		self.TypeStart = os.clock()
		self.TypeLength = utf8.len(text) or #text
	end

	-- choices (rebuilt on every update: votes change)
	for _, button in self.ChoiceButtons do
		button:Destroy()
	end
	table.clear(self.ChoiceButtons)
	local party = payload.Mode == "Party"
	for _, choice in payload.Choices or {} do
		local label = ("%d.  %s"):format(choice.Index, Localization.T(choice.Text))
		if party and choice.Votes > 0 then
			label ..= "   " .. Localization.T("dialogue.votes", { votes = choice.Votes })
		end
		if payload.MyVote == choice.Index then
			label = "✓ " .. label
		end
		local button = Button.new(self.Choices, label, function()
			self.Callbacks.Choose(choice.Index)
		end, {
			LayoutOrder = choice.Index,
			Size = UDim2.new(1, 0, 0, 36),
			TextSize = Theme.TextSize.Body - 1,
			Name = "Choice" .. choice.Index,
		})
		button.TextXAlignment = Enum.TextXAlignment.Left
		Create.Padding(0, 12).Parent = button
		if payload.MyVote ~= nil and payload.MyVote ~= choice.Index then
			button.TextColor3 = Colors.TextMuted
		end
		table.insert(self.ChoiceButtons, button)
	end
	self:RefreshHint(inputType)
end

function DialogueBox:RefreshHint(inputType: string)
	local payload = self.Payload
	if not payload then
		return
	end
	local hasChoices = #(payload.Choices or {}) > 0
	local key
	if hasChoices then
		key = if payload.MyVote ~= nil then "dialogue.vote_waiting"
			elseif inputType == "Gamepad" then "dialogue.choose_gamepad"
			elseif inputType == "Touch" then "dialogue.choose_touch"
			else "dialogue.choose_keyboard"
	elseif payload.Mode == "Party" and payload.Participants > 1 then
		key = if inputType == "Gamepad" then "dialogue.continue_party_gamepad"
			elseif inputType == "Touch" then "dialogue.continue_party_touch"
			else "dialogue.continue_party_keyboard"
	else
		key = if inputType == "Gamepad" then "dialogue.continue_gamepad"
			elseif inputType == "Touch" then "dialogue.continue_touch"
			else "dialogue.continue_keyboard"
	end
	self.Hint.Text = Localization.T(key, {
		ready = payload.Continued or 0,
		total = payload.Participants or 1,
	})
end

-- Called every frame while open: typewriter and timer bar.
function DialogueBox:Update()
	local payload = self.Payload
	if not payload then
		return
	end
	local elapsed = os.clock() - self.TypeStart
	local visible = math.floor(elapsed * TYPE_SPEED)
	self.Line.MaxVisibleGraphemes = if visible >= self.TypeLength then -1 else math.max(visible, 0)

	local deadline = payload.Deadline
	if type(deadline) == "number" then
		self.TimerTrack.Visible = true
		local total = math.max(deadline - self.ReceivedAt, 0.1)
		local remaining = math.clamp((deadline - workspace:GetServerTimeNow()) / total, 0, 1)
		self.TimerFill.Size = UDim2.fromScale(remaining, 1)
	else
		self.TimerTrack.Visible = false
	end
end

function DialogueBox:Hide()
	self.Payload = nil
	self.Frame.Visible = false
	for _, button in self.ChoiceButtons do
		button:Destroy()
	end
	table.clear(self.ChoiceButtons)
end

return DialogueBox
