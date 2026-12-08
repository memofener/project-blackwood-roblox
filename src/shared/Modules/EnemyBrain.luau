--[[
	EnemyBrain
	Pure state machine for enemies: given the current state and what the enemy knows this
	tick (facts), returns the next state. EnemyService gathers the facts and carries out
	the state (walking, attacking); the unit tests check every transition.

	States:
	  Idle         stands at its post (looks around)
	  Patrol       walks its route
	  Investigate  goes to a suspicious spot (noise, half-seen movement) and looks around
	  Alert        has spotted someone: a short reaction ("!") before the chase
	  Chase        runs after the target
	  Attack       one attack (windup, hit, recovery), then back to Chase
	  Search       lost the target: searches around the last known position
	  Return       walks back to its post
	  Dead         knocked out until the enemies are reset

	behaviour = Data/Enemies[...].Behaviour
]]

local EnemyBrain = {}

EnemyBrain.States = {
	Idle = "Idle",
	Patrol = "Patrol",
	Investigate = "Investigate",
	Alert = "Alert",
	Chase = "Chase",
	Attack = "Attack",
	Search = "Search",
	Return = "Return",
	Dead = "Dead",
}

local S = EnemyBrain.States

-- States in which the enemy is not (yet) hunting anyone.
local CALM = {
	[S.Idle] = true,
	[S.Patrol] = true,
	[S.Investigate] = true,
	[S.Return] = true,
}

export type Facts = {
	Health: number,
	StateTime: number, -- seconds in the current state
	Awareness: number, -- 0..1 (Perception)
	HasTarget: boolean, -- a valid target is selected
	TargetVisible: boolean,
	TargetDistance: number,
	SinceTargetSeen: number, -- seconds since the target was last seen
	Damaged: boolean, -- hit by a player this tick (the attacker becomes the target)
	Suspicious: boolean, -- heard a noise or half-saw something; a point to investigate exists
	PointReachedFor: number, -- seconds since the investigate / search point was reached (0 = not yet)
	AtHome: boolean,
	HomeDistance: number,
	HasRoute: boolean,
	AttackRange: number,
	AttackReady: boolean, -- attack cooldown has passed
	AttackFinished: boolean, -- the running attack's recovery is over
}

function EnemyBrain.IsCalm(state: string): boolean
	return CALM[state] == true
end

-- True while the enemy is hunting (the client shows "!").
function EnemyBrain.IsHostile(state: string): boolean
	return state == S.Alert or state == S.Chase or state == S.Attack
end

function EnemyBrain.Next(state: string, facts: Facts, behaviour): string
	if state == S.Dead or facts.Health <= 0 then
		return S.Dead
	end

	if state == S.Attack then
		if not facts.AttackFinished then
			return S.Attack
		end
		return if facts.HasTarget then S.Chase else S.Search
	end

	local spotted = facts.HasTarget and (facts.Damaged or (facts.TargetVisible and facts.Awareness >= 1))

	if CALM[state] or state == S.Search then
		if spotted then
			-- searching guards are already on edge: no second reaction pause
			return if state == S.Search then S.Chase else S.Alert
		end
	end

	if CALM[state] and state ~= S.Investigate and facts.Suspicious then
		return S.Investigate
	end

	if state == S.Idle then
		if facts.HasRoute and facts.StateTime >= behaviour.PatrolPause then
			return S.Patrol
		end
		return S.Idle
	elseif state == S.Patrol then
		return S.Patrol
	elseif state == S.Investigate then
		if facts.PointReachedFor >= behaviour.InvestigateTime then
			return S.Return
		end
		-- the spot cannot be reached: give up after a while
		if facts.StateTime >= behaviour.InvestigateTime + 25 then
			return S.Return
		end
		return S.Investigate
	elseif state == S.Alert then
		if facts.StateTime >= behaviour.AlertReaction then
			return if facts.HasTarget then S.Chase else S.Search
		end
		return S.Alert
	elseif state == S.Chase then
		if not facts.HasTarget then
			return S.Search
		end
		if facts.HomeDistance > behaviour.LeashRadius then
			return S.Return
		end
		if facts.SinceTargetSeen > behaviour.LoseSightAfter then
			return S.Search
		end
		if facts.TargetVisible and facts.TargetDistance <= facts.AttackRange and facts.AttackReady then
			return S.Attack
		end
		return S.Chase
	elseif state == S.Search then
		if facts.StateTime >= behaviour.SearchTime or facts.HomeDistance > behaviour.LeashRadius then
			return S.Return
		end
		return S.Search
	elseif state == S.Return then
		if facts.AtHome then
			return if facts.HasRoute then S.Patrol else S.Idle
		end
		return S.Return
	end
	return S.Idle
end

return EnemyBrain
