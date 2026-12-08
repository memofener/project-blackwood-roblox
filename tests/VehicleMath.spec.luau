local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local VehiclesConfig = require(Shared.Config.Vehicles)
local VehicleMath = require(Shared.Modules.VehicleMath)

return function(t)
	local expect = t.expect

	-- Fixed test values (independent of tuning changes in Config/Vehicles).
	local spec = {
		MaxSpeed = 60,
		ReverseSpeed = 20,
		Acceleration = 25,
		BrakeDeceleration = 60,
		CoastDeceleration = 8,
		MotorTorque = 9000,
		BrakeTorque = 30000,
		CoastTorque = 1500,
		BrakeSwitchSpeed = 2,
		MaxSteerAngle = 30,
		HighSpeedSteer = 0.5,
		WheelRadius = 1.5,
	}
	local noise = { MinSpeed = 3, MinRadius = 20, MaxRadius = 60 }

	t.describe("VehicleMath: Gas und Bremse", function()
		t.it("Gas fährt vorwärts bis zur Höchstgeschwindigkeit", function()
			local command = VehicleMath.Drive(1, 10, spec)
			expect(command.Mode).toBe("Drive")
			expect(command.Target).toBeNear(60)
			expect(command.Torque).toBe(9000)
		end)

		t.it("halbes Gas (Stick) zielt auf die halbe Geschwindigkeit", function()
			expect(VehicleMath.Drive(0.5, 0, spec).Target).toBeNear(30)
		end)

		t.it("zurück während der Fahrt bremst, im Stand fährt es rückwärts", function()
			local braking = VehicleMath.Drive(-1, 20, spec)
			expect(braking.Mode).toBe("Brake")
			expect(braking.Target).toBe(0)
			expect(braking.Torque).toBe(30000)
			local reverse = VehicleMath.Drive(-1, 1, spec)
			expect(reverse.Mode).toBe("Reverse")
			expect(reverse.Target).toBeNear(-20)
		end)

		t.it("Gas beim Rückwärtsrollen bremst zuerst", function()
			expect(VehicleMath.Drive(1, -10, spec).Mode).toBe("Brake")
			expect(VehicleMath.Drive(1, -1, spec).Mode).toBe("Drive")
		end)

		t.it("ohne Gas rollt es mit Motorbremse aus", function()
			local command = VehicleMath.Drive(0.02, 30, spec)
			expect(command.Mode).toBe("Coast")
			expect(command.Target).toBe(0)
			expect(command.Torque).toBe(1500)
		end)

		t.it("die Parkbremse hält das Fahrzeug fest", function()
			local command = VehicleMath.ParkingBrake(spec)
			expect(command.Target).toBe(0)
			expect(command.Torque).toBe(30000)
		end)

		t.it("Werte außerhalb von -1 bis 1 werden begrenzt", function()
			expect(VehicleMath.Drive(5, 0, spec).Target).toBeNear(60)
		end)
	end)

	t.describe("VehicleMath: Räder und Lenkung", function()
		t.it("rechnet Geschwindigkeit in Raddrehung um (mit Richtungsvorzeichen)", function()
			expect(VehicleMath.WheelAngularVelocity(30, 1.5, -1)).toBeNear(-20)
			expect(VehicleMath.WheelAngularVelocity(30, 1.5, 1)).toBeNear(20)
			expect(VehicleMath.WheelAcceleration(30, 1.5)).toBeNear(20)
		end)

		t.it("lenkt im Stand voll und bei Höchstgeschwindigkeit weniger", function()
			expect(VehicleMath.SteerAngle(1, 0, spec, 1)).toBeNear(30)
			expect(VehicleMath.SteerAngle(1, 60, spec, 1)).toBeNear(15)
			expect(VehicleMath.SteerAngle(1, 30, spec, 1)).toBeNear(22.5)
		end)

		t.it("das Lenkvorzeichen dreht die Richtung um", function()
			expect(VehicleMath.SteerAngle(1, 0, spec, -1)).toBeNear(-30)
			expect(VehicleMath.SteerAngle(-1, 0, spec, -1)).toBeNear(30)
		end)

		t.it("misst die Vorwärtsgeschwindigkeit entlang der Blickrichtung", function()
			local look = Vector3.new(0, 0, -1)
			expect(VehicleMath.ForwardSpeed(Vector3.new(0, 0, -12), look)).toBeNear(12)
			expect(VehicleMath.ForwardSpeed(Vector3.new(0, 0, 12), look)).toBeNear(-12)
			expect(VehicleMath.ForwardSpeed(Vector3.new(12, 0, 0), look)).toBeNear(0)
		end)
	end)

	t.describe("VehicleMath: Sitze", function()
		t.it("der Fahrersitz kommt zuerst, dann die anderen der Reihe nach", function()
			expect(VehicleMath.PickSeat({}, 4)).toBe(1)
			expect(VehicleMath.PickSeat({ true }, 4)).toBe(2)
			expect(VehicleMath.PickSeat({ false, true }, 4)).toBe(1)
			expect(VehicleMath.PickSeat({ true, true, false, true }, 4)).toBe(3)
		end)

		t.it("ein volles Fahrzeug hat keinen Platz mehr", function()
			expect(VehicleMath.PickSeat({ true, true, true, true }, 4)).toBeNil()
		end)
	end)

	t.describe("VehicleMath: Prüfungen und Extras", function()
		t.it("Motorgeräusch: zu langsam ist still, schneller ist lauter", function()
			expect(VehicleMath.NoiseRadius(1, 60, noise)).toBe(0)
			expect(VehicleMath.NoiseRadius(30, 60, noise)).toBeNear(40)
			expect(VehicleMath.NoiseRadius(-60, 60, noise)).toBeNear(60)
			expect(VehicleMath.NoiseRadius(200, 60, noise)).toBeNear(60)
		end)

		t.it("erkennt ein umgekipptes Fahrzeug", function()
			expect(VehicleMath.IsFlipped(1, 0.35)).toBeFalse()
			expect(VehicleMath.IsFlipped(0.1, 0.35)).toBeTrue()
			expect(VehicleMath.IsFlipped(-1, 0.35)).toBeTrue()
		end)

		t.it("die Geschwindigkeitsgrenze lässt Spielraum über der Höchstgeschwindigkeit", function()
			expect(VehicleMath.SpeedLimit(spec, { Tolerance = 1.5, Slack = 10 })).toBeNear(100)
		end)

		t.it("Scheinwerfer nur mit Fahrer, nachts oder bei trübem Wetter", function()
			expect(VehicleMath.HeadlightsOn(false, true, 1, 0.1)).toBeFalse()
			expect(VehicleMath.HeadlightsOn(true, true, 0, 0.1)).toBeTrue()
			expect(VehicleMath.HeadlightsOn(true, false, 0.3, 0.1)).toBeTrue()
			expect(VehicleMath.HeadlightsOn(true, false, 0, 0.1)).toBeFalse()
		end)

		t.it("der Tacho zeigt ganze Zahlen", function()
			expect(VehicleMath.DisplaySpeed(42.6)).toBe(43)
			expect(VehicleMath.DisplaySpeed(-10.2)).toBe(10)
		end)
	end)

	t.describe("Fahrzeug-Konfiguration (Phase 8a)", function()
		t.it("jeder Fahrzeugtyp hat einen Fahrersitz und Ausstiegspunkte", function()
			for name, vehicleSpec in VehiclesConfig.Types do
				if #vehicleSpec.Seats < 1 then
					error(("Fahrzeug '%s' hat keinen Sitz"):format(name))
				end
				for index, seat in vehicleSpec.Seats do
					if typeof(seat.Position) ~= "Vector3" or typeof(seat.Exit) ~= "Vector3" then
						error(("Fahrzeug '%s', Sitz %d: Position oder Ausstieg fehlt"):format(name, index))
					end
				end
				expect(vehicleSpec.MaxSpeed > vehicleSpec.ReverseSpeed).toBeTrue()
				expect(vehicleSpec.HighSpeedSteer > 0 and vehicleSpec.HighSpeedSteer <= 1).toBeTrue()
			end
		end)

		t.it("ein Pickup bietet Platz für die ganze Gruppe (4)", function()
			expect(#VehiclesConfig.Types.Pickup.Seats >= 4).toBeTrue()
		end)
	end)
end
