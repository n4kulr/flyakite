--!strict
-- Studio Edit-Mode Builder: Vertical Sky World Backdrop (workspace.WorldBackdrop, 0m -> 8,200m).
--
-- Run in Roblox Studio Edit Mode (Command Bar or Studio MCP `execute_luau`) AFTER:
--   1. Rojo has synced `ReplicatedStorage/Shared/WorldLayout`
--   2. Sculta props exist in `ReplicatedStorage/Assets/Props/*` (and `scripts/studio-fixup-assets.luau` has run)
--
-- Places the entire 360-degree horizon ring, 36 scenic vertical biome tiers, stepping islets,
-- all 5 inter-world landmark stretches (Batches 10-13), and AuroraCurtain Beams permanently
-- in `workspace.WorldBackdrop` (`ScultaPrebuilt = true`, `AnchorOrigin = Vector3.new(0, 4, 0)`).
-- Pressing Play binds directly via `WorldBackdropController.luau`'s `bindExistingBackdrop()`
-- with zero respawning or duplicating. Leaves `LobbyWorld` and `SkyIslands` 100% untouched.

local ChangeHistoryService = game:GetService("ChangeHistoryService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local sharedFolder = ReplicatedStorage:FindFirstChild("Shared")
local worldLayoutModule = if sharedFolder then sharedFolder:FindFirstChild("WorldLayout") else nil
if not worldLayoutModule or not worldLayoutModule:IsA("ModuleScript") then
	error(
		"[StudioAssembleBackdrop] Missing ReplicatedStorage.Shared.WorldLayout (sync Rojo first!)"
	)
end
local WorldLayout = require(worldLayoutModule) :: any

-- ---------------------------------------------------------------------------
-- Constants & palettes (1:1 with src/client/Controllers/WorldBackdropController.luau)
-- ---------------------------------------------------------------------------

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

local REQUIRED_PROPS: { string } = {
	"MountainRing_A",
	"MountainRing_B",
	"SeaStack",
	"HotAirBalloon",
	"KiteBuoyTower",
	"FestivalGarland_Long",
	"RockKit_A",
	"RockKit_B",
	"RockKit_C",
	"SkyDirigible",
	"StoneAqueduct",
	"Waterfall",
	"SteppingIslet_Meadow",
	"SteppingIslet_Marble",
	"SteppingIslet_Obsidian",
	"Windmill",
	"WindTurbineRing",
	"SkyToriiGate",
	"GoldenBellShrine",
	"MarbleColonnade",
	"BrassObservatory",
	"TeslaRelayGate",
	"WreckedSkySkiff",
	"CelestialAstrolabe",
	"RotatingStarGate",
	"PrismCrystalArch",
	"CrownMonolith",
	"SkyBastion_A",
	"SkyBastion_B",
}

local TIER_START_ALT = 130
local TIER_STEP_ALT = 225
local TIER_COUNT = 36
local DEFAULT_ANCHOR = Vector3.new(0, 4, 0)
local DEFAULT_ANCHOR_CF = CFrame.new(DEFAULT_ANCHOR)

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
	-- Outer towering silhouette ring (13 peaks, including North valley saddle at -90 deg)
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

local AURORA_COLORS: { Color3 } = {
	Color3.fromRGB(112, 255, 206),
	Color3.fromRGB(122, 242, 255),
	Color3.fromRGB(196, 134, 255),
	Color3.fromRGB(255, 118, 224),
	Color3.fromRGB(255, 224, 112),
}

-- ---------------------------------------------------------------------------
-- Validation & placement helpers
-- ---------------------------------------------------------------------------

local placedModels = 0
local spinnerCount = 0
local bobberCount = 0
local pulseCount = 0
local auroraBeamCount = 0

local function validateRequiredProps(): Folder
	local assets = ReplicatedStorage:FindFirstChild("Assets")
	local props = if assets then assets:FindFirstChild("Props") else nil
	if not props or not props:IsA("Folder") then
		error(
			"[StudioAssembleBackdrop] Missing Sculta asset folder: ReplicatedStorage/Assets/Props"
		)
	end

	local missing: { string } = {}
	for _, name in REQUIRED_PROPS do
		local tmpl = props:FindFirstChild(name)
		if not tmpl or not tmpl:IsA("PVInstance") then
			table.insert(missing, name)
		end
	end
	if #missing > 0 then
		error(
			`[StudioAssembleBackdrop] Missing {#missing} required Sculta prop template(s) in ReplicatedStorage/Assets/Props: {table.concat(
				missing,
				", "
			)}`
		)
	end
	return props
end

local function configureBackdropPart(bp: BasePart)
	bp.Anchored = true
	bp.CanCollide = false
	bp.CanTouch = false
	bp.CanQuery = false
	bp.CastShadow = false
end

local function cloneScultaProp(
	props: Folder,
	templateName: string,
	parent: Instance,
	instanceName: string,
	relCf: CFrame,
	scale: number?
): Instance
	local template = props:FindFirstChild(templateName)
	if not template then
		error(
			`[StudioAssembleBackdrop] Missing Sculta asset: ReplicatedStorage/Assets/Props/{templateName}`
		)
	end
	local clone = template:Clone()
	clone.Name = instanceName

	for _, desc in clone:GetDescendants() do
		if desc:IsA("PackageLink") or desc:IsA("BillboardGui") then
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
	placedModels += 1
	return clone
end

local function cloneCorridorGate(
	props: Folder,
	templateName: string,
	parent: Instance,
	instanceName: string,
	relCf: CFrame,
	targetSpanX: number
): Instance
	local clone = cloneScultaProp(props, templateName, parent, instanceName, relCf, 1)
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
	spinnerCount += 1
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
	bobberCount += 1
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
	pulseCount += 1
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

-- ---------------------------------------------------------------------------
-- 1. 360-degree Horizon Mountain & Coastal Sea-Stack Ring
-- ---------------------------------------------------------------------------

local function buildDistantSkylineMountains(props: Folder, root: Instance)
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
		cloneScultaProp(props, templateName, folder, `HorizonPeak_{i}`, cf, scale)
	end

	for i, ss in SEA_STACK_SPECS do
		local angRad = math.rad(ss.angleDeg)
		local cx = math.cos(angRad) * ss.radius
		local cz = math.sin(angRad) * ss.radius
		local cf = CFrame.lookAt(Vector3.new(cx, baseY, cz), Vector3.new(0, baseY, 0))
			* CFrame.Angles(0, WorldLayout.hashRange(i, 77, -0.6, 0.6), 0)
		cloneScultaProp(props, "SeaStack", folder, `CoastalSeaStack_{i}`, cf, ss.scale)
	end
end

-- ---------------------------------------------------------------------------
-- 2. Aurora Curtain Beam VFX
-- ---------------------------------------------------------------------------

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
		auroraBeamCount += 1
	end
end

-- ---------------------------------------------------------------------------
-- 3. Inter-World Filler Landmarks (All 5 Stretches — Batch 10-13)
-- ---------------------------------------------------------------------------

local function buildInterWorldFillers(props: Folder, root: Instance)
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
			props,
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
			props,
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
			props,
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
			props,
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
			props,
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
		cloneScultaProp(props, "StoneAqueduct", s2, `StoneAqueduct_{i}`, baseCf, 1.05)

		local wf = cloneScultaProp(
			props,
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
			props,
			"SteppingIslet_Meadow",
			s2,
			`WindmillCrag_{i}`,
			CFrame.new(pos) * CFrame.Angles(0, math.rad(side * 16), 0),
			1.45
		)
		local mill = cloneScultaProp(
			props,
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
			props,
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
			props,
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
			props,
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
			props,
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
		local obs = cloneScultaProp(
			props,
			"BrassObservatory",
			s3,
			`BrassObservatory_{i}`,
			CFrame.new(pos),
			1.15
		)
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
			props,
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
			props,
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
			props,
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
			props,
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
			props,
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
			props,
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
			props,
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
			props,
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

-- ---------------------------------------------------------------------------
-- 4. 36 Scenic Vertical Biome Tiers (130m -> 8,005m, every 225m)
-- ---------------------------------------------------------------------------

local function getIsletTemplateForBiome(biome: string): string
	if biome == "CloudSea" then
		return "SteppingIslet_Marble"
	elseif biome == "StormFront" or biome == "Aurora" then
		return "SteppingIslet_Obsidian"
	end
	return "SteppingIslet_Meadow"
end

local function buildScenicTier(props: Folder, root: Instance, tierIndex: number)
	local altitude = TIER_START_ALT + tierIndex * TIER_STEP_ALT
	local biome = WorldLayout.getBiomeAtAltitude(altitude)
	local pal = PALETTES[biome]
	local b = WorldLayout.getBounds(altitude)

	local tierFolder = Instance.new("Folder")
	tierFolder.Name = `Tier_{tierIndex}_{biome}`
	tierFolder.Parent = root

	-- 1. Center-backdrop Sculta SkyBastion
	local centerSide = if tierIndex % 2 == 0 then -1 else 1
	local backX = centerSide * WorldLayout.hashRange(tierIndex, 1, 24, 62)
	local backZ = b.backdropZ - WorldLayout.hashRange(tierIndex, 2, 12, 46)
	local backScale = WorldLayout.hashRange(tierIndex, 3, 1.05, 1.50)
	local backYaw = math.rad(WorldLayout.hashRange(tierIndex, 6, -20, 20))
	local backPos = Vector3.new(backX, altitude + 16, backZ)
	local bastionTemplate = if tierIndex % 2 == 0 then "SkyBastion_A" else "SkyBastion_B"

	local bastion = cloneScultaProp(
		props,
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
			props,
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

	-- 2. Left & Right Flanking Stepping Islets + Biome RockKit Accents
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
			props,
			isletTemplate,
			tierFolder,
			`FlankIslet_{tierIndex}_{side}`,
			CFrame.new(flankPos) * CFrame.Angles(0, flankYaw, 0),
			flankScale
		)
		tagGlowDescendants(islet, flankPos.Y, 0.12, 0.14, 3.2, tierIndex + side)

		local rockTpl = if biome == "StormFront" or biome == "Aurora"
			then "RockKit_C"
			elseif (tierIndex + side) % 2 == 0 then "RockKit_A"
			else "RockKit_B"
		local rockPos = flankPos + Vector3.new(side * 22, -10, -14)
		local rock = cloneScultaProp(
			props,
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

-- ---------------------------------------------------------------------------
-- Execute Edit-Mode Assembly
-- ---------------------------------------------------------------------------

local props = validateRequiredProps()

pcall(function()
	ChangeHistoryService:SetWaypoint("Before Assemble Sculta WorldBackdrop")
end)

local existing = workspace:FindFirstChild("WorldBackdrop")
if existing then
	existing:Destroy()
end

local root = Instance.new("Folder")
root.Name = "WorldBackdrop"
root:SetAttribute("ScultaPrebuilt", true)
root:SetAttribute("AnchorOrigin", DEFAULT_ANCHOR)

buildDistantSkylineMountains(props, root)

for tierIndex = 0, TIER_COUNT - 1 do
	buildScenicTier(props, root, tierIndex)
end

buildInterWorldFillers(props, root)

local partCount = 0
for _, desc in root:GetDescendants() do
	if desc:IsA("BasePart") then
		partCount += 1
	end
end
root:SetAttribute("PartCount", partCount)

root.Parent = workspace

pcall(function()
	ChangeHistoryService:SetWaypoint("Assemble Sculta WorldBackdrop")
end)

print("=========================================================================")
print("[StudioAssembleBackdrop] PERMANENT Sculta WorldBackdrop assembled in Workspace!")
print(`  * Placed Sculta models : {placedModels}`)
print(`  * Total BaseParts      : {partCount}`)
print(`  * Horizon ring         : {#HORIZON_PEAKS} peaks + {#SEA_STACK_SPECS} sea stacks`)
print(`  * Scenic biome tiers   : {TIER_COUNT} tiers (130m -> 8,005m) + 5 landmark stretches`)
print(
	`  * Tagged animations    : {spinnerCount} spinners, {bobberCount} bobbers, {pulseCount} pulses, {auroraBeamCount} aurora beams`
)
print("  * AnchorOrigin         : Vector3.new(0, 4, 0) | ScultaPrebuilt = true")
print("  * Preserved untouched  : LobbyWorld, SkyIslands")
print("=========================================================================")
