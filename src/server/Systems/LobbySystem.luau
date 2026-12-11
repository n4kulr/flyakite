--!strict
-- Builds the playable Sky Harbor Lobby (workspace.LobbyWorld): a circular terraced coastal island
-- (reef shelf, foam, beach, stone cliff rim, emerald lawn), the Ring Boardwalk + 4 radial avenues,
-- the Central Wind-Compass Launch Plaza, Spawn Plaza + leaderboards, 8 free-roam Pet Yards, the
-- North Portal Pier, the South Wind Training Deck (4 treadmills), the SE Sky Lighthouse, the SW
-- harbor cove (gazebo, fishing pier, Kite-Skiff), and the 4 floating World Sky Launch Islands.
--
-- Zero pop-in: every part is created off-tree with its final CFrame and the whole LobbyWorld is
-- parented to workspace exactly once at the end of init() (characters are held by the bootstrap).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerStorage = game:GetService("ServerStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local FlightConfig = require(Shared.Config.FlightConfig)
local WorldLayout = require(Shared.WorldLayout)
local NetServer = require(script.Parent.Parent.Generated.NetServer)
local PenSystem = require(script.Parent.PenSystem)
local FlightSystem = require(script.Parent.FlightSystem)

local LobbySystem = {}

-- ---------------------------------------------------------------------------
-- Constants & palette
-- ---------------------------------------------------------------------------

local LEGACY_HALF_EXTENT = 340
local LEGACY_MAX_Y = 180
local PRESERVED_NAMES: { [string]: boolean } = {
	Terrain = true,
	Camera = true,
	SkyIslands = true,
	ClientSkyEntities = true,
	LobbyWorld = true,
}

-- Island terraces (top-surface heights; radii in studs from the Compass Plaza at 0,0,0)
local REEF_R = 132
local FOAM_R = 122
local BEACH_R = WorldLayout.LOBBY_ISLAND_RADIUS -- 118
local CLIFF_R = 110
local GRASS_R = 104
local BEACH_TOP = -1.2
local CLIFF_TOP = 0
local GRASS_TOP = 0.8
local INNER_LAWN_R = 50
local INNER_TOP = 1.2
local RING_R = 54
local RING_TOP = 1.1
local PATH_TOP = 1.3
local PLAZA_TOP = 1.5

-- North Portal Pier (over the bay, clear of the kite corridor and the north Pet Yards)
local PIER_TOP = 1.5
local PORTAL_DECK_CENTER = Vector3.new(0, PIER_TOP, -146)
local PORTAL_DECK_R = 27
local PORTAL_RING_R = 21
local PORTAL_ANGLES = { -72, -36, 0, 36, 72 }

-- South Wind Training Deck
local TRAIN_DECK_TOP = 1.5
local TREADMILL_XS = { -21, -7, 7, 21 }
local TREADMILL_Z = 74
local BELT_TOP = 2.54
local BELT_LENGTH = 10.6
local STAND_Z = TREADMILL_Z + 1.4
local TRAIN_TICK = 0.65
local TRAIN_MAX_DRIFT = 3.5
local TRAIN_JUMP_EXIT = 1.6
local TRAIN_SNAP_GRACE = 0.5 -- ignore drift while the server snap replicates to the client

-- Coastal landmarks (polar degrees: 0 = +X east, 90 = +Z south, 270 = -Z north)
local LIGHTHOUSE_ANGLE = 33
local LIGHTHOUSE_R = 126
local COVE_ANGLE = 147

local TELEPORT_COOLDOWN = 1.0
local COLLECT_TOUCH_DEBOUNCE = 0.8
local FALL_CHECK_INTERVAL = 0.5
local LEADERBOARD_INTERVAL = 4
local LEADERBOARD_ROWS = 8

local FONT = Enum.Font.Cartoon
local FONT_SMALL = Enum.Font.BuilderSansBold

local function rgb(r: number, g: number, b: number): Color3
	return Color3.fromRGB(r, g, b)
end

local function rgbArr(c: { number }): Color3
	return Color3.fromRGB(c[1] or 255, c[2] or 255, c[3] or 255)
end

local C = {
	grass = rgb(98, 196, 84),
	lawn = rgb(112, 210, 92),
	yard = rgb(126, 220, 102),
	stone = rgb(206, 172, 128),
	stoneDark = rgb(166, 134, 100),
	stoneLight = rgb(234, 224, 204),
	cobble = rgb(214, 186, 150),
	sand = rgb(246, 226, 170),
	wood = rgb(186, 130, 82),
	woodDark = rgb(120, 80, 50),
	woodLight = rgb(216, 170, 114),
	gold = rgb(255, 204, 84),
	brass = rgb(214, 164, 72),
	lantern = rgb(255, 202, 116),
	rope = rgb(90, 66, 44),
	water = rgb(52, 206, 214),
	waterDeep = rgb(20, 92, 128),
	reef = rgb(96, 232, 220),
	foam = rgb(250, 252, 255),
	white = rgb(250, 250, 246),
	red = rgb(222, 58, 58),
	ink = rgb(44, 30, 22),
	emerald = rgb(54, 224, 124),
	cyan = rgb(96, 226, 255),
	cream = rgb(255, 246, 222),
	belt = rgb(44, 46, 54),
	leaf1 = rgb(76, 176, 88),
	leaf2 = rgb(102, 200, 98),
	leafWarm = rgb(168, 220, 96),
	trunk = rgb(132, 92, 60),
}

local PEN_PASTELS: { Color3 } = {
	rgb(255, 184, 196),
	rgb(176, 218, 255),
	rgb(255, 236, 160),
	rgb(192, 240, 190),
	rgb(222, 192, 255),
	rgb(255, 212, 172),
	rgb(172, 240, 230),
	rgb(255, 202, 232),
}

local PENNANT_COLORS: { Color3 } = {
	rgb(255, 92, 92),
	rgb(255, 196, 64),
	rgb(92, 214, 120),
	rgb(84, 176, 255),
	rgb(196, 120, 255),
	rgb(255, 128, 200),
}

local BLOSSOM_COLORS: { Color3 } = {
	rgb(255, 128, 110), -- coral
	rgb(255, 220, 84), -- yellow
	rgb(196, 156, 255), -- lavender
}

type WorldTheme = {
	pillar: Color3,
	pillarMat: Enum.Material,
	top: Color3,
	topMat: Enum.Material,
	rock: Color3,
	rockMat: Enum.Material,
	trim: Color3,
	trimMat: Enum.Material,
}

local THEMES: { WorldTheme } = {
	{
		pillar = rgb(186, 130, 82),
		pillarMat = Enum.Material.WoodPlanks,
		top = C.grass,
		topMat = Enum.Material.Grass,
		rock = C.stone,
		rockMat = Enum.Material.Slate,
		trim = C.woodLight,
		trimMat = Enum.Material.Wood,
	},
	{
		pillar = rgb(176, 156, 124),
		pillarMat = Enum.Material.Slate,
		top = rgb(122, 216, 104),
		topMat = Enum.Material.Grass,
		rock = rgb(158, 128, 98),
		rockMat = Enum.Material.Slate,
		trim = rgb(255, 238, 176),
		trimMat = Enum.Material.Wood,
	},
	{
		pillar = rgb(244, 246, 252),
		pillarMat = Enum.Material.Marble,
		top = rgb(242, 244, 252),
		topMat = Enum.Material.Marble,
		rock = rgb(198, 208, 228),
		rockMat = Enum.Material.Limestone,
		trim = rgb(255, 208, 92),
		trimMat = Enum.Material.Metal,
	},
	{
		pillar = rgb(44, 40, 58),
		pillarMat = Enum.Material.Basalt,
		top = rgb(40, 38, 54),
		topMat = Enum.Material.Basalt,
		rock = rgb(62, 58, 84),
		rockMat = Enum.Material.Slate,
		trim = rgb(84, 246, 255),
		trimMat = Enum.Material.Neon,
	},
	{
		pillar = rgb(150, 104, 224),
		pillarMat = Enum.Material.Glass,
		top = rgb(158, 112, 232),
		topMat = Enum.Material.Marble,
		rock = rgb(92, 62, 150),
		rockMat = Enum.Material.Rock,
		trim = rgb(255, 188, 244),
		trimMat = Enum.Material.Neon,
	},
}

type PenRefs = {
	model: Model,
	floor: BasePart,
	titleLabels: { TextLabel },
	collectorLabels: { TextLabel },
}

type BoardRefs = {
	rows: { TextLabel },
}

type Treadmill = {
	index: number,
	model: Model,
	standPos: Vector3, -- belt-top point the trainee stands on, facing the fan (north)
	trainee: Player?,
}

type TrainingSession = {
	treadmill: Treadmill,
	character: Model,
	humanoid: Humanoid,
	root: BasePart,
	standRoot: Vector3,
	graceUntil: number,
	accum: number,
	prevWalkSpeed: number,
	prevAutoRotate: boolean,
	instances: { Instance },
	conns: { RBXScriptConnection },
}

local penRefs: { [number]: PenRefs } = {}
local cashBoard: BoardRefs? = nil
local altBoard: BoardRefs? = nil
local lastTeleport: { [Player]: number } = {}
local lastCollectTouch: { [Player]: number } = {}
local recovering: { [Player]: boolean } = {}
local treadmills: { Treadmill } = {}
local training: { [Player]: TrainingSession } = {}
local lobbyRoot: Folder? = nil

-- ---------------------------------------------------------------------------
-- Builder helpers
-- ---------------------------------------------------------------------------

type PartOpts = {
	shape: Enum.PartType?,
	transparency: number?,
	canCollide: boolean?,
	castShadow: boolean?,
	reflectance: number?,
}

local function newPart(
	parent: Instance,
	name: string,
	size: Vector3,
	cf: CFrame,
	color: Color3,
	material: Enum.Material?,
	opts: PartOpts?
): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	if opts and opts.shape then
		p.Shape = opts.shape
	end
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = material or Enum.Material.SmoothPlastic
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	if opts then
		if opts.transparency then
			p.Transparency = opts.transparency
		end
		if opts.canCollide ~= nil then
			p.CanCollide = opts.canCollide
			if not opts.canCollide then
				p.CanTouch = false
			end
		end
		if opts.castShadow ~= nil then
			p.CastShadow = opts.castShadow
		end
		if opts.reflectance then
			p.Reflectance = opts.reflectance
		end
	end
	p.Parent = parent
	return p
end

-- Upright cylinder/disc (Roblox cylinders run along local X, so roll 90 degrees).
local function cylinder(
	parent: Instance,
	name: string,
	height: number,
	diameter: number,
	center: CFrame,
	color: Color3,
	material: Enum.Material?,
	opts: PartOpts?
): Part
	local o: PartOpts = if opts then table.clone(opts) else {}
	o.shape = Enum.PartType.Cylinder
	return newPart(
		parent,
		name,
		Vector3.new(height, diameter, diameter),
		center * CFrame.Angles(0, 0, math.pi / 2),
		color,
		material,
		o
	)
end

-- Flat island disc whose top surface sits exactly at `topY`.
local function disc(
	parent: Instance,
	name: string,
	radius: number,
	topY: number,
	thickness: number,
	color: Color3,
	material: Enum.Material,
	opts: PartOpts?
): Part
	return cylinder(
		parent,
		name,
		thickness,
		radius * 2,
		CFrame.new(0, topY - thickness / 2, 0),
		color,
		material,
		opts
	)
end

local function ball(
	parent: Instance,
	name: string,
	diameter: number,
	pos: Vector3,
	color: Color3,
	material: Enum.Material?,
	opts: PartOpts?
): Part
	local o: PartOpts = if opts then table.clone(opts) else {}
	o.shape = Enum.PartType.Ball
	return newPart(
		parent,
		name,
		Vector3.new(diameter, diameter, diameter),
		CFrame.new(pos),
		color,
		material,
		o
	)
end

local function wedge(
	parent: Instance,
	name: string,
	size: Vector3,
	cf: CFrame,
	color: Color3,
	material: Enum.Material?
): WedgePart
	local w = Instance.new("WedgePart")
	w.Name = name
	w.Anchored = true
	w.Size = size
	w.CFrame = cf
	w.Color = color
	w.Material = material or Enum.Material.SmoothPlastic
	w.TopSurface = Enum.SurfaceType.Smooth
	w.BottomSurface = Enum.SurfaceType.Smooth
	w.Parent = parent
	return w
end

local function folder(parent: Instance, name: string): Folder
	local f = Instance.new("Folder")
	f.Name = name
	f.Parent = parent
	return f
end

local function model(parent: Instance?, name: string): Model
	local m = Instance.new("Model")
	m.Name = name
	if parent then
		m.Parent = parent
	end
	return m
end

-- Polar helper: angle in degrees (0 = +X, 90 = +Z/south, 270 = -Z/north).
local function polar(angleDeg: number, radius: number, y: number): Vector3
	local a = math.rad(angleDeg)
	return Vector3.new(math.cos(a) * radius, y, math.sin(a) * radius)
end

local function addLight(p: BasePart, color: Color3, range: number, brightness: number)
	local light = Instance.new("PointLight")
	light.Color = color
	light.Range = range
	light.Brightness = brightness
	light.Shadows = false
	light.Parent = p
end

local function surfaceGui(p: BasePart, face: Enum.NormalId, pixelsPerStud: number?): SurfaceGui
	local g = Instance.new("SurfaceGui")
	g.Face = face
	g.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	g.PixelsPerStud = pixelsPerStud or 50
	g.LightInfluence = 0
	g.ClipsDescendants = true
	g.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	g.Parent = p
	return g
end

local function textLabel(
	parent: Instance,
	name: string,
	text: string,
	pos: UDim2,
	size: UDim2,
	color: Color3,
	font: Enum.Font?
): TextLabel
	local l = Instance.new("TextLabel")
	l.Name = name
	l.BackgroundTransparency = 1
	l.Position = pos
	l.Size = size
	l.Font = font or FONT
	l.Text = text
	l.TextColor3 = color
	l.TextScaled = true
	l.TextWrapped = true
	local stroke = Instance.new("UIStroke")
	stroke.Color = C.ink
	stroke.Thickness = 2
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual
	stroke.Parent = l
	l.Parent = parent
	return l
end

-- Two-line plaque (Cartoon title + readable BuilderSans line) on one face.
local function plaqueText(
	board: BasePart,
	face: Enum.NormalId,
	title: string,
	line: string,
	titleColor: Color3,
	lineColor: Color3?
): (TextLabel, TextLabel)
	local gui = surfaceGui(board, face, 40)
	local t = textLabel(
		gui,
		"Title",
		title,
		UDim2.fromScale(0.04, 0.04),
		UDim2.fromScale(0.92, 0.56),
		titleColor
	)
	local l = textLabel(
		gui,
		"Line",
		line,
		UDim2.fromScale(0.08, 0.62),
		UDim2.fromScale(0.84, 0.34),
		lineColor or C.cream,
		FONT_SMALL
	)
	return t, l
end

local function stringBeam(
	parent: Instance,
	a: BasePart,
	b: BasePart,
	sag: number,
	color: Color3,
	width: number,
	glow: boolean
)
	-- Attachment X axes point down (a0) / up (a1) so positive CurveSize droops the line.
	local a0 = Instance.new("Attachment")
	a0.Name = "BeamDown"
	a0.CFrame = CFrame.Angles(0, 0, -math.pi / 2)
	a0.Parent = a
	local a1 = Instance.new("Attachment")
	a1.Name = "BeamUp"
	a1.CFrame = CFrame.Angles(0, 0, math.pi / 2)
	a1.Parent = b
	local beam = Instance.new("Beam")
	beam.Attachment0 = a0
	beam.Attachment1 = a1
	beam.CurveSize0 = sag
	beam.CurveSize1 = sag
	beam.Width0 = width
	beam.Width1 = width
	beam.FaceCamera = true
	beam.Segments = 14
	beam.Color = ColorSequence.new(color)
	beam.LightEmission = if glow then 1 else 0
	beam.LightInfluence = if glow then 0 else 1
	beam.Parent = parent
end

local function notify(
	player: Player,
	kind: number,
	title: string,
	subtitle: string,
	color: { number }
)
	NetServer.WorldNotification.fire(player, {
		kind = kind,
		title = string.sub(title, 1, 80),
		subtitle = string.sub(subtitle, 1, 120),
		accentR = math.clamp(math.floor(color[1] or 255), 0, 255),
		accentG = math.clamp(math.floor(color[2] or 255), 0, 255),
		accentB = math.clamp(math.floor(color[3] or 255), 0, 255),
	})
end

local function addPrompt(
	parent: Instance,
	actionText: string,
	objectText: string,
	maxDistance: number,
	onTriggered: (player: Player) -> ()
): ProximityPrompt
	local pp = Instance.new("ProximityPrompt")
	pp.ActionText = actionText
	pp.ObjectText = objectText
	pp.KeyboardKeyCode = Enum.KeyCode.E
	pp.HoldDuration = 0
	pp.MaxActivationDistance = maxDistance
	pp.RequiresLineOfSight = false
	pp.Parent = parent
	pp.Triggered:Connect(function(player: Player)
		local ok, err = pcall(function()
			onTriggered(player)
		end)
		if not ok then
			warn(`[LobbySystem] prompt '{actionText}' failed: {err}`)
		end
	end)
	return pp
end

-- Sculta auto-swap: if ReplicatedStorage.Assets.Props.<name> was imported into Studio, clone it
-- (anchored, pivoted to `targetCf`) into `parent` and return it; otherwise return nil so the caller
-- builds the procedural fallback. Props are authored with their pivot at the base center, facing -Z.
local function tryCloneScultaProp(name: string, targetCf: CFrame, parent: Instance): PVInstance?
	local assets = ReplicatedStorage:FindFirstChild("Assets")
	local props = if assets then assets:FindFirstChild("Props") else nil
	local template = if props then props:FindFirstChild(name) else nil
	if not template or not template:IsA("PVInstance") then
		return nil
	end
	local clone = template:Clone() :: PVInstance
	if clone:IsA("BasePart") then
		clone.Anchored = true
	end
	for _, desc in clone:GetDescendants() do
		if desc:IsA("BasePart") then
			desc.Anchored = true
		end
	end
	clone:PivotTo(targetCf)
	clone.Parent = parent
	return clone
end

local function lanternPost(
	parent: Instance,
	name: string,
	base: Vector3,
	height: number,
	withLight: boolean
): Part
	newPart(
		parent,
		name .. "Post",
		Vector3.new(0.8, height, 0.8),
		CFrame.new(base + Vector3.new(0, height / 2, 0)),
		C.woodDark,
		Enum.Material.Wood
	)
	newPart(
		parent,
		name .. "Cap",
		Vector3.new(1.6, 0.3, 1.6),
		CFrame.new(base + Vector3.new(0, height + 1.55, 0)),
		C.woodDark,
		Enum.Material.Wood
	)
	local lamp = newPart(
		parent,
		name .. "Lantern",
		Vector3.new(1.1, 1.4, 1.1),
		CFrame.new(base + Vector3.new(0, height + 0.7, 0)),
		C.lantern,
		Enum.Material.Neon,
		{ castShadow = false }
	)
	if withLight then
		addLight(lamp, C.lantern, 16, 1.4)
	end
	return lamp
end

-- Multi-tier stylized coastal tree: trunk + two leaf tiers + a warm sunlit highlight crown.
local function coastalTree(parent: Instance, pos: Vector3, scale: number)
	local m = model(nil, "CoastalTree")
	local trunkH = 8 * scale
	cylinder(
		m,
		"Trunk",
		trunkH,
		1.6 * scale,
		CFrame.new(pos + Vector3.new(0, trunkH / 2, 0)),
		C.trunk,
		Enum.Material.Wood
	)
	local top = pos.Y + trunkH
	ball(
		m,
		"LeavesLow",
		8.4 * scale,
		Vector3.new(pos.X, top + 1.2 * scale, pos.Z),
		C.leaf1,
		Enum.Material.Grass,
		{ canCollide = false }
	)
	ball(
		m,
		"LeavesMid",
		6.4 * scale,
		Vector3.new(pos.X + 1.4 * scale, top + 4.0 * scale, pos.Z - 0.8 * scale),
		C.leaf2,
		Enum.Material.Grass,
		{ canCollide = false }
	)
	ball(
		m,
		"LeavesHighlight",
		4.2 * scale,
		Vector3.new(pos.X + 0.4 * scale, top + 6.4 * scale, pos.Z + 0.6 * scale),
		C.leafWarm,
		Enum.Material.Grass,
		{ canCollide = false, castShadow = false }
	)
	m.Parent = parent
end

local function flowerPatch(parent: Instance, center: Vector3, seed: number)
	for k = 1, 3 do
		local a = seed * 1.7 + k * 2.1
		local r = 0.9 + WorldLayout.hash01(seed * 7 + k, 13) * 0.9
		ball(
			parent,
			"Blossom",
			1.1 + WorldLayout.hash01(seed * 11 + k, 29) * 0.5,
			center + Vector3.new(math.cos(a) * r, 0.35, math.sin(a) * r),
			BLOSSOM_COLORS[((seed + k) % #BLOSSOM_COLORS) + 1],
			Enum.Material.SmoothPlastic,
			{ canCollide = false, castShadow = false }
		)
	end
end

local function boulder(parent: Instance, pos: Vector3, size: Vector3, seed: number, color: Color3)
	newPart(
		parent,
		"Boulder",
		size,
		CFrame.new(pos)
			* CFrame.Angles(
				WorldLayout.hashRange(seed, 3, -0.35, 0.35),
				WorldLayout.hashRange(seed, 5, 0, math.pi * 2),
				WorldLayout.hashRange(seed, 7, -0.35, 0.35)
			),
		color,
		Enum.Material.Rock
	)
end

local function bench(parent: Instance, cf: CFrame)
	local m = model(nil, "Bench")
	newPart(
		m,
		"Seat",
		Vector3.new(5, 0.4, 1.6),
		cf * CFrame.new(0, 1.4, 0),
		C.woodLight,
		Enum.Material.WoodPlanks
	)
	newPart(
		m,
		"Back",
		Vector3.new(5, 1.6, 0.3),
		cf * CFrame.new(0, 2.5, 0.75),
		C.woodLight,
		Enum.Material.WoodPlanks
	)
	for _, lx in { -2.1, 2.1 } do
		newPart(
			m,
			"Leg",
			Vector3.new(0.4, 1.2, 1.4),
			cf * CFrame.new(lx, 0.6, 0),
			C.woodDark,
			Enum.Material.Wood
		)
	end
	m.Parent = parent
end

local function barrel(parent: Instance, pos: Vector3)
	cylinder(
		parent,
		"Barrel",
		3,
		2.2,
		CFrame.new(pos + Vector3.new(0, 1.5, 0)),
		rgb(150, 98, 58),
		Enum.Material.Wood
	)
	cylinder(
		parent,
		"BarrelHoop",
		0.3,
		2.35,
		CFrame.new(pos + Vector3.new(0, 2.2, 0)),
		rgb(70, 70, 76),
		Enum.Material.Metal
	)
end

local function crate(parent: Instance, pos: Vector3, size: number, yawDeg: number)
	newPart(
		parent,
		"Crate",
		Vector3.new(size, size, size),
		CFrame.new(pos + Vector3.new(0, size / 2, 0)) * CFrame.Angles(0, math.rad(yawDeg), 0),
		rgb(196, 148, 92),
		Enum.Material.WoodPlanks
	)
end

-- Straight plank segment between two points (top surface at the points' Y).
local function plank(
	parent: Instance,
	name: string,
	a: Vector3,
	b: Vector3,
	width: number,
	thickness: number,
	color: Color3,
	material: Enum.Material
): Part
	local len = (b - a).Magnitude
	local mid = (a + b) / 2
	return newPart(
		parent,
		name,
		Vector3.new(width, thickness, len + 0.3),
		CFrame.lookAt(mid, b) * CFrame.new(0, -thickness / 2, 0),
		color,
		material
	)
end

-- ---------------------------------------------------------------------------
-- Character helpers
-- ---------------------------------------------------------------------------

local function lobbySpawnCFrame(): CFrame
	local s = WorldLayout.LOBBY_SPAWN
	local pos = Vector3.new(s.x, s.y, s.z)
	return CFrame.lookAt(pos, pos + Vector3.new(0, 0, -1))
end

local function islandDeckTop(worldIndex: number): number
	return WorldLayout.getWorldIsland(worldIndex).deckY - 2.5
end

local function arrivalCFrame(worldIndex: number): CFrame
	if worldIndex <= 1 then
		return lobbySpawnCFrame()
	end
	local isl = WorldLayout.getWorldIsland(worldIndex)
	local pos = Vector3.new(isl.deckX, islandDeckTop(worldIndex) + 3.2, isl.deckZ + 9)
	return CFrame.lookAt(pos, pos + Vector3.new(0, 0, -1))
end

local function getRootPart(player: Player): BasePart?
	local character = player.Character
	if not character then
		return nil
	end
	local hrp = character:FindFirstChild("HumanoidRootPart")
	if hrp and hrp:IsA("BasePart") then
		return hrp
	end
	return nil
end

-- ---------------------------------------------------------------------------
-- Wind Treadmill training
-- ---------------------------------------------------------------------------

local function stopTraining(player: Player)
	local session = training[player]
	if not session then
		return
	end
	training[player] = nil
	for _, conn in session.conns do
		conn:Disconnect()
	end
	for _, inst in session.instances do
		inst:Destroy()
	end
	local tm = session.treadmill
	if tm.trainee == player then
		tm.trainee = nil
		tm.model:SetAttribute("TraineeUserId", 0)
		tm.model:SetAttribute("Active", false)
	end
	local humanoid = session.humanoid
	if humanoid.Parent and humanoid.Health > 0 and not FlightSystem.isFlying(player) then
		humanoid.WalkSpeed = if session.prevWalkSpeed > 0 then session.prevWalkSpeed else 16
		humanoid.AutoRotate = session.prevAutoRotate
	end
	session.character:SetAttribute("IsTraining", false)
	player:SetAttribute("TrainingTreadmill", 0)
end

local function startTraining(player: Player, tm: Treadmill)
	local current = training[player]
	if current and current.treadmill == tm then
		stopTraining(player)
		notify(
			player,
			6,
			"TRAINING PAUSED",
			"Hop back on any time to keep growing!",
			{ 96, 226, 255 }
		)
		return
	end
	if FlightSystem.isFlying(player) then
		notify(player, 6, "REEL IN FIRST!", "Land your kite before training", { 255, 168, 72 })
		return
	end
	local other = tm.trainee
	if other and other ~= player and training[other] then
		notify(player, 6, "TREADMILL BUSY", "Hop on a free Wind Treadmill!", { 255, 214, 120 })
		return
	end

	stopTraining(player)
	local character = player.Character
	local humanoid = if character then character:FindFirstChildOfClass("Humanoid") else nil
	local root = getRootPart(player)
	if not character or not humanoid or not root or humanoid.Health <= 0 then
		return
	end

	-- Snap onto the belt facing the wind fan (north), then hold gently: horizontal-only
	-- AlignPosition (jumping still works and exits) + AlignOrientation into the wind.
	local standRoot = tm.standPos + Vector3.new(0, humanoid.HipHeight + root.Size.Y / 2, 0)
	local faceCf = CFrame.lookAt(standRoot, standRoot + Vector3.new(0, 0, -1))
	character:PivotTo(faceCf)
	root.AssemblyLinearVelocity = Vector3.zero

	local attachment = Instance.new("Attachment")
	attachment.Name = "TrainingAttachment"
	attachment.Parent = root

	local hold = Instance.new("AlignPosition")
	hold.Name = "TrainingHold"
	hold.Mode = Enum.PositionAlignmentMode.OneAttachment
	hold.Attachment0 = attachment
	hold.Position = standRoot
	hold.ForceLimitMode = Enum.ForceLimitMode.PerAxis
	hold.MaxAxesForce = Vector3.new(12000, 0, 12000)
	hold.Responsiveness = 25
	hold.Parent = root

	local face = Instance.new("AlignOrientation")
	face.Name = "TrainingFace"
	face.Mode = Enum.OrientationAlignmentMode.OneAttachment
	face.Attachment0 = attachment
	face.CFrame = faceCf.Rotation
	face.MaxTorque = 1e6
	face.Responsiveness = 30
	face.Parent = root

	local session: TrainingSession = {
		treadmill = tm,
		character = character,
		humanoid = humanoid,
		root = root,
		standRoot = standRoot,
		graceUntil = os.clock() + TRAIN_SNAP_GRACE,
		accum = 0,
		prevWalkSpeed = humanoid.WalkSpeed,
		prevAutoRotate = humanoid.AutoRotate,
		instances = { attachment, hold, face },
		conns = {},
	}
	humanoid.WalkSpeed = 0
	humanoid.AutoRotate = false

	table.insert(
		session.conns,
		humanoid.Died:Connect(function()
			stopTraining(player)
		end)
	)
	table.insert(
		session.conns,
		humanoid.StateChanged:Connect(function(_old, new)
			if new == Enum.HumanoidStateType.Jumping and os.clock() >= session.graceUntil then
				task.defer(stopTraining, player)
			end
		end)
	)

	training[player] = session
	tm.trainee = player
	tm.model:SetAttribute("TraineeUserId", player.UserId)
	tm.model:SetAttribute("Active", true)
	character:SetAttribute("IsTraining", true)
	player:SetAttribute("TrainingTreadmill", tm.index)
	notify(
		player,
		6,
		"WIND TRAINING!",
		"Run into the wind · jump or press E to stop",
		{ 96, 226, 255 }
	)
end

local function trainingStep(dt: number)
	local toStop: { Player } = {}
	local now = os.clock()
	for player, session in training do
		local root = session.root
		if
			player.Character ~= session.character
			or not root.Parent
			or session.humanoid.Health <= 0
			or FlightSystem.isFlying(player)
		then
			table.insert(toStop, player)
			continue
		end
		if now < session.graceUntil then
			continue
		end
		local p = root.Position
		local drift = Vector3.new(p.X - session.standRoot.X, 0, p.Z - session.standRoot.Z)
		if drift.Magnitude > TRAIN_MAX_DRIFT or p.Y > session.standRoot.Y + TRAIN_JUMP_EXIT then
			table.insert(toStop, player)
			continue
		end
		session.accum += dt
		while session.accum >= TRAIN_TICK do
			session.accum -= TRAIN_TICK
			PenSystem.grantWindTraining(player, 1)
		end
	end
	for _, player in toStop do
		stopTraining(player)
	end
end

-- ---------------------------------------------------------------------------
-- Teleports & launches
-- ---------------------------------------------------------------------------

local function teleportCharacter(player: Player, cf: CFrame): boolean
	stopTraining(player)
	local character = player.Character
	local hrp = getRootPart(player)
	if not character or not hrp then
		return false
	end
	pcall(function()
		player:RequestStreamAroundAsync(cf.Position, 3)
	end)
	if player.Character ~= character then
		return false
	end
	character:PivotTo(cf)
	hrp.AssemblyLinearVelocity = Vector3.zero
	return true
end

local function layerRequirementText(worldIndex: number): string
	local layer = FlightConfig.getLayerByIndex(worldIndex)
	if layer.minLevel <= 1 then
		return "FREE"
	end
	return `String Lv {layer.minLevel} or reach {layer.minAltitude}m`
end

function LobbySystem.teleportToWorld(player: Player, worldIndex: number): boolean
	local world = math.clamp(math.floor(worldIndex), 1, #WorldLayout.WORLD_ISLANDS)
	local layer = FlightConfig.getLayerByIndex(world)
	if FlightSystem.isFlying(player) then
		notify(
			player,
			6,
			"REEL IN FIRST!",
			"Land your kite before using a portal",
			{ 255, 168, 72 }
		)
		return false
	end
	if not PenSystem.isWorldUnlocked(player, world) then
		notify(
			player,
			6,
			`{layer.name} LOCKED`,
			`Reach String Lv {layer.minLevel} or fly to {layer.minAltitude}m to unlock`,
			{ 255, 110, 96 }
		)
		return false
	end
	local now = os.clock()
	if now - (lastTeleport[player] or 0) < TELEPORT_COOLDOWN then
		return false
	end
	lastTeleport[player] = now

	if not teleportCharacter(player, arrivalCFrame(world)) then
		return false
	end
	PenSystem.setCurrentWorld(player, world)
	local isl = WorldLayout.getWorldIsland(world)
	if world == 1 then
		notify(
			player,
			6,
			"WELCOME BACK TO SKY HARBOR",
			"Your pen has been busy earning!",
			isl.accentColor
		)
	else
		notify(
			player,
			6,
			`WELCOME TO {isl.name}`,
			`Press E on the Launch Pad to fly from {isl.altitude}m!`,
			isl.accentColor
		)
	end
	return true
end

local function tryLaunch(player: Player, worldIndex: number, padPos: Vector3)
	if FlightSystem.isFlying(player) then
		return
	end
	if not PenSystem.isWorldUnlocked(player, worldIndex) then
		local layer = FlightConfig.getLayerByIndex(worldIndex)
		notify(
			player,
			6,
			`{layer.name} LOCKED`,
			`Reach String Lv {layer.minLevel} to launch here`,
			{ 255, 110, 96 }
		)
		return
	end
	stopTraining(player)
	FlightSystem.launchPlayer(player, worldIndex, padPos)
end

-- ---------------------------------------------------------------------------
-- Legacy cleanup
-- ---------------------------------------------------------------------------

local function boxOverlapsLobby(cf: CFrame, size: Vector3): boolean
	local hx, hy, hz = size.X / 2, size.Y / 2, size.Z / 2
	local r, u, l = cf.RightVector, cf.UpVector, cf.LookVector
	local ex = math.abs(r.X) * hx + math.abs(u.X) * hy + math.abs(l.X) * hz
	local ey = math.abs(r.Y) * hx + math.abs(u.Y) * hy + math.abs(l.Y) * hz
	local ez = math.abs(r.Z) * hx + math.abs(u.Z) * hy + math.abs(l.Z) * hz
	local p = cf.Position
	return p.X - ex < LEGACY_HALF_EXTENT
		and p.X + ex > -LEGACY_HALF_EXTENT
		and p.Z - ez < LEGACY_HALF_EXTENT
		and p.Z + ez > -LEGACY_HALF_EXTENT
		and p.Y - ey < LEGACY_MAX_Y
end

local function instanceOverlapsLobby(inst: Instance): boolean
	if inst:IsA("BasePart") then
		return boxOverlapsLobby(inst.CFrame, inst.Size)
	elseif inst:IsA("Model") then
		local ok, cf, size = pcall(function()
			return inst:GetBoundingBox()
		end)
		if ok and size.Magnitude > 0 then
			return boxOverlapsLobby(cf, size)
		end
		return false
	elseif inst:IsA("Folder") then
		for _, desc in inst:GetDescendants() do
			if desc:IsA("BasePart") and boxOverlapsLobby(desc.CFrame, desc.Size) then
				return true
			end
		end
	end
	return false
end

local function cleanupLegacyLobby()
	local backup = ServerStorage:FindFirstChild("_LegacyLobbyBackup")
	if not backup then
		local f = Instance.new("Folder")
		f.Name = "_LegacyLobbyBackup"
		f.Parent = ServerStorage
		backup = f
	end
	assert(backup, "legacy backup folder")

	local moved = 0
	for _, child in workspace:GetChildren() do
		if PRESERVED_NAMES[child.Name] or child:IsA("Terrain") or child:IsA("Camera") then
			continue
		end
		if child:IsA("Model") and Players:GetPlayerFromCharacter(child) then
			continue
		end
		if not (child:IsA("BasePart") or child:IsA("Model") or child:IsA("Folder")) then
			continue
		end
		if instanceOverlapsLobby(child) then
			local ok = pcall(function()
				child.Parent = backup
			end)
			if ok then
				moved += 1
			end
		end
	end

	for _, desc in workspace:GetDescendants() do
		if desc:IsA("SpawnLocation") then
			desc.Enabled = false
		end
	end

	if moved > 0 then
		print(
			`[LobbySystem] moved {moved} legacy workspace objects to ServerStorage._LegacyLobbyBackup`
		)
	end
end

-- ---------------------------------------------------------------------------
-- Environment: bay, circular terraced island, ring boardwalk, avenues, decor
-- ---------------------------------------------------------------------------

local function nearAngle(a: number, b: number, tolerance: number): boolean
	local d = math.abs(((a - b + 180) % 360) - 180)
	return d < tolerance
end

local function buildEnvironment(root: Instance)
	local env = folder(root, "Environment")
	local waterY = WorldLayout.LOBBY_WATER_Y

	-- 2600 x 2600 turquoise bay (4 tiles: Roblox caps a part axis at 2048 studs).
	for _, sx in { -1, 1 } do
		for _, sz in { -1, 1 } do
			newPart(
				env,
				"BayWater",
				Vector3.new(1300, 1, 1300),
				CFrame.new(sx * 650, waterY - 0.5, sz * 650),
				C.water,
				Enum.Material.Glass,
				{ transparency = 0.32, canCollide = false, castShadow = false, reflectance = 0.08 }
			)
		end
	end
	newPart(
		env,
		"OceanBed",
		Vector3.new(2048, 2, 2048),
		CFrame.new(0, waterY - 24, 0),
		C.waterDeep,
		Enum.Material.Sand,
		{ castShadow = false }
	)

	-- Concentric terraces, outermost first: reef shelf, foam, beach, cliff rim, lawn.
	disc(env, "ReefShelf", REEF_R, waterY - 1.4, 3, C.reef, Enum.Material.Sand, {
		castShadow = false,
	})
	disc(
		env,
		"ShoreFoam",
		FOAM_R,
		waterY + 0.15,
		0.5,
		C.foam,
		Enum.Material.SmoothPlastic,
		{ transparency = 0.2, canCollide = false, castShadow = false }
	)
	disc(env, "BeachRim", BEACH_R, BEACH_TOP, 12, C.sand, Enum.Material.Sand)
	disc(env, "CliffRim", CLIFF_R, CLIFF_TOP, 12, C.stone, Enum.Material.Slate)
	disc(env, "IslandLawn", GRASS_R, GRASS_TOP, 4, C.grass, Enum.Material.Grass)

	-- Overlapping rocky cliff segments around the rim (openings for the pier, bridge & cove).
	local rocks = folder(env, "CliffRocks")
	for k = 0, 15 do
		local a = k * 22.5 + 11.25
		if
			nearAngle(a, 270, 6)
			or nearAngle(a, LIGHTHOUSE_ANGLE, 6)
			or nearAngle(a, COVE_ANGLE, 6)
		then
			continue
		end
		local pos = polar(
			a + WorldLayout.hashRange(k, 41, -3, 3),
			CLIFF_R - 1 + WorldLayout.hashRange(k, 43, -1, 1.5),
			WorldLayout.hashRange(k, 47, -0.6, 0.4)
		)
		boulder(
			rocks,
			pos,
			Vector3.new(
				WorldLayout.hashRange(k, 51, 7, 11),
				WorldLayout.hashRange(k, 53, 3, 4.6),
				WorldLayout.hashRange(k, 57, 5, 8)
			),
			k,
			if k % 2 == 0 then C.stone else C.stoneDark
		)
	end
	-- Coastal boulder clusters on the sandy beach.
	for ci, a in { 205, 318, 102 } do
		for j = 0, 1 do
			local seed = 100 + ci * 10 + j
			boulder(
				rocks,
				polar(a + j * 2.6, 114 + j * 1.8, BEACH_TOP + 0.6),
				Vector3.new(3.6 - j, 2.6 - j * 0.6, 3 - j * 0.4),
				seed,
				if j == 0 then rgb(168, 160, 150) else rgb(196, 186, 170)
			)
		end
	end

	-- Ornate timber-and-stone Ring Boardwalk around a raised inner lawn terrace.
	local walks = folder(env, "Walkways")
	disc(walks, "RingCurbOuter", RING_R + 5, RING_TOP - 0.05, 1.6, C.stoneDark, Enum.Material.Slate)
	disc(walks, "RingBoardwalk", RING_R + 3.8, RING_TOP, 1.6, C.wood, Enum.Material.WoodPlanks)
	disc(
		walks,
		"RingCurbInner",
		INNER_LAWN_R + 1.2,
		INNER_TOP - 0.05,
		1.6,
		C.stone,
		Enum.Material.Slate
	)
	disc(walks, "InnerLawn", INNER_LAWN_R, INNER_TOP, 1.6, C.lawn, Enum.Material.Grass)

	-- 4 radial cobblestone avenues with timber edging (N pier, S deck, W & E pet arcs).
	type Avenue = { name: string, from: Vector3, to: Vector3 }
	local avenues: { Avenue } = {
		{
			name = "AvenueNorth",
			from = Vector3.new(0, PATH_TOP, -17),
			to = Vector3.new(0, PATH_TOP, -104),
		},
		{
			name = "AvenueSouth",
			from = Vector3.new(0, PATH_TOP, 17),
			to = Vector3.new(0, PATH_TOP, 63),
		},
		{
			name = "AvenueWest",
			from = Vector3.new(-17, PATH_TOP, 0),
			to = Vector3.new(-94, PATH_TOP, 0),
		},
		{
			name = "AvenueEast",
			from = Vector3.new(17, PATH_TOP, 0),
			to = Vector3.new(94, PATH_TOP, 0),
		},
	}
	for _, av in avenues do
		plank(walks, av.name, av.from, av.to, 10, 1.6, C.cobble, Enum.Material.Cobblestone)
		local dir = (av.to - av.from).Unit
		local side = dir:Cross(Vector3.yAxis)
		for _, s in { -1, 1 } do
			local off = side * (s * 5.3) + Vector3.new(0, 0.15, 0)
			plank(
				walks,
				"AvenueEdge",
				av.from + off,
				av.to + off,
				0.8,
				0.5,
				C.woodDark,
				Enum.Material.Wood
			)
		end
	end

	-- Short timber spurs from the ring to each Pet Yard gate.
	for i = 1, WorldLayout.PEN_COUNT do
		local px, _, pz = WorldLayout.getPenTransform(i)
		local dir = Vector3.new(px, 0, pz).Unit
		local gateR = Vector3.new(px, 0, pz).Magnitude - WorldLayout.PEN_YARD_HALF_Z
		plank(
			walks,
			"PenSpur",
			dir * (RING_R + 2) + Vector3.new(0, RING_TOP + 0.05, 0),
			dir * (gateR + 1) + Vector3.new(0, RING_TOP + 0.05, 0),
			6,
			0.6,
			C.woodLight,
			Enum.Material.WoodPlanks
		)
	end

	-- Glowing string lanterns: north avenue + E/W ring junctions.
	local lights = folder(env, "StringLanterns")
	local north: { [number]: { [number]: Part } } = {}
	for i, z in { -34, -86 } do
		north[i] = {}
		for _, s in { -1, 1 } do
			north[i][s] = lanternPost(lights, "Avenue", Vector3.new(s * 7.4, PATH_TOP, z), 8, true)
		end
		stringBeam(lights, north[i][-1], north[i][1], 2.2, C.lantern, 0.16, true)
	end
	for _, s in { -1, 1 } do
		stringBeam(lights, north[1][s], north[2][s], 4, C.lantern, 0.16, true)
	end
	for _, s in { -1, 1 } do
		local a = lanternPost(lights, "Junction", Vector3.new(s * 60, RING_TOP, -7.6), 8, true)
		local b = lanternPost(lights, "Junction", Vector3.new(s * 60, RING_TOP, 7.6), 8, false)
		stringBeam(lights, a, b, 2.4, C.lantern, 0.16, true)
	end

	-- Cozy coastal trees, flower borders & benches facing the bay.
	local decor = folder(env, "Decor")
	local innerTrees: { { number } } = { { -33, -32 }, { 33, -32 }, { -37, 27 }, { 37, 27 } }
	for i, t in innerTrees do
		coastalTree(decor, Vector3.new(t[1], INNER_TOP, t[2]), 0.95 + (i % 2) * 0.1)
	end
	for i, a in { 217, 255, 285, 323, 64, 116 } do
		coastalTree(decor, polar(a, 94 + (i % 2) * 3, GRASS_TOP), 1.0 + (i % 3) * 0.08)
	end
	local patches: { Vector3 } = {
		Vector3.new(-21, INNER_TOP, -21),
		Vector3.new(21, INNER_TOP, -21),
		Vector3.new(-21, INNER_TOP, 21),
		Vector3.new(21, INNER_TOP, 21),
	}
	for i, p in patches do
		flowerPatch(decor, p, i)
	end
	for _, s in { -1, 1 } do
		for _, dz in { -4.2, 4.2 } do
			-- Seat faces -Z locally; yaw so it faces out over the bay (west or east).
			bench(decor, CFrame.new(s * 98, GRASS_TOP, dz) * CFrame.Angles(0, math.rad(s * -90), 0))
		end
	end
end

-- ---------------------------------------------------------------------------
-- Spawn Plaza + leaderboards
-- ---------------------------------------------------------------------------

local function buildLeaderboard(
	parent: Instance,
	name: string,
	x: number,
	title: string,
	accent: Color3
): BoardRefs
	local base = Vector3.new(x, INNER_TOP, 28)
	for _, dx in { -5.5, 5.5 } do
		newPart(
			parent,
			name .. "Leg",
			Vector3.new(0.8, 11, 0.8),
			CFrame.new(base + Vector3.new(dx, 5.5, 0)),
			C.woodDark,
			Enum.Material.Wood
		)
	end
	local center = base + Vector3.new(0, 7.2, 0)
	local board = newPart(
		parent,
		name,
		Vector3.new(12.4, 9, 0.6),
		CFrame.lookAt(center, center + Vector3.new(0, 0, 1)),
		rgb(54, 40, 30),
		Enum.Material.Wood
	)
	newPart(
		parent,
		name .. "Crest",
		Vector3.new(13.2, 1, 1),
		CFrame.new(center + Vector3.new(0, 5, 0)),
		accent,
		Enum.Material.Neon,
		{ castShadow = false }
	)

	local gui = surfaceGui(board, Enum.NormalId.Front, 40)
	textLabel(
		gui,
		"Header",
		title,
		UDim2.fromScale(0.04, 0.02),
		UDim2.fromScale(0.92, 0.16),
		accent
	)
	local rows: { TextLabel } = {}
	for i = 1, LEADERBOARD_ROWS do
		local row = textLabel(
			gui,
			`Row{i}`,
			`{i}. ---`,
			UDim2.fromScale(0.06, 0.2 + (i - 1) * 0.098),
			UDim2.fromScale(0.88, 0.088),
			if i == 1 then C.gold else C.cream,
			FONT_SMALL
		)
		row.TextXAlignment = Enum.TextXAlignment.Left
		table.insert(rows, row)
	end
	return { rows = rows }
end

local function buildSpawnPlaza(root: Instance)
	local plaza = folder(root, "SpawnPlaza")
	local s = WorldLayout.LOBBY_SPAWN
	cylinder(plaza, "PlazaRing", 0.6, 25, CFrame.new(s.x, 1.05, s.z), C.gold, Enum.Material.Metal)
	cylinder(
		plaza,
		"PlazaDeck",
		0.6,
		24,
		CFrame.new(s.x, 1.1, s.z),
		C.stoneLight,
		Enum.Material.Slate
	)

	local spawn = Instance.new("SpawnLocation")
	spawn.Name = "LobbySpawn"
	spawn.Anchored = true
	spawn.Size = Vector3.new(8, 0.3, 8)
	spawn.CFrame = CFrame.new(s.x, 1.45, s.z) -- default orientation faces North (-Z)
	spawn.Color = rgb(255, 214, 120)
	spawn.Material = Enum.Material.SmoothPlastic
	spawn.TopSurface = Enum.SurfaceType.Smooth
	spawn.Neutral = true
	spawn.Duration = 0
	spawn.AllowTeamChangeOnTouch = false
	spawn.Enabled = true
	for _, child in spawn:GetChildren() do
		if child:IsA("Decal") then
			child:Destroy()
		end
	end
	spawn.Parent = plaza

	cashBoard = buildLeaderboard(plaza, "CashLeaderboard", -17, "TOP CASH", C.gold)
	altBoard =
		buildLeaderboard(plaza, "AltitudeLeaderboard", 17, "HIGHEST ALTITUDE", rgb(120, 214, 255))
end

local function refreshLeaderboards()
	local entries: { { name: string, cash: number, alt: number } } = {}
	for player, data in PenSystem.getAllPlayerData() do
		table.insert(
			entries,
			{ name = player.DisplayName, cash = data.cash, alt = data.bestAltitude }
		)
	end

	local cb = cashBoard
	if cb then
		table.sort(entries, function(a, b)
			return a.cash > b.cash
		end)
		for i, row in cb.rows do
			local e = entries[i]
			row.Text = if e then `{i}. {e.name}  ${PenSystem.formatCash(e.cash)}` else `{i}. ---`
		end
	end

	local ab = altBoard
	if ab then
		table.sort(entries, function(a, b)
			return a.alt > b.alt
		end)
		for i, row in ab.rows do
			local e = entries[i]
			row.Text = if e then `{i}. {e.name}  {math.floor(e.alt)}m` else `{i}. ---`
		end
	end
end

-- ---------------------------------------------------------------------------
-- Central Wind-Compass Launch Plaza
-- ---------------------------------------------------------------------------

local function kiteRack(parent: Instance, pos: Vector3, faceDir: Vector3, seed: number)
	local m = model(parent, "KiteRack")
	local cf = CFrame.lookAt(pos, pos + faceDir)
	for _, lx in { -3, 3 } do
		newPart(
			m,
			"RackPost",
			Vector3.new(0.6, 6, 0.6),
			cf * CFrame.new(lx, 3, 0),
			C.woodDark,
			Enum.Material.Wood
		)
	end
	newPart(
		m,
		"RackBar",
		Vector3.new(7, 0.5, 0.5),
		cf * CFrame.new(0, 5.6, 0),
		C.wood,
		Enum.Material.Wood
	)
	for k = -1, 1 do
		newPart(
			m,
			"MiniKite",
			Vector3.new(1.9, 1.9, 0.15),
			cf * CFrame.new(k * 2, 3.9, -0.35) * CFrame.Angles(0, 0, math.rad(45)),
			PENNANT_COLORS[((seed + k + 1) % #PENNANT_COLORS) + 1],
			Enum.Material.Fabric,
			{ canCollide = false }
		)
	end
end

local function buildLaunchPlaza(root: Instance)
	local plaza = folder(root, "LaunchPlaza")

	-- Raised stone & timber compass rose (Sculta HarborCompassPad swaps in when imported).
	local scultaPad = tryCloneScultaProp("HarborCompassPad", CFrame.new(0, INNER_TOP, 0), plaza)
	if not scultaPad then
		disc(plaza, "StoneBase", 19, PLAZA_TOP - 0.15, 1.2, C.stoneDark, Enum.Material.Slate)
		disc(plaza, "GoldRim", 18.2, PLAZA_TOP - 0.05, 1.2, C.gold, Enum.Material.Metal)
		disc(plaza, "CompassDeck", 17.6, PLAZA_TOP, 1.2, C.wood, Enum.Material.WoodPlanks)
		disc(
			plaza,
			"GlowRing",
			14.6,
			PLAZA_TOP + 0.02,
			0.1,
			C.gold,
			Enum.Material.Neon,
			{ castShadow = false, canCollide = false }
		)
		disc(plaza, "InnerDeck", 14.2, PLAZA_TOP + 0.04, 0.2, C.stoneLight, Enum.Material.Marble)
		local inlayY = PLAZA_TOP + 0.1
		for k = 0, 3 do
			newPart(
				plaza,
				"CompassLine",
				Vector3.new(if k % 2 == 0 then 0.5 else 0.3, 0.08, 25),
				CFrame.new(0, inlayY, 0) * CFrame.Angles(0, math.rad(k * 45), 0),
				C.gold,
				Enum.Material.Metal,
				{ canCollide = false }
			)
		end
		-- 8 inlaid gold compass points (north glows red).
		for k = 0, 7 do
			local a = 270 + k * 45
			local cardinal = k % 2 == 0
			local size = if cardinal then 2.4 else 1.5
			newPart(
				plaza,
				"CompassPoint",
				Vector3.new(size, 0.12, size),
				CFrame.new(polar(a, if cardinal then 12.2 else 10.4, inlayY + 0.02))
					* CFrame.Angles(0, math.rad(45 - a), 0),
				if k == 0 then C.red else C.gold,
				if k == 0 then Enum.Material.Neon else Enum.Material.Metal,
				{ canCollide = false, castShadow = false }
			)
		end
	end

	-- Kite Launch Pedestal (exact center).
	local pad = WorldLayout.LOBBY_LAUNCH_PAD
	local padPos = Vector3.new(pad.x, pad.y, pad.z)
	local pedestal = cylinder(
		plaza,
		"KiteLaunchPedestal",
		1,
		7,
		CFrame.new(padPos - Vector3.new(0, 0.5, 0)),
		C.stoneLight,
		Enum.Material.Marble
	)
	pedestal:SetAttribute("WorldIndex", 1)
	cylinder(
		plaza,
		"PedestalGlow",
		0.1,
		5,
		CFrame.new(padPos + Vector3.new(0, 0.05, 0)),
		C.cyan,
		Enum.Material.Neon,
		{ canCollide = false, castShadow = false }
	)
	addPrompt(pedestal, "Fly Kite", "Sky Harbor Launch Pad", 14, function(player: Player)
		tryLaunch(player, 1, padPos)
	end)

	-- Low carved stone bollards between the avenue openings.
	for k = 0, 7 do
		local a = 22.5 + k * 45
		newPart(
			plaza,
			"Bollard",
			Vector3.new(1.3, 1.8, 1.3),
			CFrame.new(polar(a, 16.4, PLAZA_TOP + 0.9)) * CFrame.Angles(0, math.rad(-a), 0),
			C.stoneLight,
			Enum.Material.Slate
		)
	end

	-- Lantern posts around the plaza ring with sagging festival bunting garlands.
	local posts: { Part } = {}
	for k = 0, 3 do
		local a = 45 + k * 90
		table.insert(posts, lanternPost(plaza, "Bunting", polar(a, 21, INNER_TOP), 8, k % 2 == 0))
	end
	for k = 1, #posts do
		local a = posts[k]
		local b = posts[(k % #posts) + 1]
		stringBeam(plaza, a, b, 2.4, C.rope, 0.08, false)
		local from = a.Position + Vector3.new(0, 0.4, 0)
		local to = b.Position + Vector3.new(0, 0.4, 0)
		local flat = Vector3.new(to.X - from.X, 0, to.Z - from.Z)
		local dir = if flat.Magnitude > 0.01 then flat.Unit else Vector3.zAxis
		for j = 1, 4 do
			local t = j / 5
			local p = from:Lerp(to, t) - Vector3.new(0, math.sin(t * math.pi) * 1.7 + 0.6, 0)
			local pennant = wedge(
				plaza,
				"Pennant",
				Vector3.new(0.1, 1.3, 1.1),
				CFrame.lookAt(p, p + dir) * CFrame.Angles(0, 0, math.pi),
				PENNANT_COLORS[((j + k) % #PENNANT_COLORS) + 1],
				Enum.Material.Fabric
			)
			pennant.CanCollide = false
		end
	end

	-- Striped windsock mast (south-east of the launch lane).
	local mastBase = Vector3.new(11.5, PLAZA_TOP, 8.5)
	newPart(
		plaza,
		"WindsockMast",
		Vector3.new(0.7, 18, 0.7),
		CFrame.new(mastBase + Vector3.new(0, 9, 0)),
		C.white,
		Enum.Material.Metal
	)
	ball(plaza, "MastTop", 1.3, mastBase + Vector3.new(0, 18.5, 0), C.gold, Enum.Material.Metal)
	for i = 0, 1 do
		local dia = 2 - i * 0.4
		newPart(
			plaza,
			"Windsock",
			Vector3.new(2.2, dia, dia),
			CFrame.new(mastBase + Vector3.new(0, 17.4 - i * 0.3, -1.5 - i * 2.2))
				* CFrame.Angles(0, math.pi / 2, 0),
			if i == 0 then C.red else C.white,
			Enum.Material.Fabric,
			{ shape = Enum.PartType.Cylinder, canCollide = false }
		)
	end

	-- 2 wooden Kite Racks + harbor clutter (barrels, crates, coiled rope).
	kiteRack(plaza, Vector3.new(-25, INNER_TOP, 10), Vector3.new(1, 0, 0), 1)
	kiteRack(plaza, Vector3.new(25, INNER_TOP, 10), Vector3.new(-1, 0, 0), 4)
	barrel(plaza, Vector3.new(-26, INNER_TOP, 16))
	crate(plaza, Vector3.new(-23, INNER_TOP, 16.4), 2.4, 14)
	crate(plaza, Vector3.new(-23.2, INNER_TOP + 2.4, 16.2), 1.6, -20)
	cylinder(
		plaza,
		"RopeCoil",
		0.7,
		2.6,
		CFrame.new(-26.4, INNER_TOP + 0.35, 4.6),
		C.rope,
		Enum.Material.Fabric
	)
	barrel(plaza, Vector3.new(26, INNER_TOP, 16))
	crate(plaza, Vector3.new(23.4, INNER_TOP, 16.6), 2.2, -12)
end

-- ---------------------------------------------------------------------------
-- 8 free-roam Pet Yards (pets are rendered & wander client-side inside PenYardFloor)
-- ---------------------------------------------------------------------------

local function collectAtPen(player: Player, penIndex: number)
	local owner = PenSystem.getPenOwner(penIndex)
	if owner == player then
		if PenSystem.collectPenCash(player) <= 0 then
			local data = PenSystem.getPlayerData(player)
			local pets = if data then #data.penPets else 0
			local slots = if data then data.penSlots else 0
			notify(
				player,
				6,
				"YOUR PEN",
				`{pets}/{slots} pets · fly & reel in to fill it!`,
				{ 92, 236, 132 }
			)
		end
	elseif owner then
		notify(
			player,
			6,
			`{owner.DisplayName}'s Pen`,
			"Find your own pen along the Ring Boardwalk!",
			{ 255, 214, 120 }
		)
	else
		notify(player, 6, "EMPTY PEN", "This pen is waiting for a new skipper", { 255, 214, 120 })
	end
end

local function buildPen(parent: Instance, penIndex: number): PenRefs
	local x, y, z, yaw = WorldLayout.getPenTransform(penIndex)
	-- Local +Z points inward to the plaza: the gate & collector sit on the +Z edge.
	local base = CFrame.new(x, y, z) * CFrame.Angles(0, yaw, 0)
	local hx, hz = WorldLayout.PEN_YARD_HALF_X, WorldLayout.PEN_YARD_HALF_Z
	local fx, fz = hx + 0.4, hz + 0.4 -- fence line
	local gateHalf = 3.5
	local pastel = PEN_PASTELS[penIndex] or PEN_PASTELS[1]
	local function at(lx: number, ly: number, lz: number): CFrame
		return base * CFrame.new(lx, ly, lz)
	end

	local m = model(nil, `Pen{penIndex}`)
	m:SetAttribute("PenIndex", penIndex)
	m:SetAttribute("OwnerUserId", 0)

	local floor = newPart(
		m,
		"PenYardFloor",
		Vector3.new(hx * 2, 0.4, hz * 2),
		base,
		C.yard,
		Enum.Material.Grass
	)
	floor:SetAttribute("PenIndex", penIndex)
	floor:SetAttribute("HalfX", hx)
	floor:SetAttribute("HalfZ", hz)
	floor:SetAttribute("YardTopY", y + 0.2)
	floor:SetAttribute("OwnerUserId", 0)
	m.PrimaryPart = floor
	newPart(
		m,
		"YardEdge",
		Vector3.new(hx * 2 + 1.6, 0.5, hz * 2 + 1.6),
		at(0, -0.15, 0),
		C.woodLight,
		Enum.Material.WoodPlanks
	)

	-- Pastel fence boards with a gate gap on the inward (+Z) side.
	local function fenceBoard(lx: number, lz: number, len: number, alongX: boolean)
		local size = if alongX then Vector3.new(len, 1.1, 0.3) else Vector3.new(0.3, 1.1, len)
		newPart(m, "FenceBoard", size, at(lx, 1.35, lz), pastel, Enum.Material.WoodPlanks)
	end
	fenceBoard(0, -fz, fx * 2, true)
	fenceBoard(-fx, 0, fz * 2, false)
	fenceBoard(fx, 0, fz * 2, false)
	local frontLen = fx - gateHalf
	fenceBoard(-(gateHalf + frontLen / 2), fz, frontLen, true)
	fenceBoard(gateHalf + frontLen / 2, fz, frontLen, true)
	for _, cx in { -fx, fx } do
		for _, cz in { -fz, fz } do
			newPart(
				m,
				"CornerPost",
				Vector3.new(0.9, 3.2, 0.9),
				at(cx, 1.8, cz),
				C.white,
				Enum.Material.Wood
			)
			local lamp = newPart(
				m,
				"CornerLantern",
				Vector3.new(1, 1, 1),
				at(cx, 3.9, cz),
				C.lantern,
				Enum.Material.Neon,
				{ castShadow = false }
			)
			if cx < 0 and cz > 0 then
				addLight(lamp, C.lantern, 14, 1.1)
			end
		end
	end

	-- Arched entrance gate (Sculta PenGazeboGate swaps in) + Owner Signboard.
	local gate = tryCloneScultaProp("PenGazeboGate", at(0, 0.2, fz), m)
	if not gate then
		for _, gx in { -(gateHalf + 0.4), gateHalf + 0.4 } do
			newPart(
				m,
				"GatePost",
				Vector3.new(1.1, 7, 1.1),
				at(gx, 3.7, fz),
				C.woodDark,
				Enum.Material.Wood
			)
		end
		newPart(
			m,
			"GateArch",
			Vector3.new(gateHalf * 2 + 2.6, 1, 1.5),
			at(0, 7.6, fz),
			pastel,
			Enum.Material.Wood
		)
	end
	local sign = newPart(
		m,
		"OwnerSign",
		Vector3.new(10, 2.8, 0.35),
		at(0, 9.5, fz),
		rgb(60, 44, 32),
		Enum.Material.Wood
	)
	local titleLabels: { TextLabel } = {}
	local collectorLabels: { TextLabel } = {}
	for _, face in { Enum.NormalId.Front, Enum.NormalId.Back } do
		local title, line =
			plaqueText(sign, face, "EMPTY PEN", "Join to claim!", C.cream, C.emerald)
		table.insert(titleLabels, title)
		table.insert(collectorLabels, line)
	end

	-- Cozy Pet Shelter lean-to + cushion tucked in the back-left corner.
	local shelter = model(m, "PetShelter")
	local sx, sz = -(hx - 4), -(hz - 3)
	local shelterWood = pastel:Lerp(C.woodDark, 0.35)
	newPart(
		shelter,
		"ShelterBack",
		Vector3.new(6.4, 3.6, 0.5),
		at(sx, 2.0, -hz + 0.6),
		shelterWood,
		Enum.Material.WoodPlanks
	)
	newPart(
		shelter,
		"ShelterSide",
		Vector3.new(0.5, 2.6, 3.4),
		at(-hx + 0.6, 1.5, sz - 0.6),
		shelterWood,
		Enum.Material.WoodPlanks
	)
	newPart(
		shelter,
		"ShelterRoof",
		Vector3.new(7.2, 0.4, 5.6),
		at(sx, 3.15, sz - 0.2) * CFrame.Angles(math.rad(15.5), 0, 0),
		rgb(214, 96, 78),
		Enum.Material.WoodPlanks
	)
	cylinder(
		shelter,
		"PetCushion",
		0.6,
		3.6,
		at(sx + 0.5, 0.5, sz + 0.5),
		pastel,
		Enum.Material.Fabric
	)

	-- Food & water bowls + a flower tuft.
	cylinder(m, "FoodBowl", 0.5, 1.5, at(hx - 4, 0.45, -(hz - 2.5)), rgb(255, 156, 72), nil)
	cylinder(
		m,
		"WaterBowl",
		0.5,
		1.5,
		at(hx - 2.2, 0.45, -(hz - 2.5)),
		rgb(92, 180, 255),
		Enum.Material.Glass
	)
	ball(
		m,
		"FlowerTuft",
		1.4,
		(at(hx - 2, 0.5, 2)).Position,
		BLOSSOM_COLORS[(penIndex % #BLOSSOM_COLORS) + 1],
		nil,
		{ canCollide = false, castShadow = false }
	)

	-- Glowing emerald/gold Cash Collector Pad right inside the entrance (Touched + [E]).
	newPart(
		m,
		"CollectorRim",
		Vector3.new(6.4, 0.3, 3.8),
		at(0, 0.35, hz - 2.4),
		C.gold,
		Enum.Material.Metal
	)
	local pad = newPart(
		m,
		"CashCollector",
		Vector3.new(5.8, 0.4, 3.2),
		at(0, 0.45, hz - 2.4),
		C.emerald,
		Enum.Material.Neon,
		{ castShadow = false }
	)
	pad:SetAttribute("PenIndex", penIndex)
	local padGui = surfaceGui(pad, Enum.NormalId.Top, 40)
	table.insert(
		collectorLabels,
		textLabel(
			padGui,
			"Amount",
			"COLLECT $0",
			UDim2.fromScale(0.04, 0.1),
			UDim2.fromScale(0.92, 0.8),
			C.white
		)
	)
	pad.Touched:Connect(function(hit: BasePart)
		local character = hit.Parent
		if not character then
			return
		end
		local player = Players:GetPlayerFromCharacter(character)
		if not player or PenSystem.getPenOwner(penIndex) ~= player then
			return
		end
		local now = os.clock()
		if now - (lastCollectTouch[player] or 0) < COLLECT_TOUCH_DEBOUNCE then
			return
		end
		lastCollectTouch[player] = now
		PenSystem.collectPenCash(player)
	end)
	addPrompt(pad, "Collect Cash", `Pen {penIndex}`, 10, function(player: Player)
		collectAtPen(player, penIndex)
	end)

	m.Parent = parent
	return {
		model = m,
		floor = floor,
		titleLabels = titleLabels,
		collectorLabels = collectorLabels,
	}
end

local function buildPens(root: Instance)
	local pens = folder(root, "PetPens")
	for i = 1, WorldLayout.PEN_COUNT do
		penRefs[i] = buildPen(pens, i)
	end
end

local function paintPens(views: { PenSystem.PenView })
	for _, view in views do
		local refs = penRefs[view.penIndex]
		if not refs then
			continue
		end
		local owned = view.ownerUserId ~= 0
		local title = if owned
			then `{view.ownerName}'s Pen — +${PenSystem.formatCash(view.cashPerSec)}/s`
			else "EMPTY PEN"
		local collect = if owned
			then `COLLECT ${PenSystem.formatCash(view.storedCash)}`
			else "Join to claim!"
		for _, l in refs.titleLabels do
			if l.Text ~= title then
				l.Text = title
			end
		end
		for _, l in refs.collectorLabels do
			if l.Text ~= collect then
				l.Text = collect
			end
		end
		refs.model:SetAttribute("OwnerUserId", view.ownerUserId)
		refs.floor:SetAttribute("OwnerUserId", view.ownerUserId)
	end
end

-- ---------------------------------------------------------------------------
-- North Portal Pier (round portal deck out over the bay)
-- ---------------------------------------------------------------------------

local function buildPortal(parent: Instance, worldIndex: number, angleDeg: number)
	local isl = WorldLayout.getWorldIsland(worldIndex)
	local theme = THEMES[worldIndex] or THEMES[1]
	local accent = rgbArr(isl.accentColor)
	local a = math.rad(angleDeg)
	local c = PORTAL_DECK_CENTER
	local pos =
		Vector3.new(c.X + math.sin(a) * PORTAL_RING_R, PIER_TOP, c.Z - math.cos(a) * PORTAL_RING_R)
	-- Faces the deck center: the Front face of every part looks at arriving players.
	local base = CFrame.lookAt(pos, Vector3.new(c.X, PIER_TOP, c.Z))
	local function at(lx: number, ly: number, lz: number): CFrame
		return base * CFrame.new(lx, ly, lz)
	end

	local m = model(nil, `Portal{worldIndex}_{isl.id}`)
	m:SetAttribute("WorldIndex", worldIndex)

	newPart(m, "Plinth", Vector3.new(11.6, 1, 5), at(0, 0.5, 0), C.stoneLight, Enum.Material.Slate)

	local plaque: BasePart
	local arch = tryCloneScultaProp("WorldPortalArch", at(0, 1, 0), m)
	if arch then
		plaque = newPart(
			m,
			"PortalPlaque",
			Vector3.new(6, 1.8, 0.4),
			at(0, 1.9, -2.3) * CFrame.Angles(math.rad(-20), 0, 0),
			rgb(48, 36, 28),
			Enum.Material.Wood
		)
	else
		for _, side in { -1, 1 } do
			newPart(
				m,
				"Pillar",
				Vector3.new(2.2, 12, 2.2),
				at(side * 4.9, 7, 0),
				theme.pillar,
				theme.pillarMat
			)
		end
		plaque = newPart(
			m,
			"ArchBeam",
			Vector3.new(12.4, 2.2, 2.6),
			at(0, 14.1, 0),
			theme.pillar,
			theme.pillarMat
		)
		newPart(
			m,
			"Keystone",
			Vector3.new(2.6, 2.6, 2.8),
			at(0, 15.6, 0) * CFrame.Angles(0, 0, math.rad(45)),
			accent,
			Enum.Material.Neon,
			{ castShadow = false }
		)
	end

	local vortex = newPart(
		m,
		"PortalVortex",
		Vector3.new(0.6, 7.4, 7.4),
		at(0, 7.4, 0) * CFrame.Angles(0, math.pi / 2, 0),
		accent,
		Enum.Material.Neon,
		{
			shape = Enum.PartType.Cylinder,
			transparency = 0.35,
			canCollide = false,
			castShadow = false,
		}
	)
	vortex:SetAttribute("WorldIndex", worldIndex)
	newPart(
		m,
		"PortalSwirl",
		Vector3.new(0.7, 4.4, 4.4),
		at(0, 7.4, 0) * CFrame.Angles(0, math.pi / 2, 0),
		C.white,
		Enum.Material.Neon,
		{
			shape = Enum.PartType.Cylinder,
			transparency = 0.55,
			canCollide = false,
			castShadow = false,
		}
	):SetAttribute("WorldIndex", worldIndex)
	addLight(vortex, accent, 16, 1.5)

	-- Carved name plaque on the arch (no hovering sky labels).
	local line = if worldIndex == 1
		then "HOME · SPAWN PLAZA"
		else `{isl.altitude}m BOOST · {layerRequirementText(worldIndex)}`
	plaqueText(plaque, Enum.NormalId.Front, isl.name, line, accent)

	local objectText = if worldIndex == 1
		then `{isl.name} · Home`
		else `{isl.name} · {isl.altitude}m Boost`
	addPrompt(vortex, "Teleport", objectText, 12, function(player: Player)
		LobbySystem.teleportToWorld(player, worldIndex)
	end)

	m.Parent = parent
end

local function buildPortalPier(root: Instance)
	local pier = folder(root, "PortalPier")
	pier:SetAttribute("PlazaZ", PORTAL_DECK_CENTER.Z)
	local c = PORTAL_DECK_CENTER

	-- Timber walkway from the north avenue out over the cliff & beach.
	local walkFrom, walkTo = -101, -122
	newPart(
		pier,
		"PierWalk",
		Vector3.new(12, 0.8, math.abs(walkTo - walkFrom)),
		CFrame.new(0, PIER_TOP - 0.4, (walkFrom + walkTo) / 2),
		C.wood,
		Enum.Material.WoodPlanks
	)
	for _, px in { -5, 5 } do
		for _, pz in { -108, -117 } do
			cylinder(
				pier,
				"Piling",
				14,
				1,
				CFrame.new(px, PIER_TOP - 7.8, pz),
				C.woodDark,
				Enum.Material.Wood
			)
		end
	end
	-- Lantern posts at both ends, with rope railings strung between them.
	local ends: { [number]: { [number]: Part } } = {}
	for i, z in { walkFrom - 1, walkTo + 1 } do
		ends[i] = {}
		for _, s in { -1, 1 } do
			ends[i][s] =
				lanternPost(pier, "PierLantern", Vector3.new(s * 6.4, PIER_TOP, z), 6, i == 2)
		end
	end
	for _, s in { -1, 1 } do
		stringBeam(pier, ends[1][s], ends[2][s], 2.6, C.rope, 0.18, false)
	end

	-- Round portal deck on a rocky islet.
	cylinder(
		pier,
		"PortalIslet",
		18,
		(PORTAL_DECK_R - 2) * 2,
		CFrame.new(c.X, PIER_TOP - 10, c.Z),
		rgb(150, 140, 128),
		Enum.Material.Rock
	)
	cylinder(
		pier,
		"PortalDeckRim",
		1.6,
		(PORTAL_DECK_R + 1) * 2,
		CFrame.new(c.X, PIER_TOP - 0.9, c.Z),
		C.stone,
		Enum.Material.Slate
	)
	cylinder(
		pier,
		"PortalDeck",
		0.8,
		PORTAL_DECK_R * 2,
		CFrame.new(c.X, PIER_TOP - 0.4, c.Z),
		C.woodLight,
		Enum.Material.WoodPlanks
	)

	local portals = folder(pier, "Portals")
	for worldIndex, angle in PORTAL_ANGLES do
		buildPortal(portals, worldIndex, angle)
	end
end

-- ---------------------------------------------------------------------------
-- South Sky-Wind Training Deck (4 Wind Treadmills)
-- ---------------------------------------------------------------------------

local function windStreak(
	parent: Instance,
	fromPart: BasePart,
	from: Vector3,
	toPart: BasePart,
	to: Vector3
)
	local a0 = Instance.new("Attachment")
	a0.Name = "StreakFrom"
	a0.Parent = fromPart
	a0.WorldPosition = from
	local a1 = Instance.new("Attachment")
	a1.Name = "StreakTo"
	a1.Parent = toPart
	a1.WorldPosition = to
	local beam = Instance.new("Beam")
	beam.Name = "WindStreak"
	beam.Attachment0 = a0
	beam.Attachment1 = a1
	beam.Width0 = 1.4
	beam.Width1 = 0.2
	beam.FaceCamera = true
	beam.Segments = 8
	beam.Color = ColorSequence.new(C.cyan, C.white)
	beam.Transparency = NumberSequence.new(0.45, 1)
	beam.LightEmission = 1
	beam.LightInfluence = 0
	beam.Parent = parent
end

local function buildTreadmill(parent: Instance, index: number, x0: number): Treadmill
	local m = model(nil, `WindTreadmill{index}`)
	m:SetAttribute("TreadmillIndex", index)
	m:SetAttribute("TraineeUserId", 0)
	m:SetAttribute("Active", false)
	m:SetAttribute("BeltLength", BELT_LENGTH)
	m:SetAttribute("BeltDirection", Vector3.new(0, 0, 1)) -- belt surface runs south, under the runner
	local beltZ = TREADMILL_Z + 1.2
	local fanPos = Vector3.new(x0, 8.3, TREADMILL_Z - 5.6)

	local sculta = tryCloneScultaProp(
		"WindTreadmill",
		CFrame.lookAt(
			Vector3.new(x0, TRAIN_DECK_TOP, TREADMILL_Z),
			Vector3.new(x0, TRAIN_DECK_TOP, TREADMILL_Z - 1)
		),
		m
	)

	local belt = newPart(
		m,
		"TreadmillBelt",
		Vector3.new(4.6, 0.24, BELT_LENGTH),
		CFrame.new(x0, BELT_TOP - 0.12, beltZ),
		C.belt,
		Enum.Material.Rubber,
		if sculta then { transparency = 1, canCollide = false } else nil
	)

	local housing: BasePart
	if sculta then
		local found = sculta:FindFirstChild("FanHousing", true)
		housing = if found and found:IsA("BasePart") then found else belt
	else
		newPart(
			m,
			"TreadmillFrame",
			Vector3.new(6.4, 0.8, 13),
			CFrame.new(x0, TRAIN_DECK_TOP + 0.4, TREADMILL_Z),
			C.wood,
			Enum.Material.WoodPlanks
		)
		-- Painted chevron stripes the client scrolls along BeltDirection.
		for k, dz in { -2.2, 2.2 } do
			local stripe = newPart(
				m,
				"BeltStripe",
				Vector3.new(4.2, 0.06, 0.55),
				CFrame.new(x0, BELT_TOP + 0.03, beltZ + dz),
				C.gold,
				Enum.Material.SmoothPlastic,
				{ canCollide = false, castShadow = false }
			)
			stripe:SetAttribute("StripeIndex", k)
		end
		-- Brass handrails + rear uprights.
		for _, s in { -1, 1 } do
			newPart(
				m,
				"Handrail",
				Vector3.new(0.3, 0.3, 8),
				CFrame.new(x0 + s * 2.75, BELT_TOP + 3, TREADMILL_Z - 0.6),
				C.brass,
				Enum.Material.Metal
			)
			newPart(
				m,
				"HandrailUpright",
				Vector3.new(0.3, 3.3, 0.3),
				CFrame.new(x0 + s * 2.75, BELT_TOP + 1.4, TREADMILL_Z + 3.4),
				C.brass,
				Enum.Material.Metal
			)
		end
		newPart(
			m,
			"FanConsole",
			Vector3.new(6.4, 3.4, 1.6),
			CFrame.new(x0, TRAIN_DECK_TOP + 0.8 + 1.7, TREADMILL_Z - 5.6),
			C.woodDark,
			Enum.Material.Wood
		)
		housing = newPart(
			m,
			"FanHousing",
			Vector3.new(0.5, 5.6, 5.6),
			CFrame.new(fanPos - Vector3.new(0, 0, 0.5)) * CFrame.Angles(0, math.pi / 2, 0),
			C.brass,
			Enum.Material.Metal,
			{ shape = Enum.PartType.Cylinder }
		)
	end

	-- Spinning wind-turbine fan (LobbyController spins it about its pivot's local Z axis).
	local existingFan = if sculta then sculta:FindFirstChild("TreadmillFan", true) else nil
	if existingFan then
		if existingFan:GetAttribute("SpinSpeed") == nil then
			existingFan:SetAttribute("SpinSpeed", 6.0)
		end
	else
		local fan = model(nil, "TreadmillFan")
		local pivot = CFrame.lookAt(fanPos, fanPos + Vector3.new(0, 0, -1))
		newPart(
			fan,
			"FanHub",
			Vector3.new(0.6, 1.2, 1.2),
			pivot * CFrame.Angles(0, math.pi / 2, 0),
			C.cyan,
			Enum.Material.Neon,
			{ shape = Enum.PartType.Cylinder, castShadow = false, canCollide = false }
		)
		for b = 0, 2 do
			newPart(
				fan,
				"FanBlade",
				Vector3.new(0.9, 2.3, 0.15),
				pivot
					* CFrame.Angles(0, 0, math.rad(b * 120))
					* CFrame.new(0, 1.4, 0)
					* CFrame.Angles(0, math.rad(25), 0),
				if b == 0 then C.cyan else C.gold,
				if b == 0 then Enum.Material.Neon else Enum.Material.SmoothPlastic,
				{ canCollide = false, castShadow = false }
			)
		end
		fan.WorldPivot = pivot
		fan:SetAttribute("SpinSpeed", 6.0)
		fan:SetAttribute("SpinAxis", "Z")
		fan.Parent = m
	end

	-- Wind streaks blowing from the fan down the belt at the runner.
	for _, s in { -1, 1 } do
		windStreak(
			m,
			housing,
			fanPos + Vector3.new(s * 1.2, 0, 0.6),
			belt,
			Vector3.new(x0 + s * 1.1, BELT_TOP + 3.2, beltZ + 4)
		)
	end

	local tm: Treadmill = {
		index = index,
		model = m,
		standPos = Vector3.new(x0, BELT_TOP, STAND_Z),
		trainee = nil,
	}
	local prompt = addPrompt(
		belt,
		"Train Wind Power",
		"Wind Treadmill",
		10,
		function(player: Player)
			startTraining(player, tm)
		end
	)
	prompt.Name = "TrainPrompt"

	m.Parent = parent
	return tm
end

local function buildTrainingDeck(root: Instance)
	local deck = folder(root, "WindTrainingDeck")
	local z0, z1 = 62, 88
	local zc = (z0 + z1) / 2
	newPart(
		deck,
		"DeckSkirt",
		Vector3.new(61, 1.6, z1 - z0 + 1),
		CFrame.new(0, TRAIN_DECK_TOP - 0.9, zc),
		C.woodDark,
		Enum.Material.Wood
	)
	newPart(
		deck,
		"TrainingDeck",
		Vector3.new(60, 1, z1 - z0),
		CFrame.new(0, TRAIN_DECK_TOP - 0.5, zc),
		C.woodLight,
		Enum.Material.WoodPlanks
	)

	-- Charming wooden banner arch facing the plaza.
	for _, s in { -1, 1 } do
		newPart(
			deck,
			"BannerPost",
			Vector3.new(1.2, 11, 1.2),
			CFrame.new(s * 11, TRAIN_DECK_TOP + 5.5, z0 + 0.6),
			C.woodDark,
			Enum.Material.Wood
		)
	end
	local bannerPos = Vector3.new(0, TRAIN_DECK_TOP + 9.6, z0 + 0.6)
	local banner = newPart(
		deck,
		"TrainingBanner",
		Vector3.new(23.4, 3.8, 0.5),
		CFrame.lookAt(bannerPos, bannerPos + Vector3.new(0, 0, -1)),
		rgb(60, 44, 32),
		Enum.Material.Wood
	)
	for _, face in { Enum.NormalId.Front, Enum.NormalId.Back } do
		plaqueText(banner, face, "WIND TRAINING DECK", "RUN TO FLY HIGHER!", C.cyan, C.gold)
	end

	-- Side & back railings, warm lanterns on the back corners.
	newPart(
		deck,
		"DeckRail",
		Vector3.new(60, 0.4, 0.4),
		CFrame.new(0, TRAIN_DECK_TOP + 2.6, z1 - 0.3),
		C.woodDark,
		Enum.Material.Wood
	)
	for _, s in { -1, 1 } do
		newPart(
			deck,
			"DeckRail",
			Vector3.new(0.4, 0.4, z1 - z0 - 1),
			CFrame.new(s * 29.7, TRAIN_DECK_TOP + 2.6, zc - 0.5),
			C.woodDark,
			Enum.Material.Wood
		)
		lanternPost(deck, "DeckLantern", Vector3.new(s * 29.7, TRAIN_DECK_TOP, z1 - 0.3), 6, true)
	end

	table.clear(treadmills)
	for i, x0 in TREADMILL_XS do
		table.insert(treadmills, buildTreadmill(deck, i, x0))
	end
end

-- ---------------------------------------------------------------------------
-- SE Sky Lighthouse (rocky headland + curved footbridge)
-- ---------------------------------------------------------------------------

local function buildLighthouse(root: Instance)
	local lh = model(nil, "SkyLighthouse")
	local center = polar(LIGHTHOUSE_ANGLE, LIGHTHOUSE_R, 0)
	local cx, cz = center.X, center.Z
	local groundY = 1.2

	cylinder(
		lh,
		"Headland",
		16,
		26,
		CFrame.new(cx, groundY - 0.4 - 8, cz),
		rgb(150, 140, 128),
		Enum.Material.Rock
	)
	cylinder(
		lh,
		"HeadlandTop",
		0.6,
		22,
		CFrame.new(cx, groundY - 0.3, cz),
		rgb(128, 190, 98),
		Enum.Material.Grass
	)
	boulder(
		lh,
		polar(LIGHTHOUSE_ANGLE + 7, LIGHTHOUSE_R + 9, groundY - 1),
		Vector3.new(5, 3, 4),
		301,
		C.stoneDark
	)
	boulder(
		lh,
		polar(LIGHTHOUSE_ANGLE - 6, LIGHTHOUSE_R + 10, groundY - 1.4),
		Vector3.new(4, 2.6, 3.6),
		302,
		C.stone
	)

	local towerBase = CFrame.lookAt(Vector3.new(cx, groundY, cz), Vector3.new(0, groundY, 0))
	local scultaTower = tryCloneScultaProp("SkyLighthouse", towerBase, lh)
	local beaconY: number
	if scultaTower then
		local topY: number
		if scultaTower:IsA("Model") then
			local cf, size = scultaTower:GetBoundingBox()
			topY = cf.Position.Y + size.Y / 2
		elseif scultaTower:IsA("BasePart") then
			topY = scultaTower.Position.Y + scultaTower.Size.Y / 2
		else
			topY = groundY + 30
		end
		beaconY = topY + 2.5
	else
		local y = groundY
		for i = 1, 4 do
			cylinder(
				lh,
				"TowerBand",
				6,
				10.6 - i * 0.6,
				CFrame.new(cx, y + 3, cz),
				if i % 2 == 1 then C.red else C.white,
				Enum.Material.SmoothPlastic
			)
			y += 6
		end
		newPart(
			lh,
			"Door",
			Vector3.new(2.4, 4, 0.6),
			towerBase * CFrame.new(0, 2, -4.9),
			C.woodDark,
			Enum.Material.Wood
		)
		cylinder(
			lh,
			"Gallery",
			0.8,
			11,
			CFrame.new(cx, y + 0.4, cz),
			rgb(60, 60, 70),
			Enum.Material.Metal
		)
		cylinder(
			lh,
			"GalleryRail",
			1.4,
			11,
			CFrame.new(cx, y + 1.5, cz),
			rgb(220, 236, 255),
			Enum.Material.Glass,
			{ transparency = 0.6 }
		)
		cylinder(lh, "Roof", 1, 7, CFrame.new(cx, y + 5.6, cz), C.red, Enum.Material.SmoothPlastic)
		cylinder(
			lh,
			"RoofMid",
			1.2,
			4.4,
			CFrame.new(cx, y + 6.7, cz),
			C.red,
			Enum.Material.SmoothPlastic
		)
		ball(lh, "Finial", 1.2, Vector3.new(cx, y + 7.8, cz), C.gold, Enum.Material.Metal)
		beaconY = y + 3
	end

	-- LighthouseBeacon (client sweeps it by SpinSpeed) — kept even when the Sculta tower lacks one.
	if not (scultaTower and scultaTower:FindFirstChild("LighthouseBeacon", true)) then
		local beacon = cylinder(
			lh,
			"LighthouseBeacon",
			4.4,
			6,
			CFrame.new(cx, beaconY, cz),
			rgb(255, 238, 176),
			Enum.Material.Glass,
			{ transparency = 0.45, canCollide = false }
		)
		beacon:SetAttribute("SpinSpeed", 0.6)
		local core = ball(
			lh,
			"BeaconCore",
			2.6,
			Vector3.new(cx, beaconY, cz),
			C.gold,
			Enum.Material.Neon,
			{ canCollide = false, castShadow = false }
		)
		addLight(core, rgb(255, 226, 150), 40, 3)
	end

	-- Curved, gently humped wooden footbridge from the lawn edge to the headland.
	local bridge = model(lh, "Footbridge")
	local segments = 5
	local points: { Vector3 } = {}
	for k = 0, segments do
		local t = k / segments
		table.insert(
			points,
			polar(
				LIGHTHOUSE_ANGLE + 4 * math.sin(t * math.pi),
				GRASS_R - 4 + (LIGHTHOUSE_R - 11 - (GRASS_R - 4)) * t,
				GRASS_TOP + (groundY - GRASS_TOP) * t + 1.4 * math.sin(t * math.pi)
			)
		)
	end
	for k = 1, segments do
		plank(
			bridge,
			"BridgePlank",
			points[k],
			points[k + 1],
			4.2,
			0.4,
			C.wood,
			Enum.Material.WoodPlanks
		)
	end
	local railPosts: { [number]: { Part } } = { {}, {} }
	for i, idx in { 1, segments + 1 } do
		local p = points[idx]
		local nb = if idx == 1 then points[2] else points[segments]
		local side = (nb - p).Unit:Cross(Vector3.yAxis).Unit
		for _, s in { -1, 1 } do
			table.insert(
				railPosts[i],
				newPart(
					bridge,
					"BridgePost",
					Vector3.new(0.6, 3.2, 0.6),
					CFrame.new(p + side * (s * 2.3) + Vector3.new(0, 1.6, 0)),
					C.woodDark,
					Enum.Material.Wood
				)
			)
		end
	end
	for s = 1, 2 do
		stringBeam(bridge, railPosts[1][s], railPosts[2][s], -1.2, C.rope, 0.18, false)
	end

	lh.Parent = root
end

-- ---------------------------------------------------------------------------
-- SW harbor cove: gazebo / boathouse, curved fishing pier & moored Kite-Skiff
-- ---------------------------------------------------------------------------

local function buildCove(root: Instance)
	local cove = model(nil, "HarborCove")

	-- Cozy timber harbor gazebo overlooking the cove.
	local gz = model(cove, "HarborGazebo")
	local gp = polar(COVE_ANGLE, 94, GRASS_TOP)
	cylinder(
		gz,
		"GazeboFloor",
		0.6,
		11,
		CFrame.new(gp + Vector3.new(0, 0.3, 0)),
		C.woodLight,
		Enum.Material.WoodPlanks
	)
	for k = 0, 3 do
		local a = math.rad(45 + k * 90)
		newPart(
			gz,
			"GazeboPost",
			Vector3.new(0.7, 6, 0.7),
			CFrame.new(gp + Vector3.new(math.cos(a) * 4.4, 3.6, math.sin(a) * 4.4)),
			C.woodDark,
			Enum.Material.Wood
		)
	end
	cylinder(
		gz,
		"GazeboRoof",
		0.8,
		12.4,
		CFrame.new(gp + Vector3.new(0, 7, 0)),
		rgb(204, 84, 66),
		Enum.Material.ClayRoofTiles
	)
	cylinder(
		gz,
		"GazeboRoofMid",
		0.8,
		8,
		CFrame.new(gp + Vector3.new(0, 7.8, 0)),
		rgb(204, 84, 66),
		Enum.Material.ClayRoofTiles
	)
	cylinder(
		gz,
		"GazeboRoofTop",
		0.8,
		4,
		CFrame.new(gp + Vector3.new(0, 8.6, 0)),
		rgb(204, 84, 66),
		Enum.Material.ClayRoofTiles
	)
	ball(gz, "GazeboFinial", 1, gp + Vector3.new(0, 9.4, 0), C.gold, Enum.Material.Metal)
	local lamp = newPart(
		gz,
		"GazeboLantern",
		Vector3.new(1.1, 1.3, 1.1),
		CFrame.new(gp + Vector3.new(0, 5.6, 0)),
		C.lantern,
		Enum.Material.Neon,
		{ castShadow = false, canCollide = false }
	)
	addLight(lamp, C.lantern, 18, 1.4)

	-- Curved timber fishing pier out over the beach into the bay.
	local dock = model(cove, "FishingDock")
	local deckY = 0.2
	local pts: { Vector3 } = {}
	for k = 0, 4 do
		local t = k / 4
		table.insert(pts, polar(COVE_ANGLE + 6 * t * t, GRASS_R - 2 + 40 * t, deckY))
	end
	for k = 1, 4 do
		plank(dock, "DockDeck", pts[k], pts[k + 1], 5, 0.5, C.wood, Enum.Material.WoodPlanks)
	end
	for k = 3, 5 do
		local p = pts[k]
		local dir = (pts[k] - pts[k - 1]).Unit
		local side = dir:Cross(Vector3.yAxis).Unit
		for _, s in { -1, 1 } do
			if k < 5 and s == 1 then
				continue
			end
			cylinder(
				dock,
				"Piling",
				13,
				0.9,
				CFrame.new(p + side * (s * 2.3) - Vector3.new(0, 6.6, 0)),
				C.woodDark,
				Enum.Material.Wood
			)
		end
	end
	local tip = pts[5]
	local tipDir = (pts[5] - pts[4]).Unit
	local tipSide = tipDir:Cross(Vector3.yAxis).Unit
	lanternPost(dock, "DockEnd", tip - tipSide * 1.8 - tipDir * 1, 5, true)
	barrel(dock, tip + tipSide * 1.4 - tipDir * 4)

	-- Moored Kite-Skiff bobbing beside the pier end (client bobs it via BobAmplitude).
	local skiff = model(nil, "KiteSkiff")
	skiff:SetAttribute("BobAmplitude", 0.35)
	local hullPos = tip
		+ tipSide * 5.2
		- tipDir * 3
		+ Vector3.new(0, WorldLayout.LOBBY_WATER_Y + 0.4 - deckY, 0)
	local hcf = CFrame.lookAt(hullPos, hullPos + tipDir)
	local hull = newPart(
		skiff,
		"Hull",
		Vector3.new(4.6, 1.6, 10),
		hcf,
		rgb(150, 96, 60),
		Enum.Material.WoodPlanks
	)
	skiff.PrimaryPart = hull
	wedge(
		skiff,
		"Bow",
		Vector3.new(4.6, 1.6, 3),
		hcf * CFrame.new(0, 0, -6.5),
		rgb(150, 96, 60),
		Enum.Material.WoodPlanks
	)
	for _, s in { -1, 1 } do
		newPart(
			skiff,
			"Gunwale",
			Vector3.new(0.4, 0.4, 10),
			hcf * CFrame.new(s * 2.3, 1, 0),
			C.white,
			Enum.Material.Wood
		)
	end
	newPart(
		skiff,
		"Seat",
		Vector3.new(4, 0.3, 1),
		hcf * CFrame.new(0, 0.7, 2),
		C.woodLight,
		Enum.Material.Wood
	)
	newPart(
		skiff,
		"Mast",
		Vector3.new(0.45, 8, 0.45),
		hcf * CFrame.new(0, 4.8, -1.5),
		C.woodDark,
		Enum.Material.Wood
	)
	newPart(
		skiff,
		"KiteSail",
		Vector3.new(4.2, 4.2, 0.15),
		hcf * CFrame.new(0, 6, -1.7) * CFrame.Angles(0, 0, math.rad(45)),
		PENNANT_COLORS[4],
		Enum.Material.Fabric,
		{ canCollide = false }
	)
	skiff.Parent = dock

	cove.Parent = root
end

-- ---------------------------------------------------------------------------
-- Floating World Sky Launch Islands (Worlds 2..5) — no hovering name signs
-- ---------------------------------------------------------------------------

local function buildWorldIsland(parent: Instance, worldIndex: number)
	local isl = WorldLayout.getWorldIsland(worldIndex)
	local theme = THEMES[worldIndex] or THEMES[1]
	local accent = rgbArr(isl.accentColor)
	local deckTop = islandDeckTop(worldIndex)
	local center = Vector3.new(isl.deckX, deckTop, isl.deckZ)
	local function at(x: number, y: number, z: number): CFrame
		return CFrame.new(center + Vector3.new(x, y, z))
	end

	local m = model(nil, `World{worldIndex}_{isl.id}`)
	m:SetAttribute("WorldIndex", worldIndex)
	pcall(function()
		m.ModelStreamingMode = Enum.ModelStreamingMode.Persistent
	end)

	-- Deck + tapered sky-rock underside.
	local deck =
		newPart(m, "SkyDeck", Vector3.new(46, 2, 46), at(0, -1, 0), theme.top, theme.topMat)
	m.PrimaryPart = deck
	newPart(m, "DeckTrim", Vector3.new(47, 0.6, 47), at(0, -2.2, 0), theme.trim, theme.trimMat)
	local layers: { { number } } =
		{ { 40, 7, -5.8, 12 }, { 26, 10, -14, -14 }, { 11, 10, -23.5, 24 } }
	for i, l in layers do
		newPart(
			m,
			`Underside{i}`,
			Vector3.new(l[1], l[2], l[1]),
			at(0, l[3], 0) * CFrame.Angles(0, math.rad(l[4]), 0),
			theme.rock,
			theme.rockMat
		)
	end

	-- Perimeter safety railing on 4 lantern corner posts.
	local inset = 22
	for _, s in { -1, 1 } do
		newPart(
			m,
			"Rail",
			Vector3.new(44, 0.9, 0.4),
			at(0, 1.6, s * inset),
			theme.trim,
			theme.trimMat
		)
		newPart(
			m,
			"Rail",
			Vector3.new(0.4, 0.9, 44),
			at(s * inset, 1.6, 0),
			theme.trim,
			theme.trimMat
		)
	end
	for _, cx in { -inset, inset } do
		for _, cz in { -inset, inset } do
			newPart(
				m,
				"LanternPost",
				Vector3.new(0.9, 5, 0.9),
				at(cx, 2.5, cz),
				theme.pillar,
				theme.pillarMat
			)
			local lamp = newPart(
				m,
				"Lantern",
				Vector3.new(1.2, 1.4, 1.2),
				at(cx, 5.7, cz),
				accent,
				Enum.Material.Neon,
				{ castShadow = false }
			)
			if cz < 0 then
				addLight(lamp, accent, 16, 1.2)
			end
		end
	end

	-- Central Kite Launch Pad.
	local padPos = center + Vector3.new(0, 1, 0)
	local pad = cylinder(m, "SkyLaunchPad", 1, 8, at(0, 0.5, 0), C.stoneLight, Enum.Material.Marble)
	pad:SetAttribute("WorldIndex", worldIndex)
	cylinder(
		m,
		"SkyLaunchGlow",
		0.1,
		6,
		at(0, 1.05, 0),
		accent,
		Enum.Material.Neon,
		{ canCollide = false, castShadow = false }
	)
	addPrompt(
		pad,
		"Fly Kite (Boost!)",
		`{isl.name} +{isl.altitude}m Start`,
		12,
		function(player: Player)
			tryLaunch(player, worldIndex, padPos)
		end
	)

	-- Return-to-Lobby portal on the south edge (label carved on the arch, facing the deck).
	local rp = center + Vector3.new(0, 0, 18)
	local rbase = CFrame.lookAt(rp, rp + Vector3.new(0, 0, -1))
	for _, side in { -1, 1 } do
		newPart(
			m,
			"ReturnPillar",
			Vector3.new(1.6, 9, 1.6),
			rbase * CFrame.new(side * 4.6, 4.5, 0),
			theme.pillar,
			theme.pillarMat
		)
	end
	local harbor = rgb(255, 196, 92)
	local returnArch = newPart(
		m,
		"ReturnArch",
		Vector3.new(11, 1.8, 2),
		rbase * CFrame.new(0, 9.9, 0),
		theme.trim,
		theme.trimMat
	)
	plaqueText(returnArch, Enum.NormalId.Front, "RETURN TO LOBBY", "SKY HARBOR", harbor)
	local returnVortex = newPart(
		m,
		"ReturnPortal",
		Vector3.new(0.5, 7.6, 7.6),
		rbase * CFrame.new(0, 5, 0) * CFrame.Angles(0, math.pi / 2, 0),
		harbor,
		Enum.Material.Neon,
		{
			shape = Enum.PartType.Cylinder,
			transparency = 0.35,
			canCollide = false,
			castShadow = false,
		}
	)
	returnVortex:SetAttribute("WorldIndex", 1)
	addLight(returnVortex, harbor, 14, 1.2)
	addPrompt(returnVortex, "Return to Lobby", isl.name, 8, function(player: Player)
		LobbySystem.teleportToWorld(player, 1)
	end)

	-- Light biome decor (kept clear of the launch lane to the north).
	if worldIndex == 2 then
		local wx, wz = -15, -11
		newPart(
			m,
			"WindmillTower",
			Vector3.new(1.6, 11, 1.6),
			at(wx, 5.5, wz),
			C.woodLight,
			Enum.Material.Wood
		)
		local hubCf = at(wx, 11, wz - 1.1)
		newPart(m, "WindmillHub", Vector3.new(1.2, 1.2, 0.8), hubCf, C.red, Enum.Material.Wood)
		for b = 0, 1 do
			newPart(
				m,
				"WindmillBlade",
				Vector3.new(0.3, 12, 1.3),
				hubCf * CFrame.Angles(0, 0, math.rad(b * 90 + 20)) * CFrame.new(0, 0, -0.3),
				C.white,
				Enum.Material.Fabric,
				{ canCollide = false }
			)
		end
	elseif worldIndex == 3 then
		for _, cx in { -15, 15 } do
			cylinder(m, "MarbleColumn", 9, 2.2, at(cx, 4.5, 12), theme.pillar, Enum.Material.Marble)
		end
		for k, a in { 0.6, 3.4 } do
			ball(
				m,
				"CloudPuff",
				10 + k * 3,
				center + Vector3.new(math.cos(a) * 24, -6 - k * 2, math.sin(a) * 24),
				C.white,
				nil,
				{ transparency = 0.15, canCollide = false, castShadow = false }
			)
		end
	elseif worldIndex == 4 then
		for _, cx in { -16, 16 } do
			newPart(
				m,
				"ObsidianPillar",
				Vector3.new(2, 7, 2),
				at(cx, 3.5, 14),
				theme.pillar,
				Enum.Material.Basalt
			)
		end
		for k, a in { 2.6, 5.6 } do
			local crystal = newPart(
				m,
				"StormCrystal",
				Vector3.new(1.2, 5, 1.2),
				at(math.cos(a) * 17, 2.2, math.sin(a) * 17)
					* CFrame.Angles(math.rad(14), a, math.rad(18)),
				theme.trim,
				Enum.Material.Neon,
				{ castShadow = false }
			)
			if k == 1 then
				addLight(crystal, theme.trim, 14, 1.4)
			end
		end
	elseif worldIndex == 5 then
		for _, cx in { -14, 14 } do
			newPart(
				m,
				"Amethyst",
				Vector3.new(1.6, 5, 1.6),
				at(cx, 2.5, 14) * CFrame.Angles(math.rad(10), math.rad(30), math.rad(-12)),
				theme.pillar,
				Enum.Material.Glass,
				{ transparency = 0.2 }
			)
			newPart(
				m,
				"StarlightArc",
				Vector3.new(0.9, 0.9, 12),
				at(cx * 1.15, 4, -4) * CFrame.Angles(math.rad(70), 0, 0),
				if cx < 0 then rgb(255, 140, 230) else rgb(130, 252, 255),
				Enum.Material.Neon,
				{ canCollide = false, castShadow = false }
			)
		end
	end

	m.Parent = parent
end

-- ---------------------------------------------------------------------------
-- Fall recovery
-- ---------------------------------------------------------------------------

local function fallRecoveryTick()
	for player, data in PenSystem.getAllPlayerData() do
		if data.isFlying then
			continue
		end
		local hrp = getRootPart(player)
		if not hrp then
			continue
		end
		if recovering[player] then
			continue
		end
		local y = hrp.Position.Y
		local world = data.currentWorld
		local fellOffIsland = world >= 2 and y < islandDeckTop(world) - 30
		local fellInBay = world <= 1 and y < WorldLayout.LOBBY_WATER_Y - 3
		if fellOffIsland or fellInBay then
			recovering[player] = true
			task.spawn(function()
				if teleportCharacter(player, arrivalCFrame(world)) then
					if fellOffIsland then
						notify(
							player,
							6,
							"CAUGHT BY THE WIND!",
							"Careful near the edge of the sky island",
							{ 120, 214, 255 }
						)
					else
						notify(player, 6, "SPLASH!", "Back to the Spawn Plaza", { 60, 212, 218 })
					end
				end
				recovering[player] = nil
			end)
		end
	end
end

-- ---------------------------------------------------------------------------
-- Lifecycle
-- ---------------------------------------------------------------------------

function LobbySystem.getRoot(): Folder?
	return lobbyRoot
end

function LobbySystem.init()
	cleanupLegacyLobby()

	local existing = workspace:FindFirstChild("LobbyWorld")
	if existing then
		existing:Destroy()
	end

	-- Built entirely off-tree (Parent = nil) with final CFrames, then parented once.
	local root = Instance.new("Folder")
	root.Name = "LobbyWorld"

	buildEnvironment(root)
	buildSpawnPlaza(root)
	buildLaunchPlaza(root)
	buildPens(root)
	buildPortalPier(root)
	buildTrainingDeck(root)
	buildLighthouse(root)
	buildCove(root)
	local islands = folder(root, "WorldIslands")
	for worldIndex = 2, #WorldLayout.WORLD_ISLANDS do
		buildWorldIsland(islands, worldIndex)
	end

	-- No hovering world names anywhere in the lobby (covers imported Sculta props too).
	local partCount = 0
	for _, desc in root:GetDescendants() do
		if desc:IsA("BillboardGui") then
			desc:Destroy()
		elseif desc:IsA("BasePart") then
			partCount += 1
		end
	end
	root:SetAttribute("PartCount", partCount)

	root.Parent = workspace
	lobbyRoot = root
	print(`[LobbySystem] LobbyWorld built atomically: {partCount} parts`)

	PenSystem.setPenViewHook(paintPens)
	PenSystem.broadcastPens()

	NetServer.RequestPortalTeleport.on(function(player: Player, payload: { worldIndex: number })
		LobbySystem.teleportToWorld(player, payload.worldIndex)
	end)

	Players.PlayerRemoving:Connect(function(player: Player)
		stopTraining(player)
		lastTeleport[player] = nil
		lastCollectTouch[player] = nil
		recovering[player] = nil
	end)
end

function LobbySystem.start()
	RunService.Heartbeat:Connect(function(dt: number)
		if next(training) == nil then
			return
		end
		local ok, err = pcall(function()
			trainingStep(dt)
		end)
		if not ok then
			warn(`[LobbySystem] training step failed: {err}`)
		end
	end)

	task.spawn(function()
		local sinceBoards = LEADERBOARD_INTERVAL
		while true do
			task.wait(FALL_CHECK_INTERVAL)
			local ok, err = pcall(function()
				fallRecoveryTick()
			end)
			if not ok then
				warn(`[LobbySystem] fall recovery failed: {err}`)
			end
			sinceBoards += FALL_CHECK_INTERVAL
			if sinceBoards >= LEADERBOARD_INTERVAL then
				sinceBoards = 0
				local okBoards, errBoards = pcall(function()
					refreshLeaderboards()
				end)
				if not okBoards then
					warn(`[LobbySystem] leaderboard refresh failed: {errBoards}`)
				end
			end
		end
	end)
end

return LobbySystem
