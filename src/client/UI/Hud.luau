--[[
	Hud
	In-game overlay: status bars, quest objective tracker, side quest tracker (Phase 6),
	party panel, crosshair, item use progress bar, location title and the damage /
	low-health vignettes. (Chapter title cards are part of
	the cinematic overlay, CinematicController.)

	The HUD only DISPLAYS state. UIController feeds it from replicated attributes
	(player Health / Stamina / FlashlightBattery, SessionState quest, Zone).
	All texts are localization keys and follow language changes.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Localization = require(ReplicatedStorage:WaitForChild("Shared").Localization)

local UI = script.Parent
local Theme = require(UI.Theme)
local Create = require(UI.Create)
local Bar = require(UI.Components.Bar)

local Hud = {}
Hud.__index = Hud

local Colors = Theme.Colors

local function tween(instance: Instance, seconds: number, goal, style: Enum.EasingStyle?)
	local info = TweenInfo.new(seconds, style or Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	local created = TweenService:Create(instance, info, goal)
	created:Play()
	return created
end

-- Red screen-edge vignette made of four gradient strips (no image assets needed).
local function buildVignette(parent: Instance, name: string, color: Color3): CanvasGroup
	local group = Create.new("CanvasGroup", {
		Name = name,
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		GroupTransparency = 1,
		ZIndex = 0,
		Parent = parent,
	})
	local edges = {
		{ UDim2.fromScale(1, 0.32), UDim2.fromScale(0, 0), 90 },
		{ UDim2.fromScale(1, 0.32), UDim2.fromScale(0, 0.68), -90 },
		{ UDim2.fromScale(0.26, 1), UDim2.fromScale(0, 0), 0 },
		{ UDim2.fromScale(0.26, 1), UDim2.fromScale(0.74, 0), 180 },
	}
	for _, edge in edges do
		Create.new("Frame", {
			Size = edge[1],
			Position = edge[2],
			BackgroundColor3 = color,
			BorderSizePixel = 0,
			Parent = group,
		}, {
			Create.new("UIGradient", {
				Rotation = edge[3],
				Transparency = NumberSequence.new({
					NumberSequenceKeypoint.new(0, 0.1),
					NumberSequenceKeypoint.new(1, 1),
				}),
			}),
		})
	end
	return group
end

function Hud.new(root: Instance)
	local self = setmetatable({}, Hud)
	self.LocationShownAt = {} :: { [string]: number }

	self.Frame = Create.new("Frame", {
		Name = "Hud",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		Parent = root,
	})

	-- vignettes (behind everything else)
	self.LowHealth = buildVignette(self.Frame, "LowHealthVignette", Colors.Danger)
	self.Damage = buildVignette(self.Frame, "DamageVignette", Colors.Danger)

	-- status bars (bottom left)
	local status = Create.Panel({
		Name = "Status",
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.new(0, 20, 1, -20),
		Size = UDim2.new(0, 280, 0, 92),
		Parent = self.Frame,
	})
	Create.Padding(8, 12).Parent = status
	Create.List(4).Parent = status
	self.HealthBar = Bar.new(status, { Label = "hud.health", Color = Colors.Health, LayoutOrder = 1 })
	self.StaminaBar = Bar.new(status, { Label = "hud.stamina", Color = Colors.Stamina, LayoutOrder = 2 })
	self.BatteryBar = Bar.new(status, { Label = "hud.light", Color = Colors.Battery, LayoutOrder = 3 })
	self.StaminaFull = true

	-- left column (below the Roblox top bar): objective, then the party
	local column = Create.new("Frame", {
		Name = "LeftColumn",
		BackgroundTransparency = 1,
		Position = UDim2.new(0, 20, 0, 64),
		Size = UDim2.new(0, 320, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		Parent = self.Frame,
	}, { Create.List(10) })

	local objective = Create.Panel({
		Name = "Objective",
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		LayoutOrder = 1,
		Parent = column,
	})
	Create.Padding(10, 14).Parent = objective
	Create.List(3).Parent = objective
	self.ObjectiveHeader = Create.Text({
		Text = "",
		Font = Theme.Fonts.Heading,
		TextSize = Theme.TextSize.Small - 1,
		TextColor3 = Colors.Accent,
		Size = UDim2.new(1, 0, 0, 14),
		LayoutOrder = 1,
		Parent = objective,
	})
	self.ObjectiveTitle = Create.Text({
		Text = "",
		Font = Theme.Fonts.Heading,
		TextSize = Theme.TextSize.Body + 1,
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		LayoutOrder = 2,
		Parent = objective,
	})
	self.ObjectiveDetail = Create.Text({
		Text = "",
		Font = Theme.Fonts.Small,
		TextSize = Theme.TextSize.Small + 1,
		TextColor3 = Colors.TextMuted,
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		LayoutOrder = 3,
		Parent = objective,
	})
	self.ObjectiveProgress = Create.Text({
		Text = "",
		Font = Theme.Fonts.Small,
		TextSize = Theme.TextSize.Small,
		TextColor3 = Colors.Accent,
		Size = UDim2.new(1, 0, 0, 16),
		LayoutOrder = 4,
		Visible = false,
		Parent = objective,
	})
	Localization.Bind(self.ObjectiveHeader, "hud.objective")
	self.ObjectivePanel = objective
	objective.Visible = false

	-- side quests (Phase 6): one compact entry each, below the main objective
	self.Sides = Create.new("Frame", {
		Name = "SideQuests",
		BackgroundTransparency = 1,
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		LayoutOrder = 2,
		Parent = column,
	}, { Create.List(6) })

	-- party (other players)
	self.Party = Create.new("Frame", {
		Name = "Party",
		BackgroundTransparency = 1,
		Size = UDim2.new(0, 240, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		LayoutOrder = 3,
		Parent = column,
	})
	Create.List(4).Parent = self.Party

	-- item use progress (bandaging etc.), above the status bars
	self.Use = Create.Panel({
		Name = "ItemUse",
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -150),
		Size = UDim2.fromOffset(260, 46),
		Visible = false,
		Parent = self.Frame,
	})
	Create.Padding(6, 12).Parent = self.Use
	self.UseLabel = Create.Text({
		Text = "",
		Font = Theme.Fonts.Heading,
		TextSize = Theme.TextSize.Small,
		TextXAlignment = Enum.TextXAlignment.Center,
		Size = UDim2.new(1, 0, 0, 18),
		Parent = self.Use,
	})
	local track = Create.new("Frame", {
		BackgroundColor3 = Colors.PanelLight,
		BorderSizePixel = 0,
		Position = UDim2.fromOffset(0, 24),
		Size = UDim2.new(1, 0, 0, 6),
		Parent = self.Use,
	})
	self.UseFill = Create.new("Frame", {
		BackgroundColor3 = Colors.Accent,
		BorderSizePixel = 0,
		Size = UDim2.fromScale(0, 1),
		Parent = track,
	})

	-- crosshair
	self.Crosshair = Create.new("Frame", {
		Name = "Crosshair",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(4, 4),
		BackgroundColor3 = Colors.Text,
		BackgroundTransparency = 0.35,
		BorderSizePixel = 0,
		Parent = self.Frame,
	}, { Create.Corner(UDim.new(1, 0)) })

	-- location title
	self.Location = Create.new("CanvasGroup", {
		Name = "Location",
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.fromScale(0.5, 0.16),
		Size = UDim2.new(0.8, 0, 0, 90),
		BackgroundTransparency = 1,
		GroupTransparency = 1,
		Parent = self.Frame,
	})
	self.LocationTitle = Create.Text({
		Text = "",
		Font = Theme.Fonts.Title,
		TextSize = Theme.TextSize.Title,
		TextXAlignment = Enum.TextXAlignment.Center,
		Size = UDim2.new(1, 0, 0, 48),
		Parent = self.Location,
	})
	self.LocationSubtitle = Create.Text({
		Text = "",
		Font = Theme.Fonts.Small,
		TextSize = Theme.TextSize.Body,
		TextColor3 = Colors.TextMuted,
		TextXAlignment = Enum.TextXAlignment.Center,
		Position = UDim2.fromOffset(0, 52),
		Size = UDim2.new(1, 0, 0, 22),
		Parent = self.Location,
	})

	return self
end

function Hud:SetVisible(visible: boolean)
	self.Frame.Visible = visible
end

function Hud:SetCrosshairVisible(visible: boolean)
	self.Crosshair.Visible = visible
end

function Hud:SetHealth(health: number, maxHealth: number)
	self.HealthBar:Set(health, maxHealth)
	local fraction = if maxHealth > 0 then health / maxHealth else 0
	local low = fraction > 0 and fraction < 0.3
	-- stronger vignette the closer to death
	local target = if low then 0.25 + fraction * 2 else 1
	tween(self.LowHealth, 0.6, { GroupTransparency = target })
end

function Hud:SetStamina(stamina: number, maxStamina: number, exhausted: boolean)
	self.StaminaBar:Set(stamina, maxStamina)
	self.StaminaBar:SetColor(if exhausted then Colors.Warning else Colors.Stamina)
	local full = stamina >= maxStamina - 0.5
	if full ~= self.StaminaFull then
		self.StaminaFull = full
		self.StaminaBar:SetFaded(full)
	end
end

function Hud:SetBattery(battery: number, maxBattery: number, low: boolean)
	self.BatteryBar:Set(battery, maxBattery, ("%d%%"):format(math.floor(battery / maxBattery * 100 + 0.5)))
	self.BatteryBar:SetColor(if low then Colors.BatteryLow else Colors.Battery)
end

function Hud:FlashDamage(amount: number)
	local strength = math.clamp(amount / 40, 0.25, 0.85)
	self.Damage.GroupTransparency = 1 - strength
	tween(self.Damage, 0.9, { GroupTransparency = 1 })
end

--[[
	objective = nil hides the tracker, otherwise
	  { Text = key, Detail = key?, Progress = number?, Total = number? }
	announce = play the "new objective" highlight.
]]
function Hud:SetObjective(objective, announce: boolean)
	if not objective then
		self.ObjectivePanel.Visible = false
		self.ObjectiveText = nil
		return
	end
	self.ObjectivePanel.Visible = true
	self.ObjectiveText = objective.Text
	Localization.Bind(self.ObjectiveTitle, objective.Text)
	if objective.Detail then
		Localization.Bind(self.ObjectiveDetail, objective.Detail)
		self.ObjectiveDetail.Visible = true
	else
		Localization.Unbind(self.ObjectiveDetail)
		self.ObjectiveDetail.Text = ""
		self.ObjectiveDetail.Visible = false
	end
	local total = objective.Total or 0
	if total > 1 then
		Localization.Bind(self.ObjectiveProgress, "hud.objective_progress",
			{ done = objective.Progress or 0, total = total })
		self.ObjectiveProgress.Visible = true
	else
		Localization.Unbind(self.ObjectiveProgress)
		self.ObjectiveProgress.Visible = false
	end
	if announce then
		local text = objective.Text
		Localization.Bind(self.ObjectiveHeader, "hud.objective_new")
		self.ObjectiveHeader.TextColor3 = Colors.Text
		tween(self.ObjectiveHeader, 2.5, { TextColor3 = Colors.Accent })
		task.delay(4, function()
			if self.ObjectiveText == text then
				Localization.Bind(self.ObjectiveHeader, "hud.objective")
			end
		end)
	end
end

--[[
	Side quests in the tracker: list of { Title = key, Text = key?, Progress, Total }
	(an empty list hides them).
]]
function Hud:SetSideObjectives(list)
	for _, child in self.Sides:GetChildren() do
		if child:IsA("GuiObject") then
			child:Destroy()
		end
	end
	for index, side in list do
		local panel = Create.Panel({
			Name = "Side" .. index,
			Size = UDim2.new(1, 0, 0, 0),
			AutomaticSize = Enum.AutomaticSize.Y,
			BackgroundTransparency = 0.45,
			LayoutOrder = index,
			Parent = self.Sides,
		})
		Create.Padding(6, 14).Parent = panel
		Create.List(2).Parent = panel
		local header = Create.Text({
			Text = "",
			Font = Theme.Fonts.Heading,
			TextSize = Theme.TextSize.Small - 2,
			TextColor3 = Colors.TextMuted,
			Size = UDim2.new(1, 0, 0, 12),
			LayoutOrder = 1,
			Parent = panel,
		})
		Localization.Bind(header, "hud.side")
		local title = Create.Text({
			Text = "",
			Font = Theme.Fonts.Heading,
			TextSize = Theme.TextSize.Small,
			Size = UDim2.new(1, 0, 0, 0),
			AutomaticSize = Enum.AutomaticSize.Y,
			LayoutOrder = 2,
			Parent = panel,
		})
		Localization.Bind(title, side.Title)
		if side.Text then
			local text = Create.Text({
				Text = "",
				Font = Theme.Fonts.Small,
				TextSize = Theme.TextSize.Small,
				TextColor3 = Colors.Text,
				Size = UDim2.new(1, 0, 0, 0),
				AutomaticSize = Enum.AutomaticSize.Y,
				LayoutOrder = 3,
				Parent = panel,
			})
			Localization.Bind(text, side.Text)
		end
		if (side.Total or 0) > 1 then
			local progress = Create.Text({
				Text = "",
				Font = Theme.Fonts.Small,
				TextSize = Theme.TextSize.Small - 1,
				TextColor3 = Colors.Accent,
				Size = UDim2.new(1, 0, 0, 14),
				LayoutOrder = 4,
				Parent = panel,
			})
			Localization.Bind(progress, "hud.objective_progress", { done = side.Progress or 0, total = side.Total })
		end
	end
end

-- Shows the item use bar (item: name key) from server times; filling runs on its own.
function Hud:ShowUse(item: string, startedAt: number, endsAt: number)
	local now = workspace:GetServerTimeNow()
	local duration = math.max(endsAt - startedAt, 0.01)
	local fraction = math.clamp((now - startedAt) / duration, 0, 1)
	Localization.Bind(self.UseLabel, "hud.using", { item = item })
	self.UseFill.Size = UDim2.fromScale(fraction, 1)
	self.Use.Visible = true
	if self.UseTween then
		self.UseTween:Cancel()
	end
	self.UseTween = tween(self.UseFill, math.max(endsAt - now, 0), { Size = UDim2.fromScale(1, 1) },
		Enum.EasingStyle.Linear)
end

function Hud:HideUse()
	if self.UseTween then
		self.UseTween:Cancel()
		self.UseTween = nil
	end
	self.Use.Visible = false
end

--[[
	entries = { { Name, Health, MaxHealth, Alive, IsHost } } (other party members)
]]
function Hud:SetParty(entries)
	for _, child in self.Party:GetChildren() do
		if child:IsA("GuiObject") then
			child:Destroy()
		end
	end
	for index, entry in entries do
		local row = Create.Panel({
			Name = entry.Name,
			Size = UDim2.new(1, 0, 0, 30),
			LayoutOrder = index,
			Parent = self.Party,
		})
		local tag = if entry.Downed then "  " .. Localization.T("hud.downed")
			elseif entry.IsHost then "  " .. Localization.T("hud.host_tag")
			else ""
		Create.Text({
			Text = entry.Name .. tag,
			Font = Theme.Fonts.Body,
			TextSize = Theme.TextSize.Small,
			TextColor3 = if entry.Downed then Colors.Danger elseif entry.Alive then Colors.Text else Colors.TextMuted,
			TextTruncate = Enum.TextTruncate.AtEnd,
			TextWrapped = false,
			Position = UDim2.fromOffset(10, 0),
			Size = UDim2.new(1, -96, 1, 0),
			Parent = row,
		})
		local track = Create.new("Frame", {
			AnchorPoint = Vector2.new(1, 0.5),
			Position = UDim2.new(1, -10, 0.5, 0),
			Size = UDim2.new(0, 70, 0, 6),
			BackgroundColor3 = Colors.Background,
			BorderSizePixel = 0,
			Parent = row,
		}, { Create.Corner(UDim.new(0, 3)) })
		local fraction = if entry.Alive and entry.MaxHealth > 0 then math.clamp(entry.Health / entry.MaxHealth, 0, 1) else 0
		Create.new("Frame", {
			Size = UDim2.fromScale(fraction, 1),
			BackgroundColor3 = if entry.Downed then Colors.Danger else Colors.Party,
			BorderSizePixel = 0,
			Parent = track,
		}, { Create.Corner(UDim.new(0, 3)) })
	end
end

-- Big location title (keys); each zone shows at most once per `cooldown` seconds.
function Hud:ShowLocation(id: string, title: string, subtitle: string?, cooldown: number)
	local now = os.clock()
	local last = self.LocationShownAt[id]
	if last and now - last < cooldown then
		return
	end
	self.LocationShownAt[id] = now
	self.LocationTitle.Text = Localization.T(title)
	self.LocationSubtitle.Text = if subtitle then Localization.T(subtitle) else ""
	local token = {}
	self.LocationToken = token
	tween(self.Location, 1.2, { GroupTransparency = 0 })
	task.delay(4.2, function()
		if self.LocationToken == token then
			tween(self.Location, 1.8, { GroupTransparency = 1 })
		end
	end)
end

return Hud
