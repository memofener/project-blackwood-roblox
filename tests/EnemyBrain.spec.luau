local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local EnemyBrain = require(Shared.Modules.EnemyBrain)

return function(t)
	local expect = t.expect
	local S = EnemyBrain.States

	-- Fixed test values (independent of tuning changes in Data/Enemies).
	local behaviour = {
		AlertReaction = 0.8,
		InvestigateTime = 7,
		SearchTime = 14,
		LoseSightAfter = 4,
		LeashRadius = 150,
		PatrolPause = 3,
	}

	-- Facts of a calm guard at its post with nobody around.
	local function facts(overrides)
		local value = {
			Health = 80,
			StateTime = 0,
			Awareness = 0,
			HasTarget = false,
			TargetVisible = false,
			TargetDistance = math.huge,
			SinceTargetSeen = math.huge,
			Damaged = false,
			Suspicious = false,
			PointReachedFor = 0,
			AtHome = true,
			HomeDistance = 0,
			HasRoute = true,
			AttackRange = 5,
			AttackReady = true,
			AttackFinished = false,
		}
		for key, item in overrides or {} do
			value[key] = item
		end
		return value
	end

	local function step(state, overrides)
		return EnemyBrain.Next(state, facts(overrides), behaviour)
	end

	-- A target that is seen clearly and fully noticed.
	local spotted = { HasTarget = true, TargetVisible = true, Awareness = 1, TargetDistance = 20, SinceTargetSeen = 0 }

	t.describe("EnemyBrain: ruhige Zustände", function()
		t.it("steht nach der Pause nicht mehr herum, sondern läuft seine Route", function()
			expect(step(S.Idle, { StateTime = 1 })).toBe(S.Idle)
			expect(step(S.Idle, { StateTime = 3 })).toBe(S.Patrol)
		end)

		t.it("ohne Route bleibt die Wache auf ihrem Posten", function()
			expect(step(S.Idle, { StateTime = 60, HasRoute = false })).toBe(S.Idle)
		end)

		t.it("ein Geräusch lässt eine ruhige Wache nachsehen", function()
			expect(step(S.Patrol, { Suspicious = true })).toBe(S.Investigate)
			expect(step(S.Idle, { Suspicious = true })).toBe(S.Investigate)
			expect(step(S.Return, { Suspicious = true })).toBe(S.Investigate)
		end)

		t.it("nach dem Nachsehen geht die Wache zurück", function()
			expect(step(S.Investigate, { PointReachedFor = 3, StateTime = 10 })).toBe(S.Investigate)
			expect(step(S.Investigate, { PointReachedFor = 7, StateTime = 12 })).toBe(S.Return)
		end)

		t.it("ein unerreichbarer Ort wird nach einer Weile aufgegeben", function()
			expect(step(S.Investigate, { StateTime = 32 })).toBe(S.Return)
		end)

		t.it("zurück am Posten: mit Route patrouillieren, sonst stehen", function()
			expect(step(S.Return, { AtHome = false, HomeDistance = 30 })).toBe(S.Return)
			expect(step(S.Return, { AtHome = true })).toBe(S.Patrol)
			expect(step(S.Return, { AtHome = true, HasRoute = false })).toBe(S.Idle)
		end)
	end)

	t.describe("EnemyBrain: entdecken", function()
		t.it("halb gesehen ist noch nicht entdeckt", function()
			expect(step(S.Patrol, { HasTarget = true, TargetVisible = true, Awareness = 0.6 })).toBe(S.Patrol)
		end)

		t.it("voll bemerkt führt erst zur Schrecksekunde (Alarm)", function()
			expect(step(S.Patrol, spotted)).toBe(S.Alert)
			expect(step(S.Investigate, spotted)).toBe(S.Alert)
		end)

		t.it("wer angegriffen wird, bemerkt den Angreifer sofort, auch ungesehen", function()
			expect(step(S.Idle, { HasTarget = true, Damaged = true })).toBe(S.Alert)
		end)

		t.it("nach der Schrecksekunde beginnt die Verfolgung", function()
			expect(step(S.Alert, { HasTarget = true, StateTime = 0.4 })).toBe(S.Alert)
			expect(step(S.Alert, { HasTarget = true, StateTime = 0.8 })).toBe(S.Chase)
		end)

		t.it("ist das Ziel während des Alarms verschwunden, wird gesucht", function()
			expect(step(S.Alert, { StateTime = 1 })).toBe(S.Search)
		end)

		t.it("eine suchende Wache verfolgt ohne zweite Schrecksekunde", function()
			expect(step(S.Search, spotted)).toBe(S.Chase)
		end)
	end)

	t.describe("EnemyBrain: Verfolgung und Angriff", function()
		t.it("greift an, wenn das Ziel sichtbar, nah und der Angriff bereit ist", function()
			local close = table.clone(spotted)
			close.TargetDistance = 4
			expect(step(S.Chase, close)).toBe(S.Attack)
			close.AttackReady = false
			expect(step(S.Chase, close)).toBe(S.Chase)
		end)

		t.it("ein Angriff läuft bis zum Ende und geht dann in die Verfolgung über", function()
			expect(step(S.Attack, { HasTarget = true, AttackFinished = false })).toBe(S.Attack)
			expect(step(S.Attack, { HasTarget = true, AttackFinished = true })).toBe(S.Chase)
			expect(step(S.Attack, { HasTarget = false, AttackFinished = true })).toBe(S.Search)
		end)

		t.it("ohne Ziel oder zu lange ungesehen wird gesucht", function()
			expect(step(S.Chase, {})).toBe(S.Search)
			expect(step(S.Chase, { HasTarget = true, SinceTargetSeen = 5, TargetDistance = 30 })).toBe(S.Search)
		end)

		t.it("zu weit vom Posten entfernt kehrt die Wache um (Leine)", function()
			local far = table.clone(spotted)
			far.HomeDistance = 160
			expect(step(S.Chase, far)).toBe(S.Return)
		end)

		t.it("die Suche endet nach SearchTime mit der Rückkehr", function()
			expect(step(S.Search, { StateTime = 10, AtHome = false, HomeDistance = 40 })).toBe(S.Search)
			expect(step(S.Search, { StateTime = 14, AtHome = false, HomeDistance = 40 })).toBe(S.Return)
		end)
	end)

	t.describe("EnemyBrain: k.o.", function()
		t.it("ohne Gesundheit ist die Wache k.o., aus jedem Zustand", function()
			for _, state in { S.Idle, S.Patrol, S.Chase, S.Attack, S.Search } do
				expect(step(state, { Health = 0 })).toBe(S.Dead)
			end
		end)

		t.it("k.o. bleibt k.o.", function()
			expect(step(S.Dead, spotted)).toBe(S.Dead)
		end)

		t.it("feindselig sind nur Alarm, Verfolgung und Angriff", function()
			expect(EnemyBrain.IsHostile(S.Chase)).toBeTrue()
			expect(EnemyBrain.IsHostile(S.Search)).toBeFalse()
			expect(EnemyBrain.IsCalm(S.Return)).toBeTrue()
			expect(EnemyBrain.IsCalm(S.Search)).toBeFalse()
		end)
	end)
end
