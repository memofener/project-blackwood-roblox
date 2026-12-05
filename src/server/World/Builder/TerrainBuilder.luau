--[[
	TerrainBuilder
	Smooth Terrain for the natural ground: grass base, forest floor, dirt roads, mounds and
	the hills that frame the map edge. Keeps an analytic record of every mound so props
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
