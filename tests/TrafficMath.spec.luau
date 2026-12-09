local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local TrafficMath = require(Shared.Modules.TrafficMath)
local TrafficRoutes = require(Shared.Data.TrafficRoutes)
local TrafficConfig = require(Shared.Config.Traffic)
local WorldLayout = require(Shared.Data.WorldLayout)

return function(t)
	local expect = t.expect

	-- Quadrat mit 100 Studs Seitenlänge, abwechselnd Tempo 20 und 10
	local function square()
		return TrafficMath.Prepare({
			Id = "Quadrat",
			Points = { Vector3.new(0, 0, 0), Vector3.new(100, 0, 0), Vector3.new(100, 0, 100), Vector3.new(0, 0, 100) },
			Speeds = { 20, 10, 20, 10 },
		})
	end

	-- Kreis aus 36 kurzen Stücken (wie die Kurven der echten Routen)
	local function circle()
		local points, speeds = {}, {}
		for index = 0, 35 do
			local angle = math.rad(index * 10)
			table.insert(points, Vector3.new(math.cos(angle) * 50, 0, math.sin(angle) * 50))
			table.insert(speeds, 10)
		end
		return TrafficMath.Prepare({ Id = "Kreis", Points = points, Speeds = speeds })
	end

	t.describe("TrafficMath: Strecken", function()
		t.it("Prepare berechnet Gesamtlänge und Startpunkte der Abschnitte", function()
			local route = square()
			expect(route.Total).toBeNear(400, 1e-6)
			expect(route.Starts[1]).toBe(0)
			expect(route.Starts[3]).toBeNear(200, 1e-6)
		end)
		t.it("Wrap und Ahead rechnen rund um die Schleife", function()
			local route = square()
			expect(TrafficMath.Wrap(route, -10)).toBeNear(390, 1e-6)
			expect(TrafficMath.Wrap(route, 410)).toBeNear(10, 1e-6)
			expect(TrafficMath.Ahead(route, 390, 10)).toBeNear(20, 1e-6)
			expect(TrafficMath.Ahead(route, 10, 390)).toBeNear(380, 1e-6)
		end)
		t.it("SegmentAt und PositionAt finden den richtigen Abschnitt", function()
			local route = square()
			local index, into = TrafficMath.SegmentAt(route, 150)
			expect(index).toBe(2)
			expect(into).toBeNear(50, 1e-6)
			local position = TrafficMath.PositionAt(route, 150)
			expect(position.X).toBeNear(100, 1e-6)
			expect(position.Z).toBeNear(50, 1e-6)
			local wrapped = TrafficMath.PositionAt(route, 450)
			expect(wrapped.X).toBeNear(50, 1e-6)
			expect(wrapped.Z).toBeNear(0, 1e-6)
		end)
		t.it("FrameAt schaut in Fahrtrichtung", function()
			local route = square()
			expect(TrafficMath.FrameAt(route, 50).LookVector.X).toBeNear(1, 1e-6)
			expect(TrafficMath.FrameAt(route, 150).LookVector.Z).toBeNear(1, 1e-6)
		end)
		t.it("ProjectDistance findet den nächsten Punkt der Strecke", function()
			local route = square()
			expect(TrafficMath.ProjectDistance(route, Vector3.new(50, 0, -3))).toBeNear(50, 1e-6)
			expect(TrafficMath.ProjectDistance(route, Vector3.new(103, 0, 20))).toBeNear(120, 1e-6)
		end)
	end)

	t.describe("TrafficMath: Tempo und Hindernisse", function()
		t.it("vor einem langsameren Abschnitt wird das erlaubte Tempo rechtzeitig kleiner", function()
			local route = square()
			-- 50 Studs vor dem Tempo-10-Abschnitt, Bremsung 2: sqrt(10^2 + 2*2*50)
			expect(TrafficMath.AllowedSpeed(route, 50, 60, 2)).toBeNear(math.sqrt(300), 1e-6)
			-- außerhalb der Vorausschau zählt nur das eigene Limit
			expect(TrafficMath.AllowedSpeed(route, 50, 40, 2)).toBe(20)
		end)
		t.it("DistanceAhead sieht Hindernisse in der Spur, nicht daneben, dahinter oder zu weit weg", function()
			local route = square()
			expect(TrafficMath.DistanceAhead(route, 10, 60, Vector3.new(40, 0, 1), 3)).toBeNear(30, 1e-6)
			expect(TrafficMath.DistanceAhead(route, 10, 60, Vector3.new(40, 0, 5), 3)).toBeNil()
			expect(TrafficMath.DistanceAhead(route, 10, 60, Vector3.new(5, 0, 0), 3)).toBeNil()
			expect(TrafficMath.DistanceAhead(route, 10, 60, Vector3.new(90, 0, 0), 3)).toBeNil()
		end)
		t.it("DistanceAhead folgt der Strecke um die Ecke", function()
			local route = square()
			expect(TrafficMath.DistanceAhead(route, 90, 60, Vector3.new(100, 0, 20), 3)).toBeNear(30, 1e-6)
			-- gleich nach der Ecke: was kurz dahinter liegt, ist nicht im Weg
			expect(TrafficMath.DistanceAhead(route, 101, 60, Vector3.new(98, 0, 0), 3)).toBeNil()
		end)
		t.it("in Kurven aus kurzen Stücken sieht ein Auto nicht, was knapp hinter ihm ist", function()
			local route = circle()
			local behind = TrafficMath.PositionAt(route, 19.5)
			expect(TrafficMath.DistanceAhead(route, 20, 30, behind, 7)).toBeNil()
			local ahead = TrafficMath.PositionAt(route, 25)
			expect(TrafficMath.DistanceAhead(route, 20, 30, ahead, 7)).toBeNear(5, 1e-3)
		end)
	end)

	t.describe("TrafficMath: Bewegungspläne", function()
		t.it("beschleunigt bis zum Zieltempo und fährt dann gleichmäßig", function()
			local plan = TrafficMath.NewPlan(0, 0, 10, 5, 8, 100)
			local s, v = TrafficMath.Evaluate(plan, 101)
			expect(s).toBeNear(2.5, 1e-6)
			expect(v).toBeNear(5, 1e-6)
			s, v = TrafficMath.Evaluate(plan, 104)
			expect(s).toBeNear(30, 1e-6)
			expect(v).toBeNear(10, 1e-6)
		end)
		t.it("bremst bis zum Stillstand und fährt nie rückwärts", function()
			local plan = TrafficMath.NewPlan(0, 10, 0, 5, 5, 0)
			local s, v = TrafficMath.Evaluate(plan, 10)
			expect(s).toBeNear(10, 1e-6)
			expect(v).toBe(0)
			local later = TrafficMath.Evaluate(plan, 60)
			expect(later).toBeNear(10, 1e-6)
		end)
		t.it("vor der Server-Startzeit steht der Plan am Anfang", function()
			local plan = TrafficMath.NewPlan(42, 8, 8, 5, 5, 100)
			expect((TrafficMath.Evaluate(plan, 90))).toBe(42)
		end)
		t.it("Choose hält genau am Haltepunkt", function()
			local plan = TrafficMath.Choose(0, 10, 20, 5, 5, 10, 0)
			local s, v = TrafficMath.Evaluate(plan, 100)
			expect(s).toBeNear(5, 1e-6)
			expect(v).toBe(0)
		end)
		t.it("Choose bleibt stehen, wenn der Haltepunkt erreicht ist", function()
			local plan = TrafficMath.Choose(30, 0, 20, 0.01, 5, 10, 0)
			expect((TrafficMath.Evaluate(plan, 50))).toBe(30)
		end)
		t.it("Choose fährt nie schneller, als es zum Anhalten noch reicht", function()
			local plan = TrafficMath.Choose(0, 2, 20, 10, 5, 10, 0)
			expect(plan.VEnd).toBeLessThan(20)
			expect(plan.VEnd <= math.sqrt(2 * 10 * 0.85 * 10) + 1e-6).toBe(true)
			local free = TrafficMath.Choose(0, 2, 20, nil, 5, 10, 0)
			expect(free.VEnd).toBe(20)
		end)
		t.it("Differs erkennt nur echte Änderungen", function()
			local plan = TrafficMath.NewPlan(0, 10, 10, 5, 5, 0)
			expect(TrafficMath.Differs(plan, TrafficMath.NewPlan(20, 10, 10, 5, 5, 2), 2, 1, 0.3)).toBe(false)
			expect(TrafficMath.Differs(plan, TrafficMath.NewPlan(20, 10, 0, 5, 5, 2), 2, 1, 0.3)).toBe(true)
			expect(TrafficMath.Differs(nil, plan, 0, 1, 0.3)).toBe(true)
		end)
		t.it("ein Plan übersteht Kodieren und Dekodieren", function()
			local plan = { S0 = 123.456, V0 = 7.25, A = -3.5, VEnd = 0, T0 = 1700000000.125 }
			local decoded = TrafficMath.DecodePlan(TrafficMath.EncodePlan(plan))
			expect(decoded ~= nil).toBe(true)
			if decoded then
				expect(decoded.S0).toBeNear(plan.S0, 1e-3)
				expect(decoded.V0).toBeNear(plan.V0, 1e-3)
				expect(decoded.A).toBeNear(plan.A, 1e-3)
				expect(decoded.T0).toBeNear(plan.T0, 1e-3)
			end
		end)
		t.it("ungültige Pläne werden abgelehnt", function()
			expect(TrafficMath.DecodePlan(nil)).toBeNil()
			expect(TrafficMath.DecodePlan("kaputt")).toBeNil()
			expect(TrafficMath.DecodePlan("1;2;3;4")).toBeNil()
			expect(TrafficMath.DecodePlan("1;x;3;4;5")).toBeNil()
		end)
		t.it("CountForHour wählt das Zeitband, auch über Mitternacht", function()
			local bands = { { FromHour = 6.5, ToHour = 9, Count = 6 }, { FromHour = 22.5, ToHour = 6.5, Count = 1 } }
			expect(TrafficMath.CountForHour(bands, 7)).toBe(6)
			expect(TrafficMath.CountForHour(bands, 6.5)).toBe(6)
			expect(TrafficMath.CountForHour(bands, 23)).toBe(1)
			expect(TrafficMath.CountForHour(bands, 3)).toBe(1)
			expect(TrafficMath.CountForHour(bands, 12)).toBe(0)
		end)
	end)

	t.describe("Verkehrsrouten (Data/TrafficRoutes)", function()
		local bounds, east = WorldLayout.Bounds, WorldLayout.EastBounds
		local function onMap(position: Vector3): boolean
			local inTown = position.X >= bounds.MinX and position.X <= bounds.MaxX and position.Z >= bounds.MinZ
				and position.Z <= bounds.MaxZ
			local inEast = position.X >= east.MinX and position.X <= east.MaxX and position.Z >= east.MinZ
				and position.Z <= east.MaxZ
			return inTown or inEast
		end

		t.it("jede Route ist eine geschlossene Schleife mit einem Tempo pro Abschnitt", function()
			local count = 0
			for id, route in TrafficRoutes do
				count += 1
				expect(route.Id).toBe(id)
				expect(#route.Speeds).toBe(#route.Points)
				expect(route.Total).toBeGreaterThan(100)
				for index, point in route.Points do
					expect(route.Speeds[index]).toBeGreaterThan(0)
					expect(point.Y).toBeNear(0.2, 1e-6) -- Straßenhöhe
					expect(onMap(point)).toBe(true)
					local nextPoint = route.Points[index % #route.Points + 1]
					expect((nextPoint - point).Magnitude).toBeGreaterThan(0.5)
				end
			end
			expect(count).toBeGreaterThan(1)
		end)
		t.it("keine Route knickt an einem Punkt um mehr als 20 Grad", function()
			for _, route in TrafficRoutes do
				local points = route.Points
				local count = #points
				for index = 1, count do
					local a, b, c = points[index], points[index % count + 1], points[(index + 1) % count + 1]
					local first = Vector3.new(b.X - a.X, 0, b.Z - a.Z).Unit
					local second = Vector3.new(c.X - b.X, 0, c.Z - b.Z).Unit
					local angle = math.deg(math.acos(math.clamp(first:Dot(second), -1, 1)))
					expect(angle <= 20).toBe(true)
				end
			end
		end)
		t.it("Rechtsverkehr: ostwärts auf der Südspur (+Z), westwärts auf der Nordspur", function()
			local route = TrafficRoutes.MainRoute9
			local eastbound = TrafficMath.FrameAt(route, TrafficMath.ProjectDistance(route, Vector3.new(0, 0.2, 5.5)))
			expect(eastbound.LookVector.X).toBeGreaterThan(0.9)
			local westbound = TrafficMath.FrameAt(route, TrafficMath.ProjectDistance(route, Vector3.new(0, 0.2, -5.5)))
			expect(westbound.LookVector.X).toBeLessThan(-0.9)
		end)
		t.it("Haltepunkte liegen auf der Route und haben eine bekannte Art", function()
			for _, route in TrafficRoutes do
				for _, stop in route.Stops or {} do
					expect(stop.S >= 0 and stop.S < route.Total).toBe(true)
					expect(stop.Kind == "Stop" or stop.Kind == "Yield").toBe(true)
					expect(onMap(stop.Junction)).toBe(true)
				end
			end
			expect(#(TrafficRoutes.TownLoop.Stops or {})).toBeGreaterThan(0)
		end)
		t.it("die Stoppschilder halten vor der Kreuzung, nicht in ihr", function()
			local main = WorldLayout.MainStreet
			for _, stop in TrafficRoutes.TownLoop.Stops or {} do
				if stop.Kind == "Stop" then
					local position = TrafficMath.PositionAt(TrafficRoutes.TownLoop, stop.S)
					-- die Fahrzeugfront steht hinter dem Gehweg der Main Street
					expect(position.Z - TrafficConfig.CarHalfLength).toBeGreaterThan(main.RoadHalfWidth + main.SidewalkWidth)
				end
			end
		end)
		t.it("die Konfiguration ist stimmig", function()
			expect(TrafficConfig.Braking).toBeGreaterThan(0)
			expect(TrafficConfig.Acceleration).toBeGreaterThan(0)
			expect(TrafficConfig.LookAhead).toBeGreaterThan(TrafficConfig.CarHalfLength * 2 + TrafficConfig.StopGap)
			expect(#TrafficConfig.Colors).toBeGreaterThan(0)
			for _, band in TrafficConfig.Density do
				expect(band.Count >= 0).toBe(true)
			end
		end)
	end)
end
