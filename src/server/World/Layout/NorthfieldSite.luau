--[[
	NorthfieldSite
	Northfield Energy's fenced shaft west of the lookout clearing (WorldLayout.NorthfieldSite):
	the Phase 5 guard encounter, and the "fenced shaft" of Chapter 3 in the story bible.

	  - Terrain(): gravel yard and the survey trail from the clearing. Run after
	    Forest.Terrain (Forest keeps hills and trees out of the site and off the trail).
	  - Build(parent, rng): chain-link fence with an open gate, the shaft head with a steel
	    headframe, an enterable site office container (locked; a crowbar pries the door
	    open, Phase 6), a generator, crates, two floodlight masts (night lights) and
	    orange survey markers along the trail.

	Blockout geometry like the rest of the world (docs/ASSETS.md). The chain-link panels
	are see-through for guards (CanQuery off: sight rays pass), but they block movement.
	The guards themselves come from EnemyService.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Constants = require(Shared.Constants)
local WorldLayout = require(Shared.Data.WorldLayout)
local Builder = script.Parent.Parent.Builder
local Primitives = require(Builder.Primitives)
local Interactive = require(Builder.Interactive)
local Props = require(Builder.Props)
local TerrainBuilder = require(Builder.TerrainBuilder)
local Wall = require(Builder.Wall)

local Box = Primitives.Box
local M = Enum.Material
local Tags = Constants.Tags
local Attr = Constants.Attributes

local NorthfieldSite = {}

local site = WorldLayout.NorthfieldSite
local fence = site.Fence

local function rgb(r, g, b)
	return Color3.fromRGB(r, g, b)
end

local STEEL = rgb(118, 122, 126)
local RUST = rgb(146, 82, 46)
local CONCRETE = rgb(150, 148, 142)

function NorthfieldSite.Terrain()
	TerrainBuilder.PaintDisc(site.Center, site.Radius - 4, M.Ground)
	TerrainBuilder.Paint(fence.MinX, fence.MaxX, fence.MinZ, fence.MaxZ, M.Slate)
	local trail = site.Trail
	for index = 1, #trail - 1 do
		TerrainBuilder.PaintStrip(trail[index], trail[index + 1], site.TrailWidth, M.Ground)
	end
end

-- One chain-link run between two ground points (posts, see-through mesh, top rail, wire).
local function chainLink(parent: Instance, from: Vector3, to: Vector3)
	local length = (to - from).Magnitude
	if length < 0.5 then
		return
	end
	local frame = CFrame.lookAt(from, to)
	local posts = math.max(1, math.ceil(length / 8))
	for index = 0, posts do
		local point = from:Lerp(to, index / posts)
		Primitives.Post(parent, point, 8.2, 0.35, M.Metal, STEEL)
	end
	Box(parent, frame * CFrame.new(0, 3.9, -length / 2), Vector3.new(0.1, 7.4, length), M.Metal, STEEL, {
		Transparency = 0.62,
		CanQuery = false, -- guards (and players) see through the mesh
		CastShadow = false,
		Name = "ChainLink",
	})
	Box(parent, frame * CFrame.new(0, 7.7, -length / 2), Vector3.new(0.18, 0.18, length), M.Metal, STEEL)
	for _, y in { 8.25, 8.7 } do
		Box(parent, frame * CFrame.new(0, y, -length / 2), Vector3.new(0.06, 0.06, length), M.Metal,
			rgb(70, 72, 74), { CanCollide = false, CastShadow = false, Name = "BarbedWire" })
	end
end

local function buildFence(parent: Instance)
	local model = Primitives.Model(parent, "Fence")
	local minX, maxX, minZ, maxZ = fence.MinX, fence.MaxX, fence.MinZ, fence.MaxZ
	local gateHalf = fence.GateWidth / 2
	chainLink(model, Vector3.new(minX, 0, minZ), Vector3.new(maxX, 0, minZ))
	chainLink(model, Vector3.new(minX, 0, maxZ), Vector3.new(maxX, 0, maxZ))
	chainLink(model, Vector3.new(minX, 0, minZ), Vector3.new(minX, 0, maxZ))
	-- east side with the gate opening
	chainLink(model, Vector3.new(maxX, 0, minZ), Vector3.new(maxX, 0, fence.GateZ - gateHalf))
	chainLink(model, Vector3.new(maxX, 0, fence.GateZ + gateHalf), Vector3.new(maxX, 0, maxZ))

	-- gate posts and one leaf swung open against the inside of the fence
	for _, z in { fence.GateZ - gateHalf, fence.GateZ + gateHalf } do
		Primitives.Post(model, Vector3.new(maxX, 0, z), 9.5, 0.6, M.Metal, STEEL)
	end
	local hinge = Vector3.new(maxX, 0, fence.GateZ + gateHalf)
	local leafEnd = hinge + Vector3.new(-fence.GateWidth * 0.7, 0, fence.GateWidth * 0.7).Unit * fence.GateWidth
	chainLink(model, hinge - Vector3.new(0.4, 0, 0), leafEnd)

	-- warning sign outside the gate, readable when coming down the trail
	local signBase = Vector3.new(maxX + 4, 0, fence.GateZ - gateHalf - 4)
	Props.PostSign(model, CFrame.lookAt(signBase, signBase + Vector3.new(1, 0, 0)),
		"NORTHFIELD ENERGY\nSHAFT 2 - RESTRICTED AREA\nAUTHORIZED PERSONNEL ONLY", Vector2.new(9, 4.2), {
			Background = rgb(214, 218, 222), TextColor = rgb(26, 50, 92), Font = Enum.Font.GothamBold, Height = 3,
		})
end

local function buildShaft(parent: Instance)
	local model = Primitives.Model(parent, "ShaftHead")
	local pad = site.ShaftPad
	local center = pad.Center
	Box(model, CFrame.new(center + Vector3.new(0, 0.5, 0)), Vector3.new(pad.Size, 1, pad.Size), M.Concrete, CONCRETE)

	-- collar around the opening, closed by a steel grate
	local opening = 6
	local collarTop = 2.5
	for _, side in { { 0, -1 }, { 0, 1 }, { -1, 0 }, { 1, 0 } } do
		local offset = Vector3.new(side[1], 0, side[2]) * (opening / 2 + 0.5)
		local size = if side[1] == 0 then Vector3.new(opening + 2, collarTop - 1, 1) else Vector3.new(1, collarTop - 1, opening)
		Box(model, CFrame.new(center + offset + Vector3.new(0, 1 + (collarTop - 1) / 2, 0)), size, M.Concrete, rgb(128, 126, 120))
	end
	Box(model, CFrame.new(center + Vector3.new(0, collarTop - 0.1, 0)), Vector3.new(opening, 0.2, opening),
		M.DiamondPlate, rgb(70, 72, 74), { Name = "ShaftGrate" })
	-- a cold glow from far below
	local glow = Box(model, CFrame.new(center + Vector3.new(0, 0.4, 0)), Vector3.new(opening - 0.4, 0.2, opening - 0.4),
		M.Neon, rgb(60, 80, 150), { CanCollide = false, CastShadow = false, Name = "ShaftGlow" })
	Primitives.Light(glow, "PointLight", { Brightness = 0.8, Range = 12, Color = rgb(120, 140, 255), Shadows = false })

	-- headframe: four legs up to a platform with the sheave wheel
	local top = 20
	local platform = center + Vector3.new(0, top, 0)
	for _, corner in { { -1, -1 }, { -1, 1 }, { 1, -1 }, { 1, 1 } } do
		local foot = center + Vector3.new(corner[1] * 6.5, 1, corner[2] * 6.5)
		local head = platform + Vector3.new(corner[1] * 2, 0, corner[2] * 2)
		Primitives.Span(model, foot, head, 0.7, M.Metal, RUST)
	end
	for _, height in { 7, 13 } do
		local spread = 6.5 - (6.5 - 2) * (height - 1) / (top - 1)
		local y = center.Y + height
		local corners = {
			Vector3.new(center.X - spread, y, center.Z - spread),
			Vector3.new(center.X + spread, y, center.Z - spread),
			Vector3.new(center.X + spread, y, center.Z + spread),
			Vector3.new(center.X - spread, y, center.Z + spread),
		}
		for index = 1, 4 do
			Primitives.Span(model, corners[index], corners[index % 4 + 1], 0.35, M.Metal, RUST)
		end
	end
	Box(model, CFrame.new(platform + Vector3.new(0, 0.5, 0)), Vector3.new(5.5, 1, 5.5), M.Metal, RUST)
	Primitives.Cylinder(model, CFrame.new(platform + Vector3.new(0, 3, 0)), 0.6, 4.5, M.Metal, rgb(60, 60, 64))
	-- hoist cable down into the shaft
	Box(model, CFrame.new(center + Vector3.new(0, (collarTop + top + 3) / 2, 0)),
		Vector3.new(0.12, top + 3 - collarTop, 0.12), M.Metal, rgb(40, 40, 42), { CanCollide = false, CastShadow = false })
end

-- The site office: an enterable container (Phase 6, side quest northfield_office). The
-- door is locked; a crowbar pries it open (Door interaction, KeyItem). Inside: a desk with
-- the night-shift roster, a locker, a first aid kit and a ceiling light.
local function buildOffice(parent: Instance)
	local model = Primitives.Model(parent, "SiteOffice")
	local office = site.Office
	local center = office.Center
	local size = office.Size
	local floorY = 0.4
	local height = 7.6 -- floor to roof
	local thickness = 0.3
	local wallStyle = {
		Material = M.CorrodedMetal,
		Color = rgb(84, 96, 88),
		TrimColor = rgb(60, 66, 62),
		GlassColor = rgb(255, 214, 150),
		GlassTransparency = 0.35,
		LitWindows = true,
	}

	Box(model, CFrame.new(center.X, floorY / 2, center.Z), Vector3.new(size.X, floorY, size.Y), M.DiamondPlate,
		rgb(74, 78, 76))
	Box(model, CFrame.new(center.X, floorY + height + 0.15, center.Z), Vector3.new(size.X + 0.4, 0.3, size.Y + 0.4),
		M.CorrodedMetal, rgb(76, 86, 80))

	local function wall(position: Vector3, outside: Vector3, length: number, openings)
		local cf = CFrame.lookAt(position, position + outside)
		return Wall.Build(model, cf, length, height, thickness, openings, wallStyle)
	end
	local halfX, halfZ = size.X / 2, size.Y / 2
	-- front (+Z, faces the yard). Wall-local X runs along world -X here.
	local doors = wall(Vector3.new(center.X, floorY, center.Z + halfZ - thickness / 2), Vector3.zAxis, size.X, {
		{ X = 4, Y = 0, Width = 3, Height = 6.4, Kind = "Door" }, -- world x = center.X - 4
		{ X = -3, Y = 3.2, Width = 3.4, Height = 1.8, Kind = "Window" }, -- world x = center.X + 3
	})
	wall(Vector3.new(center.X, floorY, center.Z - halfZ + thickness / 2), -Vector3.zAxis, size.X, {})
	wall(Vector3.new(center.X - halfX + thickness / 2, floorY, center.Z), -Vector3.xAxis, size.Y - thickness * 2, {})
	wall(Vector3.new(center.X + halfX - thickness / 2, floorY, center.Z), Vector3.xAxis, size.Y - thickness * 2, {})

	Interactive.Door(model, doors[1], 3, 6.4, {
		Locked = true,
		LockedMessage = "locked.northfield_office",
		KeyItem = "crowbar",
		DoorId = "northfield_office",
		Material = M.Metal,
		Color = rgb(60, 66, 62),
		ObjectText = "obj.site_office",
	})

	local frontZ = center.Z + halfZ + 0.06
	Primitives.Sign(Box(model, CFrame.new(center.X + 3, floorY + 6.8, frontZ), Vector3.new(5, 0.9, 0.1),
		M.SmoothPlastic, rgb(214, 218, 222), { CanCollide = false, CastShadow = false }), Enum.NormalId.Front,
		"NORTHFIELD SITE OFFICE", { TextColor = rgb(26, 50, 92), Background = rgb(214, 218, 222) })

	-- inside: desk with the roster against the back wall, chair, locker, first aid kit
	local backZ = center.Z - halfZ + thickness
	local function floorAt(x: number, z: number, yaw: number?): CFrame
		return CFrame.new(x, floorY, z) * CFrame.Angles(0, yaw or 0, 0)
	end
	Props.Table(model, floorAt(center.X + 3, backZ + 1.1), Vector3.new(4.2, 2.6, 2), rgb(120, 122, 118))
	Props.Chair(model, floorAt(center.X + 3, backZ + 2.9), rgb(50, 52, 56))
	local roster = Props.Paper(model, floorAt(center.X + 2.2, backZ + 1.1) * CFrame.new(0, 2.6, 0), rgb(236, 232, 214))
	roster.Name = "Roster"
	roster:SetAttribute(Attr.ObjectText, "obj.clipboard")
	Interactive.Readable(roster, "northfield_roster", "prompt.read")
	Props.Radio(model, floorAt(center.X + 4.4, backZ + 1.4) * CFrame.new(0, 2.6, 0))
	Box(model, floorAt(center.X - halfX + thickness + 0.6, backZ + 1.4) * CFrame.new(0, 3, 0), Vector3.new(1.2, 6, 2.4),
		M.Metal, rgb(70, 86, 96), { Name = "Locker" })
	Interactive.Pickup(Props.FirstAidKit(model, floorAt(center.X - halfX + thickness + 2.2, backZ + 0.9)),
		"first_aid_kit", 1, "item.first_aid_kit")
	Props.CeilingLight(model, Vector3.new(center.X, floorY + height - 0.3, center.Z), {
		Brightness = 0.8,
		Range = 14,
		Color = rgb(255, 226, 190),
		Shadows = false,
	})
end

local function floodlight(parent: Instance, position: Vector3, aimAt: Vector3)
	local model = Primitives.Model(parent, "Floodlight")
	local height = 15
	Primitives.Post(model, position, height, 0.6, M.Metal, STEEL)
	local headPosition = position + Vector3.new(0, height + 0.4, 0)
	local head = Box(model, CFrame.lookAt(headPosition, aimAt), Vector3.new(2.2, 1.2, 0.8), M.Metal, rgb(52, 54, 56))
	local lens = Box(model, CFrame.lookAt(headPosition, aimAt) * CFrame.new(0, 0, -0.42), Vector3.new(1.9, 0.9, 0.06),
		M.SmoothPlastic, rgb(236, 240, 255), { CanCollide = false, CastShadow = false, Name = "Lens" })
	Primitives.Tag(lens, Tags.NightLamp)
	local light = Primitives.Light(head, "SpotLight", {
		Face = Enum.NormalId.Front,
		Brightness = 3,
		Range = 45,
		Angle = 95,
		Color = rgb(220, 232, 255),
		Shadows = true,
		Enabled = false,
	})
	Primitives.Tag(light, Tags.NightLight)
end

local function buildYard(parent: Instance)
	local model = Primitives.Model(parent, "Yard")
	-- generator with a fuel drum
	Box(model, CFrame.new(72, 1.6, -660), Vector3.new(4, 3.2, 3), M.Metal, rgb(176, 146, 40))
	Primitives.Cylinder(model, CFrame.new(72, 1.5, -664.5) * CFrame.Angles(0, 0, math.pi / 2), 3, 2.2, M.Metal,
		rgb(36, 70, 120))
	-- crate stacks (cover), clear of the patrol routes
	local crateColor = rgb(132, 104, 70)
	for _, spot in { Vector3.new(72, 0, -628), Vector3.new(118, 0, -629), Vector3.new(69, 0, -642) } do
		Box(model, CFrame.new(spot + Vector3.new(0, 2, 0)), Vector3.new(4, 4, 4), M.WoodPlanks, crateColor)
		Box(model, CFrame.new(spot + Vector3.new(0.4, 5.5, -0.3)) * CFrame.Angles(0, math.rad(12), 0),
			Vector3.new(3, 3, 3), M.WoodPlanks, crateColor)
	end
	-- floodlights aimed into the yard
	for _, area in site.LitAreas do
		floodlight(model, area.Position, site.Center)
	end
	-- Northfield pickup parked outside the fence
	local truck = Vector3.new(138, 0, -662)
	Props.ParkedCar(model, CFrame.lookAt(truck, truck + Vector3.new(0, 0, 1)), rgb(226, 228, 230), "Pickup")
end

-- Orange survey flags along the trail from the clearing to the gate.
local function buildTrail(parent: Instance, rng: Random)
	local model = Primitives.Model(parent, "SurveyTrail")
	local trail = site.Trail
	local flag = rgb(255, 110, 24)
	local side = 1
	for index = 1, #trail - 1 do
		local a, b = trail[index], trail[index + 1]
		local direction = (b - a).Unit
		local right = direction:Cross(Vector3.yAxis)
		local length = (b - a).Magnitude
		for distance = 4, length, 10 do
			local spot = a + direction * distance + right * side * (site.TrailWidth / 2 + 1 + rng:NextNumber(0, 0.8))
			Primitives.Post(model, spot, 3.2, 0.22, M.Wood, rgb(150, 120, 84))
			Box(model, CFrame.new(spot + Vector3.new(0, 2.9, 0)) * CFrame.Angles(0, rng:NextNumber(0, math.pi), 0),
				Vector3.new(0.05, 0.5, 0.9), M.Fabric, flag, { CanCollide = false, CastShadow = false, Name = "Flag" })
			side = -side
		end
	end
	local start = trail[1] + Vector3.new(-2, 0, -6)
	Props.PostSign(model, CFrame.lookAt(start, start + Vector3.new(1, 0, 0)), "NORTHFIELD ENERGY\nSURVEY LINE 7",
		Vector2.new(6, 2.6), { Background = rgb(214, 218, 222), TextColor = rgb(26, 50, 92), Height = 2.5 })
end

function NorthfieldSite.Build(parent: Instance, rng: Random): Model
	local model = Primitives.Model(parent, "NorthfieldSite")
	buildFence(model)
	buildShaft(model)
	buildOffice(model)
	buildYard(model)
	buildTrail(model, rng)
	return model
end

return NorthfieldSite
