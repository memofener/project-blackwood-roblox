--[[
	Cutscenes
	Camera timelines played in sync on every client (CutsceneService starts them on the
	server; CinematicController renders them). Times are seconds from the start.

	  Duration   total length
	  Skippable  players can vote to skip (all players in the game must agree)
	  Focus      streaming focus over time: the server moves each viewer's
	             ReplicationFocus here, so the area on screen is streamed in
	             (StreamingEnabled streams around the character otherwise)
	  Shots      camera moves: { At, Duration, From, To (CFrames), Fov }
	  Fades      black overlay: { At, Duration, From, To } (1 = black, 0 = clear)
	  Captions   subtitles: { At, Duration, Text (key), Speaker (key, optional) }
	  Cards      title cards: { At, Duration, Label (key), Title (key) }

	"menu" is not a story cutscene: it is the looping background of the main menu.
	Shot positions were chosen from the world layout but have NOT been reviewed in
	Studio yet (docs/BUGS.md); adjust them after the first playtest.
]]

local WorldLayout = require(script.Parent.WorldLayout)

local function shot(at: number, duration: number, fromPos: Vector3, toPos: Vector3, lookFrom: Vector3,
	lookTo: Vector3, fov: number)
	return {
		At = at,
		Duration = duration,
		From = CFrame.lookAt(fromPos, lookFrom),
		To = CFrame.lookAt(toPos, lookTo),
		Fov = fov,
	}
end

local lookout = WorldLayout.RangerLookout.Center
local tower = lookout + Vector3.new(18, 0, -14) -- tower base (see World/Layout/Forest)
local towerTop = tower + Vector3.new(0, 42, 0)
local house = WorldLayout.AnchorCFrame(WorldLayout.PlayerHouse)
local houseDoor = house:PointToWorldSpace(Vector3.new(-6, 4.5, 0)) -- front door (World/Layout/Residential)
local arthurSpot = lookout + Vector3.new(-14, 0, 19) -- where Arthur stands at the end of Chapter 1

return {
	menu = {
		Duration = 48,
		Loop = true,
		Focus = { { At = 0, Position = tower } },
		Shots = {
			shot(0, 24, Vector3.new(170, 75, -600), Vector3.new(185, 72, -690), towerTop, towerTop, 50),
			shot(24, 24, Vector3.new(320, 75, -680), Vector3.new(325, 78, -595), towerTop, towerTop, 50),
		},
		-- dip to black around the cut and the loop point
		Fades = {
			{ At = 0, Duration = 2, From = 1, To = 0 },
			{ At = 22.5, Duration = 1.5, From = 0, To = 1 },
			{ At = 24, Duration = 1.5, From = 1, To = 0 },
			{ At = 46.5, Duration = 1.5, From = 0, To = 1 },
		},
		Captions = {},
		Cards = {},
	},

	intro = {
		Duration = 34,
		Skippable = true,
		Focus = {
			{ At = 0, Position = lookout + Vector3.new(0, 0, 70) },
			{ At = 7.5, Position = Vector3.new(-100, 0, 0) },
			{ At = 15.5, Position = house.Position },
		},
		Shots = {
			-- the forest at night, the lookout's red beacon in the distance
			shot(0, 8, Vector3.new(214, 95, -420), Vector3.new(226, 82, -478), towerTop, towerTop, 50),
			-- Main Street
			shot(8, 8, Vector3.new(-150, 14, 6), Vector3.new(-95, 12, 4), Vector3.new(0, 9, -4),
				Vector3.new(40, 8, -6), 60),
			-- Maple Street, the house
			shot(16, 6, Vector3.new(-40, 10, 236), Vector3.new(-30, 8, 224), houseDoor, houseDoor, 55),
			-- the front door
			shot(22, 9, Vector3.new(-16, 6.5, 222), Vector3.new(-8, 5.5, 215), houseDoor, houseDoor, 50),
		},
		Fades = {
			{ At = 0, Duration = 1.5, From = 1, To = 0 },
			{ At = 7.4, Duration = 0.6, From = 0, To = 1 },
			{ At = 8, Duration = 0.6, From = 1, To = 0 },
			{ At = 15.4, Duration = 0.6, From = 0, To = 1 },
			{ At = 16, Duration = 0.6, From = 1, To = 0 },
			{ At = 21.6, Duration = 0.4, From = 0, To = 1 },
			{ At = 22, Duration = 0.5, From = 1, To = 0 },
			{ At = 29.5, Duration = 1.5, From = 0, To = 1 },
		},
		Captions = {
			{ At = 1, Duration = 5.5, Text = "cut.intro.1" },
			{ At = 8.6, Duration = 6.4, Text = "cut.intro.2" },
			{ At = 16.4, Duration = 5.3, Text = "cut.intro.3" },
			{ At = 22.4, Duration = 6, Text = "cut.intro.4" },
		},
		Cards = {
			{ At = 30.5, Duration = 3.5, Label = "chapter.1.label", Title = "chapter.1.title" },
		},
	},

	chapter1_end = {
		Duration = 18,
		Skippable = true,
		Focus = { { At = 0, Position = lookout } },
		Shots = {
			shot(0, 9, arthurSpot + Vector3.new(20, 5, 15), arthurSpot + Vector3.new(14, 5, 21),
				arthurSpot + Vector3.new(0, 4.5, 0), arthurSpot + Vector3.new(0, 5, 0), 55),
			shot(9, 9, arthurSpot + Vector3.new(10, 4, 7), arthurSpot + Vector3.new(8, 3, 3),
				tower + Vector3.new(0, 20, 0), towerTop + Vector3.new(0, 4, 0), 50),
		},
		Fades = {
			{ At = 0, Duration = 1, From = 1, To = 0 },
			{ At = 14.5, Duration = 1.5, From = 0, To = 1 },
		},
		Captions = {
			{ At = 1, Duration = 5, Text = "cut.ch1_end.1", Speaker = "npc.arthur.name" },
			{ At = 9.5, Duration = 4.5, Text = "cut.ch1_end.2" },
		},
		Cards = {
			{ At = 15, Duration = 3, Label = "chapter.1.complete", Title = "chapter.2.teaser" },
		},
	},
}
