--[[
	CombatMath
	Pure melee geometry and hit resolution, shared by CombatService, EnemyService and the
	unit tests. No Roblox services are used; every angle is measured on the ground plane
	(Y is ignored), so slopes and jumps do not change who is "in front".

	  CombatMath.SelectTargets(origin, aim, candidates, attack, tolerance)
	  CombatMath.ResolveHit(attack, defense, blockConfig)
]]

local CombatMath = {}

local EPSILON = 1e-4

-- The vector on the ground plane.
function CombatMath.Flat(vector: Vector3): Vector3
	return Vector3.new(vector.X, 0, vector.Z)
end

-- Angle in degrees (0..180) between two directions on the ground plane. A zero-length
-- direction counts as "no angle" (0).
function CombatMath.AngleBetween(a: Vector3, b: Vector3): number
	local flatA, flatB = CombatMath.Flat(a), CombatMath.Flat(b)
	if flatA.Magnitude < EPSILON or flatB.Magnitude < EPSILON then
		return 0
	end
	local dot = math.clamp(flatA.Unit:Dot(flatB.Unit), -1, 1)
	return math.deg(math.acos(dot))
end

-- Is `target` within `range` of `origin` and inside the cone (full opening angle
-- `coneDegrees`) around `forward`? Also returns the ground distance.
-- Overlapping positions (closer than half a stud) always count as inside.
function CombatMath.InCone(origin: Vector3, forward: Vector3, target: Vector3, range: number,
	coneDegrees: number): (boolean, number)
	local offset = CombatMath.Flat(target - origin)
	local distance = offset.Magnitude
	if distance > range then
		return false, distance
	end
	if distance < 0.5 then
		return true, distance
	end
	return CombatMath.AngleBetween(forward, offset) <= coneDegrees / 2, distance
end

-- The direction an attack really uses: the client's aim, unless it deviates from the
-- character's facing by more than `maxDeviationDegrees` (then the facing).
function CombatMath.ClampAim(aim: Vector3, facing: Vector3, maxDeviationDegrees: number): Vector3
	local flatFacing = CombatMath.Flat(facing)
	if flatFacing.Magnitude < EPSILON then
		flatFacing = Vector3.new(0, 0, -1)
	end
	local flatAim = CombatMath.Flat(aim)
	if flatAim.Magnitude < EPSILON or CombatMath.AngleBetween(flatAim, flatFacing) > maxDeviationDegrees then
		return flatFacing.Unit
	end
	return flatAim.Unit
end

export type Candidate = {
	Id: any,
	Position: Vector3,
	Radius: number?,
}

-- Candidates inside the attack cone, nearest first, at most attack.MaxTargets (default 1).
-- The reach is attack.Range + the candidate's radius + tolerance.
function CombatMath.SelectTargets(origin: Vector3, aim: Vector3, candidates: { Candidate }, attack,
	tolerance: number?): { Candidate }
	local hits = {}
	for _, candidate in candidates do
		local reach = attack.Range + (candidate.Radius or 0) + (tolerance or 0)
		local inside, distance = CombatMath.InCone(origin, aim, candidate.Position, reach, attack.ConeDegrees)
		if inside then
			table.insert(hits, { Candidate = candidate, Distance = distance })
		end
	end
	table.sort(hits, function(a, b)
		return a.Distance < b.Distance
	end)
	local result = {}
	for index = 1, math.min(#hits, attack.MaxTargets or 1) do
		table.insert(result, hits[index].Candidate)
	end
	return result
end

-- Does a hit from `attackerPosition` come from inside the defender's frontal arc?
function CombatMath.IsFrontal(defenderPosition: Vector3, defenderFacing: Vector3, attackerPosition: Vector3,
	arcDegrees: number): boolean
	local toAttacker = CombatMath.Flat(attackerPosition - defenderPosition)
	if toAttacker.Magnitude < 0.05 then
		return true
	end
	return CombatMath.AngleBetween(defenderFacing, toAttacker) <= arcDegrees / 2
end

export type Defense = {
	Invulnerable: boolean, -- inside a dodge's invulnerability window
	Blocking: boolean,
	Frontal: boolean, -- the hit comes from inside the block arc
	Stamina: number,
}

export type HitResult = {
	Outcome: string, -- "Hit" | "Blocked" | "BlockBroken" | "Dodged"
	Damage: number,
	StaminaCost: number,
	Stagger: number,
}

-- What a hit does to a defender. `block` is Config/Combat Block.
function CombatMath.ResolveHit(attack, defense: Defense, block): HitResult
	if defense.Invulnerable then
		return { Outcome = "Dodged", Damage = 0, StaminaCost = 0, Stagger = 0 }
	end
	if defense.Blocking and defense.Frontal then
		if attack.BreaksBlock or defense.Stamina < block.StaminaPerHit then
			return {
				Outcome = "BlockBroken",
				Damage = attack.Damage,
				StaminaCost = math.min(defense.Stamina, block.StaminaPerHit),
				Stagger = math.max(attack.Stagger or 0, block.BreakStagger),
			}
		end
		return {
			Outcome = "Blocked",
			Damage = attack.Damage * block.DamageMultiplier,
			StaminaCost = block.StaminaPerHit,
			Stagger = 0,
		}
	end
	return { Outcome = "Hit", Damage = attack.Damage, StaminaCost = 0, Stagger = attack.Stagger or 0 }
end

export type ActorState = {
	BusyUntil: number, -- windup + recovery of the current action
	StaggerUntil: number,
	LastStart: { [string]: number }, -- action kind -> start time
}

function CombatMath.NewActorState(): ActorState
	return { BusyUntil = 0, StaggerUntil = 0, LastStart = {} }
end

-- May an actor start an action of `kind` now? `cooldown` counts from the last start of
-- the same kind; `tolerance` forgives requests that arrive slightly early (latency).
-- Returns ok, reason ("Staggered" | "Busy" | "Cooldown").
function CombatMath.CanStart(state: ActorState, kind: string, cooldown: number, now: number,
	tolerance: number?): (boolean, string?)
	local slack = tolerance or 0
	if now < state.StaggerUntil then
		return false, "Staggered"
	end
	if now < state.BusyUntil - slack then
		return false, "Busy"
	end
	local last = state.LastStart[kind]
	if last and now - last < cooldown - slack then
		return false, "Cooldown"
	end
	return true, nil
end

-- Records the start of an action that keeps the actor busy for `busyFor` seconds.
function CombatMath.MarkStart(state: ActorState, kind: string, now: number, busyFor: number)
	state.LastStart[kind] = now
	state.BusyUntil = now + busyFor
end

return CombatMath
