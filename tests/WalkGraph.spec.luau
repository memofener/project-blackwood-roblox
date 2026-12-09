local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local WalkGraph = require(Shared.Modules.WalkGraph)
local Walkways = require(Shared.Data.Walkways)
local WorldLayout = require(Shared.Data.WorldLayout)

return function(t)
	local expect = t.expect

	local function v(x: number, z: number): Vector3
		return Vector3.new(x, 0, z)
	end

	t.describe("WalkGraph", function()
		t.it("Punkte an derselben Stelle werden ein Knoten", function()
			local graph = WalkGraph.new()
			local a = WalkGraph.AddNode(graph, v(0, 0))
			local b = WalkGraph.AddNode(graph, v(0.2, 0))
			local c = WalkGraph.AddNode(graph, v(5, 0))
			expect(a).toBe(b)
			expect(c ~= a).toBe(true)
			expect(#graph.Nodes).toBe(2)
		end)
		t.it("AddPolyline legt Zwischenknoten an und verbindet sie in beide Richtungen", function()
			local graph = WalkGraph.new()
			local indices = WalkGraph.AddPolyline(graph, { v(0, 0), v(100, 0) }, 24)
			expect(#indices).toBe(6) -- 5 Stücke zu je 20
			expect((graph.Nodes[indices[2]] - graph.Nodes[indices[1]]).Magnitude).toBeNear(20, 1e-6)
			expect(table.find(graph.Links[indices[1]], indices[2]) ~= nil).toBe(true)
			expect(table.find(graph.Links[indices[2]], indices[1]) ~= nil).toBe(true)
		end)
		t.it("Linien mit gemeinsamem Eckpunkt hängen zusammen", function()
			local graph = WalkGraph.new()
			WalkGraph.AddPolyline(graph, { v(0, 0), v(50, 0) }, 100)
			WalkGraph.AddPolyline(graph, { v(50, 0), v(50, 50) }, 100)
			expect(#graph.Nodes).toBe(3)
			expect(WalkGraph.CountReachable(graph, 1)).toBe(3)
		end)
		t.it("Path nimmt den kürzesten Weg", function()
			local graph = WalkGraph.new()
			-- kurz: 0,0 -> 10,0 -> 20,0; lang: 0,0 -> 0,30 -> 20,30 -> 20,0
			WalkGraph.AddPolyline(graph, { v(0, 0), v(10, 0), v(20, 0) }, 100)
			WalkGraph.AddPolyline(graph, { v(0, 0), v(0, 30), v(20, 30), v(20, 0) }, 100)
			local from = WalkGraph.Nearest(graph, v(0, 0)) :: number
			local to = WalkGraph.Nearest(graph, v(20, 0)) :: number
			local path = WalkGraph.Path(graph, from, to)
			expect(path ~= nil).toBe(true)
			if path then
				expect(#path).toBe(3)
				expect(WalkGraph.Length(graph, path)).toBeNear(20, 1e-6)
			end
		end)
		t.it("Path ohne Verbindung liefert nil, zum selben Knoten nur den Knoten", function()
			local graph = WalkGraph.new()
			WalkGraph.AddPolyline(graph, { v(0, 0), v(10, 0) }, 100)
			WalkGraph.AddPolyline(graph, { v(50, 0), v(60, 0) }, 100)
			expect(WalkGraph.Path(graph, 1, 3)).toBeNil()
			expect(WalkGraph.Path(graph, 1, 99)).toBeNil()
			local same = WalkGraph.Path(graph, 2, 2)
			expect(same ~= nil and #same == 1 and same[1] == 2).toBe(true)
		end)
		t.it("Nearest misst flach (die Höhe zählt nicht)", function()
			local graph = WalkGraph.new()
			WalkGraph.AddNode(graph, v(0, 0))
			WalkGraph.AddNode(graph, v(10, 0))
			local index, distance = WalkGraph.Nearest(graph, Vector3.new(9, 50, 0))
			expect(index).toBe(2)
			expect(distance).toBeNear(1, 1e-6)
		end)
	end)

	t.describe("Gehwege (Data/Walkways)", function()
		local graph = Walkways.Graph
		local main = WorldLayout.MainStreet
		local maple = WorldLayout.MapleStreet
		local pine = WorldLayout.PineStreet
		local bounds = WorldLayout.Bounds

		local function onRoad(position: Vector3): boolean
			local onMain = math.abs(position.Z) < main.RoadHalfWidth and position.X >= main.MinX
				and position.X <= main.MaxX
			local onMaple = math.abs(position.X - maple.X) < maple.RoadHalfWidth and position.Z >= main.RoadHalfWidth
				and position.Z <= maple.EndZ
			local onPine = math.abs(position.X - pine.X) < pine.RoadHalfWidth and position.Z >= main.RoadHalfWidth
				and position.Z <= pine.EndZ
			return onMain or onMaple or onPine
		end

		t.it("das Gehwegnetz hängt zusammen", function()
			expect(#graph.Nodes).toBeGreaterThan(20)
			expect(WalkGraph.CountReachable(graph, 1)).toBe(#graph.Nodes)
		end)
		t.it("jeder Knoten liegt auf Gehweghöhe in der Stadt", function()
			for _, node in graph.Nodes do
				expect(node.Y).toBeNear(0.8, 1e-6)
				expect(node.X > bounds.MinX and node.X < bounds.MaxX).toBe(true)
				expect(node.Z > bounds.MinZ and node.Z < bounds.MaxZ).toBe(true)
			end
		end)
		t.it("kein Abschnitt ist länger als der Knotenabstand", function()
			for index, links in graph.Links do
				for _, other in links do
					expect((graph.Nodes[other] - graph.Nodes[index]).Magnitude <= Walkways.Spacing + 1e-6).toBe(true)
				end
			end
		end)
		t.it("Haltestellen der Passanten liegen nie auf der Fahrbahn, Zebrastreifen schon", function()
			expect(#Walkways.Spots).toBeGreaterThan(10)
			local spot = {}
			for _, index in Walkways.Spots do
				spot[index] = true
				expect(onRoad(graph.Nodes[index])).toBe(false)
			end
			local crossing = 0
			for index, node in graph.Nodes do
				if not spot[index] then
					crossing += 1
					expect(onRoad(node)).toBe(true)
				end
			end
			expect(crossing).toBeGreaterThan(0)
		end)
	end)
end
