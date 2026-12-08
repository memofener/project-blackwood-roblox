local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local EnvironmentConfig = require(Shared.Config.Environment)
local WeatherMath = require(Shared.Modules.WeatherMath)

return function(t)
	local expect = t.expect

	-- Fixed test values (independent of tuning changes in Config/Environment).
	local states = {
		Clear = { Weight = 3, Sight = 1, Rain = 0 },
		Rain = { Weight = 2, Sight = 0.8, Rain = 0.5 },
		Storm = { Weight = 1, Sight = 0.6, Rain = 1, MinDuration = 50, MaxDuration = 60 },
		Never = { Weight = 0, Sight = 1, Rain = 0 },
	}
	local weather = { MinDuration = 100, MaxDuration = 200 }
	local lightning = { MinInterval = 10, MaxInterval = 30, MinDistance = 50, MaxDistance = 250 }
	local thunder = { SpeedOfSound = 100, MaxDelay = 5, NearDistance = 200, FullVolumeDistance = 100,
		SilentDistance = 1100 }

	t.describe("WeatherMath: Übergänge", function()
		t.it("blendet linear und hört am Ende auf", function()
			expect(WeatherMath.Blend(0, 10, 0, 20)).toBeNear(0)
			expect(WeatherMath.Blend(0, 10, 5, 20)).toBeNear(2.5)
			expect(WeatherMath.Blend(0, 10, 50, 20)).toBeNear(10)
		end)

		t.it("springt ohne Blendzeit sofort auf den Zielwert", function()
			expect(WeatherMath.Blend(0, 10, 0, 0)).toBeNear(10)
		end)

		t.it("mischt Wetterwerte während eines Wechsels", function()
			expect(WeatherMath.Factor(states, "Clear", "Storm", "Sight", 10, 20, 1)).toBeNear(0.8)
			expect(WeatherMath.Factor(states, nil, "Rain", "Sight", 0, 20, 1)).toBeNear(0.8)
		end)

		t.it("fehlende Felder oder Zustände zählen als Ersatzwert", function()
			expect(WeatherMath.Factor(states, "Clear", "Clear", "Hearing", 0, 20, 1)).toBeNear(1)
			expect(WeatherMath.Factor(states, "Unbekannt", "Rain", "Rain", 0, 20, 0)).toBeNear(0)
		end)
	end)

	t.describe("WeatherMath: Dauer und nächster Zustand", function()
		t.it("nutzt die allgemeine Dauer oder die des Zustands", function()
			expect(WeatherMath.Duration(states, weather, "Clear", 0)).toBeNear(100)
			expect(WeatherMath.Duration(states, weather, "Clear", 1)).toBeNear(200)
			expect(WeatherMath.Duration(states, weather, "Storm", 0.5)).toBeNear(55)
		end)

		t.it("wählt nie den aktuellen Zustand und nie einen mit Gewicht 0", function()
			for roll = 0, 1, 0.05 do
				local nextState = WeatherMath.PickNext(states, "Rain", roll)
				expect(nextState ~= "Rain").toBeTrue()
				expect(nextState ~= "Never").toBeTrue()
			end
		end)

		t.it("verteilt nach Gewicht (sortierte Namen: Clear vor Storm)", function()
			-- ohne Rain: Clear 3, Storm 1 -> Clear bis 0.75, danach Storm
			expect(WeatherMath.PickNext(states, "Rain", 0.7)).toBe("Clear")
			expect(WeatherMath.PickNext(states, "Rain", 0.8)).toBe("Storm")
		end)

		t.it("bleibt beim aktuellen Zustand, wenn es keine Alternative gibt", function()
			expect(WeatherMath.PickNext({ Clear = { Weight = 1 } }, "Clear", 0.5)).toBe("Clear")
		end)
	end)

	t.describe("WeatherMath: Blitz und Donner", function()
		t.it("der nächste Blitz kommt im eingestellten Abstand", function()
			expect(WeatherMath.NextStrikeDelay(lightning, 0)).toBeNear(10)
			expect(WeatherMath.NextStrikeDelay(lightning, 1)).toBeNear(30)
		end)

		t.it("ein Einschlag liegt in der eingestellten Entfernung", function()
			for roll = 0, 1, 0.1 do
				local offset = WeatherMath.StrikeOffset(lightning, roll, roll)
				expect(offset.Y).toBeNear(0)
				expect(offset.Magnitude >= 49.999 and offset.Magnitude <= 250.001).toBeTrue()
			end
		end)

		t.it("Donner kommt später, je weiter der Blitz entfernt ist, aber höchstens nach MaxDelay", function()
			expect(WeatherMath.ThunderDelay(0, thunder)).toBeNear(0)
			expect(WeatherMath.ThunderDelay(250, thunder)).toBeNear(2.5)
			expect(WeatherMath.ThunderDelay(5000, thunder)).toBeNear(5)
		end)

		t.it("Donner wird mit der Entfernung leiser", function()
			expect(WeatherMath.ThunderVolume(50, thunder)).toBeNear(1)
			expect(WeatherMath.ThunderVolume(600, thunder)).toBeNear(0.5)
			expect(WeatherMath.ThunderVolume(2000, thunder)).toBeNear(0)
		end)

		t.it("nahe Einschläge klingen anders als ferne", function()
			expect(WeatherMath.ThunderSound(150, thunder)).toBe("ThunderNear")
			expect(WeatherMath.ThunderSound(500, thunder)).toBe("ThunderFar")
		end)

		t.it("der Blitz leuchtet zweimal auf und verlischt dann", function()
			expect(WeatherMath.FlashCurve(0, 1)).toBeNear(1)
			expect(WeatherMath.FlashCurve(0.15, 1)).toBeNear(0.2)
			expect(WeatherMath.FlashCurve(0.3, 1)).toBeNear(0.8)
			expect(WeatherMath.FlashCurve(1, 1)).toBe(0)
			expect(WeatherMath.FlashCurve(-0.1, 1)).toBe(0)
			for elapsed = 0, 1, 0.02 do
				local value = WeatherMath.FlashCurve(elapsed, 1)
				expect(value >= 0 and value <= 1).toBeTrue()
			end
		end)
	end)

	t.describe("WeatherMath: Regen", function()
		t.it("regnet nach Stärke und nie unter einem Dach", function()
			expect(WeatherMath.RainRate(0.5, false, 600)).toBeNear(300)
			expect(WeatherMath.RainRate(1, true, 600)).toBe(0)
			expect(WeatherMath.RainRate(3, false, 600)).toBeNear(600)
		end)
	end)

	t.describe("Wetter-Konfiguration (Phase 8a)", function()
		t.it("jeder Zustand hat alle Werte, die Server und Client lesen", function()
			for name, state in EnvironmentConfig.Weather.States do
				for _, key in { "Weight", "DensityAdd", "HazeAdd", "Dim", "Rain", "Wind", "Sight", "Hearing" } do
					if type(state[key]) ~= "number" then
						error(("Wetter '%s' hat keinen Zahlenwert '%s'"):format(name, key))
					end
				end
				expect(state.Sight > 0 and state.Sight <= 1).toBeTrue()
				expect(state.Hearing > 0 and state.Hearing <= 1).toBeTrue()
			end
		end)

		t.it("es gibt Regen und Gewitter, und nur das Gewitter blitzt", function()
			local states = EnvironmentConfig.Weather.States
			expect(states.Rain ~= nil).toBeTrue()
			expect(states.Storm ~= nil).toBeTrue()
			expect(states.Storm.Lightning).toBe(true)
			expect(states.Rain.Lightning == true).toBeFalse()
			expect(states[EnvironmentConfig.Weather.Initial] ~= nil).toBeTrue()
		end)
	end)
end
