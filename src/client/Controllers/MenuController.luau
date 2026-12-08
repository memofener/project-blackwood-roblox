--[[
	MenuController
	Main menu and lobby on the client. While the local player is not in the game
	(Player.InGame ~= true) the menu is shown over the camera flight (CinematicController)
	and gameplay, movement, prompts and the HUD are blocked (ClientState reason "Menu").

	Lobby:  host -> "Start game" (LobbyStart); everyone -> Ready (LobbySetReady). When all
	        players are ready the server starts a short countdown.
	Saves:  when the host has a saved checkpoint (SessionState.HostCheckpoint) the start
	        button reads "Continue" and a "New game" button appears; it needs a second
	        click within a few seconds, because it resets the host's progress (Phase 7).
	Later:  a player who joins a running game sees a recap of the story so far and a
	        "Join" button (RequestJoinGame); the server spawns them next to the party.

	The server decides everything; this controller only shows state and sends requests.
]]

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Constants = require(Shared.Constants)
local Checkpoints = require(Shared.Data.Checkpoints)
local GameConfig = require(Shared.Config.Game)
local SaveData = require(Shared.Modules.SaveData)
local Quests = require(Shared.Data.Quests)
local Localization = require(Shared.Localization)

local Client = script.Parent.Parent
local NetClient = require(Client.Net.NetClient)
local ClientState = require(Client.Modules.ClientState)
local MainMenu = require(Client.UI.MainMenu)

local InputController = require(script.Parent.InputController)
local UIController = require(script.Parent.UIController)

local MenuController = {}

local Attr = Constants.Attributes
local Phases = Constants.Phases
local MENU_BLOCKS = { "Gameplay", "Movement", "Prompts", "Cursor", "Hud" }

local player = Players.LocalPlayer
local menu = nil
local sessionState: Instance? = nil
local joining = false
local settingsOpen = false
local confirmNewGameUntil = 0

-- seconds the "New game" button waits for the confirming second click
local CONFIRM_SECONDS = 5

local function isInGame(): boolean
	return player:GetAttribute(Attr.InGame) == true
end

local function buildView()
	local state = sessionState :: Instance
	local phase = state:GetAttribute(Attr.Phase) or Phases.Lobby
	local hostId = state:GetAttribute(Attr.HostUserId)

	local party = {}
	for _, member in Players:GetPlayers() do
		table.insert(party, {
			Name = member.DisplayName,
			IsHost = member.UserId == hostId,
			Ready = member:GetAttribute(Attr.Ready) == true,
			InGame = member:GetAttribute(Attr.InGame) == true,
			IsYou = member == player,
		})
	end
	table.sort(party, function(a, b)
		if a.IsHost ~= b.IsHost then
			return a.IsHost
		end
		return a.Name < b.Name
	end)

	local countdown = nil
	local endsAt = state:GetAttribute(Attr.StartCountdownEndsAt)
	if phase == Phases.Lobby and type(endsAt) == "number" then
		countdown = math.max(0, math.ceil(endsAt - workspace:GetServerTimeNow()))
	end

	local questTitle, recapKey = nil, nil
	if phase ~= Phases.Lobby then
		local questId = state:GetAttribute(Attr.QuestId)
		local stepIndex = state:GetAttribute(Attr.QuestStep)
		local quest = if type(questId) == "string" then Quests[questId] else nil
		local step = if quest and type(stepIndex) == "number" then quest.Steps[stepIndex] else nil
		if quest and step then
			questTitle = quest.Title
			recapKey = step.Recap
		else
			recapKey = "menu.recap.start"
		end
	end

	local checkpoint = SaveData.GetCheckpoint(Checkpoints, state:GetAttribute(Attr.HostCheckpoint))
	local saveStore = state:GetAttribute(Attr.SaveStore)

	return {
		Phase = phase,
		IsHost = player.UserId == hostId,
		Ready = player:GetAttribute(Attr.Ready) == true,
		Joining = joining,
		CountdownSeconds = countdown,
		Party = party,
		QuestTitle = questTitle,
		RecapKey = recapKey,
		HostCheckpoint = if checkpoint then checkpoint.Label else nil,
		DataLoaded = player:GetAttribute(Attr.DataLoaded) == true,
		SaveStore = if type(saveStore) == "string" then saveStore else nil,
		ConfirmNewGame = os.clock() < confirmNewGameUntil,
	}
end

local function refresh()
	if not menu or not sessionState then
		return
	end
	local inGame = isInGame()
	if inGame then
		joining = false
	end
	ClientState.Set("Menu", MENU_BLOCKS, not inGame)
	local visible = not inGame and not settingsOpen and player:GetAttribute(Attr.ClientLoaded) == true
	local wasVisible = menu.Frame.Visible
	menu:SetVisible(visible)
	if visible then
		menu:SetState(buildView())
		if not wasVisible and InputController.GetInputType() == "Gamepad" then
			GuiService.SelectedObject = menu:GetPrimaryButton()
		end
	elseif wasVisible and GuiService.SelectedObject and GuiService.SelectedObject:IsDescendantOf(menu.Frame) then
		GuiService.SelectedObject = nil
	end
end

function MenuController.Init()
	-- block gameplay from the very first frame: nobody has a character in the menu
	ClientState.Set("Menu", MENU_BLOCKS, not isInGame())
end

function MenuController.Start()
	local gui = UIController.CreateScreen("BlackwoodMenu", 9)
	menu = MainMenu.new(gui, {
		Start = function()
			confirmNewGameUntil = 0
			NetClient.Fire("LobbyStart", "Continue")
		end,
		NewGame = function()
			if os.clock() < confirmNewGameUntil then
				confirmNewGameUntil = 0
				NetClient.Fire("LobbyStart", "New")
				refresh()
				return
			end
			confirmNewGameUntil = os.clock() + CONFIRM_SECONDS
			refresh()
			task.delay(CONFIRM_SECONDS + 0.05, refresh)
		end,
		ToggleReady = function()
			NetClient.Fire("LobbySetReady", player:GetAttribute(Attr.Ready) ~= true)
		end,
		Join = function()
			if not joining then
				joining = true
				NetClient.Fire("RequestJoinGame")
				refresh()
				-- if the server did not take us in (e.g. a dropped request), allow a retry
				task.delay(6, function()
					if joining and not isInGame() then
						joining = false
						refresh()
					end
				end)
			end
		end,
		Settings = function()
			-- hide the main menu only once the settings really opened; otherwise the
			-- player would be left without any menu
			if UIController.OpenPause("Settings") then
				settingsOpen = true
				refresh()
			end
		end,
	}, "Blackwood " .. GameConfig.Version)

	UIController.PauseClosed:Connect(function()
		if settingsOpen then
			settingsOpen = false
			refresh()
		end
	end)

	local state = ReplicatedStorage:WaitForChild(Constants.Names.SessionState)
	sessionState = state
	for _, name in {
		Attr.Phase, Attr.HostUserId, Attr.StartCountdownEndsAt, Attr.QuestId, Attr.QuestStep,
		Attr.HostCheckpoint, Attr.SaveStore,
	} do
		state:GetAttributeChangedSignal(name):Connect(refresh)
	end
	local function watch(member: Player)
		for _, name in { Attr.Ready, Attr.InGame } do
			member:GetAttributeChangedSignal(name):Connect(refresh)
		end
	end
	Players.PlayerAdded:Connect(function(member)
		watch(member)
		refresh()
	end)
	Players.PlayerRemoving:Connect(function()
		task.defer(refresh)
	end)
	for _, member in Players:GetPlayers() do
		watch(member)
	end
	player:GetAttributeChangedSignal(Attr.ClientLoaded):Connect(refresh)
	player:GetAttributeChangedSignal(Attr.DataLoaded):Connect(refresh)
	Localization.LanguageChanged:Connect(refresh)
	refresh()

	-- countdown text
	task.spawn(function()
		while true do
			task.wait(0.25)
			if menu.Frame.Visible and type(state:GetAttribute(Attr.StartCountdownEndsAt)) == "number" then
				menu:SetState(buildView())
			end
		end
	end)
end

return MenuController
