--[[
	ThreatSelector
	Pure target choice for enemies with several players around (multi-target selection).

	Score = Visible bonus + damage dealt to this enemy * Damage weight - distance * Distance weight.
	The current target keeps a Hysteresis bonus, so the enemy does not flip between two
	players at similar distances every tick.

	weights = Data/Enemies[...].Threat
	candidates: { { Id, Distance, Visible, Damage } } (only players that may be attacked:
	in the game, alive, not downed)
]]

local ThreatSelector = {}

export type Candidate = {
	Id: any,
	Distance: number,
	Visible: boolean,
	Damage: number,
}

function ThreatSelector.Score(weights, candidate: Candidate): number
	local score = -candidate.Distance * weights.Distance + candidate.Damage * weights.Damage
	if candidate.Visible then
		score += weights.Visible
	end
	return score
end

-- The id of the best candidate, or nil if there is none.
function ThreatSelector.Select(weights, candidates: { Candidate }, currentId: any?): any?
	local bestId, bestScore = nil, -math.huge
	for _, candidate in candidates do
		local score = ThreatSelector.Score(weights, candidate)
		if currentId ~= nil and candidate.Id == currentId then
			score += weights.Hysteresis
		end
		if score > bestScore then
			bestId, bestScore = candidate.Id, score
		end
	end
	return bestId
end

return ThreatSelector
