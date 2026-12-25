--!strict
-- Client-rendered Sculta kites (ReplicatedStorage/Assets/Kites), Beam strings, dangling
-- CatchCharm caught-pet beads, golden BoostHoop rings, CloudPuff sky cloud layers, cel-shaded
-- snaggable Sky Pets (all 15 PetCatalog species spread across the five widely-spaced worlds,
-- 0m -> 8,000m), 60 Hz client-predicted FlightSim with tick-accurate reconciliation & epoch-safe
-- boost/reel sync, buffered remote interpolation, and single-pass PreRender + BulkMoveTo.
-- Players start ON FOOT: the server-owned SlotAssignments.isFlying flag flips the local player
-- into kite flight (InputController / CameraController setFlightActive) and back again.

local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local FlightConfig = require(Shared.Config.FlightConfig)
local PetCatalog = require(Shared.Config.PetCatalog)
local FlightSim = require(Shared.FlightSim)
local FlightTuning = require(Shared.FlightTuning)
local WorldLayout = require(Shared.WorldLayout)
local NetClient = require(Shared.Generated.NetClient)

local CelShading = require(script.Parent.Parent.Util.CelShading)
local SoundEffects = require(script.Parent.Parent.Util.SoundEffects)
local CameraController = require(script.Parent.CameraController)
local InputController = require(script.Parent.InputController)
local LobbyController = require(script.Parent.LobbyController)
local WorldBackdropController = require(script.Parent.WorldBackdropController)

local LOCAL_PLAYER = Players.LocalPlayer
local HISTORY_CAPACITY = 128
local MAX_MOCK_BEADS = 4
local REMOTE_INTERP_DELAY = 0.10 -- 100ms buffered playback for silky remote interpolation
local REMOTE_BUFFER_MAX = 8

-- Sky Pet mockup tuning
local PET_SNAG_RADIUS = 8.5 -- kite body catch radius (generous, feels great)
local PET_STRING_SNAG_RADIUS = 4.5 -- upper half of the string also snags pets
local PET_RESPAWN_SECONDS = 9
local PET_ANIM_WINDOW = 380 -- min altitude window (studs) around the view altitude for pet anims
local FULL_POPUP_COOLDOWN = 1.6

-- Pre-cached Beam ColorSequences (zero per-frame allocations)
local BEAM_COLOR_NORMAL = ColorSequence.new(Color3.fromRGB(255, 248, 230))
local BEAM_COLOR_CARRY =
	ColorSequence.new(Color3.fromRGB(255, 232, 148), Color3.fromRGB(255, 214, 96))
local BEAM_COLOR_HEAVY =
	ColorSequence.new(Color3.fromRGB(255, 198, 72), Color3.fromRGB(255, 132, 68))
local BEAM_COLOR_GUST =
	ColorSequence.new(Color3.fromRGB(130, 245, 255), Color3.fromRGB(255, 246, 200))

type KitePartSpec = {
	part: BasePart,
	offset: CFrame,
	baseTransparency: number,
}

type RemoteSnapEntry = {
	t: number,
	rx: number,
	ry: number,
	rz: number,
	yaw: number,
	pitch: number,
	roll: number,
	tension: number,
	flags: number,
}

type CarryBead = {
	parts: { KitePartSpec },
	glowGem: BasePart?,
	spark: ParticleEmitter?,
	visible: boolean,
}

type KiteRig = {
	slotId: number,
	gen: number,
	userId: number,
	isLocal: boolean,
	anchorPos: Vector3,
	lastAnchorApplied: Vector3,
	lastBeamColorKey: number,
	rootModel: Model,
	anchorPart: BasePart,
	anchorAttach: Attachment,
	bridleAttach: Attachment,
	bridleOffset: CFrame,
	tailTrail: Trail,
	beam: Beam,
	gustEmitter: ParticleEmitter,
	windEmitter: ParticleEmitter?,
	windRateKey: number,
	parts: { KitePartSpec },
	beads: { CarryBead },
	-- Remote buffered interpolation state
	snapBuffer: { RemoteSnapEntry },
	hasSnapshot: boolean,
	visible: boolean,
	noiseSeed: number,
	-- Server flight state (SlotAssignments)
	isFlying: boolean,
	launchWorld: number,
	baseAlt: number,
}

type HoopVisual = {
	def: FlightConfig.GustRibbonDef,
	parts: { BasePart },
	offsets: { CFrame },
}

type SkyPet = {
	speciesIndex: number,
	species: PetCatalog.PetSpecies,
	home: Vector3, -- relative to the virtual sky origin (Y = world altitude)
	rarityColor: Color3,
	model: Model,
	parts: { CelShading.CelPetPart },
	tagGui: BillboardGui?,
	shimmer: ParticleEmitter?,
	phase: number,
	active: boolean,
	respawnAt: number,
	worldPos: Vector3,
	unregister: (() -> ())?,
}

type CloudPuff = {
	parts: { KitePartSpec },
	relCf: CFrame,
	worldPos: Vector3,
	baseTransparency: number,
	lastTransparency: number,
}

type BotKite = {
	parts: { KitePartSpec },
	anchorPart: BasePart,
	anchorAttach: Attachment,
	bridleAttach: Attachment,
	bridleOffset: CFrame,
	beam: Beam,
	baseAlt: number,
	anchorAlt: number, -- the bot's own world island level (string anchor height)
	baseLat: number,
	sweepAmp: number,
	speed: number,
	phase: number,
	anchorOffset: Vector3,
}

type PredictedRecord = {
	seq: number,
	rx: number,
	ry: number,
	rz: number,
}

local skyFolder: Folder
local rigsBySlot: { [number]: KiteRig } = {}
local hoopVisuals: { HoopVisual } = {}
local skyPets: { SkyPet } = {}
local cloudPuffs: { CloudPuff } = {}
local botKites: { BotKite } = {}
-- Lobby-deck sky origin every client-built sky entity is pre-posed from BEFORE it is parented,
-- so the sky never flashes at (0, 0, 0) or "builds itself" on the first frames after Play.
local DEFAULT_SKY_ORIGIN = Vector3.new(0, 4, 0)
local placedSkyAnchor: Vector3? = DEFAULT_SKY_ORIGIN

local INK = Color3.fromRGB(14, 16, 28)
local DISPLAY_FONT = Enum.Font.Cartoon
local BODY_FONT = Enum.Font.BuilderSansBold
local PET_RARE_TAG_DISTANCE = 140
local OPTIMISTIC_SNAG_SECONDS = 3

-- Optimistic local snags shown in the HUD + string beads until the server's carriedPets
-- (PlayerStateSync) absorbs them; unconfirmed snags expire after OPTIMISTIC_SNAG_SECONDS.
type OptimisticSnag = { speciesIndex: number, expireAt: number }
local optimisticSnags: { OptimisticSnag } = {}
local lastServerCarry = 0
-- Reused HUD carry-slot records (mutated in place each frame: zero per-frame allocations)
local caughtSlots: { InputController.CaughtSlot } = {}
local debugSpeciesIndex = 0
-- Important banners (world discovery, banking) are not stomped by routine catch/boost banners
local bannerLockUntil = 0

-- World milestones (bottom -> top) straight from FlightConfig.LAYERS:
-- 0m Harbor · 450m Breeze · 1350m Cloud Sanctuary · 2850m Storm Citadel · 5000m Aurora Crown
local ISLANDS: { InputController.IslandMilestone } = {}
for _, layer in FlightConfig.LAYERS do
	table.insert(ISLANDS, {
		name = layer.name,
		shortName = layer.shortName,
		altitude = layer.minAltitude,
		bonus = layer.discoveryBonus,
		color = Color3.fromRGB(layer.color[1], layer.color[2], layer.color[3]),
	})
end
local ISLAND_GOLD = Color3.fromRGB(255, 214, 72)
local FALLBACK_SLOT_COLOR = Color3.fromRGB(255, 196, 40)
local FALLBACK_SLOT_VALUE = 50
local discoveredIslands: { [number]: boolean } = { [1] = true }
local lastSeenWorldsMask = -1

local function showEventBanner(
	title: string,
	subtitle: string,
	accent: Color3,
	duration: number,
	important: boolean
)
	local now = os.clock()
	local lockUntil = math.max(bannerLockUntil, LobbyController.getImportantBannerUntil())
	if not important and now < lockUntil then
		return
	end
	if important then
		bannerLockUntil = now + duration
	end
	InputController.showBanner(title, subtitle, accent, duration)
end

local function islandIndexForAltitude(altitude: number): number
	for i = #ISLANDS, 1, -1 do
		if altitude >= ISLANDS[i].altitude then
			return i
		end
	end
	return 1
end
local lastFullPopup = 0
local fxPart: BasePart? = nil
local snagEmitter: ParticleEmitter? = nil

-- Dynamic altitude sky lighting & Storm Citadel lightning flash state
local skyAtmosphere: Atmosphere? = nil
local skyColorCorrection: ColorCorrectionEffect? = nil
local stormFlashAlpha = 0
local nextLightningTime = 0

-- Local prediction, epoch sync & reconciliation state
local localSlotId: number? = nil
local localGen = 0
local localResetEpoch: number? = nil
local localAnchorPos = Vector3.new(0, 6, 0)
local localBaseAlt = 0 -- launch deck altitude (0 Lobby, 450/1350/2850/5000 Sky Islands)
local localIsFlying = false -- players start ON FOOT in the Lobby
local pendingTakeoffFx = false
local localState: FlightSim.FlightState = FlightSim.createState(FlightConfig.DEFAULTS)
local localSimAccum = 0
local localSendAccum = 0
local localSimTick = 0
local IDLE_INPUT: FlightSim.FlightInput = { steerX = 0, climbing = false, active = false }
local lastSentInput: FlightSim.FlightInput = IDLE_INPUT
local historyRing: { [number]: PredictedRecord } = {}
local reconcileOffset = Vector3.zero
local lastSnapSeq = 0
local hasReceivedSnap = false
local visualClock = 0

-- Epoch counters preventing C2 (double boost) & C3 (double reel) + I3 (unconfirmed boost cancel)
local lastServerGustEpoch: number? = nil
local lastServerReelEpoch: number? = nil
local pendingLocalGustDeadline: number? = nil
local pendingLocalReelSuppressUntil = 0

-- Reusable BulkMoveTo buffers (zero per-frame table allocs)
local bulkParts: { BasePart } = {}
local bulkCFrames: { CFrame } = {}

local function makeSkyPart(
	name: string,
	size: Vector3,
	color: Color3,
	material: Enum.Material,
	parent: Instance,
	shape: Enum.PartType?
): BasePart
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.Color = color
	p.Material = material
	p.Anchored = true
	p.CanCollide = false
	p.CanTouch = false
	p.CanQuery = false
	p.CastShadow = false
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	if shape then
		p.Shape = shape
	end
	p.Parent = parent
	return p
end

local function makeOrthoCFrameFromAxis(pos: Vector3, axis: Vector3): CFrame
	local xAxis = if axis.Magnitude > 1e-4 then axis.Unit else Vector3.yAxis
	local refUp = if math.abs(xAxis:Dot(Vector3.yAxis)) > 0.96 then Vector3.zAxis else Vector3.yAxis
	local zAxis = xAxis:Cross(refUp).Unit
	local yAxis = zAxis:Cross(xAxis).Unit
	return CFrame.fromMatrix(pos, xAxis, yAxis, zAxis)
end

local function setBeadVisible(bead: CarryBead, visible: boolean)
	if bead.visible == visible then
		return
	end
	bead.visible = visible
	for _, spec in bead.parts do
		spec.part.Transparency = if visible then spec.baseTransparency else 1
	end
	if bead.spark then
		bead.spark.Enabled = visible
	end
end

local function setRigVisible(rig: KiteRig, visible: boolean)
	if rig.visible == visible then
		return
	end
	rig.visible = visible
	rig.beam.Enabled = visible
	rig.tailTrail.Enabled = visible
	if not visible then
		rig.tailTrail:Clear()
	end
	for _, spec in rig.parts do
		spec.part.Transparency = if visible then spec.baseTransparency else 1
	end
	if not visible then
		for _, bead in rig.beads do
			setBeadVisible(bead, false)
		end
	end
end

-- ===== Imported Sculta .glb support (ReplicatedStorage/Assets/...) =====
-- Strict Sculta-only asset loading (Importer: Scale Unit = Studs, Merge Meshes = Disabled,
-- Use Imported Pivot = Enabled). Missing assets fail loudly with error(...).
-- Optional template attribute `ImportRotation` (Vector3, degrees) overrides the default
-- orientation fix-up.

local KITE_TEMPLATE_NAMES = { "StarterKite", "StormSovereign" }
local CLOUD_TEMPLATE_NAMES = { "CloudPuff_A", "CloudPuff_B", "CloudPuff_C" }
-- Sculta is Z-up with +Y = kite nose / +Z = sail face; its .glb export is Y-up, so imported
-- kites arrive nose -Z / face +Y. Rotate +90 deg about X => nose +Y, sail facing +Z (camera).
local DEFAULT_KITE_IMPORT_ROTATION = Vector3.new(90, 0, 0)

local function isModelTemplate(inst: Instance): boolean
	return inst:IsA("Model") or inst:IsA("BasePart")
end

local function requireAssetsSubfolder(name: string): Instance
	local assets = ReplicatedStorage:FindFirstChild("Assets")
		or ReplicatedStorage:WaitForChild("Assets", 10)
	if not assets then
		error("[KiteController] Missing ReplicatedStorage/Assets folder")
	end
	local sub = assets:FindFirstChild(name) or assets:WaitForChild(name, 10)
	if not sub then
		error(`[KiteController] Missing ReplicatedStorage/Assets/{name} folder`)
	end
	return sub
end

local function findTemplateByName(parent: Instance, name: string): PVInstance?
	local exact = parent:FindFirstChild(name)
	if exact and isModelTemplate(exact) then
		return exact :: PVInstance
	end
	local lower = string.lower(name)
	for _, child in parent:GetChildren() do
		if isModelTemplate(child) and string.lower(child.Name) == lower then
			return child :: PVInstance
		end
	end
	return nil
end

local function requireAssetTemplate(subfolder: string, name: string): PVInstance
	local folder = requireAssetsSubfolder(subfolder)
	local found = findTemplateByName(folder, name)
	if not found then
		error(
			`[KiteController] Missing required Sculta asset: ReplicatedStorage/Assets/{subfolder}/{name}`
		)
	end
	return found
end

local function requireKiteTemplate(preferredName: string?): PVInstance
	if preferredName then
		return requireAssetTemplate("Kites", preferredName)
	end
	local kites = requireAssetsSubfolder("Kites")
	for _, name in KITE_TEMPLATE_NAMES do
		local found = findTemplateByName(kites, name)
		if found then
			return found
		end
	end
	error(
		"[KiteController] Missing required Sculta kite asset in ReplicatedStorage/Assets/Kites (expected StarterKite or StormSovereign)"
	)
end

local function importRotation(template: Instance, default: Vector3): CFrame
	local attr = template:GetAttribute("ImportRotation")
	local deg = if typeof(attr) == "Vector3" then attr else default
	return CFrame.Angles(math.rad(deg.X), math.rad(deg.Y), math.rad(deg.Z))
end

-- Clones a template into a Model, strips scripts/joints (every part is BulkMoveTo-driven),
-- optionally scales via Model:ScaleTo, and prepares every BasePart as anchored/non-colliding.
local function cloneImportedTemplate(
	template: PVInstance,
	scale: number?
): (Model, { BasePart }, CFrame)
	local raw = template:Clone()
	local clone: Model
	if raw:IsA("Model") then
		clone = raw
	else
		clone = Instance.new("Model")
		clone.Name = raw.Name
		raw.Parent = clone
		if raw:IsA("BasePart") then
			clone.PrimaryPart = raw
		end
	end

	for _, desc in clone:GetDescendants() do
		if
			desc:IsA("LuaSourceContainer")
			or desc:IsA("JointInstance")
			or desc:IsA("WeldConstraint")
			or desc:IsA("Constraint")
		then
			desc:Destroy()
		end
	end

	if scale and math.abs(scale - 1) > 1e-3 then
		clone:ScaleTo(clone:GetScale() * scale)
	end

	local parts: { BasePart } = {}
	for _, desc in clone:GetDescendants() do
		if desc:IsA("BasePart") then
			desc.Anchored = true
			desc.CanCollide = false
			desc.CanTouch = false
			desc.CanQuery = false
			desc.CastShadow = false
			table.insert(parts, desc)
		end
	end
	return clone, parts, clone:GetPivot()
end

-- Half-height of a part along the local frame's Y axis
local function halfExtentY(cf: CFrame, size: Vector3): number
	return math.abs(cf.RightVector.Y) * size.X * 0.5
		+ math.abs(cf.UpVector.Y) * size.Y * 0.5
		+ math.abs(cf.LookVector.Y) * size.Z * 0.5
end

type BuiltKite = {
	parts: { KitePartSpec },
	fxPart: BasePart, -- holds GustSparks + WindRush emitters
	bridlePart: BasePart, -- Sculta `bridle` helper cone (string Attachment1)
	bridleOffset: CFrame,
	tailPart: BasePart, -- Sculta `tail` helper cone (TailRibbon Trail attachments)
}

local function buildImportedKite(model: Model, template: PVInstance): BuiltKite
	local clone, importedParts, pivot = cloneImportedTemplate(template)
	if #importedParts == 0 then
		clone:Destroy()
		error(`[KiteController] Sculta kite "{template.Name}" has no BaseParts`)
	end
	local orient = importRotation(template, DEFAULT_KITE_IMPORT_ROTATION)
	clone.Parent = model

	local parts: { KitePartSpec } = {}
	local bridlePart: BasePart? = nil
	local bridleOffset = CFrame.identity
	local tailPart: BasePart? = nil
	local glowCorePart: BasePart? = nil

	for _, part in importedParts do
		local offset = orient * pivot:ToObjectSpace(part.CFrame)
		local lowerName = string.lower(part.Name)
		local baseTransparency = part.Transparency
		if lowerName == "bridle" then
			bridlePart = part
			bridleOffset = offset
			part.Transparency = 1
			baseTransparency = 1
		elseif lowerName == "tail" then
			tailPart = part
			part.Transparency = 1
			baseTransparency = 1
		elseif lowerName == "glow_core" then
			glowCorePart = part
		end
		table.insert(parts, {
			part = part,
			offset = offset,
			baseTransparency = baseTransparency,
		})
	end

	if not bridlePart then
		clone:Destroy()
		error(`[KiteController] Sculta kite "{template.Name}" is missing required "bridle" part`)
	end
	if not tailPart then
		clone:Destroy()
		error(`[KiteController] Sculta kite "{template.Name}" is missing required "tail" part`)
	end

	return {
		parts = parts,
		fxPart = glowCorePart or bridlePart,
		bridlePart = bridlePart,
		bridleOffset = bridleOffset,
		tailPart = tailPart,
	}
end

local function attachTailRibbon(
	tailPart: BasePart,
	colorA: Color3,
	colorB: Color3,
	enabled: boolean
): Trail
	local a0 = Instance.new("Attachment")
	a0.Name = "TailTrailA0"
	a0.Position = Vector3.new(-0.16, 0, 0)
	a0.Parent = tailPart

	local a1 = Instance.new("Attachment")
	a1.Name = "TailTrailA1"
	a1.Position = Vector3.new(0.16, 0, 0)
	a1.Parent = tailPart

	local trail = Instance.new("Trail")
	trail.Name = "TailRibbon"
	trail.Attachment0 = a0
	trail.Attachment1 = a1
	trail.FaceCamera = true
	trail.Lifetime = 0.42
	trail.MinLength = 0.25
	trail.LightEmission = 0.35
	trail.LightInfluence = 0
	trail.Color = ColorSequence.new(colorA, colorB)
	trail.WidthScale = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(1, 0),
	})
	trail.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.22),
		NumberSequenceKeypoint.new(1, 1),
	})
	trail.Enabled = enabled
	trail.Parent = tailPart
	return trail
end

local function createCarryBead(model: Model, index: number, template: PVInstance): CarryBead
	local clone, importedParts, pivot = cloneImportedTemplate(template)
	if #importedParts == 0 then
		clone:Destroy()
		error(`[KiteController] Sculta prop "{template.Name}" has no BaseParts`)
	end
	clone.Name = `CarryCharm_{index}`
	local orient = importRotation(template, Vector3.zero)
	clone.Parent = model

	local parts: { KitePartSpec } = {}
	local glowGem: BasePart? = nil
	for _, part in importedParts do
		local baseTransparency = part.Transparency
		part.Transparency = 1
		if string.lower(part.Name) == "glow_gem" then
			glowGem = part
		end
		table.insert(parts, {
			part = part,
			offset = orient * pivot:ToObjectSpace(part.CFrame),
			baseTransparency = baseTransparency,
		})
	end

	local sparkHost = glowGem or parts[1].part
	local spark = Instance.new("ParticleEmitter")
	spark.Name = "BeadSparkle"
	spark.Rate = 6
	spark.Lifetime = NumberRange.new(0.3, 0.55)
	spark.Speed = NumberRange.new(1, 3)
	spark.SpreadAngle = Vector2.new(180, 180)
	spark.LightEmission = 1
	spark.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.32),
		NumberSequenceKeypoint.new(1, 0),
	})
	spark.Enabled = false
	spark.Parent = sparkHost

	return {
		parts = parts,
		glowGem = glowGem,
		spark = spark,
		visible = false,
	}
end

local function createKiteRig(
	slotId: number,
	gen: number,
	userId: number,
	anchorPos: Vector3
): KiteRig
	local isLocal = (userId == LOCAL_PLAYER.UserId)
	local model = Instance.new("Model")
	model.Name = `KiteSlot_{slotId}_{userId}`
	model.Parent = skyFolder

	-- Anchor helper lives inside ClientSkyEntities (immune to remote character stream-out).
	local anchorPart = makeSkyPart(
		"StringAnchor",
		Vector3.new(0.25, 0.25, 0.25),
		Color3.fromRGB(255, 220, 120),
		Enum.Material.SmoothPlastic,
		model
	)
	anchorPart.Transparency = 1
	anchorPart.CFrame = CFrame.new(anchorPos)

	local anchorAttach = Instance.new("Attachment")
	anchorAttach.Name = "Attachment0"
	anchorAttach.Parent = anchorPart

	-- Strictly clone Sculta kite from ReplicatedStorage/Assets/Kites (fails loudly if missing)
	local kiteTemplate = requireKiteTemplate("StarterKite")
	local kite = buildImportedKite(model, kiteTemplate)
	local parts = kite.parts
	local kiteFx = kite.fxPart

	-- Bind string attachment directly to the Sculta `bridle` part
	local bridleAttach = Instance.new("Attachment")
	bridleAttach.Name = "Attachment1"
	bridleAttach.Parent = kite.bridlePart

	-- Bind ribbon Trail directly to the Sculta `tail` part
	local trailA = if isLocal then Color3.fromRGB(250, 198, 56) else Color3.fromRGB(165, 92, 255)
	local trailB = if isLocal then Color3.fromRGB(36, 226, 228) else Color3.fromRGB(98, 198, 255)
	local tailTrail = attachTailRibbon(kite.tailPart, trailA, trailB, false)

	-- BOOST burst ParticleEmitter (Enabled = false; triggered via :Emit())
	local gustEmitter = Instance.new("ParticleEmitter")
	gustEmitter.Name = "GustSparks"
	gustEmitter.Enabled = false
	gustEmitter.Color =
		ColorSequence.new(Color3.fromRGB(255, 236, 150), Color3.fromRGB(255, 186, 60))
	gustEmitter.LightEmission = 1
	gustEmitter.Lifetime = NumberRange.new(0.35, 0.65)
	gustEmitter.Speed = NumberRange.new(14, 28)
	gustEmitter.SpreadAngle = Vector2.new(180, 180)
	gustEmitter.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.65),
		NumberSequenceKeypoint.new(1, 0),
	})
	gustEmitter.Orientation = Enum.ParticleOrientation.VelocityParallel
	gustEmitter.Parent = kiteFx

	-- Wind-rush speed streaks streaming down past the kite while climbing (local kite only)
	local windEmitter: ParticleEmitter? = nil
	if isLocal then
		local wind = Instance.new("ParticleEmitter")
		wind.Name = "WindRush"
		wind.Rate = 0
		wind.Color = ColorSequence.new(Color3.fromRGB(255, 255, 255))
		wind.LightEmission = 0.6
		wind.LightInfluence = 0
		wind.Lifetime = NumberRange.new(0.25, 0.45)
		wind.Speed = NumberRange.new(38, 60)
		wind.EmissionDirection = Enum.NormalId.Bottom
		wind.SpreadAngle = Vector2.new(35, 35)
		wind.Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.16),
			NumberSequenceKeypoint.new(1, 0.04),
		})
		wind.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.35),
			NumberSequenceKeypoint.new(1, 1),
		})
		wind.Orientation = Enum.ParticleOrientation.VelocityParallel
		wind.Parent = kiteFx
		windEmitter = wind
	end

	-- Glowing Beam string
	local beam = Instance.new("Beam")
	beam.Name = "KiteString"
	beam.Attachment0 = anchorAttach
	beam.Attachment1 = bridleAttach
	beam.FaceCamera = true
	beam.LightInfluence = 0
	beam.LightEmission = 0.45
	beam.Segments = if isLocal then 16 else 8
	beam.Width0 = FlightConfig.DEFAULTS.BEAM_WIDTH_BASE
	beam.Width1 = FlightConfig.DEFAULTS.BEAM_WIDTH_BASE * 0.85
	beam.Color = BEAM_COLOR_NORMAL
	beam.Transparency = NumberSequence.new(0.05)
	beam.Enabled = isLocal
	beam.Parent = anchorPart

	-- Pooled Sculta CatchCharm beads dangling along the string below the kite
	local beads: { CarryBead } = {}
	if isLocal then
		local charmTemplate = requireAssetTemplate("Props", "CatchCharm")
		for i = 1, MAX_MOCK_BEADS do
			table.insert(beads, createCarryBead(model, i, charmTemplate))
		end
	end

	local rig: KiteRig = {
		slotId = slotId,
		gen = gen,
		userId = userId,
		isLocal = isLocal,
		anchorPos = anchorPos,
		lastAnchorApplied = anchorPos,
		lastBeamColorKey = 1,
		rootModel = model,
		anchorPart = anchorPart,
		anchorAttach = anchorAttach,
		bridleAttach = bridleAttach,
		bridleOffset = kite.bridleOffset,
		tailTrail = tailTrail,
		beam = beam,
		gustEmitter = gustEmitter,
		windEmitter = windEmitter,
		windRateKey = 0,
		parts = parts,
		beads = beads,
		snapBuffer = {},
		hasSnapshot = false,
		visible = true,
		noiseSeed = slotId * 17.31,
		isFlying = false,
		launchWorld = 1,
		baseAlt = 0,
	}

	-- Every rig stays hidden until its owner is flying and it has a pose to show
	-- (players start on foot; no stray origin strings).
	setRigVisible(rig, false)

	return rig
end

local function destroyKiteRig(rig: KiteRig)
	if rig.rootModel and rig.rootModel.Parent then
		rig.rootModel:Destroy()
	end
end

-- Sculta golden wind-boost hoops (radius 10 in boost_hoop.sculta, lying horizontally in XZ):
-- scaled cleanly to each hoop's visual radius and gently tilted so you climb right through them.
local HOOP_BASE_RADIUS = 10
local HOOP_TILT = CFrame.Angles(math.rad(16), 0, 0)

local function hoopBaseCFrame(
	def: FlightConfig.GustRibbonDef,
	serverTime: number,
	skyOrigin: Vector3
): CFrame
	local gx, gy, gz = FlightSim.getGustPosition(def, serverTime)
	local spin = CFrame.Angles(0, serverTime * 0.5 + def.phase, 0)
	return CFrame.new(skyOrigin + Vector3.new(gx, gy, gz)) * HOOP_TILT * spin
end

local function spawnBoostHoops()
	-- Built off-tree and pre-posed, then parented ONCE (zero pop-in)
	local hoopTemplate = requireAssetTemplate("Props", "BoostHoop")
	local orient = importRotation(hoopTemplate, Vector3.zero)
	local hoopFolder = Instance.new("Folder")
	hoopFolder.Name = "BoostHoops"
	local serverTime = workspace:GetServerTimeNow()

	for _, def in FlightConfig.GUST_RIBBONS do
		local visualRadius = math.clamp(def.radius * 0.62, 10, 22)
		local scale = visualRadius / HOOP_BASE_RADIUS
		local clone, importedParts, pivot = cloneImportedTemplate(hoopTemplate, scale)
		if #importedParts == 0 then
			clone:Destroy()
			error(`[KiteController] Sculta prop "{hoopTemplate.Name}" has no BaseParts`)
		end
		clone.Name = `BoostHoop_{def.id}`
		clone.Parent = hoopFolder

		local offsets: { CFrame } = {}
		local baseCf = hoopBaseCFrame(def, serverTime, DEFAULT_SKY_ORIGIN)
		for i, part in importedParts do
			local offset = orient * pivot:ToObjectSpace(part.CFrame)
			offsets[i] = offset
			part.CFrame = baseCf * offset
		end
		table.insert(hoopVisuals, {
			def = def,
			parts = importedParts,
			offsets = offsets,
		})
	end
	hoopFolder.Parent = skyFolder
end

-- Corridor depth (studs downwind of the anchor) the kite sits at for a given altitude.
local function corridorDownwind(altitude: number): number
	local d = FlightConfig.DEFAULTS
	return d.DOWNWIND_BASE + altitude * d.DOWNWIND_SLOPE + d.DOWNWIND_SLACK_OFFSET * 0.5
end

local function corridorRel(lateral: number, altitude: number, extraAhead: number): Vector3
	local d = FlightConfig.DEFAULTS
	local fwd = Vector3.new(d.WIND_X, 0, d.WIND_Z)
	local right = Vector3.new(-d.WIND_Z, 0, d.WIND_X)
	return fwd * (corridorDownwind(altitude) + extraAhead)
		+ right * lateral
		+ Vector3.new(0, altitude, 0)
end

-- Dreamy translucent squashed ellipsoid cloud wisps flanking the sky corridor across all five
-- worlds (120m -> 8,100m), tinted per world band and spaced wider as the sky opens up
-- (pairs seamlessly with Roblox's volumetric Terrain.Clouds — zero blocky slabs!).
local function cloudTint(altitude: number, rng: Random): Color3
	local mix = rng:NextNumber()
	if altitude >= 5000 then
		return Color3.fromRGB(232, 190, 255):Lerp(Color3.fromRGB(170, 236, 255), mix)
	elseif altitude >= 2850 then
		return Color3.fromRGB(104, 112, 156):Lerp(Color3.fromRGB(140, 146, 186), mix)
	elseif altitude >= 1350 then
		return Color3.fromRGB(246, 250, 255):Lerp(Color3.fromRGB(222, 240, 255), mix)
	elseif altitude >= 450 then
		return Color3.fromRGB(250, 253, 255):Lerp(Color3.fromRGB(236, 250, 240), mix)
	end
	return Color3.fromRGB(255, 236, 216):Lerp(Color3.fromRGB(255, 216, 196), mix)
end

local function spawnSkyClouds()
	-- Built off-tree and pre-posed from Sculta CloudPuff_A/B/C, then parented ONCE (zero pop-in)
	local cloudTemplates: { PVInstance } = {}
	local cloudOrients: { CFrame } = {}
	for i, name in CLOUD_TEMPLATE_NAMES do
		local tpl = requireAssetTemplate("Props", name)
		cloudTemplates[i] = tpl
		cloudOrients[i] = importRotation(tpl, Vector3.zero)
	end

	local cloudFolder = Instance.new("Folder")
	cloudFolder.Name = "SkyClouds"

	local rng = Random.new(4242)
	local altitude = 120
	local clusterId = 0
	while altitude < 8100 do
		for c = 1, 2 do
			clusterId += 1
			local bound = math.max(62, math.min(altitude, 1600) * 0.72)
			local side = if c == 1 then -1 else 1
			local lateral = side * rng:NextNumber(34, 48 + bound * 0.8)
			local center =
				corridorRel(lateral, altitude + rng:NextNumber(-12, 12), rng:NextNumber(10, 110))
			local tint = cloudTint(altitude, rng)
			local stormy = altitude >= 2850 and altitude < 5000
			local baseT = if stormy then 0.56 else 0.62

			local baseW = rng:NextNumber(22, 36) * (1 + math.min(altitude, 4000) / 2200)
			local variant = rng:NextInteger(1, #cloudTemplates)
			local tpl = cloudTemplates[variant]
			local orient = cloudOrients[variant]
			local scaleFactor = baseW / 36

			local clone, importedParts, pivot = cloneImportedTemplate(tpl, scaleFactor)
			if #importedParts == 0 then
				clone:Destroy()
				error(`[KiteController] Sculta prop "{tpl.Name}" has no BaseParts`)
			end
			clone.Name = `Cloud_{clusterId}`
			clone.Parent = cloudFolder

			local yawCf = CFrame.Angles(0, rng:NextNumber(0, math.pi * 2), 0)
			local relCf = CFrame.new(center) * yawCf
			local worldPos = DEFAULT_SKY_ORIGIN + center
			local worldCf = CFrame.new(worldPos) * yawCf

			local parts: { KitePartSpec } = {}
			for _, part in importedParts do
				local offset = orient * pivot:ToObjectSpace(part.CFrame)
				part.Color = tint
				part.Reflectance = 0
				part.Transparency = baseT
				part.CFrame = worldCf * offset
				table.insert(parts, {
					part = part,
					offset = offset,
					baseTransparency = baseT,
				})
			end
			table.insert(cloudPuffs, {
				parts = parts,
				relCf = relCf,
				worldPos = worldPos,
				baseTransparency = baseT,
				lastTransparency = baseT,
			})
		end
		altitude += 72 + altitude * 0.045 + rng:NextNumber(0, 26)
	end
	cloudFolder.Parent = skyFolder
end

-- Weighted species pick for a world band (Common 3 : Uncommon 2 : Rare 1)
local RARITY_WEIGHT: { [string]: number } = { Common = 3, Uncommon = 2, Rare = 1 }

local function pickSpeciesForWorld(worldIndex: number, rng: Random): number
	local options = PetCatalog.speciesIndicesForWorld(worldIndex)
	local total = 0
	for _, idx in options do
		total += RARITY_WEIGHT[PetCatalog.getByIndex(idx).rarity] or 1
	end
	local roll = rng:NextNumber() * total
	for _, idx in options do
		roll -= RARITY_WEIGHT[PetCatalog.getByIndex(idx).rarity] or 1
		if roll <= 0 then
			return idx
		end
	end
	return options[#options]
end

local function speciesColor(species: PetCatalog.PetSpecies, mutationIndex: number): Color3
	local c = species.slotColor
	local base = Color3.fromRGB(c[1], c[2], c[3])
	if mutationIndex > 1 then
		local tint = PetCatalog.getMutationByIndex(mutationIndex).tint
		return base:Lerp(Color3.fromRGB(tint[1], tint[2], tint[3]), 0.5)
	end
	return base
end

local function creatureTopY(parts: { CelShading.CelPetPart }): number
	local top = 1
	for _, pp in parts do
		if pp.baseTransparency < 0.99 then
			top = math.max(top, pp.offset.Position.Y + halfExtentY(pp.offset, pp.part.Size))
		end
	end
	return top
end

local function setPetVisible(pet: SkyPet, visible: boolean)
	for _, pp in pet.parts do
		pp.part.Transparency = if visible then pp.baseTransparency else 1
	end
	if pet.tagGui then
		pet.tagGui.Enabled = visible
	end
	if pet.shimmer then
		pet.shimmer.Enabled = visible
	end
end

local function registerPetHighlight(pet: SkyPet)
	if pet.unregister then
		return
	end
	pet.unregister = CelShading.registerHighlightTarget({
		instance = pet.model,
		getPosition = function(): Vector3
			return pet.worldPos
		end,
		outlineColor = INK,
		fillColor = pet.rarityColor,
		fillTransparency = 0.84,
		priority = 1,
	})
end

local function unregisterPetHighlight(pet: SkyPet)
	local unregister = pet.unregister
	if unregister then
		pet.unregister = nil
		unregister()
	end
end

-- Compact overhead tag so rare sky pets (GOLDEN PIGEON, STORM DRAGON, PRISM FOX...) stand out
local function addRareTag(pet: SkyPet)
	local anchor = makeSkyPart(
		"RareTagAnchor",
		Vector3.one * 0.2,
		Color3.new(1, 1, 1),
		Enum.Material.SmoothPlastic,
		pet.model
	)
	anchor.Transparency = 1
	table.insert(pet.parts, {
		part = anchor,
		offset = CFrame.new(0, creatureTopY(pet.parts) + 1.6, 0),
		baseTransparency = 1,
		wingSide = 0,
	})

	local gui = Instance.new("BillboardGui")
	gui.Name = "RareTag"
	gui.Size = UDim2.fromOffset(190, 44)
	gui.MaxDistance = PET_RARE_TAG_DISTANCE
	gui.LightInfluence = 0
	gui.AlwaysOnTop = true
	gui.Adornee = anchor
	gui.Parent = anchor

	local function label(name: string, text: string, color: Color3, y: number, h: number)
		local lbl = Instance.new("TextLabel")
		lbl.Name = name
		lbl.BackgroundTransparency = 1
		lbl.Font = if name == "Rarity" then BODY_FONT else DISPLAY_FONT
		lbl.Text = text
		lbl.TextColor3 = color
		lbl.TextScaled = true
		lbl.AutoLocalize = false
		lbl.TextStrokeColor3 = INK
		lbl.TextStrokeTransparency = 0.05
		lbl.Position = UDim2.fromScale(0, y)
		lbl.Size = UDim2.fromScale(1, h)
		lbl.Parent = gui
	end
	label("Name", pet.species.displayName, pet.rarityColor:Lerp(Color3.new(1, 1, 1), 0.15), 0, 0.58)
	label("Rarity", "RARE", ISLAND_GOLD, 0.6, 0.4)
	pet.tagGui = gui
end

-- Gentle sparkle trail on imported Sculta pets (procedural cel pets already pop via ink outlines)
local function addShimmer(pet: SkyPet)
	local first = pet.parts[1]
	if not first then
		return
	end
	local shimmer = Instance.new("ParticleEmitter")
	shimmer.Name = "PetShimmer"
	shimmer.Color = ColorSequence.new(Color3.new(1, 1, 1), pet.rarityColor)
	shimmer.LightEmission = 1
	shimmer.LightInfluence = 0
	shimmer.Rate = 4
	shimmer.Lifetime = NumberRange.new(0.45, 0.85)
	shimmer.Speed = NumberRange.new(0.8, 2.2)
	shimmer.SpreadAngle = Vector2.new(180, 180)
	shimmer.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.35),
		NumberSequenceKeypoint.new(1, 0),
	})
	shimmer.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.15),
		NumberSequenceKeypoint.new(1, 1),
	})
	shimmer.Parent = first.part
	pet.shimmer = shimmer
end

-- Cel-shaded Sky Pets bobbing through the corridor across all five worlds (0m -> 8,000m):
-- each world band spawns its own PetCatalog species; fly through to SNAG.
local function spawnSkyPets()
	-- Make sure ReplicatedStorage/Assets has replicated before looking for Sculta creatures
	if not game:IsLoaded() then
		game.Loaded:Wait()
	end

	-- Built off-tree and pre-posed, then parented ONCE (zero pop-in)
	local petFolder = Instance.new("Folder")
	petFolder.Name = "SkyPets"
	local posedParts: { BasePart } = {}
	local posedCFrames: { CFrame } = {}

	local rng = Random.new(777)
	local altitude = 45
	local id = 0
	while altitude < WorldLayout.MAX_WORLD_ALTITUDE do
		id += 1
		local layer = FlightConfig.getLayerForAltitude(altitude)
		local speciesIndex = pickSpeciesForWorld(layer.index, rng)
		local species = PetCatalog.getByIndex(speciesIndex)
		local bound = math.min(math.max(48, altitude * 0.35), 108)
		local lateral = rng:NextNumber(-1, 1) * math.min(bound * 0.75, 80)
		local home = corridorRel(lateral, altitude, rng:NextNumber(-4, 4))
		local phase = rng:NextNumber(0, math.pi * 2)

		local model, parts =
			LobbyController.buildCreature(petFolder, `SkyPet_{id}`, species, nil, species.scale)
		local pet: SkyPet = {
			speciesIndex = speciesIndex,
			species = species,
			home = home,
			rarityColor = speciesColor(species, 1),
			model = model,
			parts = parts,
			tagGui = nil,
			shimmer = nil,
			phase = phase,
			active = true,
			respawnAt = 0,
			worldPos = home,
			unregister = nil,
		}
		addShimmer(pet)
		if species.rarity == "Rare" then
			addRareTag(pet)
		end
		pet.worldPos = DEFAULT_SKY_ORIGIN + home
		LobbyController.poseCreature(parts, CFrame.new(pet.worldPos), 0, posedParts, posedCFrames)
		for i, part in posedParts do
			part.CFrame = posedCFrames[i]
		end
		table.clear(posedParts)
		table.clear(posedCFrames)
		registerPetHighlight(pet)
		table.insert(skyPets, pet)

		-- Pets thin out gently as the worlds spread apart higher up
		altitude += 30 + altitude * 0.035 + rng:NextNumber(0, 14)
	end
	petFolder.Parent = skyFolder
end

-- Shared FX part for snag sparkle bursts
local function ensureFx(): (BasePart, ParticleEmitter)
	if fxPart and snagEmitter then
		return fxPart, snagEmitter
	end
	local part = makeSkyPart(
		"SkyFx",
		Vector3.one * 0.2,
		Color3.new(1, 1, 1),
		Enum.Material.SmoothPlastic,
		skyFolder
	)
	part.Transparency = 1
	local emitter = Instance.new("ParticleEmitter")
	emitter.Name = "SnagSparkle"
	emitter.Enabled = false
	emitter.LightEmission = 1
	emitter.LightInfluence = 0
	emitter.Lifetime = NumberRange.new(0.4, 0.8)
	emitter.Speed = NumberRange.new(10, 26)
	emitter.SpreadAngle = Vector2.new(180, 180)
	emitter.Drag = 4
	emitter.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.9),
		NumberSequenceKeypoint.new(1, 0),
	})
	emitter.Parent = part
	fxPart = part
	snagEmitter = emitter
	return part, emitter
end

local function burstAt(pos: Vector3, color: Color3, count: number)
	local part, emitter = ensureFx()
	part.CFrame = CFrame.new(pos)
	emitter.Color = ColorSequence.new(Color3.new(1, 1, 1), color)
	emitter:Emit(count)
end

local POPUP_TWEEN = TweenInfo.new(0.9, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
local POPUP_POP = TweenInfo.new(0.22, Enum.EasingStyle.Back, Enum.EasingDirection.Out)

-- Floating punchy world text ("+1 PET!", "BOOST!", "FULL! REEL IN") that pops and drifts up.
local function showPopup(pos: Vector3, text: string, color: Color3)
	local holder =
		makeSkyPart("Popup", Vector3.one * 0.2, color, Enum.Material.SmoothPlastic, skyFolder)
	holder.Transparency = 1
	holder.CFrame = CFrame.new(pos)

	local gui = Instance.new("BillboardGui")
	gui.Size = UDim2.fromOffset(260, 64)
	gui.StudsOffset = Vector3.new(0, 2.5, 0)
	gui.AlwaysOnTop = true
	gui.LightInfluence = 0
	gui.Parent = holder

	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Font = DISPLAY_FONT
	label.TextSize = 36
	label.TextColor3 = color
	label.TextStrokeColor3 = Color3.fromRGB(30, 20, 10)
	label.TextStrokeTransparency = 0.2
	label.AutoLocalize = false
	label.Text = text
	label.Parent = gui

	local scale = Instance.new("UIScale")
	scale.Scale = 0.4
	scale.Parent = label

	TweenService:Create(scale, POPUP_POP, { Scale = 1.1 }):Play()
	TweenService:Create(gui, POPUP_TWEEN, { StudsOffset = Vector3.new(0, 7, 0) }):Play()
	local fade = TweenService:Create(
		label,
		TweenInfo.new(0.5, Enum.EasingStyle.Quad, Enum.EasingDirection.In, 0, false, 0.45),
		{ TextTransparency = 1, TextStrokeTransparency = 1 }
	)
	fade:Play()
	fade.Completed:Once(function()
		holder:Destroy()
	end)
end

local function playBoostFx(rig: KiteRig?, kitePos: Vector3)
	if rig then
		rig.gustEmitter:Emit(24)
	end
	CameraController.triggerPunch(0.7, 6)
	SoundEffects.playGust()
	showEventBanner("BOOST!", "Catching the tailwind!", Color3.fromRGB(255, 214, 72), 0.9, false)
	showPopup(kitePos, "BOOST!", Color3.fromRGB(255, 214, 72))
end

-- Ambient rival sky kites soaring through Breeze, Cloud, Storm and Aurora so every world feels
-- alive. Each bot is anchored on its own world's island level (not the Lobby far below).
local updateBotKites: (skyOrigin: Vector3, cfg: FlightConfig.FlightConfigData) -> ()

local function spawnBotKites()
	-- Built off-tree and pre-posed, then parented ONCE (zero pop-in)
	local botFolder = Instance.new("Folder")
	botFolder.Name = "BotKites"

	local defs = {
		{
			alt = 600,
			anchorAlt = 450,
			lat = -68,
			sweep = 40,
			speed = 0.4,
			phase = 0.3,
			anchor = Vector3.new(-115, -4, -60),
		},
		{
			alt = 1650,
			anchorAlt = 1350,
			lat = 74,
			sweep = 56,
			speed = 0.33,
			phase = 2.1,
			anchor = Vector3.new(120, -4, -80),
		},
		{
			alt = 3300,
			anchorAlt = 2850,
			lat = -66,
			sweep = 70,
			speed = 0.28,
			phase = 4.2,
			anchor = Vector3.new(-130, -4, -100),
		},
		{
			alt = 5600,
			anchorAlt = 5000,
			lat = 70,
			sweep = 80,
			speed = 0.25,
			phase = 1.2,
			anchor = Vector3.new(125, -4, -120),
		},
	}

	local botColors = {
		{ Color3.fromRGB(48, 220, 172), Color3.fromRGB(248, 230, 118) },
		{ Color3.fromRGB(62, 168, 255), Color3.fromRGB(165, 224, 255) },
		{ Color3.fromRGB(172, 86, 255), Color3.fromRGB(255, 162, 232) },
		{ Color3.fromRGB(255, 108, 214), Color3.fromRGB(124, 252, 255) },
	}

	local starterKiteTpl = requireKiteTemplate("StarterKite")
	local sovereignKiteTpl = requireKiteTemplate("StormSovereign")

	for idx, def in defs do
		local model = Instance.new("Model")
		model.Name = `BotKite_{idx}`
		model.Parent = botFolder

		local anchorPart = makeSkyPart(
			"BotAnchor",
			Vector3.one * 0.2,
			Color3.new(1, 1, 1),
			Enum.Material.SmoothPlastic,
			model
		)
		anchorPart.Transparency = 1

		local a0 = Instance.new("Attachment")
		a0.Name = "Attachment0"
		a0.Parent = anchorPart

		local tpl = if def.anchorAlt >= 2850 then sovereignKiteTpl else starterKiteTpl
		local built = buildImportedKite(model, tpl)

		local a1 = Instance.new("Attachment")
		a1.Name = "Attachment1"
		a1.Parent = built.bridlePart

		local pair = botColors[((idx - 1) % #botColors) + 1]
		attachTailRibbon(built.tailPart, pair[1], pair[2], true)

		local beam = Instance.new("Beam")
		beam.Attachment0 = a0
		beam.Attachment1 = a1
		beam.FaceCamera = true
		beam.LightInfluence = 0
		beam.LightEmission = 0.35
		beam.Segments = 8
		beam.Width0 = 0.05
		beam.Width1 = 0.08
		beam.Color = ColorSequence.new(Color3.fromRGB(220, 238, 255))
		beam.Transparency = NumberSequence.new(0.45)
		beam.Parent = anchorPart

		table.insert(botKites, {
			parts = built.parts,
			anchorPart = anchorPart,
			anchorAttach = a0,
			bridleAttach = a1,
			bridleOffset = built.bridleOffset,
			beam = beam,
			baseAlt = def.alt,
			anchorAlt = def.anchorAlt,
			baseLat = def.lat,
			sweepAmp = def.sweep,
			speed = def.speed,
			phase = def.phase,
			anchorOffset = def.anchor,
		})
	end

	-- Pre-pose every bot kite, bridle & string from the default sky origin while still off-tree
	table.clear(bulkParts)
	table.clear(bulkCFrames)
	updateBotKites(DEFAULT_SKY_ORIGIN, FlightTuning.get())
	for i, part in bulkParts do
		part.CFrame = bulkCFrames[i]
	end
	table.clear(bulkParts)
	table.clear(bulkCFrames)
	botFolder.Parent = skyFolder
end

function updateBotKites(skyOrigin: Vector3, cfg: FlightConfig.FlightConfigData)
	local t = visualClock
	local windFwd = Vector3.new(cfg.WIND_X, 0, cfg.WIND_Z)
	for _, bot in botKites do
		local lat = bot.baseLat + math.sin(t * bot.speed + bot.phase) * bot.sweepAmp
		local alt = bot.baseAlt + math.sin(t * bot.speed * 1.4 + bot.phase) * 28
		local velLat = math.cos(t * bot.speed + bot.phase) * bot.sweepAmp * bot.speed
		local kitePos = skyOrigin + corridorRel(lat, alt, 0)
		-- Anchor on the bot's own world island level (matching the corridor's downwind slope)
		local p0 = skyOrigin
			+ Vector3.new(0, bot.anchorAlt, 0)
			+ windFwd * (bot.anchorAlt * cfg.DOWNWIND_SLOPE)
			+ bot.anchorOffset

		local roll = math.clamp(-velLat / 45, -1, 1) * math.rad(34)
		local baseLookYaw = math.atan2(-cfg.WIND_X, -cfg.WIND_Z)
		local cf = CFrame.new(kitePos) * CFrame.fromOrientation(math.rad(28), baseLookYaw, roll)

		for _, spec in bot.parts do
			table.insert(bulkParts, spec.part)
			table.insert(bulkCFrames, cf * spec.offset)
		end

		local bridleCf = cf * bot.bridleOffset
		local bridlePos = bridleCf.Position

		bot.anchorPart.CFrame = CFrame.new(p0)
		local curve = FlightSim.computeBeamCurve(
			p0.X,
			p0.Y,
			p0.Z,
			bridlePos.X,
			bridlePos.Y,
			bridlePos.Z,
			0.65,
			0,
			cfg
		)
		bot.anchorAttach.WorldCFrame =
			makeOrthoCFrameFromAxis(p0, Vector3.new(curve.a0x, curve.a0y, curve.a0z))
		bot.bridleAttach.CFrame = bridleCf:ToObjectSpace(
			makeOrthoCFrameFromAxis(bridlePos, Vector3.new(curve.a1x, curve.a1y, curve.a1z))
		)
		bot.beam.CurveSize0 = curve.curve0
		bot.beam.CurveSize1 = curve.curve1
	end
end

-- Dynamic altitude sky & lighting across the widely-spaced worlds:
-- 0m Golden Sunset Harbor -> 450m Crisp Breeze -> 1350m Vivid Cloud Sea ->
-- 2850m Moody Indigo Storm Citadel (distant lightning!) -> 5000m+ magenta-cyan Aurora Crown.
local function initDynamicLighting()
	local existingAtm = Lighting:FindFirstChildOfClass("Atmosphere")
	if existingAtm then
		skyAtmosphere = existingAtm
	else
		local atm = Instance.new("Atmosphere")
		atm.Parent = Lighting
		skyAtmosphere = atm
	end

	local existingCc = Lighting:FindFirstChild("SkyColorCorrection")
	if existingCc and existingCc:IsA("ColorCorrectionEffect") then
		skyColorCorrection = existingCc
	else
		local cc = Instance.new("ColorCorrectionEffect")
		cc.Name = "SkyColorCorrection"
		cc.Parent = Lighting
		skyColorCorrection = cc
	end
	nextLightningTime = os.clock() + 4.5
end

local function updateDynamicLighting(altitude: number, dt: number, nowClock: number)
	-- Keyframe blends: Harbor -> Breeze (0..450m), Breeze -> Cloud Sea (450..1350m),
	-- Cloud Sea -> Storm (1850..2850m), Storm -> Aurora (4200..5000m)
	local tBreeze = math.clamp(altitude / 450, 0, 1)
	local tCloud = math.clamp((altitude - 450) / 900, 0, 1)
	local tStorm = math.clamp((altitude - 1850) / 1000, 0, 1)
	local tAurora = math.clamp((altitude - 4200) / 800, 0, 1)

	local clockTime = 17.55 - tBreeze * 0.45 - tCloud * 1.1 + tStorm * 3.15 + tAurora * 2.4
	local baseBrightness = 2.6 + tCloud * 0.35 - tStorm * 1.45 + tAurora * 0.75

	local atmColor = Color3.fromRGB(255, 198, 154)
		:Lerp(Color3.fromRGB(238, 214, 198), tBreeze)
		:Lerp(Color3.fromRGB(168, 210, 255), tCloud)
		:Lerp(Color3.fromRGB(48, 56, 102), tStorm)
		:Lerp(Color3.fromRGB(214, 112, 255), tAurora)
	local atmDecay = Color3.fromRGB(186, 112, 134)
		:Lerp(Color3.fromRGB(156, 134, 168), tBreeze)
		:Lerp(Color3.fromRGB(82, 126, 204), tCloud)
		:Lerp(Color3.fromRGB(22, 26, 58), tStorm)
		:Lerp(Color3.fromRGB(64, 236, 255), tAurora)
	local atmDensity = 0.27 - tCloud * 0.04 + tStorm * 0.16 - tAurora * 0.12
	local atmHaze = 1.45 - tCloud * 0.45 + tStorm * 1.55 - tAurora * 1.2

	local ccTint = Color3.fromRGB(255, 246, 236)
		:Lerp(Color3.fromRGB(255, 252, 248), tBreeze)
		:Lerp(Color3.fromRGB(242, 250, 255), tCloud)
		:Lerp(Color3.fromRGB(220, 228, 255), tStorm)
		:Lerp(Color3.fromRGB(255, 226, 252), tAurora)

	-- Distant lightning flashes inside the Storm Citadel band only (2,750m..~4,600m)
	if altitude >= 2750 and tAurora < 0.5 and nowClock >= nextLightningTime then
		stormFlashAlpha = 1.0
		nextLightningTime = nowClock + 4.5 + math.random() * 4.5
	end
	if stormFlashAlpha > 0.01 then
		stormFlashAlpha *= math.exp(-7.5 * dt)
	else
		stormFlashAlpha = 0
	end

	Lighting.ClockTime = clockTime
	Lighting.Brightness = baseBrightness + stormFlashAlpha * 2.2
	Lighting.Ambient = Color3.fromRGB(108, 86, 104)
		:Lerp(Color3.fromRGB(96, 112, 138), tCloud)
		:Lerp(Color3.fromRGB(54, 62, 96), tStorm)
		:Lerp(Color3.fromRGB(122, 84, 168), tAurora)

	if skyAtmosphere then
		skyAtmosphere.Color = atmColor:Lerp(Color3.fromRGB(215, 232, 255), stormFlashAlpha * 0.65)
		skyAtmosphere.Decay = atmDecay
		skyAtmosphere.Density = atmDensity
		skyAtmosphere.Haze = atmHaze
	end
	if skyColorCorrection then
		skyColorCorrection.TintColor = ccTint
		skyColorCorrection.Saturation = 0.14 - tStorm * 0.08 + tAurora * 0.2
		skyColorCorrection.Contrast = 0.05 + tStorm * 0.08 - tAurora * 0.03
		skyColorCorrection.Brightness = 0.02 + stormFlashAlpha * 0.25
	end
end

local function updateCloudProximityFade(camPos: Vector3)
	for _, puff in cloudPuffs do
		local dist = (puff.worldPos - camPos).Magnitude
		local targetT = puff.baseTransparency
		if dist < 26 then
			local fade = math.clamp((dist - 10) / 16, 0, 1)
			targetT = 1 - (1 - puff.baseTransparency) * fade
		end
		if math.abs(targetT - puff.lastTransparency) > 0.005 then
			puff.lastTransparency = targetT
			for _, spec in puff.parts do
				spec.part.Transparency = targetT
			end
		end
	end
end

local function placeStaticSky(anchor: Vector3)
	local anchorCf = CFrame.new(anchor)
	for _, puff in cloudPuffs do
		local worldCf = anchorCf * puff.relCf
		puff.worldPos = worldCf.Position
		for _, spec in puff.parts do
			table.insert(bulkParts, spec.part)
			table.insert(bulkCFrames, worldCf * spec.offset)
		end
	end
end

local function attrNumber(name: string, default: number): number
	local v = LOCAL_PLAYER:GetAttribute(name)
	return if typeof(v) == "number" then v else default
end

-- Authoritative levels & carry from PlayerStateSync (LobbyController), falling back to the
-- legacy player attributes until the first sync arrives.
-- Returns (params, stringLevel, serverCarryCount, carryCap, windPower).
-- windPower feeds maxAltitude & speedScale exactly like the server so prediction never drifts.
local function getLocalFlightParams(): (FlightSim.FlightParams, number, number, number, number)
	local ps = LobbyController.getPlayerState()
	local stringLevel: number
	local serverCarry: number
	local carryCap: number
	local reelLevel: number
	local windPower: number
	if ps.received then
		stringLevel = ps.stringLevel
		serverCarry = #ps.carriedPets
		carryCap = math.max(1, ps.carryCap)
		reelLevel = ps.reelLevel
		windPower = ps.windPower
	else
		stringLevel = attrNumber("StringLevel", 1)
		serverCarry = attrNumber("CarryCount", 0)
		carryCap = math.max(1, attrNumber("CarryCap", 4))
		reelLevel = attrNumber("ReelLevel", 1)
		windPower = attrNumber("WindPower", 0)
	end

	local params: FlightSim.FlightParams = {
		maxAltitude = math.max(
			FlightConfig.maxAltitudeForStringLevel(stringLevel, windPower),
			localBaseAlt + 150
		),
		carryFraction = math.clamp(serverCarry / carryCap, 0, 1),
		isPvP = localState.altitudeY >= FlightConfig.PVP_ALTITUDE,
		reelLevel = reelLevel,
		stringLevel = stringLevel,
		windPower = windPower,
		launchBaseAltitude = localBaseAlt,
	}
	return params, stringLevel, serverCarry, carryCap, windPower
end

local function recordPredictionHistory(seq: number, rx: number, ry: number, rz: number)
	local idx = (seq % HISTORY_CAPACITY) + 1
	historyRing[idx] = {
		seq = seq,
		rx = rx,
		ry = ry,
		rz = rz,
	}
end

local function lookupPredictionHistory(ackSeq: number): PredictedRecord?
	local idx = (ackSeq % HISTORY_CAPACITY) + 1
	local entry = historyRing[idx]
	if entry and entry.seq == ackSeq then
		return entry
	end
	return nil
end

local function shiftHistoryAfter(ackSeq: number, dx: number, dy: number, dz: number)
	for _, entry in historyRing do
		if entry.seq == ackSeq or FlightSim.seqNewer(entry.seq, ackSeq) then
			entry.rx += dx
			entry.ry += dy
			entry.rz += dz
		end
	end
end

local function resetLocalSimulation()
	local cfg = FlightTuning.get()
	-- Starts aloft above the launch deck with a punchy takeoff burst (FlightSim.createState)
	localState = FlightSim.createState(cfg, localBaseAlt)
	localSimAccum = 0
	table.clear(historyRing)
	reconcileOffset = Vector3.zero
	pendingLocalGustDeadline = nil
	pendingLocalReelSuppressUntil = 0
	lastServerGustEpoch = nil
	lastServerReelEpoch = nil
end

local function getLocalRig(): KiteRig?
	return if localSlotId then rigsBySlot[localSlotId] else nil
end

-- Server flipped us into kite flight ([E] on a Launch Pad): lock controls, switch to the chase
-- camera and start a fresh sim at the launch world's base altitude.
local function beginLocalFlight()
	localIsFlying = true
	resetLocalSimulation()
	pendingTakeoffFx = true
	SoundEffects.playLaunch()
	InputController.setFlightActive(true)
	CameraController.setFlightActive(true)
	LobbyController.setLocalFlying(true)
end

-- Reel-in completed or LAND [Q]: back on foot with free walking and the Custom camera.
local function endLocalFlight()
	localIsFlying = false
	pendingTakeoffFx = false
	lastSentInput = IDLE_INPUT
	table.clear(optimisticSnags)
	local rig = getLocalRig()
	if rig then
		setRigVisible(rig, false)
	end
	InputController.setFlightActive(false)
	CameraController.setFlightActive(false)
	LobbyController.setLocalFlying(false)
end

local function onSlotAssignments(assignments: {
	{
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
})
	local seen: { [number]: boolean } = {}
	local localSeen = false

	for _, info in assignments do
		seen[info.slotId] = true
		local anchor = Vector3.new(info.anchorX, info.anchorY, info.anchorZ)
		local existing: KiteRig? = rigsBySlot[info.slotId]

		if existing and (existing.gen ~= info.gen or existing.userId ~= info.userId) then
			destroyKiteRig(existing)
			rigsBySlot[info.slotId] = nil
			existing = nil
		end

		local rig: KiteRig
		if existing then
			rig = existing
			rig.anchorPos = anchor
		else
			rig = createKiteRig(info.slotId, info.gen, info.userId, anchor)
			rigsBySlot[info.slotId] = rig
		end

		local flying = info.isFlying ~= 0
		if flying ~= rig.isFlying then
			rig.isFlying = flying
			-- Drop stale poses from a previous flight so kites never streak across the sky
			table.clear(rig.snapBuffer)
			rig.hasSnapshot = false
			if not flying then
				setRigVisible(rig, false)
			end
		end
		rig.launchWorld = info.launchWorld
		rig.baseAlt = info.baseAlt

		if info.userId == LOCAL_PLAYER.UserId then
			localSeen = true
			local slotChanged = (localSlotId ~= info.slotId or localGen ~= info.gen)
			local resetChanged = (localResetEpoch ~= nil and localResetEpoch ~= info.resetEpoch)
			local newBaseAlt = math.max(0, info.baseAlt)
			local baseChanged = math.abs(newBaseAlt - localBaseAlt) > 0.01
			localSlotId = info.slotId
			localGen = info.gen
			localResetEpoch = info.resetEpoch
			localAnchorPos = anchor
			localBaseAlt = newBaseAlt

			if flying and not localIsFlying then
				beginLocalFlight()
			elseif not flying and localIsFlying then
				endLocalFlight()
			elseif flying and (slotChanged or resetChanged or baseChanged) then
				resetLocalSimulation()
			end
		end
	end

	-- Remove rigs for slots no longer assigned
	for slotId, rig in rigsBySlot do
		if not seen[slotId] then
			destroyKiteRig(rig)
			rigsBySlot[slotId] = nil
			if localSlotId == slotId then
				localSlotId = nil
				localResetEpoch = nil
			end
		end
	end

	if not localSeen and localIsFlying then
		endLocalFlight()
	end
end

local function pushRemoteSnapshot(rig: KiteRig, entry: RemoteSnapEntry)
	local buf = rig.snapBuffer
	table.insert(buf, entry)
	while #buf > REMOTE_BUFFER_MAX do
		table.remove(buf, 1)
	end
	rig.hasSnapshot = true
end

local function sampleRemoteSnapshot(rig: KiteRig, renderTime: number): RemoteSnapEntry?
	local buf = rig.snapBuffer
	local count = #buf
	if count == 0 then
		return nil
	end
	if count == 1 or renderTime <= buf[1].t then
		return buf[1]
	end
	if renderTime >= buf[count].t then
		return buf[count]
	end

	for i = 1, count - 1 do
		local a = buf[i]
		local b = buf[i + 1]
		if renderTime >= a.t and renderTime <= b.t then
			local span = math.max(1e-4, b.t - a.t)
			local alpha = math.clamp((renderTime - a.t) / span, 0, 1)
			return {
				t = renderTime,
				rx = a.rx + (b.rx - a.rx) * alpha,
				ry = a.ry + (b.ry - a.ry) * alpha,
				rz = a.rz + (b.rz - a.rz) * alpha,
				yaw = a.yaw + (b.yaw - a.yaw) * alpha,
				pitch = a.pitch + (b.pitch - a.pitch) * alpha,
				roll = a.roll + (b.roll - a.roll) * alpha,
				tension = a.tension + (b.tension - a.tension) * alpha,
				flags = b.flags,
			}
		end
	end

	return buf[count]
end

local function onKiteSnapshots(data: {
	seq: number,
	ackSeq: number,
	kites: {
		{
			slotId: number,
			gen: number,
			rx: number,
			ry: number,
			rz: number,
			yaw: number,
			pitch: number,
			roll: number,
			tension: number,
			flags: number,
		}
	},
})
	if hasReceivedSnap and not FlightSim.seqNewer(data.seq, lastSnapSeq) then
		return
	end
	hasReceivedSnap = true
	lastSnapSeq = data.seq

	local cfg = FlightTuning.get()
	local qScale = cfg.POS_QUANT_SCALE
	local nowClock = os.clock()

	for _, snap in data.kites do
		local rig = rigsBySlot[snap.slotId]
		if not rig or rig.gen ~= snap.gen then
			continue
		end

		local sRx = FlightSim.dequantizePos(snap.rx, qScale)
		local sRy = FlightSim.dequantizePos(snap.ry, qScale)
		local sRz = FlightSim.dequantizePos(snap.rz, qScale)

		if rig.isLocal then
			if not localIsFlying or localSlotId ~= snap.slotId or localGen ~= snap.gen then
				continue
			end
			-- 1. Epoch-based boost sync (prevents C2 double-boost & confirms I3 predicted boosts)
			local srvGustEpoch = FlightConfig.unpackGustEpoch(snap.flags)
			if lastServerGustEpoch == nil then
				lastServerGustEpoch = srvGustEpoch
			elseif srvGustEpoch ~= lastServerGustEpoch then
				lastServerGustEpoch = srvGustEpoch
				if pendingLocalGustDeadline ~= nil then
					-- Server confirmed our locally predicted boost!
					pendingLocalGustDeadline = nil
				else
					-- Server triggered a boost we hadn't predicted locally
					if FlightSim.triggerGust(localState, cfg, true) then
						playBoostFx(
							rig,
							localAnchorPos
								+ Vector3.new(localState.rx, localState.ry, localState.rz)
						)
					end
				end
			end

			-- 2. Epoch-based Reel sync (prevents C3 phantom re-reel after banking)
			local srvReelEpoch = FlightConfig.unpackReelEpoch(snap.flags)
			if lastServerReelEpoch == nil then
				lastServerReelEpoch = srvReelEpoch
			elseif srvReelEpoch ~= lastServerReelEpoch then
				lastServerReelEpoch = srvReelEpoch
				if nowClock >= pendingLocalReelSuppressUntil and localState.mode ~= "Reeling" then
					local params = getLocalFlightParams()
					FlightSim.startReel(localState, params, cfg)
				end
			end

			-- 3. Tick-accurate reconciliation (prevents C4 sawtooth jitter & unbounded drift).
			-- Skip during Reeling because both client and server deterministically ease to LAUNCH_ALTITUDE.
			local srvReeling = bit32.btest(snap.flags, FlightConfig.FLAG_SNAP_REELING)
			local hist = lookupPredictionHistory(data.ackSeq)
			if hist and localState.mode ~= "Reeling" and not srvReeling then
				local errVec = Vector3.new(sRx - hist.rx, sRy - hist.ry, sRz - hist.rz)
				local errMag = errVec.Magnitude
				local params = getLocalFlightParams()

				if errMag > cfg.RECONCILE_SNAP_DIST then
					-- Large divergence: snap authoritative state & clear stale history
					localState.rx = sRx
					localState.ry = sRy
					localState.rz = sRz
					local snapMin = localBaseAlt + cfg.MIN_ALTITUDE
					localState.altitudeY = math.clamp(
						sRy + localBaseAlt,
						snapMin,
						math.max(snapMin + 10, params.maxAltitude)
					)
					local rightX = -cfg.WIND_Z
					local rightZ = cfg.WIND_X
					localState.lateralX = sRx * rightX + sRz * rightZ
					localState.downwindDist = math.max(4, sRx * cfg.WIND_X + sRz * cfg.WIND_Z)
					table.clear(historyRing)
					reconcileOffset = Vector3.zero
				elseif errMag > cfg.RECONCILE_THRESHOLD then
					-- Shift local sim + newer history by the ACTUAL clamped delta so visual
					-- stays continuous even right at altitude or lateral bounds.
					local prevRx, prevRy, prevRz = localState.rx, localState.ry, localState.rz
					FlightSim.applyPositionDelta(
						localState,
						errVec.X,
						errVec.Y,
						errVec.Z,
						cfg,
						params.maxAltitude
					)
					local appliedX = localState.rx - prevRx
					local appliedY = localState.ry - prevRy
					local appliedZ = localState.rz - prevRz
					shiftHistoryAfter(data.ackSeq, appliedX, appliedY, appliedZ)
					reconcileOffset -= Vector3.new(appliedX, appliedY, appliedZ)
				end
			end
		else
			pushRemoteSnapshot(rig, {
				t = nowClock,
				rx = sRx,
				ry = sRy,
				rz = sRz,
				yaw = FlightSim.dequantizeAngle(snap.yaw),
				pitch = FlightSim.dequantizeAngle(snap.pitch),
				roll = FlightSim.dequantizeAngle(snap.roll),
				tension = FlightSim.dequantizeTension(snap.tension),
				flags = snap.flags,
			})
		end
	end
end

local function updateKiteRigVisual(
	rig: KiteRig,
	kiteWorldPos: Vector3,
	yaw: number,
	pitch: number,
	roll: number,
	tension: number,
	carryFrac: number,
	carryCount: number,
	atCap: boolean,
	gustActive: boolean,
	reeling: boolean,
	cfg: FlightConfig.FlightConfigData,
	camPos: Vector3
)
	setRigVisible(rig, true)

	-- Visual-only Perlin flutter (crisper & tighter when tension is high, softer sway on GLIDE)
	local flutterAmp = 0.28 + (1 - tension) * 0.55 + carryFrac * 0.35
	local t = visualClock
	local nX = math.noise(t * 2.1, rig.noiseSeed, 0) * flutterAmp
	local nY = math.noise(t * 2.6, 0, rig.noiseSeed) * flutterAmp * 0.7
	local flutterRoll = math.noise(t * 3.2, rig.noiseSeed, 4.7) * math.rad(4 + (1 - tension) * 6)

	-- Tension thrum vibration at altitude cap or full load
	local thrumX = 0
	if (atCap or carryFrac >= 0.99) and tension > 0.72 then
		thrumX = math.sin(t * 48) * 0.22
	end

	local visualPos = kiteWorldPos + Vector3.new(nX + thrumX, nY, 0)

	-- With wind (0, -1), yaw = 0 places local +Z facing the camera at +Z; bank & yaw signs align cleanly.
	local baseLookYaw = math.atan2(-cfg.WIND_X, -cfg.WIND_Z)
	local kiteCFrame = CFrame.new(visualPos)
		* CFrame.fromOrientation(pitch, baseLookYaw + yaw, roll + flutterRoll)

	for _, spec in rig.parts do
		table.insert(bulkParts, spec.part)
		table.insert(bulkCFrames, kiteCFrame * spec.offset)
	end

	-- Keep anchor helper synced in ClientSkyEntities (for local player, follow HRP if free-cam unlocked)
	local p0 = rig.anchorPos
	if rig.isLocal and InputController.isFreeCamera() and LOCAL_PLAYER.Character then
		local hrp = LOCAL_PLAYER.Character:FindFirstChild("HumanoidRootPart")
		if hrp and hrp:IsA("BasePart") then
			p0 = hrp.Position + Vector3.new(0, 1.5, 0)
		end
	end

	-- Only write anchorPart.CFrame when anchor actually moved
	if (p0 - rig.lastAnchorApplied).Magnitude > 0.001 then
		rig.anchorPart.CFrame = CFrame.new(p0)
		rig.lastAnchorApplied = p0
	end

	-- Update Beam string using exact FlightSim.computeBeamCurve math anchored on the Sculta
	-- `bridle` part. Setting bridleAttach.CFrame in the upcoming bridleCf's local space ensures
	-- WorldCFrame lands at the exact Bezier tangent right after BulkMoveTo moves the kite parts.
	local bridleCf = kiteCFrame * rig.bridleOffset
	local bridlePos = bridleCf.Position
	local curve = FlightSim.computeBeamCurve(
		p0.X,
		p0.Y,
		p0.Z,
		bridlePos.X,
		bridlePos.Y,
		bridlePos.Z,
		tension,
		carryFrac,
		cfg
	)

	rig.anchorAttach.WorldCFrame =
		makeOrthoCFrameFromAxis(p0, Vector3.new(curve.a0x, curve.a0y, curve.a0z))
	rig.bridleAttach.CFrame = bridleCf:ToObjectSpace(
		makeOrthoCFrameFromAxis(bridlePos, Vector3.new(curve.a1x, curve.a1y, curve.a1z))
	)

	rig.beam.CurveSize0 = curve.curve0
	rig.beam.CurveSize1 = curve.curve1

	-- Crisp, taut kite string width (NEVER scaled by distant midPos so it stays razor-clean
	-- right beside the kite chase camera instead of turning into a 1.5-stud banner wall!)
	local kiteCamDist = (visualPos - camPos).Magnitude
	local nearWidth = math.clamp(
		cfg.BEAM_WIDTH_BASE + kiteCamDist * cfg.BEAM_WIDTH_DIST_FACTOR,
		cfg.BEAM_WIDTH_BASE,
		cfg.BEAM_WIDTH_MAX
	)
	if gustActive then
		nearWidth *= 1.35
	end
	rig.beam.Width0 = nearWidth * 0.85
	rig.beam.Width1 = nearWidth

	-- Cached Beam ColorSequence (zero per-frame allocations)
	local colorKey = if gustActive
		then 4
		elseif carryFrac >= 0.99 or atCap then 3
		elseif carryFrac > 0 then 2
		else 1
	if colorKey ~= rig.lastBeamColorKey then
		rig.lastBeamColorKey = colorKey
		if colorKey == 4 then
			rig.beam.Color = BEAM_COLOR_GUST
		elseif colorKey == 3 then
			rig.beam.Color = BEAM_COLOR_HEAVY
		elseif colorKey == 2 then
			rig.beam.Color = BEAM_COLOR_CARRY
		else
			rig.beam.Color = BEAM_COLOR_NORMAL
		end
	end

	rig.beam.TextureSpeed = if reeling then -4.0 else 0

	-- Sculta CatchCharm beads dangle visibly RIGHT BELOW THE KITE along the string chord
	-- (2.6..8.6 studs down toward anchor so every snagged pet stays in clear view on screen!)
	if #rig.beads > 0 then
		local toAnchor = p0 - bridlePos
		local chordDir = if toAnchor.Magnitude > 0.01
			then toAnchor.Unit
			else Vector3.new(0, -0.7, 0.7).Unit
		for i, bead in rig.beads do
			if i <= carryCount then
				setBeadVisible(bead, true)
				local distDown = 2.6 + (i - 1) * 2.0
				local swayX = math.sin(visualClock * 3.8 + i * 1.7) * 0.35
				local bobY = math.cos(visualClock * 3.2 + i * 1.3) * 0.22
				local beadPos = bridlePos + chordDir * distDown + Vector3.new(swayX, bobY, 0)
				local beadCf = CFrame.new(beadPos)
					* CFrame.Angles(
						0,
						visualClock * 1.8 + i * 1.1,
						math.sin(visualClock * 3.8 + i * 1.7) * 0.16
					)
				for _, spec in bead.parts do
					table.insert(bulkParts, spec.part)
					table.insert(bulkCFrames, beadCf * spec.offset)
				end
			else
				setBeadVisible(bead, false)
			end
		end
	end
end

local function updateBoostHoops(serverTime: number, anchorPos: Vector3)
	for _, hv in hoopVisuals do
		local baseCf = hoopBaseCFrame(hv.def, serverTime, anchorPos)
		for i, part in hv.parts do
			table.insert(bulkParts, part)
			table.insert(bulkCFrames, baseCf * hv.offsets[i])
		end
	end
end

local function distToSegment(p: Vector3, a: Vector3, b: Vector3, tMin: number): number
	local ab = b - a
	local lenSq = ab:Dot(ab)
	if lenSq < 1e-6 then
		return (p - a).Magnitude
	end
	local t = math.clamp((p - a):Dot(ab) / lenSq, tMin, 1)
	return (p - (a + ab * t)).Magnitude
end

-- Server carriedPets grew => drop the oldest optimistic snags it absorbed; shrank => banked/reset.
local function absorbServerCarry(serverCarry: number, nowClock: number)
	if serverCarry < lastServerCarry then
		table.clear(optimisticSnags)
	elseif serverCarry > lastServerCarry then
		for _ = 1, serverCarry - lastServerCarry do
			if #optimisticSnags == 0 then
				break
			end
			table.remove(optimisticSnags, 1)
		end
	end
	lastServerCarry = serverCarry
	for i = #optimisticSnags, 1, -1 do
		if nowClock >= optimisticSnags[i].expireAt then
			table.remove(optimisticSnags, i)
		end
	end
end

-- Worlds already unlocked on the server never replay the local discovery celebration
local function refreshDiscoveredFromMask()
	local mask = LobbyController.getPlayerState().unlockedWorldsMask
	if mask == lastSeenWorldsMask then
		return
	end
	lastSeenWorldsMask = mask
	for i = 1, #ISLANDS do
		if FlightConfig.isWorldUnlockedInMask(mask, i) then
			discoveredIslands[i] = true
		end
	end
end

-- Snag: authoritative request to the server + immediate juicy local sparkle, popup & punch
local function requestSnag(
	speciesIndex: number,
	worldPos: Vector3,
	shownCarry: number,
	carryCap: number,
	nowClock: number
)
	table.insert(optimisticSnags, {
		speciesIndex = speciesIndex,
		expireAt = nowClock + OPTIMISTIC_SNAG_SECONDS,
	})
	NetClient.RequestSnagPet.fire({ speciesIndex = speciesIndex, altitude = localState.altitudeY })

	local species = PetCatalog.getByIndex(speciesIndex)
	local color = speciesColor(species, 1)
	burstAt(worldPos, color, 38)
	CameraController.triggerPunch(0.55, 3.5)
	-- Climbs a musical scale with each catch on this flight
	SoundEffects.playCatch(shownCarry + 1)
	showEventBanner(
		`+1 {species.displayName}! (+${species.reelBonus})`,
		`Pets {math.min(carryCap, shownCarry + 1)}/{carryCap}  •  Reel in to bank!`,
		color,
		1.45,
		false
	)
	showPopup(worldPos, "+1 PET!", Color3.fromRGB(255, 232, 110))
end

local function snagPet(pet: SkyPet, nowClock: number, shownCarry: number, carryCap: number)
	pet.active = false
	pet.respawnAt = nowClock + PET_RESPAWN_SECONDS
	setPetVisible(pet, false)
	unregisterPetHighlight(pet)
	requestSnag(pet.speciesIndex, pet.worldPos, shownCarry, carryCap, nowClock)
end

local function updateSkyPets(
	nowClock: number,
	skyOrigin: Vector3,
	stringAnchor: Vector3,
	kitePos: Vector3,
	viewAltitude: number,
	canSnag: boolean,
	effectiveCarry: number,
	carryCap: number,
	forceAll: boolean
)
	local t = visualClock
	-- Wider animation window higher up where pets are spaced further apart
	local window = math.max(PET_ANIM_WINDOW, viewAltitude * 0.12)
	for _, pet in skyPets do
		if not pet.active then
			if nowClock >= pet.respawnAt then
				pet.active = true
				setPetVisible(pet, true)
				registerPetHighlight(pet)
			else
				continue
			end
		end

		if not forceAll and math.abs(pet.home.Y - viewAltitude) > window then
			continue
		end

		local ph = pet.phase
		local bob = Vector3.new(math.sin(t * 0.45 + ph) * 4, math.sin(t * 1.7 + ph) * 1.6, 0)
		pet.worldPos = skyOrigin + pet.home + bob
		local petCf = CFrame.new(pet.worldPos) * CFrame.Angles(0, math.sin(t * 0.8 + ph) * 0.35, 0)
		local flap = math.sin(t * 9 + ph) * math.rad(32)
		LobbyController.poseCreature(pet.parts, petCf, flap, bulkParts, bulkCFrames)

		if canSnag then
			local hitKite = (pet.worldPos - kitePos).Magnitude <= PET_SNAG_RADIUS
			local hitString = not hitKite
				and distToSegment(pet.worldPos, stringAnchor, kitePos, 0.5)
					<= PET_STRING_SNAG_RADIUS
			if hitKite or hitString then
				if effectiveCarry >= carryCap then
					if nowClock - lastFullPopup > FULL_POPUP_COOLDOWN then
						lastFullPopup = nowClock
						SoundEffects.playCarryFull()
						showPopup(kitePos, "FULL! REEL IN", Color3.fromRGB(255, 140, 80))
					end
				else
					snagPet(pet, nowClock, effectiveCarry, carryCap)
					effectiveCarry += 1
				end
			end
		end
	end
end

-- Local reel-in completion FX (the server's Banked WorldNotification carries the payout banner)
local function onLocalBanked(shownCarry: number)
	if shownCarry <= 0 then
		return
	end
	local kitePos = localAnchorPos + Vector3.new(localState.rx, localState.ry, localState.rz)
	burstAt(kitePos, Color3.fromRGB(118, 245, 162), 45)
	CameraController.triggerPunch(0.65, 4)
	showPopup(kitePos, "BANKED!", Color3.fromRGB(118, 245, 162))
end

-- First time the kite rises into a new world: punch, gold sparkles, popup + banner
-- (the server's NewWorld WorldNotification owns the actual unlock & discovery payout).
local function checkIslandDiscovery(altitude: number, kitePos: Vector3)
	local newest = 0
	for i = 2, #ISLANDS do
		if not discoveredIslands[i] and altitude >= ISLANDS[i].altitude then
			discoveredIslands[i] = true
			newest = i
		end
	end
	if newest == 0 then
		return
	end
	local island = ISLANDS[newest]
	CameraController.triggerPunch(0.8, 7)
	SoundEffects.playNewWorld()
	burstAt(kitePos, ISLAND_GOLD, 70)
	burstAt(kitePos + Vector3.new(0, 3, 0), island.color, 40)
	showPopup(kitePos, "NEW WORLD!", ISLAND_GOLD)
	showEventBanner(
		`NEW WORLD! {island.name}`,
		`Discovery Bonus +${island.bonus}!`,
		ISLAND_GOLD,
		2.6,
		true
	)
end

local function setCaughtSlot(i: number, color: Color3, value: number, label: string)
	local slot = caughtSlots[i]
	if slot then
		slot.color = color
		slot.value = value
		slot.label = label
	else
		caughtSlots[i] = { color = color, value = value, label = label }
	end
end

-- Mirror server carriedPets (+ optimistic snags) into the reusable HUD slots & string beads
local function syncCaughtSlots(shown: number, rig: KiteRig?)
	local ps = LobbyController.getPlayerState()
	local serverPets = ps.carriedPets
	local serverCount = if ps.received then #serverPets else lastServerCarry
	for i = 1, shown do
		local color = FALLBACK_SLOT_COLOR
		local value = FALLBACK_SLOT_VALUE
		local label = "PET"
		local entry = if ps.received then serverPets[i] else nil
		if entry then
			local species = PetCatalog.getByIndex(entry.speciesIndex)
			color = speciesColor(species, entry.mutationIndex)
			value = PetCatalog.computeReelBonus(
				entry.speciesIndex,
				entry.mutationIndex,
				entry.sizeQ / 100
			)
			label = species.slotLabel
		else
			local snag = optimisticSnags[i - serverCount]
			if snag then
				local species = PetCatalog.getByIndex(snag.speciesIndex)
				color = speciesColor(species, 1)
				value = species.reelBonus
				label = species.slotLabel
			end
		end
		setCaughtSlot(i, color, value, label)
		local bead = if rig then rig.beads[i] else nil
		local gem = if bead then bead.glowGem else nil
		if gem and gem.Color ~= color then
			gem.Color = color
		end
	end
	for i = #caughtSlots, shown + 1, -1 do
		caughtSlots[i] = nil
	end
end

-- Virtual sky origin: the point the floating worlds, hoops, clouds, sky pets & bot kites are laid
-- out from (Y = 0m altitude), aligned so a kite launched from `anchor` at `baseAlt` flies through
-- exactly the same sky regardless of which world deck it left from.
local function computeSkyOrigin(
	anchor: Vector3,
	baseAlt: number,
	cfg: FlightConfig.FlightConfigData
): Vector3
	local fwd = Vector3.new(cfg.WIND_X, 0, cfg.WIND_Z)
	return anchor - Vector3.new(0, baseAlt, 0) - fwd * (baseAlt * cfg.DOWNWIND_SLOPE)
end

-- On foot: the current world's Launch Deck stands in for the anchor so the majestic floating
-- worlds & clouds hang overhead exactly where you'll fly through them.
local function footSkyOrigin(
	worldIndex: number,
	cfg: FlightConfig.FlightConfigData
): (Vector3, number)
	local island = WorldLayout.getWorldIsland(worldIndex)
	local deck = Vector3.new(island.deckX, island.deckY, island.deckZ)
	return computeSkyOrigin(deck, island.altitude, cfg), island.altitude
end

local WIND_RATES: { [number]: number } = { [0] = 0, [1] = 22, [2] = 48, [3] = 80, [4] = 110 }
local WIND_SPEEDS: { [number]: NumberRange } = {
	[0] = NumberRange.new(38, 60),
	[1] = NumberRange.new(34, 52),
	[2] = NumberRange.new(44, 66),
	[3] = NumberRange.new(58, 86),
	[4] = NumberRange.new(64, 96),
}

local KiteController = {}

function KiteController.init()
	FlightTuning.init()
	if not game:IsLoaded() then
		game.Loaded:Wait()
	end

	local existing = workspace:FindFirstChild("ClientSkyEntities")
	if existing and existing:IsA("Folder") then
		skyFolder = existing
	else
		skyFolder = Instance.new("Folder")
		skyFolder.Name = "ClientSkyEntities"
		skyFolder.Parent = workspace
	end

	initDynamicLighting()
	spawnBoostHoops()
	spawnSkyClouds()
	spawnSkyPets()
	spawnBotKites()

	NetClient.SlotAssignments.on(onSlotAssignments)
	NetClient.KiteSnapshots.on(onKiteSnapshots)

	-- Tracker spans 0m -> 8,000m (Aurora crown node with headroom above it)
	InputController.setIslands(ISLANDS, WorldLayout.MAX_WORLD_ALTITUDE)

	InputController.setCallbacks({
		onReel = function()
			if not localIsFlying then
				return
			end
			local cfg = FlightTuning.get()
			local params = getLocalFlightParams()
			if FlightSim.startReel(localState, params, cfg) then
				-- Suppress server reel echo for this reel so C3 cannot trigger twice
				pendingLocalReelSuppressUntil = os.clock() + localState.reelDuration + 0.5
				SoundEffects.playReelStart()
				NetClient.RequestReel.fire(nil)
			end
		end,
		onRequestUpgrade = function(kind: number)
			-- Lobby Upgrades window: server validates cost/max and answers with a banner
			if not localIsFlying and kind >= 1 and kind <= 4 then
				NetClient.RequestUpgrade.fire({ upgradeKind = math.floor(kind) })
			end
		end,
		onExitFlight = function()
			-- Server owns isFlying: SlotAssignments flips us back on foot (endLocalFlight)
			if localIsFlying then
				NetClient.RequestExitFlight.fire(nil)
			end
		end,
		onReturnLobby = function()
			if not localIsFlying then
				NetClient.RequestPortalTeleport.fire({ worldIndex = 1 })
			end
		end,
		onCycleCarry = function()
			-- Studio C: fake a real snag (cycles all 15 species); empties carry when full
			if not RunService:IsStudio() or not localIsFlying then
				return
			end
			local _, _, serverCarry, carryCap = getLocalFlightParams()
			local shown = math.min(carryCap, serverCarry + #optimisticSnags)
			if shown >= carryCap then
				table.clear(optimisticSnags)
				NetClient.DebugFlightControl.fire({ action = 2, value = 0 })
				return
			end
			debugSpeciesIndex = debugSpeciesIndex % #PetCatalog.SPECIES + 1
			requestSnag(
				debugSpeciesIndex,
				localAnchorPos + Vector3.new(localState.rx, localState.ry, localState.rz),
				shown,
				carryCap,
				os.clock()
			)
		end,
		onTriggerGust = function()
			if RunService:IsStudio() and localIsFlying then
				local cfg = FlightTuning.get()
				if FlightSim.triggerGust(localState, cfg, true) then
					local confirmWindow =
						math.max(cfg.GUST_CONFIRM_TIMEOUT, LOCAL_PLAYER:GetNetworkPing() * 2 + 0.18)
					pendingLocalGustDeadline = os.clock() + confirmWindow
					playBoostFx(
						getLocalRig(),
						localAnchorPos + Vector3.new(localState.rx, localState.ry, localState.rz)
					)
				end
				NetClient.DebugFlightControl.fire({ action = 3, value = 1 })
			end
		end,
		onToggleFreeCamera = function(free: boolean)
			CameraController.setFreeMode(free)
			-- Only while flying: the server's action 4 re-locks the character when value = 0
			if RunService:IsStudio() and localIsFlying then
				NetClient.DebugFlightControl.fire({ action = 4, value = if free then 1 else 0 })
			end
		end,
		onDebugLevelUp = function()
			-- Studio ] / = : +2 String Levels so both the slow bursty Lv1 feel and OP flight
			-- can be tested in seconds
			if not RunService:IsStudio() then
				return
			end
			local _, stringLevel, _, _, windPower = getLocalFlightParams()
			local nextLevel = math.clamp(math.floor(stringLevel) + 2, 1, 255)
			NetClient.DebugFlightControl.fire({ action = 1, value = nextLevel })
			showEventBanner(
				`DEBUG: STRING LV {nextLevel}`,
				`Cap {FlightConfig.maxAltitudeForStringLevel(nextLevel, windPower)}m  •  {string.format(
					"%.1f",
					FlightConfig.speedScaleForLevel(nextLevel, windPower)
				)}x climb`,
				Color3.fromRGB(255, 214, 72),
				1.4,
				false
			)
		end,
		onDebugAddCash = function()
			-- Studio M: DebugFlightControl.value is a u8, the server credits value * 100 (+$5,000)
			if RunService:IsStudio() then
				NetClient.DebugFlightControl.fire({ action = 5, value = 50 })
			end
		end,
	})
end

function KiteController.start()
	RunService.PreRender:Connect(function(dt: number)
		local cfg = FlightTuning.get()
		local safeDt = math.min(dt, 0.1)
		visualClock += safeDt
		local nowClock = os.clock()
		local serverTime = workspace:GetServerTimeNow()
		local ps = LobbyController.getPlayerState()
		local flying = localIsFlying and localSlotId ~= nil

		local params, stringLevel, serverCarry, carryCap, windPower = getLocalFlightParams()
		absorbServerCarry(serverCarry, nowClock)
		refreshDiscoveredFromMask()
		local shownCarry = math.min(carryCap, serverCarry + #optimisticSnags)
		local shownCarryFrac = math.clamp(shownCarry / carryCap, 0, 1)
		local speedScale = FlightConfig.speedScaleForLevel(stringLevel, windPower)
		local burstFx = false

		if flying then
			-- Cancel unconfirmed locally predicted boost (prevents I3 60-stud snap on edge graze)
			if pendingLocalGustDeadline ~= nil and nowClock >= pendingLocalGustDeadline then
				pendingLocalGustDeadline = nil
				localState.gustTimer = 0
				localState.gustCooldownTicks = 0
			end

			-- 1. Step local client-predicted FlightSim at fixed 1/60s, sampling live input EVERY tick
			-- (fixes I4 66ms latching latency and keeps tick history exact for C4 reconciliation)
			localSimAccum += math.min(safeDt, cfg.FIXED_DT * cfg.MAX_SUBSTEPS)
			local steps = 0
			while localSimAccum >= cfg.FIXED_DT and steps < cfg.MAX_SUBSTEPS do
				localSimAccum -= cfg.FIXED_DT
				steps += 1

				local liveInput = InputController.getInput()
				lastSentInput = liveInput

				if localState.mode == "Flying" and localState.gustCooldownTicks == 0 then
					-- Hoops live in sky-origin space: shift the anchor-relative kite by the launch
					-- world's base altitude and its matching downwind offset
					local downShift = localState.launchBaseAltitude * cfg.DOWNWIND_SLOPE
					local hitId = FlightSim.checkGustOverlap(
						localState.rx + cfg.WIND_X * downShift,
						localState.altitudeY,
						localState.rz + cfg.WIND_Z * downShift,
						FlightConfig.GUST_RIBBONS,
						serverTime,
						cfg.GUST_HALF_HEIGHT
					)
					if hitId ~= nil and FlightSim.triggerGust(localState, cfg, false) then
						local confirmWindow = math.max(
							cfg.GUST_CONFIRM_TIMEOUT,
							LOCAL_PLAYER:GetNetworkPing() * 2 + 0.18
						)
						pendingLocalGustDeadline = nowClock + confirmWindow
						playBoostFx(
							getLocalRig(),
							localAnchorPos
								+ Vector3.new(localState.rx, localState.ry, localState.rz)
						)
					end
				end

				FlightSim.step(localState, liveInput, params, cfg, cfg.FIXED_DT)
				if localState.justBursted then
					burstFx = true
				end
				if localState.justBanked then
					onLocalBanked(shownCarry)
				end
				localSimTick = (localSimTick + 1) % 65536
				recordPredictionHistory(localSimTick, localState.rx, localState.ry, localState.rz)
			end

			-- 2. Send client input at 20 Hz tagged with the latest 60 Hz sim tick
			local sendInterval = 1 / cfg.NET_SEND_HZ
			localSendAccum += safeDt
			if localSendAccum >= sendInterval then
				localSendAccum %= sendInterval
				local flags = 0
				if lastSentInput.climbing then
					flags = bit32.bor(flags, FlightConfig.FLAG_INPUT_CLIMB)
				end
				if lastSentInput.active then
					flags = bit32.bor(flags, FlightConfig.FLAG_INPUT_ACTIVE)
				end

				NetClient.FlightInput.fire({
					seq = localSimTick,
					steerX = lastSentInput.steerX,
					flags = flags,
				})
			end
		else
			-- On foot: no sim stepping, no flight input traffic
			localSimAccum = 0
			lastSentInput = IDLE_INPUT
			pendingLocalGustDeadline = nil
		end

		-- Smoothly bleed out visual reconciliation offset over ~RECONCILE_BLEND_TIME
		if reconcileOffset.Magnitude > 0.005 then
			local decay = math.exp(-safeDt / math.max(0.05, cfg.RECONCILE_BLEND_TIME))
			reconcileOffset *= decay
		else
			reconcileOffset = Vector3.zero
		end

		-- 3. Prepare single-pass BulkMoveTo for all kites, beads, hoops, pets, and clouds
		table.clear(bulkParts)
		table.clear(bulkCFrames)

		local cam = workspace.CurrentCamera
		local camPos = if cam then cam.CFrame.Position else localAnchorPos

		local localKiteWorldPos = localAnchorPos
			+ Vector3.new(localState.rx, localState.ry, localState.rz)
			+ reconcileOffset

		-- Widely-spaced worlds (0m -> 8,000m) are laid out from one virtual sky origin
		local skyOrigin: Vector3
		local viewAltitude: number
		if flying then
			skyOrigin = computeSkyOrigin(localAnchorPos, localBaseAlt, cfg)
			viewAltitude = localState.altitudeY
		else
			skyOrigin, viewAltitude = footSkyOrigin(ps.currentWorld, cfg)
		end

		local remoteRenderTime = nowClock - REMOTE_INTERP_DELAY

		for _, rig in rigsBySlot do
			if rig.isLocal then
				if flying then
					updateKiteRigVisual(
						rig,
						localKiteWorldPos,
						localState.yaw,
						localState.pitch,
						localState.roll,
						localState.tension,
						shownCarryFrac,
						shownCarry,
						localState.atCap,
						localState.gustTimer > 0,
						localState.mode == "Reeling",
						cfg,
						camPos
					)
				end
			elseif rig.isFlying and rig.hasSnapshot then
				local sampled = sampleRemoteSnapshot(rig, remoteRenderTime)
				if sampled then
					local remoteWorldPos = rig.anchorPos
						+ Vector3.new(sampled.rx, sampled.ry, sampled.rz)
					local rFullCarry = bit32.btest(sampled.flags, FlightConfig.FLAG_SNAP_FULL_CARRY)
					local rAtCap = bit32.btest(sampled.flags, FlightConfig.FLAG_SNAP_AT_CAP)
					local rGust = bit32.btest(sampled.flags, FlightConfig.FLAG_SNAP_GUST)
					local rReeling = bit32.btest(sampled.flags, FlightConfig.FLAG_SNAP_REELING)

					updateKiteRigVisual(
						rig,
						remoteWorldPos,
						sampled.yaw,
						sampled.pitch,
						sampled.roll,
						sampled.tension,
						if rFullCarry then 1 else 0,
						0,
						rAtCap,
						rGust,
						rReeling,
						cfg,
						camPos
					)
				end
			elseif rig.visible then
				setRigVisible(rig, false)
			end
		end

		updateBoostHoops(serverTime, skyOrigin)
		updateBotKites(skyOrigin, cfg)
		local anchorMoved = placedSkyAnchor == nil
			or (skyOrigin - (placedSkyAnchor :: Vector3)).Magnitude > 0.01
		if anchorMoved then
			placedSkyAnchor = skyOrigin
			placeStaticSky(skyOrigin)
		end
		updateCloudProximityFade(camPos)
		updateDynamicLighting(viewAltitude, safeDt, nowClock)
		WorldBackdropController.update(safeDt, skyOrigin, viewAltitude)
		updateSkyPets(
			nowClock,
			skyOrigin,
			localAnchorPos,
			localKiteWorldPos,
			viewAltitude,
			flying and localState.mode == "Flying" and not InputController.isFreeCamera(),
			shownCarry,
			carryCap,
			anchorMoved
		)

		-- Wind-rush streaks scale with relative climb speed (vAlt / level-scaled climb) + burst/gust
		-- (only write Rate/Speed when the bucket changes)
		local myRig = getLocalRig()
		local windEmitter = if myRig then myRig.windEmitter else nil
		if myRig and windEmitter then
			local relSpeed = localState.vAlt / math.max(1, cfg.CLIMB_SPEED * speedScale)
			local rateKey = if not flying or localState.mode ~= "Flying"
				then 0
				elseif localState.gustTimer > 0 then 4
				elseif localState.burstTimer > 0 then 3
				elseif relSpeed > 0.75 then 2
				elseif relSpeed > 0.3 then 1
				else 0
			if rateKey ~= myRig.windRateKey then
				myRig.windRateKey = rateKey
				windEmitter.Rate = WIND_RATES[rateKey]
				windEmitter.Speed = WIND_SPEEDS[rateKey]
			end
		end

		if #bulkParts > 0 then
			workspace:BulkMoveTo(bulkParts, bulkCFrames, Enum.BulkMoveMode.FireCFrameChanged)
		end

		-- Takeoff & Kheench burst FX (after the move so particles spawn at the kite)
		if myRig and flying then
			if pendingTakeoffFx then
				pendingTakeoffFx = false
				myRig.gustEmitter:Emit(18)
				CameraController.triggerPunch(0.65, 6)
			end
			if burstFx then
				myRig.gustEmitter:Emit(10)
				CameraController.triggerPunch(0.35, 4.5)
				SoundEffects.playBurst()
			end
		end

		if flying then
			-- 4. Update camera immediately in the SAME PreRender step
			CameraController.updateCamera(safeDt, {
				anchorPos = localAnchorPos,
				kitePos = localKiteWorldPos,
				altitude = localState.altitudeY - localBaseAlt,
				tension = localState.tension,
				vAlt = localState.vAlt,
				vLateral = localState.vLateral,
				climbing = lastSentInput.climbing,
				gustActive = localState.gustTimer > 0,
				atCap = localState.atCap,
				fullCarry = shownCarry >= carryCap,
				skyFolder = skyFolder,
				burstActive = localState.burstTimer > 0,
				speedScale = speedScale,
			})
			local liveCam = workspace.CurrentCamera
			CelShading.updateHighlights(if liveCam then liveCam.CFrame.Position else camPos)

			-- 5. First crossing into each world celebrates locally (server owns the payout)
			checkIslandDiscovery(localState.altitudeY, localKiteWorldPos)
		end

		-- 6. Update the dual-mode HUD (flight widgets or on-foot Lobby Status Pill)
		local layer = FlightConfig.getLayerForAltitude(viewAltitude)
		local zoneIndex = islandIndexForAltitude(viewAltitude)
		syncCaughtSlots(shownCarry, myRig)
		InputController.updateTelemetry({
			altitude = viewAltitude,
			layerName = ISLANDS[zoneIndex].name,
			zoneIndex = zoneIndex,
			isPvP = layer.isPvP,
			carryCount = shownCarry,
			carryCap = carryCap,
			cash = ps.cash,
			mode = localState.mode,
			climbing = lastSentInput.climbing,
			atCap = localState.atCap,
			caughtSlots = caughtSlots,
			discoveredIslands = discoveredIslands,
			isFlying = flying,
			stringLevel = stringLevel,
			penCashPerSec = ps.penCashPerSec,
			currentWorld = ps.currentWorld,
			pendingPenCash = ps.pendingPenCash,
			windPower = windPower,
			carryLevel = if ps.received then ps.carryLevel else attrNumber("CarryLevel", 1),
			reelLevel = params.reelLevel,
			penSlots = if ps.received then ps.penSlots else attrNumber("PenSlots", 4),
		})
	end)
end

return KiteController
