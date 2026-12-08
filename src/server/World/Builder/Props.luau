--[[
	Props
	Street furniture, vehicles and interior furniture built from primitives.

	These are BLOCKOUT props: proportions, placement and lighting are final-intent, but the
	geometry is meant to be swapped for proper meshes (see docs/ASSETS.md). Every function
	takes `base`, a CFrame at the prop's floor contact point whose LookVector is the prop's
	front, so props can be placed and rotated freely.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Constants = require(ReplicatedStorage:WaitForChild("Shared").Constants)
local Primitives = require(script.Parent.Primitives)
local Interactive = require(script.Parent.Interactive)

local Tags = Constants.Tags
local Box = Primitives.Box
local M = Enum.Material

local Props = {}

local function rgb(r, g, b)
	return Color3.fromRGB(r, g, b)
end

local function at(base: CFrame, x: number, y: number, z: number): CFrame
	return base * CFrame.new(x, y, z)
end

local DECOR = { CanCollide = false, CastShadow = false }

-- Street ---------------------------------------------------------------------------------

-- Cobra-head street light. LookVector = direction the arm reaches (over the road).
function Props.StreetLight(parent: Instance, base: CFrame, options)
	options = options or {}
	local model = Primitives.Model(parent, "StreetLight")
	local poleColor = rgb(58, 60, 62)
	Primitives.Post(model, base.Position, 18, 0.7, M.Metal, poleColor)
	Box(model, at(base, 0, 17.6, -2.6), Vector3.new(0.4, 0.4, 5.2), M.Metal, poleColor)
	local head = Box(model, at(base, 0, 17.4, -5.4), Vector3.new(1.4, 0.5, 2.4), M.Metal, rgb(70, 72, 74))
	local lens = Box(model, at(base, 0, 17.1, -5.4), Vector3.new(1.1, 0.15, 1.9), M.SmoothPlastic,
		rgb(255, 196, 128), DECOR)
	Primitives.Tag(lens, Tags.NightLamp)
	local light = Primitives.Light(head, "SpotLight", {
		Face = Enum.NormalId.Bottom,
		Brightness = 2.2,
		Range = 42,
		Angle = 110,
		Color = rgb(255, 190, 130),
		Shadows = false,
		Enabled = false,
	})
	Primitives.Tag(light, Tags.NightLight)
	if options.Flicker then
		Primitives.Tag(light, Tags.FlickerLight)
	end
	return model
end

function Props.Hydrant(parent: Instance, base: CFrame)
	local red = rgb(150, 38, 32)
	Primitives.Post(parent, base.Position, 2.4, 1, M.Metal, red)
	Box(parent, at(base, 0, 1.6, 0), Vector3.new(1.6, 0.45, 0.45), M.Metal, red)
	Primitives.Ball(parent, (at(base, 0, 2.5, 0)).Position, 0.9, M.Metal, red)
end

function Props.Bench(parent: Instance, base: CFrame)
	local wood = rgb(96, 70, 48)
	local iron = rgb(40, 40, 42)
	Box(parent, at(base, 0, 1.6, 0), Vector3.new(6, 0.25, 1.6), M.WoodPlanks, wood)
	Box(parent, at(base, 0, 2.8, 0.75), Vector3.new(6, 1.6, 0.2), M.WoodPlanks, wood)
	for _, x in { -2.6, 2.6 } do
		Box(parent, at(base, x, 0.8, 0), Vector3.new(0.25, 1.6, 1.5), M.Metal, iron)
	end
end

function Props.TrashCan(parent: Instance, base: CFrame)
	Primitives.Post(parent, base.Position, 3.2, 2, M.Metal, rgb(46, 58, 50))
	Primitives.Post(parent, base.Position + Vector3.new(0, 3.2, 0), 0.3, 2.2, M.Metal, rgb(38, 46, 40))
end

function Props.Mailbox(parent: Instance, base: CFrame)
	Box(parent, at(base, 0, 1.75, 0), Vector3.new(0.4, 3.5, 0.4), M.Wood, rgb(90, 76, 60))
	Box(parent, at(base, 0, 3.8, 0), Vector3.new(1, 1, 1.8), M.Metal, rgb(48, 52, 58))
	Box(parent, at(base, 0.55, 4.2, 0.2), Vector3.new(0.08, 0.7, 0.2), M.Metal, rgb(160, 40, 34), DECOR)
end

function Props.NewspaperBox(parent: Instance, base: CFrame, color: Color3)
	Box(parent, at(base, 0, 1.9, 0), Vector3.new(1.8, 3.8, 1.6), M.Metal, color)
	Box(parent, at(base, 0, 2.9, -0.82), Vector3.new(1.3, 0.9, 0.05), M.Glass, rgb(90, 96, 100),
		{ Transparency = 0.3, CanCollide = false })
end

function Props.Dumpster(parent: Instance, base: CFrame)
	local green = rgb(40, 64, 48)
	Box(parent, at(base, 0, 2.2, 0), Vector3.new(9, 4.4, 5), M.Metal, green)
	Box(parent, at(base, 0, 4.55, 0.3), Vector3.new(9.2, 0.3, 5.4), M.Metal, rgb(36, 40, 38))
end

-- Simple sedan / pickup blockout. LookVector = vehicle front.
function Props.ParkedCar(parent: Instance, base: CFrame, color: Color3, kind: string?)
	local model = Primitives.Model(parent, "ParkedCar")
	local isTruck = kind == "Pickup"
	local length = if isTruck then 17 else 15
	Box(model, at(base, 0, 2.15, 0), Vector3.new(6.4, 2.1, length), M.SmoothPlastic, color, { Reflectance = 0.06 })
	local cabinZ = if isTruck then -1.2 else 0.6
	local cabinLength = if isTruck then 6 else 7.5
	Box(model, at(base, 0, 4.1, cabinZ), Vector3.new(5.8, 1.9, cabinLength), M.SmoothPlastic, color)
	Box(model, at(base, 0, 4.15, cabinZ), Vector3.new(5.9, 1.4, cabinLength - 1.2), M.Glass, rgb(30, 36, 42),
		{ Transparency = 0.15, Reflectance = 0.2, CastShadow = false })
	if isTruck then
		Box(model, at(base, 0, 3.6, 5.2), Vector3.new(6.2, 1, 6.2), M.Metal, color)
	end
	local tire = rgb(24, 24, 26)
	local wheelZ = length / 2 - 3
	for _, x in { -3.05, 3.05 } do
		for _, z in { -wheelZ, wheelZ } do
			Primitives.Cylinder(model, at(base, x, 1.25, z), 1, 2.5, M.SmoothPlastic, tire)
		end
	end
	for _, x in { -2.3, 2.3 } do
		Box(model, at(base, x, 2.6, -length / 2 - 0.02), Vector3.new(1.2, 0.6, 0.1), M.SmoothPlastic,
			rgb(210, 208, 196), DECOR)
		Box(model, at(base, x, 2.6, length / 2 + 0.02), Vector3.new(1.2, 0.5, 0.1), M.SmoothPlastic,
			rgb(120, 24, 24), DECOR)
	end
	return model
end

-- Two-way street name sign.
function Props.StreetSign(parent: Instance, base: CFrame, nameA: string, nameB: string)
	Primitives.Post(parent, base.Position, 10, 0.35, M.Metal, rgb(70, 72, 74))
	local options = { Font = Enum.Font.GothamBold, TextColor = rgb(236, 236, 230), Background = rgb(26, 82, 50) }
	local a = Box(parent, at(base, 0, 9.6, 0), Vector3.new(5, 0.9, 0.12), M.Metal, rgb(26, 82, 50))
	Primitives.Sign(a, Enum.NormalId.Front, nameA, options)
	Primitives.Sign(a, Enum.NormalId.Back, nameA, options)
	local b = Box(parent, base * CFrame.new(0, 10.6, 0) * CFrame.Angles(0, math.pi / 2, 0),
		Vector3.new(5, 0.9, 0.12), M.Metal, rgb(26, 82, 50))
	Primitives.Sign(b, Enum.NormalId.Front, nameB, options)
	Primitives.Sign(b, Enum.NormalId.Back, nameB, options)
end

-- Generic post-mounted sign panel. Text faces the LookVector direction.
function Props.PostSign(parent: Instance, base: CFrame, text: string, size: Vector2, options)
	options = options or {}
	local height = options.Height or 7
	for _, x in { -size.X / 2 + 0.4, size.X / 2 - 0.4 } do
		Box(parent, at(base, x, (height + size.Y) / 2, 0.1), Vector3.new(0.3, height + size.Y, 0.3),
			M.Wood, rgb(80, 66, 52))
	end
	local panel = Box(parent, at(base, 0, height + size.Y / 2, 0), Vector3.new(size.X, size.Y, 0.2),
		M.SmoothPlastic, options.Background or rgb(232, 226, 210))
	Primitives.Sign(panel, Enum.NormalId.Front, text, {
		Font = options.Font or Enum.Font.GothamBold,
		TextColor = options.TextColor or rgb(30, 30, 30),
		Background = options.Background or rgb(232, 226, 210),
		Glow = options.Glow,
	})
	return panel
end

-- Sawhorse barricade with a sign (road closures at map edges).
function Props.Barricade(parent: Instance, base: CFrame, text: string?)
	local white = rgb(220, 216, 206)
	local orange = rgb(196, 92, 36)
	for _, x in { -4, 4 } do
		Box(parent, at(base, x, 1.6, 0), Vector3.new(0.4, 3.2, 1.6), M.Wood, white)
	end
	for index, y in { 2.2, 3.4 } do
		local bar = Box(parent, at(base, 0, y, 0), Vector3.new(10, 0.7, 0.25), M.SmoothPlastic,
			if index == 1 then orange else white)
		bar.Name = "Bar"
	end
	if text then
		local panel = Box(parent, at(base, 0, 5.6, 0), Vector3.new(7, 2.6, 0.2), M.SmoothPlastic, orange)
		Primitives.Sign(panel, Enum.NormalId.Front, text, { TextColor = rgb(20, 20, 20), Background = orange })
		Primitives.Sign(panel, Enum.NormalId.Back, text, { TextColor = rgb(20, 20, 20), Background = orange })
	end
end

-- Blinking amber signal hanging over an intersection.
function Props.BlinkingSignal(parent: Instance, position: Vector3)
	local housing = Box(parent, CFrame.new(position), Vector3.new(1.4, 3.6, 1.4), M.Metal, rgb(40, 40, 30))
	for _, face in { Vector3.new(0, 0, -0.72), Vector3.new(0, 0, 0.72), Vector3.new(-0.72, 0, 0), Vector3.new(0.72, 0, 0) } do
		local lamp = Box(parent, CFrame.new(position + face), Vector3.new(0.8, 0.8, 0.8), M.Neon,
			rgb(255, 168, 40), DECOR)
		Primitives.Tag(lamp, Tags.BlinkLight)
	end
	local light = Primitives.Light(housing, "PointLight", {
		Brightness = 1.4,
		Range = 22,
		Color = rgb(255, 160, 50),
		Shadows = false,
	})
	Primitives.Tag(light, Tags.BlinkLight)
end

-- Wooden utility pole; returns the attachment points for wires.
function Props.UtilityPole(parent: Instance, bottom: Vector3, crossDirection: Vector3)
	local wood = rgb(78, 62, 48)
	Primitives.Post(parent, bottom, 26, 0.9, M.Wood, wood)
	local cross = CFrame.lookAt(bottom + Vector3.new(0, 24, 0), bottom + Vector3.new(0, 24, 0) + crossDirection)
	local arm = Box(parent, cross, Vector3.new(0.5, 0.5, 7), M.Wood, wood)
	local attachments = {}
	for _, offset in { -3, 0, 3 } do
		local attachment = Instance.new("Attachment")
		-- X axis points down so Beam curve control points make the wire sag.
		attachment.CFrame = CFrame.new(0, 0.35, offset) * CFrame.Angles(0, 0, -math.pi / 2)
		attachment.Parent = arm
		table.insert(attachments, attachment)
	end
	return attachments
end

function Props.Wire(a: Attachment, b: Attachment, parent: Instance)
	local beam = Instance.new("Beam")
	beam.Attachment0 = a
	beam.Attachment1 = b
	beam.Color = ColorSequence.new(rgb(18, 18, 18))
	beam.Width0 = 0.12
	beam.Width1 = 0.12
	beam.FaceCamera = true
	beam.Segments = 12
	-- Control points: A0 + Axis0 * CurveSize0 and A1 - Axis1 * CurveSize1 (both axes point down).
	beam.CurveSize0 = 3
	beam.CurveSize1 = -3
	beam.LightInfluence = 1
	beam.Parent = parent
	return beam
end

-- Picket fence run between two ground points.
function Props.Fence(parent: Instance, from: Vector3, to: Vector3, color: Color3?)
	local paint = color or rgb(214, 210, 198)
	local direction = to - from
	local length = direction.Magnitude
	local frame = CFrame.lookAt(from, to)
	for _, y in { 1.2, 2.6 } do
		Box(parent, frame * CFrame.new(0, y, -length / 2), Vector3.new(0.2, 0.35, length), M.Wood, paint)
	end
	local count = math.max(1, math.floor(length / 1.6))
	for index = 0, count do
		local z = -length * index / count
		Box(parent, frame * CFrame.new(0, 1.7, z), Vector3.new(0.3, 3.4, 0.6), M.Wood, paint)
	end
end

--[[
	Chain-link fence run between two ground points (Phase 8a; Layout/NorthfieldSite has
	its own older copy). The mesh is see-through for guards and cameras (CanQuery off:
	sight rays pass) but blocks movement. options = { Height (default 8), Color,
	ClimbBlock (studs: an invisible wall above the fence up to this height, so nobody
	climbs over from a vehicle roof) }
]]
function Props.ChainLink(parent: Instance, from: Vector3, to: Vector3, options)
	options = options or {}
	local length = (to - from).Magnitude
	if length < 0.5 then
		return
	end
	local height = options.Height or 8
	local steel = options.Color or rgb(118, 122, 126)
	local frame = CFrame.lookAt(from, to)
	local posts = math.max(1, math.ceil(length / 8))
	for index = 0, posts do
		Primitives.Post(parent, from:Lerp(to, index / posts), height + 0.2, 0.35, M.Metal, steel)
	end
	Box(parent, frame * CFrame.new(0, (height - 0.6) / 2 + 0.2, -length / 2), Vector3.new(0.1, height - 0.6, length),
		M.Metal, steel, { Transparency = 0.62, CanQuery = false, CastShadow = false, Name = "ChainLink" })
	Box(parent, frame * CFrame.new(0, height - 0.3, -length / 2), Vector3.new(0.18, 0.18, length), M.Metal, steel)
	for _, y in { height + 0.25, height + 0.7 } do
		Box(parent, frame * CFrame.new(0, y, -length / 2), Vector3.new(0.06, 0.06, length), M.Metal,
			rgb(70, 72, 74), { CanCollide = false, CastShadow = false, Name = "BarbedWire" })
	end
	if options.ClimbBlock and options.ClimbBlock > height then
		local extra = options.ClimbBlock - height
		Box(parent, frame * CFrame.new(0, height + extra / 2, -length / 2), Vector3.new(0.4, extra, length),
			M.SmoothPlastic, rgb(0, 0, 0), {
				Transparency = 1, CanQuery = false, CastShadow = false, Name = "ClimbBlocker",
			})
	end
end

-- Floodlight mast aimed at a point; lit at night (NightLight / NightLamp tags).
function Props.Floodlight(parent: Instance, position: Vector3, aimAt: Vector3, height: number?)
	local model = Primitives.Model(parent, "Floodlight")
	local mast = height or 15
	local steel = rgb(118, 122, 126)
	Primitives.Post(model, position, mast, 0.6, M.Metal, steel)
	local headPosition = position + Vector3.new(0, mast + 0.4, 0)
	local aim = CFrame.lookAt(headPosition, aimAt)
	local head = Box(model, aim, Vector3.new(2.2, 1.2, 0.8), M.Metal, rgb(52, 54, 56))
	local lens = Box(model, aim * CFrame.new(0, 0, -0.42), Vector3.new(1.9, 0.9, 0.06), M.SmoothPlastic,
		rgb(236, 240, 255), { CanCollide = false, CastShadow = false, Name = "Lens" })
	Primitives.Tag(lens, Tags.NightLamp)
	local light = Primitives.Light(head, "SpotLight", {
		Face = Enum.NormalId.Front,
		Brightness = 3,
		Range = 48,
		Angle = 95,
		Color = rgb(220, 232, 255),
		Shadows = false,
		Enabled = false,
	})
	Primitives.Tag(light, Tags.NightLight)
	return model
end

-- Corkboard on two legs with a readable poster (bulletin board).
function Props.BulletinBoard(parent: Instance, base: CFrame, documentId: string)
	local wood = rgb(84, 64, 46)
	for _, x in { -2.4, 2.4 } do
		Box(parent, at(base, x, 3, 0), Vector3.new(0.35, 6, 0.35), M.Wood, wood)
	end
	Box(parent, at(base, 0, 4.4, 0), Vector3.new(5.6, 3.4, 0.3), M.Fabric, rgb(150, 112, 76))
	local poster = Box(parent, at(base, -0.8, 4.5, -0.2), Vector3.new(1.7, 2.3, 0.05), M.SmoothPlastic,
		rgb(236, 232, 220))
	Primitives.Sign(poster, Enum.NormalId.Front, "MISSING", {
		Font = Enum.Font.GothamBlack, TextColor = rgb(20, 20, 20), Background = rgb(236, 232, 220), Padding = 0.35,
	})
	Interactive.Readable(poster, documentId)
	local flyer = Box(parent, at(base, 1.2, 4.3, -0.2), Vector3.new(1.4, 1.8, 0.05), M.SmoothPlastic,
		rgb(214, 220, 196), DECOR)
	Primitives.Sign(flyer, Enum.NormalId.Front, "LOST DOG\nCALL 555-0142", {
		Font = Enum.Font.Gotham, TextColor = rgb(40, 40, 40), Background = rgb(214, 220, 196), Padding = 0.25,
	})
	return poster
end

-- Interiors ------------------------------------------------------------------------------

function Props.Couch(parent: Instance, base: CFrame, color: Color3)
	Box(parent, at(base, 0, 0.9, 0), Vector3.new(7, 1.8, 3), M.Fabric, color)
	Box(parent, at(base, 0, 2.4, 1.2), Vector3.new(7, 2, 0.8), M.Fabric, color)
	for _, x in { -3.2, 3.2 } do
		Box(parent, at(base, x, 1.6, 0), Vector3.new(0.8, 1.6, 3), M.Fabric, color)
	end
end

function Props.Table(parent: Instance, base: CFrame, size: Vector3, color: Color3?)
	local wood = color or rgb(110, 80, 56)
	Box(parent, at(base, 0, size.Y - 0.15, 0), Vector3.new(size.X, 0.3, size.Z), M.Wood, wood)
	for _, x in { -size.X / 2 + 0.3, size.X / 2 - 0.3 } do
		for _, z in { -size.Z / 2 + 0.3, size.Z / 2 - 0.3 } do
			Box(parent, at(base, x, (size.Y - 0.3) / 2, z), Vector3.new(0.3, size.Y - 0.3, 0.3), M.Wood, wood)
		end
	end
end

function Props.Chair(parent: Instance, base: CFrame, color: Color3?)
	local wood = color or rgb(100, 72, 50)
	Box(parent, at(base, 0, 1.9, 0), Vector3.new(1.8, 0.2, 1.8), M.Wood, wood)
	Box(parent, at(base, 0, 3, 0.8), Vector3.new(1.8, 2, 0.2), M.Wood, wood)
	for _, x in { -0.75, 0.75 } do
		for _, z in { -0.75, 0.75 } do
			Box(parent, at(base, x, 0.9, z), Vector3.new(0.2, 1.8, 0.2), M.Wood, wood)
		end
	end
end

function Props.Bed(parent: Instance, base: CFrame, blanket: Color3)
	Box(parent, at(base, 0, 0.8, 0), Vector3.new(5.4, 1.6, 8), M.Wood, rgb(92, 66, 46))
	Box(parent, at(base, 0, 1.9, 0.3), Vector3.new(5.2, 0.7, 7.2), M.Fabric, blanket)
	Box(parent, at(base, 0, 2.4, 3.1), Vector3.new(3.6, 0.6, 1.4), M.Fabric, rgb(222, 218, 210))
	Box(parent, at(base, 0, 2.6, 4), Vector3.new(5.4, 3.6, 0.4), M.Wood, rgb(80, 56, 40))
end

-- Desk lamp / floor lamp with a warm point light. Returns the light.
function Props.Lamp(parent: Instance, base: CFrame, height: number, brightness: number?)
	Primitives.Post(parent, base.Position, height, 0.25, M.Metal, rgb(50, 46, 40))
	local shade = Box(parent, at(base, 0, height + 0.5, 0), Vector3.new(1.2, 1, 1.2), M.Fabric,
		rgb(226, 200, 156), DECOR)
	local light = Primitives.Light(shade, "PointLight", {
		Brightness = brightness or 1.1,
		Range = 14,
		Color = rgb(255, 196, 140),
		Shadows = true,
	})
	return light, shade
end

-- Ceiling fixture with a light. Returns the light and the glowing bulb part.
function Props.CeilingLight(parent: Instance, position: Vector3, options)
	options = options or {}
	local bulb = Box(parent, CFrame.new(position), Vector3.new(1.6, 0.3, 1.6), M.Neon,
		options.BulbColor or rgb(255, 226, 186), DECOR)
	local light = Primitives.Light(bulb, "PointLight", {
		Brightness = options.Brightness or 1.2,
		Range = options.Range or 20,
		Color = options.Color or rgb(255, 214, 170),
		Shadows = options.Shadows ~= false,
	})
	if options.Flicker then
		Primitives.Tag(light, Tags.FlickerLight)
	end
	return light, bulb
end

-- Old CRT television on a stand; the screen glow flickers like a channel with no signal.
function Props.Television(parent: Instance, base: CFrame)
	Box(parent, at(base, 0, 1, 0), Vector3.new(5, 2, 2), M.Wood, rgb(70, 50, 36))
	Box(parent, at(base, 0, 3.3, 0.1), Vector3.new(3.4, 2.6, 2.2), M.SmoothPlastic, rgb(34, 34, 36))
	local screen = Box(parent, at(base, 0, 3.4, -1.0), Vector3.new(2.6, 1.9, 0.1), M.Neon,
		rgb(110, 128, 150), DECOR)
	local glow = Primitives.Light(screen, "SurfaceLight", {
		Face = Enum.NormalId.Front,
		Brightness = 1.4,
		Range = 12,
		Angle = 110,
		Color = rgb(150, 176, 220),
		Shadows = false,
	})
	Primitives.Tag(glow, Tags.FlickerLight)
	return screen
end

function Props.Counter(parent: Instance, base: CFrame, length: number, topColor: Color3?)
	Box(parent, at(base, 0, 1.6, 0), Vector3.new(length, 3.2, 2.4), M.Wood, rgb(108, 82, 60))
	Box(parent, at(base, 0, 3.3, 0), Vector3.new(length + 0.2, 0.2, 2.6), M.Marble, topColor or rgb(204, 200, 192))
end

function Props.Fridge(parent: Instance, base: CFrame)
	Box(parent, at(base, 0, 3.4, 0), Vector3.new(3, 6.8, 2.8), M.SmoothPlastic, rgb(220, 218, 210))
	Box(parent, at(base, 1.1, 4.4, -1.45), Vector3.new(0.2, 2.2, 0.15), M.Metal, rgb(150, 150, 150), DECOR)
end

function Props.Stove(parent: Instance, base: CFrame)
	Box(parent, at(base, 0, 1.6, 0), Vector3.new(3, 3.2, 2.6), M.SmoothPlastic, rgb(206, 204, 196))
	Box(parent, at(base, 0, 3.25, 0), Vector3.new(3, 0.1, 2.6), M.Metal, rgb(40, 40, 40))
end

function Props.Shelf(parent: Instance, base: CFrame, length: number, rng: Random)
	local metal = rgb(150, 152, 150)
	Box(parent, at(base, 0, 3, 0), Vector3.new(length, 6, 0.3), M.Metal, metal)
	for _, y in { 0.4, 2.2, 4, 5.8 } do
		Box(parent, at(base, 0, y, -0.9), Vector3.new(length, 0.15, 1.8), M.Metal, metal)
		-- products: a few coloured blocks per shelf
		local x = -length / 2 + 0.8
		while x < length / 2 - 0.8 do
			local width = rng:NextNumber(0.6, 1.4)
			local tint = Color3.fromHSV(rng:NextNumber(), rng:NextNumber(0.25, 0.6), rng:NextNumber(0.45, 0.85))
			Box(parent, at(base, x, y + 0.6, -1), Vector3.new(width - 0.15, 1.1, 1.2), M.SmoothPlastic, tint, DECOR)
			x += width
		end
	end
end

function Props.Booth(parent: Instance, base: CFrame, color: Color3)
	for _, z in { -3, 3 } do
		local facing = if z < 0 then 1 else -1
		Box(parent, at(base, 0, 1.1, z), Vector3.new(5, 1, 2.2), M.Fabric, color)
		Box(parent, at(base, 0, 2.4, z - facing * 1), Vector3.new(5, 3.2, 0.6), M.Fabric, color)
	end
	Props.Table(parent, base, Vector3.new(4.4, 2.6, 3), rgb(200, 196, 188))
end

function Props.Stool(parent: Instance, base: CFrame)
	Primitives.Post(parent, base.Position, 2.4, 0.35, M.Metal, rgb(160, 160, 160))
	Primitives.Post(parent, base.Position + Vector3.new(0, 2.4, 0), 0.4, 1.6, M.Fabric, rgb(150, 34, 34))
end

function Props.Rug(parent: Instance, base: CFrame, size: Vector2, color: Color3)
	Box(parent, at(base, 0, 0.03, 0), Vector3.new(size.X, 0.06, size.Y), M.Fabric, color,
		{ CanCollide = false })
end

function Props.Bookshelf(parent: Instance, base: CFrame, rng: Random)
	local wood = rgb(86, 60, 42)
	Box(parent, at(base, 0, 3.5, 0), Vector3.new(4, 7, 1.4), M.Wood, wood)
	for _, y in { 1.2, 3.2, 5.2 } do
		local x = -1.6
		while x < 1.6 do
			local width = rng:NextNumber(0.2, 0.45)
			Box(parent, at(base, x, y + 0.7, -0.5), Vector3.new(width - 0.04, rng:NextNumber(1.1, 1.5), 1),
				M.SmoothPlastic, Color3.fromHSV(rng:NextNumber(), 0.45, rng:NextNumber(0.3, 0.6)), DECOR)
			x += width
		end
	end
end

-- Old two-way radio / scanner on a table (Ethan's interest; story prop).
function Props.Radio(parent: Instance, base: CFrame)
	Box(parent, at(base, 0, 0.5, 0), Vector3.new(2.2, 1, 1.2), M.Metal, rgb(52, 54, 50))
	local dial = Box(parent, at(base, -0.5, 0.55, -0.62), Vector3.new(0.6, 0.4, 0.05), M.Neon,
		rgb(140, 220, 120), DECOR)
	Primitives.Light(dial, "PointLight", { Brightness = 0.4, Range = 4, Color = rgb(140, 220, 120), Shadows = false })
	Box(parent, at(base, 0.8, 1.9, 0.3), Vector3.new(0.08, 2.4, 0.08), M.Metal, rgb(160, 160, 160), DECOR)
	return dial -- the lit dial (with its PointLight), for story props
end

-- A loose sheet of paper lying flat (readable notes).
function Props.Paper(parent: Instance, base: CFrame, color: Color3?)
	return Box(parent, at(base, 0, 0.03, 0) * CFrame.Angles(0, math.rad(12), 0), Vector3.new(1.1, 0.05, 1.4),
		M.SmoothPlastic, color or rgb(236, 230, 206), { CanCollide = false, CastShadow = false })
end

function Props.BatteryPack(parent: Instance, base: CFrame)
	local pack = Box(parent, at(base, 0, 0.35, 0), Vector3.new(1.2, 0.7, 0.8), M.SmoothPlastic,
		rgb(200, 150, 40), { CanCollide = false, CastShadow = false, Name = "Batteries" })
	return pack
end

-- Inventory items lying in the world (Phase 6). Each returns ONE part (the pickup);
-- decoration is parented inside it, so it disappears together with the item.

function Props.Bandage(parent: Instance, base: CFrame)
	local roll = Primitives.Cylinder(parent, at(base, 0, 0.3, 0) * CFrame.Angles(0, math.rad(20), 0), 0.7, 0.6,
		M.Fabric, rgb(236, 230, 218), { CanCollide = false, CastShadow = false, Name = "Bandage" })
	return roll
end

function Props.FirstAidKit(parent: Instance, base: CFrame)
	local kit = Box(parent, at(base, 0, 0.4, 0), Vector3.new(1.6, 0.8, 1.1), M.SmoothPlastic, rgb(186, 48, 44),
		{ CanCollide = false, CastShadow = false, Name = "FirstAidKit" })
	for _, size in { Vector3.new(0.7, 0.04, 0.22), Vector3.new(0.22, 0.04, 0.7) } do
		local bar = Box(parent, at(base, 0, 0.82, 0), size, M.SmoothPlastic, rgb(240, 240, 236), DECOR)
		bar.Parent = kit
	end
	return kit
end

-- A crowbar lying flat (LookVector = along the bar).
function Props.Crowbar(parent: Instance, base: CFrame)
	local bar = Box(parent, at(base, 0, 0.09, 0) * CFrame.Angles(0, math.rad(90), 0), Vector3.new(2.5, 0.16, 0.16),
		M.Metal, rgb(150, 40, 36), { CanCollide = false, CastShadow = false, Name = "Crowbar" })
	local claw = Box(parent, bar.CFrame * CFrame.new(-1.3, 0, -0.18) * CFrame.Angles(0, math.rad(60), 0),
		Vector3.new(0.5, 0.16, 0.16), M.Metal, rgb(150, 40, 36), DECOR)
	claw.Parent = bar
	return bar
end

-- Wooden delivery crate stamped for Millie's Diner.
function Props.Crate(parent: Instance, base: CFrame, label: string?)
	local crate = Box(parent, at(base, 0, 0.8, 0), Vector3.new(2.4, 1.6, 1.7), M.WoodPlanks, rgb(150, 112, 70),
		{ Name = "Crate" })
	if label then
		-- stencilled on the front face
		local gui = Instance.new("SurfaceGui")
		gui.Face = Enum.NormalId.Front
		gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
		gui.PixelsPerStud = 60
		gui.LightInfluence = 1
		local text = Instance.new("TextLabel")
		text.Size = UDim2.fromScale(0.8, 0.34)
		text.Position = UDim2.fromScale(0.1, 0.33)
		text.BackgroundTransparency = 1
		text.Text = label
		text.TextScaled = true
		text.Font = Enum.Font.GothamBlack
		text.TextColor3 = rgb(60, 30, 24)
		text.Parent = gui
		gui.Parent = crate
	end
	return crate
end

return Props
