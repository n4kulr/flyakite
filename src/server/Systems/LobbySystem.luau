--!strict
-- Sky Harbor Lobby (workspace.LobbyWorld) — Studio-First Pre-Placed World + Runtime Binder.
--
-- 100% Sculta 3D assets cloned from ReplicatedStorage/Assets/Props/<PascalName>; zero
-- procedural Part-model builders. Engine primitives are limited strictly to invisible
-- SpawnLocation, Terrain bay water, ProximityPrompts, PointLights, SurfaceGuis, Beams,
-- and invisible trigger/anchor/guardrail collision boxes (per assets/3d/BRIEFS.md).
--
-- Two-phase architecture:
--   * assembleLobbyWorld(): clones all Sculta props into workspace.LobbyWorld with
--     ScultaPrebuilt = true, deterministic names, Role/WorldIndex/PenIndex attributes,
--     ModelStreamingMode.Persistent on World 2..5 islands, and Terrain bay water.
--   * bindLobbyWorld(root): idempotently attaches all live gameplay bindings (prompts,
--     collectors, leaderboards, pen signboards, treadmills, portals, lights, fall safety).
-- If workspace.LobbyWorld already exists with ScultaPrebuilt == true (placed in Studio
-- Edit Mode via scripts/studio-assemble-lobby.luau), init() binds directly without
-- destroying or respawning a single model.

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

local PRESERVED_NAMES: { [string]: boolean } = {
	Terrain = true,
	Camera = true,
	SkyIslands = true,
	WorldBackdrop = true,
	ClientSkyEntities = true,
	ClientLobbyEntities = true,
	LobbyWorld = true,
}

local LEGACY_NAMES: { [string]: boolean } = {
	Baseplate = true,
	RooftopPad = true,
	RooftopCity = true,
}

local REQUIRED_PROPS: { string } = {
	"HarborIsland",
	"SpawnPlazaDeck",
	"HarborCompassPad",
	"LaunchPedestal",
	"Leaderboard",
	"PathKit_Avenue",
	"PathKit_Spur",
	"PetYard",
	"PenGazeboGate",
	"PierSegment",
	"PierDeckIslet",
	"WorldPortalArch",
	"TrainingDeckPlatform",
	"WindTreadmill",
	"LighthouseHeadland",
	"Footbridge",
	"SkyLighthouse",
	"HarborGazebo",
	"KiteSkiff",
	"LanternPost",
	"Bollard",
	"Windsock",
	"KiteRack",
	"FestivalGarland_Short",
	"FestivalGarland_Long",
	"HarborDecor_TreeA",
	"HarborDecor_TreeB",
	"HarborDecor_FlowerPatch",
	"HarborDecor_Bench",
	"HarborDecor_Barrel",
	"HarborDecor_Crate",
	"HarborDecor_RopeCoil",
	"RockKit_A",
	"RockKit_B",
	"RockKit_C",
	"BreezeIsland",
	"CloudIsland",
	"StormIsland",
	"AuroraIsland",
}

local WORLD_ISLAND_PROPS: { [number]: string } = {
	[2] = "BreezeIsland",
	[3] = "CloudIsland",
	[4] = "StormIsland",
	[5] = "AuroraIsland",
}

local WORLD_ISLAND_NAMES: { [number]: string } = {
	[2] = "World2_Breeze",
	[3] = "World3_Cloud",
	[4] = "World4_Storm",
	[5] = "World5_Aurora",
}

-- HarborIsland terrace heights & radii (authored in assets/3d/props/harbor_island.sculta)
local BEACH_TOP = -1.2
local CLIFF_TOP = 0.0
local GRASS_TOP = 0.8
local GRASS_R = 104
local CLIFF_R = 110
local RING_TOP = 1.1
local INNER_TOP = 1.2
local PATH_TOP = 1.3
local PIER_TOP = 1.5
local TRAIN_DECK_TOP = 1.5

-- North Portal Pier (World 2..5 portals arranged symmetrically around the round islet deck)
local PORTAL_DECK_CENTER = Vector3.new(0, PIER_TOP, WorldLayout.LOBBY_PORTAL_PLAZA_Z)
local PORTAL_RING_R = 20.5
local PORTAL_ANGLES: { [number]: number } = {
	[2] = -66,
	[3] = -22,
	[4] = 22,
	[5] = 66,
}

-- South Wind Training Deck
local TRAIN_DECK_Z = 75
local TREADMILL_XS: { number } = { -21, -7, 7, 21 }
local TREADMILL_Z = 75
local TRAIN_TICK = 0.65
local TRAIN_MAX_DRIFT = 3.5
local TRAIN_JUMP_EXIT = 1.6
local TRAIN_SNAP_GRACE = 0.5

-- Coastal landmarks (polar degrees: 0 = +X east, 90 = +Z south, 270 = -Z north)
local LIGHTHOUSE_ANGLE = 33
local LIGHTHOUSE_R = 126
local LIGHTHOUSE_GROUND_Y = 1.2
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
	gold = rgb(255, 204, 84),
	lantern = rgb(255, 202, 116),
	beacon = rgb(255, 226, 150),
	harbor = rgb(255, 196, 92),
	water = rgb(52, 206, 214),
	white = rgb(250, 250, 246),
	ink = rgb(44, 30, 22),
	emerald = rgb(54, 224, 124),
	cyan = rgb(96, 226, 255),
	altBlue = rgb(120, 214, 255),
	cream = rgb(255, 246, 222),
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

-- Non-walkable spanning meshes on World 2..5 islands (prevent convex hulls from blocking the deck).
local ISLAND_WALKABLE_PARTS: { [string]: boolean } = {
	deck = true,
	rim = true,
	launch_pad = true,
	glow_pad = true,
	rock_upper = true,
	rock_lower = true,
	rock_white = true,
	rock_pale = true,
	rock_basalt = true,
	rock_slate = true,
}

-- Non-walkable spanning meshes on PetYard (prevent fence/sign-frame hulls from blocking entry).
local PET_YARD_NON_COLLIDE: { [string]: boolean } = {
	fence = true,
	fence_posts = true,
	sign_frame = true,
	sign = true,
	shelter = true,
	shelter_roof = true,
	cushion = true,
	bowls = true,
}

type PenRefs = {
	model: PVInstance,
	floor: BasePart,
	titleLabels: { TextLabel },
	collectorLabels: { TextLabel },
}

type BoardRefs = {
	rows: { TextLabel },
}

type Treadmill = {
	index: number,
	model: PVInstance,
	standPos: Vector3,
	faceDir: Vector3,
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
local boundConns: { RBXScriptConnection } = {}
local lobbyRoot: Folder? = nil
local hooksConnected = false

-- ---------------------------------------------------------------------------
-- Spatial & instance helpers
-- ---------------------------------------------------------------------------

local function folder(parent: Instance, name: string): Folder
	local existing = parent:FindFirstChild(name)
	if existing and existing:IsA("Folder") then
		return existing
	end
	local f = Instance.new("Folder")
	f.Name = name
	f.Parent = parent
	return f
end

-- Polar helper: angle in degrees (0 = +X, 90 = +Z/south, 270 = -Z/north).
local function polar(angleDeg: number, radius: number, y: number): Vector3
	local a = math.rad(angleDeg)
	return Vector3.new(math.cos(a) * radius, y, math.sin(a) * radius)
end

local function nearAngle(a: number, b: number, tolerance: number): boolean
	local d = math.abs(((a - b + 180) % 360) - 180)
	return d < tolerance
end

local function markRuntime(inst: Instance): Instance
	inst:SetAttribute("LobbyRuntimeBound", true)
	return inst
end

local function findPart(root: Instance, ...: string): BasePart?
	local names = { ... }
	for _, targetName in names do
		local found = root:FindFirstChild(targetName, true)
		if found and found:IsA("BasePart") then
			return found
		end
	end
	return nil
end

local function findAnyPart(root: Instance): BasePart?
	if root:IsA("BasePart") then
		return root
	elseif root:IsA("Model") and root.PrimaryPart then
		return root.PrimaryPart
	end
	return root:FindFirstChildWhichIsA("BasePart", true)
end

local function setAllNonCollide(inst: Instance)
	if inst:IsA("BasePart") then
		inst.CanCollide = false
		inst.CanTouch = false
	end
	for _, desc in inst:GetDescendants() do
		if desc:IsA("BasePart") then
			desc.CanCollide = false
			desc.CanTouch = false
		end
	end
end

local function setNamedNonCollide(inst: Instance, names: { [string]: boolean })
	for _, desc in inst:GetDescendants() do
		if desc:IsA("BasePart") and names[desc.Name] then
			desc.CanCollide = false
		end
	end
end

local function tintPart(root: Instance, partName: string, color: Color3)
	local part = findPart(root, partName)
	if part then
		part.Color = color
	end
end

-- Engine primitive helper: strictly for invisible anchors, hitboxes, and guardrails.
local function makeInvisibleBox(
	parent: Instance,
	name: string,
	size: Vector3,
	cf: CFrame,
	canCollide: boolean
): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.Size = size
	p.CFrame = cf
	p.Transparency = 1
	p.CanCollide = canCollide
	p.CanTouch = false
	p.CanQuery = false
	p.CastShadow = false
	p.Parent = parent
	return p
end

local function ensureLobbySpawn(parent: Instance): SpawnLocation
	local existing = parent:FindFirstChild("LobbySpawn")
	local spawn: SpawnLocation
	if existing and existing:IsA("SpawnLocation") then
		spawn = existing
	else
		spawn = Instance.new("SpawnLocation")
		spawn.Name = "LobbySpawn"
		spawn.Parent = parent
	end
	local s = WorldLayout.LOBBY_SPAWN
	spawn.Anchored = true
	spawn.Size = Vector3.new(8, 0.4, 8)
	spawn.CFrame = CFrame.new(s.x, 1.6, s.z) -- top at 1.8 flush with SpawnPlazaDeck, faces North (-Z)
	spawn.Transparency = 1
	spawn.CanCollide = false
	spawn.CanTouch = false
	spawn.CastShadow = false
	spawn.Neutral = true
	spawn.Duration = 0
	spawn.AllowTeamChangeOnTouch = false
	spawn.Enabled = true
	for _, child in spawn:GetChildren() do
		if child:IsA("Decal") then
			child:Destroy()
		end
	end
	return spawn
end

-- ---------------------------------------------------------------------------
-- Sculta asset lookup & cloning (fails loudly on missing assets)
-- ---------------------------------------------------------------------------

local function getPropsFolder(): Folder
	local assets = ReplicatedStorage:FindFirstChild("Assets")
	local props = if assets then assets:FindFirstChild("Props") else nil
	if not props or not props:IsA("Folder") then
		error("[LobbySystem] Missing Sculta asset folder: ReplicatedStorage/Assets/Props")
	end
	return props
end

local function validateRequiredProps(): Folder
	local props = getPropsFolder()
	local missing: { string } = {}
	for _, name in REQUIRED_PROPS do
		local tmpl = props:FindFirstChild(name)
		if not tmpl or not tmpl:IsA("PVInstance") then
			table.insert(missing, name)
		end
	end
	if #missing > 0 then
		local first = missing[1]
		local extra = if #missing > 1
			then ` (+{#missing - 1} more: {table.concat(missing, ", ")})`
			else ""
		error(`[LobbySystem] Missing Sculta asset: ReplicatedStorage/Assets/Props/{first}{extra}`)
	end
	return props
end

local function cloneScultaProp(
	props: Folder,
	assetName: string,
	targetCf: CFrame,
	parent: Instance,
	instanceName: string?
): PVInstance
	local template = props:FindFirstChild(assetName)
	if not template or not template:IsA("PVInstance") then
		error(`[LobbySystem] Missing Sculta asset: ReplicatedStorage/Assets/Props/{assetName}`)
	end
	local clone = template:Clone() :: PVInstance
	if instanceName then
		clone.Name = instanceName
	end
	if clone:IsA("BasePart") then
		clone.Anchored = true
	end
	for _, desc in clone:GetDescendants() do
		if desc:IsA("BasePart") then
			desc.Anchored = true
		elseif desc:IsA("BillboardGui") then
			desc:Destroy()
		end
	end
	clone:PivotTo(targetCf)
	clone.Parent = parent
	return clone
end

local function fillBayWater()
	local terrain = workspace.Terrain
	local waterY = WorldLayout.LOBBY_WATER_Y
	terrain.WaterColor = C.water
	terrain.WaterTransparency = 0.25
	terrain.WaterWaveSize = 0.08
	terrain.WaterWaveSpeed = 8
	terrain.WaterReflectance = 0.35
	-- Slab top sits exactly at waterY (-5), bottom at -21 (covers bay + reef shelf at -6.4).
	terrain:FillBlock(
		CFrame.new(0, waterY - 8, 0),
		Vector3.new(2600, 16, 2600),
		Enum.Material.Water
	)
end

-- ---------------------------------------------------------------------------
-- Runtime UI, light, beam & prompt helpers
-- ---------------------------------------------------------------------------

local function addLight(p: BasePart, color: Color3, range: number, brightness: number): PointLight
	local light = Instance.new("PointLight")
	light.Color = color
	light.Range = range
	light.Brightness = brightness
	light.Shadows = false
	markRuntime(light)
	light.Parent = p
	return light
end

local function surfaceGui(p: BasePart, face: Enum.NormalId, pixelsPerStud: number?): SurfaceGui
	local g = Instance.new("SurfaceGui")
	g.Face = face
	g.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	g.PixelsPerStud = pixelsPerStud or 50
	g.LightInfluence = 0
	g.ClipsDescendants = true
	g.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	markRuntime(g)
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

local function windStreak(
	parent: Instance,
	fromPart: BasePart,
	from: Vector3,
	toPart: BasePart,
	to: Vector3
)
	local a0 = Instance.new("Attachment")
	a0.Name = "StreakFrom"
	markRuntime(a0)
	a0.Parent = fromPart
	a0.WorldPosition = from

	local a1 = Instance.new("Attachment")
	a1.Name = "StreakTo"
	markRuntime(a1)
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
	markRuntime(beam)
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
	onTriggered: (player: Player) -> (),
	promptName: string?
): ProximityPrompt
	-- Remove any duplicate prompt already on this host so re-binding is idempotent.
	for _, child in parent:GetChildren() do
		if child:IsA("ProximityPrompt") then
			child:Destroy()
		end
	end
	local pp = Instance.new("ProximityPrompt")
	if promptName then
		pp.Name = promptName
	end
	pp.ActionText = actionText
	pp.ObjectText = objectText
	pp.KeyboardKeyCode = Enum.KeyCode.E
	pp.HoldDuration = 0
	pp.MaxActivationDistance = maxDistance
	pp.RequiresLineOfSight = false
	markRuntime(pp)
	pp.Parent = parent
	table.insert(
		boundConns,
		pp.Triggered:Connect(function(player: Player)
			local ok, err = pcall(function()
				onTriggered(player)
			end)
			if not ok then
				warn(`[LobbySystem] prompt '{actionText}' failed: {err}`)
			end
		end)
	)
	return pp
end

local function clearSurfaceGuis(part: BasePart)
	for _, child in part:GetChildren() do
		if child:IsA("SurfaceGui") then
			child:Destroy()
		end
	end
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

	local standRoot = tm.standPos + Vector3.new(0, humanoid.HipHeight + root.Size.Y / 2, 0)
	local faceCf = CFrame.lookAt(standRoot, standRoot + tm.faceDir)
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
-- Teleports, launches, leaderboards & pens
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
-- Decision B legacy cleanup (strictly preserves LobbyWorld / WorldBackdrop / SkyIslands)
-- ---------------------------------------------------------------------------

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
		if LEGACY_NAMES[child.Name] or child:IsA("SpawnLocation") then
			local ok = pcall(function()
				child.Parent = backup
			end)
			if ok then
				moved += 1
			end
		end
	end

	local existingLobby = workspace:FindFirstChild("LobbyWorld")
	for _, desc in workspace:GetDescendants() do
		if desc:IsA("SpawnLocation") then
			if not (existingLobby and desc:IsDescendantOf(existingLobby)) then
				desc.Enabled = false
			end
		end
	end

	if moved > 0 then
		print(
			`[LobbySystem] moved {moved} legacy workspace objects to ServerStorage._LegacyLobbyBackup`
		)
	end
end

-- ---------------------------------------------------------------------------
-- Phase 1: Assemble Sculta LobbyWorld (Studio Edit Mode or first-run fallback)
-- ---------------------------------------------------------------------------

local function placeGarland(
	props: Folder,
	parent: Instance,
	assetName: string,
	posA: Vector3,
	posB: Vector3
)
	local flat = Vector3.new(posB.X - posA.X, 0, posB.Z - posA.Z)
	local rightAxis = if flat.Magnitude > 0.01 then flat.Unit else Vector3.xAxis
	local cf = CFrame.fromMatrix(posA, rightAxis, Vector3.yAxis)
	local g = cloneScultaProp(props, assetName, cf, parent)
	setAllNonCollide(g)
end

local function placeLanternPost(
	props: Folder,
	parent: Instance,
	cf: CFrame,
	hasLight: boolean,
	name: string?
): PVInstance
	local post = cloneScultaProp(props, "LanternPost", cf, parent, name)
	post:SetAttribute("Role", "LanternPost")
	post:SetAttribute("HasLight", hasLight)
	return post
end

local function assembleEnvironment(props: Folder, root: Folder)
	local env = folder(root, "Environment")
	cloneScultaProp(props, "HarborIsland", CFrame.new(0, 0, 0), env, "HarborIsland")

	-- Radial cobblestone avenues (PathKit_Avenue: 10w x 20l, top pivot at z=0, long axis = Z)
	local walks = folder(env, "Walkways")
	for idx, z in { -26, -46, -66, -86 } do
		cloneScultaProp(
			props,
			"PathKit_Avenue",
			CFrame.new(0, PATH_TOP, z),
			walks,
			`AvenueNorth_{idx}`
		)
	end
	for idx, z in { 26, 53 } do
		cloneScultaProp(
			props,
			"PathKit_Avenue",
			CFrame.new(0, PATH_TOP, z),
			walks,
			`AvenueSouth_{idx}`
		)
	end
	for idx, x in { -26, -46, -66, -86 } do
		cloneScultaProp(
			props,
			"PathKit_Avenue",
			CFrame.new(x, PATH_TOP, 0) * CFrame.Angles(0, math.pi / 2, 0),
			walks,
			`AvenueWest_{idx}`
		)
	end
	for idx, x in { 26, 46, 66, 86 } do
		cloneScultaProp(
			props,
			"PathKit_Avenue",
			CFrame.new(x, PATH_TOP, 0) * CFrame.Angles(0, math.pi / 2, 0),
			walks,
			`AvenueEast_{idx}`
		)
	end

	-- Timber spurs (PathKit_Spur: 6w x 10l, top pivot at z=0) from Ring Boardwalk to each Pet Yard
	for i = 1, WorldLayout.PEN_COUNT do
		local px, _, pz = WorldLayout.getPenTransform(i)
		local dir = Vector3.new(px, 0, pz).Unit
		for segIdx, r in { 60.5, 66.0 } do
			local p = dir * r + Vector3.new(0, RING_TOP + 0.04, 0)
			cloneScultaProp(
				props,
				"PathKit_Spur",
				CFrame.lookAt(p, p + dir),
				walks,
				`PenSpur_{i}_{segIdx}`
			)
		end
	end

	-- North avenue 60-stud garland runs + E/W ring junction 24-stud garland runs
	local lights = folder(env, "Lighting")
	for _, s in { -1, 1 } do
		local zA, zB = -26, -86
		local pA = Vector3.new(s * 7.4, PATH_TOP, zA)
		local pB = Vector3.new(s * 7.4, PATH_TOP, zB)
		placeLanternPost(
			props,
			lights,
			CFrame.lookAt(pA, Vector3.new(0, PATH_TOP, zA)),
			true,
			`AvenueLantern_{if s < 0 then "W" else "E"}1`
		)
		placeLanternPost(
			props,
			lights,
			CFrame.lookAt(pB, Vector3.new(0, PATH_TOP, zB)),
			true,
			`AvenueLantern_{if s < 0 then "W" else "E"}2`
		)
		placeGarland(
			props,
			lights,
			"FestivalGarland_Long",
			pA + Vector3.new(0, 7.1, 0),
			pB + Vector3.new(0, 7.1, 0)
		)

		local jA = Vector3.new(s * 60, RING_TOP, -12)
		local jB = Vector3.new(s * 60, RING_TOP, 12)
		placeLanternPost(
			props,
			lights,
			CFrame.lookAt(jA, Vector3.new(s * 60, RING_TOP, 0)),
			true,
			`JunctionLantern_{if s < 0 then "W" else "E"}1`
		)
		placeLanternPost(
			props,
			lights,
			CFrame.lookAt(jB, Vector3.new(s * 60, RING_TOP, 0)),
			false,
			`JunctionLantern_{if s < 0 then "W" else "E"}2`
		)
		placeGarland(
			props,
			lights,
			"FestivalGarland_Short",
			jA + Vector3.new(0, 7.1, 0),
			jB + Vector3.new(0, 7.1, 0)
		)
	end

	-- Coastal cliff & beach rocks (RockKit_A/B/C)
	local decor = folder(env, "Decor")
	local rocks = folder(decor, "CliffRocks")
	for k = 0, 15 do
		local a = k * 22.5 + 11.25
		if
			nearAngle(a, 270, 7)
			or nearAngle(a, LIGHTHOUSE_ANGLE, 7)
			or nearAngle(a, COVE_ANGLE, 7)
		then
			continue
		end
		local pos = polar(
			a + WorldLayout.hashRange(k, 41, -3, 3),
			CLIFF_R - 1.5 + WorldLayout.hashRange(k, 43, -1, 1.5),
			CLIFF_TOP - 0.2
		)
		local yaw = WorldLayout.hashRange(k, 5, 0, math.pi * 2)
		local rockName = if k % 3 == 0 then "RockKit_B" else "RockKit_A"
		cloneScultaProp(props, rockName, CFrame.new(pos) * CFrame.Angles(0, yaw, 0), rocks)
	end
	for ci, a in { 205, 318, 102 } do
		local pos = polar(a, 114.5, BEACH_TOP + 0.1)
		local yaw = WorldLayout.hashRange(100 + ci, 5, 0, math.pi * 2)
		local cluster =
			cloneScultaProp(props, "RockKit_C", CFrame.new(pos) * CFrame.Angles(0, yaw, 0), rocks)
		local crack = findPart(cluster, "glow_crack")
		if crack then
			crack.Transparency = 1
			crack.CanCollide = false
		end
	end

	-- Coastal trees (HarborDecor_TreeA leaning palm & HarborDecor_TreeB fig)
	local innerTrees: { { number } } = { { -33, -32 }, { 33, -32 }, { -37, 27 }, { 37, 27 } }
	for i, t in innerTrees do
		local treeName = if i % 2 == 1 then "HarborDecor_TreeA" else "HarborDecor_TreeB"
		local yaw = WorldLayout.hashRange(i, 19, 0, math.pi * 2)
		cloneScultaProp(
			props,
			treeName,
			CFrame.new(t[1], INNER_TOP, t[2]) * CFrame.Angles(0, yaw, 0),
			decor
		)
	end
	for i, a in { 217, 255, 285, 323, 64, 116 } do
		local treeName = if i % 2 == 1 then "HarborDecor_TreeB" else "HarborDecor_TreeA"
		local yaw = WorldLayout.hashRange(i + 20, 23, 0, math.pi * 2)
		cloneScultaProp(
			props,
			treeName,
			CFrame.new(polar(a, 94 + (i % 2) * 3, GRASS_TOP)) * CFrame.Angles(0, yaw, 0),
			decor
		)
	end

	-- Flower patches
	local flowerSpots: { Vector3 } = {
		Vector3.new(-21, INNER_TOP, -21),
		Vector3.new(21, INNER_TOP, -21),
		Vector3.new(-21, INNER_TOP, 21),
		Vector3.new(21, INNER_TOP, 21),
		Vector3.new(-15, INNER_TOP, 44),
		Vector3.new(15, INNER_TOP, 44),
	}
	for i, p in flowerSpots do
		local yaw = WorldLayout.hashRange(i, 31, 0, math.pi * 2)
		local patch = cloneScultaProp(
			props,
			"HarborDecor_FlowerPatch",
			CFrame.new(p) * CFrame.Angles(0, yaw, 0),
			decor
		)
		setAllNonCollide(patch)
	end

	-- Seaside overlook benches (seat faces -Z locally)
	for _, s in { -1, 1 } do
		for _, dz in { -4.2, 4.2 } do
			cloneScultaProp(
				props,
				"HarborDecor_Bench",
				CFrame.new(s * 98, GRASS_TOP, dz) * CFrame.Angles(0, math.rad(s * -90), 0),
				decor
			)
		end
		-- Plaza benches facing Spawn Plaza center
		local bPos = Vector3.new(s * 14.5, INNER_TOP, 38)
		cloneScultaProp(
			props,
			"HarborDecor_Bench",
			CFrame.lookAt(bPos, Vector3.new(0, INNER_TOP, 38)),
			decor
		)
	end
end

local function assembleSpawnPlaza(props: Folder, root: Folder)
	local plaza = folder(root, "SpawnPlaza")
	local s = WorldLayout.LOBBY_SPAWN
	cloneScultaProp(
		props,
		"SpawnPlazaDeck",
		CFrame.new(s.x, INNER_TOP, s.z),
		plaza,
		"SpawnPlazaDeck"
	)
	ensureLobbySpawn(plaza)

	-- Twin festival leaderboards at (+-17, 1.2, 28) angled inward toward the Spawn Plaza
	local cashPos = Vector3.new(-17, INNER_TOP, 28)
	local cashBoardModel = cloneScultaProp(
		props,
		"Leaderboard",
		CFrame.lookAt(cashPos, Vector3.new(0, INNER_TOP, s.z)),
		plaza,
		"LeaderboardCash"
	)
	cashBoardModel:SetAttribute("Role", "LeaderboardCash")
	tintPart(cashBoardModel, "glow_crest", C.gold)

	local altPos = Vector3.new(17, INNER_TOP, 28)
	local altBoardModel = cloneScultaProp(
		props,
		"Leaderboard",
		CFrame.lookAt(altPos, Vector3.new(0, INNER_TOP, s.z)),
		plaza,
		"LeaderboardAlt"
	)
	altBoardModel:SetAttribute("Role", "LeaderboardAlt")
	tintPart(altBoardModel, "glow_crest", C.altBlue)
end

local function assembleLaunchPlaza(props: Folder, root: Folder)
	local plaza = folder(root, "LaunchPlaza")
	cloneScultaProp(props, "HarborCompassPad", CFrame.new(0, INNER_TOP, 0), plaza)

	-- LaunchPedestal walkable top sits 1.0 above pivot -> pivot at pad.y - 1.0 = 1.5
	local pad = WorldLayout.LOBBY_LAUNCH_PAD
	local pedestal = cloneScultaProp(
		props,
		"LaunchPedestal",
		CFrame.new(pad.x, pad.y - 1.0, pad.z),
		plaza,
		"LaunchPedestal"
	)
	pedestal:SetAttribute("Role", "LaunchPedestal")
	pedestal:SetAttribute("WorldIndex", 1)

	-- 8 carved stone bollards ringing the compass pad between avenue openings
	for k = 0, 7 do
		local a = 22.5 + k * 45
		local pos = polar(a, 11.5, INNER_TOP)
		cloneScultaProp(
			props,
			"Bollard",
			CFrame.new(pos) * CFrame.Angles(0, math.rad(-a), 0),
			plaza
		)
	end

	-- 4 corner lantern posts at r = 17.0 (chord = 24.04 studs -> exact 24-stud FestivalGarland_Short!)
	local postTops: { Vector3 } = {}
	for k = 0, 3 do
		local a = 45 + k * 90
		local pos = polar(a, 17.0, INNER_TOP)
		placeLanternPost(
			props,
			plaza,
			CFrame.lookAt(pos, Vector3.new(0, INNER_TOP, 0)),
			k % 2 == 0,
			`PlazaLantern_{k + 1}`
		)
		table.insert(postTops, pos + Vector3.new(0, 7.1, 0))
	end
	for k = 1, #postTops do
		local nextIdx = (k % #postTops) + 1
		placeGarland(props, plaza, "FestivalGarland_Short", postTops[k], postTops[nextIdx])
	end

	-- Windsock mast (SE of launch lane, sock pointing -Z downwind)
	cloneScultaProp(props, "Windsock", CFrame.new(11.5, INNER_TOP, 8.5), plaza, "Windsock")

	-- Twin Kite Racks + harbor clutter (barrels, crates, rope coils)
	local rackL = Vector3.new(-25, INNER_TOP, 10)
	cloneScultaProp(props, "KiteRack", CFrame.lookAt(rackL, rackL + Vector3.new(1, 0, 0)), plaza)
	local rackR = Vector3.new(25, INNER_TOP, 10)
	cloneScultaProp(props, "KiteRack", CFrame.lookAt(rackR, rackR + Vector3.new(-1, 0, 0)), plaza)

	cloneScultaProp(props, "HarborDecor_Barrel", CFrame.new(-26, INNER_TOP, 16), plaza)
	cloneScultaProp(
		props,
		"HarborDecor_Crate",
		CFrame.new(-23, INNER_TOP, 16.4) * CFrame.Angles(0, math.rad(14), 0),
		plaza
	)
	cloneScultaProp(
		props,
		"HarborDecor_Crate",
		CFrame.new(-23.2, INNER_TOP + 2.0, 16.2) * CFrame.Angles(0, math.rad(-20), 0),
		plaza
	)
	cloneScultaProp(props, "HarborDecor_RopeCoil", CFrame.new(-26.4, INNER_TOP, 4.6), plaza)
	cloneScultaProp(props, "HarborDecor_Barrel", CFrame.new(26, INNER_TOP, 16), plaza)
	cloneScultaProp(
		props,
		"HarborDecor_Crate",
		CFrame.new(23.4, INNER_TOP, 16.6) * CFrame.Angles(0, math.rad(-12), 0),
		plaza
	)
	cloneScultaProp(props, "HarborDecor_RopeCoil", CFrame.new(26.4, INNER_TOP, 4.6), plaza)
end

local function assemblePens(props: Folder, root: Folder)
	local pens = folder(root, "PetPens")
	local hx, hz = WorldLayout.PEN_YARD_HALF_X, WorldLayout.PEN_YARD_HALF_Z

	for i = 1, WorldLayout.PEN_COUNT do
		local x, y, z, yaw = WorldLayout.getPenTransform(i)
		-- Local +Z points inward toward the Compass Plaza: entrance & collector sit on +Z.
		local base = CFrame.new(x, y, z) * CFrame.Angles(0, yaw, 0)
		local yard = cloneScultaProp(props, "PetYard", base, pens, `PetYard_{i}`)
		yard:SetAttribute("Role", "PetYard")
		yard:SetAttribute("PenIndex", i)
		yard:SetAttribute("OwnerUserId", 0)
		tintPart(yard, "fence", PEN_PASTELS[i] or PEN_PASTELS[1])
		setNamedNonCollide(yard, PET_YARD_NON_COLLIDE)

		local floor = findPart(yard, "PenYardFloor", "yard_floor")
		if floor then
			floor.Name = "PenYardFloor"
			floor:SetAttribute("PenIndex", i)
			floor:SetAttribute("HalfX", hx)
			floor:SetAttribute("HalfZ", hz)
			floor:SetAttribute("YardTopY", y + 0.2)
			floor:SetAttribute("OwnerUserId", 0)
		end

		local gate = cloneScultaProp(
			props,
			"PenGazeboGate",
			base * CFrame.new(0, 0.2, 10.9),
			pens,
			`PenGazeboGate_{i}`
		)
		gate:SetAttribute("Role", "PenGazeboGate")
		gate:SetAttribute("PenIndex", i)
		setAllNonCollide(gate)
	end
end

local function configurePortalArch(arch: PVInstance, worldIndex: number, accent: Color3)
	tintPart(arch, "vortex_pane", accent)
	tintPart(arch, "keystone_gem", accent)
	tintPart(arch, "pillar_runes", accent)

	for _, desc in arch:GetDescendants() do
		if desc:IsA("BasePart") then
			if desc.Name == "vortex_pane" then
				desc.CanCollide = false
				desc.CastShadow = false
			elseif desc.Name == "vortex_ring" or desc.Name == "PortalSwirl" then
				desc.Name = "PortalSwirl"
				desc.CanCollide = false
				desc.CastShadow = false
				desc:SetAttribute("WorldIndex", worldIndex)
				desc:SetAttribute("SpinAxis", "Z")
			elseif desc.Name ~= "stone_plinth" then
				desc.CanCollide = false
			end
		end
	end
end

local function assemblePortalPier(props: Folder, root: Folder)
	local pier = folder(root, "PortalPier")
	pier:SetAttribute("PlazaZ", PORTAL_DECK_CENTER.Z)
	local c = PORTAL_DECK_CENTER

	-- Timber walkway segments bridging North Avenue (-96) to PierDeckIslet (south edge -119)
	for idx, z in { -100, -110.5, -121 } do
		cloneScultaProp(
			props,
			"PierSegment",
			CFrame.new(0, PIER_TOP, z),
			pier,
			`PortalPierSeg_{idx}`
		)
	end

	-- Pier lantern posts
	for i, z in { -96, -120 } do
		for _, s in { -1, 1 } do
			local p = Vector3.new(s * 6.4, PIER_TOP, z)
			placeLanternPost(
				props,
				pier,
				CFrame.lookAt(p, Vector3.new(0, PIER_TOP, z)),
				i == 2,
				`PierLantern_{i}_{if s < 0 then "W" else "E"}`
			)
		end
	end

	-- Round portal deck on a rocky islet
	cloneScultaProp(props, "PierDeckIslet", CFrame.new(c), pier, "PierDeckIslet")

	-- 4 World Portals (Worlds 2..5) facing the portal deck center
	local portals = folder(pier, "Portals")
	for worldIndex = 2, #WorldLayout.WORLD_ISLANDS do
		local angleDeg = PORTAL_ANGLES[worldIndex]
		if not angleDeg then
			continue
		end
		local isl = WorldLayout.getWorldIsland(worldIndex)
		local a = math.rad(angleDeg)
		local pos = Vector3.new(
			c.X + math.sin(a) * PORTAL_RING_R,
			PIER_TOP,
			c.Z - math.cos(a) * PORTAL_RING_R
		)
		local base = CFrame.lookAt(pos, Vector3.new(c.X, PIER_TOP, c.Z))
		local arch =
			cloneScultaProp(props, "WorldPortalArch", base, portals, `WorldPortal_{worldIndex}`)
		arch:SetAttribute("Role", "WorldPortal")
		arch:SetAttribute("WorldIndex", worldIndex)
		configurePortalArch(arch, worldIndex, rgbArr(isl.accentColor))
	end
end

local function assembleTrainingDeck(props: Folder, root: Folder)
	local deck = folder(root, "WindTrainingDeck")
	local platform = cloneScultaProp(
		props,
		"TrainingDeckPlatform",
		CFrame.new(0, TRAIN_DECK_TOP, TRAIN_DECK_Z),
		deck,
		"TrainingDeckPlatform"
	)
	platform:SetAttribute("Role", "TrainingDeck")
	setNamedNonCollide(platform, {
		arch = true,
		banner = true,
		arch_roof = true,
		glow_swirls = true,
	})

	for _, s in { -1, 1 } do
		local p = Vector3.new(s * 28.5, TRAIN_DECK_TOP, 86.5)
		placeLanternPost(
			props,
			deck,
			CFrame.lookAt(p, Vector3.new(0, TRAIN_DECK_TOP, TRAIN_DECK_Z)),
			true,
			`TrainingLantern_{if s < 0 then "W" else "E"}`
		)
	end

	for i, x0 in TREADMILL_XS do
		local tm = cloneScultaProp(
			props,
			"WindTreadmill",
			CFrame.new(x0, TRAIN_DECK_TOP, TREADMILL_Z),
			deck,
			`WindTreadmill_{i}`
		)
		tm:SetAttribute("Role", "WindTreadmill")
		tm:SetAttribute("TreadmillIndex", i)
		tm:SetAttribute("TraineeUserId", 0)
		tm:SetAttribute("Active", false)

		setNamedNonCollide(tm, {
			brass_hardware = true,
			belt_chevrons = true,
			turbine_blades = true,
			TreadmillFan = true,
			turbine_core_glow = true,
		})
		local fan = findPart(tm, "TreadmillFan", "turbine_blades")
		if fan then
			fan.Name = "TreadmillFan"
			fan:SetAttribute("SpinSpeed", 6.0)
			fan:SetAttribute("SpinAxis", "Z")
		end
	end
end

local function assembleLighthouse(props: Folder, root: Folder)
	local area = folder(root, "SkyLighthouseArea")
	local center = polar(LIGHTHOUSE_ANGLE, LIGHTHOUSE_R, 0)
	local cx, cz = center.X, center.Z

	cloneScultaProp(
		props,
		"LighthouseHeadland",
		CFrame.new(cx, LIGHTHOUSE_GROUND_Y, cz),
		area,
		"LighthouseHeadland"
	)

	-- Footbridge: pivot at lawn start, runs 15 along local +X rising +0.4 to headland top
	local bridgeStart = polar(LIGHTHOUSE_ANGLE, GRASS_R - 3, GRASS_TOP)
	local toHeadland = Vector3.new(cx - bridgeStart.X, 0, cz - bridgeStart.Z).Unit
	local bridgeCf = CFrame.fromMatrix(bridgeStart, toHeadland, Vector3.yAxis)
	local bridge = cloneScultaProp(props, "Footbridge", bridgeCf, area, "Footbridge")
	setNamedNonCollide(bridge, { posts = true, rails = true })

	-- SkyLighthouse: Front (-Z) faces straight toward island center & footbridge
	local towerCf = CFrame.lookAt(
		Vector3.new(cx, LIGHTHOUSE_GROUND_Y, cz),
		Vector3.new(0, LIGHTHOUSE_GROUND_Y, 0)
	)
	local tower = cloneScultaProp(props, "SkyLighthouse", towerCf, area, "SkyLighthouse")
	tower:SetAttribute("Role", "SkyLighthouse")
end

local function assembleCove(props: Folder, root: Folder)
	local cove = folder(root, "HarborCove")

	-- HarborGazebo overlooking the SW cove
	local gazeboPos = polar(COVE_ANGLE, 94, GRASS_TOP)
	local outTarget = polar(COVE_ANGLE, 130, GRASS_TOP)
	local gazebo = cloneScultaProp(
		props,
		"HarborGazebo",
		CFrame.lookAt(gazeboPos, outTarget),
		cove,
		"HarborGazebo"
	)
	gazebo:SetAttribute("Role", "HarborGazebo")
	setNamedNonCollide(gazebo, { frame = true, roof = true, finial = true, glow_lantern = true })

	-- Fishing dock built from PierSegment tiles heading out into the bay
	local outDir = Vector3.new(math.cos(math.rad(COVE_ANGLE)), 0, math.sin(math.rad(COVE_ANGLE)))
	local sideDir = outDir:Cross(Vector3.yAxis).Unit
	local dockY = 0.4
	for idx, r in { 106, 116.5, 127 } do
		local p = polar(COVE_ANGLE, r, dockY)
		cloneScultaProp(props, "PierSegment", CFrame.lookAt(p, p + outDir), cove, `CoveDock_{idx}`)
	end

	local tip = polar(COVE_ANGLE, 131, dockY)
	placeLanternPost(props, cove, CFrame.lookAt(tip - sideDir * 4.4, tip), true, "CoveDockLantern")
	cloneScultaProp(props, "HarborDecor_Barrel", CFrame.new(tip + sideDir * 3.8 - outDir * 3), cove)
	cloneScultaProp(
		props,
		"HarborDecor_RopeCoil",
		CFrame.new(tip + sideDir * 3.6 - outDir * 6),
		cove
	)

	-- Moored KiteSkiff bobbing beside the dock tip at waterline
	local skiffPos = polar(COVE_ANGLE, 128, WorldLayout.LOBBY_WATER_Y + 0.1) + sideDir * 9.5
	local skiff = cloneScultaProp(
		props,
		"KiteSkiff",
		CFrame.lookAt(skiffPos, skiffPos + outDir),
		cove,
		"KiteSkiff"
	)
	skiff:SetAttribute("Role", "KiteSkiff")
	skiff:SetAttribute("BobAmplitude", 0.35)
end

local function assembleWorldIslands(props: Folder, root: Folder)
	local islands = folder(root, "WorldIslands")

	for worldIndex = 2, #WorldLayout.WORLD_ISLANDS do
		local propName = WORLD_ISLAND_PROPS[worldIndex]
		local modelName = WORLD_ISLAND_NAMES[worldIndex]
		if not propName or not modelName then
			continue
		end
		local isl = WorldLayout.getWorldIsland(worldIndex)
		local deckTop = islandDeckTop(worldIndex)
		local center = Vector3.new(isl.deckX, deckTop, isl.deckZ)

		local island = cloneScultaProp(props, propName, CFrame.new(center), islands, modelName)
		island:SetAttribute("Role", "WorldIsland")
		island:SetAttribute("WorldIndex", worldIndex)
		if island:IsA("Model") then
			pcall(function()
				island.ModelStreamingMode = Enum.ModelStreamingMode.Persistent
			end)
		end

		-- Keep walkable deck/pad solid; disable collision on multi-part perimeter meshes
		-- so convex hulls never create invisible walls across the island interior.
		for _, desc in island:GetDescendants() do
			if desc:IsA("BasePart") and not ISLAND_WALKABLE_PARTS[desc.Name] then
				desc.CanCollide = false
			end
		end

		-- Invisible perimeter guardrail collision boxes along E & W curved flanks
		-- (leaves North launch overlook & South Return Portal bay wide open).
		local guardrails = folder(island, "Guardrails")
		for idx, deg in { -45, -15, 15, 45, 135, 165, 195, 225 } do
			local rad = math.rad(deg)
			local gPos = center + Vector3.new(math.cos(rad) * 28.2, 2.0, -math.sin(rad) * 28.2)
			local gCf = CFrame.new(gPos) * CFrame.Angles(0, rad, 0)
			makeInvisibleBox(
				guardrails,
				`GuardrailBox_{idx}`,
				Vector3.new(1.2, 4.0, 13.5),
				gCf,
				true
			)
		end

		-- Return-to-Lobby WorldPortalArch at local (0, 0, +18) facing North (-Z)
		local returnPos = center + Vector3.new(0, 0, 18)
		local returnCf = CFrame.lookAt(returnPos, returnPos + Vector3.new(0, 0, -1))
		local returnArch =
			cloneScultaProp(props, "WorldPortalArch", returnCf, island, "ReturnPortal")
		returnArch:SetAttribute("Role", "ReturnPortal")
		returnArch:SetAttribute("WorldIndex", 1)
		returnArch:SetAttribute("SourceWorldIndex", worldIndex)
		configurePortalArch(returnArch, 1, C.harbor)
	end
end

function LobbySystem.assembleLobbyWorld(): Folder
	local props = validateRequiredProps()

	local existing = workspace:FindFirstChild("LobbyWorld")
	if existing then
		existing:Destroy()
	end

	-- Built off-tree (Parent = nil) with final CFrames, then parented to workspace once.
	local root = Instance.new("Folder")
	root.Name = "LobbyWorld"
	root:SetAttribute("ScultaPrebuilt", true)

	assembleEnvironment(props, root)
	assembleSpawnPlaza(props, root)
	assembleLaunchPlaza(props, root)
	assemblePens(props, root)
	assemblePortalPier(props, root)
	assembleTrainingDeck(props, root)
	assembleLighthouse(props, root)
	assembleCove(props, root)
	assembleWorldIslands(props, root)

	local partCount = 0
	for _, desc in root:GetDescendants() do
		if desc:IsA("BillboardGui") then
			desc:Destroy()
		elseif desc:IsA("BasePart") then
			partCount += 1
		end
	end
	root:SetAttribute("PartCount", partCount)

	fillBayWater()
	root.Parent = workspace
	lobbyRoot = root
	print(`[LobbySystem] Assembled Sculta LobbyWorld: {partCount} parts`)
	return root
end

-- ---------------------------------------------------------------------------
-- Phase 2: Idempotent Runtime Binder
-- ---------------------------------------------------------------------------

local function bindLeaderboard(boardModel: Instance, title: string, accent: Color3): BoardRefs?
	local screen = findPart(boardModel, "screen")
	if not screen then
		warn(`[LobbySystem] Leaderboard '{boardModel.Name}' missing 'screen' part`)
		return nil
	end
	clearSurfaceGuis(screen)
	local gui = surfaceGui(screen, Enum.NormalId.Front, 40)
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

local function bindLaunchPedestal(pedestalModel: Instance)
	local host = findPart(pedestalModel, "pedestal") or findAnyPart(pedestalModel)
	if not host then
		warn("[LobbySystem] LaunchPedestal has no BasePart host")
		return
	end
	local pad = WorldLayout.LOBBY_LAUNCH_PAD
	local padPos = Vector3.new(pad.x, pad.y, pad.z)
	addPrompt(host, "Fly Kite", "Sky Harbor Launch Pad", 14, function(player: Player)
		tryLaunch(player, 1, padPos)
	end, "LaunchPrompt")
end

local function bindPetYard(yard: PVInstance, penIndex: number)
	local floor = findPart(yard, "PenYardFloor", "yard_floor")
	if not floor then
		warn(`[LobbySystem] PetYard {penIndex} missing yard_floor / PenYardFloor`)
		return
	end
	floor.Name = "PenYardFloor"
	local hx, hz = WorldLayout.PEN_YARD_HALF_X, WorldLayout.PEN_YARD_HALF_Z
	local _, y = WorldLayout.getPenTransform(penIndex)
	floor:SetAttribute("PenIndex", penIndex)
	floor:SetAttribute("HalfX", hx)
	floor:SetAttribute("HalfZ", hz)
	if floor:GetAttribute("YardTopY") == nil then
		floor:SetAttribute("YardTopY", y + 0.2)
	end
	if floor:GetAttribute("OwnerUserId") == nil then
		floor:SetAttribute("OwnerUserId", 0)
	end

	local titleLabels: { TextLabel } = {}
	local collectorLabels: { TextLabel } = {}

	local sign = findPart(yard, "sign")
	if sign then
		clearSurfaceGuis(sign)
		for _, face in { Enum.NormalId.Front, Enum.NormalId.Back } do
			local t, l = plaqueText(sign, face, "EMPTY PEN", "Join to claim!", C.cream, C.emerald)
			table.insert(titleLabels, t)
			table.insert(collectorLabels, l)
		end
	end

	local glowCollector = findPart(yard, "glow_collector")
	local baseCollector = findPart(yard, "collector")
	local promptHost = glowCollector or baseCollector or floor
	if glowCollector then
		clearSurfaceGuis(glowCollector)
		local padGui = surfaceGui(glowCollector, Enum.NormalId.Top, 40)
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
	end

	local function onTouch(hit: BasePart)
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
	end

	if glowCollector then
		table.insert(boundConns, glowCollector.Touched:Connect(onTouch))
	end
	if baseCollector and baseCollector ~= glowCollector then
		table.insert(boundConns, baseCollector.Touched:Connect(onTouch))
	end

	addPrompt(promptHost, "Collect Cash", `Pen {penIndex}`, 10, function(player: Player)
		collectAtPen(player, penIndex)
	end, "CollectPrompt")

	penRefs[penIndex] = {
		model = yard,
		floor = floor,
		titleLabels = titleLabels,
		collectorLabels = collectorLabels,
	}
end

local function bindPortalArch(arch: PVInstance, worldIndex: number, isReturn: boolean)
	local isl = WorldLayout.getWorldIsland(worldIndex)
	local accent = if isReturn then C.harbor else rgbArr(isl.accentColor)
	configurePortalArch(arch, worldIndex, accent)

	local vortex = findPart(arch, "vortex_pane") or findAnyPart(arch)
	if not vortex then
		return
	end
	addLight(vortex, accent, if isReturn then 14 else 16, if isReturn then 1.2 else 1.5)

	-- Invisible SurfaceGui anchor flush in front of the arch crown (zero visible geometry).
	local signAnchor = makeInvisibleBox(
		arch,
		"PortalSignAnchor",
		Vector3.new(8.6, 2.2, 0.1),
		arch:GetPivot() * CFrame.new(0, 11.4, -1.15),
		false
	)
	markRuntime(signAnchor)
	if isReturn then
		plaqueText(signAnchor, Enum.NormalId.Front, "RETURN TO LOBBY", "SKY HARBOR", accent)
		local srcAttr = arch:GetAttribute("SourceWorldIndex")
		local srcWorld = if typeof(srcAttr) == "number" then math.floor(srcAttr) else 2
		local srcIsl = WorldLayout.getWorldIsland(srcWorld)
		addPrompt(vortex, "Return to Lobby", srcIsl.name, 10, function(player: Player)
			LobbySystem.teleportToWorld(player, 1)
		end, "PortalPrompt")
	else
		local line = `{isl.altitude}m BOOST · {layerRequirementText(worldIndex)}`
		plaqueText(signAnchor, Enum.NormalId.Front, isl.name, line, accent)
		addPrompt(
			vortex,
			"Teleport",
			`{isl.name} · {isl.altitude}m Boost`,
			12,
			function(player: Player)
				LobbySystem.teleportToWorld(player, worldIndex)
			end,
			"PortalPrompt"
		)
	end
end

local function bindTrainingDeck(platform: Instance)
	local banner = findPart(platform, "banner")
	if not banner then
		return
	end
	clearSurfaceGuis(banner)
	for _, face in { Enum.NormalId.Front, Enum.NormalId.Back } do
		plaqueText(banner, face, "WIND TRAINING DECK", "RUN TO FLY HIGHER!", C.cyan, C.gold)
	end
end

local function bindTreadmill(tmModel: PVInstance, index: number)
	tmModel:SetAttribute("TreadmillIndex", index)
	tmModel:SetAttribute("TraineeUserId", 0)
	tmModel:SetAttribute("Active", false)

	local fan = findPart(tmModel, "TreadmillFan", "turbine_blades")
	if fan then
		fan.Name = "TreadmillFan"
		if fan:GetAttribute("SpinSpeed") == nil then
			fan:SetAttribute("SpinSpeed", 6.0)
		end
		if fan:GetAttribute("SpinAxis") == nil then
			fan:SetAttribute("SpinAxis", "Z")
		end
	end

	local belt = findPart(tmModel, "running_belt") or findAnyPart(tmModel)
	if not belt then
		warn(`[LobbySystem] WindTreadmill {index} missing running_belt`)
		return
	end
	local pivot = tmModel:GetPivot()
	local look = pivot.LookVector
	local flatFace = Vector3.new(look.X, 0, look.Z)
	local faceDir = if flatFace.Magnitude > 0.01 then flatFace.Unit else Vector3.new(0, 0, -1)
	local beltTopY = belt.Position.Y + belt.Size.Y / 2 + 0.08
	local standPos = Vector3.new(belt.Position.X, beltTopY, belt.Position.Z)

	local core = findPart(tmModel, "turbine_core_glow", "turbine_shroud")
	if core then
		local right = pivot.RightVector
		for _, s in { -1, 1 } do
			windStreak(
				tmModel,
				core,
				core.Position + right * (s * 1.1) - faceDir * 0.5,
				belt,
				standPos + right * (s * 1.0) + Vector3.new(0, 2.8, 0) - faceDir * 2.2
			)
		end
	end

	local tm: Treadmill = {
		index = index,
		model = tmModel,
		standPos = standPos,
		faceDir = faceDir,
		trainee = nil,
	}
	addPrompt(belt, "Train Wind Power", "Wind Treadmill", 10, function(player: Player)
		startTraining(player, tm)
	end, "TrainPrompt")
	table.insert(treadmills, tm)
end

local function bindSkyLighthouse(tower: PVInstance)
	local glowLantern = findPart(tower, "glow_lantern") or findAnyPart(tower)
	if not glowLantern then
		return
	end
	addLight(glowLantern, C.beacon, 40, 3)

	-- Invisible beacon pivot at the lantern core so LobbyController sweeps its SpotLight.
	local beacon = makeInvisibleBox(
		tower,
		"LighthouseBeacon",
		Vector3.new(1, 1, 1),
		CFrame.new(glowLantern.Position),
		false
	)
	beacon:SetAttribute("SpinSpeed", 0.6)
	markRuntime(beacon)
end

local function bindWorldIsland(island: PVInstance, worldIndex: number)
	if island:IsA("Model") then
		pcall(function()
			island.ModelStreamingMode = Enum.ModelStreamingMode.Persistent
		end)
	end
	local isl = WorldLayout.getWorldIsland(worldIndex)
	local accent = rgbArr(isl.accentColor)

	local launchPad = findPart(island, "launch_pad") or findAnyPart(island)
	if launchPad then
		launchPad:SetAttribute("WorldIndex", worldIndex)
		local padTop = Vector3.new(
			launchPad.Position.X,
			launchPad.Position.Y + launchPad.Size.Y / 2,
			launchPad.Position.Z
		)
		addPrompt(
			launchPad,
			"Fly Kite (Boost!)",
			`{isl.name} +{isl.altitude}m Start`,
			12,
			function(player: Player)
				tryLaunch(player, worldIndex, padTop)
			end,
			"SkyLaunchPrompt"
		)
	end

	local lanterns = findPart(island, "glow_lanterns")
	if lanterns then
		addLight(lanterns, accent, 24, 1.4)
	end
end

function LobbySystem.bindLobbyWorld(root: Folder)
	-- Disconnect any previous runtime connections and wipe stale runtime-created helpers.
	for _, conn in boundConns do
		conn:Disconnect()
	end
	table.clear(boundConns)
	table.clear(penRefs)
	table.clear(treadmills)
	cashBoard = nil
	altBoard = nil

	local toRemove: { Instance } = {}
	for _, desc in root:GetDescendants() do
		if desc:GetAttribute("LobbyRuntimeBound") == true or desc:IsA("BillboardGui") then
			table.insert(toRemove, desc)
		end
	end
	for _, inst in toRemove do
		if inst.Parent then
			inst:Destroy()
		end
	end

	-- Ensure invisible SpawnLocation is present & enabled.
	local spawnPlaza = folder(root, "SpawnPlaza")
	ensureLobbySpawn(spawnPlaza)

	-- Bind every tagged Sculta model in LobbyWorld.
	for _, desc in root:GetDescendants() do
		local roleAttr = desc:GetAttribute("Role")
		if typeof(roleAttr) ~= "string" then
			continue
		end

		if roleAttr == "LeaderboardCash" then
			cashBoard = bindLeaderboard(desc, "TOP CASH", C.gold)
		elseif roleAttr == "LeaderboardAlt" then
			altBoard = bindLeaderboard(desc, "HIGHEST ALTITUDE", C.altBlue)
		elseif roleAttr == "LaunchPedestal" then
			bindLaunchPedestal(desc)
		elseif roleAttr == "PetYard" and desc:IsA("PVInstance") then
			local idxAttr = desc:GetAttribute("PenIndex")
			if typeof(idxAttr) == "number" then
				bindPetYard(desc, math.floor(idxAttr))
			end
		elseif roleAttr == "PenGazeboGate" then
			local bulbs = findPart(desc, "hanging_lanterns")
			if bulbs then
				addLight(bulbs, C.lantern, 14, 1.1)
			end
		elseif roleAttr == "WorldPortal" and desc:IsA("PVInstance") then
			local wAttr = desc:GetAttribute("WorldIndex")
			if typeof(wAttr) == "number" then
				bindPortalArch(desc, math.floor(wAttr), false)
			end
		elseif roleAttr == "ReturnPortal" and desc:IsA("PVInstance") then
			bindPortalArch(desc, 1, true)
		elseif roleAttr == "TrainingDeck" then
			bindTrainingDeck(desc)
		elseif roleAttr == "WindTreadmill" and desc:IsA("PVInstance") then
			local idxAttr = desc:GetAttribute("TreadmillIndex")
			local idx = if typeof(idxAttr) == "number" then math.floor(idxAttr) else #treadmills + 1
			bindTreadmill(desc, idx)
		elseif roleAttr == "SkyLighthouse" and desc:IsA("PVInstance") then
			bindSkyLighthouse(desc)
		elseif roleAttr == "HarborGazebo" then
			local lamp = findPart(desc, "glow_lantern")
			if lamp then
				addLight(lamp, C.lantern, 18, 1.4)
			end
		elseif roleAttr == "KiteSkiff" then
			if desc:GetAttribute("BobAmplitude") == nil then
				desc:SetAttribute("BobAmplitude", 0.35)
			end
			local lamp = findPart(desc, "glow_lantern")
			if lamp then
				addLight(lamp, C.lantern, 14, 1.1)
			end
		elseif roleAttr == "LanternPost" then
			if desc:GetAttribute("HasLight") ~= false then
				local lamp = findPart(desc, "glow_lantern")
				if lamp then
					addLight(lamp, C.lantern, 16, 1.3)
				end
			end
		elseif roleAttr == "WorldIsland" and desc:IsA("PVInstance") then
			local wAttr = desc:GetAttribute("WorldIndex")
			if typeof(wAttr) == "number" then
				bindWorldIsland(desc, math.floor(wAttr))
			end
		end
	end

	lobbyRoot = root
	print(
		`[LobbySystem] Bound LobbyWorld ({#treadmills} treadmills, {WorldLayout.PEN_COUNT} pen slots)`
	)
end

-- Studio Edit Mode helper: clean legacy parts and assemble a fresh permanent LobbyWorld.
function LobbySystem.rebuildInStudio(): Folder
	cleanupLegacyLobby()
	return LobbySystem.assembleLobbyWorld()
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
	if existing and existing:IsA("Folder") and existing:GetAttribute("ScultaPrebuilt") == true then
		print("[LobbySystem] Binding to pre-placed Studio LobbyWorld")
		LobbySystem.bindLobbyWorld(existing)
	else
		if existing then
			existing:Destroy()
		end
		local root = LobbySystem.assembleLobbyWorld()
		LobbySystem.bindLobbyWorld(root)
	end

	PenSystem.setPenViewHook(paintPens)
	PenSystem.broadcastPens()

	if not hooksConnected then
		hooksConnected = true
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
