--[[
	FocusService
	Decides what the server streams to each player (StreamingEnabled).

	Normally a player's character is the streaming focus. Two situations need more:
	  - Main menu: players without a character watch a camera flight around the lookout
	    tower, so that area has to be streamed to them (menu focus).
	  - Cutscenes: the camera shows places far away from the characters, so the server
	    moves a focus part along the cutscene (CutsceneService calls SetCutsceneFocus).

	Player.ReplicationFocus is set per player:
	  cutscene playing and player in the game  -> cutscene focus part
	  player not in the game (main menu)       -> menu focus part
	  otherwise                                -> nil (the character, Roblox default)

	RequestStreamAroundAsync is used as a prefetch whenever a focus moves, so the next
	shot is already loaded when it starts (best effort; failures are only logged).
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Constants = require(Shared.Constants)
local Cutscenes = require(Shared.Data.Cutscenes)

local Attr = Constants.Attributes

local FocusService = {}

local folder: Folder
local menuPart: Part
local cutscenePart: Part
local cutsceneActive = false

local function makePart(name: string, position: Vector3): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.Transparency = 1
	part.Size = Vector3.new(1, 1, 1)
	part.Position = position
	part.Parent = folder
	return part
end

local function prefetch(player: Player, position: Vector3)
	task.spawn(function()
		local ok, err = pcall(function()
			player:RequestStreamAroundAsync(position, 4)
		end)
		if not ok and player.Parent == Players then
			warn("[FocusService] RequestStreamAroundAsync failed:", err)
		end
	end)
end

local function isInGame(player: Player): boolean
	return player:GetAttribute(Attr.InGame) == true
end

-- Applies the right focus for one player. Called on every state change.
function FocusService.Refresh(player: Player)
	if player.Parent ~= Players then
		return
	end
	local target: BasePart? = nil
	if cutsceneActive and isInGame(player) then
		target = cutscenePart
	elseif not isInGame(player) then
		target = menuPart
	end
	if player.ReplicationFocus ~= target then
		player.ReplicationFocus = target
		if target then
			prefetch(player, target.Position)
		end
	end
end

function FocusService.RefreshAll()
	for _, player in Players:GetPlayers() do
		FocusService.Refresh(player)
	end
end

-- Moves the shared cutscene focus. nil ends cutscene focus for everyone.
function FocusService.SetCutsceneFocus(position: Vector3?)
	if position then
		cutscenePart.Position = position
		cutsceneActive = true
		for _, player in Players:GetPlayers() do
			if isInGame(player) then
				prefetch(player, position)
			end
		end
	else
		cutsceneActive = false
	end
	FocusService.RefreshAll()
end

function FocusService.Init()
	local existing = workspace:FindFirstChild(Constants.Names.CutsceneFocus)
	if existing then
		existing:Destroy()
	end
	folder = Instance.new("Folder")
	folder.Name = Constants.Names.CutsceneFocus
	folder.Parent = workspace

	local menuFocus = Cutscenes.menu.Focus[1].Position
	menuPart = makePart("MenuFocus", menuFocus)
	cutscenePart = makePart("CutsceneFocus", menuFocus)

	local function watch(player: Player)
		player:GetAttributeChangedSignal(Attr.InGame):Connect(function()
			FocusService.Refresh(player)
		end)
		FocusService.Refresh(player)
	end
	Players.PlayerAdded:Connect(watch)
	for _, player in Players:GetPlayers() do
		watch(player)
	end
end

return FocusService
