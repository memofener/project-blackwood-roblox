local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local CombatMath = require(Shared.Modules.CombatMath)

return function(t)
	local expect = t.expect

	-- Fixed test values (independent of tuning changes in Config/Combat).
	local attack = { Damage = 20, Range = 6, ConeDegrees = 90, MaxTargets = 1, Stagger = 0.3 }
	local block = { DamageMultiplier = 0.25, StaminaPerHit = 10, BreakStagger = 0.8 }
	local FORWARD = Vector3.new(0, 0, -1)

	t.describe("CombatMath: Winkel und Kegel", function()
		t.it("misst Winkel auf dem Boden, die Höhe zählt nicht", function()
			expect(CombatMath.AngleBetween(FORWARD, Vector3.new(1, 0, 0))).toBeNear(90)
			expect(CombatMath.AngleBetween(FORWARD, Vector3.new(0, 5, -1))).toBeNear(0)
			expect(CombatMath.AngleBetween(FORWARD, Vector3.new(0, 0, 1))).toBeNear(180)
		end)

		t.it("eine Richtung ohne Länge ergibt 0 statt eines Fehlers", function()
			expect(CombatMath.AngleBetween(Vector3.zero, FORWARD)).toBe(0)
		end)

		t.it("ein Ziel vorn in Reichweite liegt im Kegel", function()
			local inside, distance = CombatMath.InCone(Vector3.zero, FORWARD, Vector3.new(0, 0, -4), 6, 90)
			expect(inside).toBeTrue()
			expect(distance).toBeNear(4)
		end)

		t.it("zu weit weg oder seitlich außerhalb des Kegels trifft nicht", function()
			expect((CombatMath.InCone(Vector3.zero, FORWARD, Vector3.new(0, 0, -7), 6, 90))).toBeFalse()
			expect((CombatMath.InCone(Vector3.zero, FORWARD, Vector3.new(4, 0, -1), 6, 90))).toBeFalse()
			expect((CombatMath.InCone(Vector3.zero, FORWARD, Vector3.new(0, 0, 3), 6, 90))).toBeFalse()
		end)

		t.it("direkt übereinander zählt immer als getroffen", function()
			expect((CombatMath.InCone(Vector3.zero, FORWARD, Vector3.new(0.2, 0, 0.2), 6, 10))).toBeTrue()
		end)
	end)

	t.describe("CombatMath: Zielrichtung", function()
		t.it("übernimmt die Zielrichtung des Clients, wenn sie zur Blickrichtung passt", function()
			local aim = Vector3.new(1, 0, -1).Unit
			local result = CombatMath.ClampAim(aim, FORWARD, 80)
			expect(result.X).toBeNear(aim.X)
			expect(result.Z).toBeNear(aim.Z)
		end)

		t.it("ersetzt eine unglaubwürdige Zielrichtung durch die Blickrichtung", function()
			local result = CombatMath.ClampAim(Vector3.new(0, 0, 1), FORWARD, 80)
			expect(result.Z).toBeNear(-1)
		end)

		t.it("eine Zielrichtung ohne Länge ergibt die Blickrichtung", function()
			local result = CombatMath.ClampAim(Vector3.zero, Vector3.new(1, 0, 0), 80)
			expect(result.X).toBeNear(1)
		end)
	end)

	t.describe("CombatMath: Zielauswahl", function()
		local candidates = {
			{ Id = "weit", Position = Vector3.new(0, 0, -5) },
			{ Id = "nah", Position = Vector3.new(0, 0, -2) },
			{ Id = "hinten", Position = Vector3.new(0, 0, 2) },
			{ Id = "außer Reichweite", Position = Vector3.new(0, 0, -9) },
		}

		t.it("trifft nur das nächste Ziel, wenn MaxTargets 1 ist", function()
			local hits = CombatMath.SelectTargets(Vector3.zero, FORWARD, candidates, attack)
			expect(#hits).toBe(1)
			expect(hits[1].Id).toBe("nah")
		end)

		t.it("trifft mehrere Ziele, nächstes zuerst, niemals hinter sich", function()
			local wide = table.clone(attack)
			wide.MaxTargets = 5
			local hits = CombatMath.SelectTargets(Vector3.zero, FORWARD, candidates, wide)
			expect(#hits).toBe(2)
			expect(hits[1].Id).toBe("nah")
			expect(hits[2].Id).toBe("weit")
		end)

		t.it("Radius und Toleranz verlängern die Reichweite", function()
			local far = { { Id = "dick", Position = Vector3.new(0, 0, -8), Radius = 1 } }
			expect(#CombatMath.SelectTargets(Vector3.zero, FORWARD, far, attack)).toBe(0)
			expect(#CombatMath.SelectTargets(Vector3.zero, FORWARD, far, attack, 1)).toBe(1)
		end)
	end)

	t.describe("CombatMath: Treffer, Block und Ausweichen", function()
		local function defense(overrides)
			local value = { Invulnerable = false, Blocking = false, Frontal = true, Stamina = 50 }
			for key, item in overrides or {} do
				value[key] = item
			end
			return value
		end

		t.it("ein normaler Treffer macht vollen Schaden und taumeln", function()
			local result = CombatMath.ResolveHit(attack, defense(), block)
			expect(result.Outcome).toBe("Hit")
			expect(result.Damage).toBe(20)
			expect(result.Stagger).toBeNear(0.3)
		end)

		t.it("beim Ausweichen trifft nichts", function()
			local result = CombatMath.ResolveHit(attack, defense({ Invulnerable = true, Blocking = true }), block)
			expect(result.Outcome).toBe("Dodged")
			expect(result.Damage).toBe(0)
		end)

		t.it("ein Block von vorn verringert den Schaden und kostet Ausdauer", function()
			local result = CombatMath.ResolveHit(attack, defense({ Blocking = true }), block)
			expect(result.Outcome).toBe("Blocked")
			expect(result.Damage).toBeNear(5)
			expect(result.StaminaCost).toBe(10)
			expect(result.Stagger).toBe(0)
		end)

		t.it("ein Block hilft nicht gegen Schläge von hinten", function()
			local result = CombatMath.ResolveHit(attack, defense({ Blocking = true, Frontal = false }), block)
			expect(result.Outcome).toBe("Hit")
			expect(result.Damage).toBe(20)
		end)

		t.it("ohne genug Ausdauer bricht der Block", function()
			local result = CombatMath.ResolveHit(attack, defense({ Blocking = true, Stamina = 4 }), block)
			expect(result.Outcome).toBe("BlockBroken")
			expect(result.Damage).toBe(20)
			expect(result.StaminaCost).toBe(4)
			expect(result.Stagger).toBeNear(0.8)
		end)

		t.it("ein blockbrechender Angriff bricht auch mit voller Ausdauer", function()
			local breaker = table.clone(attack)
			breaker.BreaksBlock = true
			local result = CombatMath.ResolveHit(breaker, defense({ Blocking = true, Stamina = 100 }), block)
			expect(result.Outcome).toBe("BlockBroken")
		end)

		t.it("ein Treffer von vorn liegt im Blockbogen, einer von hinten nicht", function()
			expect(CombatMath.IsFrontal(Vector3.zero, FORWARD, Vector3.new(1, 0, -3), 140)).toBeTrue()
			expect(CombatMath.IsFrontal(Vector3.zero, FORWARD, Vector3.new(0, 0, 3), 140)).toBeFalse()
		end)
	end)

	t.describe("CombatMath: Abklingzeiten", function()
		t.it("eine neue Aktion darf sofort starten", function()
			local state = CombatMath.NewActorState()
			expect((CombatMath.CanStart(state, "Light", 0.5, 10))).toBeTrue()
		end)

		t.it("während einer Aktion ist man beschäftigt", function()
			local state = CombatMath.NewActorState()
			CombatMath.MarkStart(state, "Light", 10, 0.45)
			local ok, reason = CombatMath.CanStart(state, "Heavy", 1.2, 10.2)
			expect(ok).toBeFalse()
			expect(reason).toBe("Busy")
		end)

		t.it("dieselbe Aktion wartet ihre Abklingzeit ab", function()
			local state = CombatMath.NewActorState()
			CombatMath.MarkStart(state, "Light", 10, 0.2)
			local ok, reason = CombatMath.CanStart(state, "Light", 0.5, 10.3)
			expect(ok).toBeFalse()
			expect(reason).toBe("Cooldown")
			expect((CombatMath.CanStart(state, "Light", 0.5, 10.5))).toBeTrue()
		end)

		t.it("die Toleranz verzeiht leicht verfrühte Anfragen (Latenz)", function()
			local state = CombatMath.NewActorState()
			CombatMath.MarkStart(state, "Light", 10, 0.2)
			expect((CombatMath.CanStart(state, "Light", 0.5, 10.45, 0.1))).toBeTrue()
		end)

		t.it("wer taumelt, kann nichts starten", function()
			local state = CombatMath.NewActorState()
			state.StaggerUntil = 12
			local ok, reason = CombatMath.CanStart(state, "Dodge", 0.75, 11)
			expect(ok).toBeFalse()
			expect(reason).toBe("Staggered")
		end)
	end)
end
