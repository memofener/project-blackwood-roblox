--[[
	TerrainBuilder.CutSurface (Phase 9a): the height the ground can have at most near a
	stepped cut into a hillside (the ridge site). Pure maths; no terrain is changed here.
	Cut(cf, size, rise, run, steps): level inside the rectangle, and every `run` studs further
	out the ground may be `rise` studs higher, for `steps` steps.
]]

local ServerScriptService = game:GetService("ServerScriptService")

local TerrainBuilder = require(ServerScriptService:WaitForChild("Server").World.Builder.TerrainBuilder)

return function(t)
	local expect = t.expect

	local RISE, RUN, STEPS = 6, 3, 8
	local size = Vector2.new(20, 40) -- 20 wide (local X), 40 long (local Z)

	local function surface(cf: CFrame, x: number, z: number): number
		return TerrainBuilder.CutSurface(cf, size, RISE, RUN, STEPS, x, z)
	end

	t.describe("Geländeschnitt (TerrainBuilder.CutSurface)", function()
		local straight = CFrame.new(100, 0, -50)

		t.it("innerhalb des Rechtecks und auf seinem Rand ist der Boden eben (Höhe 0)", function()
			expect(surface(straight, 100, -50)).toBe(0)
			expect(surface(straight, 110, -50)).toBe(0) -- Rand in X
			expect(surface(straight, 100, -30)).toBe(0) -- Rand in Z
			expect(surface(straight, 109.9, -69.9)).toBe(0)
		end)

		t.it("jede Stufe ist RUN Studs breit und RISE Studs höher", function()
			expect(surface(straight, 110.5, -50)).toBe(RISE)
			expect(surface(straight, 113, -50)).toBe(RISE) -- genau eine Stufe weit
			expect(surface(straight, 113.5, -50)).toBe(2 * RISE)
			expect(surface(straight, 100, -30 + 3 * RUN)).toBe(3 * RISE) -- jenseits des Rands in Z
		end)

		t.it("außerhalb der letzten Stufe wirkt der Schnitt nicht mehr", function()
			expect(surface(straight, 110 + STEPS * RUN, -50)).toBe(STEPS * RISE)
			expect(surface(straight, 110 + STEPS * RUN + 0.5, -50)).toBe(math.huge)
		end)

		t.it("die Höhe der Mitte (Y) spielt keine Rolle", function()
			local raised = CFrame.new(100, 25, -50)
			expect(surface(raised, 100, -50)).toBe(0)
			expect(surface(raised, 113.5, -50)).toBe(2 * RISE)
		end)

		t.it("ein gedrehter Schnitt folgt seiner eigenen Richtung", function()
			-- long side (local Z) along world X
			local turned = CFrame.lookAt(Vector3.new(0, 0, 0), Vector3.new(1, 0, 0))
			expect(surface(turned, 19.9, 0)).toBe(0) -- 20 entlang der Länge: noch innen
			expect(surface(turned, 0, 9.9)).toBe(0) -- 10 quer: noch innen
			expect(surface(turned, 0, 11)).toBe(RISE) -- quer: schon außen
			expect(surface(turned, 21, 0)).toBe(RISE)
		end)

		t.it("an der Ecke zählt die größere Entfernung, nicht die Summe", function()
			-- 2 studs past the X edge and 2 past the Z edge: still the first step
			expect(surface(straight, 112, -28)).toBe(RISE)
		end)
	end)
end
