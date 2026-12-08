--[[
	KeyNames
	Display names for bound inputs (pause menu controls list, tutorial hints).
	Keyboard bindings can also be mouse buttons (Enum.UserInputType.MouseButton1/2/3),
	which UserInputService:GetStringForKeyCode cannot name.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Localization = require(ReplicatedStorage:WaitForChild("Shared").Localization)

local KeyNames = {}

local MOUSE_BUTTONS = {
	MouseButton1 = "key.mouse_left",
	MouseButton2 = "key.mouse_right",
	MouseButton3 = "key.mouse_middle",
}

-- A keyboard key or mouse button, as the player's keyboard layout shows it.
function KeyNames.Keyboard(input: EnumItem): string
	if input.EnumType == Enum.UserInputType then
		local key = MOUSE_BUTTONS[input.Name]
		return if key then Localization.T(key) else input.Name
	end
	local text = UserInputService:GetStringForKeyCode(input :: any)
	return if text and text ~= "" then text else input.Name
end

-- A gamepad button without the "Button" prefix (ButtonR1 -> R1).
function KeyNames.Gamepad(input: EnumItem): string
	return (input.Name:gsub("^Button", ""))
end

return KeyNames
