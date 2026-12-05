--[[
	LightSwitch interaction
	Toggles every instance tagged "SwitchLight" whose LightGroup attribute matches the
	switch's LightGroup. Light objects toggle Enabled; BaseParts (bulbs, lamp shades)
	toggle between Neon (lit) and SmoothPlastic (off). Changes replicate to everyone.

	Attributes: LightGroup (string), LightOn (bool, maintained here)
]]

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Constants = require(Shared.Constants)

local NetServer = require(script.Parent.Parent.Net.NetServer)

local Attr = Constants.Attributes

local LightSwitch = {}

LightSwitch.ActionText = "prompt.switch"

local function applyGroup(group: string, on: boolean)
	for _, instance in CollectionService:GetTagged(Constants.Tags.SwitchLight) do
		if instance:GetAttribute(Attr.LightGroup) == group then
			if instance:IsA("Light") then
				instance.Enabled = on
			elseif instance:IsA("BasePart") then
				instance.Material = if on then Enum.Material.Neon else Enum.Material.SmoothPlastic
			end
		end
	end
end

function LightSwitch.Setup(switch: Instance)
	if switch:GetAttribute(Attr.LightOn) == nil then
		switch:SetAttribute(Attr.LightOn, true)
	end
end

function LightSwitch.Interact(_player: Player, switch: Instance)
	local group = switch:GetAttribute(Attr.LightGroup)
	if type(group) ~= "string" then
		return
	end
	local on = not (switch:GetAttribute(Attr.LightOn) == true)
	switch:SetAttribute(Attr.LightOn, on)
	applyGroup(group, on)
	if switch:IsA("BasePart") then
		NetServer.FireAllClients("PlaySound", "LightSwitch", switch.Position)
	end
end

return LightSwitch
