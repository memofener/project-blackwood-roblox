--[[
	DownedRules
	Pure party rules for downed, death and party wipes (HealthService and unit tests).

	  - A lethal hit downs a player only while at least one OTHER player in the game is
	    alive and standing (someone who can revive). Alone, the hit kills.
	  - When nobody in the game is standing any more, every downed player dies: nobody is
	    left to help (party wipe).

	members: { { Id, InGame, Alive, Downed } }, one entry per player.
	config = Config/Combat Downed
]]

local DownedRules = {}

export type Member = {
	Id: any,
	InGame: boolean,
	Alive: boolean,
	Downed: boolean,
}

local function standing(member: Member): boolean
	return member.InGame and member.Alive and not member.Downed
end

-- "Down" or "Die" for a lethal hit on `victimId`.
function DownedRules.OnLethalDamage(config, members: { Member }, victimId: any): string
	if not config.Enabled then
		return "Die"
	end
	for _, member in members do
		if member.Id ~= victimId and standing(member) then
			return "Down"
		end
	end
	return "Die"
end

function DownedRules.CountStanding(members: { Member }): number
	local count = 0
	for _, member in members do
		if standing(member) then
			count += 1
		end
	end
	return count
end

-- The ids of downed players who must die now because nobody is standing.
function DownedRules.MustBleedOut(members: { Member }): { any }
	local result = {}
	if DownedRules.CountStanding(members) > 0 then
		return result
	end
	for _, member in members do
		if member.InGame and member.Alive and member.Downed then
			table.insert(result, member.Id)
		end
	end
	return result
end

-- True when players are in the game but none of them is standing.
function DownedRules.IsWiped(members: { Member }): boolean
	local anyInGame = false
	for _, member in members do
		if member.InGame then
			anyInGame = true
			if standing(member) then
				return false
			end
		end
	end
	return anyInGame
end

return DownedRules
