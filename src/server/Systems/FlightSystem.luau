--!strict
-- Authoritative server kite flight simulation. Players start ON FOOT in the Lobby and
-- launch manually from a Kite Launch Pad (Lobby or a World Sky Island for an altitude
-- boost). Only flying records are simulated and broadcast in 15 Hz Blink snapshots.

local PhysicsService = game:GetService("PhysicsService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local FlightConfig = require(Shared.Config.FlightConfig)
local FlightSim = require(Shared.FlightSim)
local FlightTuning = require(Shared.FlightTuning)
local WorldLayout = require(Shared.WorldLayout)
local NetServer = require(script.Parent.Parent.Generated.NetServer)
local PenSystem = require(script.Parent.PenSystem)

local MAX_SLOTS = 32
local REEL_REQUEST_COOLDOWN = 0.5
local LAUNCH_COOLDOWN = 0.75
local ALT_REPORT_INTERVAL = 0.25
-- Boosted launches always get some headroom above the deck, even on a low-level string.
local BOOST_LAUNCH_HEADROOM = 150
local DEBUG_CASH_AMOUNT = 5000
local INPUT_FLAGS_MASK = bit32.bor(FlightConfig.FLAG_INPUT_CLIMB, FlightConfig.FLAG_INPUT_ACTIVE)

type PlayerFlightRecord = {
	player: Player,
	slotId: number,
	gen: number,
	resetEpoch: number,
	gustEpoch: number,
	reelEpoch: number,
	anchorPos: Vector3,
	state: FlightSim.FlightState,
	lastInput: FlightSim.FlightInput,
	lastInputSeq: number,
	lastSimulatedSeq: number,
	ticksSinceInput: number,
	hasReceivedInput: boolean,
	lastInputTime: number,
	lastReelRequestTime: number,
	lastLaunchTime: number,
	lastAltReportTime: number,
	movementLocked: boolean,
	isFlying: boolean,
	launchWorld: number,
	launchBaseAltitude: number,
}

type SlotAssignmentNet = {
	slotId: number,
	gen: number,
	resetEpoch: number,
	isFlying: number,
	launchWorld: number,
	userId: number,
	anchorX: number,
	anchorY: number,
	anchorZ: number,
	baseAlt: number,
}

local records: { [Player]: PlayerFlightRecord } = {}
local slotUsed: { [number]: boolean } = {}
local slotGenerations: { [number]: number } = {}

local simAccumulator = 0
local netAccumulator = 0
local serverSnapSeq = 0

local FlightSystem = {}

local function setupPlayerCollisionGroup()
	local ok, err = pcall(function()
		if not PhysicsService:IsCollisionGroupRegistered("Players") then
			PhysicsService:RegisterCollisionGroup("Players")
		end
		PhysicsService:CollisionGroupSetCollidable("Players", "Players", false)
	end)
	if not ok then
		warn(`[FlightSystem] CollisionGroup setup note: {err}`)
	end
end

local function assignCharacterCollisionGroup(character: Model)
	for _, desc in character:GetDescendants() do
		if desc:IsA("BasePart") then
			desc.CollisionGroup = "Players"
		end
	end
	character.DescendantAdded:Connect(function(desc: Instance)
		if desc:IsA("BasePart") then
			desc.CollisionGroup = "Players"
		end
	end)
end

local function allocateSlot(): (number?, number)
	for id = 1, MAX_SLOTS do
		if not slotUsed[id] then
			slotUsed[id] = true
			local nextGen = ((slotGenerations[id] or 0) + 1) % 256
			slotGenerations[id] = nextGen
			return id, nextGen
		end
	end
	return nil, 0
end

local function releaseSlot(slotId: number)
	slotUsed[slotId] = nil
end

local function buildAssignmentList(): { SlotAssignmentNet }
	local list: { SlotAssignmentNet } = {}
	for _, rec in records do
		table.insert(list, {
			slotId = rec.slotId,
			gen = rec.gen,
			resetEpoch = rec.resetEpoch,
			isFlying = if rec.isFlying then 1 else 0,
			launchWorld = math.clamp(rec.launchWorld, 1, 5),
			userId = rec.player.UserId,
			anchorX = rec.anchorPos.X,
			anchorY = rec.anchorPos.Y,
			anchorZ = rec.anchorPos.Z,
			baseAlt = rec.launchBaseAltitude,
		})
	end
	return list
end

local function broadcastAssignments()
	NetServer.SlotAssignments.fireAll(buildAssignmentList())
end

local function lockCharacterMovement(character: Model, locked: boolean)
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if not humanoid then
		return
	end
	if locked then
		humanoid.WalkSpeed = 0
		humanoid.JumpPower = 0
		humanoid.JumpHeight = 0
	else
		humanoid.WalkSpeed = 16
		humanoid.JumpPower = 50
		humanoid.JumpHeight = 7.2
	end
end

local function captureAnchorFromCharacter(character: Model): Vector3
	local hrp = character:FindFirstChild("HumanoidRootPart")
	if hrp and hrp:IsA("BasePart") then
		return hrp.Position + Vector3.new(0, 1.5, 0)
	end
	return Vector3.new(0, 6, 0)
end

local function lobbySpawnCFrame(): CFrame
	local s = WorldLayout.LOBBY_SPAWN
	local pos = Vector3.new(s.x, s.y, s.z)
	-- Face North (-Z) toward the Kite Launch Plaza.
	return CFrame.lookAt(pos, pos + Vector3.new(0, 0, -1))
end

local function stringLevelOf(player: Player): number
	local data = PenSystem.getPlayerData(player)
	return if data then data.stringLevel else 1
end

local function windPowerOf(player: Player): number
	local data = PenSystem.getPlayerData(player)
	return if data then data.windPower else 0
end

local function reelLevelOf(player: Player): number
	local data = PenSystem.getPlayerData(player)
	return if data then data.reelLevel else 1
end

local function carryFractionOf(player: Player): number
	local data = PenSystem.getPlayerData(player)
	if not data then
		return 0
	end
	return #data.carriedPets / math.max(1, PenSystem.getCarryCap(player))
end

local function maxAltitudeFor(rec: PlayerFlightRecord): number
	local data = PenSystem.getPlayerData(rec.player)
	local stringLevel = if data then data.stringLevel else 1
	local windPower = if data then data.windPower else 0
	local stringMax = FlightConfig.maxAltitudeForStringLevel(stringLevel, windPower)
	return math.max(stringMax, rec.launchBaseAltitude + BOOST_LAUNCH_HEADROOM)
end

local function buildParams(rec: PlayerFlightRecord): FlightSim.FlightParams
	return {
		maxAltitude = maxAltitudeFor(rec),
		carryFraction = carryFractionOf(rec.player),
		isPvP = rec.state.altitudeY >= FlightConfig.PVP_ALTITUDE,
		reelLevel = reelLevelOf(rec.player),
		stringLevel = stringLevelOf(rec.player),
		windPower = windPowerOf(rec.player),
		launchBaseAltitude = rec.launchBaseAltitude,
	}
end

local function syncFlightAttributes(rec: PlayerFlightRecord)
	rec.player:SetAttribute("LaunchWorld", rec.launchWorld)
	rec.player:SetAttribute("LaunchBaseAltitude", rec.launchBaseAltitude)
	rec.player:SetAttribute("MaxAltitude", maxAltitudeFor(rec))
end

-- ---------------------------------------------------------------------------
-- Launch & exit API
-- ---------------------------------------------------------------------------

function FlightSystem.isFlying(player: Player): boolean
	local rec = records[player]
	return rec ~= nil and rec.isFlying
end

function FlightSystem.launchPlayer(player: Player, worldIndex: number, anchorPos: Vector3): boolean
	local rec = records[player]
	if not rec or rec.isFlying then
		return false
	end
	local now = os.clock()
	if now - rec.lastLaunchTime < LAUNCH_COOLDOWN then
		return false
	end

	local world = math.clamp(math.floor(worldIndex), 1, #WorldLayout.WORLD_ISLANDS)
	if not PenSystem.isWorldUnlocked(player, world) then
		return false
	end

	local character = player.Character
	local humanoid = if character then character:FindFirstChildOfClass("Humanoid") else nil
	if not character or not humanoid or humanoid.Health <= 0 then
		return false
	end
	rec.lastLaunchTime = now

	-- Stand the player cleanly on the pad, facing downwind (-Z).
	local standPos = anchorPos + Vector3.new(0, 3, 0)
	character:PivotTo(CFrame.lookAt(standPos, standPos + Vector3.new(0, 0, -1)))
	local hrp = character:FindFirstChild("HumanoidRootPart")
	if hrp and hrp:IsA("BasePart") then
		hrp.AssemblyLinearVelocity = Vector3.zero
	end

	local cfg = FlightTuning.get()
	rec.isFlying = true
	rec.movementLocked = true
	lockCharacterMovement(character, true)
	rec.launchWorld = world
	rec.launchBaseAltitude = WorldLayout.getWorldIsland(world).altitude
	rec.anchorPos = anchorPos + Vector3.new(0, 1.5, 0)
	rec.state = FlightSim.createState(cfg, rec.launchBaseAltitude)
	rec.resetEpoch = (rec.resetEpoch + 1) % 256
	rec.lastInput = { steerX = 0, climbing = false, active = true }
	rec.hasReceivedInput = false
	rec.lastInputTime = now
	rec.lastAltReportTime = 0

	PenSystem.setCurrentWorld(player, world)
	PenSystem.setFlyingFlag(player, true)
	syncFlightAttributes(rec)
	broadcastAssignments()
	return true
end

function FlightSystem.exitFlight(player: Player, _banked: boolean)
	local rec = records[player]
	if not rec or not rec.isFlying then
		return
	end
	rec.isFlying = false
	rec.movementLocked = false
	rec.lastLaunchTime = os.clock()
	if player.Character then
		lockCharacterMovement(player.Character, false)
	end
	PenSystem.setFlyingFlag(player, false)
	broadcastAssignments()
end

-- ---------------------------------------------------------------------------
-- Player lifecycle
-- ---------------------------------------------------------------------------

local function onCharacterAdded(player: Player, character: Model)
	assignCharacterCollisionGroup(character)

	local hrp = character:WaitForChild("HumanoidRootPart", 5)
	if not hrp or not player.Parent then
		return
	end

	local rec = records[player]
	if not rec then
		return
	end

	-- Fresh spawn: on foot in the Lobby Spawn Plaza, free to walk.
	local wasFlying = rec.isFlying
	rec.isFlying = false
	rec.movementLocked = false
	rec.launchWorld = 1
	rec.launchBaseAltitude = 0
	rec.anchorPos = captureAnchorFromCharacter(character)
	rec.state = FlightSim.createState(FlightTuning.get(), 0)
	rec.resetEpoch = (rec.resetEpoch + 1) % 256

	character:PivotTo(lobbySpawnCFrame())
	lockCharacterMovement(character, false)

	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if humanoid then
		humanoid.Died:Connect(function()
			if records[player] == rec and rec.isFlying then
				FlightSystem.exitFlight(player, false)
			end
		end)
	end

	if wasFlying then
		PenSystem.setFlyingFlag(player, false)
	end
	PenSystem.setCurrentWorld(player, 1)
	syncFlightAttributes(rec)
	broadcastAssignments()
end

local function onPlayerAdded(player: Player)
	if records[player] then
		return
	end
	local slotId, gen = allocateSlot()
	if not slotId then
		warn(`[FlightSystem] No free kite slots for {player.Name}`)
		return
	end

	local cfg = FlightTuning.get()
	local rec: PlayerFlightRecord = {
		player = player,
		slotId = slotId,
		gen = gen,
		resetEpoch = 0,
		gustEpoch = 0,
		reelEpoch = 0,
		anchorPos = Vector3.new(0, 4, 0),
		state = FlightSim.createState(cfg, 0),
		lastInput = { steerX = 0, climbing = false, active = true },
		lastInputSeq = 0,
		lastSimulatedSeq = 0,
		ticksSinceInput = 0,
		hasReceivedInput = false,
		lastInputTime = os.clock(),
		lastReelRequestTime = 0,
		lastLaunchTime = 0,
		lastAltReportTime = 0,
		movementLocked = false,
		isFlying = false,
		launchWorld = 1,
		launchBaseAltitude = 0,
	}

	records[player] = rec
	PenSystem.syncPlayer(player)
	syncFlightAttributes(rec)

	player.CharacterAdded:Connect(function(character: Model)
		onCharacterAdded(player, character)
	end)
	if player.Character then
		task.spawn(onCharacterAdded, player, player.Character)
	end

	broadcastAssignments()
end

local function onPlayerRemoving(player: Player)
	local rec = records[player]
	if not rec then
		return
	end
	records[player] = nil
	releaseSlot(rec.slotId)
	broadcastAssignments()
end

-- ---------------------------------------------------------------------------
-- Remotes
-- ---------------------------------------------------------------------------

local function onFlightInput(player: Player, data: { seq: number, steerX: number, flags: number })
	local rec = records[player]
	if not rec or not rec.isFlying then
		return
	end

	if rec.hasReceivedInput and not FlightSim.seqNewer(data.seq, rec.lastInputSeq) then
		return
	end

	local maskedFlags = bit32.band(data.flags, INPUT_FLAGS_MASK)
	local steerX = math.clamp(data.steerX, -1, 1)
	if steerX ~= steerX then
		steerX = 0
	end

	rec.hasReceivedInput = true
	rec.lastInputSeq = data.seq
	rec.ticksSinceInput = 0
	rec.lastInputTime = os.clock()
	rec.lastInput = {
		steerX = steerX,
		climbing = bit32.btest(maskedFlags, FlightConfig.FLAG_INPUT_CLIMB),
		active = bit32.btest(maskedFlags, FlightConfig.FLAG_INPUT_ACTIVE),
	}
end

local function onRequestReel(player: Player)
	local rec = records[player]
	if not rec or not rec.isFlying then
		return
	end
	local now = os.clock()
	if now - rec.lastReelRequestTime < REEL_REQUEST_COOLDOWN then
		return
	end
	rec.lastReelRequestTime = now

	if FlightSim.startReel(rec.state, buildParams(rec), FlightTuning.get()) then
		rec.reelEpoch = (rec.reelEpoch + 1) % 4
	end
end

local function onRequestExitFlight(player: Player)
	local rec = records[player]
	if not rec or not rec.isFlying then
		return
	end
	-- Mid-reel exits bank immediately; otherwise the unbanked haul stays carried
	-- (safe) and is banked on the next completed reel-in.
	if rec.state.mode == "Reeling" then
		PenSystem.bankCarriedPets(player)
	end
	FlightSystem.exitFlight(player, false)
end

local function onRequestSnagPet(player: Player, data: { speciesIndex: number, altitude: number })
	PenSystem.handleSnagPet(player, data.speciesIndex, data.altitude)
end

local function onDebugFlightControl(player: Player, data: { action: number, value: number })
	-- Debug hotkeys are strictly Studio-only.
	if not RunService:IsStudio() then
		return
	end
	local rec = records[player]
	if not rec then
		return
	end

	if data.action == 1 then
		PenSystem.debugSetStringLevel(player, data.value)
		syncFlightAttributes(rec)
	elseif data.action == 2 then
		PenSystem.debugSetMockCarry(player, data.value)
	elseif data.action == 3 then
		if rec.isFlying and FlightSim.triggerGust(rec.state, FlightTuning.get(), true) then
			rec.gustEpoch = (rec.gustEpoch + 1) % 4
		end
	elseif data.action == 4 then
		-- Toggle movement lock while flying (re-captures anchor when re-locking).
		if not rec.isFlying then
			return
		end
		local unlock = data.value == 1
		rec.movementLocked = not unlock
		if player.Character then
			lockCharacterMovement(player.Character, rec.movementLocked)
			if not unlock then
				rec.anchorPos = captureAnchorFromCharacter(player.Character)
				broadcastAssignments()
			end
		end
	elseif data.action == 5 then
		PenSystem.addCash(player, DEBUG_CASH_AMOUNT)
	end
end

-- ---------------------------------------------------------------------------
-- Simulation & snapshots
-- ---------------------------------------------------------------------------

local function stepSimulation(
	cfg: FlightConfig.FlightConfigData,
	nowClock: number,
	serverTime: number
)
	local banked: { Player } = {}

	for player, rec in records do
		if not rec.isFlying then
			continue
		end

		local input = rec.lastInput
		if nowClock - rec.lastInputTime > cfg.INPUT_TIMEOUT_SECONDS then
			-- Stalled client drops safely to GLIDE so it cannot climb forever.
			input = {
				steerX = 0,
				climbing = false,
				active = rec.lastInput.active,
			}
		end

		local params = buildParams(rec)

		-- Authoritative Gust Hoop overlap in Lobby-origin corridor space. Hoops sit at
		-- (gx, gy, -(DOWNWIND_BASE + gy * DOWNWIND_SLOPE)); shifting rz by the launch deck's
		-- corridor offset makes boosted World launches line up exactly with Lobby launches.
		if rec.state.mode == "Flying" and rec.state.gustCooldownTicks == 0 then
			local relX = rec.state.rx
			local worldAlt = rec.state.altitudeY
			local corrZ = rec.state.rz - rec.launchBaseAltitude * cfg.DOWNWIND_SLOPE
			local hitId = FlightSim.checkGustOverlap(
				relX,
				worldAlt,
				corrZ,
				FlightConfig.GUST_RIBBONS,
				serverTime,
				cfg.GUST_HALF_HEIGHT
			)
			if hitId ~= nil and FlightSim.triggerGust(rec.state, cfg, false) then
				rec.gustEpoch = (rec.gustEpoch + 1) % 4
			end
		end

		FlightSim.step(rec.state, input, params, cfg, cfg.FIXED_DT)
		if rec.hasReceivedInput then
			rec.lastSimulatedSeq = (rec.lastInputSeq + rec.ticksSinceInput) % 65536
			if rec.ticksSinceInput < 30 then
				rec.ticksSinceInput += 1
			end
		end

		if nowClock - rec.lastAltReportTime >= ALT_REPORT_INTERVAL then
			rec.lastAltReportTime = nowClock
			PenSystem.unlockWorldForAltitude(player, rec.state.altitudeY)
		end

		if rec.state.justBanked then
			table.insert(banked, player)
		end
	end

	-- Bank & land outside the iteration (exitFlight mutates records / broadcasts).
	for _, player in banked do
		PenSystem.bankCarriedPets(player)
		FlightSystem.exitFlight(player, true)
	end
end

local function broadcastSnapshots(cfg: FlightConfig.FlightConfigData)
	local kites = {}
	local qScale = cfg.POS_QUANT_SCALE

	for player, rec in records do
		if not rec.isFlying then
			continue
		end
		local st = rec.state
		local data = PenSystem.getPlayerData(player)
		local carryCount = if data then #data.carriedPets else 0
		local flags = FlightConfig.packSnapFlags(
			st.mode == "Reeling",
			st.gustTimer > 0,
			st.atCap,
			carryCount >= PenSystem.getCarryCap(player),
			rec.gustEpoch,
			rec.reelEpoch
		)

		table.insert(kites, {
			slotId = rec.slotId,
			gen = rec.gen,
			rx = FlightSim.quantizePos(st.rx, qScale),
			ry = FlightSim.quantizePos(st.ry, qScale),
			rz = FlightSim.quantizePos(st.rz, qScale),
			yaw = FlightSim.quantizeAngle(st.yaw),
			pitch = FlightSim.quantizeAngle(st.pitch),
			roll = FlightSim.quantizeAngle(st.roll),
			tension = FlightSim.quantizeTension(st.tension),
			flags = flags,
		})
	end

	if #kites == 0 then
		return
	end

	serverSnapSeq = (serverSnapSeq + 1) % 65536

	for player, rec in records do
		NetServer.KiteSnapshots.fire(player, {
			seq = serverSnapSeq,
			ackSeq = rec.lastSimulatedSeq,
			kites = kites,
		})
	end
end

-- No hovering world names: strip every BillboardGui from the decorative SkyIslands.
local function stripSkyIslandBillboards(skyIslands: Instance)
	for _, desc in skyIslands:GetDescendants() do
		if desc:IsA("BillboardGui") then
			desc:Destroy()
		end
	end
	skyIslands.DescendantAdded:Connect(function(desc: Instance)
		if desc:IsA("BillboardGui") then
			task.defer(function()
				desc:Destroy()
			end)
		end
	end)
end

-- Park any Studio-authored decorative SkyIslands beside the corridor at each world's
-- altitude (450 / 1350 / 2850 / 5000), clear of the steerable kite lane.
local function frameSkyIslandsForCorridor()
	local skyIslands = workspace:FindFirstChild("SkyIslands")
	if not skyIslands then
		return
	end
	stripSkyIslandBillboards(skyIslands)
	if skyIslands:GetAttribute("CorridorFramed") then
		return
	end
	skyIslands:SetAttribute("CorridorFramed", true)

	local function flankTarget(worldIndex: number, side: number): Vector3
		local alt = WorldLayout.getWorldIsland(worldIndex).altitude
		local bounds = WorldLayout.getBounds(alt)
		return Vector3.new(side * (bounds.flankClearX + 60), alt, bounds.kiteZ - 40)
	end

	local targets: { [string]: Vector3 } = {
		breeze = flankTarget(2, -1),
		cloud = flankTarget(3, 1),
		storm = flankTarget(4, -1),
		aurora = flankTarget(5, 1),
	}

	for _, child in skyIslands:GetChildren() do
		if not child:IsA("Model") then
			continue
		end
		local lower = string.lower(child.Name)
		for key, targetPos in targets do
			if string.find(lower, key, 1, true) then
				local curPivot = child:GetPivot()
				child:PivotTo(CFrame.new(targetPos) * curPivot.Rotation)
				break
			end
		end
	end
end

function FlightSystem.init()
	FlightTuning.init()
	setupPlayerCollisionGroup()
	frameSkyIslandsForCorridor()

	PenSystem.setAltitudeProvider(function(player: Player): number?
		local rec = records[player]
		if not rec or not rec.isFlying or rec.state.mode ~= "Flying" then
			return nil
		end
		return rec.state.altitudeY
	end)

	NetServer.FlightInput.on(onFlightInput)
	NetServer.RequestReel.on(onRequestReel)
	NetServer.RequestExitFlight.on(onRequestExitFlight)
	NetServer.RequestSnagPet.on(onRequestSnagPet)
	NetServer.DebugFlightControl.on(onDebugFlightControl)

	Players.PlayerAdded:Connect(onPlayerAdded)
	Players.PlayerRemoving:Connect(onPlayerRemoving)
	for _, player in Players:GetPlayers() do
		task.spawn(onPlayerAdded, player)
	end
end

function FlightSystem.start()
	RunService.Heartbeat:Connect(function(dt: number)
		local cfg = FlightTuning.get()
		local clampedDt = math.min(dt, cfg.FIXED_DT * cfg.MAX_SUBSTEPS)
		simAccumulator += clampedDt

		local nowClock = os.clock()
		local serverTime = workspace:GetServerTimeNow()
		local steps = 0
		while simAccumulator >= cfg.FIXED_DT and steps < cfg.MAX_SUBSTEPS do
			simAccumulator -= cfg.FIXED_DT
			steps += 1
			stepSimulation(cfg, nowClock, serverTime)
		end

		local sendInterval = 1 / cfg.SERVER_SNAP_HZ
		netAccumulator += dt
		if netAccumulator >= sendInterval then
			netAccumulator %= sendInterval
			broadcastSnapshots(cfg)
		end
	end)
end

return FlightSystem
