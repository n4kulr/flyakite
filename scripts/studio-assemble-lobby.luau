--!strict
-- Studio Edit-Mode Builder: Sky Harbor Lobby (workspace.LobbyWorld) + World 2..5 Launch Islands.
--
-- Run in Roblox Studio Edit Mode (Command Bar or Studio MCP `execute_luau`) AFTER:
--   1. Rojo has synced `ReplicatedStorage/Shared/WorldLayout`
--   2. Sculta props exist in `ReplicatedStorage/Assets/Props/*` (and `scripts/studio-fixup-assets.luau` has run)
--
-- Places the entire Sculta lobby permanently in `workspace.LobbyWorld` (`ScultaPrebuilt = true`)
-- with every Role/WorldIndex/PenIndex/DefaultColor/guardrail/water/spawn setup expected by
-- `src/server/Systems/LobbySystem.luau`'s `bindLobbyWorld()`. Pressing Play binds directly
-- with zero respawning or duplicating. Leaves `SkyIslands` and `WorldBackdrop` 100% untouched.

local ChangeHistoryService = game:GetService("ChangeHistoryService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local sharedFolder = ReplicatedStorage:FindFirstChild("Shared")
local worldLayoutModule = if sharedFolder then sharedFolder:FindFirstChild("WorldLayout") else nil
if not worldLayoutModule or not worldLayoutModule:IsA("ModuleScript") then
	error("[StudioAssembleLobby] Missing ReplicatedStorage.Shared.WorldLayout (sync Rojo first!)")
end
local WorldLayout = require(worldLayoutModule) :: any

-- ---------------------------------------------------------------------------
-- Constants & palette (1:1 with src/server/Systems/LobbySystem.luau)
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

-- North Portal Pier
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

-- Coastal landmarks (polar degrees: 0 = +X east, 90 = +Z south, 270 = -Z north)
local LIGHTHOUSE_ANGLE = 33
local LIGHTHOUSE_R = 126
local LIGHTHOUSE_GROUND_Y = 1.2
local COVE_ANGLE = 147

local function rgb(r: number, g: number, b: number): Color3
	return Color3.fromRGB(r, g, b)
end

local function rgbArr(c: { number }): Color3
	return Color3.fromRGB(c[1] or 255, c[2] or 255, c[3] or 255)
end

local C = {
	gold = rgb(255, 204, 84),
	harbor = rgb(255, 196, 92),
	water = rgb(52, 206, 214),
	altBlue = rgb(120, 214, 255),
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

-- ---------------------------------------------------------------------------
-- Helpers
-- ---------------------------------------------------------------------------

local placedModels = 0
local placedCountsByTemplate: { [string]: number } = {}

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

local function polar(angleDeg: number, radius: number, y: number): Vector3
	local a = math.rad(angleDeg)
	return Vector3.new(math.cos(a) * radius, y, math.sin(a) * radius)
end

local function nearAngle(a: number, b: number, tolerance: number): boolean
	local d = math.abs(((a - b + 180) % 360) - 180)
	return d < tolerance
end

local function islandDeckTop(worldIndex: number): number
	return WorldLayout.getWorldIsland(worldIndex).deckY - 2.5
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
	local spawnLoc: SpawnLocation
	if existing and existing:IsA("SpawnLocation") then
		spawnLoc = existing
	else
		spawnLoc = Instance.new("SpawnLocation")
		spawnLoc.Name = "LobbySpawn"
		spawnLoc.Parent = parent
	end
	local s = WorldLayout.LOBBY_SPAWN
	spawnLoc.Anchored = true
	spawnLoc.Size = Vector3.new(8, 0.4, 8)
	spawnLoc.CFrame = CFrame.new(s.x, 1.6, s.z)
	spawnLoc.Transparency = 1
	spawnLoc.CanCollide = false
	spawnLoc.CanTouch = false
	spawnLoc.CastShadow = false
	spawnLoc.Neutral = true
	spawnLoc.Duration = 0
	spawnLoc.AllowTeamChangeOnTouch = false
	spawnLoc.Enabled = true
	for _, child in spawnLoc:GetChildren() do
		if child:IsA("Decal") then
			child:Destroy()
		end
	end
	return spawnLoc
end

local function validateRequiredProps(): Folder
	local assets = ReplicatedStorage:FindFirstChild("Assets")
	local props = if assets then assets:FindFirstChild("Props") else nil
	if not props or not props:IsA("Folder") then
		error("[StudioAssembleLobby] Missing Sculta asset folder: ReplicatedStorage/Assets/Props")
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
			`[StudioAssembleLobby] Missing {#missing} required Sculta prop template(s) in ReplicatedStorage/Assets/Props: {table.concat(
				missing,
				", "
			)}`
		)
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
		error(
			`[StudioAssembleLobby] Missing Sculta asset: ReplicatedStorage/Assets/Props/{assetName}`
		)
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
		elseif desc:IsA("BillboardGui") or desc:IsA("PackageLink") then
			desc:Destroy()
		end
	end
	clone:SetAttribute("ScultaTemplate", assetName)
	clone:PivotTo(targetCf)
	clone.Parent = parent

	placedModels += 1
	placedCountsByTemplate[assetName] = (placedCountsByTemplate[assetName] or 0) + 1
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

local function backupLegacyLobby(): number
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

	return moved
end

-- ---------------------------------------------------------------------------
-- Lobby assembly sections (1:1 with src/server/Systems/LobbySystem.luau)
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

	-- Radial cobblestone avenues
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

	-- Timber spurs from Ring Boardwalk to each Pet Yard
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

	-- Coastal cliff & beach rocks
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

	-- Coastal trees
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

	-- Seaside overlook benches + plaza benches
	for _, s in { -1, 1 } do
		for _, dz in { -4.2, 4.2 } do
			cloneScultaProp(
				props,
				"HarborDecor_Bench",
				CFrame.new(s * 98, GRASS_TOP, dz) * CFrame.Angles(0, math.rad(s * -90), 0),
				decor
			)
		end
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

	-- Twin festival leaderboards angled inward toward the Spawn Plaza
	local cashPos = Vector3.new(-17, INNER_TOP, 28)
	local cashBoardModel = cloneScultaProp(
		props,
		"Leaderboard",
		CFrame.lookAt(cashPos, Vector3.new(0, INNER_TOP, s.z)),
		plaza,
		"LeaderboardCash"
	)
	cashBoardModel:SetAttribute("Role", "LeaderboardCash")
	cashBoardModel:SetAttribute("DefaultColor", C.gold)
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
	altBoardModel:SetAttribute("DefaultColor", C.altBlue)
	tintPart(altBoardModel, "glow_crest", C.altBlue)
end

local function assembleLaunchPlaza(props: Folder, root: Folder)
	local plaza = folder(root, "LaunchPlaza")
	cloneScultaProp(props, "HarborCompassPad", CFrame.new(0, INNER_TOP, 0), plaza)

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

	-- 8 carved stone bollards ringing the compass pad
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

	-- 4 corner lantern posts + 4 short festival garlands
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

	-- Windsock mast + Twin Kite Racks + harbor clutter
	cloneScultaProp(props, "Windsock", CFrame.new(11.5, INNER_TOP, 8.5), plaza, "Windsock")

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
		local base = CFrame.new(x, y, z) * CFrame.Angles(0, yaw, 0)
		local penColor = PEN_PASTELS[i] or PEN_PASTELS[1]

		local yard = cloneScultaProp(props, "PetYard", base, pens, `PetYard_{i}`)
		yard:SetAttribute("Role", "PetYard")
		yard:SetAttribute("PenIndex", i)
		yard:SetAttribute("OwnerUserId", 0)
		yard:SetAttribute("DefaultColor", penColor)
		tintPart(yard, "fence", penColor)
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
	arch:SetAttribute("DefaultColor", accent)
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

	for idx, z in { -100, -110.5, -121 } do
		cloneScultaProp(
			props,
			"PierSegment",
			CFrame.new(0, PIER_TOP, z),
			pier,
			`PortalPierSeg_{idx}`
		)
	end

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

	cloneScultaProp(props, "PierDeckIslet", CFrame.new(c), pier, "PierDeckIslet")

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

	local bridgeStart = polar(LIGHTHOUSE_ANGLE, GRASS_R - 3, GRASS_TOP)
	local toHeadland = Vector3.new(cx - bridgeStart.X, 0, cz - bridgeStart.Z).Unit
	local bridgeCf = CFrame.fromMatrix(bridgeStart, toHeadland, Vector3.yAxis)
	local bridge = cloneScultaProp(props, "Footbridge", bridgeCf, area, "Footbridge")
	setNamedNonCollide(bridge, { posts = true, rails = true })

	local towerCf = CFrame.lookAt(
		Vector3.new(cx, LIGHTHOUSE_GROUND_Y, cz),
		Vector3.new(0, LIGHTHOUSE_GROUND_Y, 0)
	)
	local tower = cloneScultaProp(props, "SkyLighthouse", towerCf, area, "SkyLighthouse")
	tower:SetAttribute("Role", "SkyLighthouse")
end

local function assembleCove(props: Folder, root: Folder)
	local cove = folder(root, "HarborCove")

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
		island:SetAttribute("DefaultColor", rgbArr(isl.accentColor))
		if island:IsA("Model") then
			pcall(function()
				island.ModelStreamingMode = Enum.ModelStreamingMode.Persistent
			end)
		end

		for _, desc in island:GetDescendants() do
			if desc:IsA("BasePart") and not ISLAND_WALKABLE_PARTS[desc.Name] then
				desc.CanCollide = false
			end
		end

		-- Invisible perimeter guardrail collision boxes along E & W curved flanks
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

-- ---------------------------------------------------------------------------
-- Execute Edit-Mode Assembly
-- ---------------------------------------------------------------------------

local props = validateRequiredProps()

pcall(function()
	ChangeHistoryService:SetWaypoint("Before Assemble Sculta LobbyWorld")
end)

local movedLegacy = backupLegacyLobby()

local existing = workspace:FindFirstChild("LobbyWorld")
if existing then
	existing:Destroy()
end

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
local roleCounts: { [string]: number } = {}
for _, desc in root:GetDescendants() do
	if desc:IsA("BillboardGui") then
		desc:Destroy()
	elseif desc:IsA("BasePart") then
		partCount += 1
	end
	local role = desc:GetAttribute("Role")
	if typeof(role) == "string" then
		roleCounts[role] = (roleCounts[role] or 0) + 1
	end
end
root:SetAttribute("PartCount", partCount)

fillBayWater()
root.Parent = workspace

pcall(function()
	ChangeHistoryService:SetWaypoint("Assemble Sculta LobbyWorld")
end)

print("=========================================================================")
print("[StudioAssembleLobby] PERMANENT Sculta LobbyWorld assembled in Workspace!")
print(`  * Placed Sculta models : {placedModels}`)
print(`  * Total BaseParts      : {partCount}`)
print(
	`  * Interactive roles    : {roleCounts.PetYard or 0} PetYards, {roleCounts.WorldPortal or 0} WorldPortals, {roleCounts.ReturnPortal or 0} ReturnPortals, {roleCounts.WindTreadmill or 0} WindTreadmills, {roleCounts.WorldIsland or 0} WorldIslands`
)
print(`  * Terrain bay water    : filled at Y = {WorldLayout.LOBBY_WATER_Y} (2600x16x2600)`)
print(
	`  * Legacy backup        : {movedLegacy} object(s) moved to ServerStorage._LegacyLobbyBackup`
)
print("  * Preserved untouched  : SkyIslands, WorldBackdrop")
print("  * ScultaPrebuilt=true  : Ready for Studio Edit Mode & zero-respawn Play mode!")
print("=========================================================================")
