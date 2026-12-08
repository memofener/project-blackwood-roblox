local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local SecurityConfig = require(Shared.Config.Security)
local SecurityCameraMath = require(Shared.Modules.SecurityCameraMath)
local Perception = require(Shared.Modules.Perception)

return function(t)
	local expect = t.expect

	t.describe("SecurityCameraMath: Schwenk", function()
		t.it("schwenkt um die Grundrichtung, höchstens die halbe Schwenkbreite", function()
			for now = 0, 20, 0.37 do
				local yaw = SecurityCameraMath.Yaw(180, 70, 9, 0, now)
				expect(yaw >= 180 - 35 - 1e-6 and yaw <= 180 + 35 + 1e-6).toBe(true)
			end
		end)
		t.it("erreicht nach einer Viertelperiode den Rand des Schwenks", function()
			expect(SecurityCameraMath.Yaw(90, 80, 8, 0, 2)).toBeNear(130, 1e-6)
			expect(SecurityCameraMath.Yaw(90, 80, 8, 0, 6)).toBeNear(50, 1e-6)
		end)
		t.it("wiederholt sich nach einer Periode", function()
			expect(SecurityCameraMath.Yaw(45, 80, 12, 0.3, 5)).toBeNear(SecurityCameraMath.Yaw(45, 80, 12, 0.3, 17), 1e-6)
		end)
		t.it("die Phase verschiebt den Schwenk", function()
			local a = SecurityCameraMath.Yaw(0, 80, 10, 0, 3)
			local b = SecurityCameraMath.Yaw(0, 80, 10, 0.25, 3)
			expect(math.abs(a - b)).toBeGreaterThan(1)
		end)
		t.it("ohne Periode oder Schwenkbreite steht die Kamera still", function()
			expect(SecurityCameraMath.Yaw(135, 80, 0, 0, 42)).toBe(135)
			expect(SecurityCameraMath.Yaw(135, 0, 10, 0, 42)).toBe(135)
		end)
	end)

	t.describe("SecurityCameraMath: Blickrichtung", function()
		t.it("Gierwinkel 0 schaut nach Norden (-Z), 90 nach Westen, 180 nach Süden, 270 nach Osten", function()
			local north = SecurityCameraMath.Look(0, 0)
			expect(north.Z).toBeNear(-1, 1e-6)
			local west = SecurityCameraMath.Look(90, 0)
			expect(west.X).toBeNear(-1, 1e-6)
			local south = SecurityCameraMath.Look(180, 0)
			expect(south.Z).toBeNear(1, 1e-6)
			local east = SecurityCameraMath.Look(270, 0)
			expect(east.X).toBeNear(1, 1e-6)
		end)
		t.it("negativer Neigungswinkel schaut nach unten", function()
			local look = SecurityCameraMath.Look(0, -20)
			expect(look.Y).toBeLessThan(0)
			expect(look.Y).toBeNear(-math.sin(math.rad(20)), 1e-6)
		end)
		t.it("Winkel zum Ziel: geradeaus 0 Grad, seitlich 90 Grad, dahinter 180 Grad", function()
			local from = Vector3.new(0, 0, 0)
			local look = Vector3.new(0, 0, -1)
			expect(SecurityCameraMath.AngleTo(look, from, Vector3.new(0, 0, -10))).toBeNear(0, 1e-4)
			expect(SecurityCameraMath.AngleTo(look, from, Vector3.new(10, 0, 0))).toBeNear(90, 1e-4)
			expect(SecurityCameraMath.AngleTo(look, from, Vector3.new(0, 0, 10))).toBeNear(180, 1e-4)
		end)
		t.it("ein Ziel genau an der Kamera ergibt 0 Grad statt eines Fehlers", function()
			expect(SecurityCameraMath.AngleTo(Vector3.new(0, 0, -1), Vector3.one, Vector3.one)).toBe(0)
		end)
	end)

	t.describe("SecurityCameraMath: Alarmstufen", function()
		t.it("unter der Verdachtsschwelle wird nur gescannt", function()
			expect(SecurityCameraMath.State(0, 0.4, false)).toBe("Scan")
			expect(SecurityCameraMath.State(0.39, 0.4, false)).toBe("Scan")
		end)
		t.it("ab der Verdachtsschwelle ist die Kamera misstrauisch", function()
			expect(SecurityCameraMath.State(0.4, 0.4, false)).toBe("Suspicious")
			expect(SecurityCameraMath.State(0.99, 0.4, false)).toBe("Suspicious")
		end)
		t.it("volle Aufmerksamkeit oder ein laufender Alarm ergibt Alarm", function()
			expect(SecurityCameraMath.State(1, 0.4, false)).toBe("Alarm")
			expect(SecurityCameraMath.State(0, 0.4, true)).toBe("Alarm")
		end)
	end)

	t.describe("Config/Security", function()
		local vision = SecurityConfig.Vision

		t.it("hat sinnvolle Werte", function()
			expect(SecurityConfig.CheckInterval).toBeGreaterThan(0)
			expect(SecurityConfig.SuspiciousAt > 0 and SecurityConfig.SuspiciousAt < 1).toBe(true)
			expect(SecurityConfig.AlarmHold).toBeGreaterThan(0)
			expect(SecurityConfig.AlertRadius).toBeGreaterThan(0)
			expect(vision.Range).toBeGreaterThan(0)
			expect(vision.ConeDegrees > 0 and vision.ConeDegrees < 180).toBe(true)
			expect(vision.GainPerSecond >= vision.MinGainPerSecond).toBe(true)
			expect(vision.DecayPerSecond).toBeGreaterThan(0)
		end)
		t.it("hat eine Lampenfarbe für jeden Zustand", function()
			for _, state in { "Off", "Scan", "Suspicious", "Alarm" } do
				expect(typeof(SecurityConfig.Colors[state])).toBe("Color3")
			end
		end)
		t.it("bei Tag sieht die Kamera einen stehenden Spieler im Blickfeld", function()
			local context: Perception.SightContext = {
				Distance = 20,
				AngleDegrees = 5,
				LineOfSight = true,
				Crouching = false,
				FlashlightOn = false,
				Daylight = 1,
				Lit = false,
			}
			expect(Perception.CanSee(vision, context)).toBe(true)
			expect(Perception.SightGain(vision, context)).toBeGreaterThan(0)
		end)
		t.it("hinter der Kamera wird niemand gesehen, auch nicht aus nächster Nähe", function()
			local context: Perception.SightContext = {
				Distance = 2,
				AngleDegrees = 170,
				LineOfSight = true,
				Crouching = false,
				FlashlightOn = false,
				Daylight = 1,
				Lit = false,
			}
			expect(Perception.CanSee(vision, context)).toBe(false)
		end)
		t.it("nachts reicht die Kamera weniger weit, eine Taschenlampe verrät dich", function()
			local night: Perception.SightContext = {
				Distance = 0,
				AngleDegrees = 0,
				LineOfSight = true,
				Crouching = false,
				FlashlightOn = false,
				Daylight = 0,
				Lit = false,
			}
			local dark = Perception.SightRange(vision, night)
			expect(dark).toBeLessThan(vision.Range)
			night.FlashlightOn = true
			expect(Perception.SightRange(vision, night)).toBeGreaterThan(dark)
		end)
		t.it("so lange sie dich sieht, löst eine Kamera in wenigen Sekunden Alarm aus", function()
			-- am Rand der Reichweite, mit der langsamsten Zunahme
			local seconds = 1 / vision.MinGainPerSecond
			expect(seconds).toBeLessThan(10)
			local close = 1 / vision.GainPerSecond
			expect(close).toBeLessThan(2)
		end)
	end)
end
