--[[
	PedestrianController
	Speech bubbles over Blackwood's passers-by (Phase 8b). When a player talks to one
	(Interactions/Chat), PedestrianService sets the model's BarkKey (localization key) and
	BarkAt (server time); every client shows the line over the person's head for
	Config/Pedestrians BarkSeconds, in each player's own language.

	The bubble is a BillboardGui in the PlayerGui with the head as Adornee (the world is not
	changed). With StreamingEnabled the pedestrian models stream in and out as a whole
	(ModelStreamingMode Atomic); the tag signals add and drop them.
]]

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Constants = require(Shared.Constants)
local Localization = require(Shared.Localization)
local PedestrianConfig = require(Shared.Config.Pedestrians)
local Trove = require(Shared.Modules.Trove)

local Client = script.Parent.Parent
local Theme = require(Client.UI.Theme)
local Create = require(Client.UI.Create)

local PedestrianController = {}

local Attr = Constants.Attributes
local player = Players.LocalPlayer

local tracked: { [Model]: any } = {}

local function register(instance: Instance)
	if not instance:IsA("Model") or tracked[instance] then
		return
	end
	local model = instance :: Model
	local trove = Trove.new()
	tracked[model] = trove

	local gui: BillboardGui? = nil
	local label: TextLabel? = nil
	local shownAt = 0

	local function hide()
		if gui then
			gui.Enabled = false
		end
	end

	local function build(): (BillboardGui?, TextLabel?)
		local head = model:FindFirstChild("Head") or model.PrimaryPart
		if not head or not head:IsA("BasePart") then
			return nil, nil
		end
		local newGui = trove:Add(Create.new("BillboardGui", {
			Name = "SpeechBubble_" .. model.Name,
			Adornee = head,
			Size = UDim2.fromOffset(260, 80),
			StudsOffset = Vector3.new(0, 2.6, 0),
			MaxDistance = 60,
			LightInfluence = 0,
			AlwaysOnTop = false,
			ResetOnSpawn = false,
			Enabled = false,
		}))
		local panel = Create.new("Frame", {
			Name = "Bubble",
			AnchorPoint = Vector2.new(0.5, 1),
			Position = UDim2.fromScale(0.5, 1),
			Size = UDim2.fromOffset(0, 0),
			AutomaticSize = Enum.AutomaticSize.XY,
			BackgroundColor3 = Theme.Colors.Panel,
			BackgroundTransparency = 0.15,
			BorderSizePixel = 0,
			Parent = newGui,
		}, { Create.Corner(UDim.new(0, 8)), Create.Padding(8, 10), Create.Stroke(Theme.Colors.Stroke, 1, 0.3) })
		local text = Create.Text({
			Name = "Line",
			Text = "",
			TextSize = Theme.TextSize.Small + 1,
			TextXAlignment = Enum.TextXAlignment.Center,
			AutomaticSize = Enum.AutomaticSize.XY,
			Size = UDim2.fromOffset(0, 0),
			Parent = panel,
		})
		local constraint = Instance.new("UISizeConstraint")
		constraint.MaxSize = Vector2.new(240, 200)
		constraint.Parent = text
		newGui.Parent = player:WaitForChild("PlayerGui")
		return newGui, text
	end

	local function refreshText()
		local key = model:GetAttribute(Attr.BarkKey)
		if label and type(key) == "string" then
			label.Text = Localization.T(key)
		end
	end

	local function show()
		local barkAt = model:GetAttribute(Attr.BarkAt)
		if type(barkAt) ~= "number" then
			return
		end
		local remaining = PedestrianConfig.BarkSeconds - (workspace:GetServerTimeNow() - barkAt)
		if remaining <= 0 then
			return -- said before this client saw the person
		end
		if gui == nil then
			gui, label = build()
		end
		local bubble = gui
		if bubble == nil then
			return
		end
		refreshText()
		bubble.Enabled = true
		local stamp = os.clock()
		shownAt = stamp
		task.delay(remaining, function()
			if shownAt == stamp then
				hide()
			end
		end)
	end

	trove:Connect(model:GetAttributeChangedSignal(Attr.BarkAt), show)
	trove:Connect(Localization.LanguageChanged, refreshText)
	show()
end

local function remove(instance: Instance)
	local trove = tracked[instance :: Model]
	if trove then
		tracked[instance :: Model] = nil
		trove:Clean()
	end
end

function PedestrianController.Init() end

function PedestrianController.Start()
	local tag = Constants.Tags.Pedestrian
	CollectionService:GetInstanceAddedSignal(tag):Connect(register)
	CollectionService:GetInstanceRemovedSignal(tag):Connect(remove)
	for _, instance in CollectionService:GetTagged(tag) do
		register(instance)
	end
end

return PedestrianController
