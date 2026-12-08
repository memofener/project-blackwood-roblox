--[[
	Enemies
	Enemy types (Phase 5). EnemyService spawns them from WorldLayout placements, the pure
	modules (Perception, ThreatSelector, EnemyBrain) read their numbers.

	Body: colours and scales for the R15 rig (same format as Data/NPCs).
	Props: primitive accessories from RigBuilder (placeholders, see docs/ASSETS.md).

	Vision ranges are in studs. At night the range shrinks (NightMultiplier) unless the
	target stands in a lit area or carries a lit flashlight (FlashlightMultiplier, never
	beyond Range). Crouching shrinks it again (CrouchMultiplier).
	Awareness rises towards 1 while a target is seen (fast up close, slow far away);
	at SuspiciousAt the enemy investigates ("?"), at 1 it is alerted ("!").
]]

return {
	NorthfieldGuard = {
		NameKey = "enemy.northfield_guard",
		MaxHealth = 80,
		WalkSpeed = 7, -- patrol and investigate
		RunSpeed = 16.5, -- chase: faster than walking (12), slower than sprinting (21)
		Body = {
			Head = Color3.fromRGB(198, 160, 128),
			Torso = Color3.fromRGB(38, 46, 62),
			Arms = Color3.fromRGB(38, 46, 62),
			Legs = Color3.fromRGB(44, 44, 48),
			HeightScale = 1.04,
			WidthScale = 1.05,
		},
		Props = { "GuardCap", "Baton", "ShoulderLight" },
		FlashlightAtNight = true,

		Vision = {
			Range = 70,
			NightMultiplier = 0.45,
			FlashlightMultiplier = 1.9,
			CrouchMultiplier = 0.6,
			ConeDegrees = 110,
			CloseRange = 5, -- noticed from any direction this close
			GainPerSecond = 1.8, -- awareness per second at point blank, falling to 0 at the range
			MinGainPerSecond = 0.25, -- at the edge of the range
			DecayPerSecond = 0.2,
			EyeHeight = 1.5, -- above the root part
		},

		Hearing = {
			Multiplier = 1, -- scales every noise radius
			-- a heard noise raises awareness to at least this (investigate)
			AwarenessOnNoise = 0.45,
		},

		Attack = {
			Damage = 14,
			Range = 5,
			ConeDegrees = 90,
			Windup = 0.55,
			Recovery = 0.6,
			Cooldown = 1.5,
			Stagger = 0.35,
			HitSound = "BatonHit",
		},

		Behaviour = {
			SuspiciousAt = 0.35,
			AlertReaction = 0.8, -- seconds of "!" before the chase starts
			InvestigateTime = 7, -- seconds at the investigated spot
			SearchTime = 14,
			LoseSightAfter = 4, -- seconds without seeing the target before searching
			LeashRadius = 150, -- returns home beyond this distance
			CallRadius = 50, -- alerted guards call others within this radius
			PatrolPause = 3,
			IdleTurnInterval = 5, -- stationary guards look around
			StaggerOnHit = 0.25, -- every hit interrupts the guard briefly
			KnockoutRemoveAfter = 120, -- a knocked-out guard is removed after this time
		},

		-- ThreatSelector weights
		Threat = {
			Distance = 1, -- per stud (subtracted)
			Visible = 40,
			Damage = 0.6, -- per point of damage dealt to this enemy
			Hysteresis = 15, -- the current target keeps this bonus
		},
	},
}
