--!strict
-- Shared type definitions. Types that cross the client/server boundary
-- (remote payloads, profile schema) live here so both sides agree.

export type Mutation = "Normal" | "Gold" | "Diamond" | "Rainbow" | "Aurora"

export type CaughtCreature = {
	id: string, -- unique instance id
	species: string, -- key into Config.CREATURES
	size: number, -- size multiplier rolled on reel-in
	mutation: Mutation,
}

export type PlayerProfile = {
	version: number,
	cash: number,
	stringLevel: number, -- "+1 String": max altitude upgrade
	reelLevel: number,
	luckLevel: number,
	pen: { CaughtCreature },
	penSlots: number,
	equippedKite: string,
	ownedKites: { [string]: boolean },
	loginStreak: number,
	lastLoginDay: number, -- days since epoch (UTC)
}

return {}
