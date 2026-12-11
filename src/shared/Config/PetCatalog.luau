--!strict
-- Pure Luau pet & world species catalog (zero Roblox Instance deps so Server, Client,
-- and Lune unit tests share identical species IDs, colors, economy values, and world bands).

export type MutationId = "Normal" | "Gold" | "Diamond" | "Rainbow" | "Aurora"

export type MutationSpec = {
	index: number,
	id: MutationId,
	label: string,
	multiplier: number,
	weight: number,
	tint: { number }, -- { r, g, b } 0..255
}

export type PetSpecies = {
	index: number,
	id: string,
	model: string, -- ReplicatedStorage/Assets/Creatures/<model> Sculta template name
	displayName: string,
	slotLabel: string,
	worldIndex: number, -- 1..5
	rarity: "Common" | "Uncommon" | "Rare",
	incomePerSec: number, -- base $/s in personal pen
	reelBonus: number, -- instant $ on reel-in
	scale: number,
	bodyColor: { number },
	accentColor: { number },
	wingColor: { number }?,
	slotColor: { number },
	shapeStyle: "bird" | "sheep" | "balloon" | "ray" | "whale" | "dragon" | "jelly" | "fox",
}

local MUTATIONS: { MutationSpec } = {
	{
		index = 1,
		id = "Normal",
		label = "",
		multiplier = 1,
		weight = 89.67,
		tint = { 255, 255, 255 },
	},
	{
		index = 2,
		id = "Gold",
		label = "GOLD",
		multiplier = 2,
		weight = 8.0,
		tint = { 255, 214, 58 },
	},
	{
		index = 3,
		id = "Diamond",
		label = "DIAMOND",
		multiplier = 3,
		weight = 2.0,
		tint = { 108, 236, 255 },
	},
	{
		index = 4,
		id = "Rainbow",
		label = "RAINBOW",
		multiplier = 8,
		weight = 0.3,
		tint = { 255, 118, 224 },
	},
	{
		index = 5,
		id = "Aurora",
		label = "AURORA",
		multiplier = 20,
		weight = 0.03,
		tint = { 156, 255, 210 },
	},
}

-- 10 distinct vibrant species spanning all 5 widely-spaced worlds (0m -> 8,000m)
local SPECIES: { PetSpecies } = {
	-- World 1: Sky Harbor (0m - 450m)
	{
		index = 1,
		id = "Pigeon",
		model = "Pigeon",
		displayName = "SKY PIGEON",
		slotLabel = "PIGEON",
		worldIndex = 1,
		rarity = "Common",
		incomePerSec = 4,
		reelBonus = 25,
		scale = 2.4,
		bodyColor = { 242, 246, 255 },
		accentColor = { 112, 188, 255 },
		wingColor = { 255, 220, 120 },
		slotColor = { 132, 204, 255 },
		shapeStyle = "bird",
	},
	{
		index = 2,
		id = "GoldenPigeon",
		model = "Pigeon",
		displayName = "GOLDEN PIGEON",
		slotLabel = "GOLD PIGEON",
		worldIndex = 1,
		rarity = "Rare",
		incomePerSec = 14,
		reelBonus = 75,
		scale = 2.75,
		bodyColor = { 255, 206, 52 },
		accentColor = { 255, 138, 42 },
		wingColor = { 255, 242, 160 },
		slotColor = { 255, 198, 44 },
		shapeStyle = "bird",
	},
	-- World 2: Breeze Meadow (450m - 1,350m)
	{
		index = 3,
		id = "PaperFinch",
		model = "Pigeon",
		displayName = "PAPER FINCH",
		slotLabel = "FINCH",
		worldIndex = 2,
		rarity = "Common",
		incomePerSec = 26,
		reelBonus = 140,
		scale = 2.5,
		bodyColor = { 98, 232, 146 },
		accentColor = { 255, 244, 152 },
		wingColor = { 188, 255, 208 },
		slotColor = { 66, 224, 132 },
		shapeStyle = "bird",
	},
	{
		index = 4,
		id = "KiteSpirit",
		model = "PuffSheep",
		displayName = "KITE SPIRIT",
		slotLabel = "SPIRIT",
		worldIndex = 2,
		rarity = "Rare",
		incomePerSec = 68,
		reelBonus = 360,
		scale = 1.75,
		bodyColor = { 255, 142, 92 },
		accentColor = { 255, 228, 96 },
		wingColor = { 255, 202, 134 },
		slotColor = { 255, 132, 74 },
		shapeStyle = "balloon",
	},
	-- World 3: Cloud Sanctuary (1,350m - 2,850m)
	{
		index = 5,
		id = "PuffSheep",
		model = "PuffSheep",
		displayName = "PUFF SHEEP",
		slotLabel = "SHEEP",
		worldIndex = 3,
		rarity = "Common",
		incomePerSec = 135,
		reelBonus = 700,
		scale = 1.85,
		bodyColor = { 252, 254, 255 },
		accentColor = { 96, 222, 255 },
		wingColor = nil,
		slotColor = { 82, 218, 255 },
		shapeStyle = "sheep",
	},
	{
		index = 6,
		id = "SkyWhalelet",
		model = "PuffSheep",
		displayName = "SKY WHALELET",
		slotLabel = "WHALELET",
		worldIndex = 3,
		rarity = "Rare",
		incomePerSec = 340,
		reelBonus = 1800,
		scale = 2.15,
		bodyColor = { 76, 178, 255 },
		accentColor = { 202, 244, 255 },
		wingColor = { 126, 224, 255 },
		slotColor = { 64, 168, 255 },
		shapeStyle = "whale",
	},
	-- World 4: Storm Citadel (2,850m - 5,000m)
	{
		index = 7,
		id = "ThunderRay",
		model = "StormDragon",
		displayName = "THUNDER RAY",
		slotLabel = "T-RAY",
		worldIndex = 4,
		rarity = "Uncommon",
		incomePerSec = 820,
		reelBonus = 4400,
		scale = 1.85,
		bodyColor = { 108, 118, 255 },
		accentColor = { 84, 246, 255 },
		wingColor = { 156, 238, 255 },
		slotColor = { 112, 134, 255 },
		shapeStyle = "ray",
	},
	{
		index = 8,
		id = "StormDragon",
		model = "StormDragon",
		displayName = "STORM DRAGON",
		slotLabel = "DRAGON",
		worldIndex = 4,
		rarity = "Rare",
		incomePerSec = 2200,
		reelBonus = 12000,
		scale = 2.05,
		bodyColor = { 164, 86, 255 },
		accentColor = { 255, 112, 224 },
		wingColor = { 110, 246, 186 },
		slotColor = { 174, 92, 255 },
		shapeStyle = "dragon",
	},
	-- World 5: Aurora Crown (5,000m - 8,000m+)
	{
		index = 9,
		id = "GlowJelly",
		model = "PuffSheep",
		displayName = "GLOW JELLY",
		slotLabel = "JELLY",
		worldIndex = 5,
		rarity = "Uncommon",
		incomePerSec = 5800,
		reelBonus = 32000,
		scale = 2.0,
		bodyColor = { 255, 108, 214 },
		accentColor = { 122, 252, 255 },
		wingColor = { 255, 186, 244 },
		slotColor = { 255, 106, 206 },
		shapeStyle = "jelly",
	},
	{
		index = 10,
		id = "PrismFox",
		model = "StormDragon",
		displayName = "PRISM FOX",
		slotLabel = "PRISM FOX",
		worldIndex = 5,
		rarity = "Rare",
		incomePerSec = 16500,
		reelBonus = 90000,
		scale = 2.15,
		bodyColor = { 255, 224, 96 },
		accentColor = { 255, 98, 224 },
		wingColor = { 124, 252, 255 },
		slotColor = { 255, 214, 72 },
		shapeStyle = "fox",
	},
}

local byId: { [string]: PetSpecies } = {}
for _, sp in SPECIES do
	byId[sp.id] = sp
end

local PetCatalog = {}
PetCatalog.SPECIES = table.freeze(SPECIES)
PetCatalog.MUTATIONS = table.freeze(MUTATIONS)

function PetCatalog.getByIndex(index: number): PetSpecies
	return SPECIES[index] or SPECIES[1]
end

function PetCatalog.getById(id: string): PetSpecies
	return byId[id] or SPECIES[1]
end

function PetCatalog.getMutationByIndex(index: number): MutationSpec
	return MUTATIONS[index] or MUTATIONS[1]
end

function PetCatalog.computeIncome(
	speciesIndex: number,
	mutationIndex: number,
	sizeMult: number
): number
	local sp = PetCatalog.getByIndex(speciesIndex)
	local mut = PetCatalog.getMutationByIndex(mutationIndex)
	local clampedSize = math.clamp(sizeMult, 0.5, 3.0)
	return math.max(1, math.floor(sp.incomePerSec * mut.multiplier * clampedSize + 0.5))
end

function PetCatalog.computeReelBonus(
	speciesIndex: number,
	mutationIndex: number,
	sizeMult: number
): number
	local sp = PetCatalog.getByIndex(speciesIndex)
	local mut = PetCatalog.getMutationByIndex(mutationIndex)
	local clampedSize = math.clamp(sizeMult, 0.5, 3.0)
	return math.max(5, math.floor(sp.reelBonus * mut.multiplier * clampedSize + 0.5))
end

function PetCatalog.rollMutationIndex(rand01: number): number
	local roll = math.clamp(rand01, 0, 0.999999) * 100
	local acc = 0
	for _, m in MUTATIONS do
		acc += m.weight
		if roll <= acc then
			return m.index
		end
	end
	return 1
end

function PetCatalog.rollSizeMultiplier(rand01: number): number
	-- Pleasant skew: mostly 0.85x..1.5x with rare huge 2.0x..3.0x giants
	local u = math.clamp(rand01, 0, 1)
	if u < 0.72 then
		return 0.8 + (u / 0.72) * 0.65
	elseif u < 0.94 then
		return 1.45 + ((u - 0.72) / 0.22) * 0.75
	else
		return 2.2 + ((u - 0.94) / 0.06) * 0.8
	end
end

function PetCatalog.speciesIndicesForWorld(worldIndex: number): { number }
	local out: { number } = {}
	for _, sp in SPECIES do
		if sp.worldIndex == worldIndex then
			table.insert(out, sp.index)
		end
	end
	if #out == 0 then
		table.insert(out, 1)
	end
	return out
end

return table.freeze(PetCatalog)
