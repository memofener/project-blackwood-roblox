--[[
	StaminaModel
	Pure stamina simulation shared by the server (authoritative) and unit tests.
	No Roblox services are touched, so it is fully deterministic given `now`.

	state = { Stamina: number, Exhausted: boolean, RegenAt: number }
	config = Config.Movement.Stamina
]]

export type State = {
	Stamina: number,
	Exhausted: boolean,
	RegenAt: number,
}

local StaminaModel = {}

function StaminaModel.new(config): State
	return {
		Stamina = config.Max,
		Exhausted = false,
		RegenAt = 0,
	}
end

function StaminaModel.CanSprint(state: State, config): boolean
	return (not state.Exhausted) and state.Stamina >= config.MinToStartSprint
end

-- Advances the simulation by dt seconds.
-- draining: the player is sprinting AND actually moving this step.
function StaminaModel.Step(state: State, config, dt: number, now: number, draining: boolean): State
	if draining then
		state.Stamina = math.max(0, state.Stamina - config.SprintDrainPerSecond * dt)
		state.RegenAt = now + config.RegenDelay
		if state.Stamina <= 0 then
			state.Exhausted = true
			state.RegenAt = now + config.ExhaustedRegenDelay
		end
	elseif now >= state.RegenAt then
		state.Stamina = math.min(config.Max, state.Stamina + config.RegenPerSecond * dt)
	end

	if state.Exhausted and state.Stamina >= config.ExhaustedRecoverThreshold then
		state.Exhausted = false
	end
	return state
end

-- Spends a one-off cost (e.g. a jump). The action already happened on the client, so the
-- cost is clamped at zero rather than refused. Returns the amount actually spent.
function StaminaModel.Spend(state: State, config, amount: number, now: number): number
	local spent = math.min(amount, state.Stamina)
	state.Stamina -= spent
	state.RegenAt = math.max(state.RegenAt, now + config.RegenDelay)
	if state.Stamina <= 0 then
		state.Exhausted = true
		state.RegenAt = now + config.ExhaustedRegenDelay
	end
	return spent
end

return StaminaModel
