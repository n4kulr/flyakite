--!strict
-- Expanded Vertical Sky World (0m -> 8,200m) with Rich Inter-World Filler Landmarks.
-- Combines:
--   1. 360° panoramic distant mountain & coastal sea-stack ring surrounding Sky Harbor
--   2. 36 scenic vertical biome tiers (130m -> 8,005m, every 225m) with tapered floating cliffs
--   3. Handcrafted Inter-World Filler Landmarks across every inter-world voyage:
--      - Harbor -> Breeze (120m-440m): Bobbing Hot-Air Balloons (Sculta auto-swap + fallback),
--        Kite-Buoy Signal Towers, Paper-Lantern Garlands, Mossy Vine Sky-Rocks
--      - Breeze -> Cloud (460m-1,340m): Moored Sky-Dirigibles w/ spinning propellers,
--        Floating Stone Aqueducts w/ waterfalls, Spinning Windmills & Wind-Turbine Rings
--      - Cloud -> Storm (1,360m-2,840m): Crimson-Gold Sky Torii Gates, Floating Golden Bell
--        Shrines, Sunken Marble Temple Colonnades, Brass Weather-Vane Observatories,
--        Dark Thunderhead Anvil Rocks w/ glowing cyan storm cracks
--      - Storm -> Aurora (2,860m-4,990m): Shattered Obsidian Meteor Clusters, Volcanic Tesla
--        Relay Spires w/ pulsing lightning arcs, Wrecked Sky-Skiff Hulls, Celestial Astrolabes
--      - Aurora & Beyond (5,000m-8,200m): Giant Rotating Star-Gates, Luminous Prism Crystal
--        Arches, Shimmering Aurora Ribbon Curtains, Ancient Floating Crown Monoliths
--   4. Atomic off-tree Frame-0 build + single-pass BulkMoveTo animation within ANIM_RANGE.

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

type BiomePalette = {
	rockTop: Color3,
	rockMid: Color3,
	rockTip: Color3,
	capColor: Color3,
	trimColor: Color3,
	accentGlow: Color3,
	waterColor: Color3,
}

local ANIM_RANGE = 750
local TIER_START_ALT = 130
local TIER_STEP_ALT = 225
local TIER_COUNT = 36
local DEFAULT_ANCHOR = Vector3.new(0, 4, 0)
local DEFAULT_ANCHOR_CF = CFrame.new(DEFAULT_ANCHOR)

local worldFolder: Folder? = nil
local staticParts: { WorldPartEntry } = {}
local spinners: { SpinnerEntry } = {}
local bobbers: { BobberEntry } = {}
local pulses: { PulseEntry } = {}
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

local function addPart(
	parent: Instance,
	name: string,
	size: Vector3,
	relCf: CFrame,
	color: Color3,
	material: Enum.Material,
	transparency: number?,
	shape: Enum.PartType?,
	ellipsoid: boolean?
): BasePart
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.Color = color
	p.Material = material
	p.Transparency = transparency or 0
	p.Reflectance = 0
	p.Anchored = true
	p.CanCollide = false
	p.CanTouch = false
	p.CanQuery = false
	p.CastShadow = false
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	if ellipsoid then
		local mesh = Instance.new("SpecialMesh")
		mesh.MeshType = Enum.MeshType.Sphere
		mesh.Parent = p
	elseif shape then
		p.Shape = shape
	end
	p.CFrame = DEFAULT_ANCHOR_CF * relCf
	p.Parent = parent
	local bp: BasePart = p
	table.insert(staticParts, { part = bp, relCf = relCf })
	return bp
end

local function makeAnimPart(
	parent: Instance,
	name: string,
	size: Vector3,
	color: Color3,
	material: Enum.Material,
	transparency: number?,
	shape: Enum.PartType?,
	ellipsoid: boolean?
): BasePart
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.Color = color
	p.Material = material
	p.Transparency = transparency or 0
	p.Reflectance = 0
	p.Anchored = true
	p.CanCollide = false
	p.CanTouch = false
	p.CanQuery = false
	p.CastShadow = false
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	if ellipsoid then
		local mesh = Instance.new("SpecialMesh")
		mesh.MeshType = Enum.MeshType.Sphere
		mesh.Parent = p
	elseif shape then
		p.Shape = shape
	end
	p.Parent = parent
	return p
end

-- Tapered multi-tier floating rock cliff/island (wide rimmed cap narrowing naturally to a rocky spire).
local function buildTaperedCliff(
	parent: Instance,
	name: string,
	topCenter: Vector3,
	width: number,
	depth: number,
	spireHeight: number,
	pal: BiomePalette,
	yawRad: number,
	addCloudSkirt: boolean
)
	local baseCf = CFrame.new(topCenter) * CFrame.Angles(0, yawRad, 0)

	addPart(
		parent,
		`{name}_Cap`,
		Vector3.new(width * 1.06, 4.2, depth * 1.06),
		baseCf * CFrame.new(0, 1.8, 0),
		pal.capColor,
		Enum.Material.SmoothPlastic
	)

	local tiers = {
		{ w = 1.00, d = 1.00, hFrac = 0.34, yFrac = 0.16, col = pal.rockTop, rot = 0 },
		{ w = 0.64, d = 0.66, hFrac = 0.34, yFrac = 0.48, col = pal.rockMid, rot = 16 },
		{ w = 0.28, d = 0.30, hFrac = 0.34, yFrac = 0.80, col = pal.rockTip, rot = -22 },
	}
	for idx, tier in tiers do
		addPart(
			parent,
			`{name}_Tier{idx}`,
			Vector3.new(width * tier.w, spireHeight * tier.hFrac, depth * tier.d),
			baseCf
				* CFrame.new(0, -spireHeight * tier.yFrac, 0)
				* CFrame.Angles(0, math.rad(tier.rot), 0),
			tier.col,
			Enum.Material.SmoothPlastic
		)
	end

	if addCloudSkirt then
		for i = 0, 1 do
			local side = if i == 0 then -1 else 1
			addPart(
				parent,
				`{name}_Cloud{i}`,
				Vector3.new(width * 0.78, width * 0.28, depth * 0.65),
				baseCf * CFrame.new(side * width * 0.26, -spireHeight * 0.22, side * depth * 0.14),
				Color3.fromRGB(252, 248, 255),
				Enum.Material.SmoothPlastic,
				0.26,
				nil,
				true
			)
		end
	end
end

local function buildTree(parent: Instance, pos: Vector3, scale: number, leafColor: Color3)
	addPart(
		parent,
		"TreeTrunk",
		Vector3.new(1.8, 7.5, 1.8) * scale,
		CFrame.new(pos + Vector3.new(0, 3.7 * scale, 0)),
		Color3.fromRGB(122, 82, 54),
		Enum.Material.SmoothPlastic
	)
	addPart(
		parent,
		"TreeCanopy",
		Vector3.new(8.8, 6.8, 8.8) * scale,
		CFrame.new(pos + Vector3.new(0, 9.0 * scale, 0)),
		leafColor,
		Enum.Material.SmoothPlastic,
		0,
		Enum.PartType.Ball
	)
end

local function buildWaterfall(
	parent: Instance,
	topPos: Vector3,
	width: number,
	dropHeight: number,
	waterColor: Color3,
	idx: number
)
	local stream = addPart(
		parent,
		`Waterfall_{idx}`,
		Vector3.new(width, dropHeight, 2.2),
		CFrame.new(topPos + Vector3.new(0, -dropHeight * 0.5, 0)),
		waterColor,
		Enum.Material.Neon,
		0.22
	)
	table.insert(pulses, {
		part = stream,
		altitude = topPos.Y - dropHeight * 0.5,
		baseTransparency = 0.24,
		pulseAmp = 0.08,
		speed = 3.2,
		phase = idx * 1.3,
	})

	addPart(
		parent,
		`WaterfallMist_{idx}`,
		Vector3.new(width * 2.1, 7.2, 8.5),
		CFrame.new(topPos + Vector3.new(0, -dropHeight, 2.0)),
		Color3.fromRGB(238, 248, 255),
		Enum.Material.SmoothPlastic,
		0.42,
		nil,
		true
	)
end

-- ============================================================================
-- 1. 360° PANORAMIC FAR MOUNTAIN & COASTAL SEA-STACK RING (Grounded at Y = -22)
-- ============================================================================
type MountainPeakSpec = {
	angleDeg: number,
	radius: number,
	w: number,
	h: number,
	d: number,
	col: Color3,
	sunTint: Color3,
	sunAlpha: number,
	snowCap: boolean,
	yawJitterDeg: number,
}

local function addMountainWedge(
	folder: Instance,
	name: string,
	size: Vector3,
	relCf: CFrame,
	color: Color3
)
	local w = Instance.new("WedgePart")
	w.Name = name
	w.Size = size
	w.Color = color
	w.Material = Enum.Material.SmoothPlastic
	w.Reflectance = 0
	w.Anchored = true
	w.CanCollide = false
	w.CanTouch = false
	w.CanQuery = false
	w.CastShadow = false
	w.TopSurface = Enum.SurfaceType.Smooth
	w.BottomSurface = Enum.SurfaceType.Smooth
	w.CFrame = DEFAULT_ANCHOR_CF * relCf
	w.Parent = folder

	local bp: BasePart = w
	table.insert(staticParts, { part = bp, relCf = relCf })
end

local function buildDistantSkylineMountains(root: Instance)
	local folder = Instance.new("Folder")
	folder.Name = "SkylineMountains"
	folder.Parent = root

	local baseY = -22
	local innerSun = Color3.fromRGB(248, 198, 166)
	local outerSun = Color3.fromRGB(214, 186, 210)
	local snowLit = Color3.fromRGB(255, 244, 232)
	local snowShade = Color3.fromRGB(228, 224, 244)

	-- 25 dramatic coastal peaks & sea-stacks across two atmospheric depth rings:
	--   * Inner scenic ring (12 peaks, R = 640..760, h = 130..240, w = 180..260)
	--   * Outer towering silhouette ring (13 peaks, R = 840..1020, h = 220..380, w = 240..340)
	-- Angle convention: x = cos(a)*R, z = sin(a)*R, so -90° is directly North (-Z),
	-- where we frame a majestic scenic alpine valley pass for the floating sky corridor.
	local peaks: { MountainPeakSpec } = {
		-- ---- INNER SCENIC RING (12 warm sunlit lavender-slate peaks & sea-stacks) ----
		{
			angleDeg = -110,
			radius = 665,
			w = 250,
			h = 228,
			d = 175,
			col = Color3.fromRGB(146, 122, 162),
			sunTint = innerSun,
			sunAlpha = 0.28,
			snowCap = true,
			yawJitterDeg = 6,
		},
		{
			angleDeg = -70,
			radius = 670,
			w = 248,
			h = 222,
			d = 172,
			col = Color3.fromRGB(148, 124, 164),
			sunTint = innerSun,
			sunAlpha = 0.28,
			snowCap = true,
			yawJitterDeg = -6,
		},
		{
			angleDeg = -38,
			radius = 710,
			w = 215,
			h = 178,
			d = 155,
			col = Color3.fromRGB(154, 128, 164),
			sunTint = innerSun,
			sunAlpha = 0.26,
			snowCap = false,
			yawJitterDeg = 8,
		},
		{
			angleDeg = -8,
			radius = 655,
			w = 192,
			h = 216,
			d = 142,
			col = Color3.fromRGB(144, 120, 160),
			sunTint = innerSun,
			sunAlpha = 0.27,
			snowCap = true,
			yawJitterDeg = -5,
		},
		{
			angleDeg = 22,
			radius = 745,
			w = 242,
			h = 156,
			d = 168,
			col = Color3.fromRGB(156, 130, 166),
			sunTint = innerSun,
			sunAlpha = 0.25,
			snowCap = false,
			yawJitterDeg = 7,
		},
		{
			angleDeg = 52,
			radius = 685,
			w = 226,
			h = 204,
			d = 162,
			col = Color3.fromRGB(148, 124, 162),
			sunTint = innerSun,
			sunAlpha = 0.26,
			snowCap = true,
			yawJitterDeg = -8,
		},
		{
			angleDeg = 82,
			radius = 730,
			w = 256,
			h = 236,
			d = 182,
			col = Color3.fromRGB(142, 118, 158),
			sunTint = innerSun,
			sunAlpha = 0.28,
			snowCap = true,
			yawJitterDeg = 4,
		},
		{
			angleDeg = 112,
			radius = 675,
			w = 218,
			h = 188,
			d = 158,
			col = Color3.fromRGB(150, 126, 164),
			sunTint = innerSun,
			sunAlpha = 0.26,
			snowCap = true,
			yawJitterDeg = -7,
		},
		{
			angleDeg = 142,
			radius = 750,
			w = 244,
			h = 148,
			d = 166,
			col = Color3.fromRGB(158, 132, 168),
			sunTint = innerSun,
			sunAlpha = 0.25,
			snowCap = false,
			yawJitterDeg = 9,
		},
		{
			angleDeg = 172,
			radius = 650,
			w = 188,
			h = 212,
			d = 138,
			col = Color3.fromRGB(144, 120, 160),
			sunTint = innerSun,
			sunAlpha = 0.27,
			snowCap = true,
			yawJitterDeg = -4,
		},
		{
			angleDeg = -158,
			radius = 720,
			w = 234,
			h = 172,
			d = 162,
			col = Color3.fromRGB(152, 128, 166),
			sunTint = innerSun,
			sunAlpha = 0.26,
			snowCap = false,
			yawJitterDeg = 6,
		},
		{
			angleDeg = -134,
			radius = 690,
			w = 224,
			h = 196,
			d = 156,
			col = Color3.fromRGB(146, 122, 162),
			sunTint = innerSun,
			sunAlpha = 0.27,
			snowCap = true,
			yawJitterDeg = -6,
		},

		-- ---- OUTER TOWERING SILHOUETTE RING (13 misty blue-violet ridges filling all gaps) ----
		-- Framed distant alpine valley saddle directly North (-90° / -Z) so the sky corridor shines!
		{
			angleDeg = -90,
			radius = 1005,
			w = 335,
			h = 144,
			d = 210,
			col = Color3.fromRGB(122, 122, 174),
			sunTint = outerSun,
			sunAlpha = 0.16,
			snowCap = false,
			yawJitterDeg = 0,
		},
		{
			angleDeg = -54,
			radius = 895,
			w = 310,
			h = 318,
			d = 215,
			col = Color3.fromRGB(116, 118, 174),
			sunTint = outerSun,
			sunAlpha = 0.16,
			snowCap = false,
			yawJitterDeg = 5,
		},
		{
			angleDeg = -23,
			radius = 955,
			w = 295,
			h = 276,
			d = 205,
			col = Color3.fromRGB(122, 124, 180),
			sunTint = outerSun,
			sunAlpha = 0.15,
			snowCap = false,
			yawJitterDeg = -6,
		},
		{
			angleDeg = 7,
			radius = 875,
			w = 328,
			h = 356,
			d = 225,
			col = Color3.fromRGB(112, 116, 170),
			sunTint = outerSun,
			sunAlpha = 0.17,
			snowCap = false,
			yawJitterDeg = 4,
		},
		{
			angleDeg = 37,
			radius = 975,
			w = 285,
			h = 262,
			d = 198,
			col = Color3.fromRGB(124, 126, 182),
			sunTint = outerSun,
			sunAlpha = 0.15,
			snowCap = false,
			yawJitterDeg = -7,
		},
		{
			angleDeg = 67,
			radius = 905,
			w = 320,
			h = 338,
			d = 220,
			col = Color3.fromRGB(114, 118, 172),
			sunTint = outerSun,
			sunAlpha = 0.16,
			snowCap = false,
			yawJitterDeg = 6,
		},
		{
			angleDeg = 97,
			radius = 860,
			w = 338,
			h = 376,
			d = 235,
			col = Color3.fromRGB(110, 114, 168),
			sunTint = outerSun,
			sunAlpha = 0.17,
			snowCap = false,
			yawJitterDeg = -4,
		},
		{
			angleDeg = 127,
			radius = 960,
			w = 300,
			h = 288,
			d = 205,
			col = Color3.fromRGB(120, 124, 178),
			sunTint = outerSun,
			sunAlpha = 0.15,
			snowCap = false,
			yawJitterDeg = 7,
		},
		{
			angleDeg = 157,
			radius = 890,
			w = 324,
			h = 346,
			d = 222,
			col = Color3.fromRGB(114, 118, 172),
			sunTint = outerSun,
			sunAlpha = 0.16,
			snowCap = false,
			yawJitterDeg = -5,
		},
		{
			angleDeg = -173,
			radius = 985,
			w = 290,
			h = 278,
			d = 200,
			col = Color3.fromRGB(124, 126, 182),
			sunTint = outerSun,
			sunAlpha = 0.15,
			snowCap = false,
			yawJitterDeg = 6,
		},
		{
			angleDeg = -146,
			radius = 875,
			w = 332,
			h = 362,
			d = 228,
			col = Color3.fromRGB(112, 116, 170),
			sunTint = outerSun,
			sunAlpha = 0.17,
			snowCap = false,
			yawJitterDeg = -6,
		},
		{
			angleDeg = -122,
			radius = 925,
			w = 308,
			h = 306,
			d = 212,
			col = Color3.fromRGB(118, 120, 176),
			sunTint = outerSun,
			sunAlpha = 0.16,
			snowCap = false,
			yawJitterDeg = 5,
		},
		{
			angleDeg = -60,
			radius = 1010,
			w = 258,
			h = 232,
			d = 190,
			col = Color3.fromRGB(126, 128, 184),
			sunTint = outerSun,
			sunAlpha = 0.14,
			snowCap = false,
			yawJitterDeg = -8,
		},
	}

	for i, pk in peaks do
		local angRad = math.rad(pk.angleDeg)
		local cx = math.cos(angRad) * pk.radius
		local cz = math.sin(angRad) * pk.radius
		local centerY = baseY + pk.h * 0.5
		local peakCf = CFrame.lookAt(Vector3.new(cx, centerY, cz), Vector3.new(0, centerY, 0))
			* CFrame.Angles(0, math.rad(pk.yawJitterDeg), 0)

		for _, side in { -1, 1 } do
			local yaw = if side == -1 then math.rad(90) else math.rad(-90)
			local faceCol = if side == -1 then pk.col:Lerp(pk.sunTint, pk.sunAlpha) else pk.col
			local cf = peakCf * CFrame.new(side * pk.w * 0.25, 0, 0) * CFrame.Angles(0, yaw, 0)
			addMountainWedge(
				folder,
				`HorizonRidge_{i}_{side}`,
				Vector3.new(pk.d, pk.h, pk.w * 0.5),
				cf,
				faceCol
			)
		end

		if pk.snowCap then
			local capFrac = 0.27
			local capH = pk.h * capFrac
			local capW = pk.w * capFrac
			local capD = pk.d + 1.8
			local capCenterY = (baseY + pk.h) - capH * 0.5 + 0.45
			local capCf = CFrame.lookAt(
				Vector3.new(cx, capCenterY, cz),
				Vector3.new(0, capCenterY, 0)
			) * CFrame.Angles(0, math.rad(pk.yawJitterDeg), 0)
			for _, side in { -1, 1 } do
				local yaw = if side == -1 then math.rad(90) else math.rad(-90)
				local capCol = if side == -1 then snowLit else snowShade
				local cf = capCf * CFrame.new(side * capW * 0.25, 0, 0) * CFrame.Angles(0, yaw, 0)
				addMountainWedge(
					folder,
					`HorizonSnow_{i}_{side}`,
					Vector3.new(capD, capH, capW * 0.5),
					cf,
					capCol
				)
			end
		end
	end
end

-- ============================================================================
-- 2. INTER-WORLD FILLER LANDMARK BUILDERS (All 5 Stretches!)
-- ============================================================================

local function getScultaBalloonTemplate(): Instance?
	local assets = ReplicatedStorage:FindFirstChild("Assets")
	if not assets then
		return nil
	end
	local props = assets:FindFirstChild("Props")
	if not props then
		return nil
	end
	return props:FindFirstChild("HotAirBalloon")
end

-- Stretch 1A: Bobbing Hot-Air Balloon (Harbor -> Breeze, 120m-440m)
-- Automatically uses Sculta `ReplicatedStorage.Assets.Props.HotAirBalloon` when available,
-- falling back seamlessly to the procedural multi-part hot-air balloon.
local function buildHotAirBalloon(
	parent: Instance,
	idx: number,
	basePos: Vector3,
	primaryCol: Color3,
	stripeCol: Color3
)
	local children: { AnimChild } = {}
	local baseRelCf = CFrame.new(basePos)

	local scultaTemplate = getScultaBalloonTemplate()
	if scultaTemplate then
		local clone = scultaTemplate:Clone()
		clone.Name = `Balloon_{idx}_Sculta`
		local pivotCf: CFrame = CFrame.identity
		local rawParts: { BasePart } = {}

		if clone:IsA("BasePart") then
			pivotCf = clone.CFrame
			table.insert(rawParts, clone)
		elseif clone:IsA("Model") then
			pivotCf = clone:GetPivot()
			for _, desc in clone:GetDescendants() do
				if desc:IsA("BasePart") then
					table.insert(rawParts, desc)
				end
			end
		else
			for _, desc in clone:GetDescendants() do
				if desc:IsA("BasePart") then
					table.insert(rawParts, desc)
				end
			end
			if #rawParts > 0 then
				pivotCf = rawParts[1].CFrame
			end
		end

		if #rawParts > 0 then
			for _, bp in rawParts do
				bp.Anchored = true
				bp.CanCollide = false
				bp.CanTouch = false
				bp.CanQuery = false
				bp.CastShadow = false
				local localCf = pivotCf:ToObjectSpace(bp.CFrame)
				bp.CFrame = DEFAULT_ANCHOR_CF * baseRelCf * localCf
				table.insert(children, { part = bp, localCf = localCf })
			end
			clone.Parent = parent
			table.insert(bobbers, {
				parts = children,
				relBaseCf = baseRelCf,
				altitude = basePos.Y,
				bobAmp = 4.2 + WorldLayout.hash01(idx, 101) * 2.5,
				swayAmpRad = math.rad(4.5),
				speed = 0.72 + WorldLayout.hash01(idx, 102) * 0.35,
				phase = idx * 1.45,
			})
			return
		end
		clone:Destroy()
	end

	local function addAnim(
		name: string,
		size: Vector3,
		localCf: CFrame,
		col: Color3,
		mat: Enum.Material,
		ellipsoid: boolean?
	)
		local p = makeAnimPart(parent, `Balloon_{idx}_{name}`, size, col, mat, 0, nil, ellipsoid)
		table.insert(children, { part = p, localCf = localCf })
	end

	-- Striped hot-air canopy + lower skirt
	addAnim(
		"Canopy",
		Vector3.new(22, 26, 22),
		CFrame.new(0, 14, 0),
		primaryCol,
		Enum.Material.SmoothPlastic,
		true
	)
	addAnim(
		"StripeBand",
		Vector3.new(23.2, 8.5, 23.2),
		CFrame.new(0, 14, 0),
		stripeCol,
		Enum.Material.SmoothPlastic,
		true
	)
	addAnim(
		"CrownCap",
		Vector3.new(10, 4.5, 10),
		CFrame.new(0, 26, 0),
		stripeCol,
		Enum.Material.SmoothPlastic,
		true
	)
	addAnim(
		"Throat",
		Vector3.new(8.5, 5.0, 8.5),
		CFrame.new(0, 1.5, 0),
		primaryCol:Lerp(Color3.new(1, 1, 1), 0.2),
		Enum.Material.SmoothPlastic
	)
	-- Glowing burner flame inside throat
	addAnim(
		"BurnerFlame",
		Vector3.new(3.4, 4.2, 3.4),
		CFrame.new(0, -1.6, 0),
		Color3.fromRGB(255, 198, 72),
		Enum.Material.Neon,
		true
	)
	-- Twin suspension struts + wicker basket
	addAnim(
		"StrutL",
		Vector3.new(0.55, 7.5, 0.55),
		CFrame.new(-3.0, -3.5, 0),
		Color3.fromRGB(112, 78, 48),
		Enum.Material.SmoothPlastic
	)
	addAnim(
		"StrutR",
		Vector3.new(0.55, 7.5, 0.55),
		CFrame.new(3.0, -3.5, 0),
		Color3.fromRGB(112, 78, 48),
		Enum.Material.SmoothPlastic
	)
	addAnim(
		"Basket",
		Vector3.new(8.0, 5.4, 8.0),
		CFrame.new(0, -8.5, 0),
		Color3.fromRGB(168, 114, 62),
		Enum.Material.SmoothPlastic
	)

	table.insert(bobbers, {
		parts = children,
		relBaseCf = CFrame.new(basePos),
		altitude = basePos.Y,
		bobAmp = 4.2 + WorldLayout.hash01(idx, 101) * 2.5,
		swayAmpRad = math.rad(4.5),
		speed = 0.72 + WorldLayout.hash01(idx, 102) * 0.35,
		phase = idx * 1.45,
	})
end

-- Stretch 1B: Floating Kite-Buoy Signal Tower (Harbor -> Breeze)
local function buildKiteBuoyTower(parent: Instance, idx: number, pos: Vector3, side: number)
	local baseCf = CFrame.new(pos) * CFrame.Angles(0, side * math.rad(-18), 0)
	addPart(
		parent,
		`BuoyHull_{idx}`,
		Vector3.new(12, 6.5, 12),
		baseCf,
		Color3.fromRGB(224, 76, 56),
		Enum.Material.SmoothPlastic,
		0,
		nil,
		true
	)
	addPart(
		parent,
		`BuoyBand_{idx}`,
		Vector3.new(12.8, 2.2, 12.8),
		baseCf * CFrame.new(0, 0.4, 0),
		Color3.fromRGB(252, 246, 234),
		Enum.Material.SmoothPlastic
	)
	addPart(
		parent,
		`BuoyMast_{idx}`,
		Vector3.new(1.6, 26, 1.6),
		baseCf * CFrame.new(0, 14, 0),
		Color3.fromRGB(134, 88, 54),
		Enum.Material.SmoothPlastic
	)
	addPart(
		parent,
		`BuoyCrossarm_{idx}`,
		Vector3.new(11, 1.2, 1.2),
		baseCf * CFrame.new(0, 21, 0),
		Color3.fromRGB(246, 194, 78),
		Enum.Material.SmoothPlastic
	)
	addPart(
		parent,
		`BuoyPennant_{idx}`,
		Vector3.new(9.5, 3.2, 0.5),
		baseCf * CFrame.new(-side * 5.2, 24, 0) * CFrame.Angles(0, 0, side * math.rad(8)),
		Color3.fromRGB(86, 224, 255),
		Enum.Material.SmoothPlastic
	)
	local beacon = addPart(
		parent,
		`BuoyBeacon_{idx}`,
		Vector3.new(4.2, 4.2, 4.2),
		baseCf * CFrame.new(0, 28, 0),
		Color3.fromRGB(255, 216, 92),
		Enum.Material.Neon,
		0.08,
		Enum.PartType.Ball
	)
	table.insert(pulses, {
		part = beacon,
		altitude = pos.Y + 28,
		baseTransparency = 0.14,
		pulseAmp = 0.12,
		speed = 3.0,
		phase = idx * 1.7,
	})
end

-- Stretch 1C: Festive Paper-Lantern Garland spanning overhead across the gorge
local function buildLanternGarland(parent: Instance, idx: number, altitude: number)
	local b = WorldLayout.getBounds(altitude)
	local halfSpan = b.flankClearX + 26
	local zPos = b.kiteZ - 58
	local archY = altitude + 30

	for _, side in { -1, 1 } do
		addPart(
			parent,
			`GarlandPost_{idx}_{side}`,
			Vector3.new(3.8, 34, 3.8),
			CFrame.new(side * halfSpan, archY - 8, zPos),
			Color3.fromRGB(142, 74, 52),
			Enum.Material.SmoothPlastic
		)
	end
	local lanternColors = {
		Color3.fromRGB(255, 208, 82),
		Color3.fromRGB(255, 108, 92),
		Color3.fromRGB(98, 236, 255),
		Color3.fromRGB(118, 242, 146),
	}
	local count = 9
	for i = 0, count - 1 do
		local t = i / (count - 1)
		local lx = -halfSpan + t * (halfSpan * 2)
		local sag = math.sin(t * math.pi) * 10
		addPart(
			parent,
			`GarlandLantern_{idx}_{i}`,
			Vector3.new(3.4, 4.2, 3.4),
			CFrame.new(lx, archY + 8 - sag, zPos),
			lanternColors[(i % #lanternColors) + 1],
			Enum.Material.Neon,
			0.05,
			nil,
			true
		)
	end
end

-- Stretch 1D: Mossy Sky-Rock with Hanging Vine Tendrils
local function buildMossyVineRock(parent: Instance, idx: number, pos: Vector3, pal: BiomePalette)
	local yaw = WorldLayout.hashRange(idx, 121, -0.5, 0.5)
	local baseCf = CFrame.new(pos) * CFrame.Angles(0, yaw, 0)
	addPart(
		parent,
		`VineCap_{idx}`,
		Vector3.new(20, 3.2, 18),
		baseCf * CFrame.new(0, 1.5, 0),
		pal.capColor,
		Enum.Material.SmoothPlastic
	)
	addPart(
		parent,
		`VineRockA_{idx}`,
		Vector3.new(18, 10, 16),
		baseCf * CFrame.new(0, -4.5, 0),
		pal.rockTop,
		Enum.Material.SmoothPlastic
	)
	addPart(
		parent,
		`VineRockB_{idx}`,
		Vector3.new(9, 12, 9),
		baseCf * CFrame.new(0, -14, 0) * CFrame.Angles(0, math.rad(24), 0),
		pal.rockTip,
		Enum.Material.SmoothPlastic
	)
	local vineOffsets = {
		{ x = -7.5, z = 4.5, len = 18 },
		{ x = 6.8, z = 3.2, len = 24 },
		{ x = -1.5, z = -6.2, len = 15 },
	}
	for vIdx, v in vineOffsets do
		addPart(
			parent,
			`Vine_{idx}_{vIdx}`,
			Vector3.new(0.8, v.len, 0.8),
			baseCf * CFrame.new(v.x, -v.len * 0.5, v.z),
			Color3.fromRGB(68, 174, 78),
			Enum.Material.SmoothPlastic
		)
	end
end

-- Stretch 2A: Moored Wooden Sky-Dirigible / Airship with spinning rear propeller!
local function buildSkyDirigible(parent: Instance, idx: number, pos: Vector3, side: number)
	-- Point slightly across the gorge for dramatic silhouette
	local baseCf = CFrame.new(pos) * CFrame.Angles(0, side * math.rad(-58), 0)
	local cream = Color3.fromRGB(246, 234, 206)
	local crimson = Color3.fromRGB(204, 66, 56)
	local wood = Color3.fromRGB(134, 88, 52)

	-- Stitched dirigible envelope + stripe + dorsal/tail fins
	addPart(
		parent,
		`AirshipEnv_{idx}`,
		Vector3.new(22, 20, 56),
		baseCf * CFrame.new(0, 14, 0),
		cream,
		Enum.Material.SmoothPlastic,
		0,
		nil,
		true
	)
	addPart(
		parent,
		`AirshipStripe_{idx}`,
		Vector3.new(23.0, 6.2, 42),
		baseCf * CFrame.new(0, 14, 0),
		crimson,
		Enum.Material.SmoothPlastic,
		0,
		nil,
		true
	)
	addPart(
		parent,
		`AirshipFinTop_{idx}`,
		Vector3.new(1.2, 10, 14),
		baseCf * CFrame.new(0, 23, -18),
		crimson,
		Enum.Material.SmoothPlastic
	)
	addPart(
		parent,
		`AirshipFinWing_{idx}`,
		Vector3.new(24, 1.2, 11),
		baseCf * CFrame.new(0, 14, -20),
		crimson,
		Enum.Material.SmoothPlastic
	)
	-- Wooden gondola hull + glowing cabin windows + mooring buoy
	addPart(
		parent,
		`AirshipHull_{idx}`,
		Vector3.new(10, 6.5, 24),
		baseCf * CFrame.new(0, -2, 2),
		wood,
		Enum.Material.SmoothPlastic
	)
	addPart(
		parent,
		`AirshipWindows_{idx}`,
		Vector3.new(10.5, 2.2, 15),
		baseCf * CFrame.new(0, -1.6, 2),
		Color3.fromRGB(255, 224, 126),
		Enum.Material.Neon
	)
	addPart(
		parent,
		`AirshipMoorLine_{idx}`,
		Vector3.new(0.7, 26, 0.7),
		baseCf * CFrame.new(0, -15, 11),
		Color3.fromRGB(196, 178, 142),
		Enum.Material.SmoothPlastic
	)

	-- Spinning rear propeller at stern (-Z)
	local propParts: { AnimChild } = {}
	local hub = makeAnimPart(
		parent,
		`AirshipPropHub_{idx}`,
		Vector3.new(2.4, 2.4, 2.6),
		Color3.fromRGB(238, 188, 72),
		Enum.Material.SmoothPlastic,
		0,
		Enum.PartType.Ball
	)
	table.insert(propParts, { part = hub, localCf = CFrame.identity })
	for bIdx = 0, 2 do
		local rot = CFrame.Angles(0, 0, bIdx * (math.pi * 2 / 3))
		local blade = makeAnimPart(
			parent,
			`AirshipBlade_{idx}_{bIdx}`,
			Vector3.new(1.8, 11.5, 0.45),
			wood:Lerp(Color3.new(1, 1, 1), 0.15),
			Enum.Material.SmoothPlastic
		)
		table.insert(propParts, { part = blade, localCf = rot * CFrame.new(0, 5.5, 0) })
	end

	table.insert(spinners, {
		parts = propParts,
		relHubCf = baseCf * CFrame.new(0, -1.5, -11.5),
		altitude = pos.Y,
		axis = Vector3.zAxis,
		speed = 4.6 + WorldLayout.hash01(idx, 201) * 1.5,
		phase = idx * 1.1,
	})
end

-- Stretch 2B: Ancient Floating Stone Aqueduct Arch with Cascading Waterfall
local function buildStoneAqueduct(
	parent: Instance,
	idx: number,
	pos: Vector3,
	yawRad: number,
	pal: BiomePalette
)
	local baseCf = CFrame.new(pos) * CFrame.Angles(0, yawRad, 0)
	local stone = Color3.fromRGB(224, 210, 186)
	local stoneDark = Color3.fromRGB(184, 168, 146)

	-- Channel deck + glowing turquoise water trough
	addPart(
		parent,
		`AqDeck_{idx}`,
		Vector3.new(64, 5.5, 13),
		baseCf * CFrame.new(0, 18, 0),
		stone,
		Enum.Material.SmoothPlastic
	)
	addPart(
		parent,
		`AqWater_{idx}`,
		Vector3.new(62, 2.0, 8.2),
		baseCf * CFrame.new(0, 21.2, 0),
		pal.waterColor,
		Enum.Material.Neon,
		0.16
	)
	-- Twin piers & diagonal arch struts
	for _, side in { -1, 1 } do
		addPart(
			parent,
			`AqPier_{idx}_{side}`,
			Vector3.new(10, 32, 12),
			baseCf * CFrame.new(side * 24, 0, 0),
			stoneDark,
			Enum.Material.SmoothPlastic
		)
		addPart(
			parent,
			`AqArch_{idx}_{side}`,
			Vector3.new(20, 4.5, 11),
			baseCf * CFrame.new(side * 12, 10, 0) * CFrame.Angles(0, 0, side * math.rad(32)),
			stone,
			Enum.Material.SmoothPlastic
		)
		addPart(
			parent,
			`AqRock_{idx}_{side}`,
			Vector3.new(18, 22, 16),
			baseCf * CFrame.new(side * 24, -22, 0) * CFrame.Angles(0, math.rad(side * 20), 0),
			pal.rockMid,
			Enum.Material.SmoothPlastic
		)
	end
	-- Cascading waterfall pouring off the aqueduct's center lip!
	local spillWorld = (baseCf * CFrame.new(0, 20, 6.8)).Position
	buildWaterfall(parent, spillWorld, 11, 88, pal.waterColor, 100 + idx)
end

-- Stretch 2C: Spinning Wooden Windmill (Breeze -> Cloud)
local function buildWindmill(parent: Instance, basePos: Vector3, yawRad: number, seed: number)
	local baseCf = CFrame.new(basePos) * CFrame.Angles(0, yawRad, 0)
	addPart(
		parent,
		"WindmillBase",
		Vector3.new(9.5, 15, 9.5),
		baseCf * CFrame.new(0, 7.5, 0),
		Color3.fromRGB(238, 226, 204),
		Enum.Material.SmoothPlastic
	)
	addPart(
		parent,
		"WindmillUpper",
		Vector3.new(7.4, 12, 7.4),
		baseCf * CFrame.new(0, 19.5, 0),
		Color3.fromRGB(178, 120, 80),
		Enum.Material.SmoothPlastic
	)
	addPart(
		parent,
		"WindmillRoof",
		Vector3.new(9.4, 4.8, 9.4),
		baseCf * CFrame.new(0, 27.2, 0) * CFrame.Angles(0, math.rad(45), 0),
		Color3.fromRGB(204, 68, 56),
		Enum.Material.SmoothPlastic
	)
	addPart(
		parent,
		"WindmillWindow",
		Vector3.new(2.8, 3.8, 0.6),
		baseCf * CFrame.new(0, 12, 5.0),
		Color3.fromRGB(255, 224, 132),
		Enum.Material.Neon
	)

	local bladeParts: { AnimChild } = {}
	local hub = makeAnimPart(
		parent,
		"WindmillHub",
		Vector3.new(2.4, 2.4, 2.2),
		Color3.fromRGB(224, 72, 54),
		Enum.Material.SmoothPlastic
	)
	table.insert(bladeParts, { part = hub, localCf = CFrame.identity })

	for i = 0, 3 do
		local rot = CFrame.Angles(0, 0, i * math.pi * 0.5)
		local sail = makeAnimPart(
			parent,
			`WindmillSail_{i}`,
			Vector3.new(3.8, 15.0, 0.35),
			Color3.fromRGB(252, 242, 214),
			Enum.Material.SmoothPlastic
		)
		table.insert(bladeParts, { part = sail, localCf = rot * CFrame.new(1.5, 8.6, 0.15) })
		local spar = makeAnimPart(
			parent,
			`WindmillSpar_{i}`,
			Vector3.new(0.7, 16.5, 0.6),
			Color3.fromRGB(128, 86, 52),
			Enum.Material.SmoothPlastic
		)
		table.insert(bladeParts, { part = spar, localCf = rot * CFrame.new(0, 8.2, 0) })
	end

	table.insert(spinners, {
		parts = bladeParts,
		relHubCf = baseCf * CFrame.new(0, 21.8, 4.5),
		altitude = basePos.Y + 21.8,
		axis = Vector3.zAxis,
		speed = 0.85 + WorldLayout.hash01(seed, 11) * 0.45,
		phase = WorldLayout.hash01(seed, 17) * math.pi * 2,
	})
end

-- Stretch 2D: Floating Gilded Wind-Turbine Ring (Breeze -> Cloud)
local function buildWindTurbineRing(parent: Instance, idx: number, pos: Vector3, yawRad: number)
	local baseCf = CFrame.new(pos) * CFrame.Angles(0, yawRad, 0)
	local brass = Color3.fromRGB(234, 186, 78)
	local radius = 16

	-- Octagonal outer frame (6 segments)
	for i = 0, 5 do
		local ang = i * (math.pi / 3)
		addPart(
			parent,
			`TurbineFrame_{idx}_{i}`,
			Vector3.new(17.5, 2.6, 3.2),
			baseCf * CFrame.Angles(0, 0, ang) * CFrame.new(0, radius, 0),
			brass,
			Enum.Material.SmoothPlastic
		)
	end

	-- Spinning inner wind vanes
	local rotorParts: { AnimChild } = {}
	local core = makeAnimPart(
		parent,
		`TurbineCore_{idx}`,
		Vector3.new(4.2, 4.2, 4.2),
		Color3.fromRGB(118, 242, 255),
		Enum.Material.Neon,
		0.08,
		Enum.PartType.Ball
	)
	table.insert(rotorParts, { part = core, localCf = CFrame.identity })
	for i = 0, 2 do
		local rot = CFrame.Angles(0, 0, i * (math.pi * 2 / 3))
		local vane = makeAnimPart(
			parent,
			`TurbineVane_{idx}_{i}`,
			Vector3.new(3.2, 13.5, 0.55),
			Color3.fromRGB(252, 246, 228),
			Enum.Material.SmoothPlastic
		)
		table.insert(rotorParts, {
			part = vane,
			localCf = rot * CFrame.new(0, 7.2, 0) * CFrame.Angles(0, math.rad(18), 0),
		})
	end

	table.insert(spinners, {
		parts = rotorParts,
		relHubCf = baseCf,
		altitude = pos.Y,
		axis = Vector3.zAxis,
		speed = 1.65 + WorldLayout.hash01(idx, 215) * 0.65,
		phase = idx * 0.9,
	})
end

-- Stretch 3A: Crimson-Gold Sky Torii Gate spanning overhead (Cloud -> Storm)
local function buildSkyToriiGate(parent: Instance, idx: number, altitude: number, pal: BiomePalette)
	local b = WorldLayout.getBounds(altitude)
	local halfSpan = b.flankClearX + 26
	local zPos = b.kiteZ - 60
	local topY = altitude + 42
	local crimson = Color3.fromRGB(216, 54, 48)

	for _, side in { -1, 1 } do
		addPart(
			parent,
			`ToriiCloudBase_{idx}_{side}`,
			Vector3.new(28, 12, 24),
			CFrame.new(side * halfSpan, topY - 72, zPos),
			Color3.fromRGB(250, 246, 255),
			Enum.Material.SmoothPlastic,
			0.2,
			nil,
			true
		)
		addPart(
			parent,
			`ToriiRock_{idx}_{side}`,
			Vector3.new(20, 28, 18),
			CFrame.new(side * halfSpan, topY - 84, zPos) * CFrame.Angles(0, math.rad(side * 22), 0),
			pal.rockMid,
			Enum.Material.SmoothPlastic
		)
		addPart(
			parent,
			`ToriiPillar_{idx}_{side}`,
			Vector3.new(6.8, 72, 6.8),
			CFrame.new(side * halfSpan, topY - 34, zPos),
			crimson,
			Enum.Material.SmoothPlastic
		)
		addPart(
			parent,
			`ToriiCap_{idx}_{side}`,
			Vector3.new(10, 4.2, 10),
			CFrame.new(side * halfSpan, topY - 2, zPos),
			pal.trimColor,
			Enum.Material.SmoothPlastic
		)
	end
	addPart(
		parent,
		`ToriiLowerBeam_{idx}`,
		Vector3.new(halfSpan * 2 + 22, 5.2, 6.8),
		CFrame.new(0, topY - 10, zPos),
		crimson,
		Enum.Material.SmoothPlastic
	)
	addPart(
		parent,
		`ToriiTopBeam_{idx}`,
		Vector3.new(halfSpan * 2 + 48, 7.6, 11),
		CFrame.new(0, topY + 2, zPos),
		crimson,
		Enum.Material.SmoothPlastic
	)
	addPart(
		parent,
		`ToriiGoldTrim_{idx}`,
		Vector3.new(halfSpan * 2 + 50, 2.4, 12),
		CFrame.new(0, topY + 6.8, zPos),
		pal.trimColor,
		Enum.Material.Neon,
		0.12
	)
end

-- Stretch 3B: Floating Golden Bell Shrine (Cloud -> Storm)
local function buildGoldenBellShrine(parent: Instance, idx: number, pos: Vector3, pal: BiomePalette)
	local baseCf = CFrame.new(pos)
		* CFrame.Angles(0, WorldLayout.hashRange(idx, 301, -0.35, 0.35), 0)
	local crimson = Color3.fromRGB(208, 56, 52)
	local gold = Color3.fromRGB(255, 206, 66)

	addPart(
		parent,
		`BellPlinth_{idx}`,
		Vector3.new(26, 4.5, 26),
		baseCf,
		Color3.fromRGB(252, 248, 242),
		Enum.Material.SmoothPlastic
	)
	addPart(
		parent,
		`BellCloud_{idx}`,
		Vector3.new(32, 11, 30),
		baseCf * CFrame.new(0, -5, 0),
		Color3.fromRGB(250, 248, 255),
		Enum.Material.SmoothPlastic,
		0.25,
		nil,
		true
	)
	addPart(
		parent,
		`BellSpire_{idx}`,
		Vector3.new(14, 20, 14),
		baseCf * CFrame.new(0, -16, 0) * CFrame.Angles(0, math.rad(45), 0),
		pal.rockTip,
		Enum.Material.SmoothPlastic
	)
	for _, sx in { -1, 1 } do
		for _, sz in { -1, 1 } do
			addPart(
				parent,
				`BellPost_{idx}_{sx}_{sz}`,
				Vector3.new(2.4, 20, 2.4),
				baseCf * CFrame.new(sx * 9.5, 12, sz * 9.5),
				crimson,
				Enum.Material.SmoothPlastic
			)
		end
	end
	addPart(
		parent,
		`BellRoofA_{idx}`,
		Vector3.new(30, 4.2, 30),
		baseCf * CFrame.new(0, 23, 0),
		crimson,
		Enum.Material.SmoothPlastic
	)
	addPart(
		parent,
		`BellRoofB_{idx}`,
		Vector3.new(18, 4.5, 18),
		baseCf * CFrame.new(0, 27.2, 0),
		gold,
		Enum.Material.SmoothPlastic
	)

	-- Gently bobbing & glowing giant temple bell suspended inside
	local bellChildren: { AnimChild } = {}
	local bellBody = makeAnimPart(
		parent,
		`BellBody_{idx}`,
		Vector3.new(8.5, 10.5, 8.5),
		gold,
		Enum.Material.SmoothPlastic,
		0,
		nil,
		true
	)
	local bellGlow = makeAnimPart(
		parent,
		`BellRim_{idx}`,
		Vector3.new(9.8, 2.2, 9.8),
		Color3.fromRGB(255, 236, 134),
		Enum.Material.Neon
	)
	table.insert(bellChildren, { part = bellBody, localCf = CFrame.new(0, 0, 0) })
	table.insert(bellChildren, { part = bellGlow, localCf = CFrame.new(0, -3.8, 0) })
	table.insert(bobbers, {
		parts = bellChildren,
		relBaseCf = baseCf * CFrame.new(0, 12.5, 0),
		altitude = pos.Y + 12.5,
		bobAmp = 1.6,
		swayAmpRad = math.rad(6),
		speed = 1.15,
		phase = idx * 1.8,
	})
end

-- Stretch 3C: Sunken Marble Temple Colonnade encircled by soft cloud skirts
local function buildMarbleColonnade(parent: Instance, idx: number, pos: Vector3, pal: BiomePalette)
	local baseCf = CFrame.new(pos)
	local marble = Color3.fromRGB(250, 246, 240)
	addPart(
		parent,
		`ColPlinth_{idx}`,
		Vector3.new(58, 6, 24),
		baseCf,
		marble,
		Enum.Material.SmoothPlastic
	)
	addPart(
		parent,
		`ColCloudL_{idx}`,
		Vector3.new(38, 12, 28),
		baseCf * CFrame.new(-16, -6, 2),
		Color3.fromRGB(250, 248, 255),
		Enum.Material.SmoothPlastic,
		0.24,
		nil,
		true
	)
	addPart(
		parent,
		`ColCloudR_{idx}`,
		Vector3.new(38, 12, 28),
		baseCf * CFrame.new(16, -6, -2),
		Color3.fromRGB(250, 248, 255),
		Enum.Material.SmoothPlastic,
		0.24,
		nil,
		true
	)
	for p = 0, 3 do
		local px = -21 + p * 14
		addPart(
			parent,
			`ColPillar_{idx}_{p}`,
			Vector3.new(4.2, 26, 4.2),
			baseCf * CFrame.new(px, 16, 4),
			marble,
			Enum.Material.SmoothPlastic
		)
	end
	addPart(
		parent,
		`ColRoof_{idx}`,
		Vector3.new(62, 5.2, 26),
		baseCf * CFrame.new(0, 31, 0),
		pal.trimColor,
		Enum.Material.SmoothPlastic
	)
	addPart(
		parent,
		`ColPediment_{idx}`,
		Vector3.new(42, 4.2, 18),
		baseCf * CFrame.new(0, 35.5, 0),
		marble,
		Enum.Material.SmoothPlastic
	)
	addPart(
		parent,
		`ColBrazierL_{idx}`,
		Vector3.new(4.2, 4.2, 4.2),
		baseCf * CFrame.new(-24, 5.5, 10),
		pal.accentGlow,
		Enum.Material.Neon,
		0.1,
		Enum.PartType.Ball
	)
	addPart(
		parent,
		`ColBrazierR_{idx}`,
		Vector3.new(4.2, 4.2, 4.2),
		baseCf * CFrame.new(24, 5.5, 10),
		pal.accentGlow,
		Enum.Material.Neon,
		0.1,
		Enum.PartType.Ball
	)
end

-- Stretch 3D: Brass Weather-Vane Observatory with rotating brass ring
local function buildBrassObservatory(parent: Instance, idx: number, pos: Vector3, pal: BiomePalette)
	local baseCf = CFrame.new(pos)
	local brass = Color3.fromRGB(232, 182, 74)
	addPart(
		parent,
		`ObsBase_{idx}`,
		Vector3.new(22, 16, 22),
		baseCf * CFrame.new(0, -6, 0),
		pal.rockMid,
		Enum.Material.SmoothPlastic
	)
	addPart(
		parent,
		`ObsDome_{idx}`,
		Vector3.new(20, 16, 20),
		baseCf * CFrame.new(0, 7, 0),
		Color3.fromRGB(244, 238, 228),
		Enum.Material.SmoothPlastic,
		0,
		nil,
		true
	)
	addPart(
		parent,
		`ObsSpire_{idx}`,
		Vector3.new(2.2, 20, 2.2),
		baseCf * CFrame.new(0, 22, 0),
		brass,
		Enum.Material.SmoothPlastic
	)

	local ringParts: { AnimChild } = {}
	local coreOrb = makeAnimPart(
		parent,
		`ObsOrb_{idx}`,
		Vector3.new(4.8, 4.8, 4.8),
		pal.accentGlow,
		Enum.Material.Neon,
		0.08,
		Enum.PartType.Ball
	)
	table.insert(ringParts, { part = coreOrb, localCf = CFrame.identity })
	-- Rotating brass vane + 6-segment armillary ring
	local vane = makeAnimPart(
		parent,
		`ObsVane_{idx}`,
		Vector3.new(24, 1.4, 1.4),
		brass,
		Enum.Material.SmoothPlastic
	)
	table.insert(ringParts, { part = vane, localCf = CFrame.identity })
	for s = 0, 5 do
		local ang = s * (math.pi / 3)
		local seg = makeAnimPart(
			parent,
			`ObsRing_{idx}_{s}`,
			Vector3.new(11.5, 1.4, 1.4),
			brass,
			Enum.Material.SmoothPlastic
		)
		table.insert(
			ringParts,
			{ part = seg, localCf = CFrame.Angles(0, ang, 0) * CFrame.new(0, 0, 10.2) }
		)
	end

	table.insert(spinners, {
		parts = ringParts,
		relHubCf = baseCf * CFrame.new(0, 28, 0) * CFrame.Angles(math.rad(18), 0, math.rad(12)),
		altitude = pos.Y + 28,
		axis = Vector3.yAxis,
		speed = 0.75 + WorldLayout.hash01(idx, 333) * 0.4,
		phase = idx * 1.6,
	})
end

-- Stretch 3E: Transitioning Dark Thunderhead Anvil Rock with glowing cyan storm cracks!
local function buildThunderheadAnvilRock(parent: Instance, idx: number, pos: Vector3, side: number)
	local baseCf = CFrame.new(pos) * CFrame.Angles(0, side * math.rad(22), 0)
	local darkRock = Color3.fromRGB(48, 52, 82)
	local abyssRock = Color3.fromRGB(28, 30, 56)
	local cyanGlow = Color3.fromRGB(88, 246, 255)

	addPart(
		parent,
		`AnvilTop_{idx}`,
		Vector3.new(46, 9, 34),
		baseCf * CFrame.new(0, 8, 0),
		darkRock,
		Enum.Material.SmoothPlastic
	)
	addPart(
		parent,
		`AnvilNeck_{idx}`,
		Vector3.new(26, 16, 22),
		baseCf * CFrame.new(0, -4, 0),
		abyssRock,
		Enum.Material.SmoothPlastic
	)
	addPart(
		parent,
		`AnvilTip_{idx}`,
		Vector3.new(12, 20, 12),
		baseCf * CFrame.new(0, -20, 0) * CFrame.Angles(0, math.rad(35), 0),
		abyssRock,
		Enum.Material.SmoothPlastic
	)

	-- Glowing cyan storm cracks splitting the anvil mesa
	local crackOffsets = {
		CFrame.new(-8, 6, 14) * CFrame.Angles(0, 0, math.rad(26)),
		CFrame.new(9, 4, 15) * CFrame.Angles(0, 0, math.rad(-32)),
		CFrame.new(0, -5, 11.5) * CFrame.Angles(0, 0, math.rad(14)),
		CFrame.new(0, 13, 0) * CFrame.Angles(0, math.rad(18), 0),
	}
	for cIdx, cCf in crackOffsets do
		local crack = addPart(
			parent,
			`AnvilCrack_{idx}_{cIdx}`,
			Vector3.new(if cIdx == 4 then 34 else 2.0, if cIdx == 4 then 1.4 else 16, 2.0),
			baseCf * cCf,
			cyanGlow,
			Enum.Material.Neon,
			0.12
		)
		table.insert(pulses, {
			part = crack,
			altitude = pos.Y,
			baseTransparency = 0.16,
			pulseAmp = 0.14,
			speed = 5.5 + cIdx,
			phase = idx * 1.4 + cIdx,
		})
	end
end

-- Stretch 4A: Shattered Obsidian Meteor Cluster hovering in angled rings (Storm -> Aurora)
local function buildObsidianMeteorCluster(parent: Instance, idx: number, pos: Vector3)
	local baseCf = CFrame.new(pos)
		* CFrame.Angles(math.rad(14), WorldLayout.hashRange(idx, 401, -0.8, 0.8), math.rad(-12))
	local obsidian = Color3.fromRGB(36, 34, 62)
	local emberCol = if idx % 2 == 0
		then Color3.fromRGB(168, 96, 255)
		else Color3.fromRGB(92, 244, 255)

	local children: { AnimChild } = {}
	local core = makeAnimPart(
		parent,
		`MeteorCore_{idx}`,
		Vector3.new(11, 11, 11),
		emberCol,
		Enum.Material.Neon,
		0.12,
		Enum.PartType.Ball
	)
	table.insert(children, { part = core, localCf = CFrame.identity })

	for m = 0, 5 do
		local ang = m * (math.pi / 3)
		local r = 16 + (m % 2) * 5
		local sz = Vector3.new(7 + (m % 3) * 2.5, 9 + ((m + 1) % 3) * 2.5, 7 + (m % 2) * 3)
		local chunk =
			makeAnimPart(parent, `MeteorChunk_{idx}_{m}`, sz, obsidian, Enum.Material.SmoothPlastic)
		table.insert(children, {
			part = chunk,
			localCf = CFrame.new(math.cos(ang) * r, math.sin(ang * 2) * 4.5, math.sin(ang) * r)
				* CFrame.Angles(m * 0.7, m * 1.1, m * 0.5),
		})
	end

	table.insert(bobbers, {
		parts = children,
		relBaseCf = baseCf,
		altitude = pos.Y,
		bobAmp = 3.8,
		swayAmpRad = math.rad(12),
		speed = 0.62 + WorldLayout.hash01(idx, 405) * 0.3,
		phase = idx * 1.3,
	})
end

-- Stretch 4B: Volcanic Tesla Relay Spires arcing pulsing neon cyan/violet lightning overhead
local function buildTeslaRelayGate(
	parent: Instance,
	idx: number,
	altitude: number,
	pal: BiomePalette
)
	local b = WorldLayout.getBounds(altitude)
	local halfSpan = b.flankClearX + 26
	local zPos = b.kiteZ - 60
	local topY = altitude + 36
	local arcCol = if idx % 2 == 0
		then Color3.fromRGB(94, 246, 255)
		else Color3.fromRGB(186, 108, 255)

	for _, side in { -1, 1 } do
		addPart(
			parent,
			`TeslaRock_{idx}_{side}`,
			Vector3.new(24, 34, 22),
			CFrame.new(side * halfSpan, topY - 62, zPos) * CFrame.Angles(0, math.rad(side * 24), 0),
			pal.rockTip,
			Enum.Material.SmoothPlastic
		)
		addPart(
			parent,
			`TeslaPylon_{idx}_{side}`,
			Vector3.new(9.5, 62, 9.5),
			CFrame.new(side * halfSpan, topY - 22, zPos),
			pal.rockMid,
			Enum.Material.SmoothPlastic
		)
		addPart(
			parent,
			`TeslaCoil_{idx}_{side}`,
			Vector3.new(15, 3.2, 15),
			CFrame.new(side * halfSpan, topY + 2, zPos),
			pal.trimColor,
			Enum.Material.SmoothPlastic
		)
		addPart(
			parent,
			`TeslaOrb_{idx}_{side}`,
			Vector3.new(9.5, 9.5, 9.5),
			CFrame.new(side * halfSpan, topY + 13, zPos),
			arcCol,
			Enum.Material.Neon,
			0.08,
			Enum.PartType.Ball
		)
	end

	local segs = 5
	local prev = Vector3.new(-halfSpan, topY + 13, zPos)
	for s = 1, segs do
		local t = s / segs
		local nx = -halfSpan + t * (halfSpan * 2)
		local ny = topY + 13 + (if s == segs then 0 else (if s % 2 == 0 then 11 else -9))
		local nextPt = Vector3.new(nx, ny, zPos)
		local mid = (prev + nextPt) * 0.5
		local len = (nextPt - prev).Magnitude
		local arc = addPart(
			parent,
			`TeslaArc_{idx}_{s}`,
			Vector3.new(1.8, 1.8, len),
			CFrame.lookAt(mid, nextPt),
			arcCol,
			Enum.Material.Neon,
			0.18
		)
		table.insert(pulses, {
			part = arc,
			altitude = topY + 13,
			baseTransparency = 0.22,
			pulseAmp = 0.2,
			speed = 7.8 + s * 1.1,
			phase = idx * 2.1 + s * 0.85,
		})
		prev = nextPt
	end
end

-- Stretch 4C: Wrecked Sky-Skiff Hull suspended mid-updraft (Storm -> Aurora)
local function buildWreckedSkySkiff(parent: Instance, idx: number, pos: Vector3, side: number)
	local baseCf = CFrame.new(pos)
		* CFrame.Angles(math.rad(16), side * math.rad(-42), math.rad(side * 24))
	local darkWood = Color3.fromRGB(82, 58, 52)
	local iron = Color3.fromRGB(64, 68, 96)
	local sailGlow = Color3.fromRGB(142, 224, 255)

	local children: { AnimChild } = {}
	local function addWreck(
		name: string,
		size: Vector3,
		localCf: CFrame,
		col: Color3,
		mat: Enum.Material,
		tr: number?
	)
		local p = makeAnimPart(parent, `Skiff_{idx}_{name}`, size, col, mat, tr)
		table.insert(children, { part = p, localCf = localCf })
	end

	addWreck(
		"HullMain",
		Vector3.new(12, 7, 30),
		CFrame.new(0, 0, 0),
		darkWood,
		Enum.Material.SmoothPlastic
	)
	addWreck(
		"Prow",
		Vector3.new(8, 6, 12),
		CFrame.new(0, 1.5, 19) * CFrame.Angles(math.rad(14), 0, 0),
		iron,
		Enum.Material.SmoothPlastic
	)
	addWreck(
		"SternBroken",
		Vector3.new(10, 5, 9),
		CFrame.new(1.5, -1, -17) * CFrame.Angles(math.rad(-18), math.rad(16), 0),
		darkWood,
		Enum.Material.SmoothPlastic
	)
	addWreck(
		"MastSnapped",
		Vector3.new(1.6, 22, 1.6),
		CFrame.new(0, 11, 2) * CFrame.Angles(math.rad(12), 0, math.rad(-18)),
		darkWood,
		Enum.Material.SmoothPlastic
	)
	addWreck(
		"Yardarm",
		Vector3.new(18, 1.2, 1.2),
		CFrame.new(-3, 16, 4) * CFrame.Angles(0, 0, math.rad(-22)),
		darkWood,
		Enum.Material.SmoothPlastic
	)
	addWreck(
		"TatteredSailA",
		Vector3.new(14, 11, 0.5),
		CFrame.new(-3, 10, 4.8) * CFrame.Angles(math.rad(10), 0, math.rad(-18)),
		sailGlow,
		Enum.Material.Neon,
		0.35
	)
	addWreck(
		"RudderFin",
		Vector3.new(1.2, 7, 9),
		CFrame.new(0, -4, -14),
		iron,
		Enum.Material.SmoothPlastic
	)
	addWreck(
		"LanternGlow",
		Vector3.new(3.2, 3.2, 3.2),
		CFrame.new(0, 5, 22),
		Color3.fromRGB(255, 186, 86),
		Enum.Material.Neon,
		0.08
	)

	table.insert(bobbers, {
		parts = children,
		relBaseCf = baseCf,
		altitude = pos.Y,
		bobAmp = 5.0,
		swayAmpRad = math.rad(8.5),
		speed = 0.58 + WorldLayout.hash01(idx, 444) * 0.25,
		phase = idx * 1.9,
	})
end

-- Stretch 4D: Spinning Celestial Astrolabe Rings (intersecting gilded neon rings!)
local function buildCelestialAstrolabe(parent: Instance, idx: number, pos: Vector3)
	local baseCf = CFrame.new(pos)
		* CFrame.Angles(math.rad(22), WorldLayout.hashRange(idx, 480, -0.5, 0.5), math.rad(16))
	local gold = Color3.fromRGB(255, 212, 92)
	local neonCyan = Color3.fromRGB(118, 248, 255)
	local neonPink = Color3.fromRGB(255, 118, 228)

	-- Glowing central star core
	addPart(
		parent,
		`AstroCore_{idx}`,
		Vector3.new(7.5, 7.5, 7.5),
		baseCf,
		neonCyan,
		Enum.Material.Neon,
		0.06,
		Enum.PartType.Ball
	)

	-- Outer rotating gilded ring (5 segments)
	local outerParts: { AnimChild } = {}
	for i = 0, 4 do
		local ang = i * (math.pi * 2 / 5)
		local seg = makeAnimPart(
			parent,
			`AstroOuter_{idx}_{i}`,
			Vector3.new(21, 2.2, 2.2),
			gold,
			Enum.Material.SmoothPlastic
		)
		table.insert(
			outerParts,
			{ part = seg, localCf = CFrame.Angles(0, 0, ang) * CFrame.new(0, 17, 0) }
		)
	end
	table.insert(spinners, {
		parts = outerParts,
		relHubCf = baseCf,
		altitude = pos.Y,
		axis = Vector3.zAxis,
		speed = 0.65,
		phase = idx * 1.2,
	})

	-- Inner counter-rotating neon ring (5 segments, orthogonal plane!)
	local innerParts: { AnimChild } = {}
	for i = 0, 4 do
		local ang = i * (math.pi * 2 / 5)
		local seg = makeAnimPart(
			parent,
			`AstroInner_{idx}_{i}`,
			Vector3.new(15, 1.6, 1.6),
			neonPink,
			Enum.Material.Neon,
			0.12
		)
		table.insert(
			innerParts,
			{ part = seg, localCf = CFrame.Angles(0, ang, 0) * CFrame.new(0, 0, 12.2) }
		)
	end
	table.insert(spinners, {
		parts = innerParts,
		relHubCf = baseCf,
		altitude = pos.Y,
		axis = Vector3.yAxis,
		speed = -1.05,
		phase = idx * 2.3,
	})
end

-- Stretch 5A: Giant Rotating Star-Gate (Aurora Crown & Beyond, 5,000m-8,200m)
local function buildRotatingStarGate(
	parent: Instance,
	idx: number,
	altitude: number,
	pal: BiomePalette
)
	local b = WorldLayout.getBounds(altitude)
	local halfSpan = b.flankClearX + 26
	local zPos = b.kiteZ - 64
	local centerY = altitude + 48

	-- Twin flanking celestial pylons
	for _, side in { -1, 1 } do
		addPart(
			parent,
			`StarGatePylon_{idx}_{side}`,
			Vector3.new(11, 78, 11),
			CFrame.new(side * halfSpan, centerY - 26, zPos)
				* CFrame.Angles(0, math.rad(45), side * math.rad(-7)),
			pal.rockTop,
			Enum.Material.SmoothPlastic
		)
		addPart(
			parent,
			`StarGateGem_{idx}_{side}`,
			Vector3.new(8.5, 14, 8.5),
			CFrame.new(side * halfSpan, centerY + 16, zPos) * CFrame.Angles(0, math.rad(45), 0),
			pal.accentGlow,
			Enum.Material.Neon,
			0.1
		)
	end

	-- Massive rotating ring of 8 luminous star-prisms spinning around the gateway!
	local ringRadius = math.min(halfSpan - 12, 86)
	local ringParts: { AnimChild } = {}
	local ringCols = {
		Color3.fromRGB(122, 248, 255),
		Color3.fromRGB(255, 128, 232),
		Color3.fromRGB(255, 224, 108),
		Color3.fromRGB(142, 255, 198),
	}
	for i = 0, 7 do
		local ang = i * (math.pi / 4)
		local prism = makeAnimPart(
			parent,
			`StarGatePrism_{idx}_{i}`,
			Vector3.new(26, 4.2, 4.2),
			ringCols[(i % #ringCols) + 1],
			Enum.Material.Neon,
			0.16
		)
		table.insert(ringParts, {
			part = prism,
			localCf = CFrame.Angles(0, 0, ang) * CFrame.new(0, ringRadius, 0),
		})
	end

	table.insert(spinners, {
		parts = ringParts,
		relHubCf = CFrame.new(0, centerY + 24, zPos),
		altitude = centerY + 24,
		axis = Vector3.zAxis,
		speed = 0.34 * (if idx % 2 == 0 then 1 else -1),
		phase = idx * 0.8,
	})
end

-- Stretch 5B: Luminous Prism Crystal Arch (Aurora Crown & Beyond)
local function buildPrismCrystalArch(
	parent: Instance,
	idx: number,
	altitude: number,
	pal: BiomePalette
)
	local b = WorldLayout.getBounds(altitude)
	local halfSpan = b.flankClearX + 26
	local zPos = b.kiteZ - 62
	local archY = altitude + 44
	local cols = {
		Color3.fromRGB(126, 248, 255),
		Color3.fromRGB(255, 124, 228),
		Color3.fromRGB(255, 226, 104),
	}

	for _, side in { -1, 1 } do
		addPart(
			parent,
			`PrismBase_{idx}_{side}`,
			Vector3.new(22, 28, 20),
			CFrame.new(side * halfSpan, archY - 46, zPos) * CFrame.Angles(0, math.rad(side * 30), 0),
			pal.rockMid,
			Enum.Material.SmoothPlastic
		)
		addPart(
			parent,
			`PrismPillar_{idx}_{side}`,
			Vector3.new(9, 54, 9),
			CFrame.new(side * (halfSpan - 6), archY - 12, zPos)
				* CFrame.Angles(0, math.rad(45), side * math.rad(16)),
			cols[1],
			Enum.Material.Neon,
			0.18
		)
		addPart(
			parent,
			`PrismShoulder_{idx}_{side}`,
			Vector3.new(42, 7.5, 7.5),
			CFrame.new(side * (halfSpan * 0.45), archY + 18, zPos)
				* CFrame.Angles(0, 0, side * math.rad(-22)),
			cols[2],
			Enum.Material.Neon,
			0.2
		)
	end
	addPart(
		parent,
		`PrismApex_{idx}`,
		Vector3.new(18, 18, 18),
		CFrame.new(0, archY + 28, zPos) * CFrame.Angles(math.rad(45), math.rad(45), 0),
		cols[3],
		Enum.Material.Neon,
		0.1
	)
	addPart(
		parent,
		`PrismHalo_{idx}`,
		Vector3.new(halfSpan * 1.4, 2.8, 2.8),
		CFrame.new(0, archY + 28, zPos - 6),
		cols[1],
		Enum.Material.Neon,
		0.24
	)
end

-- Stretch 5C: Shimmering Aurora Ribbon Curtain (Aurora Crown & Beyond)
local function buildAuroraCurtain(parent: Instance, idx: number, altitude: number)
	local b = WorldLayout.getBounds(altitude)
	local zPos = b.backdropZ - 32
	local sideOffset = (if idx % 2 == 0 then -1 else 1) * 42
	local curtainCols = {
		Color3.fromRGB(112, 255, 206),
		Color3.fromRGB(122, 242, 255),
		Color3.fromRGB(196, 134, 255),
		Color3.fromRGB(255, 118, 224),
		Color3.fromRGB(255, 224, 112),
	}
	for s = 1, 5 do
		local x = sideOffset + (s - 3) * 48
		local y = altitude + 26 + math.sin(s * 1.1 + idx) * 18
		local band = addPart(
			parent,
			`AuroraCurtain_{idx}_{s}`,
			Vector3.new(38, 76 + (s % 2) * 26, 2.4),
			CFrame.new(x, y, zPos - (s % 3) * 14)
				* CFrame.Angles(0, math.rad((s - 3) * 10), math.rad((s - 3) * 4)),
			curtainCols[s],
			Enum.Material.Neon,
			0.42
		)
		table.insert(pulses, {
			part = band,
			altitude = y,
			baseTransparency = 0.44,
			pulseAmp = 0.2,
			speed = 1.6 + s * 0.35,
			phase = idx * 1.5 + s * 0.9,
		})
	end
end

-- Stretch 5D: Ancient Floating Crown Monolith with hovering halo ring (Aurora & Beyond)
local function buildCrownMonolith(parent: Instance, idx: number, pos: Vector3, pal: BiomePalette)
	local baseCf = CFrame.new(pos) * CFrame.Angles(0, WorldLayout.hashRange(idx, 550, -0.4, 0.4), 0)
	addPart(
		parent,
		`MonoLower_{idx}`,
		Vector3.new(12, 34, 12),
		baseCf * CFrame.new(0, -14, 0) * CFrame.Angles(0, math.rad(45), 0),
		pal.rockMid,
		Enum.Material.SmoothPlastic
	)
	addPart(
		parent,
		`MonoRuneBand_{idx}`,
		Vector3.new(13.2, 4.2, 13.2),
		baseCf * CFrame.new(0, 6, 0) * CFrame.Angles(0, math.rad(45), 0),
		pal.accentGlow,
		Enum.Material.Neon,
		0.1
	)
	addPart(
		parent,
		`MonoUpper_{idx}`,
		Vector3.new(10, 22, 10),
		baseCf * CFrame.new(0, 20, 0) * CFrame.Angles(0, math.rad(45), 0),
		pal.rockTop,
		Enum.Material.SmoothPlastic
	)
	addPart(
		parent,
		`MonoTip_{idx}`,
		Vector3.new(7, 10, 7),
		baseCf * CFrame.new(0, 36, 0) * CFrame.Angles(0, math.rad(45), 0),
		pal.trimColor,
		Enum.Material.Neon,
		0.12
	)

	-- Hovering crown halo bobbing cleanly above the monolith peak
	local haloParts: { AnimChild } = {}
	for h = 0, 3 do
		local ang = h * (math.pi * 0.5)
		local seg = makeAnimPart(
			parent,
			`MonoHalo_{idx}_{h}`,
			Vector3.new(14, 2.2, 2.2),
			Color3.fromRGB(255, 220, 104),
			Enum.Material.Neon,
			0.14
		)
		table.insert(
			haloParts,
			{ part = seg, localCf = CFrame.Angles(0, ang, 0) * CFrame.new(0, 0, 9.5) }
		)
	end
	table.insert(bobbers, {
		parts = haloParts,
		relBaseCf = baseCf * CFrame.new(0, 46, 0),
		altitude = pos.Y + 46,
		bobAmp = 3.2,
		swayAmpRad = math.rad(6),
		speed = 1.1,
		phase = idx * 1.4,
	})
end

-- Builds all dedicated Inter-World Filler Landmarks filling every stretch from 120m to 8,200m!
local function buildInterWorldFillers(root: Instance)
	local fillerRoot = Instance.new("Folder")
	fillerRoot.Name = "InterWorldFillers"
	fillerRoot.Parent = root

	-- ---- STRETCH 1: Harbor -> Breeze (120m - 440m) ----
	local s1 = Instance.new("Folder")
	s1.Name = "Stretch1_HarborToBreeze"
	s1.Parent = fillerRoot
	local palHarbor = PALETTES.Rooftops
	local balloonAlts = { 145, 205, 270, 335, 405 }
	local balloonPairs = {
		{ Color3.fromRGB(255, 98, 86), Color3.fromRGB(255, 226, 98) },
		{ Color3.fromRGB(78, 198, 255), Color3.fromRGB(255, 248, 232) },
		{ Color3.fromRGB(112, 224, 134), Color3.fromRGB(255, 196, 76) },
		{ Color3.fromRGB(255, 136, 198), Color3.fromRGB(255, 244, 178) },
		{ Color3.fromRGB(255, 168, 66), Color3.fromRGB(108, 236, 255) },
	}
	for i, alt in balloonAlts do
		local b = WorldLayout.getBounds(alt)
		local side = if i % 2 == 1 then -1 else 1
		local x = side * (b.flankClearX + 36 + WorldLayout.hashRange(i, 10, 0, 26))
		local z = b.kiteZ - WorldLayout.hashRange(i, 11, 24, 68)
		local colors = balloonPairs[i]
		buildHotAirBalloon(s1, i, Vector3.new(x, alt, z), colors[1], colors[2])
	end

	local buoyAlts = { 175, 295, 415 }
	for i, alt in buoyAlts do
		local b = WorldLayout.getBounds(alt)
		local side = if i % 2 == 0 then -1 else 1
		local x = side * (b.flankClearX + 28)
		local z = b.kiteZ - 42
		buildKiteBuoyTower(s1, i, Vector3.new(x, alt, z), side)
	end

	buildLanternGarland(s1, 1, 240)
	buildLanternGarland(s1, 2, 375)

	local vineAlts = { 160, 225, 285, 345, 392, 432 }
	for i, alt in vineAlts do
		local b = WorldLayout.getBounds(alt)
		local side = if i % 2 == 1 then 1 else -1
		local x = side * (b.flankClearX + 32 + WorldLayout.hashRange(i, 14, 0, 24))
		local z = b.kiteZ - WorldLayout.hashRange(i, 15, 30, 74)
		buildMossyVineRock(s1, i, Vector3.new(x, alt, z), palHarbor)
	end

	-- ---- STRETCH 2: Breeze -> Cloud Sanctuary (460m - 1,340m) ----
	local s2 = Instance.new("Folder")
	s2.Name = "Stretch2_BreezeToCloud"
	s2.Parent = fillerRoot
	local palBreeze = PALETTES.Breeze

	local airshipAlts = { 540, 765, 1020, 1265 }
	for i, alt in airshipAlts do
		local b = WorldLayout.getBounds(alt)
		local side = if i % 2 == 1 then -1 else 1
		local x = side * (b.flankClearX + 52 + WorldLayout.hashRange(i, 21, 0, 22))
		local z = b.kiteZ - WorldLayout.hashRange(i, 22, 44, 88)
		buildSkyDirigible(s2, i, Vector3.new(x, alt, z), side)
	end

	local aqueductAlts = { 635, 885, 1145, 1315 }
	for i, alt in aqueductAlts do
		local b = WorldLayout.getBounds(alt)
		local side = if i % 2 == 0 then -1 else 1
		local x = side * WorldLayout.hashRange(i, 23, 28, 62)
		local z = b.backdropZ - 24
		buildStoneAqueduct(s2, i, Vector3.new(x, alt, z), math.rad(side * -14), palBreeze)
	end

	local windmillAlts = { 500, 960 }
	for i, alt in windmillAlts do
		local b = WorldLayout.getBounds(alt)
		local side = if i == 1 then 1 else -1
		local pos = Vector3.new(side * (b.flankClearX + 40), alt, b.kiteZ - 48)
		buildTaperedCliff(
			s2,
			`WindmillCrag_{i}`,
			pos,
			30,
			28,
			42,
			palBreeze,
			math.rad(side * 16),
			false
		)
		buildWindmill(s2, pos + Vector3.new(0, 3.8, 0), math.rad(side * -28), 200 + i)
	end

	local turbineAlts = { 705, 1205 }
	for i, alt in turbineAlts do
		local b = WorldLayout.getBounds(alt)
		local side = if i == 1 then -1 else 1
		local pos = Vector3.new(side * (b.flankClearX + 42), alt, b.kiteZ - 52)
		buildWindTurbineRing(s2, i, pos, math.rad(side * -24))
	end

	-- ---- STRETCH 3: Cloud Sanctuary -> Storm Citadel (1,360m - 2,840m) ----
	local s3 = Instance.new("Folder")
	s3.Name = "Stretch3_CloudToStorm"
	s3.Parent = fillerRoot
	local palCloud = PALETTES.CloudSea

	for i, alt in { 1560, 2040, 2520 } do
		buildSkyToriiGate(s3, i, alt, palCloud)
	end

	for i, alt in { 1445, 1825, 2225, 2645 } do
		local b = WorldLayout.getBounds(alt)
		local side = if i % 2 == 1 then -1 else 1
		local pos = Vector3.new(side * (b.flankClearX + 42), alt, b.kiteZ - 52)
		buildGoldenBellShrine(s3, i, pos, palCloud)
	end

	for i, alt in { 1685, 2125, 2445, 2745 } do
		local b = WorldLayout.getBounds(alt)
		local side = if i % 2 == 0 then -1 else 1
		local pos = Vector3.new(side * 34, alt, b.backdropZ - 26)
		buildMarbleColonnade(s3, i, pos, palCloud)
	end

	for i, alt in { 1925, 2345, 2705 } do
		local b = WorldLayout.getBounds(alt)
		local side = if i % 2 == 1 then 1 else -1
		local pos = Vector3.new(side * (b.flankClearX + 44), alt, b.kiteZ - 54)
		buildBrassObservatory(s3, i, pos, palCloud)
	end

	-- Dark thunderhead anvil rocks foreshadowing Storm Citadel!
	for i, alt in { 2385, 2565, 2690, 2810 } do
		local b = WorldLayout.getBounds(alt)
		local side = if i % 2 == 1 then -1 else 1
		local pos = Vector3.new(side * (b.flankClearX + 48), alt, b.kiteZ - 64)
		buildThunderheadAnvilRock(s3, i, pos, side)
	end

	-- ---- STRETCH 4: Storm Citadel -> Aurora Crown (2,860m - 4,990m) ----
	local s4 = Instance.new("Folder")
	s4.Name = "Stretch4_StormToAurora"
	s4.Parent = fillerRoot
	local palStorm = PALETTES.StormFront

	for i, alt in { 2985, 3345, 3725, 4125, 4505, 4845 } do
		local b = WorldLayout.getBounds(alt)
		local side = if i % 2 == 1 then -1 else 1
		local pos = Vector3.new(side * (b.flankClearX + 46), alt, b.kiteZ - 56)
		buildObsidianMeteorCluster(s4, i, pos)
	end

	for i, alt in { 3125, 3545, 3965, 4365, 4745 } do
		buildTeslaRelayGate(s4, i, alt, palStorm)
	end

	for i, alt in { 3245, 3665, 4245, 4665 } do
		local b = WorldLayout.getBounds(alt)
		local side = if i % 2 == 0 then -1 else 1
		local pos = Vector3.new(side * (b.flankClearX + 52), alt, b.kiteZ - 58)
		buildWreckedSkySkiff(s4, i, pos, side)
	end

	for i, alt in { 3425, 3865, 4445, 4915 } do
		local b = WorldLayout.getBounds(alt)
		local side = if i % 2 == 1 then 1 else -1
		local pos = Vector3.new(side * (b.flankClearX + 44), alt, b.kiteZ - 54)
		buildCelestialAstrolabe(s4, i, pos)
	end

	-- ---- STRETCH 5: Aurora Crown & Beyond (5,000m - 8,200m) ----
	local s5 = Instance.new("Folder")
	s5.Name = "Stretch5_AuroraAndBeyond"
	s5.Parent = fillerRoot
	local palAurora = PALETTES.Aurora

	for i, alt in { 5250, 5900, 6550, 7200, 7900 } do
		buildRotatingStarGate(s5, i, alt, palAurora)
	end

	for i, alt in { 5520, 6180, 6840, 7480, 8120 } do
		buildPrismCrystalArch(s5, i, alt, palAurora)
	end

	for i, alt in { 5120, 5680, 6320, 6980, 7620, 8060 } do
		buildAuroraCurtain(s5, i, alt)
	end

	for i, alt in { 5400, 6020, 6680, 7320, 7760, 8180 } do
		local b = WorldLayout.getBounds(alt)
		local side = if i % 2 == 1 then -1 else 1
		local pos = Vector3.new(side * (b.flankClearX + 44), alt, b.kiteZ - 54)
		buildCrownMonolith(s5, i, pos, palAurora)
	end
end

-- ============================================================================
-- 3. 36 SCENIC VERTICAL BIOME TIERS (130m -> 8,005m, every 225m)
-- ============================================================================
local function buildScenicTier(root: Instance, tierIndex: number)
	local altitude = TIER_START_ALT + tierIndex * TIER_STEP_ALT
	local biome = WorldLayout.getBiomeAtAltitude(altitude)
	local pal = PALETTES[biome]
	local b = WorldLayout.getBounds(altitude)

	local tierFolder = Instance.new("Folder")
	tierFolder.Name = `Tier_{tierIndex}_{biome}`
	tierFolder.Parent = root

	-- 1. Tapered Scenic Sky Bastion directly ahead in the backdrop
	local centerSide = if tierIndex % 2 == 0 then -1 else 1
	local backX = centerSide * WorldLayout.hashRange(tierIndex, 1, 24, 62)
	local backZ = b.backdropZ - WorldLayout.hashRange(tierIndex, 2, 12, 46)
	local backW = WorldLayout.hashRange(tierIndex, 3, 56, 84)
	local backD = WorldLayout.hashRange(tierIndex, 4, 44, 62)
	local backSpire = WorldLayout.hashRange(tierIndex, 5, 52, 80)
	local backPos = Vector3.new(backX, altitude + 16, backZ)

	buildTaperedCliff(
		tierFolder,
		`CenterBastion_{tierIndex}`,
		backPos,
		backW,
		backD,
		backSpire,
		pal,
		math.rad(WorldLayout.hashRange(tierIndex, 6, -20, 20)),
		biome == "CloudSea"
	)

	-- Biome hero landmark perched atop the center-back bastion
	if biome == "Rooftops" then
		addPart(
			tierFolder,
			`PavilionBody_{tierIndex}`,
			Vector3.new(26, 18, 22),
			CFrame.new(backPos + Vector3.new(0, 13, 0)),
			Color3.fromRGB(236, 128, 96),
			Enum.Material.SmoothPlastic
		)
		addPart(
			tierFolder,
			`PavilionRoof_{tierIndex}`,
			Vector3.new(34, 4.5, 28),
			CFrame.new(backPos + Vector3.new(0, 24, 0)),
			Color3.fromRGB(192, 62, 54),
			Enum.Material.SmoothPlastic
		)
		addPart(
			tierFolder,
			`PavilionGlow_{tierIndex}`,
			Vector3.new(18, 5, 1.2),
			CFrame.new(backPos + Vector3.new(0, 13, 11.4)),
			pal.accentGlow,
			Enum.Material.Neon
		)
	elseif biome == "Breeze" then
		buildWaterfall(
			tierFolder,
			backPos + Vector3.new(0, 2, backD * 0.52),
			14,
			108,
			pal.waterColor,
			tierIndex
		)
		buildTree(tierFolder, backPos + Vector3.new(-18, 4, 4), 1.8, Color3.fromRGB(82, 198, 92))
		buildTree(tierFolder, backPos + Vector3.new(18, 4, 2), 1.6, Color3.fromRGB(246, 182, 68))
	elseif biome == "CloudSea" then
		addPart(
			tierFolder,
			`CloudTempleRoof_{tierIndex}`,
			Vector3.new(44, 5, 24),
			CFrame.new(backPos + Vector3.new(0, 25, 0)),
			pal.trimColor,
			Enum.Material.SmoothPlastic
		)
		for _, pSide in { -1, 1 } do
			addPart(
				tierFolder,
				`CloudTempleCol_{tierIndex}_{pSide}`,
				Vector3.new(4.4, 22, 4.4),
				CFrame.new(backPos + Vector3.new(pSide * 16, 14, 8)),
				Color3.fromRGB(254, 250, 244),
				Enum.Material.SmoothPlastic
			)
		end
		buildWaterfall(
			tierFolder,
			backPos + Vector3.new(0, 2, backD * 0.52),
			12,
			118,
			pal.waterColor,
			tierIndex
		)
	elseif biome == "StormFront" then
		for c = -1, 1 do
			local cCol = if c == 0 then pal.accentGlow else pal.trimColor
			addPart(
				tierFolder,
				`StormCrystal_{tierIndex}_{c}`,
				Vector3.new(7.5, 40 - math.abs(c) * 10, 7.5),
				CFrame.new(backPos + Vector3.new(c * 16, 18, 6))
					* CFrame.Angles(math.rad(14), math.rad(35), math.rad(c * 20)),
				cCol,
				Enum.Material.Neon,
				0.08
			)
		end
	else
		local aCols = {
			Color3.fromRGB(122, 248, 255),
			Color3.fromRGB(255, 224, 112),
			Color3.fromRGB(255, 134, 232),
		}
		for c = -1, 1 do
			addPart(
				tierFolder,
				`AuroraSpireBack_{tierIndex}_{c}`,
				Vector3.new(10, 58 - math.abs(c) * 14, 10),
				CFrame.new(backPos + Vector3.new(c * 20, 24, 4)) * CFrame.Angles(0, math.rad(45), 0),
				aCols[c + 2],
				Enum.Material.Neon,
				0.18
			)
		end
	end

	-- 2. Left & Right Flanking Tapered Outcrops cleanly outside b.flankClearX!
	for _, side in { -1, 1 } do
		local fw = WorldLayout.hashRange(tierIndex * 3 + side, 33, 28, 44)
		local fd = WorldLayout.hashRange(tierIndex * 3 + side, 34, 24, 38)
		local fh = WorldLayout.hashRange(tierIndex * 3 + side, 35, 38, 58)
		local fx = side
			* (b.flankClearX + fw * 0.55 + WorldLayout.hashRange(tierIndex * 3 + side, 31, 18, 42))
		local fz = b.kiteZ - WorldLayout.hashRange(tierIndex * 3 + side, 32, 36, 78)
		local flankPos = Vector3.new(fx, altitude + side * 14, fz)

		buildTaperedCliff(
			tierFolder,
			`FlankOutcrop_{tierIndex}_{side}`,
			flankPos,
			fw,
			fd,
			fh,
			pal,
			math.rad(side * WorldLayout.hashRange(tierIndex * 3 + side, 36, 12, 32)),
			biome == "CloudSea"
		)

		if biome == "Breeze" or biome == "Rooftops" then
			buildTree(
				tierFolder,
				flankPos + Vector3.new(0, 3.8, 0),
				1.6,
				if biome == "Rooftops"
					then Color3.fromRGB(246, 180, 68)
					else Color3.fromRGB(92, 206, 98)
			)
		elseif biome == "CloudSea" then
			buildTree(
				tierFolder,
				flankPos + Vector3.new(0, 3.8, 0),
				1.5,
				Color3.fromRGB(255, 168, 204)
			)
		elseif biome == "StormFront" then
			addPart(
				tierFolder,
				`FlankShard_{tierIndex}_{side}`,
				Vector3.new(5.8, 26, 5.8),
				CFrame.new(flankPos + Vector3.new(0, 12, 0))
					* CFrame.Angles(math.rad(12), math.rad(25), math.rad(-side * 22)),
				pal.accentGlow,
				Enum.Material.Neon,
				0.08
			)
		else
			addPart(
				tierFolder,
				`AuroraFlankPrism_{tierIndex}_{side}`,
				Vector3.new(6.2, 32, 6.2),
				CFrame.new(flankPos + Vector3.new(0, 16, 0))
					* CFrame.Angles(math.rad(8), math.rad(45), math.rad(-side * 14)),
				if side == -1 then Color3.fromRGB(122, 248, 255) else Color3.fromRGB(255, 134, 232),
				Enum.Material.Neon,
				0.16
			)
		end
	end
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
	built = true

	local skyRoot = workspace:FindFirstChild("ClientSkyEntities")
	if not skyRoot then
		local f = Instance.new("Folder")
		f.Name = "ClientSkyEntities"
		f.Parent = workspace
		skyRoot = f
	end

	local existing = (skyRoot :: Instance):FindFirstChild("VerticalWorld")
	if existing then
		existing:Destroy()
	end

	-- Build the entire sky world + 360° mountain ring completely off-tree (Parent = nil)
	-- so zero parts ever spawn at (0,0,0) and the full world appears atomically on Frame 0!
	local root = Instance.new("Folder")
	root.Name = "VerticalWorld"

	buildDistantSkylineMountains(root)

	-- 36 continuous scenic biome tiers spanning 130m -> 8,005m
	for tierIndex = 0, TIER_COUNT - 1 do
		buildScenicTier(root, tierIndex)
	end

	-- Dedicated Inter-World Filler Landmarks across all 5 vertical stretches (120m -> 8,200m)
	buildInterWorldFillers(root)

	-- Pre-position all animated spinner & bobber parts at DEFAULT_ANCHOR before parenting!
	for _, sp in spinners do
		local hubWorldCf = computeSpinnerHubCf(DEFAULT_ANCHOR_CF, sp, 0)
		for _, bp in sp.parts do
			bp.part.CFrame = hubWorldCf * bp.localCf
		end
	end
	for _, bob in bobbers do
		local baseWorldCf = computeBobberBaseCf(DEFAULT_ANCHOR_CF, bob, 0)
		for _, bp in bob.parts do
			bp.part.CFrame = baseWorldCf * bp.localCf
		end
	end

	placedAnchor = DEFAULT_ANCHOR
	worldFolder = root
	root.Parent = skyRoot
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

	local forceAllAnim = false
	if placedAnchor == nil or (anchorPos - placedAnchor).Magnitude > 0.05 then
		placedAnchor = anchorPos
		placeStaticParts(anchorPos)
		forceAllAnim = true
	end

	local anchorCf = CFrame.new(anchorPos)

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
end

return WorldBackdropController
