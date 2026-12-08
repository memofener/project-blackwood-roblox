--[[
	Door interaction
	The tagged instance is the door panel (an anchored BasePart). Convention used by the
	world builder: the hinge is on the panel's local -X edge. Decorative parts (knob)
	are welded to the panel with WeldConstraints and are unanchored, so they follow.

	Attributes: Locked (bool), LockedMessage (localization key), Open (bool, maintained here),
	            KeyItem (item id: a player carrying it opens the lock for good, e.g. a crowbar),
	            DoorId (QuestService hears "DoorOpened" with this id the first time it opens)
	The door swings away from whoever opens it. The swing is tweened on the server: it is
	authoritative for collision and replicates to everyone.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Constants = require(Shared.Constants)
local InteractionConfig = require(Shared.Config.Interaction)

local NetServer = require(script.Parent.Parent.Net.NetServer)
local InventoryService = require(script.Parent.Parent.Services.InventoryService)
local PlayerService = require(script.Parent.Parent.Services.PlayerService)
local QuestService = require(script.Parent.Parent.Services.QuestService)

local Attr = Constants.Attributes
local DoorConfig = InteractionConfig.Door

local closedCFrames: { [BasePart]: CFrame } = {}

local Door = {}

Door.ActionText = "prompt.open"

function Door.Setup(panel: BasePart, prompt: ProximityPrompt)
	closedCFrames[panel] = panel.CFrame
	panel:SetAttribute(Attr.Open, false)
	prompt.ActionText = "prompt.open"
	panel.Destroying:Connect(function()
		closedCFrames[panel] = nil
	end)
end

function Door.Interact(player: Player, panel: BasePart, prompt: ProximityPrompt)
	if panel:GetAttribute(Attr.Locked) == true then
		local keyItem = panel:GetAttribute(Attr.KeyItem)
		if type(keyItem) == "string" and InventoryService.Has(player, keyItem) then
			-- pried open: unlocked for everyone from now on
			panel:SetAttribute(Attr.Locked, false)
			NetServer.FireAllClients("PlaySound", "PryOpen", panel.Position)
			NetServer.FireClient("Notify", player, { Key = "notify.door_pried", Kind = "Info" })
		else
			local message = panel:GetAttribute(Attr.LockedMessage) or DoorConfig.LockedMessage
			NetServer.FireClient("Notify", player, { Key = message, Kind = "Info" })
			NetServer.FireAllClients("PlaySound", "DoorLocked", panel.Position)
			return
		end
	end

	local closed = closedCFrames[panel]
	if not closed then
		return
	end
	local isOpen = panel:GetAttribute(Attr.Open) == true
	local target: CFrame

	if isOpen then
		target = closed
	else
		local _, _, root = PlayerService.GetAliveCharacter(player)
		local halfWidth = panel.Size.X / 2
		local hinge = closed * CFrame.new(-halfWidth, 0, 0)
		-- Positive Y rotation swings the free edge toward the panel's front (-Z).
		-- Swing away from the player: if they stand in front, swing to the back.
		local sign = 1
		if root then
			local toPlayer = root.Position - closed.Position
			if toPlayer:Dot(closed.LookVector) > 0 then
				sign = -1
			end
		end
		target = hinge * CFrame.Angles(0, math.rad(DoorConfig.OpenAngle) * sign, 0) * CFrame.new(halfWidth, 0, 0)
	end

	panel:SetAttribute(Attr.Open, not isOpen)
	prompt.ActionText = if isOpen then "prompt.open" else "prompt.close"
	local doorId = panel:GetAttribute(Attr.DoorId)
	if not isOpen and type(doorId) == "string" then
		QuestService.Notify("DoorOpened", doorId, player)
	end
	NetServer.FireAllClients("PlaySound", if isOpen then "DoorClose" else "DoorOpen", panel.Position)

	local tween = TweenService:Create(
		panel,
		TweenInfo.new(DoorConfig.TweenTime, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
		{ CFrame = target }
	)
	tween:Play()
	tween.Completed:Wait()
end

return Door
