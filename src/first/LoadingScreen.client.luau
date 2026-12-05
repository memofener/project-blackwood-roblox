--[[
	LoadingScreen (ReplicatedFirst)
	Runs before anything else replicates. Replaces Roblox's default loading screen and
	stays up until the session is actually usable:

	  1. the game has loaded (game:IsLoaded)
	  2. the server finished building the world (Workspace attribute WorldReady)
	  3. the session state exists (ReplicatedStorage.SessionState)
	  4. main menu: the area behind the menu (lookout tower) has streamed in, or
	     already in the game (Studio shortcut): the character and the ground under it

	Each wait has a timeout so a slow or failed step never traps the player behind the
	screen; the status line says what is still pending. When done it sets the client-only
	Player attribute "ClientLoaded" (the main menu appears then).

	Texts come from Shared/Localization, which can only be required once the game has
	loaded; until then the screen shows the title alone. The few names needed before that
	are written out here and kept in sync with Shared/Constants.
]]

local Players = game:GetService("Players")
local ReplicatedFirst = game:GetService("ReplicatedFirst")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local WORLD_READY_ATTRIBUTE = "WorldReady" -- Constants.Attributes.WorldReady
local CLIENT_LOADED_ATTRIBUTE = "ClientLoaded" -- Constants.Attributes.ClientLoaded
local IN_GAME_ATTRIBUTE = "InGame" -- Constants.Attributes.InGame
local SESSION_STATE = "SessionState" -- Constants.Names.SessionState
local MENU_VIEW_TARGET = Vector3.new(248, 0, -636) -- lookout tower base (Data/Cutscenes "menu")
local TIP_COUNT = 5 -- loading.tip.1 .. loading.tip.5

local WORLD_TIMEOUT = 90
local SESSION_TIMEOUT = 20
local CHARACTER_TIMEOUT = 60
local GROUND_TIMEOUT = 8
local MIN_DISPLAY_TIME = 2.5

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")
local started = os.clock()

local gui = Instance.new("ScreenGui")
gui.Name = "LoadingScreen"
gui.IgnoreGuiInset = true
gui.ResetOnSpawn = false
gui.DisplayOrder = 100
gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling

local background = Instance.new("CanvasGroup")
background.Name = "Background"
background.Size = UDim2.fromScale(1, 1)
background.BackgroundColor3 = Color3.fromRGB(6, 7, 9)
background.BorderSizePixel = 0
background.Parent = gui

local function label(text: string, font: Enum.Font, size: number, color: Color3, y: number, height: number): TextLabel
	local item = Instance.new("TextLabel")
	item.BackgroundTransparency = 1
	item.Text = text
	item.Font = font
	item.TextSize = size
	item.TextColor3 = color
	item.TextWrapped = true
	item.AnchorPoint = Vector2.new(0.5, 0.5)
	item.Position = UDim2.fromScale(0.5, y)
	item.Size = UDim2.new(0.8, 0, 0, height)
	item.Parent = background
	return item
end

label("BLACKWOOD", Enum.Font.SpecialElite, 64, Color3.fromRGB(228, 224, 214), 0.42, 72)
local tagline = label("", Enum.Font.GothamBold, 18, Color3.fromRGB(206, 168, 96), 0.5, 24)
local status = label("…", Enum.Font.Gotham, 15, Color3.fromRGB(148, 148, 142), 0.82, 20)
local tip = label("", Enum.Font.GothamMedium, 15, Color3.fromRGB(190, 186, 178), 0.88, 40)
tip.TextTransparency = 0.2

gui.Parent = playerGui
pcall(function()
	ReplicatedFirst:RemoveDefaultLoadingScreen()
end)

-- Waits for `check` to return true, re-checking on `signal` (and every 0.5 s). Returns
-- false on timeout.
local function waitFor(check: () -> boolean, signal: RBXScriptSignal?, timeout: number): boolean
	if check() then
		return true
	end
	local deadline = os.clock() + timeout
	local done = false
	local connection = if signal then signal:Connect(function()
		if check() then
			done = true
		end
	end) else nil
	while not done and os.clock() < deadline do
		task.wait(0.5)
		done = done or check()
	end
	if connection then
		connection:Disconnect()
	end
	return done
end

-- 1. assets and instances
if not game:IsLoaded() then
	game.Loaded:Wait()
end

-- From here on Shared has replicated completely.
local Localization = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Localization"))
local T = Localization.T
tagline.Text = T("loading.tagline")
tip.Text = T("loading.tip." .. math.random(1, TIP_COUNT))

-- 2. the world
status.Text = T("loading.world")
local worldReady = waitFor(function()
	return workspace:GetAttribute(WORLD_READY_ATTRIBUTE) == true
end, workspace:GetAttributeChangedSignal(WORLD_READY_ATTRIBUTE), WORLD_TIMEOUT)
if not worldReady then
	warn("[LoadingScreen] world was not ready in time; continuing anyway")
end

-- 3. the session
status.Text = T("loading.session")
local sessionState = ReplicatedStorage:WaitForChild(SESSION_STATE, SESSION_TIMEOUT)
if not sessionState then
	warn("[LoadingScreen] no session state yet; continuing anyway")
end
-- the server sets InGame right after joining; give it a moment
waitFor(function()
	return player:GetAttribute(IN_GAME_ATTRIBUTE) ~= nil
end, player:GetAttributeChangedSignal(IN_GAME_ATTRIBUTE), 5)

local params = RaycastParams.new()
params.FilterType = Enum.RaycastFilterType.Exclude

if player:GetAttribute(IN_GAME_ATTRIBUTE) == true then
	-- 4a. already in the game: the character, and the ground beneath it (StreamingEnabled)
	status.Text = T("loading.character")
	local hasCharacter = waitFor(function()
		local character = player.Character
		return character ~= nil and character:FindFirstChild("HumanoidRootPart") ~= nil
	end, player.CharacterAdded, CHARACTER_TIMEOUT)
	if hasCharacter then
		local character = player.Character :: Model
		local root = character:FindFirstChild("HumanoidRootPart") :: BasePart
		params.FilterDescendantsInstances = { character }
		waitFor(function()
			return workspace:Raycast(root.Position, Vector3.new(0, -60, 0), params) ~= nil
		end, nil, GROUND_TIMEOUT)
	else
		warn("[LoadingScreen] no character yet; continuing anyway")
	end
else
	-- 4b. main menu: the view behind the menu
	status.Text = T("loading.menu")
	waitFor(function()
		return workspace:Raycast(MENU_VIEW_TARGET + Vector3.new(0, 120, 0), Vector3.new(0, -200, 0), params) ~= nil
	end, nil, GROUND_TIMEOUT)
end

local remaining = MIN_DISPLAY_TIME - (os.clock() - started)
if remaining > 0 then
	task.wait(remaining)
end

status.Text = ""
player:SetAttribute(CLIENT_LOADED_ATTRIBUTE, true)
local fade = TweenService:Create(background, TweenInfo.new(1.4, Enum.EasingStyle.Sine), { GroupTransparency = 1 })
fade:Play()
fade.Completed:Wait()
gui:Destroy()
