--[[
	Structures
	Building generators.

	Building-local space (for every function here):
	  origin = centre of the FRONT wall's outer face at ground level
	  LookVector (-Z) = towards the street; the building body extends along +Z
	  X = width (RightVector), Y = up

	Two kinds of buildings:
	  Solid      - a single core block with façade details (windows, door, sign, roof).
	               Very cheap; used for every building the player cannot enter yet.
	  Enterable  - real walls with openings, floor, ceiling and roof; the caller furnishes
	               the interior. Used for the player's house, the diner, the store, cabins.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Constants = require(ReplicatedStorage:WaitForChild("Shared").Constants)
local Primitives = require(script.Parent.Primitives)
local Wall = require(script.Parent.Wall)
local Interactive = require(script.Parent.Interactive)

local Box = Primitives.Box
local M = Enum.Material

local Structures = {}

local function rgb(r, g, b)
	return Color3.fromRGB(r, g, b)
end

local DECOR = { CanCollide = false, CastShadow = false }
local WARM_WINDOW = rgb(255, 205, 140)
local DARK_GLASS = rgb(40, 46, 52)

--[[ Roofs ---------------------------------------------------------------------------- ]]

-- Gable roof with the ridge running along X; gable triangles close both side ends.
function Structures.Gable(parent: Instance, cf: CFrame, width: number, depth: number, wallTop: number,
	rise: number, overhang: number, roofMaterial: Enum.Material, roofColor: Color3,
	gableMaterial: Enum.Material, gableColor: Color3, thickness: number?)
	local wallThickness = thickness or 1
	local halfDepth = depth / 2
	local ridge = Vector3.new(0, wallTop + rise, halfDepth)
	local drop = rise * overhang / halfDepth
	local slabWidth = width + overhang * 2

	for _, side in { -1, 1 } do
		local eaveZ = if side < 0 then -overhang else depth + overhang
		local eave = Vector3.new(0, wallTop - drop, eaveZ)
		local length = (ridge - eave).Magnitude
		local slope = CFrame.lookAt((eave + ridge) / 2, ridge)
		Box(parent, cf * slope * CFrame.new(0, 0.3, 0), Vector3.new(slabWidth, 0.6, length + 0.4),
			roofMaterial, roofColor)
	end
	Box(parent, cf * CFrame.new(0, wallTop + rise + 0.35, halfDepth), Vector3.new(slabWidth, 0.5, 1),
		roofMaterial, roofColor:Lerp(Color3.new(0, 0, 0), 0.2))

	-- Gable ends: two wedges per side, tall edge at the ridge (WedgePart tall edge is local +Z).
	for _, x in { -width / 2 + wallThickness / 2, width / 2 - wallThickness / 2 } do
		local size = Vector3.new(wallThickness, rise, halfDepth)
		Primitives.Wedge(parent, cf * CFrame.new(x, wallTop + rise / 2, halfDepth / 2), size,
			gableMaterial, gableColor)
		Primitives.Wedge(parent,
			cf * CFrame.new(x, wallTop + rise / 2, halfDepth * 1.5) * CFrame.Angles(0, math.pi, 0),
			size, gableMaterial, gableColor)
	end
end

function Structures.FlatRoof(parent: Instance, cf: CFrame, width: number, depth: number, top: number,
	color: Color3, parapet: number, trimColor: Color3, rng: Random?)
	Box(parent, cf * CFrame.new(0, top + 0.25, depth / 2), Vector3.new(width, 0.5, depth), M.Concrete,
		rgb(66, 66, 68))
	if parapet > 0 then
		local y = top + 0.5 + parapet / 2
		Box(parent, cf * CFrame.new(0, y, 0.5), Vector3.new(width, parapet, 1), M.Brick, color)
		Box(parent, cf * CFrame.new(0, y, depth - 0.5), Vector3.new(width, parapet, 1), M.Brick, color)
		Box(parent, cf * CFrame.new(-width / 2 + 0.5, y, depth / 2), Vector3.new(1, parapet, depth - 2), M.Brick, color)
		Box(parent, cf * CFrame.new(width / 2 - 0.5, y, depth / 2), Vector3.new(1, parapet, depth - 2), M.Brick, color)
		-- cornice band on the façade
		Box(parent, cf * CFrame.new(0, top + 0.5 + parapet, -0.2), Vector3.new(width + 0.8, 0.6, 1.4),
			M.SmoothPlastic, trimColor)
	end
	if rng and width > 20 then
		-- rooftop AC unit
		local x = rng:NextNumber(-width / 4, width / 4)
		Box(parent, cf * CFrame.new(x, top + 2, depth * 0.6), Vector3.new(5, 3, 4), M.Metal, rgb(150, 150, 148))
	end
end

--[[ Façade details ------------------------------------------------------------------- ]]

-- Decorative window on a solid façade (frame + glass), protruding slightly from the face.
function Structures.DecorWindow(parent: Instance, cf: CFrame, x: number, y: number, width: number,
	height: number, trimColor: Color3, lit: boolean)
	Box(parent, cf * CFrame.new(x, y, -0.15), Vector3.new(width + 0.7, height + 0.7, 0.3),
		M.SmoothPlastic, trimColor, DECOR)
	local glass = Box(parent, cf * CFrame.new(x, y, -0.32), Vector3.new(width, height, 0.1), M.Glass,
		if lit then WARM_WINDOW else DARK_GLASS, { Transparency = 0.05, Reflectance = 0.12, CanCollide = false,
			CastShadow = false })
	if lit then
		Primitives.Tag(glass, Constants.Tags.NightLamp)
	end
	-- mullion
	Box(parent, cf * CFrame.new(x, y, -0.36), Vector3.new(0.18, height, 0.06), M.SmoothPlastic, trimColor, DECOR)
	return glass
end

-- Sign board mounted on the façade. sign = { Text, Width, Height, Y, Font, TextColor,
-- Background, Glow }
function Structures.FacadeSign(parent: Instance, cf: CFrame, sign)
	local board = Box(parent, cf * CFrame.new(sign.X or 0, sign.Y, -0.45),
		Vector3.new(sign.Width, sign.Height, 0.4), M.SmoothPlastic, sign.Background or rgb(30, 30, 32))
	Primitives.Sign(board, Enum.NormalId.Front, sign.Text, {
		Font = sign.Font or Enum.Font.GothamBold,
		TextColor = sign.TextColor or rgb(236, 230, 214),
		Background = sign.Background or rgb(30, 30, 32),
		Glow = sign.Glow,
		Brightness = sign.Brightness,
	})
	if sign.Glow then
		Primitives.Light(board, "SurfaceLight", {
			Face = Enum.NormalId.Front,
			Brightness = 0.8,
			Range = 10,
			Angle = 90,
			Color = sign.TextColor or rgb(255, 255, 255),
			Shadows = false,
		})
	end
	return board
end

-- Slanted fabric awning across part of the façade.
function Structures.Awning(parent: Instance, cf: CFrame, x: number, width: number, y: number, depth: number,
	color: Color3)
	local top = Vector3.new(x, y, 0)
	local outer = Vector3.new(x, y - 2, -depth)
	local length = (outer - top).Magnitude
	Box(parent, cf * CFrame.lookAt((top + outer) / 2, outer) * CFrame.new(0, 0.1, 0),
		Vector3.new(width, 0.2, length), M.Fabric, color)
	Box(parent, cf * CFrame.new(x, y - 2.5, -depth), Vector3.new(width, 1, 0.15), M.Fabric, color, DECOR)
end

-- Covered porch in front of a door (house style).
function Structures.Porch(parent: Instance, cf: CFrame, x: number, width: number, depth: number,
	floorTop: number, roofY: number, trim: Color3, roofColor: Color3)
	Box(parent, cf * CFrame.new(x, floorTop / 2, -depth / 2), Vector3.new(width, floorTop, depth),
		M.WoodPlanks, rgb(120, 104, 88))
	-- steps
	Box(parent, cf * CFrame.new(x, floorTop / 4, -depth - 1), Vector3.new(4, floorTop / 2, 2), M.Concrete,
		rgb(150, 146, 140))
	for _, px in { x - width / 2 + 0.4, x + width / 2 - 0.4 } do
		Box(parent, cf * CFrame.new(px, (floorTop + roofY) / 2, -depth + 0.4), Vector3.new(0.6, roofY - floorTop, 0.6),
			M.Wood, trim)
	end
	Box(parent, cf * CFrame.new(x, roofY + 0.2, -depth / 2), Vector3.new(width + 1, 0.4, depth + 1),
		M.Slate, roofColor)
end

--[[ Solid buildings ------------------------------------------------------------------ ]]

--[[
	spec = {
		Name, Width, Depth, Height, Floors,
		Material, Color, TrimColor,
		Roof = "Flat" | "Gable", RoofColor, RoofMaterial, RoofRise, Parapet,
		Door = { X, Width, Height, Locked, LockedMessage, Color, ObjectText },
		WindowWidth, WindowHeight, WindowsPerFloor, LitChance,
		Storefront = bool, Sign = {...}, Awning = Color3?,
		SideWindows = bool, NoRoofUnit = bool,
	}
]]
function Structures.Solid(parent: Instance, cf: CFrame, spec, rng: Random)
	local model = Primitives.Model(parent, spec.Name or "Building")
	local width, depth, height = spec.Width, spec.Depth, spec.Height
	local floors = spec.Floors or 1
	local trim = spec.TrimColor or rgb(210, 204, 192)

	-- core block extends 2 studs below the origin so it always meets the ground
	Box(model, cf * CFrame.new(0, (height - 2) / 2, depth / 2), Vector3.new(width, height + 2, depth),
		spec.Material, spec.Color)

	-- Door (decorative but interactive: locked doors still explain themselves).
	local door = spec.Door
	if door then
		local doorWidth, doorHeight = door.Width or 4.5, door.Height or 8
		Box(model, cf * CFrame.new(door.X or 0, doorHeight / 2 + 0.1, -0.1),
			Vector3.new(doorWidth + 0.8, doorHeight + 0.6, 0.2), M.SmoothPlastic, trim, DECOR)
		local doorCFrame = cf * CFrame.new(door.X or 0, doorHeight / 2, -0.35)
		Interactive.Door(model, doorCFrame, doorWidth, doorHeight, {
			Locked = door.Locked ~= false,
			LockedMessage = door.LockedMessage,
			Color = door.Color,
			ObjectText = door.ObjectText,
			Glass = door.Glass,
		})
	end

	local floorHeight = height / floors
	local windowWidth = spec.WindowWidth or 4
	local windowHeight = spec.WindowHeight or 5
	local perFloor = spec.WindowsPerFloor or math.max(1, math.floor(width / 9))
	local litChance = spec.LitChance or 0.25

	for floor = 0, floors - 1 do
		local isGround = floor == 0
		if isGround and spec.Storefront then
			-- big shop windows either side of the door
			local doorX = if door then door.X or 0 else 0
			local doorHalf = if door then (door.Width or 4.5) / 2 + 1.5 else 0
			local leftWidth = (doorX - doorHalf) - (-width / 2 + 1.5)
			local rightWidth = (width / 2 - 1.5) - (doorX + doorHalf)
			if leftWidth > 3 then
				Structures.DecorWindow(model, cf, -width / 2 + 1.5 + leftWidth / 2, 4.6, leftWidth - 0.7, 6,
					trim, rng:NextNumber() < litChance + 0.3)
			end
			if rightWidth > 3 then
				Structures.DecorWindow(model, cf, doorX + doorHalf + rightWidth / 2, 4.6, rightWidth - 0.7, 6,
					trim, rng:NextNumber() < litChance + 0.3)
			end
		else
			local y = floor * floorHeight + floorHeight * 0.55
			for index = 1, perFloor do
				local x = -width / 2 + width * (index - 0.5) / perFloor
				local blocked = isGround and door and math.abs(x - (door.X or 0)) < (door.Width or 4.5) / 2 + windowWidth / 2 + 0.8
				if not blocked then
					Structures.DecorWindow(model, cf, x, y, windowWidth, windowHeight, trim, rng:NextNumber() < litChance)
				end
			end
		end
		if floor > 0 then
			-- floor band between storeys
			Box(model, cf * CFrame.new(0, floor * floorHeight, -0.15), Vector3.new(width + 0.2, 0.6, 0.3),
				M.SmoothPlastic, trim, DECOR)
		end
	end

	if spec.SideWindows then
		for _, side in { -1, 1 } do
			local sideCFrame = cf * CFrame.new(side * width / 2, 0, depth / 2) * CFrame.Angles(0, -side * math.pi / 2, 0)
			local count = math.max(1, math.floor(depth / 12))
			for floor = 0, floors - 1 do
				for index = 1, count do
					local x = -depth / 2 + depth * (index - 0.5) / count
					Structures.DecorWindow(model, sideCFrame, x, floor * floorHeight + floorHeight * 0.55,
						windowWidth, windowHeight, trim, rng:NextNumber() < litChance * 0.6)
				end
			end
		end
	end

	if spec.Sign then
		Structures.FacadeSign(model, cf, spec.Sign)
	end
	if spec.Awning then
		Structures.Awning(model, cf, 0, width - 2, 10.5, 4, spec.Awning)
	end

	if spec.Roof == "Gable" then
		Structures.Gable(model, cf, width, depth, height, spec.RoofRise or 7, 1.5,
			spec.RoofMaterial or M.Slate, spec.RoofColor or rgb(58, 56, 60), spec.Material, spec.Color)
	else
		-- NoRoofUnit: no random rooftop AC unit (the hospital's helipad, Phase 8b)
		Structures.FlatRoof(model, cf, width, depth, height, spec.Color, spec.Parapet or 2.5, trim,
			if spec.NoRoofUnit then nil else rng)
	end
	return model
end

--[[ Enterable buildings -------------------------------------------------------------- ]]

--[[
	spec = {
		Name, Width, Depth, Height, FloorTop, Thickness,
		WallMaterial, WallColor, TrimColor, FoundationColor,
		FloorMaterial, FloorColor, CeilingColor,
		Roof = "Flat" | "Gable", RoofColor, RoofMaterial, RoofRise, Parapet,
		Openings = { Front = {...}, Back = {...}, Left = {...}, Right = {...} },
		GlassTransparency, LitWindows,
	}
	Returns { Model, FloorTop, WallTop, DoorFrames = { Front = {CFrame...}, ... } }
	Each opening: { X, Y (above floor), Width, Height, Kind }
]]
function Structures.Enterable(parent: Instance, cf: CFrame, spec, rng: Random)
	local model = Primitives.Model(parent, spec.Name or "Building")
	local width, depth, height = spec.Width, spec.Depth, spec.Height
	local floorTop = spec.FloorTop or 1
	local thickness = spec.Thickness or 1
	local wallTop = floorTop + height
	local trim = spec.TrimColor or rgb(222, 218, 208)

	-- foundation + floor finish
	-- foundation reaches 2 studs below the origin so it always meets the ground
	Box(model, cf * CFrame.new(0, (floorTop - 2.1) / 2, depth / 2), Vector3.new(width, floorTop + 1.9, depth),
		M.Concrete, spec.FoundationColor or rgb(120, 118, 114))
	Box(model, cf * CFrame.new(0, floorTop - 0.05, depth / 2), Vector3.new(width - thickness * 2, 0.1, depth - thickness * 2),
		spec.FloorMaterial or M.WoodPlanks, spec.FloorColor or rgb(132, 100, 72))

	local style = {
		Material = spec.WallMaterial,
		Color = spec.WallColor,
		TrimColor = trim,
		GlassTransparency = spec.GlassTransparency,
		LitWindows = spec.LitWindows,
	}
	local openings = spec.Openings or {}
	local walls = {
		Front = { CFrame = cf * CFrame.new(0, floorTop, thickness / 2), Length = width },
		Back = { CFrame = cf * CFrame.new(0, floorTop, depth - thickness / 2) * CFrame.Angles(0, math.pi, 0), Length = width },
		Left = { CFrame = cf * CFrame.new(-width / 2 + thickness / 2, floorTop, depth / 2) * CFrame.Angles(0, math.pi / 2, 0),
			Length = depth - thickness * 2 },
		Right = { CFrame = cf * CFrame.new(width / 2 - thickness / 2, floorTop, depth / 2) * CFrame.Angles(0, -math.pi / 2, 0),
			Length = depth - thickness * 2 },
	}
	local doorFrames = {}
	for name, wall in walls do
		doorFrames[name] = Wall.Build(model, wall.CFrame, wall.Length, height, thickness, openings[name], style)
	end

	-- ceiling (also the roof deck for flat roofs)
	Box(model, cf * CFrame.new(0, wallTop + 0.25, depth / 2), Vector3.new(width, 0.5, depth), M.SmoothPlastic,
		spec.CeilingColor or rgb(214, 210, 202))

	if spec.Roof == "Gable" then
		Structures.Gable(model, cf, width, depth, wallTop + 0.5, spec.RoofRise or 7, 1.5,
			spec.RoofMaterial or M.Slate, spec.RoofColor or rgb(58, 56, 60), spec.WallMaterial, spec.WallColor, thickness)
	else
		-- roof deck sits on top of the ceiling slab (never coplanar: avoids z-fighting)
		Structures.FlatRoof(model, cf, width, depth, wallTop + 0.5, spec.WallColor, spec.Parapet or 2, trim, rng)
	end

	return {
		Model = model,
		FloorTop = floorTop,
		WallTop = wallTop,
		DoorFrames = doorFrames,
	}
end

--[[
	Interior partition wall in building-local space, from (x0, z0) to (x1, z1) along one
	axis, with optional openings (wall-local X measured from the wall's centre).
]]
function Structures.Partition(parent: Instance, cf: CFrame, floorTop: number, height: number,
	from: Vector2, to: Vector2, openings, color: Color3)
	local centre = (from + to) / 2
	local direction = to - from
	local length = direction.Magnitude
	local wallCFrame = cf * CFrame.new(centre.X, floorTop, centre.Y)
		* CFrame.lookAt(Vector3.zero, Vector3.new(direction.Y, 0, -direction.X))
	-- wall X runs along `direction`: lookAt's RightVector = forward x up
	return Wall.Build(parent, wallCFrame, length, height, 0.5, openings, {
		Material = M.SmoothPlastic,
		Color = color,
		TrimColor = rgb(226, 222, 212),
	})
end

return Structures
