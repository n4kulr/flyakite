--!strict
-- Server-authoritative session economy: cash, upgrade levels, carried haul, the 8 personal
-- Pet Pens (passive $/s), world unlocks, leaderstats, and PlayerStateSync / PenSnapshots.
-- Session-only for now (no ProfileStore persistence yet).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local FlightConfig = require(Shared.Config.FlightConfig)
local PetCatalog = require(Shared.Config.PetCatalog)
local WorldLayout = require(Shared.WorldLayout)
local NetServer = require(script.Parent.Parent.Generated.NetServer)

export type PetEntry = {
	speciesIndex: number,
	mutationIndex: number,
	sizeQ: number, -- size multiplier * 100
	incomePerSec: number,
}

type Leaderstats = {
	cash: NumberValue,
	bestAlt: IntValue,
	level: IntValue,
}

export type PlayerData = {
	cash: number,
	stringLevel: number,
	windPower: number, -- trained on the Lobby Wind Treadmills (+12m cap & +2.5% speed per point)
	carryLevel: number,
	reelLevel: number,
	penSlots: number,
	penIndex: number, -- 0 = no pen available (server over capacity)
	unlockedWorldsMask: number,
	currentWorld: number,
	bestAltitude: number,
	isFlying: boolean,
	carriedPets: { PetEntry },
	penPets: { PetEntry },
	pendingPenCash: number,
	lastSnagTime: number,
	lastRareSnagTime: number,
	lastUpgradeTime: number,
	lastPenActionTime: number,
	dirty: boolean,
	leaderstats: Leaderstats?,
}

export type PenView = {
	penIndex: number,
	ownerUserId: number,
	ownerName: string,
	penSlots: number,
	cashPerSec: number,
	storedCash: number,
	pets: { PetEntry },
}

type NetPet = {
	speciesIndex: number,
	mutationIndex: number,
	sizeQ: number,
	incomePerSec: number,
}

local U32_MAX = 4294967295
local START_PEN_SLOTS = 4
local MAX_PEN_SLOTS = WorldLayout.MAX_SLOTS_PER_PEN
local MAX_STRING_LEVEL = 60
local MAX_CARRY_LEVEL = 9 -- carryCap = 3 + carryLevel -> 12
local MAX_REEL_LEVEL = 20
local MAX_WIND_POWER = 65535 -- u16 wire limit in PlayerStateSync
local MAX_WIND_GRANT = 10 -- per-call sanity clamp for grantWindTraining
local WIND_CELEBRATE_EVERY = 5
local AUTO_SELL_MULT = 10
local ALT_UNLOCK_TOLERANCE = 6 -- maxing a string's soft cap still counts as reaching the next world
local SNAG_COOLDOWN = 0.35
local RARE_SNAG_COOLDOWN = 6
local SNAG_BAND_MARGIN = 80
local SNAG_CLIENT_ALT_TOLERANCE = 150
local UPGRADE_COOLDOWN = 0.2
local PEN_ACTION_COOLDOWN = 0.3
local PASSIVE_TICK = 1.0

local UPGRADE_STRING = 1
local UPGRADE_CARRY = 2
local UPGRADE_REEL = 3
local UPGRADE_PEN = 4

local NOTIFY_CATCH = 1
local NOTIFY_BANKED = 2
local NOTIFY_NEW_WORLD = 3
local NOTIFY_UPGRADE = 4
local NOTIFY_PEN_COLLECT = 5
local NOTIFY_INFO = 6
local NOTIFY_TRAINING_TICK = 7

local playerData: { [Player]: PlayerData } = {}
local penOwners: { [number]: Player? } = {}
-- Players that already left; prevents a late lookup from recreating their session.
local departed: { [Player]: boolean } = setmetatable({}, { __mode = "k" }) :: any
local rng = Random.new()

type AltitudeProvider = (player: Player) -> number?
type PenViewHook = (views: { PenView }) -> ()

local altitudeProvider: AltitudeProvider? = nil
local penViewHook: PenViewHook? = nil

local PenSystem = {}

-- ---------------------------------------------------------------------------
-- Helpers
-- ---------------------------------------------------------------------------

local function clampInt(n: number, lo: number, hi: number): number
	if n ~= n then
		return lo
	end
	return math.clamp(math.floor(n), lo, hi)
end

function PenSystem.formatCash(amount: number): string
	local n = math.floor(math.max(0, amount))
	if n >= 1e12 then
		return string.format("%.1fT", n / 1e12)
	elseif n >= 1e9 then
		return string.format("%.1fB", n / 1e9)
	elseif n >= 1e6 then
		return string.format("%.1fM", n / 1e6)
	elseif n >= 1e4 then
		return string.format("%.1fK", n / 1e3)
	end
	return tostring(n)
end

local function stringMaxAltitudeOf(data: PlayerData): number
	return FlightConfig.maxAltitudeForStringLevel(data.stringLevel, data.windPower)
end

local function carryCapOf(data: PlayerData): number
	return 3 + data.carryLevel
end

local function penCashPerSecOf(data: PlayerData): number
	local total = 0
	for _, pet in data.penPets do
		total += pet.incomePerSec
	end
	return total
end

local function makePet(speciesIndex: number, mutationIndex: number, sizeMult: number): PetEntry
	local sizeQ = clampInt(sizeMult * 100 + 0.5, 50, 300)
	return {
		speciesIndex = speciesIndex,
		mutationIndex = mutationIndex,
		sizeQ = sizeQ,
		incomePerSec = PetCatalog.computeIncome(speciesIndex, mutationIndex, sizeQ / 100),
	}
end

local function toNetPet(pet: PetEntry): NetPet
	return {
		speciesIndex = clampInt(pet.speciesIndex, 0, 255),
		mutationIndex = clampInt(pet.mutationIndex, 0, 255),
		sizeQ = clampInt(pet.sizeQ, 0, 65535),
		incomePerSec = clampInt(pet.incomePerSec, 0, U32_MAX),
	}
end

local function toNetPets(list: { PetEntry }, maxCount: number): { NetPet }
	local out: { NetPet } = {}
	for i, pet in list do
		if i > maxCount then
			break
		end
		table.insert(out, toNetPet(pet))
	end
	return out
end

local function rgb(c: { number }): (number, number, number)
	return clampInt(c[1] or 255, 0, 255),
		clampInt(c[2] or 255, 0, 255),
		clampInt(c[3] or 255, 0, 255)
end

local function notify(
	player: Player,
	kind: number,
	title: string,
	subtitle: string,
	color: { number }
)
	local r, g, b = rgb(color)
	NetServer.WorldNotification.fire(player, {
		kind = kind,
		title = string.sub(title, 1, 80),
		subtitle = string.sub(subtitle, 1, 120),
		accentR = r,
		accentG = g,
		accentB = b,
	})
end

local function petAccent(pet: PetEntry): { number }
	if pet.mutationIndex > 1 then
		return PetCatalog.getMutationByIndex(pet.mutationIndex).tint
	end
	return PetCatalog.getByIndex(pet.speciesIndex).slotColor
end

local function petLabel(pet: PetEntry): string
	local sp = PetCatalog.getByIndex(pet.speciesIndex)
	local mut = PetCatalog.getMutationByIndex(pet.mutationIndex)
	if mut.label ~= "" then
		return `{mut.label} {sp.displayName}`
	end
	return sp.displayName
end

local function createLeaderstats(player: Player): Leaderstats
	local folder = Instance.new("Folder")
	folder.Name = "leaderstats"

	local cash = Instance.new("NumberValue")
	cash.Name = "Cash"
	cash.Parent = folder

	local bestAlt = Instance.new("IntValue")
	bestAlt.Name = "BestAlt"
	bestAlt.Parent = folder

	local level = Instance.new("IntValue")
	level.Name = "Level"
	level.Value = 1
	level.Parent = folder

	folder.Parent = player
	return { cash = cash, bestAlt = bestAlt, level = level }
end

local function updateLeaderstats(data: PlayerData)
	local ls = data.leaderstats
	if not ls then
		return
	end
	ls.cash.Value = math.floor(data.cash)
	ls.bestAlt.Value = math.floor(data.bestAltitude)
	ls.level.Value = data.stringLevel
end

local function newPlayerData(): PlayerData
	return {
		cash = 0,
		stringLevel = 1,
		windPower = 0,
		carryLevel = 1,
		reelLevel = 1,
		penSlots = START_PEN_SLOTS,
		penIndex = 0,
		unlockedWorldsMask = 1,
		currentWorld = 1,
		bestAltitude = 0,
		isFlying = false,
		carriedPets = {},
		penPets = {},
		pendingPenCash = 0,
		lastSnagTime = 0,
		lastRareSnagTime = 0,
		lastUpgradeTime = 0,
		lastPenActionTime = 0,
		dirty = false,
		leaderstats = nil,
	}
end

local function assignPen(player: Player): number
	for i = 1, WorldLayout.PEN_COUNT do
		if penOwners[i] == nil then
			penOwners[i] = player
			return i
		end
	end
	return 0
end

local function ensureData(player: Player): PlayerData?
	local existing = playerData[player]
	if existing then
		return existing
	end
	if departed[player] or player.Parent ~= Players then
		return nil
	end

	local data = newPlayerData()
	data.penIndex = assignPen(player)
	if data.penIndex > 0 then
		-- Cute starter pet so the pen is alive and printing $/s from second one.
		table.insert(data.penPets, makePet(1, 1, 1.0))
	end
	data.leaderstats = createLeaderstats(player)
	playerData[player] = data
	updateLeaderstats(data)
	return data
end

-- ---------------------------------------------------------------------------
-- Sync & broadcast
-- ---------------------------------------------------------------------------

function PenSystem.getPlayerData(player: Player): PlayerData?
	return ensureData(player)
end

function PenSystem.getCarryCap(player: Player): number
	local data = playerData[player]
	return if data then carryCapOf(data) else 4
end

function PenSystem.getPenOwner(penIndex: number): Player?
	return penOwners[penIndex]
end

function PenSystem.getAllPlayerData(): { [Player]: PlayerData }
	return playerData
end

function PenSystem.isWorldUnlocked(player: Player, worldIndex: number): boolean
	if worldIndex <= 1 then
		return true
	end
	local data = playerData[player]
	if not data then
		return false
	end
	return FlightConfig.isWorldUnlockedInMask(data.unlockedWorldsMask, worldIndex)
end

function PenSystem.syncPlayer(player: Player)
	local data = playerData[player]
	if not data then
		return
	end
	data.dirty = false
	local carryCap = carryCapOf(data)
	local perSec = penCashPerSecOf(data)

	player:SetAttribute("Cash", data.cash)
	player:SetAttribute("StringLevel", data.stringLevel)
	player:SetAttribute("WindPower", data.windPower)
	player:SetAttribute("StringMaxAltitude", stringMaxAltitudeOf(data))
	player:SetAttribute("CarryLevel", data.carryLevel)
	player:SetAttribute("CarryCount", #data.carriedPets)
	player:SetAttribute("CarryCap", carryCap)
	player:SetAttribute("ReelLevel", data.reelLevel)
	player:SetAttribute("PenSlots", data.penSlots)
	player:SetAttribute("PenIndex", data.penIndex)
	player:SetAttribute("UnlockedWorldsMask", data.unlockedWorldsMask)
	player:SetAttribute("CurrentWorld", data.currentWorld)
	player:SetAttribute("IsFlying", data.isFlying)
	player:SetAttribute("BestAltitude", math.floor(data.bestAltitude))
	player:SetAttribute("PenCashPerSec", perSec)
	player:SetAttribute("PendingPenCash", data.pendingPenCash)

	NetServer.PlayerStateSync.fire(player, {
		cash = math.max(0, data.cash),
		stringLevel = clampInt(data.stringLevel, 0, 65535),
		windPower = clampInt(data.windPower, 0, MAX_WIND_POWER),
		carryLevel = clampInt(data.carryLevel, 0, 255),
		carryCap = clampInt(carryCap, 0, 255),
		reelLevel = clampInt(data.reelLevel, 0, 255),
		penSlots = clampInt(data.penSlots, 0, 255),
		penIndex = clampInt(data.penIndex, 0, 255),
		unlockedWorldsMask = clampInt(data.unlockedWorldsMask, 0, 255),
		currentWorld = clampInt(data.currentWorld, 0, 255),
		isFlying = if data.isFlying then 1 else 0,
		penCashPerSec = clampInt(perSec, 0, U32_MAX),
		pendingPenCash = math.max(0, data.pendingPenCash),
		bestAltitude = math.max(0, data.bestAltitude),
		carriedPets = toNetPets(data.carriedPets, 16),
	})
	updateLeaderstats(data)
end

local function buildPenViews(): { PenView }
	local views: { PenView } = {}
	for i = 1, WorldLayout.PEN_COUNT do
		local owner = penOwners[i]
		local data = if owner then playerData[owner] else nil
		if owner and data then
			table.insert(views, {
				penIndex = i,
				ownerUserId = owner.UserId,
				ownerName = owner.DisplayName,
				penSlots = data.penSlots,
				cashPerSec = penCashPerSecOf(data),
				storedCash = data.pendingPenCash,
				pets = data.penPets,
			})
		else
			table.insert(views, {
				penIndex = i,
				ownerUserId = 0,
				ownerName = "",
				penSlots = START_PEN_SLOTS,
				cashPerSec = 0,
				storedCash = 0,
				pets = {},
			})
		end
	end
	return views
end

function PenSystem.broadcastPens()
	local views = buildPenViews()
	local snapshots = {}
	for _, view in views do
		table.insert(snapshots, {
			penIndex = view.penIndex,
			ownerUserId = view.ownerUserId,
			ownerName = string.sub(view.ownerName, 1, 40),
			penSlots = clampInt(view.penSlots, 0, 255),
			cashPerSec = clampInt(view.cashPerSec, 0, U32_MAX),
			storedCash = math.max(0, view.storedCash),
			pets = toNetPets(view.pets, 12),
		})
	end
	NetServer.PenSnapshots.fireAll(snapshots)

	local hook = penViewHook
	if hook then
		local ok, err = pcall(function()
			hook(views)
		end)
		if not ok then
			warn(`[PenSystem] pen view hook failed: {err}`)
		end
	end
end

-- LobbySystem registers this to repaint owner signboards and collector pads.
function PenSystem.setPenViewHook(hook: PenViewHook)
	penViewHook = hook
end

-- FlightSystem registers this so snag validation uses the authoritative server altitude.
-- Must return nil when the player is not actively flying (or is reeling).
function PenSystem.setAltitudeProvider(provider: AltitudeProvider)
	altitudeProvider = provider
end

-- ---------------------------------------------------------------------------
-- World unlocks
-- ---------------------------------------------------------------------------

local function refreshUnlocks(player: Player, data: PlayerData, altitude: number): boolean
	local changed = false
	for _, layer in FlightConfig.LAYERS do
		if layer.index <= 1 then
			continue
		end
		if FlightConfig.isWorldUnlockedInMask(data.unlockedWorldsMask, layer.index) then
			continue
		end
		local byLevel = data.stringLevel >= layer.minLevel
		local byAltitude = altitude >= layer.minAltitude - ALT_UNLOCK_TOLERANCE
		if byLevel or byAltitude then
			data.unlockedWorldsMask =
				FlightConfig.unlockWorldInMask(data.unlockedWorldsMask, layer.index)
			data.cash += layer.discoveryBonus
			changed = true
			notify(
				player,
				NOTIFY_NEW_WORLD,
				`NEW WORLD: {layer.name}!`,
				`+${PenSystem.formatCash(layer.discoveryBonus)} discovery bonus · Portal unlocked in the Lobby`,
				layer.color
			)
		end
	end
	return changed
end

function PenSystem.unlockWorldForAltitude(player: Player, altitude: number)
	local data = playerData[player]
	if not data or altitude ~= altitude then
		return
	end
	if altitude > data.bestAltitude then
		data.bestAltitude = altitude
		data.dirty = true
		local ls = data.leaderstats
		if ls then
			ls.bestAlt.Value = math.floor(altitude)
		end
	end
	if refreshUnlocks(player, data, altitude) then
		PenSystem.syncPlayer(player)
	end
end

-- ---------------------------------------------------------------------------
-- Catching & banking
-- ---------------------------------------------------------------------------

function PenSystem.handleSnagPet(
	player: Player,
	speciesIndex: number,
	clientAltitude: number
): boolean
	local data = playerData[player]
	if not data or not data.isFlying then
		return false
	end
	if speciesIndex ~= speciesIndex or speciesIndex < 1 or speciesIndex > #PetCatalog.SPECIES then
		return false
	end
	speciesIndex = math.floor(speciesIndex)

	local now = os.clock()
	if now - data.lastSnagTime < SNAG_COOLDOWN then
		return false
	end

	local provider = altitudeProvider
	local serverAlt = if provider then provider(player) else nil
	if serverAlt == nil then
		return false
	end
	if
		clientAltitude ~= clientAltitude
		or math.abs(clientAltitude - serverAlt) > SNAG_CLIENT_ALT_TOLERANCE
	then
		return false
	end

	local carryCap = carryCapOf(data)
	if #data.carriedPets >= carryCap then
		notify(
			player,
			NOTIFY_INFO,
			"CARRY FULL!",
			`Reel in to bank your {carryCap} pets`,
			{ 255, 120, 90 }
		)
		return false
	end

	local species = PetCatalog.getByIndex(speciesIndex)
	local layer = FlightConfig.getLayerByIndex(species.worldIndex)
	if
		serverAlt < layer.minAltitude - SNAG_BAND_MARGIN
		or serverAlt > layer.maxAltitude + SNAG_BAND_MARGIN
	then
		return false
	end
	if species.rarity == "Rare" then
		if now - data.lastRareSnagTime < RARE_SNAG_COOLDOWN then
			return false
		end
		data.lastRareSnagTime = now
	end
	data.lastSnagTime = now

	local mutationIndex = PetCatalog.rollMutationIndex(rng:NextNumber())
	local sizeMult = PetCatalog.rollSizeMultiplier(rng:NextNumber())
	local pet = makePet(speciesIndex, mutationIndex, sizeMult)
	table.insert(data.carriedPets, pet)
	PenSystem.syncPlayer(player)

	notify(
		player,
		NOTIFY_CATCH,
		`CAUGHT {petLabel(pet)}!`,
		`+${PenSystem.formatCash(pet.incomePerSec)}/s · {string.format("%.2f", pet.sizeQ / 100)}x size · {#data.carriedPets}/{carryCap} carried`,
		petAccent(pet)
	)
	return true
end

-- Called by FlightSystem when a reel-in completes. Returns number of pets banked.
function PenSystem.bankCarriedPets(player: Player): number
	local data = playerData[player]
	if not data then
		return 0
	end
	local count = #data.carriedPets
	if count == 0 then
		return 0
	end

	local capacity = if data.penIndex > 0 then data.penSlots else 0
	local reelCash = 0
	local soldCash = 0
	local placed = 0
	local sold = 0
	local best: PetEntry = data.carriedPets[1]

	for _, pet in data.carriedPets do
		reelCash += PetCatalog.computeReelBonus(
			pet.speciesIndex,
			pet.mutationIndex,
			pet.sizeQ / 100
		)
		if pet.incomePerSec > best.incomePerSec then
			best = pet
		end

		if #data.penPets < capacity then
			table.insert(data.penPets, pet)
			placed += 1
		else
			local weakestIdx: number? = nil
			local weakestIncome = math.huge
			for i, penPet in data.penPets do
				if penPet.incomePerSec < weakestIncome then
					weakestIncome = penPet.incomePerSec
					weakestIdx = i
				end
			end
			if weakestIdx and pet.incomePerSec > weakestIncome then
				local old = data.penPets[weakestIdx]
				data.penPets[weakestIdx] = pet
				soldCash += old.incomePerSec * AUTO_SELL_MULT
				placed += 1
				sold += 1
			else
				soldCash += pet.incomePerSec * AUTO_SELL_MULT
				sold += 1
			end
		end
	end

	data.cash += reelCash + soldCash
	table.clear(data.carriedPets)
	PenSystem.syncPlayer(player)
	PenSystem.broadcastPens()

	local subtitle = `+${PenSystem.formatCash(reelCash)} reel bonus · {placed} to pen`
	if sold > 0 then
		subtitle ..= ` · {sold} auto-sold +${PenSystem.formatCash(soldCash)}`
	end
	notify(
		player,
		NOTIFY_BANKED,
		`BANKED {count} PET{if count == 1 then "" else "S"}!`,
		subtitle,
		petAccent(best)
	)
	return count
end

-- ---------------------------------------------------------------------------
-- Pen cash & upgrades
-- ---------------------------------------------------------------------------

function PenSystem.collectPenCash(player: Player): number
	local data = playerData[player]
	if not data then
		return 0
	end
	local amount = math.floor(data.pendingPenCash)
	if amount <= 0 then
		return 0
	end
	data.pendingPenCash -= amount
	data.cash += amount
	PenSystem.syncPlayer(player)
	PenSystem.broadcastPens()
	if amount >= 1 then
		notify(
			player,
			NOTIFY_PEN_COLLECT,
			`+${PenSystem.formatCash(amount)} COLLECTED!`,
			`Your pen earns ${PenSystem.formatCash(penCashPerSecOf(data))}/s`,
			{ 92, 236, 132 }
		)
	end
	return amount
end

function PenSystem.sellPenSlot(player: Player, slotIndex: number): boolean
	local data = playerData[player]
	if not data then
		return false
	end
	local idx = math.floor(slotIndex)
	local pet = data.penPets[idx]
	if not pet then
		return false
	end
	table.remove(data.penPets, idx)
	local payout = pet.incomePerSec * AUTO_SELL_MULT
	data.cash += payout
	PenSystem.syncPlayer(player)
	PenSystem.broadcastPens()
	notify(
		player,
		NOTIFY_PEN_COLLECT,
		`SOLD {petLabel(pet)}`,
		`+${PenSystem.formatCash(payout)}`,
		petAccent(pet)
	)
	return true
end

function PenSystem.getUpgradeCost(player: Player, upgradeKind: number): number?
	local data = playerData[player]
	if not data then
		return nil
	end
	if upgradeKind == UPGRADE_STRING then
		return if data.stringLevel >= MAX_STRING_LEVEL
			then nil
			else FlightConfig.stringUpgradeCost(data.stringLevel)
	elseif upgradeKind == UPGRADE_CARRY then
		return if data.carryLevel >= MAX_CARRY_LEVEL
			then nil
			else FlightConfig.carryUpgradeCost(data.carryLevel)
	elseif upgradeKind == UPGRADE_REEL then
		return if data.reelLevel >= MAX_REEL_LEVEL
			then nil
			else FlightConfig.reelUpgradeCost(data.reelLevel)
	elseif upgradeKind == UPGRADE_PEN then
		return if data.penSlots >= MAX_PEN_SLOTS
			then nil
			else FlightConfig.penSlotUpgradeCost(data.penSlots)
	end
	return nil
end

local UPGRADE_NAMES = { "STRING", "CARRY", "REEL", "PEN SLOT" }
local UPGRADE_COLORS = { { 96, 196, 255 }, { 92, 236, 132 }, { 255, 168, 72 }, { 255, 124, 208 } }

function PenSystem.handleUpgrade(player: Player, upgradeKind: number): boolean
	local data = playerData[player]
	if not data or upgradeKind ~= upgradeKind then
		return false
	end
	local kind = math.floor(upgradeKind)
	if kind < UPGRADE_STRING or kind > UPGRADE_PEN then
		return false
	end
	local name = UPGRADE_NAMES[kind]
	local color = UPGRADE_COLORS[kind]

	local cost = PenSystem.getUpgradeCost(player, kind)
	if cost == nil then
		notify(player, NOTIFY_INFO, `{name} MAXED!`, "This upgrade is already at max level", color)
		return false
	end
	if data.cash < cost then
		notify(
			player,
			NOTIFY_INFO,
			"NOT ENOUGH CASH",
			`+1 {name} costs ${PenSystem.formatCash(cost)} · need ${PenSystem.formatCash(
				cost - data.cash
			)} more`,
			{ 255, 110, 96 }
		)
		return false
	end

	data.cash -= cost
	local subtitle: string
	if kind == UPGRADE_STRING then
		data.stringLevel += 1
		refreshUnlocks(player, data, data.bestAltitude)
		subtitle = `Max altitude {stringMaxAltitudeOf(data)}m · climb {string.format(
			"%.1f",
			FlightConfig.speedScaleForLevel(data.stringLevel, data.windPower)
		)}x`
	elseif kind == UPGRADE_CARRY then
		data.carryLevel += 1
		subtitle = `Carry up to {carryCapOf(data)} pets per flight`
	elseif kind == UPGRADE_REEL then
		data.reelLevel += 1
		subtitle = `Reel speed +{math.floor((data.reelLevel - 1) * 15 + 0.5)}%`
	else
		data.penSlots += 1
		subtitle = `{data.penSlots}/{MAX_PEN_SLOTS} pen slots open`
	end

	local level = if kind == UPGRADE_STRING
		then data.stringLevel
		elseif kind == UPGRADE_CARRY then data.carryLevel
		elseif kind == UPGRADE_REEL then data.reelLevel
		else data.penSlots
	notify(player, NOTIFY_UPGRADE, `{name} LV {level}!`, subtitle, color)
	PenSystem.syncPlayer(player)
	if kind == UPGRADE_PEN then
		PenSystem.broadcastPens()
	end
	return true
end

-- ---------------------------------------------------------------------------
-- Wind Treadmill training (LobbySystem ticks this every 0.65 s while a player trains)
-- ---------------------------------------------------------------------------

function PenSystem.grantWindTraining(player: Player, amount: number): number
	local data = playerData[player]
	if not data or amount ~= amount or data.isFlying then
		return 0
	end
	local gain = clampInt(amount, 0, MAX_WIND_GRANT)
	if gain <= 0 or data.windPower >= MAX_WIND_POWER then
		return 0
	end

	local prevMax = stringMaxAltitudeOf(data)
	data.windPower = math.min(MAX_WIND_POWER, data.windPower + gain)
	local newMax = stringMaxAltitudeOf(data)

	-- Unlock any world whose floor the trained string cap just crossed (same tolerance as
	-- reaching it in flight), so training never hands out worlds the cap could already reach.
	for _, layer in FlightConfig.LAYERS do
		local threshold = layer.minAltitude - ALT_UNLOCK_TOLERANCE
		if layer.index > 1 and prevMax < threshold and newMax >= threshold then
			refreshUnlocks(player, data, newMax)
			break
		end
	end

	-- Not flying (checked above), so the effective cap is the string cap; FlightSystem
	-- rewrites MaxAltitude with any launch boost headroom when the player next launches.
	player:SetAttribute("MaxAltitude", newMax)
	PenSystem.syncPlayer(player)

	-- Subtle kind-7 tick each grant; every 5th point is a kind-4 "WIND POWER UP!" banner instead.
	local accent = { 96, 226, 255 }
	local milestone = data.windPower // WIND_CELEBRATE_EVERY
		> (data.windPower - gain) // WIND_CELEBRATE_EVERY
	if milestone then
		notify(
			player,
			NOTIFY_UPGRADE,
			"WIND POWER UP!",
			`Wind Power {data.windPower} · fly to {newMax}m · {string.format(
				"%.2f",
				FlightConfig.speedScaleForLevel(data.stringLevel, data.windPower)
			)}x climb`,
			accent
		)
	else
		notify(
			player,
			NOTIFY_TRAINING_TICK,
			`+{gain} WIND POWER`,
			`Wind Power {data.windPower} · max {newMax}m`,
			accent
		)
	end
	return gain
end

-- ---------------------------------------------------------------------------
-- State setters used by FlightSystem / LobbySystem
-- ---------------------------------------------------------------------------

function PenSystem.setCurrentWorld(player: Player, worldIndex: number)
	local data = playerData[player]
	if not data then
		return
	end
	local idx = clampInt(worldIndex, 1, #FlightConfig.LAYERS)
	if data.currentWorld ~= idx then
		data.currentWorld = idx
		PenSystem.syncPlayer(player)
	end
end

function PenSystem.setFlyingFlag(player: Player, isFlying: boolean)
	local data = playerData[player]
	if not data then
		return
	end
	if data.isFlying ~= isFlying then
		data.isFlying = isFlying
		PenSystem.syncPlayer(player)
	end
end

function PenSystem.addCash(player: Player, amount: number)
	local data = playerData[player]
	if not data or amount ~= amount then
		return
	end
	data.cash = math.max(0, data.cash + amount)
	PenSystem.syncPlayer(player)
end

-- Studio debug: jump string level (also unlocks any newly eligible worlds).
function PenSystem.debugSetStringLevel(player: Player, level: number)
	local data = playerData[player]
	if not data then
		return
	end
	data.stringLevel = clampInt(level, 1, MAX_STRING_LEVEL)
	refreshUnlocks(player, data, data.bestAltitude)
	PenSystem.syncPlayer(player)
end

-- Studio debug: fill / trim the carried haul with mock pets from the current world.
function PenSystem.debugSetMockCarry(player: Player, count: number)
	local data = playerData[player]
	if not data then
		return
	end
	local target = clampInt(count, 0, carryCapOf(data))
	while #data.carriedPets > target do
		table.remove(data.carriedPets)
	end
	local pool = PetCatalog.speciesIndicesForWorld(data.currentWorld)
	while #data.carriedPets < target do
		local speciesIndex = pool[rng:NextInteger(1, #pool)]
		table.insert(data.carriedPets, makePet(speciesIndex, 1, 1.0))
	end
	PenSystem.syncPlayer(player)
end

-- ---------------------------------------------------------------------------
-- Lifecycle
-- ---------------------------------------------------------------------------

local function onPlayerAdded(player: Player)
	if not ensureData(player) then
		return
	end
	PenSystem.syncPlayer(player)
	PenSystem.broadcastPens()
end

local function onPlayerRemoving(player: Player)
	departed[player] = true
	local data = playerData[player]
	if not data then
		return
	end
	playerData[player] = nil
	if data.penIndex > 0 and penOwners[data.penIndex] == player then
		penOwners[data.penIndex] = nil
	end
	PenSystem.broadcastPens()
end

local function onRequestUpgrade(player: Player, payload: { upgradeKind: number })
	local data = playerData[player]
	if not data then
		return
	end
	local now = os.clock()
	if now - data.lastUpgradeTime < UPGRADE_COOLDOWN then
		return
	end
	data.lastUpgradeTime = now
	PenSystem.handleUpgrade(player, payload.upgradeKind)
end

local function onRequestPenAction(player: Player, payload: { action: number, slotIndex: number })
	local data = playerData[player]
	if not data then
		return
	end
	local now = os.clock()
	if now - data.lastPenActionTime < PEN_ACTION_COOLDOWN then
		return
	end
	data.lastPenActionTime = now

	if payload.action == 1 then
		PenSystem.collectPenCash(player)
	elseif payload.action == 2 then
		-- Bank any haul left over from an early exit (only while standing on foot).
		if not data.isFlying then
			PenSystem.bankCarriedPets(player)
		end
	elseif payload.action == 3 then
		PenSystem.sellPenSlot(player, payload.slotIndex)
	end
end

local function passiveTick()
	local anyPenChanged = false
	for player, data in playerData do
		if data.penIndex > 0 and #data.penPets > 0 then
			data.pendingPenCash += penCashPerSecOf(data) * PASSIVE_TICK
			data.dirty = true
			anyPenChanged = true
		end
		if data.dirty then
			PenSystem.syncPlayer(player)
		end
	end
	if anyPenChanged then
		PenSystem.broadcastPens()
	end
end

function PenSystem.init()
	NetServer.RequestUpgrade.on(onRequestUpgrade)
	NetServer.RequestPenAction.on(onRequestPenAction)

	Players.PlayerAdded:Connect(onPlayerAdded)
	Players.PlayerRemoving:Connect(onPlayerRemoving)
	for _, player in Players:GetPlayers() do
		task.spawn(onPlayerAdded, player)
	end
end

function PenSystem.start()
	task.spawn(function()
		while true do
			task.wait(PASSIVE_TICK)
			local ok, err = pcall(function()
				passiveTick()
			end)
			if not ok then
				warn(`[PenSystem] passive tick failed: {err}`)
			end
		end
	end)
end

return PenSystem
