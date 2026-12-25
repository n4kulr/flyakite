--!strict
-- Expanded Vertical Sky World (0m -> 8,200m) — Sculta-Only + Edit-Mode Pre-Placed Binder.
-- Zero procedural geometry builders: every 3D landmark is cloned from
-- ReplicatedStorage/Assets/Props/<PascalName> (only AuroraCurtain uses lightweight Beam VFX
-- between invisible Attachments per assets/3d/BRIEFS.md).
--
-- Edit-Mode Workflow:
--   Run `scripts/studio-assemble-backdrop.luau` in Studio Edit Mode to permanently place
--   `workspace.WorldBackdrop` (`ScultaPrebuilt = true`) so the entire sky world is visible
--   before pressing Play. On Play, `init()` binds directly to `workspace.WorldBackdrop`
--   (registering all spinners, bobbers, pulses, and aurora beams) with zero respawning or
--   duplicating. If `workspace.WorldBackdrop` is absent, `init()` builds it from Sculta
--   templates and binds it identically.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local WorldLayout = require(Shared.WorldLayout)

type WorldPartEntry = {
	part: BasePart,
	relCf: CFrame,
}

type AnimChild = {
	part: BasePart,
	localCf: CFrame,
}

type SpinnerEntry = {
	parts: { AnimChild },
	relHubCf: CFrame,
	altitude: number,
	axis: Vector3,
	speed: number,
	phase: number,
}

type BobberEntry = {
	parts: { AnimChild },
	relBaseCf: CFrame,
	altitude: number,
	bobAmp: number,
	swayAmpRad: number,
	speed: number,
	phase: number,
}

type PulseEntry = {
	part: BasePart,
	altitude: number,
	baseTransparency: number,
	pulseAmp: number,
	speed: number,
	phase: number,
}

type AuroraBeamEntry = {
	beam: Beam,
	altitude: number,
	baseCurve0: number,
	baseCurve1: number,
	speed: number,
	phase: number,
}

type BiomePalette = {
	rockTop: Color3,
	rockMid: Color3,
	rockTip: Color3,
	capColor: Color3,
	trimColor: Color3,
	accentGlow: Color3,
	waterColor: Color3,
}

type HorizonPeakSpec = {
	angleDeg: number,
	radius: number,
	h: number,
	snowCap: boolean,
	yawJitterDeg: number,
}

local ANIM_RANGE = 750
local TIER_START_ALT = 130
local TIER_STEP_ALT = 225
local TIER_COUNT = 36
local DEFAULT_ANCHOR = Vector3.new(0, 4, 0)
local DEFAULT_ANCHOR_CF = CFrame.new(DEFAULT_ANCHOR)
local ANCHOR_SNAP_RADIUS = 25

local worldFolder: Folder? = nil
local anchorOrigin: Vector3 = DEFAULT_ANCHOR
local staticParts: { WorldPartEntry } = {}
local spinners: { SpinnerEntry } = {}
local bobbers: { BobberEntry } = {}
local pulses: { PulseEntry } = {}
local auroraBeams: { AuroraBeamEntry } = {}
local built = false
local placedAnchor: Vector3? = nil
local animClock = 0

local animBulkParts: { BasePart } = {}
local animBulkCFrames: { CFrame } = {}

local PALETTES: { [string]: BiomePalette } = {
	Rooftops = {
		rockTop = Color3.fromRGB(214, 134, 98),
		rockMid = Color3.fromRGB(168, 96, 82),
		rockTip = Color3.fromRGB(116, 68, 74),
		capColor = Color3.fromRGB(110, 198, 102),
		trimColor = Color3.fromRGB(246, 186, 78),
		accentGlow = Color3.fromRGB(255, 214, 126),
		waterColor = Color3.fromRGB(124, 224, 250),
	},
	Breeze = {
		rockTop = Color3.fromRGB(198, 136, 98),
		rockMid = Color3.fromRGB(154, 102, 78),
		rockTip = Color3.fromRGB(108, 70, 62),
		capColor = Color3.fromRGB(92, 202, 96),
		trimColor = Color3.fromRGB(238, 196, 122),
		accentGlow = Color3.fromRGB(255, 226, 132),
		waterColor = Color3.fromRGB(118, 232, 255),
	},
	CloudSea = {
		rockTop = Color3.fromRGB(244, 240, 234),
		rockMid = Color3.fromRGB(210, 214, 230),
		rockTip = Color3.fromRGB(164, 174, 206),
		capColor = Color3.fromRGB(254, 250, 242),
		trimColor = Color3.fromRGB(248, 194, 64),
		accentGlow = Color3.fromRGB(122, 244, 255),
		waterColor = Color3.fromRGB(106, 238, 255),
	},
	StormFront = {
		rockTop = Color3.fromRGB(68, 72, 106),
		rockMid = Color3.fromRGB(46, 48, 78),
		rockTip = Color3.fromRGB(26, 28, 52),
		capColor = Color3.fromRGB(58, 64, 98),
		trimColor = Color3.fromRGB(146, 98, 255),
		accentGlow = Color3.fromRGB(98, 242, 255),
		waterColor = Color3.fromRGB(124, 182, 255),
	},
	Aurora = {
		rockTop = Color3.fromRGB(208, 196, 246),
		rockMid = Color3.fromRGB(160, 148, 214),
		rockTip = Color3.fromRGB(106, 94, 170),
		capColor = Color3.fromRGB(236, 228, 255),
		trimColor = Color3.fromRGB(255, 214, 102),
		accentGlow = Color3.fromRGB(142, 252, 255),
		waterColor = Color3.fromRGB(210, 158, 255),
	},
}

local HORIZON_PEAKS: { HorizonPeakSpec } = {
	-- Inner scenic ring (12 peaks)
	{ angleDeg = -110, radius = 665, h = 228, snowCap = true, yawJitterDeg = 6 },
	{ angleDeg = -70, radius = 670, h = 222, snowCap = true, yawJitterDeg = -6 },
	{ angleDeg = -38, radius = 710, h = 178, snowCap = false, yawJitterDeg = 8 },
	{ angleDeg = -8, radius = 655, h = 216, snowCap = true, yawJitterDeg = -5 },
	{ angleDeg = 22, radius = 745, h = 156, snowCap = false, yawJitterDeg = 7 },
	{ angleDeg = 52, radius = 685, h = 204, snowCap = true, yawJitterDeg = -8 },
	{ angleDeg = 82, radius = 730, h = 236, snowCap = true, yawJitterDeg = 4 },
	{ angleDeg = 112, radius = 675, h = 188, snowCap = true, yawJitterDeg = -7 },
	{ angleDeg = 142, radius = 750, h = 148, snowCap = false, yawJitterDeg = 9 },
	{ angleDeg = 172, radius = 650, h = 212, snowCap = true, yawJitterDeg = -4 },
	{ angleDeg = -158, radius = 720, h = 172, snowCap = false, yawJitterDeg = 6 },
	{ angleDeg = -134, radius = 690, h = 196, snowCap = true, yawJitterDeg = -6 },
	-- Outer towering silhouette ring (13 peaks, including North valley saddle at -90°)
	{ angleDeg = -90, radius = 1005, h = 144, snowCap = false, yawJitterDeg = 0 },
	{ angleDeg = -54, radius = 895, h = 318, snowCap = true, yawJitterDeg = 5 },
	{ angleDeg = -23, radius = 955, h = 276, snowCap = true, yawJitterDeg = -6 },
	{ angleDeg = 7, radius = 875, h = 356, snowCap = true, yawJitterDeg = 4 },
	{ angleDeg = 37, radius = 975, h = 262, snowCap = false, yawJitterDeg = -7 },
	{ angleDeg = 67, radius = 905, h = 338, snowCap = true, yawJitterDeg = 6 },
	{ angleDeg = 97, radius = 860, h = 376, snowCap = true, yawJitterDeg = -4 },
	{ angleDeg = 127, radius = 960, h = 288, snowCap = false, yawJitterDeg = 7 },
	{ angleDeg = 157, radius = 890, h = 346, snowCap = true, yawJitterDeg = -5 },
	{ angleDeg = -173, radius = 985, h = 278, snowCap = false, yawJitterDeg = 6 },
	{ angleDeg = -146, radius = 875, h = 362, snowCap = true, yawJitterDeg = -6 },
	{ angleDeg = -122, radius = 925, h = 306, snowCap = true, yawJitterDeg = 5 },
	{ angleDeg = -60, radius = 1010, h = 232, snowCap = false, yawJitterDeg = -8 },
}

local SEA_STACK_SPECS: { { angleDeg: number, radius: number, scale: number } } = {
	{ angleDeg = -128, radius = 535, scale = 1.15 },
	{ angleDeg = -50, radius = 545, scale = 1.05 },
	{ angleDeg = -18, radius = 585, scale = 1.25 },
	{ angleDeg = 34, radius = 560, scale = 0.95 },
	{ angleDeg = 72, radius = 595, scale = 1.30 },
	{ angleDeg = 122, radius = 540, scale = 1.10 },
	{ angleDeg = 160, radius = 580, scale = 1.20 },
	{ angleDeg = -166, radius = 555, scale = 1.00 },
}

local function requirePropTemplate(name: string): Instance
	local assets = ReplicatedStorage:FindFirstChild("Assets")
	local props = if assets then assets:FindFirstChild("Props") else nil
	local template = if props then props:FindFirstChild(name) else nil
	if not template then
		error(
			`[WorldBackdropController] Missing Sculta asset: ReplicatedStorage/Assets/Props/{name}`
		)
	end
	return template
end

local function configureBackdropPart(bp: BasePart)
	bp.Anchored = true
	bp.CanCollide = false
	bp.CanTouch = false
	bp.CanQuery = false
	bp.CastShadow = false
end

local function cloneScultaProp(
	templateName: string,
	parent: Instance,
	instanceName: string,
	relCf: CFrame,
	scale: number?
): Instance
	local template = requirePropTemplate(templateName)
	local clone = template:Clone()
	clone.Name = instanceName

	for _, desc in clone:GetDescendants() do
		if desc:IsA("PackageLink") then
			desc:Destroy()
		end
	end

	local s = scale or 1
	if clone:IsA("Model") then
		if math.abs(s - 1) > 0.001 then
			clone:ScaleTo(clone:GetScale() * s)
		end
		clone:PivotTo(DEFAULT_ANCHOR_CF * relCf)
		for _, desc in clone:GetDescendants() do
			if desc:IsA("BasePart") then
				configureBackdropPart(desc)
			end
		end
	elseif clone:IsA("BasePart") then
		if math.abs(s - 1) > 0.001 then
			clone.Size *= s
		end
		clone.CFrame = DEFAULT_ANCHOR_CF * relCf
		configureBackdropPart(clone)
	else
		for _, desc in clone:GetDescendants() do
			if desc:IsA("BasePart") then
				configureBackdropPart(desc)
			end
		end
	end

	clone:SetAttribute("ScultaTemplate", templateName)
	clone.Parent = parent
	return clone
end

local function cloneCorridorGate(
	templateName: string,
	parent: Instance,
	instanceName: string,
	relCf: CFrame,
	targetSpanX: number
): Instance
	local clone = cloneScultaProp(templateName, parent, instanceName, relCf, 1)
	if clone:IsA("Model") then
		local extX = clone:GetExtentsSize().X
		if extX > 1 then
			local factor = math.clamp(targetSpanX / extX, 0.6, 4.0)
			if math.abs(factor - 1) > 0.02 then
				clone:ScaleTo(clone:GetScale() * factor)
				clone:PivotTo(DEFAULT_ANCHOR_CF * relCf)
			end
		end
	end
	return clone
end

-- Biome-kit recolouring (strictly allowed for RockKit_* & SkyBastion_* per assets/3d/BRIEFS.md:18)
local function recolorBiomeKit(instance: Instance, pal: BiomePalette, tintArchitecture: boolean)
	local function applyToPart(bp: BasePart)
		local n = string.lower(bp.Name)
		if n == "rock" or string.find(n, "rock", 1, true) then
			bp.Color = pal.rockMid
		elseif n == "cap" then
			bp.Color = pal.capColor
		elseif n == "roof" or n == "roofs" or n == "flag" then
			bp.Color = pal.trimColor
		elseif string.sub(n, 1, 5) == "glow_" then
			bp.Color = pal.accentGlow
		elseif tintArchitecture and (n == "tower" or n == "arch" or n == "turrets") then
			bp.Color = pal.rockTop
		end
	end

	if instance:IsA("BasePart") then
		applyToPart(instance)
	end
	for _, desc in instance:GetDescendants() do
		if desc:IsA("BasePart") then
			applyToPart(desc)
		end
	end
end

local function tagSpinner(part: BasePart, axis: string, speed: number, phase: number, alt: number)
	part:SetAttribute("AnimKind", "Spinner")
	part:SetAttribute("AnimAxis", axis)
	part:SetAttribute("AnimSpeed", speed)
	part:SetAttribute("AnimPhase", phase)
	part:SetAttribute("Altitude", alt)
end

local function tagBobber(
	inst: Instance,
	bobAmp: number,
	swayAmpRad: number,
	speed: number,
	phase: number,
	alt: number
)
	inst:SetAttribute("AnimKind", "Bobber")
	inst:SetAttribute("BobAmp", bobAmp)
	inst:SetAttribute("SwayAmpRad", swayAmpRad)
	inst:SetAttribute("AnimSpeed", speed)
	inst:SetAttribute("AnimPhase", phase)
	inst:SetAttribute("Altitude", alt)
end

local function tagPulse(
	part: BasePart,
	baseTransparency: number,
	pulseAmp: number,
	speed: number,
	phase: number,
	alt: number
)
	part:SetAttribute("AnimKind", "Pulse")
	part:SetAttribute("BaseTransparency", baseTransparency)
	part:SetAttribute("PulseAmp", pulseAmp)
	part:SetAttribute("AnimSpeed", speed)
	part:SetAttribute("AnimPhase", phase)
	part:SetAttribute("Altitude", alt)
end

local function findPartByName(root: Instance, partName: string): BasePart?
	local found = root:FindFirstChild(partName, true)
	if found and found:IsA("BasePart") then
		return found
	end
	return nil
end

local function tagGlowDescendants(
	root: Instance,
	alt: number,
	baseTransparency: number,
	pulseAmp: number,
	speed: number,
	seed: number
)
	local idx = 0
	for _, desc in root:GetDescendants() do
		if desc:IsA("BasePart") then
			local lower = string.lower(desc.Name)
			if string.sub(lower, 1, 5) == "glow_" or lower == "burner_flame" then
				idx += 1
				tagPulse(desc, baseTransparency, pulseAmp, speed, seed + idx * 0.85, alt)
			end
		end
	end
end

-- ============================================================================
-- 1. 360° HORIZON MOUNTAIN & COASTAL SEA-STACK RING
-- ============================================================================
local function buildDistantSkylineMountains(root: Instance)
	local folder = Instance.new("Folder")
	folder.Name = "SkylineMountains"
	folder.Parent = root

	local baseY = -22
	for i, pk in HORIZON_PEAKS do
		local angRad = math.rad(pk.angleDeg)
		local cx = math.cos(angRad) * pk.radius
		local cz = math.sin(angRad) * pk.radius
		local cf = CFrame.lookAt(Vector3.new(cx, baseY, cz), Vector3.new(0, baseY, 0))
			* CFrame.Angles(0, math.rad(pk.yawJitterDeg), 0)

		local templateName = if pk.snowCap then "MountainRing_A" else "MountainRing_B"
		local nativeHeight = if pk.snowCap then 225 else 100
		local scale = math.clamp(pk.h / nativeHeight, 0.75, 2.4)
		cloneScultaProp(templateName, folder, `HorizonPeak_{i}`, cf, scale)
	end

	for i, ss in SEA_STACK_SPECS do
		local angRad = math.rad(ss.angleDeg)
		local cx = math.cos(angRad) * ss.radius
		local cz = math.sin(angRad) * ss.radius
		local cf = CFrame.lookAt(Vector3.new(cx, baseY, cz), Vector3.new(0, baseY, 0))
			* CFrame.Angles(0, WorldLayout.hashRange(i, 77, -0.6, 0.6), 0)
		cloneScultaProp("SeaStack", folder, `CoastalSeaStack_{i}`, cf, ss.scale)
	end
end

-- ============================================================================
-- 2. AURORA CURTAIN BEAM VFX (Lightweight Beam between invisible Attachments)
-- ============================================================================
local AURORA_COLORS: { Color3 } = {
	Color3.fromRGB(112, 255, 206),
	Color3.fromRGB(122, 242, 255),
	Color3.fromRGB(196, 134, 255),
	Color3.fromRGB(255, 118, 224),
	Color3.fromRGB(255, 224, 112),
}

local function makeInvisibleBeamAnchor(parent: Instance, name: string, relCf: CFrame): Attachment
	local anchor = Instance.new("Part")
	anchor.Name = name
	anchor.Size = Vector3.new(0.2, 0.2, 0.2)
	anchor.Transparency = 1
	configureBackdropPart(anchor)
	anchor.CFrame = DEFAULT_ANCHOR_CF * relCf
	anchor.Parent = parent

	local att = Instance.new("Attachment")
	att.Name = "BeamAttachment"
	att.Parent = anchor
	return att
end

local function buildAuroraCurtain(parent: Instance, idx: number, altitude: number)
	local b = WorldLayout.getBounds(altitude)
	local zPos = b.backdropZ - 32
	local sideOffset = (if idx % 2 == 0 then -1 else 1) * 42

	local curtainFolder = Instance.new("Folder")
	curtainFolder.Name = `AuroraCurtain_{idx}`
	curtainFolder.Parent = parent

	for s = 1, 3 do
		local y = altitude + 26 + math.sin(s * 1.4 + idx) * 20
		local z = zPos - (s - 1) * 18
		local halfW = 115 + (s % 2) * 35
		local attA = makeInvisibleBeamAnchor(
			curtainFolder,
			`AnchorA_{idx}_{s}`,
			CFrame.new(sideOffset - halfW, y, z) * CFrame.Angles(0, 0, math.rad(90))
		)
		local attB = makeInvisibleBeamAnchor(
			curtainFolder,
			`AnchorB_{idx}_{s}`,
			CFrame.new(sideOffset + halfW, y + (if s % 2 == 0 then 12 else -10), z - 10)
				* CFrame.Angles(0, 0, math.rad(90))
		)

		local c1 = AURORA_COLORS[((idx + s - 1) % #AURORA_COLORS) + 1]
		local c2 = AURORA_COLORS[((idx + s + 1) % #AURORA_COLORS) + 1]
		local c3 = AURORA_COLORS[((idx + s + 2) % #AURORA_COLORS) + 1]

		local beam = Instance.new("Beam")
		beam.Name = `AuroraBeam_{idx}_{s}`
		beam.Attachment0 = attA
		beam.Attachment1 = attB
		beam.Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, c1),
			ColorSequenceKeypoint.new(0.5, c2),
			ColorSequenceKeypoint.new(1, c3),
		})
		beam.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1),
			NumberSequenceKeypoint.new(0.18, 0.42),
			NumberSequenceKeypoint.new(0.5, 0.34),
			NumberSequenceKeypoint.new(0.82, 0.46),
			NumberSequenceKeypoint.new(1, 1),
		})
		beam.Width0 = 64 + (s % 2) * 22
		beam.Width1 = 58 + ((s + 1) % 2) * 24
		beam.CurveSize0 = 26 * (if s % 2 == 0 then 1 else -1)
		beam.CurveSize1 = -24 * (if s % 2 == 0 then 1 else -1)
		beam.Segments = 18
		beam.LightEmission = 0.85
		beam.LightInfluence = 0
		beam.FaceCamera = false
		beam:SetAttribute("AuroraBeam", true)
		beam:SetAttribute("Altitude", y)
		beam:SetAttribute("AnimSpeed", 0.65 + s * 0.22)
		beam:SetAttribute("AnimPhase", idx * 1.5 + s * 1.1)
		beam.Parent = curtainFolder
	end
end

-- ============================================================================
-- 3. INTER-WORLD FILLER LANDMARKS (All 5 Stretches — 100% Sculta Props)
-- ============================================================================
local function buildInterWorldFillers(root: Instance)
	local fillerRoot = Instance.new("Folder")
	fillerRoot.Name = "InterWorldFillers"
	fillerRoot.Parent = root

	-- ---- STRETCH 1: Harbor -> Breeze (120m - 440m) ----
	local s1 = Instance.new("Folder")
	s1.Name = "Stretch1_HarborToBreeze"
	s1.Parent = fillerRoot
	local palHarbor = PALETTES.Rooftops

	for i, alt in { 145, 205, 270, 335, 405 } do
		local b = WorldLayout.getBounds(alt)
		local side = if i % 2 == 1 then -1 else 1
		local x = side * (b.flankClearX + 36 + WorldLayout.hashRange(i, 10, 0, 26))
		local z = b.kiteZ - WorldLayout.hashRange(i, 11, 24, 68)
		local yaw = WorldLayout.hashRange(i, 12, -0.5, 0.5)
		local balloon = cloneScultaProp(
			"HotAirBalloon",
			s1,
			`HotAirBalloon_{i}`,
			CFrame.new(x, alt, z) * CFrame.Angles(0, yaw, 0),
			1.8
		)
		tagBobber(
			balloon,
			4.2 + WorldLayout.hash01(i, 101) * 2.5,
			math.rad(4.5),
			0.72 + WorldLayout.hash01(i, 102) * 0.35,
			i * 1.45,
			alt
		)
		tagGlowDescendants(balloon, alt, 0.08, 0.10, 2.8, i * 1.2)
	end

	for i, alt in { 175, 295, 415 } do
		local b = WorldLayout.getBounds(alt)
		local side = if i % 2 == 0 then -1 else 1
		local x = side * (b.flankClearX + 28)
		local z = b.kiteZ - 42
		local buoy = cloneScultaProp(
			"KiteBuoyTower",
			s1,
			`KiteBuoyTower_{i}`,
			CFrame.new(x, alt, z) * CFrame.Angles(0, side * math.rad(-18), 0),
			1.0
		)
		tagGlowDescendants(buoy, alt + 28, 0.14, 0.12, 3.0, i * 1.7)
	end

	for i, alt in { 240, 375 } do
		local b = WorldLayout.getBounds(alt)
		local halfSpan = b.flankClearX + 26
		local zPos = b.kiteZ - 58
		local archY = alt + 36
		local scale = math.clamp((halfSpan * 2) / 60, 1.0, 3.8)
		local garland = cloneScultaProp(
			"FestivalGarland_Long",
			s1,
			`FestivalGarland_{i}`,
			CFrame.new(-halfSpan, archY, zPos),
			scale
		)
		tagGlowDescendants(garland, archY, 0.08, 0.10, 2.4, i * 1.3)
	end

	for i, alt in { 160, 225, 285, 345, 392, 432 } do
		local b = WorldLayout.getBounds(alt)
		local side = if i % 2 == 1 then 1 else -1
		local x = side * (b.flankClearX + 32 + WorldLayout.hashRange(i, 14, 0, 24))
		local z = b.kiteZ - WorldLayout.hashRange(i, 15, 30, 74)
		local yaw = WorldLayout.hashRange(i, 121, -0.5, 0.5)
		local tpl = if i % 2 == 1 then "RockKit_A" else "RockKit_B"
		local rock = cloneScultaProp(
			tpl,
			s1,
			`HarborSkyRock_{i}`,
			CFrame.new(x, alt, z) * CFrame.Angles(0, yaw, 0),
			2.6 + WorldLayout.hash01(i, 122) * 0.8
		)
		recolorBiomeKit(rock, palHarbor, false)
	end

	-- ---- STRETCH 2: Breeze -> Cloud Sanctuary (460m - 1,340m) ----
	local s2 = Instance.new("Folder")
	s2.Name = "Stretch2_BreezeToCloud"
	s2.Parent = fillerRoot

	for i, alt in { 540, 765, 1020, 1265 } do
		local b = WorldLayout.getBounds(alt)
		local side = if i % 2 == 1 then -1 else 1
		local x = side * (b.flankClearX + 52 + WorldLayout.hashRange(i, 21, 0, 22))
		local z = b.kiteZ - WorldLayout.hashRange(i, 22, 44, 88)
		local airship = cloneScultaProp(
			"SkyDirigible",
			s2,
			`SkyDirigible_{i}`,
			CFrame.new(x, alt, z) * CFrame.Angles(0, side * math.rad(-58), 0),
			1.3
		)
		local prop = findPartByName(airship, "propeller")
		if prop then
			tagSpinner(prop, "Z", 4.6 + WorldLayout.hash01(i, 201) * 1.5, i * 1.1, alt)
		end
		tagGlowDescendants(airship, alt, 0.08, 0.08, 2.2, i * 1.1)
	end

	for i, alt in { 635, 885, 1145, 1315 } do
		local b = WorldLayout.getBounds(alt)
		local side = if i % 2 == 0 then -1 else 1
		local x = side * WorldLayout.hashRange(i, 23, 28, 62)
		local z = b.backdropZ - 24
		local baseCf = CFrame.new(x, alt, z) * CFrame.Angles(0, math.rad(side * -14), 0)
		cloneScultaProp("StoneAqueduct", s2, `StoneAqueduct_{i}`, baseCf, 1.05)

		local wf = cloneScultaProp(
			"Waterfall",
			s2,
			`AqueductWaterfall_{i}`,
			baseCf * CFrame.new(0, -56, 4.5) * CFrame.Angles(0, math.pi, 0),
			1.0
		)
		local waterPart = findPartByName(wf, "water")
		if waterPart then
			tagPulse(waterPart, 0.36, 0.08, 3.2, 100 + i * 1.3, alt - 16)
		end
	end

	for i, alt in { 500, 960 } do
		local b = WorldLayout.getBounds(alt)
		local side = if i == 1 then 1 else -1
		local pos = Vector3.new(side * (b.flankClearX + 40), alt, b.kiteZ - 48)
		cloneScultaProp(
			"SteppingIslet_Meadow",
			s2,
			`WindmillCrag_{i}`,
			CFrame.new(pos) * CFrame.Angles(0, math.rad(side * 16), 0),
			1.45
		)
		local mill = cloneScultaProp(
			"Windmill",
			s2,
			`Windmill_{i}`,
			CFrame.new(pos + Vector3.new(0, 0.4, 0))
				* CFrame.Angles(0, math.pi + math.rad(side * -28), 0),
			1.45
		)
		local rotor = findPartByName(mill, "rotor")
		if rotor then
			tagSpinner(
				rotor,
				"Z",
				0.85 + WorldLayout.hash01(200 + i, 11) * 0.45,
				WorldLayout.hash01(200 + i, 17) * math.pi * 2,
				alt + 22
			)
		end
		tagGlowDescendants(mill, alt + 14, 0.08, 0.08, 2.0, i * 1.5)
	end

	for i, alt in { 705, 1205 } do
		local b = WorldLayout.getBounds(alt)
		local side = if i == 1 then -1 else 1
		local pos = Vector3.new(side * (b.flankClearX + 42), alt, b.kiteZ - 52)
		local turbine = cloneScultaProp(
			"WindTurbineRing",
			s2,
			`WindTurbineRing_{i}`,
			CFrame.new(pos) * CFrame.Angles(0, math.pi + math.rad(side * -24), 0),
			1.35
		)
		local rotor = findPartByName(turbine, "rotor")
		if rotor then
			tagSpinner(rotor, "Z", 1.65 + WorldLayout.hash01(i, 215) * 0.65, i * 0.9, alt + 22)
		end
		tagGlowDescendants(turbine, alt + 24, 0.10, 0.14, 3.6, i * 1.4)
	end

	-- ---- STRETCH 3: Cloud Sanctuary -> Storm Citadel (1,360m - 2,840m) ----
	local s3 = Instance.new("Folder")
	s3.Name = "Stretch3_CloudToStorm"
	s3.Parent = fillerRoot
	local palStorm = PALETTES.StormFront

	for i, alt in { 1560, 2040, 2520 } do
		local b = WorldLayout.getBounds(alt)
		local halfSpan = b.flankClearX + 26
		local zPos = b.kiteZ - 60
		local gate = cloneCorridorGate(
			"SkyToriiGate",
			s3,
			`SkyToriiGate_{i}`,
			CFrame.new(0, alt - 22, zPos),
			halfSpan * 2.25
		)
		tagGlowDescendants(gate, alt + 36, 0.10, 0.10, 2.4, i * 1.3)
	end

	for i, alt in { 1445, 1825, 2225, 2645 } do
		local b = WorldLayout.getBounds(alt)
		local side = if i % 2 == 1 then -1 else 1
		local pos = Vector3.new(side * (b.flankClearX + 42), alt, b.kiteZ - 52)
		local yaw = WorldLayout.hashRange(i, 301, -0.35, 0.35)
		local shrine = cloneScultaProp(
			"GoldenBellShrine",
			s3,
			`GoldenBellShrine_{i}`,
			CFrame.new(pos) * CFrame.Angles(0, yaw, 0),
			1.15
		)
		local bell = findPartByName(shrine, "bell")
		if bell then
			tagBobber(bell, 1.6, math.rad(6), 1.15, i * 1.8, alt + 12)
		end
		tagGlowDescendants(shrine, alt + 10, 0.10, 0.12, 2.6, i * 1.8)
	end

	for i, alt in { 1685, 2125, 2445, 2745 } do
		local b = WorldLayout.getBounds(alt)
		local side = if i % 2 == 0 then -1 else 1
		local pos = Vector3.new(side * 34, alt, b.backdropZ - 26)
		local colonnade = cloneScultaProp(
			"MarbleColonnade",
			s3,
			`MarbleColonnade_{i}`,
			CFrame.new(pos) * CFrame.Angles(0, math.pi, 0),
			1.0
		)
		tagGlowDescendants(colonnade, alt + 8, 0.10, 0.12, 2.8, i * 1.4)
	end

	for i, alt in { 1925, 2345, 2705 } do
		local b = WorldLayout.getBounds(alt)
		local side = if i % 2 == 1 then 1 else -1
		local pos = Vector3.new(side * (b.flankClearX + 44), alt, b.kiteZ - 54)
		local obs =
			cloneScultaProp("BrassObservatory", s3, `BrassObservatory_{i}`, CFrame.new(pos), 1.15)
		local ring = findPartByName(obs, "ring")
		if ring then
			tagSpinner(ring, "Y", 0.75 + WorldLayout.hash01(i, 333) * 0.4, i * 1.6, alt + 28)
		end
		tagGlowDescendants(obs, alt + 26, 0.10, 0.12, 2.8, i * 1.6)
	end

	for i, alt in { 2385, 2565, 2690, 2810 } do
		local b = WorldLayout.getBounds(alt)
		local side = if i % 2 == 1 then -1 else 1
		local pos = Vector3.new(side * (b.flankClearX + 48), alt, b.kiteZ - 64)
		local anvil = cloneScultaProp(
			"RockKit_C",
			s3,
			`ThunderheadAnvil_{i}`,
			CFrame.new(pos) * CFrame.Angles(0, side * math.rad(22), 0),
			3.8
		)
		recolorBiomeKit(anvil, palStorm, false)
		tagGlowDescendants(anvil, alt, 0.16, 0.14, 5.8, i * 1.4)
	end

	-- ---- STRETCH 4: Storm Citadel -> Aurora Crown (2,860m - 4,990m) ----
	local s4 = Instance.new("Folder")
	s4.Name = "Stretch4_StormToAurora"
	s4.Parent = fillerRoot

	for i, alt in { 2985, 3345, 3725, 4125, 4505, 4845 } do
		local b = WorldLayout.getBounds(alt)
		local side = if i % 2 == 1 then -1 else 1
		local pos = Vector3.new(side * (b.flankClearX + 46), alt, b.kiteZ - 56)
		local yaw = WorldLayout.hashRange(i, 401, -0.8, 0.8)
		local meteor = cloneScultaProp(
			"RockKit_C",
			s4,
			`ObsidianMeteor_{i}`,
			CFrame.new(pos) * CFrame.Angles(math.rad(14), yaw, math.rad(-12)),
			3.1
		)
		recolorBiomeKit(meteor, palStorm, false)
		tagBobber(meteor, 3.8, math.rad(10), 0.62 + WorldLayout.hash01(i, 405) * 0.3, i * 1.3, alt)
		tagGlowDescendants(meteor, alt, 0.14, 0.16, 4.8, i * 1.3)
	end

	for i, alt in { 3125, 3545, 3965, 4365, 4745 } do
		local b = WorldLayout.getBounds(alt)
		local halfSpan = b.flankClearX + 26
		local zPos = b.kiteZ - 60
		local gate = cloneCorridorGate(
			"TeslaRelayGate",
			s4,
			`TeslaRelayGate_{i}`,
			CFrame.new(0, alt - 18, zPos),
			halfSpan * 2.2
		)
		tagGlowDescendants(gate, alt + 36, 0.18, 0.22, 8.2, i * 2.1)
	end

	for i, alt in { 3245, 3665, 4245, 4665 } do
		local b = WorldLayout.getBounds(alt)
		local side = if i % 2 == 0 then -1 else 1
		local pos = Vector3.new(side * (b.flankClearX + 52), alt, b.kiteZ - 58)
		local skiff = cloneScultaProp(
			"WreckedSkySkiff",
			s4,
			`WreckedSkySkiff_{i}`,
			CFrame.new(pos) * CFrame.Angles(math.rad(12), side * math.rad(-42), math.rad(side * 18)),
			1.45
		)
		tagBobber(skiff, 5.0, math.rad(8.5), 0.58 + WorldLayout.hash01(i, 444) * 0.25, i * 1.9, alt)
		tagGlowDescendants(skiff, alt, 0.10, 0.12, 3.2, i * 1.9)
	end

	for i, alt in { 3425, 3865, 4445, 4915 } do
		local b = WorldLayout.getBounds(alt)
		local side = if i % 2 == 1 then 1 else -1
		local pos = Vector3.new(side * (b.flankClearX + 44), alt, b.kiteZ - 54)
		local yaw = WorldLayout.hashRange(i, 480, -0.5, 0.5)
		local astro = cloneScultaProp(
			"CelestialAstrolabe",
			s4,
			`CelestialAstrolabe_{i}`,
			CFrame.new(pos) * CFrame.Angles(math.rad(16), yaw, math.rad(12)),
			1.15
		)
		local r1 = findPartByName(astro, "ring_1")
		if r1 then
			tagSpinner(r1, "Z", 0.65, i * 1.2, alt)
		end
		local r2 = findPartByName(astro, "ring_2")
		if r2 then
			tagSpinner(r2, "Y", -1.05, i * 2.3, alt)
		end
		local r3 = findPartByName(astro, "ring_3")
		if r3 then
			tagSpinner(r3, "X", 0.48, i * 0.7, alt)
		end
		tagGlowDescendants(astro, alt, 0.10, 0.14, 3.4, i * 1.5)
	end

	-- ---- STRETCH 5: Aurora Crown & Beyond (5,000m - 8,200m) ----
	local s5 = Instance.new("Folder")
	s5.Name = "Stretch5_AuroraAndBeyond"
	s5.Parent = fillerRoot

	for i, alt in { 5250, 5900, 6550, 7200, 7900 } do
		local b = WorldLayout.getBounds(alt)
		local halfSpan = b.flankClearX + 26
		local zPos = b.kiteZ - 64
		local gate = cloneCorridorGate(
			"RotatingStarGate",
			s5,
			`RotatingStarGate_{i}`,
			CFrame.new(0, alt + 10, zPos),
			halfSpan * 2.2
		)
		local ring = findPartByName(gate, "ring")
		if ring then
			local dir = if i % 2 == 0 then 1 else -1
			tagSpinner(ring, "Z", 0.34 * dir, i * 0.8, alt + 48)
		end
		tagGlowDescendants(gate, alt + 48, 0.14, 0.14, 2.8, i * 0.8)
	end

	for i, alt in { 5520, 6180, 6840, 7480, 8120 } do
		local b = WorldLayout.getBounds(alt)
		local halfSpan = b.flankClearX + 26
		local zPos = b.kiteZ - 62
		local arch = cloneCorridorGate(
			"PrismCrystalArch",
			s5,
			`PrismCrystalArch_{i}`,
			CFrame.new(0, alt, zPos),
			halfSpan * 2.2
		)
		tagGlowDescendants(arch, alt + 44, 0.16, 0.14, 2.6, i * 1.1)
	end

	for i, alt in { 5120, 5680, 6320, 6980, 7620, 8060 } do
		buildAuroraCurtain(s5, i, alt)
	end

	for i, alt in { 5400, 6020, 6680, 7320, 7760, 8180 } do
		local b = WorldLayout.getBounds(alt)
		local side = if i % 2 == 1 then -1 else 1
		local pos = Vector3.new(side * (b.flankClearX + 44), alt, b.kiteZ - 54)
		local yaw = WorldLayout.hashRange(i, 550, -0.4, 0.4)
		local mono = cloneScultaProp(
			"CrownMonolith",
			s5,
			`CrownMonolith_{i}`,
			CFrame.new(pos) * CFrame.Angles(0, yaw, 0),
			1.15
		)
		local halo = findPartByName(mono, "halo")
		if halo then
			tagBobber(halo, 3.2, math.rad(6), 1.1, i * 1.4, alt + 40)
		end
		tagGlowDescendants(mono, alt + 20, 0.12, 0.14, 2.4, i * 1.4)
	end
end

-- ============================================================================
-- 4. 36 SCENIC VERTICAL BIOME TIERS (130m -> 8,005m, every 225m)
-- ============================================================================
local function getIsletTemplateForBiome(biome: string): string
	if biome == "CloudSea" then
		return "SteppingIslet_Marble"
	elseif biome == "StormFront" or biome == "Aurora" then
		return "SteppingIslet_Obsidian"
	end
	return "SteppingIslet_Meadow"
end

local function buildScenicTier(root: Instance, tierIndex: number)
	local altitude = TIER_START_ALT + tierIndex * TIER_STEP_ALT
	local biome = WorldLayout.getBiomeAtAltitude(altitude)
	local pal = PALETTES[biome]
	local b = WorldLayout.getBounds(altitude)

	local tierFolder = Instance.new("Folder")
	tierFolder.Name = `Tier_{tierIndex}_{biome}`
	tierFolder.Parent = root

	-- 1. Center-backdrop Sculta SkyBastion (recolored per biome palette)
	local centerSide = if tierIndex % 2 == 0 then -1 else 1
	local backX = centerSide * WorldLayout.hashRange(tierIndex, 1, 24, 62)
	local backZ = b.backdropZ - WorldLayout.hashRange(tierIndex, 2, 12, 46)
	local backScale = WorldLayout.hashRange(tierIndex, 3, 1.05, 1.50)
	local backYaw = math.rad(WorldLayout.hashRange(tierIndex, 6, -20, 20))
	local backPos = Vector3.new(backX, altitude + 16, backZ)
	local bastionTemplate = if tierIndex % 2 == 0 then "SkyBastion_A" else "SkyBastion_B"

	local bastion = cloneScultaProp(
		bastionTemplate,
		tierFolder,
		`CenterBastion_{tierIndex}`,
		CFrame.new(backPos) * CFrame.Angles(0, backYaw, 0),
		backScale
	)
	recolorBiomeKit(bastion, pal, biome == "StormFront" or biome == "Aurora")
	tagGlowDescendants(bastion, altitude + 26, 0.10, 0.10, 2.5, tierIndex * 0.9)

	if biome == "Breeze" or biome == "CloudSea" then
		local wf = cloneScultaProp(
			"Waterfall",
			tierFolder,
			`TierWaterfall_{tierIndex}`,
			CFrame.new(backPos + Vector3.new(0, -78, 22 * backScale)) * CFrame.Angles(0, math.pi, 0),
			1.05
		)
		local waterPart = findPartByName(wf, "water")
		if waterPart then
			tagPulse(waterPart, 0.36, 0.08, 3.2, tierIndex * 1.3, altitude - 24)
		end
	end

	-- 2. Left & Right Flanking Stepping Islets + Biome RockKit Accents cleanly outside b.flankClearX
	local isletTemplate = getIsletTemplateForBiome(biome)
	for _, side in { -1, 1 } do
		local flankScale = WorldLayout.hashRange(tierIndex * 3 + side, 33, 1.25, 1.85)
		local fx = side
			* (
				b.flankClearX
				+ 22 * flankScale
				+ WorldLayout.hashRange(tierIndex * 3 + side, 31, 16, 40)
			)
		local fz = b.kiteZ - WorldLayout.hashRange(tierIndex * 3 + side, 32, 36, 78)
		local flankPos = Vector3.new(fx, altitude + side * 14, fz)
		local flankYaw = math.rad(side * WorldLayout.hashRange(tierIndex * 3 + side, 36, 12, 32))

		local islet = cloneScultaProp(
			isletTemplate,
			tierFolder,
			`FlankIslet_{tierIndex}_{side}`,
			CFrame.new(flankPos) * CFrame.Angles(0, flankYaw, 0),
			flankScale
		)
		tagGlowDescendants(islet, flankPos.Y, 0.12, 0.14, 3.2, tierIndex + side)

		-- Accent RockKit boulder tucked beside the flank outcrop
		local rockTpl = if biome == "StormFront" or biome == "Aurora"
			then "RockKit_C"
			elseif (tierIndex + side) % 2 == 0 then "RockKit_A"
			else "RockKit_B"
		local rockPos = flankPos + Vector3.new(side * 22, -10, -14)
		local rock = cloneScultaProp(
			rockTpl,
			tierFolder,
			`FlankRock_{tierIndex}_{side}`,
			CFrame.new(rockPos) * CFrame.Angles(0, flankYaw * 1.4, 0),
			2.1 + WorldLayout.hash01(tierIndex * 5 + side, 41) * 1.1
		)
		recolorBiomeKit(rock, pal, false)
		tagGlowDescendants(rock, rockPos.Y, 0.16, 0.14, 4.6, tierIndex * 1.2 + side)
	end
end

-- ============================================================================
-- 5. EDIT-MODE PRE-PLACED BINDER (Zero Respawning / Zero Duplicating!)
-- ============================================================================
local function axisFromString(axisStr: any, defaultAxis: Vector3): Vector3
	if axisStr == "X" or axisStr == "x" then
		return Vector3.xAxis
	elseif axisStr == "Y" or axisStr == "y" then
		return Vector3.yAxis
	elseif axisStr == "Z" or axisStr == "z" then
		return Vector3.zAxis
	end
	return defaultAxis
end

local function readNumberAttr(inst: Instance, attrName: string, defaultVal: number): number
	local v = inst:GetAttribute(attrName)
	if typeof(v) == "number" then
		return v
	end
	return defaultVal
end

local function inferModelBobber(model: Model): boolean
	local name = model.Name
	return string.find(name, "HotAirBalloon", 1, true) ~= nil
		or string.find(name, "Balloon_", 1, true) ~= nil
		or string.find(name, "WreckedSkySkiff", 1, true) ~= nil
		or string.find(name, "ObsidianMeteor", 1, true) ~= nil
end

local function inferSpinnerSpec(part: BasePart): (boolean, Vector3, number)
	local lower = string.lower(part.Name)
	if lower == "propeller" then
		return true, Vector3.zAxis, 5.0
	elseif lower == "rotor" then
		return true, Vector3.zAxis, 1.25
	elseif lower == "ring_1" then
		return true, Vector3.zAxis, 0.65
	elseif lower == "ring_2" then
		return true, Vector3.yAxis, -1.05
	elseif lower == "ring_3" then
		return true, Vector3.xAxis, 0.48
	elseif lower == "ring" then
		local parentName = if part.Parent then part.Parent.Name else ""
		if string.find(parentName, "Observatory", 1, true) then
			return true, Vector3.yAxis, 0.85
		end
		return true, Vector3.zAxis, 0.34
	end
	return false, Vector3.zAxis, 1.0
end

local function inferPartBobberSpec(part: BasePart): (boolean, number, number, number)
	local lower = string.lower(part.Name)
	if lower == "bell" then
		return true, 1.6, math.rad(6), 1.15
	elseif lower == "halo" then
		return true, 3.2, math.rad(6), 1.1
	end
	return false, 2.0, math.rad(5), 1.0
end

local function inferPulsePart(part: BasePart): boolean
	local lower = string.lower(part.Name)
	return string.sub(lower, 1, 5) == "glow_" or lower == "burner_flame"
end

local function bindExistingBackdrop(root: Folder)
	table.clear(staticParts)
	table.clear(spinners)
	table.clear(bobbers)
	table.clear(pulses)
	table.clear(auroraBeams)

	local originAttr = root:GetAttribute("AnchorOrigin")
	anchorOrigin = if typeof(originAttr) == "Vector3" then originAttr else DEFAULT_ANCHOR
	local originCf = CFrame.new(anchorOrigin)

	local dynamicParts: { [BasePart]: boolean } = {}
	local phaseIndex = 0

	-- Pass 1: Register whole-model bobbers (e.g. HotAirBalloon, WreckedSkySkiff, ObsidianMeteor)
	for _, desc in root:GetDescendants() do
		if desc:IsA("Model") then
			local animKind = desc:GetAttribute("AnimKind")
			if animKind == "Bobber" or (animKind == nil and inferModelBobber(desc)) then
				local baseWorldCf = desc:GetPivot()
				local children: { AnimChild } = {}
				for _, sub in desc:GetDescendants() do
					if sub:IsA("BasePart") then
						configureBackdropPart(sub)
						dynamicParts[sub] = true
						table.insert(children, {
							part = sub,
							localCf = baseWorldCf:ToObjectSpace(sub.CFrame),
						})
					end
				end
				if #children > 0 then
					phaseIndex += 1
					local relBaseCf = originCf:ToObjectSpace(baseWorldCf)
					table.insert(bobbers, {
						parts = children,
						relBaseCf = relBaseCf,
						altitude = readNumberAttr(desc, "Altitude", relBaseCf.Position.Y),
						bobAmp = readNumberAttr(desc, "BobAmp", 4.2),
						swayAmpRad = readNumberAttr(desc, "SwayAmpRad", math.rad(5.5)),
						speed = readNumberAttr(desc, "AnimSpeed", 0.72),
						phase = readNumberAttr(desc, "AnimPhase", phaseIndex * 1.35),
					})
				end
			end
		end
	end

	-- Pass 2: Register part-level spinners, part bobbers (bell/halo), pulses, aurora beams, & static parts
	for _, desc in root:GetDescendants() do
		if desc:IsA("Beam") then
			local isAurora = desc:GetAttribute("AuroraBeam") == true
				or (
					desc.Parent ~= nil
					and string.find(desc.Parent.Name, "AuroraCurtain", 1, true) ~= nil
				)
			if isAurora then
				phaseIndex += 1
				local alt = readNumberAttr(desc, "Altitude", 5500)
				if alt == 5500 and desc.Attachment0 then
					alt = desc.Attachment0.WorldPosition.Y - anchorOrigin.Y
				end
				table.insert(auroraBeams, {
					beam = desc,
					altitude = alt,
					baseCurve0 = desc.CurveSize0,
					baseCurve1 = desc.CurveSize1,
					speed = readNumberAttr(desc, "AnimSpeed", 0.8),
					phase = readNumberAttr(desc, "AnimPhase", phaseIndex * 1.1),
				})
			end
		elseif desc:IsA("BasePart") then
			configureBackdropPart(desc)
			local animKind = desc:GetAttribute("AnimKind")

			-- Subpart Spinner or Bobber (skip if already owned by a whole-model bobber)
			if not dynamicParts[desc] then
				local isSpinner, defAxis, defSpinSpeed = inferSpinnerSpec(desc)
				local isPartBobber, defBobAmp, defSway, defBobSpeed = inferPartBobberSpec(desc)

				if animKind == "Spinner" or (animKind == nil and isSpinner) then
					phaseIndex += 1
					dynamicParts[desc] = true
					local hubWorldCf = desc:GetPivot()
					local relHubCf = originCf:ToObjectSpace(hubWorldCf)
					table.insert(spinners, {
						parts = {
							{ part = desc, localCf = hubWorldCf:ToObjectSpace(desc.CFrame) },
						},
						relHubCf = relHubCf,
						altitude = readNumberAttr(desc, "Altitude", relHubCf.Position.Y),
						axis = axisFromString(desc:GetAttribute("AnimAxis"), defAxis),
						speed = readNumberAttr(desc, "AnimSpeed", defSpinSpeed),
						phase = readNumberAttr(desc, "AnimPhase", phaseIndex * 1.1),
					})
				elseif animKind == "Bobber" or (animKind == nil and isPartBobber) then
					phaseIndex += 1
					dynamicParts[desc] = true
					local hubWorldCf = desc:GetPivot()
					local relBaseCf = originCf:ToObjectSpace(hubWorldCf)
					local bobParts: { AnimChild } = {
						{ part = desc, localCf = hubWorldCf:ToObjectSpace(desc.CFrame) },
					}
					-- GoldenBellShrine: keep glow_bell_rim rigidly attached to the swinging bell
					if string.lower(desc.Name) == "bell" and desc.Parent then
						local rim = desc.Parent:FindFirstChild("glow_bell_rim")
						if rim and rim:IsA("BasePart") and not dynamicParts[rim] then
							configureBackdropPart(rim)
							dynamicParts[rim] = true
							table.insert(bobParts, {
								part = rim,
								localCf = hubWorldCf:ToObjectSpace(rim.CFrame),
							})
						end
					end
					table.insert(bobbers, {
						parts = bobParts,
						relBaseCf = relBaseCf,
						altitude = readNumberAttr(desc, "Altitude", relBaseCf.Position.Y),
						bobAmp = readNumberAttr(desc, "BobAmp", defBobAmp),
						swayAmpRad = readNumberAttr(desc, "SwayAmpRad", defSway),
						speed = readNumberAttr(desc, "AnimSpeed", defBobSpeed),
						phase = readNumberAttr(desc, "AnimPhase", phaseIndex * 1.4),
					})
				end
			end

			-- Pulsing emissives (orthogonal to CFrame animation so glow parts inside bobbers still pulse!)
			if animKind == "Pulse" or (animKind == nil and inferPulsePart(desc)) then
				phaseIndex += 1
				local relY = desc.Position.Y - anchorOrigin.Y
				table.insert(pulses, {
					part = desc,
					altitude = readNumberAttr(desc, "Altitude", relY),
					baseTransparency = readNumberAttr(desc, "BaseTransparency", desc.Transparency),
					pulseAmp = readNumberAttr(desc, "PulseAmp", 0.12),
					speed = readNumberAttr(desc, "AnimSpeed", 3.0),
					phase = readNumberAttr(desc, "AnimPhase", phaseIndex * 0.9),
				})
			end
		end
	end

	-- Pass 3: Collect all remaining static BaseParts for anchor-shift BulkMoveTo support
	for _, desc in root:GetDescendants() do
		if desc:IsA("BasePart") and not dynamicParts[desc] then
			table.insert(staticParts, {
				part = desc,
				relCf = originCf:ToObjectSpace(desc.CFrame),
			})
		end
	end

	worldFolder = root
	placedAnchor = anchorOrigin
	built = true
end

local function computeSpinnerHubCf(anchorCf: CFrame, sp: SpinnerEntry, clockVal: number): CFrame
	local angle = clockVal * sp.speed + sp.phase
	return anchorCf * sp.relHubCf * CFrame.fromAxisAngle(sp.axis, angle)
end

local function computeBobberBaseCf(anchorCf: CFrame, bob: BobberEntry, clockVal: number): CFrame
	local t = clockVal * bob.speed + bob.phase
	local yOff = math.sin(t) * bob.bobAmp
	local sway = math.cos(t * 0.7) * bob.swayAmpRad
	return anchorCf * bob.relBaseCf * CFrame.new(0, yOff, 0) * CFrame.Angles(0, sway, sway * 0.35)
end

local function buildWorld()
	if built then
		return
	end

	-- Remove any legacy ClientSkyEntities.VerticalWorld container if present
	local skyRoot = workspace:FindFirstChild("ClientSkyEntities")
	if skyRoot then
		local legacy = skyRoot:FindFirstChild("VerticalWorld")
		if legacy then
			legacy:Destroy()
		end
	end

	-- Prefer the Edit-Mode pre-placed `workspace.WorldBackdrop` (`ScultaPrebuilt == true`)
	local existing = workspace:FindFirstChild("WorldBackdrop")
	if existing and existing:IsA("Folder") and existing:GetAttribute("ScultaPrebuilt") == true then
		bindExistingBackdrop(existing)
		return
	end

	if existing then
		existing:Destroy()
	end

	-- Runtime fallback: build strictly from ReplicatedStorage/Assets/Props/* off-tree, then bind!
	local root = Instance.new("Folder")
	root.Name = "WorldBackdrop"
	root:SetAttribute("ScultaPrebuilt", true)
	root:SetAttribute("AnchorOrigin", DEFAULT_ANCHOR)

	buildDistantSkylineMountains(root)

	for tierIndex = 0, TIER_COUNT - 1 do
		buildScenicTier(root, tierIndex)
	end

	buildInterWorldFillers(root)

	root.Parent = workspace
	bindExistingBackdrop(root)
end

local function placeStaticParts(anchorPos: Vector3)
	local parts: { BasePart } = {}
	local cframes: { CFrame } = {}
	local anchorCf = CFrame.new(anchorPos)
	for _, entry in staticParts do
		table.insert(parts, entry.part)
		table.insert(cframes, anchorCf * entry.relCf)
	end
	if #parts > 0 then
		workspace:BulkMoveTo(parts, cframes, Enum.BulkMoveMode.FireCFrameChanged)
	end
end

local WorldBackdropController = {}

function WorldBackdropController.init()
	buildWorld()
end

function WorldBackdropController.start()
	-- Driven cleanly from KiteController's PreRender loop via update().
end

function WorldBackdropController.update(dt: number, anchorPos: Vector3, altitude: number)
	if not built or not worldFolder then
		return
	end

	animClock += dt

	-- Keep the Studio-placed backdrop rock-solid at anchorOrigin while around Sky Harbor;
	-- only shift static geometry when the player teleports to a distant World launch deck.
	local targetAnchor = if (anchorPos - anchorOrigin).Magnitude <= ANCHOR_SNAP_RADIUS
		then anchorOrigin
		else anchorPos

	local forceAllAnim = false
	if placedAnchor == nil or (targetAnchor - placedAnchor).Magnitude > 0.05 then
		placedAnchor = targetAnchor
		placeStaticParts(targetAnchor)
		forceAllAnim = true
	end

	local anchorCf = CFrame.new(targetAnchor)

	table.clear(animBulkParts)
	table.clear(animBulkCFrames)

	for _, sp in spinners do
		if forceAllAnim or math.abs(sp.altitude - altitude) <= ANIM_RANGE then
			local hubWorldCf = computeSpinnerHubCf(anchorCf, sp, animClock)
			for _, bp in sp.parts do
				table.insert(animBulkParts, bp.part)
				table.insert(animBulkCFrames, hubWorldCf * bp.localCf)
			end
		end
	end

	for _, bob in bobbers do
		if forceAllAnim or math.abs(bob.altitude - altitude) <= ANIM_RANGE then
			local baseWorldCf = computeBobberBaseCf(anchorCf, bob, animClock)
			for _, bp in bob.parts do
				table.insert(animBulkParts, bp.part)
				table.insert(animBulkCFrames, baseWorldCf * bp.localCf)
			end
		end
	end

	if #animBulkParts > 0 then
		workspace:BulkMoveTo(animBulkParts, animBulkCFrames, Enum.BulkMoveMode.FireCFrameChanged)
	end

	for _, pe in pulses do
		if math.abs(pe.altitude - altitude) <= ANIM_RANGE then
			local wave = math.sin(animClock * pe.speed + pe.phase)
			pe.part.Transparency = math.clamp(pe.baseTransparency + wave * pe.pulseAmp, 0.02, 0.85)
		end
	end

	for _, ab in auroraBeams do
		if math.abs(ab.altitude - altitude) <= ANIM_RANGE then
			local wave = math.sin(animClock * ab.speed + ab.phase)
			ab.beam.CurveSize0 = ab.baseCurve0 + wave * 14
			ab.beam.CurveSize1 = ab.baseCurve1 - wave * 14
		end
	end
end

return WorldBackdropController
