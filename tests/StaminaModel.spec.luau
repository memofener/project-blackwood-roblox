local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local StaminaModel = require(Shared.Modules.StaminaModel)

return function(t)
	local expect = t.expect

	-- Fixed test config (independent of tuning changes in Config/Movement).
	local config = {
		Max = 100,
		SprintDrainPerSecond = 20,
		JumpCost = 10,
		RegenPerSecond = 10,
		RegenDelay = 1,
		ExhaustedRegenDelay = 2,
		MinToStartSprint = 10,
		ExhaustedRecoverThreshold = 30,
	}

	t.describe("StaminaModel", function()
		t.it("startet voll und sprintbereit", function()
			local state = StaminaModel.new(config)
			expect(state.Stamina).toBe(100)
			expect(StaminaModel.CanSprint(state, config)).toBe(true)
		end)

		t.it("sinkt beim Sprinten", function()
			local state = StaminaModel.new(config)
			StaminaModel.Step(state, config, 1, 0, true)
			expect(state.Stamina).toBeNear(80)
		end)

		t.it("wartet RegenDelay ab, bevor sie sich erholt", function()
			local state = StaminaModel.new(config)
			StaminaModel.Step(state, config, 1, 0, true) -- 80, regen at 1
			StaminaModel.Step(state, config, 0.5, 0.5, false)
			expect(state.Stamina).toBeNear(80)
			StaminaModel.Step(state, config, 1, 1.5, false)
			expect(state.Stamina).toBeNear(90)
		end)

		t.it("ist bei null erschöpft und erholt sich ab dem Schwellwert", function()
			local state = StaminaModel.new(config)
			StaminaModel.Step(state, config, 10, 0, true)
			expect(state.Stamina).toBe(0)
			expect(state.Exhausted).toBe(true)
			expect(StaminaModel.CanSprint(state, config)).toBe(false)
			-- longer pause after exhaustion
			StaminaModel.Step(state, config, 1, 1, false)
			expect(state.Stamina).toBe(0)
			StaminaModel.Step(state, config, 2, 2.5, false) -- +20
			expect(state.Exhausted).toBe(true)
			expect(StaminaModel.CanSprint(state, config)).toBe(false)
			StaminaModel.Step(state, config, 1, 3.5, false) -- +10 -> 30
			expect(state.Exhausted).toBe(false)
			expect(StaminaModel.CanSprint(state, config)).toBe(true)
		end)

		t.it("überschreitet nie das Maximum", function()
			local state = StaminaModel.new(config)
			StaminaModel.Step(state, config, 100, 100, false)
			expect(state.Stamina).toBe(100)
		end)

		t.it("Spend geht nicht unter null und meldet den verbrauchten Wert", function()
			local state = StaminaModel.new(config)
			state.Stamina = 4
			local spent = StaminaModel.Spend(state, config, 10, 0)
			expect(spent).toBe(4)
			expect(state.Stamina).toBe(0)
			expect(state.Exhausted).toBe(true)
		end)

		t.it("startet keinen Sprint unter MinToStartSprint", function()
			local state = StaminaModel.new(config)
			state.Stamina = 9
			expect(StaminaModel.CanSprint(state, config)).toBe(false)
		end)
	end)
end
