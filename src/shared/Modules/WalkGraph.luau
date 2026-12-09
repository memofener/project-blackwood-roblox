--[[
	WalkGraph
	A small graph of walkable points (Phase 8b, pedestrians): nodes are positions on the
	sidewalks, links are straight stretches a person can walk (along a sidewalk or over a
	crosswalk). Pure: no instances, so the specs can check the town's walkways.

	  local graph = WalkGraph.new()
	  WalkGraph.AddPolyline(graph, { a, b, c }, 24) -- nodes at a, b, c and every <= 24 studs
	  local path = WalkGraph.Path(graph, fromNode, toNode) -- node indices, or nil

	Nodes closer than MERGE_DISTANCE are the same node, so lines that share a corner point
	are joined there.
]]

local WalkGraph = {}

export type Graph = {
	Nodes: { Vector3 },
	Links: { { number } },
}

local MERGE_DISTANCE = 0.5

function WalkGraph.new(): Graph
	return { Nodes = {}, Links = {} }
end

-- The node at `position` (an existing one if it is that close), returns its index.
function WalkGraph.AddNode(graph: Graph, position: Vector3): number
	for index, node in graph.Nodes do
		if (node - position).Magnitude < MERGE_DISTANCE then
			return index
		end
	end
	table.insert(graph.Nodes, position)
	table.insert(graph.Links, {})
	return #graph.Nodes
end

function WalkGraph.Connect(graph: Graph, a: number, b: number)
	if a == b then
		return
	end
	if not table.find(graph.Links[a], b) then
		table.insert(graph.Links[a], b)
	end
	if not table.find(graph.Links[b], a) then
		table.insert(graph.Links[b], a)
	end
end

-- Adds a line through `points`, with extra nodes so that no stretch is longer than
-- `spacing`. Returns the node indices in order.
function WalkGraph.AddPolyline(graph: Graph, points: { Vector3 }, spacing: number): { number }
	local indices = {}
	local previous: number? = nil
	local function step(position: Vector3)
		local index = WalkGraph.AddNode(graph, position)
		if previous then
			WalkGraph.Connect(graph, previous, index)
		end
		previous = index
		table.insert(indices, index)
	end
	for pointIndex, point in points do
		if pointIndex > 1 then
			local from = points[pointIndex - 1]
			local pieces = math.max(1, math.ceil((point - from).Magnitude / spacing))
			for piece = 1, pieces - 1 do
				step(from:Lerp(point, piece / pieces))
			end
		end
		step(point)
	end
	return indices
end

-- The node closest to `position` (flat distance) and that distance.
function WalkGraph.Nearest(graph: Graph, position: Vector3): (number?, number)
	local best, bestDistance = nil, math.huge
	for index, node in graph.Nodes do
		local distance = Vector2.new(node.X - position.X, node.Z - position.Z).Magnitude
		if distance < bestDistance then
			best, bestDistance = index, distance
		end
	end
	return best, bestDistance
end

-- Shortest way from node `from` to node `to` (Dijkstra): the node indices including both
-- ends, or nil if `to` cannot be reached.
function WalkGraph.Path(graph: Graph, from: number, to: number): { number }?
	local count = #graph.Nodes
	if from < 1 or from > count or to < 1 or to > count then
		return nil
	end
	local distance = table.create(count, math.huge)
	local previous: { [number]: number } = {}
	local done = table.create(count, false)
	distance[from] = 0
	for _ = 1, count do
		local current, currentDistance = nil, math.huge
		for index = 1, count do
			if not done[index] and distance[index] < currentDistance then
				current, currentDistance = index, distance[index]
			end
		end
		if current == nil or current == to then
			break
		end
		done[current] = true
		for _, neighbour in graph.Links[current] do
			local candidate = currentDistance + (graph.Nodes[neighbour] - graph.Nodes[current]).Magnitude
			if candidate < distance[neighbour] then
				distance[neighbour] = candidate
				previous[neighbour] = current
			end
		end
	end
	if distance[to] == math.huge then
		return nil
	end
	local path = { to }
	local node = to
	while node ~= from do
		node = previous[node]
		table.insert(path, 1, node)
	end
	return path
end

-- Total length of a path of node indices.
function WalkGraph.Length(graph: Graph, path: { number }): number
	local total = 0
	for index = 2, #path do
		total += (graph.Nodes[path[index]] - graph.Nodes[path[index - 1]]).Magnitude
	end
	return total
end

-- How many nodes can be reached from `from` (the whole graph if it is connected).
function WalkGraph.CountReachable(graph: Graph, from: number): number
	local seen = { [from] = true }
	local queue = { from }
	local count = 0
	while #queue > 0 do
		local node = table.remove(queue) :: number
		count += 1
		for _, neighbour in graph.Links[node] do
			if not seen[neighbour] then
				seen[neighbour] = true
				table.insert(queue, neighbour)
			end
		end
	end
	return count
end

return WalkGraph
