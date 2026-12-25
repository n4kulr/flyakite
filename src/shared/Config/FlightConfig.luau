--!strict
-- Pure Luau flight configuration (zero Roblox Instance dependencies so Lune tests
-- and Roblox runtime share the exact same numbers).
-- All feel constants can be overridden live in Studio via ReplicatedStorage.FlightTuning
-- attributes (handled in FlightTuning.luau).

export type LayerInfo = {
	index: number,
	id: string,
	name: string,
	shortName: string,
	minLevel: number,
	minAltitude: number,
	maxAltitude: number,
	isPvP: boolean,
	discoveryBonus: number,
	color: { number }, -- { r, g, b }
}

export type GustRibbonDef = {
	id: number,
	baseX: number,
	altitude: number,
	baseZ: number,
	radius: number,
	driftAmpX: number,
	driftSpeed: number,
	phase: number,
}

export type FlightConfigData = {
	-- Fixed simulation & networking cadence
	FIXED_DT: number,
	MAX_SUBSTEPS: number,
	NET_SEND_HZ: number,
	SERVER_SNAP_HZ: number,
	INPUT_TIMEOUT_SECONDS: number,
	POS_QUANT_SCALE: number,
	RECONCILE_THRESHOLD: number,
	RECONCILE_BLEND_TIME: number,
	RECONCILE_SNAP_DIST: number,
	GUST_CONFIRM_TIMEOUT: number,
	GUST_HALF_HEIGHT: number,

	-- World wind corridor direction (unit horizontal vector: kite flies toward -Z)
	WIND_X: number,
	WIND_Z: number,

	-- Altitude & spatial bounds
	MIN_ALTITUDE: number,
	LAUNCH_ALTITUDE: number,
	MIN_LATERAL_BOUND: number,
	MAX_LATERAL_RATIO: number,
	MAX_LATERAL_CAP: number,
	DOWNWIND_BASE: number,
	DOWNWIND_SLOPE: number,
	DOWNWIND_SLACK_OFFSET: number,
	DOWNWIND_SPRING_RATE: number,

	-- Core CLIMB (hold) / GLIDE (release) / BURST PUMP feel
	CLIMB_SPEED: number, -- Lv1 baseline steady climb speed (slow at start, scales OP with level!)
	BURST_CLIMB_IMPULSE: number, -- punchy initial Kheench pump surge on climb press / takeoff
	BURST_DURATION: number, -- duration of each Kheench pump burst (s)
	BURST_COOLDOWN_TICKS: number, -- min ticks between pump bursts (prevents macro spam)
	LAUNCH_BURST_DURATION: number, -- initial burst when launching kite off pad
	DRIFT_DESCENT_SPEED: number,
	VERTICAL_ACCEL_CLIMB: number,
	VERTICAL_ACCEL_DRIFT: number,
	LATERAL_MAX_SPEED: number,
	LATERAL_ACCEL_CLIMB: number,
	LATERAL_ACCEL_DRIFT: number,

	-- Carry weight slowdown (<=15% PvE, <=25% PvP)
	CARRY_SLOWDOWN_PVE: number,
	CARRY_SLOWDOWN_PVP: number,

	-- String tension & cap feedback
	TENSION_RISE_RATE: number,
	TENSION_FALL_RATE: number,
	TENSION_MIN_GLIDE: number,
	TENSION_CAP_BONUS: number,
	CAP_SOFT_ZONE: number,

	-- Wind boost hoops
	GUST_CLIMB_BONUS: number,
	GUST_DURATION: number,
	GUST_COOLDOWN_TICKS: number,

	-- Reel-in (<= 6s)
	REEL_BASE_DURATION: number,
	REEL_MIN_DURATION: number,
	REEL_MAX_DURATION: number,
	REEL_SPEED_PER_LEVEL: number,

	-- Visual attitude
	BANK_MAX_RAD: number,
	BANK_SMOOTH_RATE: number,
	PITCH_CLIMB_RAD: number,
	PITCH_DRIFT_RAD: number,
	PITCH_SMOOTH_RATE: number,
	YAW_TURN_RAD: number,

	-- Beam string sag & visibility
	BEAM_CURVE_RATIO: number,
	BEAM_SAG_SLACK: number,
	BEAM_SAG_CARRY: number,
	BEAM_MIN_DROOP: number,
	BEAM_WIDTH_BASE: number,
	BEAM_WIDTH_DIST_FACTOR: number,
	BEAM_WIDTH_MAX: number,

	-- Camera feel
	CAM_CHASE_DIST: number,
	CAM_CHASE_HEIGHT: number,
	CAM_LOOK_AHEAD: number,
	CAM_LOOK_UP: number,
	CAM_SMOOTH_RATE: number,
	CAM_BANK_MAX_DEG: number,
	CAM_FOV_BASE: number,
	CAM_FOV_CLIMB: number,
	CAM_FOV_GUST: number,
	CAM_FOV_FULL_LOAD: number,
	CAM_FOV_SMOOTH_RATE: number,
	CAM_MAX_PITCH_DEG: number,
	CAM_MIN_PITCH_DEG: number,

	-- Input feel
	MOUSE_DEADZONE: number,
}

-- 5 widely spaced sky worlds (0m -> 8,000m) with filler landmarks spanning the gaps!
local LAYERS: { LayerInfo } = {
	{
		index = 1,
		id = "Rooftops",
		name = "SKY HARBOR",
		shortName = "HARBOR",
		minLevel = 1,
		minAltitude = 0,
		maxAltitude = 450,
		isPvP = false,
		discoveryBonus = 0,
		color = { 255, 178, 66 },
	},
	{
		index = 2,
		id = "Breeze",
		name = "BREEZE MEADOW",
		shortName = "BREEZE",
		minLevel = 3,
		minAltitude = 450,
		maxAltitude = 1350,
		isPvP = false,
		discoveryBonus = 250,
		color = { 56, 224, 128 },
	},
	{
		index = 3,
		id = "CloudSea",
		name = "CLOUD SANCTUARY",
		shortName = "CLOUD",
		minLevel = 7,
		minAltitude = 1350,
		maxAltitude = 2850,
		isPvP = true,
		discoveryBonus = 900,
		color = { 74, 214, 255 },
	},
	{
		index = 4,
		id = "StormFront",
		name = "STORM CITADEL",
		shortName = "STORM",
		minLevel = 15,
		minAltitude = 2850,
		maxAltitude = 5000,
		isPvP = true,
		discoveryBonus = 3200,
		color = { 164, 96, 255 },
	},
	{
		index = 5,
		id = "Aurora",
		name = "AURORA CROWN",
		shortName = "AURORA",
		minLevel = 25,
		minAltitude = 5000,
		maxAltitude = 8000,
		isPvP = true,
		discoveryBonus = 12000,
		color = { 255, 108, 214 },
	},
}

-- Anchor levels: slow humble Lv1 start (450m), scaling up to massive OP heights (12,000m at Lv40)!
local ALTITUDE_ANCHORS: { { level: number, altitude: number } } = {
	{ level = 1, altitude = 450 },
	{ level = 3, altitude = 1350 },
	{ level = 7, altitude = 2850 },
	{ level = 15, altitude = 5000 },
	{ level = 25, altitude = 8000 },
	{ level = 40, altitude = 12000 },
}

-- Helper to align hoop Z cleanly with the wind corridor slope (DOWNWIND_BASE=22, SLOPE=0.42)
local function hoopZ(alt: number): number
	return -(22 + alt * 0.42)
end

-- 16 deterministic golden wind-boost hoops spanning the full 0m -> 7,600m sky!
local GUST_RIBBONS: { GustRibbonDef } = {
	{
		id = 1,
		baseX = -16,
		altitude = 95,
		baseZ = hoopZ(95),
		radius = 19,
		driftAmpX = 20,
		driftSpeed = 0.45,
		phase = 0.0,
	},
	{
		id = 2,
		baseX = 22,
		altitude = 230,
		baseZ = hoopZ(230),
		radius = 21,
		driftAmpX = 26,
		driftSpeed = 0.40,
		phase = 1.4,
	},
	{
		id = 3,
		baseX = -26,
		altitude = 380,
		baseZ = hoopZ(380),
		radius = 23,
		driftAmpX = 30,
		driftSpeed = 0.36,
		phase = 2.8,
	},
	{
		id = 4,
		baseX = 30,
		altitude = 620,
		baseZ = hoopZ(620),
		radius = 26,
		driftAmpX = 38,
		driftSpeed = 0.33,
		phase = 4.1,
	},
	{
		id = 5,
		baseX = -36,
		altitude = 920,
		baseZ = hoopZ(920),
		radius = 28,
		driftAmpX = 44,
		driftSpeed = 0.30,
		phase = 0.7,
	},
	{
		id = 6,
		baseX = 40,
		altitude = 1220,
		baseZ = hoopZ(1220),
		radius = 30,
		driftAmpX = 50,
		driftSpeed = 0.28,
		phase = 2.2,
	},
	{
		id = 7,
		baseX = -44,
		altitude = 1620,
		baseZ = hoopZ(1620),
		radius = 34,
		driftAmpX = 58,
		driftSpeed = 0.25,
		phase = 3.6,
	},
	{
		id = 8,
		baseX = 48,
		altitude = 2080,
		baseZ = hoopZ(2080),
		radius = 36,
		driftAmpX = 64,
		driftSpeed = 0.24,
		phase = 5.0,
	},
	{
		id = 9,
		baseX = -52,
		altitude = 2580,
		baseZ = hoopZ(2580),
		radius = 38,
		driftAmpX = 70,
		driftSpeed = 0.22,
		phase = 1.1,
	},
	{
		id = 10,
		baseX = 54,
		altitude = 3150,
		baseZ = hoopZ(3150),
		radius = 42,
		driftAmpX = 76,
		driftSpeed = 0.21,
		phase = 2.6,
	},
	{
		id = 11,
		baseX = -56,
		altitude = 3780,
		baseZ = hoopZ(3780),
		radius = 44,
		driftAmpX = 80,
		driftSpeed = 0.20,
		phase = 4.2,
	},
	{
		id = 12,
		baseX = 58,
		altitude = 4450,
		baseZ = hoopZ(4450),
		radius = 46,
		driftAmpX = 84,
		driftSpeed = 0.19,
		phase = 0.4,
	},
	{
		id = 13,
		baseX = -60,
		altitude = 5280,
		baseZ = hoopZ(5280),
		radius = 48,
		driftAmpX = 86,
		driftSpeed = 0.18,
		phase = 1.9,
	},
	{
		id = 14,
		baseX = 62,
		altitude = 6050,
		baseZ = hoopZ(6050),
		radius = 50,
		driftAmpX = 88,
		driftSpeed = 0.17,
		phase = 3.5,
	},
	{
		id = 15,
		baseX = -60,
		altitude = 6850,
		baseZ = hoopZ(6850),
		radius = 52,
		driftAmpX = 90,
		driftSpeed = 0.16,
		phase = 5.1,
	},
	{
		id = 16,
		baseX = 56,
		altitude = 7550,
		baseZ = hoopZ(7550),
		radius = 54,
		driftAmpX = 90,
		driftSpeed = 0.15,
		phase = 0.9,
	},
}

local DEFAULTS: FlightConfigData = {
	FIXED_DT = 1 / 60,
	MAX_SUBSTEPS = 5,
	NET_SEND_HZ = 20,
	SERVER_SNAP_HZ = 15,
	INPUT_TIMEOUT_SECONDS = 0.5,
	POS_QUANT_SCALE = 2, -- 0.5 studs per i16 step -> covers +-16,383.5 studs (safe past 12,000m!)
	RECONCILE_THRESHOLD = 1.5,
	RECONCILE_BLEND_TIME = 0.2,
	RECONCILE_SNAP_DIST = 28,
	GUST_CONFIRM_TIMEOUT = 0.35,
	GUST_HALF_HEIGHT = 8.5,

	WIND_X = 0,
	WIND_Z = -1,

	MIN_ALTITUDE = 12,
	LAUNCH_ALTITUDE = 20,
	MIN_LATERAL_BOUND = 48,
	MAX_LATERAL_RATIO = 0.35,
	MAX_LATERAL_CAP = 108,
	DOWNWIND_BASE = 22,
	DOWNWIND_SLOPE = 0.42,
	DOWNWIND_SLACK_OFFSET = 16,
	DOWNWIND_SPRING_RATE = 6.0,

	-- Bursty beginner-to-OP climb physics:
	-- Slow steady climb at Lv1 (20 studs/s) paired with punchy Kheench bursts (+36 studs/s)
	-- that scale dramatically higher as you level up!
	CLIMB_SPEED = 20,
	BURST_CLIMB_IMPULSE = 36,
	BURST_DURATION = 0.42,
	BURST_COOLDOWN_TICKS = 30, -- 0.50 s between rhythmic Kheench pumps
	LAUNCH_BURST_DURATION = 0.72,
	DRIFT_DESCENT_SPEED = 6.5,
	VERTICAL_ACCEL_CLIMB = 11.5, -- snappier response so bursts feel explosive
	VERTICAL_ACCEL_DRIFT = 3.2,
	LATERAL_MAX_SPEED = 66,
	LATERAL_ACCEL_CLIMB = 15.0,
	LATERAL_ACCEL_DRIFT = 11.0,

	CARRY_SLOWDOWN_PVE = 0.15,
	CARRY_SLOWDOWN_PVP = 0.25,

	TENSION_RISE_RATE = 11.5,
	TENSION_FALL_RATE = 4.2,
	TENSION_MIN_GLIDE = 0.14,
	TENSION_CAP_BONUS = 0.12,
	CAP_SOFT_ZONE = 12,

	GUST_CLIMB_BONUS = 48,
	GUST_DURATION = 1.35,
	GUST_COOLDOWN_TICKS = 150, -- 2.5 s at 60 Hz

	REEL_BASE_DURATION = 4.0,
	REEL_MIN_DURATION = 1.6,
	REEL_MAX_DURATION = 6.0,
	REEL_SPEED_PER_LEVEL = 0.15,

	BANK_MAX_RAD = math.rad(44),
	BANK_SMOOTH_RATE = 15.0,
	PITCH_CLIMB_RAD = math.rad(38),
	PITCH_DRIFT_RAD = math.rad(13),
	PITCH_SMOOTH_RATE = 9.5,
	YAW_TURN_RAD = math.rad(24),

	BEAM_CURVE_RATIO = 0.36,
	BEAM_SAG_SLACK = 0.52,
	BEAM_SAG_CARRY = 0.42,
	BEAM_MIN_DROOP = 0.04,
	BEAM_WIDTH_BASE = 0.08,
	BEAM_WIDTH_DIST_FACTOR = 0.0005,
	BEAM_WIDTH_MAX = 0.16,

	CAM_CHASE_DIST = 16,
	CAM_CHASE_HEIGHT = 2.8,
	CAM_LOOK_AHEAD = 28,
	CAM_LOOK_UP = 5.2,
	CAM_SMOOTH_RATE = 14,
	CAM_BANK_MAX_DEG = 5,
	CAM_FOV_BASE = 72,
	CAM_FOV_CLIMB = 82,
	CAM_FOV_GUST = 95,
	CAM_FOV_FULL_LOAD = 68,
	CAM_FOV_SMOOTH_RATE = 10,
	CAM_MAX_PITCH_DEG = 60,
	CAM_MIN_PITCH_DEG = -35,

	MOUSE_DEADZONE = 0.025,
}

-- Whitelisted numeric fields that can be live-tuned via Studio Attributes.
local TUNABLE_KEYS: { string } = {
	"CLIMB_SPEED",
	"BURST_CLIMB_IMPULSE",
	"BURST_DURATION",
	"DRIFT_DESCENT_SPEED",
	"VERTICAL_ACCEL_CLIMB",
	"VERTICAL_ACCEL_DRIFT",
	"LATERAL_MAX_SPEED",
	"LATERAL_ACCEL_CLIMB",
	"LATERAL_ACCEL_DRIFT",
	"DOWNWIND_BASE",
	"DOWNWIND_SLOPE",
	"DOWNWIND_SLACK_OFFSET",
	"TENSION_RISE_RATE",
	"TENSION_FALL_RATE",
	"GUST_CLIMB_BONUS",
	"GUST_DURATION",
	"REEL_BASE_DURATION",
	"BANK_MAX_RAD",
	"BEAM_SAG_SLACK",
	"BEAM_SAG_CARRY",
	"CAM_CHASE_DIST",
	"CAM_CHASE_HEIGHT",
	"CAM_LOOK_AHEAD",
	"CAM_LOOK_UP",
	"CAM_BANK_MAX_DEG",
	"CAM_FOV_BASE",
	"CAM_FOV_CLIMB",
	"CAM_FOV_GUST",
	"CAM_FOV_FULL_LOAD",
	"MOUSE_DEADZONE",
}

local function maxAltitudeForStringLevel(stringLevel: number, windPower: number?): number
	local lv = math.max(1, math.floor(stringLevel))
	local powerBonus = math.max(0, math.floor(windPower or 0)) * 12
	for i = 1, #ALTITUDE_ANCHORS - 1 do
		local a = ALTITUDE_ANCHORS[i]
		local b = ALTITUDE_ANCHORS[i + 1]
		if lv <= b.level then
			local t = (lv - a.level) / (b.level - a.level)
			return math.floor(a.altitude + (b.altitude - a.altitude) * t + 0.5) + powerBonus
		end
	end
	local last = ALTITUDE_ANCHORS[#ALTITUDE_ANCHORS]
	return last.altitude + (lv - last.level) * 260 + powerBonus
end

-- Progression-scaled speed multiplier (boosted further by Wind Power trained on lobby treadmills!):
-- Lv 1 = 1.0x (slow & bursty beginner feel)
-- Lv 3 = 1.85x · Lv 7 = 3.6x · Lv 15 = 7.4x · Lv 25 = 12.6x · Lv 40 = 21x (OP rocket!)
local function speedScaleForLevel(stringLevel: number, windPower: number?): number
	local lv = math.max(1, stringLevel)
	local d = lv - 1
	local base = 1 + d * 0.40 + math.pow(d, 1.32) * 0.045
	local trainBonus = 1 + math.min(2.5, math.max(0, windPower or 0) * 0.025)
	return base * trainBonus
end

local function climbSpeedForLevel(stringLevel: number, cfg: FlightConfigData): number
	return cfg.CLIMB_SPEED * speedScaleForLevel(stringLevel)
end

local function burstImpulseForLevel(stringLevel: number, cfg: FlightConfigData): number
	-- Bursts feel extra punchy relative to base speed at Lv 1 (1.8x base), and still roar at OP levels!
	local scale = speedScaleForLevel(stringLevel)
	return cfg.BURST_CLIMB_IMPULSE * (0.35 + 0.65 * scale)
end

local function lateralSpeedForLevel(stringLevel: number, cfg: FlightConfigData): number
	local scale = speedScaleForLevel(stringLevel)
	return cfg.LATERAL_MAX_SPEED * math.min(2.6, 1 + (scale - 1) * 0.14)
end

local function gustBonusForLevel(stringLevel: number, cfg: FlightConfigData): number
	return cfg.GUST_CLIMB_BONUS * speedScaleForLevel(stringLevel)
end

local function getLayerForAltitude(altitude: number): LayerInfo
	for i = #LAYERS, 1, -1 do
		local layer = LAYERS[i]
		if altitude >= layer.minAltitude then
			return layer
		end
	end
	return LAYERS[1]
end

local function getLayerByIndex(worldIndex: number): LayerInfo
	return LAYERS[worldIndex] or LAYERS[1]
end

local function isWorldUnlockedInMask(mask: number, worldIndex: number): boolean
	if worldIndex <= 1 then
		return true
	end
	return bit32.btest(mask, bit32.lshift(1, worldIndex - 1))
end

local function unlockWorldInMask(mask: number, worldIndex: number): number
	local idx = math.clamp(math.floor(worldIndex), 1, #LAYERS)
	return bit32.bor(mask, bit32.lshift(1, idx - 1))
end

-- Upgrade costs (shared by server & lobby stall signs)
local STRING_COSTS = { 50, 220, 650, 1400, 2800, 5200 }
local function stringUpgradeCost(currentLevel: number): number
	local lv = math.max(1, math.floor(currentLevel))
	if STRING_COSTS[lv] then
		return STRING_COSTS[lv]
	end
	return math.floor(5200 * math.pow(1.62, lv - 6) + 0.5)
end

local function carryUpgradeCost(currentLevel: number): number
	local lv = math.max(1, math.floor(currentLevel))
	return math.floor(180 * math.pow(2.5, lv - 1) + 0.5)
end

local function reelUpgradeCost(currentLevel: number): number
	local lv = math.max(1, math.floor(currentLevel))
	return math.floor(140 * math.pow(2.05, lv - 1) + 0.5)
end

local function penSlotUpgradeCost(currentSlots: number): number
	local extra = math.max(0, math.floor(currentSlots) - 4)
	return math.floor(250 * math.pow(2.2, extra) + 0.5)
end

local function cloneDefaults(): FlightConfigData
	return table.clone(DEFAULTS)
end

local function packSnapFlags(
	reeling: boolean,
	gustActive: boolean,
	atCap: boolean,
	fullCarry: boolean,
	gustEpoch: number,
	reelEpoch: number
): number
	local f = 0
	if reeling then
		f = bit32.bor(f, 1)
	end
	if gustActive then
		f = bit32.bor(f, 2)
	end
	if atCap then
		f = bit32.bor(f, 4)
	end
	if fullCarry then
		f = bit32.bor(f, 8)
	end
	f = bit32.bor(f, bit32.lshift(bit32.band(gustEpoch, 3), 4))
	f = bit32.bor(f, bit32.lshift(bit32.band(reelEpoch, 3), 6))
	return f
end

local function unpackGustEpoch(flags: number): number
	return bit32.band(bit32.rshift(flags, 4), 3)
end

local function unpackReelEpoch(flags: number): number
	return bit32.band(bit32.rshift(flags, 6), 3)
end

return table.freeze({
	DEFAULTS = table.freeze(DEFAULTS),
	LAYERS = table.freeze(LAYERS),
	GUST_RIBBONS = table.freeze(GUST_RIBBONS),
	TUNABLE_KEYS = table.freeze(TUNABLE_KEYS),
	PVP_ALTITUDE = 1350,
	FLAG_INPUT_CLIMB = 1,
	FLAG_INPUT_ACTIVE = 2,
	FLAG_SNAP_REELING = 1,
	FLAG_SNAP_GUST = 2,
	FLAG_SNAP_AT_CAP = 4,
	FLAG_SNAP_FULL_CARRY = 8,
	packSnapFlags = packSnapFlags,
	unpackGustEpoch = unpackGustEpoch,
	unpackReelEpoch = unpackReelEpoch,
	maxAltitudeForStringLevel = maxAltitudeForStringLevel,
	speedScaleForLevel = speedScaleForLevel,
	climbSpeedForLevel = climbSpeedForLevel,
	burstImpulseForLevel = burstImpulseForLevel,
	lateralSpeedForLevel = lateralSpeedForLevel,
	gustBonusForLevel = gustBonusForLevel,
	getLayerForAltitude = getLayerForAltitude,
	getLayerByIndex = getLayerByIndex,
	isWorldUnlockedInMask = isWorldUnlockedInMask,
	unlockWorldInMask = unlockWorldInMask,
	stringUpgradeCost = stringUpgradeCost,
	carryUpgradeCost = carryUpgradeCost,
	reelUpgradeCost = reelUpgradeCost,
	penSlotUpgradeCost = penSlotUpgradeCost,
	cloneDefaults = cloneDefaults,
})
