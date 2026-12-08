local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Perception = require(Shared.Modules.Perception)

return function(t)
	local expect = t.expect

	-- Fixed test values (independent of tuning changes in Data/Enemies).
	local vision = {
		Range = 60,
		NightMultiplier = 0.5,
		FlashlightMultiplier = 1.5,
		CrouchMultiplier = 0.5,
		ConeDegrees = 100,
		CloseRange = 5,
		GainPerSecond = 2,
		MinGainPerSecond = 0.5,
	}
	local footsteps = { Walk = 16, Sprint = 34, Downed = 3 }

	local function context(overrides)
		local value = {
			Distance = 20,
			AngleDegrees = 0,
			LineOfSight = true,
			Crouching = false,
			FlashlightOn = false,
			Daylight = 1,
			Lit = false,
		}
		for key, item in overrides or {} do
			value[key] = item
		end
		return value
	end

	t.describe("Perception: Tageslicht", function()
		t.it("ist tagsüber 1 und nachts 0", function()
			expect(Perception.Daylight(12)).toBe(1)
			expect(Perception.Daylight(23)).toBe(0)
			expect(Perception.Daylight(2)).toBe(0)
		end)

		t.it("geht in der Dämmerung gleichmäßig über", function()
			expect(Perception.Daylight(6)).toBeNear(0.5)
			expect(Perception.Daylight(19)).toBeNear(0.5)
		end)

		t.it("rechnet Uhrzeiten über 24 Uhr richtig um", function()
			expect(Perception.Daylight(36)).toBe(1)
		end)
	end)

	t.describe("Perception: Sichtweite", function()
		t.it("ist tagsüber voll und nachts verkürzt", function()
			expect(Perception.SightRange(vision, context())).toBeNear(60)
			expect(Perception.SightRange(vision, context({ Daylight = 0 }))).toBeNear(30)
		end)

		t.it("eine eingeschaltete Taschenlampe macht nachts sichtbarer, aber nie mehr als die volle Weite", function()
			expect(Perception.SightRange(vision, context({ Daylight = 0, FlashlightOn = true }))).toBeNear(45)
			expect(Perception.SightRange(vision, context({ FlashlightOn = true }))).toBeNear(60)
		end)

		t.it("ein beleuchteter Bereich zählt wie Tageslicht", function()
			expect(Perception.SightRange(vision, context({ Daylight = 0, Lit = true }))).toBeNear(60)
		end)

		t.it("Ducken halbiert die Weite (in diesem Testwert)", function()
			expect(Perception.SightRange(vision, context({ Daylight = 0, Crouching = true }))).toBeNear(15)
		end)

		t.it("schlechtes Wetter verkürzt die Weite (Phase 8a)", function()
			expect(Perception.SightRange(vision, context({ WeatherSight = 0.7 }))).toBeNear(42)
			expect(Perception.SightRange(vision, context({ Daylight = 0, WeatherSight = 0.5 }))).toBeNear(15)
		end)

		t.it("ohne Wetterangabe bleibt die Weite unverändert, mehr als 1 wird nicht angerechnet", function()
			expect(Perception.SightRange(vision, context({ WeatherSight = nil }))).toBeNear(60)
			expect(Perception.SightRange(vision, context({ WeatherSight = 1.5 }))).toBeNear(60)
		end)

		t.it("ganz nah wird man auch im Sturm bemerkt", function()
			expect(Perception.CanSee(vision, context({ Distance = 4, WeatherSight = 0.1 }))).toBeTrue()
			expect(Perception.CanSee(vision, context({ Distance = 40, WeatherSight = 0.5 }))).toBeFalse()
		end)
	end)

	t.describe("Perception: Sehen", function()
		t.it("sieht ein Ziel vorn in Reichweite", function()
			expect(Perception.CanSee(vision, context())).toBeTrue()
		end)

		t.it("sieht nichts ohne freie Sichtlinie", function()
			expect(Perception.CanSee(vision, context({ LineOfSight = false, Distance = 2 }))).toBeFalse()
		end)

		t.it("sieht nichts außerhalb des Sichtkegels, außer ganz aus der Nähe", function()
			expect(Perception.CanSee(vision, context({ AngleDegrees = 70 }))).toBeFalse()
			expect(Perception.CanSee(vision, context({ AngleDegrees = 170, Distance = 4 }))).toBeTrue()
		end)

		t.it("nachts bleibt ein geduckter Spieler ohne Licht auf 20 Studs unsichtbar", function()
			expect(Perception.CanSee(vision, context({ Daylight = 0, Crouching = true }))).toBeFalse()
			expect(Perception.CanSee(vision, context({ Daylight = 0, Crouching = true, FlashlightOn = true })))
				.toBeTrue()
		end)
	end)

	t.describe("Perception: Aufmerksamkeit", function()
		t.it("steigt nah schneller als am Rand der Sichtweite", function()
			local near = Perception.SightGain(vision, context({ Distance = 6 }))
			local far = Perception.SightGain(vision, context({ Distance = 58 }))
			expect(near).toBeGreaterThan(far)
			expect(far).toBeGreaterThan(0)
		end)

		t.it("ohne Sicht gibt es keinen Zuwachs", function()
			expect(Perception.SightGain(vision, context({ LineOfSight = false }))).toBe(0)
		end)

		t.it("steigt höchstens bis 1 und sinkt höchstens bis 0", function()
			expect(Perception.UpdateAwareness(0.9, 2, 0.2, 1)).toBe(1)
			expect(Perception.UpdateAwareness(0.1, 0, 0.2, 1)).toBe(0)
			expect(Perception.UpdateAwareness(0.5, 0, 0.2, 1)).toBeNear(0.3)
		end)
	end)

	t.describe("Perception: Hören", function()
		t.it("Schritte sind beim Sprinten lauter als beim Gehen und geduckt am leisesten", function()
			local walk = Perception.FootstepRadius(footsteps, "Walk", 0.4, true)
			local sprint = Perception.FootstepRadius(footsteps, "Sprint", 0.4, true)
			local crouch = Perception.FootstepRadius(footsteps, "Crouch", 0.4, true)
			expect(sprint).toBeGreaterThan(walk)
			expect(walk).toBeGreaterThan(crouch)
			expect(crouch).toBeNear(6.4)
		end)

		t.it("wer stillsteht, macht keine Schritte", function()
			expect(Perception.FootstepRadius(footsteps, "Sprint", 0.4, false)).toBe(0)
		end)

		t.it("Regen übertönt Geräusche: der Radius schrumpft mit dem Wetter (Phase 8a)", function()
			expect(Perception.WeatherRadius(20, 0.65)).toBeNear(13)
			expect(Perception.WeatherRadius(20, 1)).toBeNear(20)
			expect(Perception.WeatherRadius(20, 2)).toBeNear(20)
			local hearing = { Multiplier = 1 }
			expect(Perception.CanHear(hearing, Perception.WeatherRadius(16, 0.5), 10)).toBeFalse()
		end)

		t.it("ein Geräusch wird innerhalb seines Radius gehört", function()
			local hearing = { Multiplier = 1 }
			expect(Perception.CanHear(hearing, 16, 15)).toBeTrue()
			expect(Perception.CanHear(hearing, 16, 17)).toBeFalse()
			expect(Perception.CanHear(hearing, 0, 0)).toBeFalse()
		end)

		t.it("ein schärferes Gehör hört weiter", function()
			expect(Perception.CanHear({ Multiplier = 1.5 }, 16, 20)).toBeTrue()
		end)
	end)
end
