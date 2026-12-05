--[[
	CinematicController
	Renders camera timelines from Shared/Data/Cutscenes:

	  Story cutscenes  started by the server (SessionState CutsceneId + CutsceneStartedAt).
	                   Every client renders the same timeline from the same server start
	                   time, so all players see the same shot at the same moment, and a
	                   player who arrives late jumps straight to the right moment.
	                   Only players in the game watch them; the main menu keeps its own view.
	  Menu background  the looping "menu" flight while the player is in the main menu.

	Also draws the cinematic overlay (letterbox, fades, chapter cards, captions) and the
	skip vote (hold Space / A, or tap the button): the server skips when everyone agreed.
	Story captions outside cutscenes (ShowCaption remote) use the same caption bar.

	While a story cutscene plays, gameplay, movement, prompts and the HUD are blocked
	(ClientState reason "Cutscene").
]]

local ContextActionService = game:GetService("ContextActionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Constants = require(Shared.Constants)
local Cutscenes = require(Shared.Data.Cutscenes)
local Localization = require(Shared.Localization)

local Client = script.Parent.Parent
local NetClient = require(Client.Net.NetClient)
local ClientState = require(Client.Modules.ClientState)
local Theme = require(Client.UI.Theme)
local Create = require(Client.UI.Create)

local AudioController = require(script.Parent.AudioController)
local CameraController = require(script.Parent.CameraController)
local InputController = require(script.Parent.InputController)
local UIController = require(script.Parent.UIController)

local CinematicController = {}

local Attr = Constants.Attributes
local Colors = Theme.Colors

local SKIP_ACTION = "Blackwood_CutsceneSkip"
local SKIP_HOLD = 0.9
local CUTSCENE_BLOCKS = { "Gameplay", "Movement", "Prompts", "Hud" }
local LETTERBOX = 0.11
local CARD_FADE = 0.8

local player = Players.LocalPlayer

type Playing = {
	Id: string,
	Definition: any,
	StartedAt: number, -- server time
	Story: boolean,
}

local playing: Playing? = nil
local sessionState: Instance? = nil
local gui: ScreenGui? = nil
local ui: any = {}
local skipVoted = false
local skipHoldStart: number? = nil
local storyCaption: { Text: string, Speaker: string?, EndsAt: number }? = nil
local shownCaption = "" -- cache key so labels are only rewritten when something changes
local shownCard = ""
local releaseThread: thread? = nil

--[[ Timeline sampling ------------------------------------------------------------------ ]]

local function smooth(alpha: number): number
	return alpha * alpha * (3 - 2 * alpha)
end

local function sampleShot(definition, t: number)
	local shots = definition.Shots
	local current = shots[1]
	for _, shot in shots do
		if shot.At <= t then
			current = shot
		end
	end
	if not current then
		return nil, nil
	end
	local alpha = math.clamp((t - current.At) / math.max(current.Duration, 0.01), 0, 1)
	return current.From:Lerp(current.To, smooth(alpha)), current.Fov
end

local function sampleFade(definition, t: number): number
	local value = 0
	for _, fade in definition.Fades or {} do
		if fade.At <= t then
			local alpha = math.clamp((t - fade.At) / math.max(fade.Duration, 0.01), 0, 1)
			value = fade.From + (fade.To - fade.From) * alpha
		end
	end
	return value
end

local function activeEntry(list, t: number)
	for _, entry in list or {} do
		if t >= entry.At and t < entry.At + entry.Duration then
			return entry
		end
	end
	return nil
end

--[[ Overlay ---------------------------------------------------------------------------- ]]

local function buildOverlay()
	gui = UIController.CreateScreen("BlackwoodCinematic", 8)
	local root = gui :: ScreenGui

	ui.Fade = Create.new("Frame", {
		Name = "Fade",
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Color3.new(0, 0, 0),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ZIndex = 1,
		Parent = root,
	})
	ui.BarTop = Create.new("Frame", {
		Name = "LetterboxTop",
		Size = UDim2.fromScale(1, 0),
		BackgroundColor3 = Color3.new(0, 0, 0),
		BorderSizePixel = 0,
		ZIndex = 2,
		Parent = root,
	})
	ui.BarBottom = Create.new("Frame", {
		Name = "LetterboxBottom",
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.fromScale(0, 1),
		Size = UDim2.fromScale(1, 0),
		BackgroundColor3 = Color3.new(0, 0, 0),
		BorderSizePixel = 0,
		ZIndex = 2,
		Parent = root,
	})

	-- chapter / title card
	ui.Card = Create.new("CanvasGroup", {
		Name = "Card",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		GroupTransparency = 1,
		ZIndex = 3,
		Parent = root,
	})
	ui.CardLabel = Create.Text({
		Text = "",
		Font = Theme.Fonts.Heading,
		TextSize = Theme.TextSize.Body,
		TextColor3 = Colors.Accent,
		TextXAlignment = Enum.TextXAlignment.Center,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.44),
		Size = UDim2.new(1, 0, 0, 24),
		Parent = ui.Card,
	})
	ui.CardTitle = Create.Text({
		Text = "",
		Font = Theme.Fonts.Title,
		TextSize = 54,
		TextXAlignment = Enum.TextXAlignment.Center,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.52),
		Size = UDim2.new(0.9, 0, 0, 64),
		Parent = ui.Card,
	})

	-- caption bar
	ui.Caption = Create.new("Frame", {
		Name = "Caption",
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -110),
		Size = UDim2.new(0, 760, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundColor3 = Color3.new(0, 0, 0),
		BackgroundTransparency = 0.45,
		Visible = false,
		ZIndex = 4,
		Parent = root,
	}, { Create.Corner(), Create.Padding(10, 18), Create.List(2) })
	ui.CaptionSpeaker = Create.Text({
		Text = "",
		Font = Theme.Fonts.Heading,
		TextSize = Theme.TextSize.Small + 1,
		TextColor3 = Colors.Accent,
		TextXAlignment = Enum.TextXAlignment.Center,
		Size = UDim2.new(1, 0, 0, 18),
		LayoutOrder = 1,
		Parent = ui.Caption,
	})
	ui.CaptionText = Create.Text({
		Text = "",
		Font = Theme.Fonts.Body,
		TextSize = Theme.TextSize.Body + 2,
		TextXAlignment = Enum.TextXAlignment.Center,
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		LayoutOrder = 2,
		Parent = ui.Caption,
	})

	-- skip hint (bottom right)
	ui.Skip = Create.new("TextButton", {
		Name = "Skip",
		AnchorPoint = Vector2.new(1, 1),
		Position = UDim2.new(1, -24, 1, -24),
		Size = UDim2.fromOffset(300, 34),
		BackgroundColor3 = Color3.new(0, 0, 0),
		BackgroundTransparency = 0.5,
		AutoButtonColor = false,
		Text = "",
		Visible = false,
		ZIndex = 5,
		Parent = root,
	}, { Create.Corner() })
	ui.SkipProgress = Create.new("Frame", {
		Name = "Progress",
		Size = UDim2.fromScale(0, 1),
		BackgroundColor3 = Colors.Accent,
		BackgroundTransparency = 0.6,
		BorderSizePixel = 0,
		ZIndex = 5,
		Parent = ui.Skip,
	}, { Create.Corner() })
	ui.SkipText = Create.Text({
		Text = "",
		TextSize = Theme.TextSize.Small,
		TextXAlignment = Enum.TextXAlignment.Center,
		Size = UDim2.fromScale(1, 1),
		ZIndex = 6,
		Parent = ui.Skip,
	})
	ui.Skip.Activated:Connect(function()
		if InputController.GetInputType() == "Touch" then
			CinematicController.VoteSkip()
		end
	end)
end

local function setLetterbox(on: boolean)
	local size = UDim2.fromScale(1, if on then LETTERBOX else 0)
	local info = TweenInfo.new(0.8, Enum.EasingStyle.Sine)
	TweenService:Create(ui.BarTop, info, { Size = size }):Play()
	TweenService:Create(ui.BarBottom, info, { Size = size }):Play()
end

local function setCaption(text: string?, speaker: string?)
	local key = (text or "") .. "|" .. (speaker or "") .. "|" .. Localization.GetLanguage()
	if key == shownCaption then
		return
	end
	shownCaption = key
	if not text then
		ui.Caption.Visible = false
		return
	end
	ui.Caption.Visible = true
	ui.CaptionSpeaker.Visible = speaker ~= nil
	ui.CaptionSpeaker.Text = if speaker then Localization.T(speaker) else ""
	ui.CaptionText.Text = Localization.T(text)
end

local function setCard(card, t: number)
	if not card then
		ui.Card.GroupTransparency = 1
		shownCard = ""
		return
	end
	local key = card.Label .. "|" .. card.Title .. "|" .. Localization.GetLanguage()
	if key ~= shownCard then
		if shownCard == "" then
			AudioController.Play("ChapterCard")
		end
		shownCard = key
		ui.CardLabel.Text = Localization.T(card.Label)
		ui.CardTitle.Text = Localization.T(card.Title)
	end
	local fadeIn = math.clamp((t - card.At) / CARD_FADE, 0, 1)
	local fadeOut = math.clamp((card.At + card.Duration - t) / CARD_FADE, 0, 1)
	ui.Card.GroupTransparency = 1 - math.min(fadeIn, fadeOut)
end

local function refreshSkipText()
	local state = sessionState
	if not state then
		return
	end
	local votes = state:GetAttribute(Attr.CutsceneSkipVotes) or 0
	local needed = state:GetAttribute(Attr.CutsceneSkipNeeded) or 1
	local kind = InputController.GetInputType()
	local key = if skipVoted then "cinematic.skip_waiting"
		elseif kind == "Touch" then "cinematic.skip_touch"
		elseif kind == "Gamepad" then "cinematic.skip_gamepad"
		else "cinematic.skip_keyboard"
	ui.SkipText.Text = Localization.T(key, { votes = votes, needed = needed })
end

--[[ Skip vote ---------------------------------------------------------------------------- ]]

function CinematicController.VoteSkip()
	local current = playing
	if skipVoted or not current or not current.Story or not current.Definition.Skippable then
		return
	end
	skipVoted = true
	skipHoldStart = nil
	NetClient.Fire("CutsceneSkipVote")
	refreshSkipText()
end

local function bindSkip(on: boolean)
	if on then
		ContextActionService:BindActionAtPriority(SKIP_ACTION, function(_, state)
			if state == Enum.UserInputState.Begin then
				skipHoldStart = os.clock()
			elseif state == Enum.UserInputState.End or state == Enum.UserInputState.Cancel then
				skipHoldStart = nil
			end
			return Enum.ContextActionResult.Sink
		end, false, Enum.ContextActionPriority.High.Value, Enum.KeyCode.Space, Enum.KeyCode.Return,
			Enum.KeyCode.ButtonA)
	else
		ContextActionService:UnbindAction(SKIP_ACTION)
		skipHoldStart = nil
	end
end

--[[ Playback ----------------------------------------------------------------------------- ]]

local function stop()
	local previous = playing
	if not previous then
		return
	end
	playing = nil
	setCaption(nil, nil)
	setCard(nil, 0)
	ui.Skip.Visible = false
	bindSkip(false)
	if previous.Story then
		setLetterbox(false)
		ClientState.Set("Cutscene", nil, false)
	end
	CameraController.SetCinematic(false)
	-- the timeline usually ends on black: fade back into the game
	if releaseThread and coroutine.status(releaseThread) == "suspended" then
		task.cancel(releaseThread)
	end
	releaseThread = task.spawn(function()
		task.wait(0.15)
		TweenService:Create(ui.Fade, TweenInfo.new(1.2, Enum.EasingStyle.Sine), { BackgroundTransparency = 1 }):Play()
		releaseThread = nil
	end)
end

local function start(cutsceneId: string, startedAt: number, story: boolean)
	local definition = Cutscenes[cutsceneId]
	if not definition then
		warn(("[Cinematic] unknown cutscene '%s'"):format(tostring(cutsceneId)))
		return
	end
	if playing and playing.Id == cutsceneId and playing.StartedAt == startedAt then
		return
	end
	if releaseThread then
		if coroutine.status(releaseThread) == "suspended" then
			task.cancel(releaseThread)
		end
		releaseThread = nil
	end
	playing = { Id = cutsceneId, Definition = definition, StartedAt = startedAt, Story = story }
	skipVoted = false
	CameraController.SetCinematic(true)
	if story then
		ClientState.Set("Cutscene", CUTSCENE_BLOCKS, true)
		setLetterbox(true)
		ui.Skip.Visible = definition.Skippable == true
		bindSkip(definition.Skippable == true)
		refreshSkipText()
	else
		setLetterbox(false)
		ui.Skip.Visible = false
		bindSkip(false)
	end
end

-- Decides what should play: the story cutscene (in game), the menu loop (main menu) or
-- nothing (normal gameplay).
local function evaluate()
	local state = sessionState
	local inGame = player:GetAttribute(Attr.InGame) == true
	local cutsceneId = state and state:GetAttribute(Attr.CutsceneId)
	local startedAt = state and state:GetAttribute(Attr.CutsceneStartedAt)
	local phase = state and state:GetAttribute(Attr.Phase)
	if inGame and type(cutsceneId) == "string" and type(startedAt) == "number" then
		start(cutsceneId, startedAt, true)
	elseif inGame and phase == Constants.Phases.Intro and playing and not playing.Story then
		-- the game is starting: keep the menu view until the intro's start time arrives
		-- (attributes on different instances can replicate in any order)
		return
	elseif not inGame then
		if not playing or playing.Story then
			if playing then
				stop()
			end
			start("menu", workspace:GetServerTimeNow(), false)
		end
	elseif playing then
		stop()
	end
end

local function render()
	local current = playing
	local now = workspace:GetServerTimeNow()
	if not current then
		-- story captions during normal play
		local caption = storyCaption
		if caption and now < caption.EndsAt and not UIController.IsModalOpen() then
			setCaption(caption.Text, caption.Speaker)
		else
			storyCaption = if caption and now < caption.EndsAt then caption else nil
			setCaption(nil, nil)
		end
		return
	end
	local definition = current.Definition
	local t = now - current.StartedAt
	if definition.Loop then
		t %= definition.Duration
	end

	local camera = workspace.CurrentCamera
	if camera.CameraType ~= Enum.CameraType.Scriptable then
		camera.CameraType = Enum.CameraType.Scriptable
	end
	local cframe, fov = sampleShot(definition, math.max(t, 0))
	if cframe then
		camera.CFrame = cframe
		camera.FieldOfView = fov or 60
	end

	local fade = if t < 0 then 1 else sampleFade(definition, t)
	ui.Fade.BackgroundTransparency = 1 - fade

	local caption = activeEntry(definition.Captions, t)
	if caption then
		setCaption(caption.Text, caption.Speaker)
	else
		setCaption(nil, nil)
	end
	setCard(activeEntry(definition.Cards, t), t)

	-- hold-to-skip progress
	if skipHoldStart and not skipVoted then
		local held = (os.clock() - skipHoldStart) / SKIP_HOLD
		ui.SkipProgress.Size = UDim2.fromScale(math.clamp(held, 0, 1), 1)
		if held >= 1 then
			CinematicController.VoteSkip()
		end
	elseif not skipVoted then
		ui.SkipProgress.Size = UDim2.fromScale(0, 1)
	else
		ui.SkipProgress.Size = UDim2.fromScale(1, 1)
	end
end

function CinematicController.IsPlayingStory(): boolean
	return playing ~= nil and playing.Story
end

function CinematicController.Start()
	buildOverlay()

	NetClient.On("ShowCaption", function(payload)
		if type(payload) ~= "table" or type(payload.Text) ~= "string" then
			return
		end
		local duration = if type(payload.Duration) == "number" then math.clamp(payload.Duration, 1, 20) else 5
		storyCaption = {
			Text = payload.Text,
			Speaker = if type(payload.Speaker) == "string" then payload.Speaker else nil,
			EndsAt = workspace:GetServerTimeNow() + duration,
		}
	end)

	RunService:BindToRenderStep("BlackwoodCinematic", Enum.RenderPriority.Camera.Value + 5, render)

	local state = ReplicatedStorage:WaitForChild(Constants.Names.SessionState)
	sessionState = state
	for _, name in { Attr.CutsceneId, Attr.CutsceneStartedAt, Attr.Phase } do
		state:GetAttributeChangedSignal(name):Connect(evaluate)
	end
	for _, name in { Attr.CutsceneSkipVotes, Attr.CutsceneSkipNeeded } do
		state:GetAttributeChangedSignal(name):Connect(refreshSkipText)
	end
	player:GetAttributeChangedSignal(Attr.InGame):Connect(evaluate)
	InputController.InputTypeChanged:Connect(refreshSkipText)
	Localization.LanguageChanged:Connect(refreshSkipText)
	evaluate()
end

return CinematicController
