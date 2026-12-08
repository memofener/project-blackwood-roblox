--[[
	EnemyController
	Marker above every enemy (Enemy-tagged model, EnemyService), read from its attributes:

	  ?   investigating or searching, or awareness at least SuspiciousAt (it noticed something)
	  !   alerted, chasing or attacking
	  name and health bar   once the enemy is hostile or damaged

	Nothing is shown for calm, unhurt enemies (sneaking stays tense) or knocked-out ones.
	The markers are BillboardGuis in the PlayerGui with the head as Adornee, so the world
	itself is never changed. They do not show through walls.
]]

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Constants = require(Shared.Constants)
local Enemies = require(Shared.Data.Enemies)
local Localization = require(Shared.Localization)
local EnemyBrain = require(Shared.Modules.EnemyBrain)
local Trove = require(Shared.Modules.Trove)

local Client = script.Parent.Parent
local Theme = require(Client.UI.Theme)
local Create = require(Client.UI.Create)

local EnemyController = {}

local Attr = Constants.Attributes
local States = EnemyBrain.States
local Colors = Theme.Colors

local DEFAULT_SUSPICIOUS_AT = 0.35
local QUESTION_STATES = { [States.Investigate] = true, [States.Search] = true }

local player = Players.LocalPlayer
local markers: { [Instance]: any } = {} -- model -> Trove of its marker
local pending: { [Instance]: {} } = {} -- model -> token while its marker is being built

local function number(value: any, fallback: number): number
	return if type(value) == "number" then value else fallback
end

local function suspiciousAt(model: Model): number
	local typeId = model:GetAttribute(Attr.EnemyType)
	local definition = if type(typeId) == "string" then Enemies[typeId] else nil
	return if definition then definition.Behaviour.SuspiciousAt else DEFAULT_SUSPICIOUS_AT
end

local function build(model: Model, token: {})
	local head = model:WaitForChild("Head", 10)
	if pending[model] ~= token then
		return -- untagged (or re-tagged) while waiting
	end
	pending[model] = nil
	if not head or not head:IsA("BasePart") then
		return
	end
	local trove = Trove.new()

	local gui = trove:Add(Create.new("BillboardGui", {
		Name = "EnemyMarker_" .. model.Name,
		Adornee = head,
		Size = UDim2.fromOffset(130, 64),
		StudsOffset = Vector3.new(0, 2.4, 0),
		MaxDistance = 80,
		LightInfluence = 0,
		AlwaysOnTop = false,
		ResetOnSpawn = false,
		Enabled = false,
	}))
	local icon = Create.Text({
		Name = "Icon",
		Text = "",
		Font = Theme.Fonts.Heading,
		TextSize = 30,
		TextXAlignment = Enum.TextXAlignment.Center,
		TextStrokeTransparency = 0.3,
		Size = UDim2.new(1, 0, 0, 32),
		Parent = gui,
	})
	local nameLabel = Create.Text({
		Name = "EnemyName",
		Text = "",
		Font = Theme.Fonts.Body,
		TextSize = Theme.TextSize.Small,
		TextColor3 = Colors.Text,
		TextXAlignment = Enum.TextXAlignment.Center,
		TextStrokeTransparency = 0.4,
		Position = UDim2.fromOffset(0, 34),
		Size = UDim2.new(1, 0, 0, 16),
		Parent = gui,
	})
	local track = Create.new("Frame", {
		Name = "HealthTrack",
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 54),
		Size = UDim2.fromOffset(90, 6),
		BackgroundColor3 = Colors.Background,
		BackgroundTransparency = 0.2,
		BorderSizePixel = 0,
		Parent = gui,
	}, { Create.Corner(UDim.new(0, 3)) })
	local fill = Create.new("Frame", {
		Name = "Fill",
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Colors.Health,
		BorderSizePixel = 0,
		Parent = track,
	}, { Create.Corner(UDim.new(0, 3)) })

	local function refreshName()
		local key = model:GetAttribute(Attr.NameKey)
		nameLabel.Text = if type(key) == "string" then Localization.T(key) else ""
	end

	local function refresh()
		local state = model:GetAttribute(Attr.AIState)
		if type(state) ~= "string" or state == States.Dead then
			gui.Enabled = false
			return
		end
		local awareness = number(model:GetAttribute(Attr.Awareness), 0)
		local maxHealth = math.max(number(model:GetAttribute(Attr.MaxHealth), 1), 1)
		local health = number(model:GetAttribute(Attr.Health), maxHealth)
		local hostile = EnemyBrain.IsHostile(state)
		local damaged = health < maxHealth

		if hostile then
			icon.Text = "!"
			icon.TextColor3 = Colors.Danger
		elseif QUESTION_STATES[state] or awareness >= suspiciousAt(model) then
			icon.Text = "?"
			icon.TextColor3 = Colors.Accent
		else
			icon.Text = ""
		end
		local showBar = hostile or damaged
		nameLabel.Visible = showBar
		track.Visible = showBar
		fill.Size = UDim2.fromScale(math.clamp(health / maxHealth, 0, 1), 1)
		gui.Enabled = icon.Text ~= "" or showBar
	end

	for _, name in { Attr.AIState, Attr.Awareness, Attr.Health, Attr.MaxHealth } do
		trove:Connect(model:GetAttributeChangedSignal(name), refresh)
	end
	trove:Connect(model:GetAttributeChangedSignal(Attr.NameKey), refreshName)
	trove:Connect(Localization.LanguageChanged, refreshName)
	refreshName()
	refresh()
	gui.Parent = player:WaitForChild("PlayerGui")

	markers[model] = trove
end

local function remove(model: Instance)
	pending[model] = nil
	local trove = markers[model]
	if trove then
		markers[model] = nil
		trove:Clean()
	end
end

local function add(model: Instance)
	if not model:IsA("Model") or markers[model] or pending[model] then
		return
	end
	local token = {}
	pending[model] = token
	task.spawn(build, model, token)
end

function EnemyController.Start()
	CollectionService:GetInstanceAddedSignal(Constants.Tags.Enemy):Connect(add)
	CollectionService:GetInstanceRemovedSignal(Constants.Tags.Enemy):Connect(remove)
	for _, model in CollectionService:GetTagged(Constants.Tags.Enemy) do
		add(model)
	end
end

return EnemyController
