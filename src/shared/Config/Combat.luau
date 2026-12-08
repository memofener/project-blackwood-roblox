--[[
	Combat tuning (Phase 5). Shared so the client can predict costs and cooldowns; the
	server (CombatService, HealthService) decides every outcome.

	Players fight unarmed until weapons arrive with the inventory (Phase 6). Distances are
	in studs, times in seconds. Every value here is a first guess: tune in playtests.

	Attack timeline:  request -> Windup -> hit check -> Recovery -> next action
	Cooldown counts from the start of an attack of the same kind.
]]

return {
	Attacks = {
		Light = {
			Damage = 12,
			Range = 6, -- from the attacker's root to the target's root, plus the target's radius
			ConeDegrees = 80, -- full opening angle around the aim direction
			Windup = 0.15,
			Recovery = 0.3,
			Cooldown = 0.5,
			StaminaCost = 6,
			MaxTargets = 1,
			Noise = 22, -- enemies within this radius hear the swing
			Stagger = 0, -- seconds the target is interrupted
			SpeedMultiplier = 0.7, -- movement speed during the attack
		},
		Heavy = {
			Damage = 26,
			Range = 6.5,
			ConeDegrees = 100,
			Windup = 0.5,
			Recovery = 0.45,
			Cooldown = 1.2,
			StaminaCost = 18,
			MaxTargets = 2,
			Noise = 34,
			Stagger = 0.7,
			SpeedMultiplier = 0.45,
		},
	},

	-- Server-side plausibility of attack requests.
	HitCheck = {
		RangeTolerance = 2, -- extra reach for latency
		-- The aim sent by the client may differ from the character's facing by at most this
		-- much; beyond it the character's facing is used instead.
		MaxAimDeviationDegrees = 80,
	},

	Block = {
		DamageMultiplier = 0.25, -- blocked hits deal a quarter of their damage
		ArcDegrees = 140, -- only hits from inside this frontal arc are blocked
		StaminaPerHit = 12, -- not enough stamina left: the block breaks (full damage, stagger)
		MinStamina = 5, -- needed to raise the block
		SpeedMultiplier = 0.5,
		BreakStagger = 0.8,
	},

	Dodge = {
		Distance = 10, -- the client applies the dash; the server only allows it
		Duration = 0.28,
		Invulnerable = 0.3, -- seconds without damage from the start of the dodge
		StaminaCost = 16,
		Cooldown = 0.75,
	},

	-- Downed and revive. Only with at least one teammate still standing; alone, a lethal
	-- hit kills directly.
	Downed = {
		Enabled = true,
		BleedOutSeconds = 40,
		CrawlSpeed = 2.5,
		ReviveHoldSeconds = 3.5,
		ReviveHealthFraction = 0.35,
		ReviveDistance = 7, -- prompt activation distance
	},

	-- Footstep noise radius per movement state. Crouching uses Walk multiplied by
	-- Config/Movement Crouch.NoiseMultiplier.
	Footsteps = {
		Walk = 16,
		Sprint = 34,
		Downed = 3,
	},
}
