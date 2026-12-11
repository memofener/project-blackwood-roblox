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

-- Phase 9a: Arthur's workshop (World/Layout/Workshop; building-local -> world)
local workshop = WorldLayout.Workshop
local workshopFrame = WorldLayout.LotCFrame(workshop.Lot) * CFrame.new(0, 0.8 + workshop.FloorTop, 0)
local workshopSign = workshopFrame:PointToWorldSpace(Vector3.new(0, 10.1, -0.5))
local workshopArthur = workshopFrame:PointToWorldSpace(workshop.ArthurSpot)
local workshopBench = workshopFrame:PointToWorldSpace(workshop.Bench)
local scope = workshopBench + Vector3.new(0, 4.3, -0.55) -- the oscilloscope's screen
local photo = workshopBench + Vector3.new(-2.6, 4.0, 0.6) -- the photo frame beside it
local ridge = WorldLayout.RidgeSite
local ventStacks = ridge.LiftHouse.Center + Vector3.new(4, 28, 0)
local liftDoor = Vector3.new(ridge.LiftHouse.Center.X - ridge.LiftHouse.Size.X / 2, 5, ridge.LiftHouse.Center.Z)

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

	-- Phase 9a ---------------------------------------------------------------------------

	-- Friday morning (Chapter 2 starts). Chapter2 moves the party home and sets the clock
	-- while the screen is black (At 1).
	chapter2_intro = {
		Duration = 17,
		Skippable = true,
		Focus = {
			{ At = 0, Position = house.Position },
			{ At = 9.2, Position = workshopSign },
		},
		Shots = {
			shot(0, 9.5, Vector3.new(-34, 12, 232), Vector3.new(-26, 9, 222), houseDoor, houseDoor, 55),
			shot(9.5, 7.5, Vector3.new(-196, 9, 6), Vector3.new(-214, 8, 12), workshopSign, workshopSign, 55),
		},
		Fades = {
			{ At = 0, Duration = 3.6, From = 1, To = 1 },
			{ At = 3.6, Duration = 1.4, From = 1, To = 0 },
			{ At = 9, Duration = 0.5, From = 0, To = 1 },
			{ At = 9.5, Duration = 0.6, From = 1, To = 0 },
			{ At = 15.6, Duration = 1.4, From = 0, To = 1 },
		},
		Captions = {
			{ At = 4.2, Duration = 4.6, Text = "cut.ch2_intro.1" },
			{ At = 10, Duration = 5.4, Text = "cut.ch2_intro.2" },
		},
		Cards = {
			{ At = 0.4, Duration = 3, Label = "chapter.2.label", Title = "chapter.2.title" },
		},
	},

	-- Arthur plays Ethan's recording through his filters (Chapter 2, step restore).
	restoration = {
		Duration = 15,
		Skippable = true,
		Focus = { { At = 0, Position = workshopBench } },
		Shots = {
			shot(0, 7, workshopArthur + Vector3.new(4.5, 6.5, -4), workshopArthur + Vector3.new(2.5, 5.8, -1.5), scope,
				scope, 50),
			shot(7, 8, workshopArthur + Vector3.new(-2.4, 5, 1.7), workshopArthur + Vector3.new(-1.8, 4.7, 2.1), scope,
				scope, 38),
		},
		Fades = {
			{ At = 0, Duration = 0.8, From = 1, To = 0 },
			{ At = 14, Duration = 1, From = 0, To = 1 },
		},
		Captions = {
			{ At = 1, Duration = 5, Text = "cut.restore.1", Speaker = "npc.arthur.name" },
			{ At = 6.5, Duration = 4, Text = "cut.restore.2" },
			{ At = 10.6, Duration = 3.4, Text = "cut.restore.3", Speaker = "speaker.ethan_recording" },
		},
		Cards = {},
	},

	-- Evening: Arthur alone with an old photo. Night: the drive to the logging road.
	-- Chapter2 moves the party at At 0.8 (outside the shop) and At 12.8 (logging road).
	chapter2_end = {
		Duration = 19.5,
		Skippable = true,
		Focus = {
			{ At = 0, Position = workshopArthur },
			{ At = 12.5, Position = WorldLayout.DropOff.Position },
		},
		Shots = {
			shot(0, 7, workshopArthur + Vector3.new(5, 5.8, -5.5), workshopArthur + Vector3.new(3.5, 5.4, -3.5),
				workshopArthur + Vector3.new(0, 4.6, 0.5), workshopArthur + Vector3.new(-0.5, 4.4, 1), 50),
			shot(7, 5, workshopArthur + Vector3.new(-1.4, 4.6, 2.1), workshopArthur + Vector3.new(-1.9, 4.3, 3.1), photo,
				photo, 35),
		},
		Fades = {
			{ At = 0, Duration = 1.8, From = 1, To = 1 },
			{ At = 1.8, Duration = 1.2, From = 1, To = 0 },
			{ At = 11, Duration = 1, From = 0, To = 1 },
			{ At = 12, Duration = 7.5, From = 1, To = 1 },
		},
		Captions = {
			{ At = 2.6, Duration = 4.4, Text = "cut.ch2_end.1" },
			{ At = 7.6, Duration = 3.2, Text = "cut.ch2_end.2", Speaker = "npc.arthur.name" },
			{ At = 12.4, Duration = 3.4, Text = "cut.ch2_end.3" },
		},
		Cards = {
			{ At = 16, Duration = 3.5, Label = "chapter.2.complete", Title = "chapter.3.teaser" },
		},
	},

	-- The vent stacks on the ridge; home. Chapter3 moves the party at At 13.
	chapter3_end = {
		Duration = 18,
		Skippable = true,
		Focus = {
			{ At = 0, Position = ridge.Center },
			{ At = 12.8, Position = house.Position },
		},
		Shots = {
			shot(0, 7, Vector3.new(262, 22, -628), Vector3.new(270, 24, -634), ventStacks, ventStacks, 45),
			shot(7, 5.5, Vector3.new(318, 14, -640), Vector3.new(322, 13, -646), liftDoor, liftDoor, 45),
		},
		Fades = {
			{ At = 0, Duration = 1, From = 1, To = 0 },
			{ At = 12, Duration = 1, From = 0, To = 1 },
			{ At = 13, Duration = 5, From = 1, To = 1 },
		},
		Captions = {
			{ At = 1, Duration = 5.5, Text = "cut.ch3_end.1", Speaker = "npc.arthur.name" },
			{ At = 7, Duration = 4.8, Text = "cut.ch3_end.2" },
		},
		Cards = {
			{ At = 13.5, Duration = 4, Label = "chapter.3.complete", Title = "chapter.4.teaser" },
		},
	},
}
