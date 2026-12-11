--[[
	TerrainBuilder
	Smooth Terrain for the natural ground: grass base, forest floor, dirt roads, mounds and
	the hills that frame the map edge. No grass blades under buildings and roads
	(ClearGrassUnder). Keeps an analytic record of every mound so props
	(trees, rocks) can be placed on the surface without raycasting.
]]

local TerrainBuilder = {}

local terrain: Terrain? = nil
local mounds: { { Center: Vector3, Radius: number } } = {}

local function getTerrain(): Terrain
	if not terrain then
		terrain = workspace.Terrain
	end
	return terrain :: Terrain
end

function TerrainBuilder.Reset()
	mounds = {}
	getTerrain():Clear()
end

-- Solid ground slab whose top surface is at Y = 0.
function TerrainBuilder.Base(minX: number, maxX: number, minZ: number, maxZ: number, material: Enum.Material)
	local size = Vector3.new(maxX - minX, 16, maxZ - minZ)
	local center = Vector3.new((minX + maxX) / 2, -8, (minZ + maxZ) / 2)
	getTerrain():FillBlock(CFrame.new(center), size, material)
end

-- Removes all terrain above Y = 0 in a rectangle (hills that reach into a built area).
-- The analytic GroundHeight is not changed: only use it where nothing reads it later.
function TerrainBuilder.Flatten(minX: number, maxX: number, minZ: number, maxZ: number)
	local size = Vector3.new(maxX - minX, 120, maxZ - minZ)
	local center = Vector3.new((minX + maxX) / 2, 60, (minZ + maxZ) / 2)
	getTerrain():FillBlock(CFrame.new(center), size, Enum.Material.Air)
end

--[[
	A cut into a hillside (Phase 9a): removes the terrain above Y = 0 in a level rectangle
	(cf: position and yaw, size: X = width, Y = length), and above that a stepped slope:
	every `rise` studs up the cut is `run` studs wider on each side, for `steps` steps. So
	the sides of the cut are slopes, not cliffs. Like Flatten, it does not change the
	analytic GroundHeight: CutSurface tells callers the new ground height near the cut.
]]
function TerrainBuilder.Cut(cf: CFrame, size: Vector2, rise: number, run: number, steps: number)
	local flat = CFrame.new(cf.Position.X, 0, cf.Position.Z) * cf.Rotation
	local top = 160
	for index = 0, steps do
		local bottom = index * rise
		getTerrain():FillBlock(flat * CFrame.new(0, (bottom + top) / 2, 0),
			Vector3.new(size.X + 2 * run * index, top - bottom, size.Y + 2 * run * index), Enum.Material.Air)
	end
end

-- The highest the ground can be at (x, z) after a Cut with the same arguments
-- (math.huge outside the cut's reach).
function TerrainBuilder.CutSurface(cf: CFrame, size: Vector2, rise: number, run: number, steps: number,
	x: number, z: number): number
	local flat = CFrame.new(cf.Position.X, 0, cf.Position.Z) * cf.Rotation
	local localPoint = flat:PointToObjectSpace(Vector3.new(x, 0, z))
	local outside = math.max(math.abs(localPoint.X) - size.X / 2, math.abs(localPoint.Z) - size.Y / 2, 0)
	local step = math.ceil(outside / run - 1e-6)
	if step > steps then
		return math.huge
	end
	return step * rise
end

-- Repaints the top layer of a rectangle without changing its height.
function TerrainBuilder.Paint(minX: number, maxX: number, minZ: number, maxZ: number, material: Enum.Material)
	local size = Vector3.new(maxX - minX, 4, maxZ - minZ)
	local center = Vector3.new((minX + maxX) / 2, -2, (minZ + maxZ) / 2)
	getTerrain():FillBlock(CFrame.new(center), size, material)
end

-- Repaints a flat disc (patches of mud, needles, gravel).
function TerrainBuilder.PaintDisc(center: Vector3, radius: number, material: Enum.Material)
	local cf = CFrame.new(Vector3.new(center.X, -1.5, center.Z))
	getTerrain():FillCylinder(cf, 3, radius, material)
end

-- Repaints a strip between two points (roads, trails).
function TerrainBuilder.PaintStrip(from: Vector3, to: Vector3, width: number, material: Enum.Material)
	local flatFrom = Vector3.new(from.X, -2, from.Z)
	local flatTo = Vector3.new(to.X, -2, to.Z)
	local length = (flatTo - flatFrom).Magnitude
	local cf = CFrame.lookAt((flatFrom + flatTo) / 2, flatTo)
	getTerrain():FillBlock(cf, Vector3.new(width, 4, length), material)
end

-- Lake basin (Phase 8b): a stepped bowl of water, shallow at the shore and `depth` deep in
-- the middle, with a ring of mud round it. The water surface is at most at ground level
-- (Y = 0). Only use it where no mound reaches (the analytic GroundHeight ignores water).
function TerrainBuilder.Lake(center: Vector3, radius: number, depth: number)
	local target = getTerrain()
	target:FillCylinder(CFrame.new(center.X, -2, center.Z), 4, radius + 4, Enum.Material.Mud)
	local steps = 4
	for index = 0, steps - 1 do
		local stepRadius = radius * (1 - index / steps * 0.7)
		local bottom = -depth * (index + 1) / steps
		local top = -1.5
		target:FillCylinder(CFrame.new(center.X, (bottom + top) / 2, center.Z), top - bottom, stepRadius,
			Enum.Material.Water)
		-- the lake bed below each step
		target:FillCylinder(CFrame.new(center.X, bottom - 1.5, center.Z), 3, stepRadius, Enum.Material.Mud)
	end
end

-- Raised mound: a partially buried sphere. sink = fraction of the radius below ground.
function TerrainBuilder.Mound(position: Vector3, radius: number, sink: number, material: Enum.Material)
	local center = Vector3.new(position.X, -radius * sink, position.Z)
	getTerrain():FillBall(center, radius, material)
	table.insert(mounds, { Center = center, Radius = radius })
end

-- Analytic ground height at (x, z): max over mounds, never below 0.
function TerrainBuilder.GroundHeight(x: number, z: number): number
	local height = 0
	for _, mound in mounds do
		local dx, dz = x - mound.Center.X, z - mound.Center.Z
		local d2 = dx * dx + dz * dz
		local r2 = mound.Radius * mound.Radius
		if d2 < r2 then
			local top = mound.Center.Y + math.sqrt(r2 - d2)
			if top > height then
				height = top
			end
		end
	end
	return height
end

-- A level box part that rests on the ground (house foundations, roads, sidewalks, floors).
-- Returns its world-space horizontal bounds, or nil.
local function groundFootprint(instance: Instance): (Vector3?, Vector3?)
	if not instance:IsA("BasePart") or not instance.CanCollide then
		return nil, nil
	end
	if instance:IsA("Part") then
		if instance.Shape ~= Enum.PartType.Block then
			return nil, nil -- posts, wheels, balls
		end
	elseif not instance:IsA("WedgePart") then
		return nil, nil
	end
	if instance:FindFirstChildWhichIsA("DataModelMesh") then
		return nil, nil -- rocks and bushes: grass around them is wanted
	end
	local cf, half = instance.CFrame, instance.Size / 2
	local r, u, l = cf.RightVector, cf.UpVector, cf.LookVector
	local ex = math.abs(r.X) * half.X + math.abs(u.X) * half.Y + math.abs(l.X) * half.Z
	local ey = math.abs(r.Y) * half.X + math.abs(u.Y) * half.Y + math.abs(l.Y) * half.Z
	local ez = math.abs(r.Z) * half.X + math.abs(u.Z) * half.Y + math.abs(l.Z) * half.Z
	if ex < 1 or ez < 1 then
		return nil, nil -- boards and thin walls
	end
	local position = cf.Position
	local ground = TerrainBuilder.GroundHeight(position.X, position.Z)
	if position.Y - ey > ground + 1.5 or position.Y + ey < ground - 0.5 then
		return nil, nil -- not touching the ground
	end
	return Vector3.new(position.X - ex, ground, position.Z - ez), Vector3.new(position.X + ex, ground, position.Z + ez)
end

--[[
	Grass decoration (animated blades) grows through parts that stand on Grass terrain:
	house floors, roads and sidewalks. Under every level part that rests on the ground
	the Grass voxels are repainted with `replacement`, a material without blades.
	ReplaceMaterial only repaints existing voxels, so the ground keeps its shape. Regions
	snap outwards to the 4-stud voxel grid: a margin of up to one voxel around each
	footprint gets the replacement material as well. Returns the number of footprints.
]]
function TerrainBuilder.ClearGrassUnder(root: Instance, replacement: Enum.Material): number
	local target = getTerrain()
	local count = 0
	for _, instance in root:GetDescendants() do
		local min, max = groundFootprint(instance)
		if min and max then
			local region = Region3.new(min - Vector3.new(0, 4, 0), max + Vector3.new(0, 4, 0)):ExpandToGrid(4)
			target:ReplaceMaterial(region, 4, Enum.Material.Grass, replacement)
			count += 1
			if count % 200 == 0 then
				task.wait()
			end
		end
	end
	return count
end

function TerrainBuilder.SetDecoration(enabled: boolean)
	-- Grass blades on Grass material. Not settable in every context; never fatal.
	local ok = pcall(function()
		local target: any = getTerrain()
		target.Decoration = enabled
	end)
	if not ok then
		warn("[TerrainBuilder] Terrain.Decoration could not be set from script; enable it in Studio")
	end
end

return TerrainBuilder
