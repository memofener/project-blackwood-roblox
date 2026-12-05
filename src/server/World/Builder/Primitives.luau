--[[
	Primitives
	Low-level part factory used by every world builder. Centralises defaults that matter
	for performance and look:
	  - everything Anchored, smooth surfaces
	  - CanTouch off for static scenery (no touch-event bookkeeping)
	  - decorative-only parts can opt out of collision / queries / shadows

	All "cf" arguments are world CFrames. Builders usually compose them as
	`base * CFrame.new(localOffset)` so whole structures can be placed and rotated freely.
]]

local CollectionService = game:GetService("CollectionService")

local Primitives = {}

local createdCount = 0
local YIELD_EVERY = 600

-- Keeps long generation runs from hitting script execution limits.
local function track()
	createdCount += 1
	if createdCount % YIELD_EVERY == 0 then
		task.wait()
	end
end

function Primitives.GetCreatedCount(): number
	return createdCount
end

local function apply(part: BasePart, props)
	if props then
		for key, value in props do
			(part :: any)[key] = value
		end
	end
end

local function base(className: string, parent: Instance, cf: CFrame, size: Vector3, material: Enum.Material,
	color: Color3, props): BasePart
	local part = Instance.new(className) :: BasePart
	part.Anchored = true
	part.CanTouch = false
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	part.Material = material
	part.Color = color
	part.Size = size
	part.CFrame = cf
	apply(part, props)
	part.Parent = parent
	track()
	return part
end

function Primitives.Box(parent: Instance, cf: CFrame, size: Vector3, material: Enum.Material, color: Color3, props)
	return base("Part", parent, cf, size, material, color, props)
end

function Primitives.Wedge(parent: Instance, cf: CFrame, size: Vector3, material: Enum.Material, color: Color3, props)
	return base("WedgePart", parent, cf, size, material, color, props)
end

-- Cylinder whose axis runs along the given CFrame's X axis (Roblox cylinder convention).
function Primitives.Cylinder(parent: Instance, cf: CFrame, length: number, diameter: number,
	material: Enum.Material, color: Color3, props)
	local part = base("Part", parent, cf, Vector3.new(length, diameter, diameter), material, color, props)
	part.Shape = Enum.PartType.Cylinder
	return part
end

-- Upright cylinder standing on `bottom` (world position of the base centre).
function Primitives.Post(parent: Instance, bottom: Vector3, height: number, diameter: number,
	material: Enum.Material, color: Color3, props)
	local cf = CFrame.new(bottom + Vector3.new(0, height / 2, 0)) * CFrame.Angles(0, 0, math.pi / 2)
	return Primitives.Cylinder(parent, cf, height, diameter, material, color, props)
end

function Primitives.Ball(parent: Instance, position: Vector3, diameter: number, material: Enum.Material,
	color: Color3, props)
	local part = base("Part", parent, CFrame.new(position), Vector3.new(diameter, diameter, diameter),
		material, color, props)
	part.Shape = Enum.PartType.Ball
	return part
end

-- Non-uniform ellipsoid (foliage, bushes, rounded shapes) via a sphere SpecialMesh.
function Primitives.Ellipsoid(parent: Instance, cf: CFrame, size: Vector3, material: Enum.Material,
	color: Color3, props)
	local part = base("Part", parent, cf, size, material, color, props)
	local mesh = Instance.new("SpecialMesh")
	mesh.MeshType = Enum.MeshType.Sphere
	mesh.Parent = part
	return part
end

-- Box spanning between two world points (beams, braces, branches). `thickness` is X/Y.
function Primitives.Span(parent: Instance, from: Vector3, to: Vector3, thickness: number,
	material: Enum.Material, color: Color3, props)
	local length = (to - from).Magnitude
	local cf = CFrame.lookAt((from + to) / 2, to)
	return base("Part", parent, cf, Vector3.new(thickness, thickness, length), material, color, props)
end

function Primitives.Folder(parent: Instance, name: string): Folder
	local folder = Instance.new("Folder")
	folder.Name = name
	folder.Parent = parent
	return folder
end

function Primitives.Model(parent: Instance, name: string): Model
	local model = Instance.new("Model")
	model.Name = name
	model.Parent = parent
	return model
end

function Primitives.Tag(instance: Instance, tag: string)
	CollectionService:AddTag(instance, tag)
end

function Primitives.Light(parent: Instance, className: string, props): Light
	local light = Instance.new(className) :: Light
	for key, value in props do
		(light :: any)[key] = value
	end
	light.Parent = parent
	return light
end

function Primitives.Weld(anchoredPart: BasePart, part: BasePart)
	local weld = Instance.new("WeldConstraint")
	weld.Part0 = anchoredPart
	weld.Part1 = part
	weld.Parent = part
	part.Anchored = false
	part.Massless = true
	return weld
end

--[[
	Text on a part face (signs, posters, plates).
	options: { Font, TextColor, Background (Color3?), Glow (bool: ignore lighting),
	           PixelsPerStud, Padding }
]]
function Primitives.Sign(part: BasePart, face: Enum.NormalId, text: string, options)
	options = options or {}
	local gui = Instance.new("SurfaceGui")
	gui.Name = "SignGui"
	gui.Face = face
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = options.PixelsPerStud or 40
	gui.LightInfluence = if options.Glow then 0 else 1
	gui.Brightness = options.Brightness or 1
	gui.MaxDistance = options.MaxDistance or 300
	gui.Adornee = part

	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = if options.Background then 0 else 1
	label.BackgroundColor3 = options.Background or Color3.new(0, 0, 0)
	label.BorderSizePixel = 0
	label.Font = options.Font or Enum.Font.GothamBold
	label.Text = text
	label.TextColor3 = options.TextColor or Color3.fromRGB(235, 230, 220)
	label.TextScaled = true
	label.TextWrapped = true
	label.Parent = gui

	local padding = Instance.new("UIPadding")
	local pad = UDim.new(options.Padding or 0.12, 0)
	padding.PaddingTop = pad
	padding.PaddingBottom = pad
	padding.PaddingLeft = UDim.new(0.04, 0)
	padding.PaddingRight = UDim.new(0.04, 0)
	padding.Parent = label

	gui.Parent = part
	return gui
end

return Primitives
