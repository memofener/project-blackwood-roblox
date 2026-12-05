--[[
	Theme
	Colours, fonts and sizes for every Blackwood UI element. Muted, slightly warm palette:
	the UI should feel like part of a dark small-town night, not a sci-fi overlay.
]]

local function rgb(r, g, b)
	return Color3.fromRGB(r, g, b)
end

return {
	Colors = {
		Background = rgb(10, 11, 14),
		Panel = rgb(18, 20, 24),
		PanelLight = rgb(30, 33, 38),
		Stroke = rgb(70, 72, 76),
		Text = rgb(228, 224, 214),
		TextMuted = rgb(148, 148, 142),
		Accent = rgb(206, 168, 96), -- amber, objectives and highlights
		Danger = rgb(186, 48, 44),
		Health = rgb(176, 52, 48),
		Stamina = rgb(170, 186, 196),
		Battery = rgb(214, 176, 82),
		BatteryLow = rgb(196, 70, 50),
		Party = rgb(120, 170, 140),
		Item = rgb(214, 176, 82),
		Warning = rgb(210, 120, 60),
	},

	Fonts = {
		Title = Enum.Font.SpecialElite, -- typewriter: titles, location cards
		Heading = Enum.Font.GothamBold,
		Body = Enum.Font.GothamMedium,
		Small = Enum.Font.Gotham,
		Note = Enum.Font.PatrickHand, -- handwritten notes
		Newspaper = Enum.Font.Merriweather,
		Log = Enum.Font.SpecialElite,
		Poster = Enum.Font.GothamBlack,
	},

	TextSize = {
		Small = 13,
		Body = 16,
		Heading = 20,
		Title = 40,
	},

	CornerRadius = UDim.new(0, 6),
	PanelTransparency = 0.18,
}
