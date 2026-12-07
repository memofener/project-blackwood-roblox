local ServerScriptService = game:GetService("ServerScriptService")

local Wall = require(ServerScriptService:WaitForChild("Server").World.Builder.Wall)

return function(t)
	local expect = t.expect

	local function area(rects): number
		local total = 0
		for _, rect in rects do
			total += (rect.X1 - rect.X0) * (rect.Y1 - rect.Y0)
		end
		return total
	end

	local function overlaps(a, b): boolean
		local eps = 1e-6
		return a.X0 < b.X1 - eps and b.X0 < a.X1 - eps and a.Y0 < b.Y1 - eps and b.Y0 < a.Y1 - eps
	end

	t.describe("Wall.Segments", function()
		t.it("ist ohne Öffnungen ein einziges Rechteck", function()
			local rects = Wall.Segments(10, 8, nil)
			expect(#rects).toBe(1)
			expect(area(rects)).toBeNear(80)
		end)

		t.it("schneidet eine Tür aus: links, rechts und Sturz darüber", function()
			local rects = Wall.Segments(10, 8, { { X = 0, Y = 0, Width = 2, Height = 6, Kind = "Door" } })
			expect(#rects).toBe(3)
			expect(area(rects)).toBeNear(80 - 12)
		end)

		t.it("schneidet ein Fenster aus: Seiten, Brüstung und Sturz", function()
			local rects = Wall.Segments(10, 8, { { X = 1, Y = 3, Width = 2, Height = 2, Kind = "Window" } })
			expect(#rects).toBe(4)
			expect(area(rects)).toBeNear(80 - 4)
		end)

		t.it("verarbeitet unsortierte Öffnungen und Öffnungen am Rand", function()
			local rects = Wall.Segments(20, 10, {
				{ X = 6, Y = 2, Width = 2, Height = 3, Kind = "Window" },
				{ X = -9, Y = 0, Width = 2, Height = 7, Kind = "Door" },
			})
			expect(area(rects)).toBeNear(200 - 6 - 14)
			for i = 1, #rects do
				for j = i + 1, #rects do
					expect(overlaps(rects[i], rects[j])).toBe(false)
				end
			end
		end)

		t.it("verändert die Reihenfolge der übergebenen Öffnungen nicht", function()
			local openings = {
				{ X = 3, Y = 0, Width = 1, Height = 2, Kind = "Door" },
				{ X = -3, Y = 0, Width = 1, Height = 2, Kind = "Door" },
			}
			Wall.Segments(10, 4, openings)
			expect(openings[1].X).toBe(3)
		end)

		t.it("lehnt überlappende Öffnungen ab", function()
			expect(function()
				Wall.Segments(10, 8, {
					{ X = 0, Y = 0, Width = 4, Height = 6, Kind = "Door" },
					{ X = 1, Y = 3, Width = 2, Height = 2, Kind = "Window" },
				})
			end).toThrow("overlap")
		end)
	end)
end
