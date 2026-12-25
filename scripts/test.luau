--!strict
-- Lune unit-test runner for pure shared Luau modules (FlightSim, FlightConfig, WorldLayout, PetCatalog).
-- Run locally or in CI with: lune run scripts/test.luau

local fs = require("@lune/fs")
local process = require("@lune/process")

local passed = 0
local failed = 0

local function test(name: string, fn: () -> ())
	local ok, err = pcall(fn)
	if ok then
		passed += 1
		print(`  PASS  {name}`)
	else
		failed += 1
		print(`  FAIL  {name}: {err}`)
	end
end

local function assertNear(actual: number, expected: number, eps: number, label: string)
	if math.abs(actual - expected) > eps then
		error(`{label}: expected {expected} +- {eps}, got {actual}`)
	end
end

print("[flyakite] Running Lune checks...")

test("repo uses LF line endings in src/ (no CRLF)", function()
	local function scan(dir: string)
		for _, entry in fs.readDir(dir) do
			local full = `{dir}/{entry}`
			if fs.isDir(full) then
				scan(full)
			elseif string.sub(entry, -5) == ".luau" then
				local content = fs.readFile(full)
				assert(string.find(content, "\r", 1, true) == nil, `CRLF found in {full}`)
			end
		end
	end
	scan("src")
end)

test("src/shared/Types.luau loads cleanly", function()
	local typesMod = require("../src/shared/Types")
	assert(typeof(typesMod) == "table", "Types.luau must return a table")
end)

local FlightConfig = require("../src/shared/Config/FlightConfig")
local FlightSim = require("../src/shared/FlightSim")
local PetCatalog = require("../src/shared/Config/PetCatalog")
local WorldLayout = require("../src/shared/WorldLayout")

test("FlightConfig widely-spaced world altitudes and PvP threshold match", function()
	assert(FlightConfig.maxAltitudeForStringLevel(1) == 450, "Lv1 must be 450")
	assert(FlightConfig.maxAltitudeForStringLevel(3) == 1350, "Lv3 must be 1350")
	assert(FlightConfig.maxAltitudeForStringLevel(7) == 2850, "Lv7 must be 2850")
	assert(FlightConfig.maxAltitudeForStringLevel(15) == 5000, "Lv15 must be 5000")
	assert(FlightConfig.maxAltitudeForStringLevel(25) == 8000, "Lv25 must be 8000")
	assert(FlightConfig.maxAltitudeForStringLevel(40) == 12000, "Lv40 must be 12000")
	assert(FlightConfig.getLayerForAltitude(100).isPvP == false, "Sky Harbor is PvE")
	assert(FlightConfig.getLayerForAltitude(900).isPvP == false, "Breeze Meadow is PvE")
	assert(FlightConfig.getLayerForAltitude(1350).isPvP == true, "Cloud Sanctuary is PvP")
	assert(FlightConfig.isWorldUnlockedInMask(1, 1) == true, "World 1 unlocked by default")
	assert(FlightConfig.isWorldUnlockedInMask(1, 2) == false, "World 2 locked at mask 1")
	local mask2 = FlightConfig.unlockWorldInMask(1, 2)
	assert(FlightConfig.isWorldUnlockedInMask(mask2, 2) == true, "World 2 unlocked after mask update")
end)

test("FlightSim bursty climb starts punchy and scales dramatically with stringLevel", function()
	local cfg = FlightConfig.DEFAULTS

	-- Measure Lv1 bursty start vs steady speed
	local sLv1 = FlightSim.createState(cfg)
	local pLv1 = { maxAltitude = 450, carryFraction = 0, isPvP = false, reelLevel = 1, stringLevel = 1 }
	local climbIn = { steerX = 0, climbing = true, active = true }
	local peakLv1VAlt = 0
	for _ = 1, 120 do
		FlightSim.step(sLv1, climbIn, pLv1, cfg, cfg.FIXED_DT)
		if sLv1.vAlt > peakLv1VAlt then
			peakLv1VAlt = sLv1.vAlt
		end
	end
	assert(peakLv1VAlt > cfg.CLIMB_SPEED * 1.4, `expected punchy burst above steady climb, got peak={peakLv1VAlt}`)

	-- Measure progression scaling: Lv15 climbs vastly faster than Lv1
	local sLow = FlightSim.createState(cfg)
	local sHigh = FlightSim.createState(cfg)
	local pLow = { maxAltitude = 8000, carryFraction = 0, isPvP = false, reelLevel = 1, stringLevel = 1 }
	local pHigh = { maxAltitude = 8000, carryFraction = 0, isPvP = false, reelLevel = 1, stringLevel = 15 }
	for _ = 1, 180 do
		FlightSim.step(sLow, climbIn, pLow, cfg, cfg.FIXED_DT)
		FlightSim.step(sHigh, climbIn, pHigh, cfg, cfg.FIXED_DT)
	end
	local lowGain = sLow.altitudeY - cfg.LAUNCH_ALTITUDE
	local highGain = sHigh.altitudeY - cfg.LAUNCH_ALTITUDE
	assert(highGain > lowGain * 4.0, `OP Lv15 should climb >4x faster than Lv1: low={lowGain}, high={highGain}`)

	-- Measure Wind Power treadmill training bonus: +12m cap & faster climb
	assert(
		FlightConfig.maxAltitudeForStringLevel(1, 10) == 450 + 120,
		"10 WindPower should add +120m max altitude"
	)
	local sTrained = FlightSim.createState(cfg)
	local pTrained = {
		maxAltitude = 8000,
		carryFraction = 0,
		isPvP = false,
		reelLevel = 1,
		stringLevel = 1,
		windPower = 20,
	}
	for _ = 1, 180 do
		FlightSim.step(sTrained, climbIn, pTrained, cfg, cfg.FIXED_DT)
	end
	local trainedGain = sTrained.altitudeY - cfg.LAUNCH_ALTITUDE
	assert(trainedGain > lowGain * 1.35, `WindPower training should boost climb gain: low={lowGain}, trained={trainedGain}`)
end)

test("FlightSim CLIMB climbs and clamps cleanly at maxAltitude", function()
	local cfg = FlightConfig.DEFAULTS
	local state = FlightSim.createState(cfg)
	local input = { steerX = 0, climbing = true, active = true }
	local params = { maxAltitude = 450, carryFraction = 0, isPvP = false, reelLevel = 1, stringLevel = 2 }

	for _ = 1, 900 do
		FlightSim.step(state, input, params, cfg, cfg.FIXED_DT)
	end

	assert(state.altitudeY <= 450, `exceeded maxAltitude: {state.altitudeY}`)
	assert(state.altitudeY >= 447, `failed to reach cap: {state.altitudeY}`)
	assert(state.atCap == true, "expected atCap=true near ceiling")
	assert(state.tension > 0.85, `expected high tension on CLIMB, got {state.tension}`)
end)

test("FlightSim GLIDE relaxes tension, drifts gently, and never drops below MIN_ALTITUDE", function()
	local cfg = FlightConfig.DEFAULTS
	local state = FlightSim.createState(cfg)
	state.altitudeY = 120
	state.burstTimer = 0
	state.tension = 0.9
	local input = { steerX = 0, climbing = false, active = true }
	local params = { maxAltitude = 450, carryFraction = 0, isPvP = false, reelLevel = 1, stringLevel = 1 }

	for _ = 1, 1200 do
		FlightSim.step(state, input, params, cfg, cfg.FIXED_DT)
	end

	assert(state.altitudeY >= cfg.MIN_ALTITUDE, `dropped below MIN_ALTITUDE: {state.altitudeY}`)
	assert(state.tension < 0.25, `tension failed to relax on GLIDE: {state.tension}`)
end)

test("FlightSim World Portal launchBaseAltitude boosts start and reels back to island deck", function()
	local cfg = FlightConfig.DEFAULTS
	local baseAlt = 1350 -- Cloud Sanctuary portal launch!
	local state = FlightSim.createState(cfg, baseAlt)
	assertNear(state.altitudeY, baseAlt + cfg.LAUNCH_ALTITUDE, 0.01, "portal start altitude")
	assertNear(state.ry, cfg.LAUNCH_ALTITUDE, 0.01, "portal relative ry")

	local params = {
		maxAltitude = 2850,
		carryFraction = 0.5,
		isPvP = true,
		reelLevel = 2,
		stringLevel = 7,
		launchBaseAltitude = baseAlt,
	}
	local climbIn = { steerX = 0, climbing = true, active = true }
	for _ = 1, 180 do
		FlightSim.step(state, climbIn, params, cfg, cfg.FIXED_DT)
	end
	assert(state.altitudeY > baseAlt + 200, `portal flight should climb high above 1350m, got {state.altitudeY}`)

	assert(FlightSim.startReel(state, params, cfg) == true, "portal reel should start")
	local banked = false
	for _ = 1, 400 do
		FlightSim.step(state, climbIn, params, cfg, cfg.FIXED_DT)
		if state.justBanked then
			banked = true
			break
		end
	end
	assert(banked, "portal reel should complete")
	assertNear(state.altitudeY, baseAlt + cfg.LAUNCH_ALTITUDE, 0.5, "post-reel portal altitude")
	assertNear(state.ry, cfg.LAUNCH_ALTITUDE, 0.5, "post-reel portal relative ry")
end)

test("FlightSim carry weight slows climb <=15% PvE and <=25% PvP", function()
	local cfg = FlightConfig.DEFAULTS
	local input = { steerX = 0, climbing = true, active = true }

	local function runClimb(carry: number, isPvP: boolean): number
		local s = FlightSim.createState(cfg)
		local p = { maxAltitude = 5000, carryFraction = carry, isPvP = isPvP, reelLevel = 1, stringLevel = 5 }
		for _ = 1, 180 do
			FlightSim.step(s, input, p, cfg, cfg.FIXED_DT)
		end
		return s.altitudeY - cfg.LAUNCH_ALTITUDE
	end

	local emptyGain = runClimb(0, false)
	local pveFullGain = runClimb(1, false)
	local pvpFullGain = runClimb(1, true)

	local pveRatio = 1 - (pveFullGain / emptyGain)
	local pvpRatio = 1 - (pvpFullGain / emptyGain)
	assert(pveRatio > 0.10 and pveRatio <= 0.16, `PvE slowdown out of spec: {pveRatio}`)
	assert(pvpRatio > 0.20 and pvpRatio <= 0.26, `PvP slowdown out of spec: {pvpRatio}`)
end)

test("FlightSim NaN/Inf inputs and large dt spikes never destabilize state", function()
	local cfg = FlightConfig.DEFAULTS
	local state = FlightSim.createState(cfg)
	local badInput = { steerX = 0 / 0, climbing = true, active = true }
	local params = { maxAltitude = 1350, carryFraction = 0 / 0, isPvP = false, reelLevel = 1, stringLevel = 3 }

	for _ = 1, 30 do
		FlightSim.step(state, badInput, params, cfg, 2.5)
	end

	assert(state.rx == state.rx and state.ry == state.ry and state.rz == state.rz, "NaN in position")
	assert(state.tension == state.tension and state.tension >= 0 and state.tension <= 1, "bad tension")
	assert(state.altitudeY >= cfg.MIN_ALTITUDE and state.altitudeY <= 1350, "out of bounds altitude")
end)

test("FlightSim computeBeamCurve sags downward and matches evalBezier", function()
	local cfg = FlightConfig.DEFAULTS
	local taut = FlightSim.computeBeamCurve(0, 0, 0, 0, 100, -100, 1.0, 0, cfg)
	local slack = FlightSim.computeBeamCurve(0, 0, 0, 0, 100, -100, 0.1, 1.0, cfg)

	local _, yTaut, _ = FlightSim.evalBezier(
		0, 0, 0,
		taut.p1x, taut.p1y, taut.p1z,
		taut.p2x, taut.p2y, taut.p2z,
		0, 100, -100,
		0.5
	)
	local _, ySlack, _ = FlightSim.evalBezier(
		0, 0, 0,
		slack.p1x, slack.p1y, slack.p1z,
		slack.p2x, slack.p2y, slack.p2z,
		0, 100, -100,
		0.5
	)
	assert(yTaut < 50, `taut string should still have subtle droop, got y={yTaut}`)
	assert(ySlack < yTaut - 5, `slack+carry string should sag much deeper: slack={ySlack}, taut={yTaut}`)
end)

test("FlightSim seqNewer wraparound and quantizePos covers 8000m+ cleanly", function()
	assert(FlightSim.seqNewer(1, 0) == true, "1 > 0")
	assert(FlightSim.seqNewer(0, 65535) == true, "0 wraps past 65535")
	assert(FlightSim.seqNewer(65535, 0) == false, "65535 older than 0")
	assert(FlightSim.seqNewer(10, 10) == false, "equal seq not newer")

	assert(FlightSim.quantizePos(99999, 2) == 32767, "positive overflow must clamp")
	assert(FlightSim.quantizePos(-99999, 2) == -32767, "negative overflow must clamp")
	assertNear(
		FlightSim.dequantizePos(FlightSim.quantizePos(8250.5, 2), 2),
		8250.5,
		0.01,
		"8250.5 roundtrip"
	)
end)

test("WorldLayout maintains strict corridor clearance and biome bands from 0m to 8000m", function()
	for alt = 0, 8000, 200 do
		local b = WorldLayout.getBounds(alt)
		assert(b.flankClearX >= 76, `flank too close at alt={alt}: {b.flankClearX}`)
		assert(b.backdropZ <= b.maxForwardZ - 90, `backdrop too close at alt={alt}`)
		assert(b.distantZ <= b.backdropZ - 140, `distant peaks too close at alt={alt}`)
	end
	assert(WorldLayout.getBiomeAtAltitude(100) == "Rooftops", "100m is Rooftops")
	assert(WorldLayout.getBiomeAtAltitude(600) == "Breeze", "600m is Breeze")
	assert(WorldLayout.getBiomeAtAltitude(1600) == "CloudSea", "1600m is CloudSea")
	assert(WorldLayout.getBiomeAtAltitude(3200) == "StormFront", "3200m is StormFront")
	assert(WorldLayout.getBiomeAtAltitude(5500) == "Aurora", "5500m is Aurora")
	assert(#WorldLayout.WORLD_ISLANDS == 5, "5 worlds defined")
	local px, _, _, _ = WorldLayout.getPenTransform(1)
	local pxEast, _, _, _ = WorldLayout.getPenTransform(5)
	assert(px < 0 and pxEast > 0, "pens split cleanly across West and East wings")
end)

test("PetCatalog defines all 15 Sculta species across 5 worlds and computes income/mutation rolls", function()
	assert(#PetCatalog.SPECIES == 15, `expected 15 species, got {#PetCatalog.SPECIES}`)
	local prevIncome = 0
	local prevBonus = 0
	for i, sp in PetCatalog.SPECIES do
		assert(sp.index == i, `species {sp.id} index mismatch: {sp.index} vs {i}`)
		assert(
			sp.model == sp.id,
			`species {sp.id} must use its own Sculta model (got "{sp.model}", zero placeholder reuse)`
		)
		assert(
			sp.incomePerSec > prevIncome,
			`species {sp.id} incomePerSec must increase strictly ({sp.incomePerSec} <= {prevIncome})`
		)
		assert(
			sp.reelBonus > prevBonus,
			`species {sp.id} reelBonus must increase strictly ({sp.reelBonus} <= {prevBonus})`
		)
		prevIncome = sp.incomePerSec
		prevBonus = sp.reelBonus
	end
	for worldIdx = 1, 5 do
		local list = PetCatalog.speciesIndicesForWorld(worldIdx)
		assert(#list == 3, `world {worldIdx} should have exactly 3 species, got {#list}`)
		assert(
			PetCatalog.getByIndex(list[1]).rarity == "Common",
			`world {worldIdx} tier 1 must be Common`
		)
		assert(
			PetCatalog.getByIndex(list[2]).rarity == "Uncommon",
			`world {worldIdx} tier 2 must be Uncommon`
		)
		assert(
			PetCatalog.getByIndex(list[3]).rarity == "Rare",
			`world {worldIdx} tier 3 must be Rare`
		)
	end
	local normInc = PetCatalog.computeIncome(1, 1, 1.0)
	local goldBigInc = PetCatalog.computeIncome(1, 2, 2.0)
	assert(goldBigInc == normInc * 4, `Gold 2x size should be 4x income: {normInc} vs {goldBigInc}`)
	assert(PetCatalog.rollMutationIndex(0.0) == 1, "low roll is Normal")
	assert(PetCatalog.rollMutationIndex(0.9999) == 5, "top roll is Aurora")
end)

print(`[flyakite] Results: {passed} passed, {failed} failed`)
if failed > 0 then
	process.exit(1)
end
