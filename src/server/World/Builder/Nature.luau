--[[
	Nature
	Trees, rocks and undergrowth built from primitives. Pacific-Northwest look: tall dark
	conifers, a few dead snags, mossy rocks.

	Foliage does not collide (only trunks do) and is excluded from queries, so it never
	blocks interaction raycasts or traps the camera.
	Placeholder note: final art should replace these with MeshPart trees (docs/ASSETS.md).
]]

local Primitives = require(script.Parent.Primitives)

local M = Enum.Material

local Nature = {}

local FOLIAGE = { CanCollide = false, CanQuery = false }
local BARK = Color3.fromRGB(62, 48, 38)

local function shade(rng: Random, base: Color3, amount: number): Color3
	local h, s, v = base:ToHSV()
	return Color3.fromHSV(h, math.clamp(s + rng:NextNumber(-amount, amount), 0, 1),
		math.clamp(v + rng:NextNumber(-amount, amount), 0, 1))
end

-- Conifer: tall trunk with stacked, shrinking foliage tiers.
function Nature.Pine(parent: Instance, ground: Vector3, height: number, rng: Random)
	local model = Primitives.Model(parent, "Pine")
	local trunkDiameter = 0.9 + height * 0.035
	Primitives.Post(model, ground - Vector3.new(0, 1, 0), height * 0.92 + 1, trunkDiameter, M.Wood,
		shade(rng, BARK, 0.04))
	local base = Color3.fromRGB(34, 50, 36)
	local tiers = if height > 40 then 5 else 4
	local yaw = rng:NextNumber(0, math.pi * 2)
	for tier = 1, tiers do
		local t = (tier - 1) / (tiers - 1)
		local y = height * (0.34 + 0.6 * t)
		local radius = height * (0.27 - 0.2 * t) + 1.5
		local thickness = height * 0.2 * (1 - 0.35 * t)
		local cf = CFrame.new(ground + Vector3.new(0, y, 0)) * CFrame.Angles(0, yaw + tier, 0)
		Primitives.Ellipsoid(model, cf, Vector3.new(radius * 2, thickness, radius * 2 * rng:NextNumber(0.85, 1)),
			M.Grass, shade(rng, base, 0.05), FOLIAGE)
	end
	return model
end

-- Leafless dead tree ("snag"): trunk plus a few angled branches.
function Nature.DeadTree(parent: Instance, ground: Vector3, height: number, rng: Random)
	local model = Primitives.Model(parent, "DeadTree")
	local color = Color3.fromRGB(78, 70, 64)
	Primitives.Post(model, ground - Vector3.new(0, 1, 0), height + 1, 1.1 + height * 0.02, M.Wood, color)
	for _ = 1, rng:NextInteger(3, 5) do
		local startY = rng:NextNumber(height * 0.45, height * 0.9)
		local angle = rng:NextNumber(0, math.pi * 2)
		local reach = rng:NextNumber(height * 0.15, height * 0.3)
		local from = ground + Vector3.new(0, startY, 0)
		local to = from + Vector3.new(math.cos(angle) * reach, reach * rng:NextNumber(0.3, 0.8), math.sin(angle) * reach)
		Primitives.Span(model, from, to, 0.45, M.Wood, color, { CanCollide = false })
	end
	return model
end

function Nature.Rock(parent: Instance, ground: Vector3, size: number, rng: Random)
	local cf = CFrame.new(ground + Vector3.new(0, size * 0.2, 0))
		* CFrame.Angles(rng:NextNumber(-0.4, 0.4), rng:NextNumber(0, math.pi * 2), rng:NextNumber(-0.4, 0.4))
	local grey = Color3.fromRGB(96, 98, 94)
	return Primitives.Box(parent, cf, Vector3.new(size * rng:NextNumber(0.9, 1.5), size * rng:NextNumber(0.5, 0.9),
		size * rng:NextNumber(0.8, 1.3)), M.Slate, shade(rng, grey, 0.05))
end

function Nature.Bush(parent: Instance, ground: Vector3, size: number, rng: Random)
	local cf = CFrame.new(ground + Vector3.new(0, size * 0.3, 0)) * CFrame.Angles(0, rng:NextNumber(0, 6), 0)
	return Primitives.Ellipsoid(parent, cf, Vector3.new(size * 1.4, size * 0.8, size * 1.2), M.Grass,
		shade(rng, Color3.fromRGB(42, 58, 38), 0.05), FOLIAGE)
end

function Nature.FallenLog(parent: Instance, ground: Vector3, length: number, rng: Random)
	local cf = CFrame.new(ground + Vector3.new(0, 0.9, 0)) * CFrame.Angles(0, rng:NextNumber(0, math.pi * 2), 0)
	return Primitives.Cylinder(parent, cf, length, 1.9, M.Wood, Color3.fromRGB(70, 56, 44))
end

function Nature.Stump(parent: Instance, ground: Vector3, rng: Random)
	return Primitives.Post(parent, ground - Vector3.new(0, 0.5, 0), rng:NextNumber(1.5, 2.6),
		rng:NextNumber(1.8, 2.8), M.Wood, Color3.fromRGB(86, 68, 50))
end

return Nature
