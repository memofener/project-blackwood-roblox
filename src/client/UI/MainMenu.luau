--[[
	MainMenu
	The title screen over the menu camera flight. Shows the party, the start / ready
	buttons in the lobby, and for players who join a game already in progress a recap of
	the story so far plus a Join button. Display only: MenuController feeds it a view and
	turns clicks into requests to the server.

	view = {
		Phase,                       "Lobby" | "Intro" | "Playing"
		IsHost, Ready, Joining,      booleans for the local player
		CountdownSeconds,            number? (lobby auto-start countdown)
		Party = { { Name, IsHost, Ready, InGame, IsYou } },
		QuestTitle, RecapKey,        keys? (late join)
		HostCheckpoint,              checkpoint label key? the host's save ("Continue")
		DataLoaded,                  the local player's save is loaded
		SaveStore,                   "Mock" | "DataStore" | "Unavailable" | nil
		ConfirmNewGame,              the host pressed "New game" once (asks again)
	}
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Localization = require(ReplicatedStorage:WaitForChild("Shared").Localization)

local UI = script.Parent
local Theme = require(UI.Theme)
local Create = require(UI.Create)
local Button = require(UI.Components.Button)

local MainMenu = {}
MainMenu.__index = MainMenu

local Colors = Theme.Colors

local function bound(parent: Instance, key: string, properties): TextLabel
	properties.Text = ""
	properties.Parent = parent
	local label = Create.Text(properties)
	Localization.Bind(label, key)
	return label
end

--[[
	callbacks = { Start(), NewGame(), ToggleReady(), Join(), Settings() }
]]
function MainMenu.new(root: Instance, callbacks, versionText: string)
	local self = setmetatable({}, MainMenu)
	self.Callbacks = callbacks
	self.View = nil

	self.Frame = Create.new("Frame", {
		Name = "MainMenu",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		Visible = false,
		Parent = root,
	})
	-- darken the left side so the text reads over the camera flight
	Create.new("Frame", {
		Name = "Shade",
		Size = UDim2.fromScale(0.62, 1),
		BackgroundColor3 = Color3.new(0, 0, 0),
		BorderSizePixel = 0,
		Parent = self.Frame,
	}, {
		Create.new("UIGradient", {
			Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 0.15),
				NumberSequenceKeypoint.new(1, 1),
			}),
		}),
	})

	local column = Create.new("Frame", {
		Name = "Column",
		Position = UDim2.new(0, 64, 0, 90),
		Size = UDim2.new(0, 440, 1, -150),
		BackgroundTransparency = 1,
		Parent = self.Frame,
	}, { Create.List(12) })

	Create.Text({
		Text = "BLACKWOOD",
		Font = Theme.Fonts.Title,
		TextSize = 64,
		Size = UDim2.new(1, 0, 0, 70),
		LayoutOrder = 1,
		Parent = column,
	})
	bound(column, "menu.subtitle", {
		Font = Theme.Fonts.Heading,
		TextSize = Theme.TextSize.Heading,
		TextColor3 = Colors.Accent,
		Size = UDim2.new(1, 0, 0, 26),
		LayoutOrder = 2,
	})

	self.Status = Create.Text({
		Text = "",
		Font = Theme.Fonts.Body,
		TextColor3 = Colors.TextMuted,
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		LayoutOrder = 3,
		Parent = column,
	})

	-- recap for late joiners
	self.Recap = Create.Panel({
		Name = "Recap",
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		LayoutOrder = 4,
		Visible = false,
		Parent = column,
	})
	Create.Padding(12, 16).Parent = self.Recap
	Create.List(4).Parent = self.Recap
	bound(self.Recap, "menu.recap.title", {
		Font = Theme.Fonts.Heading,
		TextSize = Theme.TextSize.Small,
		TextColor3 = Colors.Accent,
		Size = UDim2.new(1, 0, 0, 16),
		LayoutOrder = 1,
	})
	self.RecapQuest = Create.Text({
		Text = "",
		Font = Theme.Fonts.Heading,
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		LayoutOrder = 2,
		Parent = self.Recap,
	})
	self.RecapText = Create.Text({
		Text = "",
		TextSize = Theme.TextSize.Body - 1,
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		LayoutOrder = 3,
		Parent = self.Recap,
	})

	-- party
	local partyPanel = Create.Panel({
		Name = "Party",
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		LayoutOrder = 5,
		Parent = column,
	})
	Create.Padding(10, 14).Parent = partyPanel
	Create.List(4).Parent = partyPanel
	bound(partyPanel, "menu.party", {
		Font = Theme.Fonts.Heading,
		TextSize = Theme.TextSize.Small,
		TextColor3 = Colors.Accent,
		Size = UDim2.new(1, 0, 0, 16),
		LayoutOrder = 0,
	})
	self.PartyList = Create.new("Frame", {
		Name = "List",
		BackgroundTransparency = 1,
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		LayoutOrder = 1,
		Parent = partyPanel,
	}, { Create.List(2) })

	-- buttons
	local buttons = Create.new("Frame", {
		Name = "Buttons",
		BackgroundTransparency = 1,
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		LayoutOrder = 6,
		Parent = column,
	}, { Create.List(8) })
	-- save state: what "Continue" continues, loading, Studio mock store (Phase 7)
	self.SaveInfo = Create.Text({
		Name = "SaveInfo",
		Text = "",
		TextSize = Theme.TextSize.Small,
		TextColor3 = Colors.TextMuted,
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		LayoutOrder = 0,
		Parent = buttons,
	})
	self.StartButton = Button.new(buttons, "menu.start", function()
		callbacks.Start()
	end, { Primary = true, LayoutOrder = 1, Size = UDim2.new(1, 0, 0, 46), Name = "Start" })
	self.NewGameButton = Button.new(buttons, "menu.new_game", function()
		callbacks.NewGame()
	end, { LayoutOrder = 2, Size = UDim2.new(1, 0, 0, 42), Name = "NewGame" })
	self.JoinButton = Button.new(buttons, "menu.join", function()
		callbacks.Join()
	end, { Primary = true, LayoutOrder = 3, Size = UDim2.new(1, 0, 0, 46), Name = "Join" })
	self.ReadyButton = Button.new(buttons, "menu.ready", function()
		callbacks.ToggleReady()
	end, { LayoutOrder = 4, Size = UDim2.new(1, 0, 0, 42), Name = "Ready" })
	self.SettingsButton = Button.new(buttons, "menu.settings", function()
		callbacks.Settings()
	end, { LayoutOrder = 5, Size = UDim2.new(1, 0, 0, 42), Name = "Settings" })

	bound(column, "menu.coop_hint", {
		TextSize = Theme.TextSize.Small,
		TextColor3 = Colors.TextMuted,
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		LayoutOrder = 7,
	})

	Create.Text({
		Text = versionText,
		Font = Theme.Fonts.Small,
		TextSize = Theme.TextSize.Small,
		TextColor3 = Colors.TextMuted,
		AnchorPoint = Vector2.new(1, 1),
		Position = UDim2.new(1, -20, 1, -16),
		Size = UDim2.fromOffset(300, 18),
		TextXAlignment = Enum.TextXAlignment.Right,
		Parent = self.Frame,
	})

	Localization.LanguageChanged:Connect(function()
		if self.View then
			self:SetState(self.View)
		end
	end)
	return self
end

function MainMenu:SetVisible(visible: boolean)
	self.Frame.Visible = visible
end

function MainMenu:GetPrimaryButton(): GuiObject
	return if self.JoinButton.Visible then self.JoinButton
		elseif self.StartButton.Visible then self.StartButton
		else self.ReadyButton
end

function MainMenu:SetState(view)
	self.View = view
	local lobby = view.Phase == "Lobby"

	-- status line
	local status
	if view.Joining then
		status = Localization.T("menu.status.joining")
	elseif not lobby then
		status = Localization.T("menu.status.in_progress")
	elseif view.CountdownSeconds then
		status = Localization.T("menu.status.countdown", { seconds = view.CountdownSeconds })
	elseif view.IsHost then
		status = Localization.T("menu.status.host")
	else
		status = Localization.T("menu.status.waiting")
	end
	self.Status.Text = status

	-- recap (late join)
	self.Recap.Visible = not lobby and view.RecapKey ~= nil
	self.RecapQuest.Text = if view.QuestTitle then Localization.T(view.QuestTitle) else ""
	self.RecapText.Text = if view.RecapKey then Localization.T(view.RecapKey) else ""

	-- party
	for _, child in self.PartyList:GetChildren() do
		if child:IsA("GuiObject") then
			child:Destroy()
		end
	end
	for index, member in view.Party do
		local tags = {}
		if member.IsHost then
			table.insert(tags, Localization.T("menu.tag.host"))
		end
		if member.IsYou then
			table.insert(tags, Localization.T("menu.tag.you"))
		end
		local state
		if member.InGame then
			state = Localization.T("menu.tag.in_game")
		elseif lobby then
			state = Localization.T(if member.Ready then "menu.tag.ready" else "menu.tag.not_ready")
		else
			state = Localization.T("menu.tag.in_menu")
		end
		local row = Create.new("Frame", {
			BackgroundTransparency = 1,
			Size = UDim2.new(1, 0, 0, 24),
			LayoutOrder = index,
			Parent = self.PartyList,
		})
		Create.Text({
			Text = member.Name .. (if #tags > 0 then "  " .. table.concat(tags, " ") else ""),
			TextTruncate = Enum.TextTruncate.AtEnd,
			TextWrapped = false,
			Size = UDim2.new(0.68, 0, 1, 0),
			Parent = row,
		})
		Create.Text({
			Text = state,
			TextSize = Theme.TextSize.Small,
			TextColor3 = if member.Ready or member.InGame then Colors.Party else Colors.TextMuted,
			TextXAlignment = Enum.TextXAlignment.Right,
			Position = UDim2.fromScale(0.68, 0),
			Size = UDim2.new(0.32, 0, 1, 0),
			Parent = row,
		})
	end

	-- save state (Phase 7)
	local saveLines = {}
	if not view.DataLoaded then
		table.insert(saveLines, Localization.T("menu.save.loading"))
	end
	if lobby and view.HostCheckpoint then
		local key = if view.IsHost then "menu.save.continue_from" else "menu.save.host_continues"
		table.insert(saveLines, Localization.T(key, { checkpoint = view.HostCheckpoint }))
	end
	if lobby and view.ConfirmNewGame then
		table.insert(saveLines, Localization.T("menu.new_game_warning"))
	end
	if view.SaveStore == "Mock" then
		table.insert(saveLines, Localization.T("menu.save.mock"))
	elseif view.SaveStore == "Unavailable" then
		table.insert(saveLines, Localization.T("menu.save.unavailable"))
	end
	self.SaveInfo.Text = table.concat(saveLines, "\n")
	self.SaveInfo.Visible = #saveLines > 0
	self.SaveInfo.TextColor3 = if view.ConfirmNewGame or view.SaveStore == "Unavailable"
		then Colors.Warning
		else Colors.TextMuted

	-- buttons
	self.StartButton.Visible = lobby and view.IsHost
	Localization.Bind(self.StartButton, if view.HostCheckpoint then "menu.continue" else "menu.start")
	self.NewGameButton.Visible = lobby and view.IsHost and view.HostCheckpoint ~= nil
	Localization.Bind(self.NewGameButton, if view.ConfirmNewGame then "menu.new_game_confirm" else "menu.new_game")
	self.ReadyButton.Visible = lobby
	Localization.Bind(self.ReadyButton, if view.Ready then "menu.unready" else "menu.ready")
	self.JoinButton.Visible = not lobby
	self.JoinButton.Active = not view.Joining
	self.JoinButton.AutoButtonColor = false
	self.JoinButton.BackgroundTransparency = if view.Joining then 0.5 else 0.05
end

return MainMenu
