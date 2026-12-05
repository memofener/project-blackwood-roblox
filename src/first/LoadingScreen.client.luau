--[[
	LoadingScreen (ReplicatedFirst)
	Runs before anything else replicates. Replaces Roblox's default loading screen and
	stays up until the session is actually playable:

	  1. the game has loaded (game:IsLoaded)
	  2. the server finished building the world (Workspace attribute WorldReady)
	  3. the local character exists and the ground under it has streamed in

	Each wait has a timeout so a slow or failed step never traps the player behind the
	screen; the status line says what is still pending. When done it sets the client-only
	Player attribute "ClientLoaded" (UIController shows the chapter card then).

	This script must not require Shared modules before they have replicated, so the few
	names it needs are written out here and kept in sync with Shared/Constants.
]]

local Players = game:GetService("Players")
local ReplicatedFirst = game:GetService("ReplicatedFirst")
local TweenService = game:GetService("TweenService")

local WORLD_READY_ATTRIBUTE = "WorldReady" -- Constants.Attributes.WorldReady
local CLIENT_LOADED_ATTRIBUTE = "ClientLoaded" -- Constants.Attributes.ClientLoaded

local WORLD_TIMEOUT = 90
local CHARACTER_TIMEOUT = 60
local GROUND_TIMEOUT = 8
local MIN_DISPLAY_TIME = 2.5

local TIPS = {
	"Press F to toggle your flashlight. Batteries do not last forever.",
	"Press V to switch between first and third person.",
	"Hold Shift to sprint. Running out of breath leaves you slow.",
	"Read everything. Blackwood keeps its secrets on paper.",
	"Stay close to your friends. Some things only come out when you are alone.",
}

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
label("THE MISSING", Enum.Font.GothamBold, 18, Color3.fromRGB(206, 168, 96), 0.5, 24)
local status = label("Loading...", Enum.Font.Gotham, 15, Color3.fromRGB(148, 148, 142), 0.82, 20)
local tip = label(TIPS[math.random(1, #TIPS)], Enum.Font.GothamMedium, 15, Color3.fromRGB(190, 186, 178), 0.88, 40)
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
status.Text = "Loading Blackwood..."
if not game:IsLoaded() then
	game.Loaded:Wait()
end

-- 2. the world
status.Text = "Waiting for the town to wake up..."
local worldReady = waitFor(function()
	return workspace:GetAttribute(WORLD_READY_ATTRIBUTE) == true
end, workspace:GetAttributeChangedSignal(WORLD_READY_ATTRIBUTE), WORLD_TIMEOUT)
if not worldReady then
	warn("[LoadingScreen] world was not ready in time; continuing anyway")
end

-- 3. the character, and the ground beneath it (StreamingEnabled)
status.Text = "Finding your way home..."
local hasCharacter = waitFor(function()
	local character = player.Character
	return character ~= nil and character:FindFirstChild("HumanoidRootPart") ~= nil
end, player.CharacterAdded, CHARACTER_TIMEOUT)

if hasCharacter then
	local character = player.Character :: Model
	local root = character:FindFirstChild("HumanoidRootPart") :: BasePart
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { character }
	waitFor(function()
		return workspace:Raycast(root.Position, Vector3.new(0, -60, 0), params) ~= nil
	end, nil, GROUND_TIMEOUT)
else
	warn("[LoadingScreen] no character yet; continuing anyway")
end

local remaining = MIN_DISPLAY_TIME - (os.clock() - started)
if remaining > 0 then
	task.wait(remaining)
end

status.Text = ""
local fade = TweenService:Create(background, TweenInfo.new(1.4, Enum.EasingStyle.Sine), { GroupTransparency = 1 })
fade:Play()
fade.Completed:Wait()
gui:Destroy()
player:SetAttribute(CLIENT_LOADED_ATTRIBUTE, true)
