--!strict
-- Pure deterministic geometry, world-spacing & lobby-coordinate math.
-- Zero Roblox Instance dependencies so Lune unit tests, Server, and Client
-- share the exact same corridor clearance, world altitudes, and launch islands.

export type BiomeId = "Rooftops" | "Breeze" | "CloudSea" | "StormFront" | "Aurora"

export type CorridorBounds = {
	kiteZ: number, -- typical kite Z relative to anchor (negative = downwind)
	maxForwardZ: number, -- furthest downwind kite Z (including glide slack)
	flankClearX: number, -- minimum |X| for foreground canyon flanks (zero kite clipping)
	backdropZ: number, -- primary terraced mountain wall Z directly behind the corridor
	distantZ: number, -- distant aerial-perspective mountain silhouette Z
}

export type WorldIslandPos = {
	worldIndex: number,
	id: BiomeId,
	name: string,
	shortName: string,
	altitude: number,
	-- Physical floating Sky Launch Deck position in world space (for Portal teleports!)
	deckX: number,
	deckY: number,
	deckZ: number,
	accentColor: { number }, -- { r, g, b }
}

local WorldLayout = {}

local DOWNWIND_BASE = 22
local DOWNWIND_SLOPE = 0.42
local DOWNWIND_SLACK = 16

-- Massively expanded world altitudes so each world feels like a huge vertical voyage
-- with rich transitional filler landmarks between them!
local WORLD_ISLANDS: { WorldIslandPos } = {
	{
		worldIndex = 1,
		id = "Rooftops",
		name = "SKY HARBOR",
		shortName = "HARBOR",
		altitude = 0,
		deckX = 0,
		deckY = 4,
		deckZ = 0,
		accentColor = { 255, 178, 66 },
	},
	{
		worldIndex = 2,
		id = "Breeze",
		name = "BREEZE MEADOW",
		shortName = "BREEZE",
		altitude = 450,
		deckX = 0,
		deckY = 454,
		deckZ = -120,
		accentColor = { 56, 224, 128 },
	},
	{
		worldIndex = 3,
		id = "CloudSea",
		name = "CLOUD SANCTUARY",
		shortName = "CLOUD",
		altitude = 1350,
		deckX = 0,
		deckY = 1354,
		deckZ = -260,
		accentColor = { 74, 214, 255 },
	},
	{
		worldIndex = 4,
		id = "StormFront",
		name = "STORM CITADEL",
		shortName = "STORM",
		altitude = 2850,
		deckX = 0,
		deckY = 2854,
		deckZ = -420,
		accentColor = { 164, 96, 255 },
	},
	{
		worldIndex = 5,
		id = "Aurora",
		name = "AURORA CROWN",
		shortName = "AURORA",
		altitude = 5000,
		deckX = 0,
		deckY = 5004,
		deckZ = -600,
		accentColor = { 255, 108, 214 },
	},
}

WorldLayout.WORLD_ISLANDS = table.freeze(WORLD_ISLANDS)
WorldLayout.MAX_WORLD_ALTITUDE = 8000

-- Lobby spatial constants (shared by Server LobbySystem and Client LobbyController)
WorldLayout.LOBBY_ORIGIN_Y = 0
WorldLayout.LOBBY_WATER_Y = -5
WorldLayout.LOBBY_LAUNCH_PAD = { x = 0, y = 2.5, z = 0 }
WorldLayout.LOBBY_SPAWN = { x = 0, y = 4, z = 38 }
WorldLayout.LOBBY_PORTAL_PLAZA_Z = -146
WorldLayout.PEN_COUNT = 8
WorldLayout.MAX_SLOTS_PER_PEN = 8
WorldLayout.PEN_YARD_HALF_X = 11.5
WorldLayout.PEN_YARD_HALF_Z = 10.5
WorldLayout.LOBBY_ISLAND_RADIUS = 118

-- 8 personal free-roam Pet Yards arranged cleanly along the West & East curved boardwalk
-- arcs of the circular Sky Harbor island, all facing inward toward the Central Launch Plaza!
local PEN_ARC_ANGLES_DEG = { -54, -20, 16, 50 }
local PEN_ARC_RADIUS = 80

function WorldLayout.getPenTransform(penIndex: number): (number, number, number, number)
	local clamped = math.clamp(math.floor(penIndex), 1, 8)
	local isEast = clamped > 4
	local slot = if isEast then (clamped - 4) else clamped -- 1..4
	local angRad = math.rad(PEN_ARC_ANGLES_DEG[slot])
	local sideSign = if isEast then 1 else -1
	local x = sideSign * math.cos(angRad) * PEN_ARC_RADIUS
	local z = math.sin(angRad) * PEN_ARC_RADIUS
	-- Face inward toward (0, 0, 0): local +Z points toward the plaza gate
	local yawRad = math.atan2(-x, -z)
	return x, 1.0, z, yawRad
end

function WorldLayout.getWorldIsland(worldIndex: number): WorldIslandPos
	return WORLD_ISLANDS[worldIndex] or WORLD_ISLANDS[1]
end

function WorldLayout.corridorZ(altitude: number): number
	return -(DOWNWIND_BASE + math.max(0, altitude) * DOWNWIND_SLOPE)
end

function WorldLayout.getBounds(altitude: number): CorridorBounds
	local alt = math.max(0, altitude)
	local kiteZ = WorldLayout.corridorZ(alt)
	local maxForwardZ = kiteZ - DOWNWIND_SLACK
	local activeSteerHalf = math.min(math.max(48, alt * 0.24), 108)
	local flankClearX = activeSteerHalf + 28
	local backdropZ = maxForwardZ - 110
	local distantZ = backdropZ - 180

	return {
		kiteZ = kiteZ,
		maxForwardZ = maxForwardZ,
		flankClearX = flankClearX,
		backdropZ = backdropZ,
		distantZ = distantZ,
	}
end

function WorldLayout.getBiomeAtAltitude(altitude: number): BiomeId
	if altitude >= 4920 then
		return "Aurora" :: BiomeId
	elseif altitude >= 2800 then
		return "StormFront" :: BiomeId
	elseif altitude >= 1320 then
		return "CloudSea" :: BiomeId
	elseif altitude >= 430 then
		return "Breeze" :: BiomeId
	end
	return "Rooftops" :: BiomeId
end

-- Deterministic seeded pseudo-random in [0, 1) so every client builds the exact same world.
function WorldLayout.hash01(index: number, seed: number): number
	local n = math.sin(index * 127.1 + seed * 311.7) * 43758.5453123
	return n - math.floor(n)
end

function WorldLayout.hashRange(index: number, seed: number, lo: number, hi: number): number
	return lo + WorldLayout.hash01(index, seed) * (hi - lo)
end

return table.freeze(WorldLayout)
