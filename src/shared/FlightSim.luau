--!strict
-- Pure deterministic kite flight simulation & string Bézier math.
-- ZERO `require()` calls and ZERO Roblox Instance / Vector3 / math.noise globals
-- so Lune unit tests and Roblox Client/Server execute the exact same code.
--
-- Features:
--   * Bursty Kheench pump physics: pressing/pumping Climb delivers a punchy upward surge
--     that feels super kinetic right at Lv 1 (while keeping base climb slow for beginners).
--   * Progression scaling: climb speed, burst impulse, gust boost, and steering agility
--     scale smoothly with `params.stringLevel` so OP players rocket sky-high!
--   * World Portal boost launch: `launchBaseAltitude` starts your kite already aloft in
--     unlocked worlds (Breeze 450m, Cloud 1350m, Storm 2850m, Aurora 5000m).

export type FlightMode = "Flying" | "Reeling"

export type FlightState = {
	-- Anchor-relative coordinates in world axes (rx, ry, rz)
	lateralX: number,
	altitudeY: number, -- total world altitude (including launchBaseAltitude!)
	downwindDist: number,
	rx: number, -- anchor-relative X
	ry: number, -- anchor-relative Y (altitudeY - launchBaseAltitude)
	rz: number, -- anchor-relative Z

	-- Velocities in corridor space
	vLateral: number,
	vAlt: number,
	vDownwind: number,

	-- Feel & visual attitude
	tension: number, -- [0, 1]
	yaw: number, -- radians
	pitch: number, -- radians
	roll: number, -- radians

	-- Mode & timers (all tick-counted or dt-integrated deterministically)
	mode: FlightMode,
	launchBaseAltitude: number, -- 0 for Lobby, 450/1350/2850/5000 for unlocked World Portals
	reelProgress: number, -- [0, 1]
	reelDuration: number,
	reelStartLat: number,
	reelStartAlt: number,
	reelStartDown: number,
	gustTimer: number,
	gustCooldownTicks: number,

	-- Bursty Kheench pump state
	burstTimer: number,
	burstDurationActive: number,
	burstCooldownTicks: number,
	wasClimbing: boolean,
	climbHoldTime: number,

	-- Per-step telemetry flags
	atCap: boolean,
	gustTriggered: boolean,
	justBursted: boolean,
	justBanked: boolean,
}

export type FlightInput = {
	steerX: number, -- [-1, 1]
	climbing: boolean, -- true = CLIMB (hold), false = GLIDE (release)
	active: boolean,
}

export type FlightParams = {
	maxAltitude: number,
	carryFraction: number, -- [0, 1]
	isPvP: boolean,
	reelLevel: number,
	stringLevel: number?, -- defaults to 1 if omitted
	windPower: number?, -- trained on Lobby Wind Treadmills (+2.5% speed & +12m cap per point)
	launchBaseAltitude: number?, -- defaults to 0 if omitted
}

export type SimConfig = {
	WIND_X: number,
	WIND_Z: number,
	MIN_ALTITUDE: number,
	LAUNCH_ALTITUDE: number,
	MIN_LATERAL_BOUND: number,
	MAX_LATERAL_RATIO: number,
	MAX_LATERAL_CAP: number?,
	DOWNWIND_BASE: number,
	DOWNWIND_SLOPE: number,
	DOWNWIND_SLACK_OFFSET: number,
	DOWNWIND_SPRING_RATE: number,
	CLIMB_SPEED: number,
	BURST_CLIMB_IMPULSE: number?,
	BURST_DURATION: number?,
	BURST_COOLDOWN_TICKS: number?,
	LAUNCH_BURST_DURATION: number?,
	DRIFT_DESCENT_SPEED: number,
	VERTICAL_ACCEL_CLIMB: number,
	VERTICAL_ACCEL_DRIFT: number,
	LATERAL_MAX_SPEED: number,
	LATERAL_ACCEL_CLIMB: number,
	LATERAL_ACCEL_DRIFT: number,
	CARRY_SLOWDOWN_PVE: number,
	CARRY_SLOWDOWN_PVP: number,
	TENSION_RISE_RATE: number,
	TENSION_FALL_RATE: number,
	TENSION_MIN_GLIDE: number,
	TENSION_CAP_BONUS: number,
	CAP_SOFT_ZONE: number,
	GUST_CLIMB_BONUS: number,
	GUST_DURATION: number,
	GUST_COOLDOWN_TICKS: number,
	REEL_BASE_DURATION: number,
	REEL_MIN_DURATION: number,
	REEL_MAX_DURATION: number,
	REEL_SPEED_PER_LEVEL: number,
	BANK_MAX_RAD: number,
	BANK_SMOOTH_RATE: number,
	PITCH_CLIMB_RAD: number,
	PITCH_DRIFT_RAD: number,
	PITCH_SMOOTH_RATE: number,
	YAW_TURN_RAD: number,
	BEAM_CURVE_RATIO: number,
	BEAM_SAG_SLACK: number,
	BEAM_SAG_CARRY: number,
	BEAM_MIN_DROOP: number,
	POS_QUANT_SCALE: number,
}

export type GustDef = {
	id: number,
	baseX: number,
	altitude: number,
	baseZ: number,
	radius: number,
	driftAmpX: number,
	driftSpeed: number,
	phase: number,
}

export type BeamCurve = {
	a0x: number,
	a0y: number,
	a0z: number,
	a1x: number,
	a1y: number,
	a1z: number,
	curve0: number,
	curve1: number,
	p1x: number,
	p1y: number,
	p1z: number,
	p2x: number,
	p2y: number,
	p2z: number,
}

local FlightSim = {}

local function dampAlpha(rate: number, dt: number): number
	if rate <= 0 or dt <= 0 then
		return 0
	end
	return 1 - math.exp(-rate * dt)
end

local function isFiniteNumber(n: number): boolean
	return n == n and n ~= math.huge and n ~= -math.huge
end

local function clampSafe(n: number, lo: number, hi: number): number
	if not isFiniteNumber(n) then
		return lo
	end
	if n < lo then
		return lo
	elseif n > hi then
		return hi
	end
	return n
end

-- Mirrors FlightConfig.speedScaleForLevel (kept inline so FlightSim stays zero-require!)
local function speedScaleForLevel(stringLevel: number, windPower: number?): number
	local lv = math.max(1, stringLevel)
	local d = lv - 1
	local base = 1 + d * 0.40 + math.pow(d, 1.32) * 0.045
	local trainBonus = 1 + math.min(2.5, math.max(0, windPower or 0) * 0.025)
	return base * trainBonus
end

local function lateralBoundAt(altitudeY: number, config: SimConfig): number
	local raw = math.max(config.MIN_LATERAL_BOUND, altitudeY * config.MAX_LATERAL_RATIO)
	local cap = config.MAX_LATERAL_CAP or 108
	return math.min(raw, cap)
end

local function syncCorridorToRel(state: FlightState, config: SimConfig)
	local rightX = -config.WIND_Z
	local rightZ = config.WIND_X
	state.rx = rightX * state.lateralX + config.WIND_X * state.downwindDist
	-- ry is relative to the player's launch anchor height (0 at Lobby, baseAlt on Sky Islands!)
	state.ry = state.altitudeY - state.launchBaseAltitude
	state.rz = rightZ * state.lateralX + config.WIND_Z * state.downwindDist
end

function FlightSim.createState(config: SimConfig, launchBaseAltitude: number?): FlightState
	local baseAlt = math.max(0, launchBaseAltitude or 0)
	local startAlt = baseAlt + config.LAUNCH_ALTITUDE
	local relStartAlt = config.LAUNCH_ALTITUDE
	local startDown = config.DOWNWIND_BASE + relStartAlt * config.DOWNWIND_SLOPE
	local launchBurstDur = config.LAUNCH_BURST_DURATION or 0.72
	local state: FlightState = {
		lateralX = 0,
		altitudeY = startAlt,
		downwindDist = startDown,
		rx = 0,
		ry = relStartAlt,
		rz = 0,
		vLateral = 0,
		vAlt = (config.BURST_CLIMB_IMPULSE or 36) * 0.55,
		vDownwind = 0,
		tension = 0.62,
		yaw = 0,
		pitch = math.rad(24),
		roll = 0,
		mode = "Flying",
		launchBaseAltitude = baseAlt,
		reelProgress = 0,
		reelDuration = config.REEL_BASE_DURATION,
		reelStartLat = 0,
		reelStartAlt = startAlt,
		reelStartDown = startDown,
		gustTimer = 0,
		gustCooldownTicks = 0,
		-- Initial takeoff burst so pressing E to Fly Kite immediately snaps skyward!
		burstTimer = launchBurstDur,
		burstDurationActive = launchBurstDur,
		burstCooldownTicks = config.BURST_COOLDOWN_TICKS or 30,
		wasClimbing = false,
		climbHoldTime = 0,
		atCap = false,
		gustTriggered = false,
		justBursted = true,
		justBanked = false,
	}
	syncCorridorToRel(state, config)
	return state
end

function FlightSim.cloneState(state: FlightState): FlightState
	return table.clone(state)
end

function FlightSim.computeReelDuration(
	altitudeY: number,
	maxAltitude: number,
	reelLevel: number,
	config: SimConfig
): number
	local altFrac = clampSafe(altitudeY / math.max(1, maxAltitude), 0.25, 1)
	local speedMult = 1 + math.max(0, reelLevel - 1) * config.REEL_SPEED_PER_LEVEL
	local raw = (config.REEL_BASE_DURATION * (0.45 + 0.55 * altFrac)) / speedMult
	return clampSafe(raw, config.REEL_MIN_DURATION, config.REEL_MAX_DURATION)
end

function FlightSim.startReel(state: FlightState, params: FlightParams, config: SimConfig): boolean
	if state.mode == "Reeling" then
		return false
	end
	local baseAlt = params.launchBaseAltitude or state.launchBaseAltitude
	local relAlt = math.max(0, state.altitudeY - baseAlt)
	local relMax = math.max(10, params.maxAltitude - baseAlt)
	state.mode = "Reeling"
	state.reelProgress = 0
	state.reelDuration = FlightSim.computeReelDuration(relAlt, relMax, params.reelLevel, config)
	state.reelStartLat = state.lateralX
	state.reelStartAlt = state.altitudeY
	state.reelStartDown = state.downwindDist
	state.vLateral = 0
	state.vAlt = 0
	state.vDownwind = 0
	state.gustTimer = 0
	state.burstTimer = 0
	state.atCap = false
	state.justBursted = false
	state.justBanked = false
	return true
end

function FlightSim.triggerGust(
	state: FlightState,
	config: SimConfig,
	bypassCooldown: boolean?
): boolean
	if state.mode ~= "Flying" then
		return false
	end
	if not bypassCooldown and state.gustCooldownTicks > 0 then
		return false
	end
	state.gustTimer = config.GUST_DURATION
	state.gustCooldownTicks = config.GUST_COOLDOWN_TICKS
	state.gustTriggered = true
	return true
end

function FlightSim.getGustPosition(ribbon: GustDef, serverTime: number): (number, number, number)
	local gx = ribbon.baseX
		+ math.sin(serverTime * ribbon.driftSpeed + ribbon.phase) * ribbon.driftAmpX
	local gy = ribbon.altitude + math.cos(serverTime * ribbon.driftSpeed * 0.7 + ribbon.phase) * 4.5
	local gz = ribbon.baseZ
	return gx, gy, gz
end

-- Check gust overlap in world-corridor space (wx, worldAltitude, wz) relative to Lobby origin!
function FlightSim.checkGustOverlap(
	wx: number,
	worldAlt: number,
	wz: number,
	ribbons: { GustDef },
	serverTime: number,
	halfHeight: number?
): number?
	local vHalf = halfHeight or 8.5
	for _, ribbon in ribbons do
		local gx, gy, gz = FlightSim.getGustPosition(ribbon, serverTime)
		local dx = wx - gx
		local dy = worldAlt - gy
		local dz = wz - gz
		local hNorm = (dx * dx + dz * dz) / (ribbon.radius * ribbon.radius)
		local vNorm = (dy * dy) / (vHalf * vHalf)
		if hNorm + vNorm <= 1 then
			return ribbon.id
		end
	end
	return nil
end

function FlightSim.applyPositionDelta(
	state: FlightState,
	dx: number,
	dy: number,
	dz: number,
	config: SimConfig,
	maxAltitude: number
)
	local rightX = -config.WIND_Z
	local rightZ = config.WIND_X
	local dLat = dx * rightX + dz * rightZ
	local dDown = dx * config.WIND_X + dz * config.WIND_Z

	local minAlt = state.launchBaseAltitude + config.MIN_ALTITUDE
	local effMax = math.max(minAlt + 10, maxAltitude)
	state.altitudeY = clampSafe(state.altitudeY + dy, minAlt, effMax)
	local lateralBound = lateralBoundAt(state.altitudeY, config)
	state.lateralX = clampSafe(state.lateralX + dLat, -lateralBound, lateralBound)
	state.downwindDist = math.max(4, state.downwindDist + dDown)
	syncCorridorToRel(state, config)
end

function FlightSim.step(
	state: FlightState,
	input: FlightInput,
	params: FlightParams,
	config: SimConfig,
	dt: number
): ()
	local safeDt = clampSafe(dt, 0, 0.1)
	state.gustTriggered = false
	state.justBursted = false
	state.justBanked = false

	if state.gustCooldownTicks > 0 then
		state.gustCooldownTicks -= 1
	end
	if state.burstCooldownTicks > 0 then
		state.burstCooldownTicks -= 1
	end

	local baseAlt = params.launchBaseAltitude or state.launchBaseAltitude
	state.launchBaseAltitude = baseAlt
	local minAlt = baseAlt + config.MIN_ALTITUDE
	local maxAlt = math.max(minAlt + 10, params.maxAltitude)
	local carryFrac = clampSafe(params.carryFraction, 0, 1)
	local stringLv = math.max(1, params.stringLevel or 1)
	local levelScale = speedScaleForLevel(stringLv, params.windPower)

	if state.mode == "Reeling" then
		local dur = math.max(0.2, state.reelDuration)
		state.reelProgress = math.min(1, state.reelProgress + safeDt / dur)

		local p = state.reelProgress
		local eased = p * p * (3 - 2 * p)
		local targetLat = 0
		local targetAlt = baseAlt + config.LAUNCH_ALTITUDE
		local targetDown = config.DOWNWIND_BASE + config.LAUNCH_ALTITUDE * config.DOWNWIND_SLOPE

		state.lateralX = state.reelStartLat + (targetLat - state.reelStartLat) * eased
		state.altitudeY = state.reelStartAlt + (targetAlt - state.reelStartAlt) * eased
		state.downwindDist = state.reelStartDown + (targetDown - state.reelStartDown) * eased

		local tAlpha = dampAlpha(config.TENSION_RISE_RATE * 1.4, safeDt)
		state.tension += (0.96 - state.tension) * tAlpha
		state.pitch += (math.rad(-26) - state.pitch) * dampAlpha(config.PITCH_SMOOTH_RATE, safeDt)
		state.roll += (0 - state.roll) * dampAlpha(config.BANK_SMOOTH_RATE, safeDt)
		state.yaw += (0 - state.yaw) * dampAlpha(config.BANK_SMOOTH_RATE, safeDt)
		state.atCap = false
		state.wasClimbing = false

		syncCorridorToRel(state, config)

		if state.reelProgress >= 1 then
			state.mode = "Flying"
			state.reelProgress = 0
			state.vLateral = 0
			state.vAlt = 0
			state.vDownwind = 0
			state.justBanked = true
		end
		return
	end

	-- Active flight mode
	local steer = clampSafe(input.steerX, -1, 1)
	local climbing = input.active and input.climbing

	-- Bursty Kheench Pump Trigger:
	-- 1) Pressing/pumping Climb (false -> true) triggers a crisp upward Kheench burst!
	-- 2) Holding Climb continuously also pulses gentle wind-tug bursts every ~1.35s
	--    (stronger/snappier feel in early flight so even hold-only feels bursty and alive!).
	local burstDur = config.BURST_DURATION or 0.42
	local burstCd = config.BURST_COOLDOWN_TICKS or 30
	local burstImpulseBase = (config.BURST_CLIMB_IMPULSE or 36) * (0.35 + 0.65 * levelScale)

	if climbing then
		state.climbHoldTime += safeDt
		local pressedFresh = not state.wasClimbing
		local rhythmicPulse = state.climbHoldTime >= 1.25
		if (pressedFresh or rhythmicPulse) and state.burstCooldownTicks == 0 then
			state.burstTimer = burstDur
			state.burstDurationActive = burstDur
			state.burstCooldownTicks = burstCd
			state.justBursted = true
			if rhythmicPulse then
				state.climbHoldTime = 0
			end
		end
	else
		state.climbHoldTime = 0
	end
	state.wasClimbing = climbing

	-- Compute active Kheench burst velocity (fast punchy peak, crisp decay)
	local burstBoost = 0
	if state.burstTimer > 0 then
		local denom = math.max(0.05, state.burstDurationActive)
		local bFrac = clampSafe(state.burstTimer / denom, 0, 1)
		-- Cubic-ish sharp initial kick that eases out cleanly
		burstBoost = burstImpulseBase * (bFrac * math.sqrt(bFrac))
		state.burstTimer = math.max(0, state.burstTimer - safeDt)
	end

	-- Gust hoop timer decay (scaled by progression so OP players feel insane hoop launches!)
	local gustBoost = 0
	if state.gustTimer > 0 then
		local gustFrac = clampSafe(state.gustTimer / math.max(0.01, config.GUST_DURATION), 0, 1)
		gustBoost = (config.GUST_CLIMB_BONUS * levelScale) * math.sqrt(gustFrac)
		state.gustTimer = math.max(0, state.gustTimer - safeDt)
	end

	-- Weight slowdown (<=15% PvE, <=25% PvP)
	local maxSlowdown = if params.isPvP
		then config.CARRY_SLOWDOWN_PVP
		else config.CARRY_SLOWDOWN_PVE
	local climbMult = 1 - carryFrac * maxSlowdown

	-- Scaled steady climb speed (Lv1 starts slow; higher levels scale dramatically!)
	local scaledClimbSpeed = config.CLIMB_SPEED * levelScale
	local scaledDriftSpeed = config.DRIFT_DESCENT_SPEED * (1 + (levelScale - 1) * 0.25)

	local targetVAlt: number
	local vAltRate: number
	if climbing then
		targetVAlt = (scaledClimbSpeed + burstBoost) * climbMult + gustBoost
		vAltRate = if state.burstTimer > 0
			then config.VERTICAL_ACCEL_CLIMB * 1.85
			else config.VERTICAL_ACCEL_CLIMB
	else
		-- Allow takeoff/residual burst to carry slightly even if player hasn't clicked yet
		targetVAlt = -scaledDriftSpeed + burstBoost * 0.65 + gustBoost * 0.7
		vAltRate = config.VERTICAL_ACCEL_DRIFT
	end

	-- Soft elastic cushion approaching altitude cap
	local distToCap = maxAlt - state.altitudeY
	if targetVAlt > 0 and distToCap < config.CAP_SOFT_ZONE then
		local capScale = clampSafe(distToCap / math.max(1, config.CAP_SOFT_ZONE), 0, 1)
		targetVAlt *= capScale
	end

	state.vAlt += (targetVAlt - state.vAlt) * dampAlpha(vAltRate, safeDt)
	state.altitudeY = clampSafe(state.altitudeY + state.vAlt * safeDt, minAlt, maxAlt)
	if
		(state.altitudeY <= minAlt and state.vAlt < 0)
		or (state.altitudeY >= maxAlt and state.vAlt > 0)
	then
		state.vAlt = 0
	end
	state.atCap = (maxAlt - state.altitudeY) <= 1.5

	-- Lateral steering (scales moderately with level so OP carving stays nimble)
	local lateralBound = lateralBoundAt(state.altitudeY, config)
	local scaledLateralMax = config.LATERAL_MAX_SPEED * math.min(2.6, 1 + (levelScale - 1) * 0.14)
	local targetVLat = steer * scaledLateralMax * (if climbing then 1.0 else 0.92)
	local latRate = if climbing then config.LATERAL_ACCEL_CLIMB else config.LATERAL_ACCEL_DRIFT
	state.vLateral += (targetVLat - state.vLateral) * dampAlpha(latRate, safeDt)

	local nextLat = state.lateralX + state.vLateral * safeDt
	if nextLat > lateralBound then
		nextLat = lateralBound
		if state.vLateral > 0 then
			state.vLateral = 0
		end
	elseif nextLat < -lateralBound then
		nextLat = -lateralBound
		if state.vLateral < 0 then
			state.vLateral = 0
		end
	end
	state.lateralX = nextLat

	-- Downwind distance tracks relative altitude above launch deck + slack drift on glide
	local relAlt = math.max(0, state.altitudeY - baseAlt)
	local slackOffset = if climbing then 0 else config.DOWNWIND_SLACK_OFFSET
	local targetDownwind = config.DOWNWIND_BASE + relAlt * config.DOWNWIND_SLOPE + slackOffset
	local downAlpha = dampAlpha(config.DOWNWIND_SPRING_RATE, safeDt)
	local prevDown = state.downwindDist
	state.downwindDist += (targetDownwind - state.downwindDist) * downAlpha
	state.vDownwind = if safeDt > 0 then (state.downwindDist - prevDown) / safeDt else 0

	-- Tension dynamics: spikes sharply on Kheench burst & CLIMB, relaxes cleanly on GLIDE
	local targetTension: number
	local tensionRate: number
	if climbing then
		local burstTension = if state.burstTimer > 0 then 0.14 else 0
		targetTension = clampSafe(
			0.74
				+ burstTension
				+ carryFrac * 0.16
				+ (if state.atCap then config.TENSION_CAP_BONUS else 0),
			0,
			1
		)
		tensionRate = config.TENSION_RISE_RATE
	else
		targetTension = clampSafe(config.TENSION_MIN_GLIDE + carryFrac * 0.14, 0, 1)
		tensionRate = config.TENSION_FALL_RATE
	end
	state.tension += (targetTension - state.tension) * dampAlpha(tensionRate, safeDt)

	-- Visual attitude: crisp banking into carves, snappy pitch-up on bursts & gusts
	local latNorm = clampSafe(state.vLateral / math.max(1, scaledLateralMax), -1, 1)
	local targetRoll = -latNorm * config.BANK_MAX_RAD
	local targetYaw = -latNorm * config.YAW_TURN_RAD
	local targetPitch = if climbing then config.PITCH_CLIMB_RAD else config.PITCH_DRIFT_RAD
	if state.burstTimer > 0 then
		targetPitch += math.rad(11)
	end
	if state.gustTimer > 0 then
		targetPitch += math.rad(10)
	end

	local bankAlpha = dampAlpha(config.BANK_SMOOTH_RATE, safeDt)
	local pitchAlpha = dampAlpha(config.PITCH_SMOOTH_RATE, safeDt)
	state.roll += (targetRoll - state.roll) * bankAlpha
	state.yaw += (targetYaw - state.yaw) * bankAlpha
	state.pitch += (targetPitch - state.pitch) * pitchAlpha

	syncCorridorToRel(state, config)
end

function FlightSim.computeBeamCurve(
	p0x: number,
	p0y: number,
	p0z: number,
	p3x: number,
	p3y: number,
	p3z: number,
	tension: number,
	carryFraction: number,
	config: SimConfig
): BeamCurve
	local dx = p3x - p0x
	local dy = p3y - p0y
	local dz = p3z - p0z
	local len = math.sqrt(dx * dx + dy * dy + dz * dz)
	if len < 0.001 then
		return {
			a0x = 0,
			a0y = 1,
			a0z = 0,
			a1x = 0,
			a1y = 1,
			a1z = 0,
			curve0 = 0,
			curve1 = 0,
			p1x = p0x,
			p1y = p0y,
			p1z = p0z,
			p2x = p3x,
			p2y = p3y,
			p2z = p3z,
		}
	end

	local ux = dx / len
	local uy = dy / len
	local uz = dz / len

	local tClamped = clampSafe(tension, 0, 1)
	local cClamped = clampSafe(carryFraction, 0, 1)
	local droop = config.BEAM_MIN_DROOP
		+ (1 - tClamped) * config.BEAM_SAG_SLACK
		+ cClamped * config.BEAM_SAG_CARRY

	local a0x = ux
	local a0y = uy - droop
	local a0z = uz
	local a0Len = math.sqrt(a0x * a0x + a0y * a0y + a0z * a0z)
	if a0Len > 1e-5 then
		a0x /= a0Len
		a0y /= a0Len
		a0z /= a0Len
	end

	local a1x = ux
	local a1y = uy + droop
	local a1z = uz
	local a1Len = math.sqrt(a1x * a1x + a1y * a1y + a1z * a1z)
	if a1Len > 1e-5 then
		a1x /= a1Len
		a1y /= a1Len
		a1z /= a1Len
	end

	local curve = len * config.BEAM_CURVE_RATIO
	local p1x = p0x + a0x * curve
	local p1y = p0y + a0y * curve
	local p1z = p0z + a0z * curve
	local p2x = p3x - a1x * curve
	local p2y = p3y - a1y * curve
	local p2z = p3z - a1z * curve

	return {
		a0x = a0x,
		a0y = a0y,
		a0z = a0z,
		a1x = a1x,
		a1y = a1y,
		a1z = a1z,
		curve0 = curve,
		curve1 = curve,
		p1x = p1x,
		p1y = p1y,
		p1z = p1z,
		p2x = p2x,
		p2y = p2y,
		p2z = p2z,
	}
end

function FlightSim.evalBezier(
	p0x: number,
	p0y: number,
	p0z: number,
	p1x: number,
	p1y: number,
	p1z: number,
	p2x: number,
	p2y: number,
	p2z: number,
	p3x: number,
	p3y: number,
	p3z: number,
	t: number
): (number, number, number)
	local u = clampSafe(t, 0, 1)
	local omt = 1 - u
	local omt2 = omt * omt
	local omt3 = omt2 * omt
	local u2 = u * u
	local u3 = u2 * u

	local x = omt3 * p0x + 3 * omt2 * u * p1x + 3 * omt * u2 * p2x + u3 * p3x
	local y = omt3 * p0y + 3 * omt2 * u * p1y + 3 * omt * u2 * p2y + u3 * p3y
	local z = omt3 * p0z + 3 * omt2 * u * p1z + 3 * omt * u2 * p2z + u3 * p3z
	return x, y, z
end

function FlightSim.seqNewer(a: number, b: number): boolean
	if a == b then
		return false
	end
	return ((a - b) % 65536) < 32768
end

function FlightSim.quantizePos(studs: number, scale: number): number
	local scaled = math.round(studs * scale)
	return clampSafe(scaled, -32767, 32767)
end

function FlightSim.dequantizePos(q: number, scale: number): number
	return q / scale
end

function FlightSim.quantizeAngle(rad: number): number
	local norm = clampSafe(rad / math.pi, -1, 1)
	return clampSafe(math.round(norm * 127), -127, 127)
end

function FlightSim.dequantizeAngle(q: number): number
	return (q / 127) * math.pi
end

function FlightSim.quantizeTension(t: number): number
	return clampSafe(math.round(clampSafe(t, 0, 1) * 255), 0, 255)
end

function FlightSim.dequantizeTension(q: number): number
	return clampSafe(q / 255, 0, 1)
end

return table.freeze(FlightSim)
