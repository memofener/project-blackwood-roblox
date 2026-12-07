local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local EnvironmentMath = require(Shared.Modules.EnvironmentMath)
local EnvironmentConfig = require(Shared.Config.Environment)

return function(t)
	local expect = t.expect

	t.describe("EnvironmentMath.ClockAt", function()
		t.it("läuft mit dem Zeitfaktor weiter und beginnt nach 24 Uhr bei 0", function()
			expect(EnvironmentMath.ClockAt(23, 100, 0.5, 104)).toBeNear(1)
			expect(EnvironmentMath.ClockAt(10, 0, 0, 1000)).toBeNear(10)
		end)
	end)

	t.describe("EnvironmentMath.IsNight", function()
		t.it("erkennt eine Nacht über Mitternacht", function()
			expect(EnvironmentMath.IsNight(23, 18.7, 6.4)).toBe(true)
			expect(EnvironmentMath.IsNight(3, 18.7, 6.4)).toBe(true)
			expect(EnvironmentMath.IsNight(12, 18.7, 6.4)).toBe(false)
			expect(EnvironmentMath.IsNight(18.7, 18.7, 6.4)).toBe(true)
			expect(EnvironmentMath.IsNight(6.4, 18.7, 6.4)).toBe(false)
		end)
		t.it("erkennt ein Zeitfenster ohne Mitternacht", function()
			expect(EnvironmentMath.IsNight(2, 1, 5)).toBe(true)
			expect(EnvironmentMath.IsNight(6, 1, 5)).toBe(false)
		end)
	end)

	t.describe("EnvironmentMath.Neighbors / Sample", function()
		local presets = {
			{ Hour = 6, Brightness = 1 },
			{ Hour = 18, Brightness = 3 },
		}
		t.it("interpoliert zwischen Stützpunkten", function()
			local sample = EnvironmentMath.Sample(presets, 12)
			expect(sample.Brightness).toBeNear(2)
		end)
		t.it("rechnet über Mitternacht hinweg", function()
			local previous, following, alpha = EnvironmentMath.Neighbors(presets, 0)
			expect(previous.Hour).toBe(18)
			expect(following.Hour).toBe(6)
			expect(alpha).toBeNear(0.5)
		end)
		t.it("liefert genau auf einem Stützpunkt dessen Werte", function()
			expect(EnvironmentMath.Sample(presets, 18).Brightness).toBeNear(3)
		end)
		t.it("mischt Color3-Werte", function()
			local a = { Tint = Color3.new(0, 0, 0) }
			local b = { Tint = Color3.new(1, 1, 1) }
			local mixed = EnvironmentMath.Lerp(a, b, 0.5)
			expect(mixed.Tint.R).toBeNear(0.5, 1e-4)
		end)
	end)

	t.describe("Config/Environment: Lichtvorgaben", function()
		t.it("sind nach Uhrzeit sortiert und haben dieselben Felder", function()
			local presets = EnvironmentConfig.Presets
			local reference = presets[1]
			for index, preset in presets do
				if index > 1 then
					expect(preset.Hour).toBeGreaterThan(presets[index - 1].Hour)
				end
				for key in reference do
					expect(preset[key] ~= nil).toBe(true)
				end
			end
		end)
	end)
end
