--!strict
-- Shared type definitions. Types that cross the client/server boundary
-- (remote payloads, profile schema) live here so both sides agree.
-- Pre-launch schema is version = 1; do not add v0 -> v1 migrations before launch.

export type Mutation = "Normal" | "Gold" | "Diamond" | "Rainbow" | "Aurora" | "Sunlit" | "Shocked"

export type CaughtCreature = {
	id: string, -- unique instance id
	species: string, -- key into Config.CREATURES
	size: number, -- size multiplier rolled on reel-in (0.5x - 3.0x)
	mutation: Mutation,
}

export type PlayerSettings = {
	reduceMotion: boolean,
	sfxVolume: number, -- 0..1
	musicVolume: number, -- 0..1
	hapticsEnabled: boolean,
}

export type PlayerProfile = {
	version: number, -- schema version (pre-launch = 1)
	cash: number,
	stringLevel: number, -- "+1 String": max altitude upgrade
	carryLevel: number, -- carry cap upgrade (4 -> 12)
	reelLevel: number, -- reel speed upgrade (+15%/lv)
	pen: { CaughtCreature },
	penSlots: number, -- rooftop pen capacity (6 -> 20)
	equippedKite: string,
	ownedKites: { [string]: boolean }, -- includes Prestige Kites
	discovered: { [string]: boolean }, -- Bestiary entries keyed "<species>:<mutation>"
	loginStreak: number,
	lastLoginDay: number, -- days since epoch (UTC)
	vaultLastTime: number, -- unix seconds of last save/logout (Rooftop Vault offline timer)
	firstJoinTime: number, -- unix seconds of first join (enforces true 24h Starter Pack window)
	ascendLevel: number, -- First Saturday Ascend prestige count
	redeemedCodes: { [string]: boolean },
	settings: PlayerSettings,
	firstCutTutorialDone: boolean,
	hasStarterPack: boolean,
	hasLuckBoost: boolean, -- First Saturday in-game-only gated 2x Luck Dev Product
	referredBy: number?, -- inviting Player.UserId from GetJoinData().ReferredByPlayerId
	purchaseIdCache: { string }, -- rolling FIFO (max 100) for idempotent ProcessReceipt
}

return {}
