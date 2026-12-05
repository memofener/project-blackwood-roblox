--[[
	Wall
	Builds a straight wall with rectangular openings (doors, windows) out of the minimum
	number of solid pieces. The cutting maths (Wall.Segments) is pure and unit tested.

	Wall-local space: origin at the wall's centre line at floor level, X runs along the wall
	(-length/2 .. length/2), Y up (0 .. height), and the CFrame's LookVector points OUTSIDE.

	opening = { X = centre along wall, Y = sill height, Width, Height, Kind = "Window"|"Door" }
]]

local Primitives = require(script.Parent.Primitives)

local Wall = {}

local EPSILON = 0.01

-- Returns solid rectangles { X0, X1, Y0, Y1 } covering the wall minus the openings.
function Wall.Segments(length: number, height: number, openings)
	local sorted = table.clone(openings or {})
	table.sort(sorted, function(a, b)
		return a.X < b.X
	end)

	local rects = {}
	local cursor = -length / 2
	for _, opening in sorted do
		local left = math.max(opening.X - opening.Width / 2, -length / 2)
		local right = math.min(opening.X + opening.Width / 2, length / 2)
		assert(left >= cursor - EPSILON, "wall openings overlap")
		if left > cursor + EPSILON then
			table.insert(rects, { X0 = cursor, X1 = left, Y0 = 0, Y1 = height })
		end
		if opening.Y > EPSILON then
			table.insert(rects, { X0 = left, X1 = right, Y0 = 0, Y1 = opening.Y })
		end
		local top = opening.Y + opening.Height
		if top < height - EPSILON then
			table.insert(rects, { X0 = left, X1 = right, Y0 = top, Y1 = height })
		end
		cursor = right
	end
	if cursor < length / 2 - EPSILON then
		table.insert(rects, { X0 = cursor, X1 = length / 2, Y0 = 0, Y1 = height })
	end
	return rects
end

--[[
	style = {
		Material, Color,                 -- wall surface
		TrimColor,                       -- window sills / door frames
		GlassColor, GlassTransparency,
		LitWindows = bool                -- tag window glass as NightLamp (glows at night)
	}
	Returns the list of door openings as wall-local CFrames (centre of the opening) so the
	caller can hang door panels in them.
]]
function Wall.Build(parent: Instance, cf: CFrame, length: number, height: number, thickness: number,
	openings, style)
	for _, rect in Wall.Segments(length, height, openings) do
		local width = rect.X1 - rect.X0
		local tall = rect.Y1 - rect.Y0
		Primitives.Box(parent,
			cf * CFrame.new((rect.X0 + rect.X1) / 2, (rect.Y0 + rect.Y1) / 2, 0),
			Vector3.new(width, tall, thickness),
			style.Material, style.Color)
	end

	local doorFrames = {}
	local trim = style.TrimColor or Color3.fromRGB(225, 222, 214)
	for _, opening in openings or {} do
		local centre = cf * CFrame.new(opening.X, opening.Y + opening.Height / 2, 0)
		if opening.Kind == "Window" then
			local glass = Primitives.Box(parent, centre, Vector3.new(opening.Width, opening.Height, 0.2),
				Enum.Material.Glass, style.GlassColor or Color3.fromRGB(70, 82, 92), {
					Transparency = style.GlassTransparency or 0.35,
					Reflectance = 0.08,
					CastShadow = false,
				})
			if style.LitWindows then
				Primitives.Tag(glass, "NightLamp")
			end
			-- outside sill
			Primitives.Box(parent,
				cf * CFrame.new(opening.X, opening.Y - 0.15, -thickness / 2 - 0.25),
				Vector3.new(opening.Width + 0.8, 0.3, 0.5), Enum.Material.SmoothPlastic, trim)
			-- head trim
			Primitives.Box(parent,
				cf * CFrame.new(opening.X, opening.Y + opening.Height + 0.15, -thickness / 2 - 0.1),
				Vector3.new(opening.Width + 0.8, 0.3, 0.2), Enum.Material.SmoothPlastic, trim)
		else
			-- door frame (outside face)
			local frameDepth = -thickness / 2 - 0.1
			Primitives.Box(parent,
				cf * CFrame.new(opening.X - opening.Width / 2 - 0.2, opening.Y + opening.Height / 2, frameDepth),
				Vector3.new(0.4, opening.Height + 0.4, 0.2), Enum.Material.SmoothPlastic, trim)
			Primitives.Box(parent,
				cf * CFrame.new(opening.X + opening.Width / 2 + 0.2, opening.Y + opening.Height / 2, frameDepth),
				Vector3.new(0.4, opening.Height + 0.4, 0.2), Enum.Material.SmoothPlastic, trim)
			Primitives.Box(parent,
				cf * CFrame.new(opening.X, opening.Y + opening.Height + 0.2, frameDepth),
				Vector3.new(opening.Width + 0.8, 0.4, 0.2), Enum.Material.SmoothPlastic, trim)
			table.insert(doorFrames, centre)
		end
	end
	return doorFrames
end

return Wall
