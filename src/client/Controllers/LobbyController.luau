--!strict
-- Sky Harbor Lobby visuals (client-only, zero server trust):
--   * Cel-shaded pen pets free-roaming the grassy yards of all 8 player pens (wander to random
--     waypoints, hop & flap while moving, pause to look around, gently separate from each other)
--     using imported Sculta creatures from ReplicatedStorage/Assets/Creatures, each with a crisp
--     nearby name + income tag and floating green "+$X" income pops.
--   * Lobby & island atmosphere: rotating golden LighthouseBeacon sweep, spinning WindTreadmill
--     fans, BreezeIsland windmill rotors (`rotor_L`/`rotor_R`), swaying Windsock (`sock`/
--     `sock_rig`/`sock_stripes`), bobbing KiteSkiff, and pulsing/spinning PortalVortex parts
--     tinted unlocked vs locked from the authoritative unlockedWorldsMask.
--   * Authoritative PlayerStateSync cache (getPlayerState) for KiteController / InputController.
--   * WorldNotification -> InputController.showBanner juicy banners + SoundEffects.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local FlightConfig = require(Shared.Config.FlightConfig)
local PetCatalog = require(Shared.Config.PetCatalog)
local WorldLayout = require(Shared.WorldLayout)
local NetClient = require(Shared.Generated.NetClient)

local CelShading = require(script.Parent.Parent.Util.CelShading)
local SoundEffects = require(script.Parent.Parent.Util.SoundEffects)
local InputController = require(script.Parent.InputController)

export type CarriedPet = {
	speciesIndex: number,
	mutationIndex: number,
	sizeQ: number,
	incomePerSec: number,
}

export type PlayerState = {
	received: boolean, -- false until the first PlayerStateSync arrives
	version: number, -- bumps on every PlayerStateSync
	cash: number,
	stringLevel: number,
	windPower: number, -- trained on the South Treadmills (boosts flight speed & max altitude)
	carryLevel: number,
	carryCap: number,
	reelLevel: number,
	penSlots: number,
	penIndex: number,
	unlockedWorldsMask: number,
	currentWorld: number,
	isFlying: boolean,
	penCashPerSec: number,
	pendingPenCash: number,
	bestAltitude: number,
	carriedPets: { CarriedPet },
}

type PenPet = {
	key: string,
	model: Model,
	parts: { CelShading.CelPetPart },
	penIndex: number,
	slotIndex: number,
	liftY: number, -- raises the pet so its lowest point rests on the yard grass
	tagY: number, -- popup height above the pet origin
	phase: number,
	incomePerSec: number,
	nextPopupAt: number,
	worldPos: Vector3,
	incomeLabel: TextLabel,
	unregister: () -> (),
	-- Free-roam AI (pen-local yard coordinates: +X right, +Z toward the plaza gate)
	rng: Random,
	lx: number,
	lz: number,
	targetX: number,
	targetZ: number,
	yaw: number, -- pen-local facing (creature +Z), slerped toward the walking direction
	restYaw: number, -- facing held while paused (looks around from here)
	moveSpeed: number,
	pauseUntil: number,
	moveBlend: number, -- 0 = idle breathing, 1 = full hop & brisk flap (smoothed)
}

-- One grassy free-roam yard per pen: `cf` sits at the grass top centre, local axes = pen axes
type PenYard = {
	cf: CFrame,
	halfX: number,
	halfZ: number,
}

type PenVisual = {
	penIndex: number,
	pets: { [number]: PenPet },
}

type PortalEntry = {
	part: BasePart,
	baseCf: CFrame,
	baseTransparency: number,
	worldIndex: number,
	spinAxis: string,
	spinSign: number, -- inner PortalSwirl counter-rotates against the PortalVortex
	isSwirl: boolean,
	phase: number,
	unlockedShown: boolean?,
}

type SpinEntry = {
	inst: PVInstance,
	baseCf: CFrame,
	pivotOffsetInv: CFrame,
	speed: number,
	axis: string,
	phase: number,
}

type SwayEntry = {
	inst: PVInstance,
	baseCf: CFrame,
	pivotOffsetInv: CFrame,
	speed: number,
	phase: number,
}

local PET_TAG_DISTANCE = 42
local PET_ANIM_DISTANCE = 120
local POPUP_DISTANCE = 64
local POPUP_INTERVAL = 3.2
local MAX_ACTIVE_POPUPS = 14
local RESCAN_SECONDS = 4
local YARD_TOP_Y = 1.6
local YARD_EDGE_MARGIN = 2.2
local PET_SEPARATION = 3.2
local PET_SPEED_MIN = 3.2
local PET_SPEED_MAX = 5.8
local PET_PAUSE_MIN = 1.2
local PET_PAUSE_MAX = 3.2
local PEN_PET_IMPORT_SCALE = 0.62

local LABEL_FONT = Enum.Font.Cartoon
local BODY_FONT = Enum.Font.BuilderSansBold
local INK = Color3.fromRGB(14, 16, 28)
local INCOME_GREEN = Color3.fromRGB(92, 245, 154)
local BEACON_GOLD = Color3.fromRGB(255, 206, 110)
local LOCKED_GREY = Color3.fromRGB(96, 102, 120)

-- Sculta creatures face +Y (Sculta) => -Z in Studio; turn 180 deg so they face +Z.
local DEFAULT_PET_IMPORT_ROTATION = Vector3.new(0, 180, 0)

local state: PlayerState = {
	received = false,
	version = 0,
	cash = 0,
	stringLevel = 1,
	windPower = 0,
	carryLevel = 1,
	carryCap = 4,
	reelLevel = 1,
	penSlots = 4,
	penIndex = 0,
	unlockedWorldsMask = 1,
	currentWorld = 1,
	isFlying = false,
	penCashPerSec = 0,
	pendingPenCash = 0,
	bestAltitude = 0,
	carriedPets = {},
}

local lobbyFolder: Folder? = nil
local fxFolder: Folder? = nil
local pens: { [number]: PenVisual } = {}
local yards: { [number]: PenYard } = {}
local fallbackYards: { [number]: PenYard } = {}
local portals: { PortalEntry } = {}
local portalByPart: { [BasePart]: PortalEntry } = {}
local fans: { SpinEntry } = {}
local fanByInst: { [PVInstance]: SpinEntry } = {}
local windsocks: { SwayEntry } = {}
local windsockByInst: { [PVInstance]: SwayEntry } = {}
local windsockGroupPhases: { [Instance]: number } = {}
local nextWindsockGroup = 0
local skiff: PVInstance? = nil
local skiffBase: CFrame = CFrame.identity
local skiffBob = 0.35
local lighthouse: PVInstance? = nil
local lighthouseBase: CFrame = CFrame.identity
local lighthouseLight: SpotLight? = nil
local lighthouseSpin = 0.85
local lobbyWorldConn: RBXScriptConnection? = nil
local watchedLobbyWorld: Instance? = nil
local rescanQueued = false
local lastRescan = 0
local localFlying = false
local animClock = 0
local activePopups = 0
local importantBannerUntil = 0

local bulkParts: { BasePart } = {}
local bulkCFrames: { CFrame } = {}

local function rgb(c: { number }): Color3
	return Color3.fromRGB(c[1], c[2], c[3])
end

local function toHex(c: Color3): string
	return string.format(
		"#%02X%02X%02X",
		math.floor(c.R * 255 + 0.5),
		math.floor(c.G * 255 + 0.5),
		math.floor(c.B * 255 + 0.5)
	)
end

local function formatCash(amount: number): string
	local n = math.floor(amount + 0.5)
	if n >= 1000000 then
		return (string.gsub(string.format("$%.1fM", n / 1000000), "%.0M$", "M"))
	elseif n >= 1000 then
		return (string.gsub(string.format("$%.1fK", n / 1000), "%.0K$", "K"))
	end
	return `${n}`
end

local function ensureFolders(): (Folder, Folder)
	local root = lobbyFolder
	if not root then
		local existing = workspace:FindFirstChild("ClientLobbyEntities")
		if existing and existing:IsA("Folder") then
			root = existing
		else
			local f = Instance.new("Folder")
			f.Name = "ClientLobbyEntities"
			f.Parent = workspace
			root = f
		end
		lobbyFolder = root
	end
	local fx = fxFolder
	if not fx then
		local f = Instance.new("Folder")
		f.Name = "LobbyFx"
		f.Parent = root
		fx = f
		fxFolder = f
	end
	return root :: Folder, fx :: Folder
end

local function makeHelperPart(name: string, parent: Instance): BasePart
	local p = Instance.new("Part")
	p.Name = name
	p.Size = Vector3.one * 0.2
	p.Transparency = 1
	p.Anchored = true
	p.CanCollide = false
	p.CanTouch = false
	p.CanQuery = false
	p.CastShadow = false
	p.Parent = parent
	return p
end

local function makeLabel(
	parent: Instance,
	name: string,
	text: string,
	color: Color3,
	pos: UDim2,
	size: UDim2,
	font: Enum.Font?
): TextLabel
	local lbl = Instance.new("TextLabel")
	lbl.Name = name
	lbl.BackgroundTransparency = 1
	lbl.Font = font or LABEL_FONT
	lbl.Text = text
	lbl.TextColor3 = color
	lbl.TextScaled = true
	lbl.RichText = true
	lbl.AutoLocalize = false
	lbl.Position = pos
	lbl.Size = size
	lbl.TextStrokeColor3 = INK
	lbl.TextStrokeTransparency = 0.05
	lbl.Parent = parent
	return lbl
end

--------------------------------------------------------------------------------------------------
-- Creature builder (shared with KiteController's Sky Pets)
--------------------------------------------------------------------------------------------------

local function requireCreatureTemplate(name: string): PVInstance
	local assets = ReplicatedStorage:FindFirstChild("Assets")
		or ReplicatedStorage:WaitForChild("Assets", 10)
	if not assets then
		error("[LobbyController] Missing ReplicatedStorage/Assets folder")
	end
	local creatures = assets:FindFirstChild("Creatures") or assets:WaitForChild("Creatures", 10)
	if not creatures then
		error("[LobbyController] Missing ReplicatedStorage/Assets/Creatures folder")
	end
	local exact = creatures:FindFirstChild(name)
	if exact and (exact:IsA("Model") or exact:IsA("BasePart")) then
		return exact :: PVInstance
	end
	local lower = string.lower(name)
	for _, child in creatures:GetChildren() do
		if (child:IsA("Model") or child:IsA("BasePart")) and string.lower(child.Name) == lower then
			return child :: PVInstance
		end
	end
	error(
		`[LobbyController] Missing required Sculta creature asset: ReplicatedStorage/Assets/Creatures/{name}`
	)
end

-- Keep eyes and glowing accents crisp when applying Gold/Diamond/Rainbow/Aurora mutation tints.
local function shouldPreservePartColor(part: BasePart): boolean
	local lowerName = string.lower(part.Name)
	if lowerName == "eye_dark" or string.sub(lowerName, 1, 5) == "glow_" then
		return true
	end
	if part:GetAttribute("PreserveMaterial") == true then
		return true
	end
	if part.Material == Enum.Material.Neon then
		return true
	end
	return false
end

local function wingSideFromName(name: string): number
	local n = string.lower(name)
	local side = string.match(n, "^wing[_%-]?([lr])")
		or string.match(n, "^wing[_%-]?(left)")
		or string.match(n, "^wing[_%-]?(right)")
	if side == nil then
		return 0
	end
	return if string.sub(side, 1, 1) == "l" then -1 else 1
end

local function findWingOwner(part: BasePart, root: Instance): (PVInstance?, number)
	local node: Instance? = part
	while node do
		if node:IsA("PVInstance") then
			local side = wingSideFromName(node.Name)
			if side ~= 0 then
				return node, side
			end
		end
		if node == root then
			break
		end
		node = node.Parent
	end
	return nil, 0
end

-- Imported Sculta creature: strip scripts/joints, scale, tint (before styling so ink stays ink),
-- cel-style, then capture every BasePart (including any ink shells the styler added) as
-- BulkMoveTo-driven offsets from the pivot. wing_L / wing_R descendants flap around their pivot.
local function buildImportedCreature(
	parent: Instance,
	namePrefix: string,
	template: PVInstance,
	mutationTint: Color3?,
	scale: number
): (Model, { CelShading.CelPetPart })
	local raw = template:Clone()
	local model: Model
	if raw:IsA("Model") then
		model = raw
	else
		model = Instance.new("Model")
		raw.Parent = model
	end
	model.Name = namePrefix

	for _, desc in model:GetDescendants() do
		if
			desc:IsA("LuaSourceContainer")
			or desc:IsA("JointInstance")
			or desc:IsA("WeldConstraint")
			or desc:IsA("Constraint")
		then
			desc:Destroy()
		end
	end
	if math.abs(scale - 1) > 1e-3 then
		model:ScaleTo(model:GetScale() * scale)
	end
	for _, desc in model:GetDescendants() do
		if desc:IsA("BasePart") then
			desc.Anchored = true
			desc.CanCollide = false
			desc.CanTouch = false
			desc.CanQuery = false
			desc.CastShadow = false
			if mutationTint and not shouldPreservePartColor(desc) then
				desc.Color = desc.Color:Lerp(mutationTint, 0.55)
			end
		end
	end
	model.Parent = parent
	CelShading.styleHierarchy(model)

	local attr = template:GetAttribute("ImportRotation")
	local deg = if typeof(attr) == "Vector3" then attr else DEFAULT_PET_IMPORT_ROTATION
	local orient = CFrame.Angles(math.rad(deg.X), math.rad(deg.Y), math.rad(deg.Z))
	local pivot = model:GetPivot()

	local parts: { CelShading.CelPetPart } = {}
	for _, desc in model:GetDescendants() do
		if not desc:IsA("BasePart") then
			continue
		end
		desc.Anchored = true
		desc.CanCollide = false
		desc.CanQuery = false
		local rest = orient * pivot:ToObjectSpace(desc.CFrame)
		local owner, nameSide = findWingOwner(desc, model)
		if owner then
			local hingePos = (orient * pivot:ToObjectSpace(owner:GetPivot())).Position
			local side = if math.abs(hingePos.X) > 0.05 then math.sign(hingePos.X) else nameSide
			table.insert(parts, {
				part = desc,
				offset = rest,
				baseTransparency = desc.Transparency,
				wingSide = side,
				hinge = CFrame.new(hingePos),
				fromHinge = CFrame.new(-hingePos) * rest,
			})
		else
			table.insert(parts, {
				part = desc,
				offset = rest,
				baseTransparency = desc.Transparency,
				wingSide = 0,
			})
		end
	end
	if #parts == 0 then
		model:Destroy()
		error("creature template has no BaseParts")
	end
	return model, parts
end

local LobbyController = {}

-- Builds a cel-shaded Sculta creature for `species` from ReplicatedStorage/Assets/Creatures.
-- Fails loudly if the Sculta asset is missing or invalid.
function LobbyController.buildCreature(
	parent: Instance,
	namePrefix: string,
	species: PetCatalog.PetSpecies,
	mutationTint: Color3?,
	importScale: number
): (Model, { CelShading.CelPetPart })
	local template = requireCreatureTemplate(species.model)
	return buildImportedCreature(parent, namePrefix, template, mutationTint, importScale)
end

-- Pose every part of a creature at `cf` (rigid parts follow, wing parts flap by `flap` radians)
function LobbyController.poseCreature(
	parts: { CelShading.CelPetPart },
	cf: CFrame,
	flap: number,
	outParts: { BasePart },
	outCFrames: { CFrame }
)
	for _, pp in parts do
		local partCf: CFrame
		if pp.wingSide == 0 then
			partCf = cf * pp.offset
		else
			local hinge = pp.hinge
			local fromHinge = pp.fromHinge
			if hinge and fromHinge then
				partCf = cf * hinge * CFrame.Angles(0, 0, pp.wingSide * flap) * fromHinge
			else
				partCf = cf
					* pp.offset
					* CFrame.Angles(0, 0, pp.wingSide * flap)
					* CFrame.new(pp.wingSide * 0.3, 0, 0)
			end
		end
		table.insert(outParts, pp.part)
		table.insert(outCFrames, partCf)
	end
end

local function halfExtentY(cf: CFrame, size: Vector3): number
	return math.abs(cf.RightVector.Y) * size.X * 0.5
		+ math.abs(cf.UpVector.Y) * size.Y * 0.5
		+ math.abs(cf.LookVector.Y) * size.Z * 0.5
end

local function creatureVerticalBounds(parts: { CelShading.CelPetPart }): (number, number)
	local minY = math.huge
	local maxY = -math.huge
	for _, pp in parts do
		if pp.baseTransparency >= 0.99 then
			continue
		end
		local h = halfExtentY(pp.offset, pp.part.Size)
		minY = math.min(minY, pp.offset.Position.Y - h)
		maxY = math.max(maxY, pp.offset.Position.Y + h)
	end
	if minY == math.huge then
		return -1, 1
	end
	return minY, maxY
end

--------------------------------------------------------------------------------------------------
-- LobbyWorld discovery (pen yards, lighthouse, fans, skiff, portals) — re-scanned as it streams in
--------------------------------------------------------------------------------------------------

local function attrNumber(inst: Instance, name: string): number?
	local v = inst:GetAttribute(name)
	return if typeof(v) == "number" then v else nil
end

local function findWorldIndex(inst: Instance, stopAt: Instance): number?
	local node: Instance? = inst
	while node and node ~= stopAt do
		local idx = attrNumber(node, "WorldIndex")
		if idx then
			return math.floor(idx)
		end
		local digit = string.match(node.Name, "[Pp]ortal[_%-]?(%d)")
			or string.match(node.Name, "World[_%-]?(%d)")
		if digit then
			return tonumber(digit)
		end
		node = node.Parent
	end
	return nil
end

local function refreshPortalLocks()
	local mask = state.unlockedWorldsMask
	for _, entry in portals do
		local unlocked = FlightConfig.isWorldUnlockedInMask(mask, entry.worldIndex)
		if unlocked ~= entry.unlockedShown then
			entry.unlockedShown = unlocked
			local accent = rgb(WorldLayout.getWorldIsland(entry.worldIndex).accentColor)
			if entry.isSwirl then
				accent = accent:Lerp(Color3.new(1, 1, 1), 0.65)
			end
			entry.part.Color = if unlocked then accent else LOCKED_GREY
			entry.part.Material = if unlocked then Enum.Material.Neon else Enum.Material.Glass
		end
	end
end

local function axisFor(inst: Instance): string
	local axisAttr = inst:GetAttribute("SpinAxis")
	if typeof(axisAttr) == "string" then
		return string.upper(axisAttr)
	end
	return if inst:IsA("Part") and inst.Shape == Enum.PartType.Cylinder then "X" else "Z"
end

local function spinCFrame(axis: string, angle: number): CFrame
	return if axis == "X"
		then CFrame.Angles(angle, 0, 0)
		elseif axis == "Y" then CFrame.Angles(0, angle, 0)
		else CFrame.Angles(0, 0, angle)
end

local function registerPortalPart(part: BasePart, worldIndex: number, isSwirl: boolean)
	if portalByPart[part] then
		return
	end
	local entry: PortalEntry = {
		part = part,
		baseCf = part.CFrame,
		baseTransparency = math.clamp(part.Transparency, 0, 0.6),
		worldIndex = worldIndex,
		spinAxis = axisFor(part),
		spinSign = if isSwirl then -1.35 else 1,
		isSwirl = isSwirl,
		phase = worldIndex * 1.37,
		unlockedShown = nil,
	}
	portalByPart[part] = entry
	table.insert(portals, entry)
	part.Destroying:Once(function()
		portalByPart[part] = nil
		local idx = table.find(portals, entry)
		if idx then
			table.remove(portals, idx)
		end
	end)
end

-- Spinning fans & rotors (South WindTreadmill fans, BreezeIsland `rotor_L`/`rotor_R`).
local function registerFan(inst: PVInstance, defaultSpeed: number?, defaultAxis: string?)
	if fanByInst[inst] then
		return
	end
	local axisAttr = inst:GetAttribute("SpinAxis")
	local axis = if typeof(axisAttr) == "string"
		then string.upper(axisAttr)
		else (defaultAxis or axisFor(inst))
	local entry: SpinEntry = {
		inst = inst,
		baseCf = inst:GetPivot(),
		pivotOffsetInv = if inst:IsA("BasePart")
			then inst.PivotOffset:Inverse()
			else CFrame.identity,
		speed = attrNumber(inst, "SpinSpeed") or defaultSpeed or 6,
		axis = axis,
		phase = #fans * 0.9,
	}
	fanByInst[inst] = entry
	table.insert(fans, entry)
	inst.Destroying:Once(function()
		fanByInst[inst] = nil
		local idx = table.find(fans, entry)
		if idx then
			table.remove(fans, idx)
		end
	end)
end

-- Gentle wind-vane sway for Windsock (`sock`, `sock_rig`, `sock_stripes`), grouped by parent
-- Windsock model so all 3 parts swing in lockstep around their shared mast swivel pivot.
local function registerWindsockPart(inst: PVInstance)
	if windsockByInst[inst] then
		return
	end
	local groupKey: Instance = inst.Parent or inst
	local phase = windsockGroupPhases[groupKey]
	if phase == nil then
		nextWindsockGroup += 1
		phase = nextWindsockGroup * 1.43
		windsockGroupPhases[groupKey] = phase
		groupKey.Destroying:Once(function()
			windsockGroupPhases[groupKey] = nil
		end)
	end
	local entry: SwayEntry = {
		inst = inst,
		baseCf = inst:GetPivot(),
		pivotOffsetInv = if inst:IsA("BasePart")
			then inst.PivotOffset:Inverse()
			else CFrame.identity,
		speed = attrNumber(inst, "SwaySpeed") or 1.4,
		phase = phase,
	}
	windsockByInst[inst] = entry
	table.insert(windsocks, entry)
	inst.Destroying:Once(function()
		windsockByInst[inst] = nil
		local idx = table.find(windsocks, entry)
		if idx then
			table.remove(windsocks, idx)
		end
	end)
end

local function isInsideModelNamed(inst: Instance, stopAt: Instance, substrLower: string): boolean
	local node: Instance? = inst.Parent
	while node and node ~= stopAt do
		if string.find(string.lower(node.Name), substrLower, 1, true) then
			return true
		end
		node = node.Parent
	end
	return false
end

local function registerYard(floor: BasePart, penIndex: number)
	local idx = math.clamp(math.floor(penIndex), 1, WorldLayout.PEN_COUNT)
	local look = floor.CFrame.LookVector
	local yaw: number
	if math.abs(look.Y) > 0.9 then
		local _, _, _, fallbackYaw = WorldLayout.getPenTransform(idx)
		yaw = fallbackYaw
	else
		yaw = math.atan2(-look.X, -look.Z)
	end
	local topY = attrNumber(floor, "YardTopY")
		or (floor.Position.Y + halfExtentY(floor.CFrame, floor.Size))
	yards[idx] = {
		cf = CFrame.new(floor.Position.X, topY, floor.Position.Z) * CFrame.Angles(0, yaw, 0),
		halfX = attrNumber(floor, "HalfX") or WorldLayout.PEN_YARD_HALF_X,
		halfZ = attrNumber(floor, "HalfZ") or WorldLayout.PEN_YARD_HALF_Z,
	}
end

-- Yard from LobbyWorld when streamed in, else the deterministic WorldLayout pen transform
local function getYard(penIndex: number): PenYard
	local yard = yards[penIndex]
	if yard then
		return yard
	end
	local fallback = fallbackYards[penIndex]
	if not fallback then
		local x, _, z, yaw = WorldLayout.getPenTransform(penIndex)
		local built: PenYard = {
			cf = CFrame.new(x, YARD_TOP_Y, z) * CFrame.Angles(0, yaw, 0),
			halfX = WorldLayout.PEN_YARD_HALF_X,
			halfZ = WorldLayout.PEN_YARD_HALF_Z,
		}
		fallbackYards[penIndex] = built
		fallback = built
	end
	return fallback :: PenYard
end

local function roamBounds(yard: PenYard): (number, number)
	return math.max(0.5, yard.halfX - YARD_EDGE_MARGIN),
		math.max(0.5, yard.halfZ - YARD_EDGE_MARGIN)
end

local function ensureBeaconLight(beacon: PVInstance)
	local existing = beacon:FindFirstChildWhichIsA("SpotLight", true)
	if existing then
		lighthouseLight = existing
		return
	end
	local host: BasePart? = nil
	if beacon:IsA("BasePart") then
		host = beacon
	elseif beacon:IsA("Model") then
		host = beacon.PrimaryPart or beacon:FindFirstChildWhichIsA("BasePart", true)
	end
	if not host then
		return
	end
	local light = Instance.new("SpotLight")
	light.Name = "BeaconSweep"
	light.Face = Enum.NormalId.Front
	light.Color = BEACON_GOLD
	light.Range = 60
	light.Angle = 38
	light.Brightness = 5
	light.Shadows = false
	light.Parent = host
	lighthouseLight = light
end

local refreshPetBases: () -> ()

local function scanLobbyWorld()
	lastRescan = os.clock()
	local lobbyWorld = workspace:FindFirstChild("LobbyWorld")
	if not lobbyWorld then
		return
	end

	if watchedLobbyWorld ~= lobbyWorld then
		watchedLobbyWorld = lobbyWorld
		if lobbyWorldConn then
			lobbyWorldConn:Disconnect()
		end
		lobbyWorldConn = lobbyWorld.DescendantAdded:Connect(function()
			if rescanQueued then
				return
			end
			rescanQueued = true
			task.delay(0.5, function()
				rescanQueued = false
				scanLobbyWorld()
				refreshPetBases()
			end)
		end)
	end

	table.clear(yards)
	for _, desc in lobbyWorld:GetDescendants() do
		local lowerName = string.lower(desc.Name)
		if desc.Name == "PenYardFloor" and desc:IsA("BasePart") then
			local penIndex = attrNumber(desc, "PenIndex")
			if penIndex then
				registerYard(desc, penIndex)
			end
		elseif
			(desc.Name == "TreadmillFan" or lowerName == "turbine_blades")
			and desc:IsA("PVInstance")
		then
			registerFan(desc, 6, "Z")
		elseif
			(lowerName == "rotor_l" or lowerName == "rotor_r" or desc:HasTag("WindmillRotor"))
			and desc:IsA("PVInstance")
		then
			registerFan(desc, if lowerName == "rotor_r" then -1.5 else 1.5, "Z")
		elseif
			(
				lowerName == "sock"
				or lowerName == "sock_rig"
				or lowerName == "sock_stripes"
				or desc:HasTag("WindsockSway")
				or desc:GetAttribute("WindsockSway") == true
			) and desc:IsA("PVInstance")
		then
			registerWindsockPart(desc)
		elseif desc.Name == "KiteSkiff" and desc:IsA("PVInstance") and skiff ~= desc then
			skiff = desc
			skiffBase = desc:GetPivot()
			skiffBob = attrNumber(desc, "BobAmplitude") or 0.35
		elseif
			(
				desc.Name == "LighthouseBeacon"
				or (
					lighthouse == nil
					and lowerName == "glow_lantern"
					and isInsideModelNamed(desc, lobbyWorld, "lighthouse")
				)
			)
			and desc:IsA("PVInstance")
			and lighthouse ~= desc
		then
			lighthouse = desc
			lighthouseBase = desc:GetPivot()
			lighthouseSpin = attrNumber(desc, "SpinSpeed") or 0.85
			ensureBeaconLight(desc)
		elseif desc.Name == "PortalVortex" or desc.Name == "PortalSwirl" then
			local worldIndex = findWorldIndex(desc, lobbyWorld) or 0
			local isSwirl = desc.Name == "PortalSwirl"
			if desc:IsA("BasePart") then
				registerPortalPart(desc, worldIndex, isSwirl)
			elseif desc:IsA("Model") then
				for _, sub in desc:GetDescendants() do
					if sub:IsA("BasePart") then
						registerPortalPart(sub, worldIndex, isSwirl)
					end
				end
			end
		end
	end
	refreshPortalLocks()
end

--------------------------------------------------------------------------------------------------
-- Pen pets (free-roaming the grassy yard)
--------------------------------------------------------------------------------------------------

local function petDisplayName(
	species: PetCatalog.PetSpecies,
	mutation: PetCatalog.MutationSpec
): string
	if mutation.label == "" then
		return species.displayName
	end
	return `<font color="{toHex(rgb(mutation.tint))}">{mutation.label}</font> {species.displayName}`
end

local function destroyPenPet(pet: PenPet)
	pet.unregister()
	pet.model:Destroy()
end

local function pickWaypoint(pet: PenPet)
	local bx, bz = roamBounds(getYard(pet.penIndex))
	-- Prefer a spot a few studs away so every stroll reads as purposeful
	for _ = 1, 4 do
		local tx = pet.rng:NextNumber(-bx, bx)
		local tz = pet.rng:NextNumber(-bz, bz)
		pet.targetX = tx
		pet.targetZ = tz
		local dx = tx - pet.lx
		local dz = tz - pet.lz
		if dx * dx + dz * dz >= 16 then
			return
		end
	end
end

-- Deterministic spread-out start: a jittered 4x2 grid across the yard
local function seedYardPosition(penIndex: number, slotIndex: number, rng: Random): (number, number)
	local bx, bz = roamBounds(getYard(penIndex))
	local i = math.clamp(math.floor(slotIndex), 1, WorldLayout.MAX_SLOTS_PER_PEN) - 1
	local col = i % 4
	local row = i // 4
	local lx = ((col - 1.5) / 1.5) * bx * 0.78 + rng:NextNumber(-0.8, 0.8)
	local lz = (if row == 0 then 0.45 else -0.45) * bz + rng:NextNumber(-0.8, 0.8)
	return math.clamp(lx, -bx, bx), math.clamp(lz, -bz, bz)
end

local function petWorldCFrame(
	pet: PenPet,
	yard: PenYard,
	lift: number,
	tilt: number,
	wiggle: number
): CFrame
	return yard.cf
		* CFrame.new(pet.lx, pet.liftY + lift, pet.lz)
		* CFrame.Angles(0, pet.yaw, 0)
		* CFrame.Angles(tilt, 0, wiggle)
end

local function createPenPet(
	parent: Instance,
	penIndex: number,
	slotIndex: number,
	entry: CarriedPet,
	key: string
): PenPet
	local species = PetCatalog.getByIndex(entry.speciesIndex)
	local mutation = PetCatalog.getMutationByIndex(entry.mutationIndex)
	local tint = if mutation.index > 1 then rgb(mutation.tint) else nil
	local size = math.clamp(entry.sizeQ / 100, 0.6, 1.8)

	local model, parts = LobbyController.buildCreature(
		parent,
		`PenPet_{penIndex}_{slotIndex}`,
		species,
		tint,
		species.scale * PEN_PET_IMPORT_SCALE * size
	)

	local minY, maxY = creatureVerticalBounds(parts)
	local liftY = -minY + 0.1
	local tagY = maxY + 1.2

	-- Invisible tag anchor rides with the pet so the overhead tag follows the hop
	local tagPart = makeHelperPart("TagAnchor", model)
	table.insert(parts, {
		part = tagPart,
		offset = CFrame.new(0, tagY, 0),
		baseTransparency = 1,
		wingSide = 0,
	})

	local gui = Instance.new("BillboardGui")
	gui.Name = "PetTag"
	gui.Size = UDim2.fromOffset(150, 38)
	gui.StudsOffset = Vector3.new(0, 1.2, 0)
	gui.MaxDistance = PET_TAG_DISTANCE
	gui.LightInfluence = 0
	gui.AlwaysOnTop = true
	gui.Adornee = tagPart
	gui.Parent = tagPart
	makeLabel(
		gui,
		"Name",
		petDisplayName(species, mutation),
		Color3.new(1, 1, 1),
		UDim2.fromScale(0, 0),
		UDim2.fromScale(1, 0.56)
	)
	local incomeLabel = makeLabel(
		gui,
		"Income",
		`+{formatCash(entry.incomePerSec)}/s`,
		INCOME_GREEN,
		UDim2.fromScale(0, 0.56),
		UDim2.fromScale(1, 0.44),
		BODY_FONT
	)

	local rng = Random.new(penIndex * 1009 + slotIndex * 97 + entry.speciesIndex)
	local lx, lz = seedYardPosition(penIndex, slotIndex, rng)
	local phase = (penIndex * 7.13 + slotIndex * 2.71) % (math.pi * 2)
	local startYaw = rng:NextNumber(-math.pi, math.pi)

	local pet: PenPet
	local rarity = rgb(species.slotColor)
	local unregister = CelShading.registerHighlightTarget({
		instance = model,
		getPosition = function(): Vector3
			return pet.worldPos
		end,
		outlineColor = INK,
		fillColor = rarity,
		fillTransparency = 0.86,
		priority = 2,
	})
	pet = {
		key = key,
		model = model,
		parts = parts,
		penIndex = penIndex,
		slotIndex = slotIndex,
		liftY = liftY,
		tagY = tagY,
		phase = phase,
		incomePerSec = entry.incomePerSec,
		nextPopupAt = os.clock() + 1 + (phase / (math.pi * 2)) * POPUP_INTERVAL,
		worldPos = Vector3.zero,
		incomeLabel = incomeLabel,
		unregister = unregister,
		rng = rng,
		lx = lx,
		lz = lz,
		targetX = lx,
		targetZ = lz,
		yaw = startYaw,
		restYaw = startYaw,
		moveSpeed = rng:NextNumber(PET_SPEED_MIN, PET_SPEED_MAX),
		-- Staggered first strolls so a freshly loaded pen doesn't march in lockstep
		pauseUntil = os.clock() + rng:NextNumber(0.2, PET_PAUSE_MAX),
		moveBlend = 0,
	}
	pickWaypoint(pet)

	-- Pose once immediately (far-away pens are not animated and must never sit at the origin)
	local cf = petWorldCFrame(pet, getYard(penIndex), 0, 0, 0)
	pet.worldPos = cf.Position
	table.clear(bulkParts)
	table.clear(bulkCFrames)
	LobbyController.poseCreature(parts, cf, 0, bulkParts, bulkCFrames)
	workspace:BulkMoveTo(bulkParts, bulkCFrames, Enum.BulkMoveMode.FireCFrameChanged)
	table.clear(bulkParts)
	table.clear(bulkCFrames)
	return pet
end

local function clearPen(pen: PenVisual)
	for slot, pet in pen.pets do
		destroyPenPet(pet)
		pen.pets[slot] = nil
	end
end

local function onPenSnapshots(snapshots: {
	{
		penIndex: number,
		ownerUserId: number,
		ownerName: string,
		penSlots: number,
		cashPerSec: number,
		storedCash: number,
		pets: { CarriedPet },
	}
})
	local root = ensureFolders()
	local seen: { [number]: boolean } = {}
	for _, snap in snapshots do
		local penIndex = math.clamp(math.floor(snap.penIndex), 1, WorldLayout.PEN_COUNT)
		seen[penIndex] = true
		local pen = pens[penIndex]
		if not pen then
			pen = { penIndex = penIndex, pets = {} }
			pens[penIndex] = pen
		end

		local count = math.min(#snap.pets, WorldLayout.MAX_SLOTS_PER_PEN)
		for slot = 1, count do
			local entry = snap.pets[slot]
			local key = `{entry.speciesIndex}:{entry.mutationIndex}:{entry.sizeQ}`
			local existing = pen.pets[slot]
			if existing and existing.key == key then
				if existing.incomePerSec ~= entry.incomePerSec then
					existing.incomePerSec = entry.incomePerSec
					existing.incomeLabel.Text = `+{formatCash(entry.incomePerSec)}/s`
				end
			else
				if existing then
					destroyPenPet(existing)
					pen.pets[slot] = nil
				end
				pen.pets[slot] = createPenPet(root, penIndex, slot, entry, key)
			end
		end
		for slot, pet in pen.pets do
			if slot > count then
				destroyPenPet(pet)
				pen.pets[slot] = nil
			end
		end
	end
	-- PenSnapshots carries every owned pen; pens missing from it are now empty
	for penIndex, pen in pens do
		if not seen[penIndex] then
			clearPen(pen)
			pens[penIndex] = nil
		end
	end
end

-- Re-seat every pet after LobbyWorld yards stream in (pets keep their pen-local spots)
function refreshPetBases()
	table.clear(bulkParts)
	table.clear(bulkCFrames)
	for _, pen in pens do
		local yard = getYard(pen.penIndex)
		local bx, bz = roamBounds(yard)
		for _, pet in pen.pets do
			pet.lx = math.clamp(pet.lx, -bx, bx)
			pet.lz = math.clamp(pet.lz, -bz, bz)
			pet.targetX = math.clamp(pet.targetX, -bx, bx)
			pet.targetZ = math.clamp(pet.targetZ, -bz, bz)
			local cf = petWorldCFrame(pet, yard, 0, 0, 0)
			pet.worldPos = cf.Position
			LobbyController.poseCreature(pet.parts, cf, 0, bulkParts, bulkCFrames)
		end
	end
	if #bulkParts > 0 then
		workspace:BulkMoveTo(bulkParts, bulkCFrames, Enum.BulkMoveMode.FireCFrameChanged)
	end
	table.clear(bulkParts)
	table.clear(bulkCFrames)
end

local POPUP_RISE = TweenInfo.new(1.1, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
local POPUP_FADE =
	TweenInfo.new(0.45, Enum.EasingStyle.Quad, Enum.EasingDirection.In, 0, false, 0.6)

local function popFloat(pos: Vector3, text: string, color: Color3, width: number)
	if activePopups >= MAX_ACTIVE_POPUPS then
		return
	end
	local _, fx = ensureFolders()
	activePopups += 1
	local holder = makeHelperPart("FloatPop", fx)
	holder.CFrame = CFrame.new(pos)
	local gui = Instance.new("BillboardGui")
	gui.Size = UDim2.fromOffset(width, 30)
	gui.StudsOffset = Vector3.new(0, 0.6, 0)
	gui.MaxDistance = POPUP_DISTANCE
	gui.LightInfluence = 0
	gui.AlwaysOnTop = true
	gui.Adornee = holder
	gui.Parent = holder
	local label =
		makeLabel(gui, "Amount", text, color, UDim2.fromScale(0, 0), UDim2.fromScale(1, 1))
	TweenService:Create(gui, POPUP_RISE, { StudsOffset = Vector3.new(0, 3.4, 0) }):Play()
	local fade =
		TweenService:Create(label, POPUP_FADE, { TextTransparency = 1, TextStrokeTransparency = 1 })
	fade.Completed:Once(function()
		activePopups -= 1
		holder:Destroy()
	end)
	fade:Play()
end

--------------------------------------------------------------------------------------------------
-- Per-frame lobby animation
--------------------------------------------------------------------------------------------------

local function wrapAngle(a: number): number
	return (a + math.pi) % (2 * math.pi) - math.pi
end

-- Wander -> pause -> wander; gentle separation keeps pets from stacking inside one yard
local function stepPenPet(
	pet: PenPet,
	others: { [number]: PenPet },
	yard: PenYard,
	dt: number,
	nowClock: number
)
	local bx, bz = roamBounds(yard)
	local moving = false
	local desiredYaw = pet.restYaw

	if nowClock >= pet.pauseUntil then
		local dx = pet.targetX - pet.lx
		local dz = pet.targetZ - pet.lz
		local dist = math.sqrt(dx * dx + dz * dz)
		if dist < 0.35 then
			-- Arrived: pause happily, look around, then pick a fresh spot
			pet.restYaw = pet.yaw
			pet.pauseUntil = nowClock + pet.rng:NextNumber(PET_PAUSE_MIN, PET_PAUSE_MAX)
			pickWaypoint(pet)
		else
			moving = true
			-- Ease out of a standstill so starts look natural instead of snapping to full speed
			local step = math.min(dist, pet.moveSpeed * (0.35 + 0.65 * pet.moveBlend) * dt)
			pet.lx += dx / dist * step
			pet.lz += dz / dist * step
			desiredYaw = math.atan2(dx, dz)
		end
	end

	if not moving then
		-- Curious look-around while paused
		desiredYaw = pet.restYaw + math.sin(animClock * 0.9 + pet.phase) * 0.6
	end

	for _, other in others do
		if other ~= pet then
			local sx = pet.lx - other.lx
			local sz = pet.lz - other.lz
			local d2 = sx * sx + sz * sz
			if d2 < PET_SEPARATION * PET_SEPARATION then
				local d = math.sqrt(d2)
				if d < 1e-3 then
					-- Perfect overlap: nudge apart along a per-pet deterministic direction
					sx = math.cos(pet.phase)
					sz = math.sin(pet.phase)
					d = 1
				end
				local push = (PET_SEPARATION - d) * 1.6 * dt
				pet.lx += sx / d * push
				pet.lz += sz / d * push
			end
		end
	end
	pet.lx = math.clamp(pet.lx, -bx, bx)
	pet.lz = math.clamp(pet.lz, -bz, bz)

	local turnAlpha = 1 - math.exp(-(if moving then 9 else 4) * dt)
	pet.yaw = wrapAngle(pet.yaw + wrapAngle(desiredYaw - pet.yaw) * turnAlpha)
	pet.moveBlend += ((if moving then 1 else 0) - pet.moveBlend) * (1 - math.exp(-7 * dt))
	return moving
end

local function animatePens(camPos: Vector3, nowClock: number, dt: number)
	local t = animClock
	for _, pen in pens do
		local yard = getYard(pen.penIndex)
		if (yard.cf.Position - camPos).Magnitude > PET_ANIM_DISTANCE + yard.halfX + yard.halfZ then
			continue
		end
		for _, pet in pen.pets do
			stepPenPet(pet, pen.pets, yard, dt, nowClock)
			local ph = pet.phase
			local mb = pet.moveBlend
			-- Moving: bouncy hop + forward lean + brisk flap. Paused: breathing bob + slow flutter.
			local hop = math.abs(math.sin(t * 7 + ph)) * 0.55 * mb
			local breathe = math.sin(t * 1.8 + ph) * 0.1 * (1 - mb)
			local wiggle = math.sin(t * 7 + ph) * 0.07 * mb
				+ math.sin(t * 1.3 + ph) * 0.03 * (1 - mb)
			local cf = petWorldCFrame(pet, yard, hop + breathe, -0.1 * mb, wiggle)
			pet.worldPos = cf.Position
			local flapFast = math.sin(t * 15 + ph) * math.rad(38)
			local flapSlow = math.sin(t * 4 + ph) * math.rad(14)
			LobbyController.poseCreature(
				pet.parts,
				cf,
				flapFast * mb + flapSlow * (1 - mb),
				bulkParts,
				bulkCFrames
			)

			if nowClock >= pet.nextPopupAt then
				pet.nextPopupAt = nowClock + POPUP_INTERVAL + (ph % 0.6)
				if (cf.Position - camPos).Magnitude <= POPUP_DISTANCE and pet.incomePerSec > 0 then
					popFloat(
						cf.Position + Vector3.new(0, pet.tagY, 0),
						`+{formatCash(pet.incomePerSec * POPUP_INTERVAL)}`,
						INCOME_GREEN,
						110
					)
				end
			end
		end
	end
end

local function animateAtmosphere(camPos: Vector3)
	local t = animClock
	local beacon = lighthouse
	if beacon then
		if beacon.Parent then
			if camPos.Y < 320 then
				-- Spin about WORLD up (the beacon may be a Cylinder whose local axes are rotated)
				beacon:PivotTo(
					CFrame.new(lighthouseBase.Position)
						* CFrame.Angles(0, t * lighthouseSpin, 0)
						* lighthouseBase.Rotation
				)
				local light = lighthouseLight
				if light then
					light.Brightness = 4.4 + math.sin(t * 2.1) * 0.9
				end
			end
		else
			lighthouse = nil
			lighthouseLight = nil
		end
	end

	local boat = skiff
	if boat then
		if boat.Parent then
			if camPos.Y < 260 then
				local bob = math.sin(t * 1.3) * skiffBob
				local roll = math.sin(t * 0.9 + 0.7) * math.rad(2.2)
				boat:PivotTo(skiffBase * CFrame.new(0, bob, 0) * CFrame.Angles(0, 0, roll))
			end
		else
			skiff = nil
		end
	end

	-- Spinning WindTreadmill fans & BreezeIsland windmill rotors (`rotor_L`/`rotor_R`)
	for _, fan in fans do
		if (fan.baseCf.Position - camPos).Magnitude > 550 then
			continue
		end
		local targetPivot = fan.baseCf * spinCFrame(fan.axis, t * fan.speed + fan.phase)
		local inst = fan.inst
		if inst:IsA("BasePart") then
			table.insert(bulkParts, inst)
			table.insert(bulkCFrames, targetPivot * fan.pivotOffsetInv)
		else
			inst:PivotTo(targetPivot)
		end
	end

	-- Gentle wind-vane sway on Windsock (`sock` / `sock_rig` / `sock_stripes`)
	for _, sock in windsocks do
		if (sock.baseCf.Position - camPos).Magnitude > 320 then
			continue
		end
		local yawSway = math.sin(t * sock.speed + sock.phase) * math.rad(14)
			+ math.sin(t * (sock.speed * 2.1) + sock.phase * 1.7) * math.rad(5)
		local pitchSway = math.sin(t * (sock.speed * 1.65) + sock.phase * 0.8) * math.rad(4)
		local targetPivot = sock.baseCf * CFrame.Angles(pitchSway, yawSway, 0)
		local inst = sock.inst
		if inst:IsA("BasePart") then
			table.insert(bulkParts, inst)
			table.insert(bulkCFrames, targetPivot * sock.pivotOffsetInv)
		else
			inst:PivotTo(targetPivot)
		end
	end

	for _, entry in portals do
		if (entry.baseCf.Position - camPos).Magnitude > 380 then
			continue
		end
		local unlocked = entry.unlockedShown == true
		local speed = if unlocked then 1.6 else 0.35
		local angle = t * speed * entry.spinSign + entry.phase
		table.insert(bulkParts, entry.part)
		table.insert(bulkCFrames, entry.baseCf * spinCFrame(entry.spinAxis, angle))
		local wave = math.sin(t * 3 + entry.phase)
		entry.part.Transparency = if unlocked
			then math.clamp(entry.baseTransparency + wave * 0.1, 0, 0.85)
			else math.clamp(0.55 + wave * 0.04, 0, 0.9)
	end
end

--------------------------------------------------------------------------------------------------
-- Net handlers
--------------------------------------------------------------------------------------------------

local function onPlayerStateSync(data: {
	cash: number,
	stringLevel: number,
	windPower: number,
	carryLevel: number,
	carryCap: number,
	reelLevel: number,
	penSlots: number,
	penIndex: number,
	unlockedWorldsMask: number,
	currentWorld: number,
	isFlying: number,
	penCashPerSec: number,
	pendingPenCash: number,
	bestAltitude: number,
	carriedPets: { CarriedPet },
})
	local maskChanged = data.unlockedWorldsMask ~= state.unlockedWorldsMask
	state.received = true
	state.version += 1
	state.cash = data.cash
	state.stringLevel = math.max(1, data.stringLevel)
	state.windPower = math.max(0, data.windPower)
	state.carryLevel = data.carryLevel
	state.carryCap = math.max(1, data.carryCap)
	state.reelLevel = math.max(1, data.reelLevel)
	state.penSlots = data.penSlots
	state.penIndex = data.penIndex
	state.unlockedWorldsMask = bit32.bor(data.unlockedWorldsMask, 1)
	state.currentWorld = math.clamp(math.floor(data.currentWorld), 1, #FlightConfig.LAYERS)
	state.isFlying = data.isFlying ~= 0
	state.penCashPerSec = data.penCashPerSec
	state.pendingPenCash = data.pendingPenCash
	state.bestAltitude = data.bestAltitude
	state.carriedPets = data.carriedPets
	if maskChanged then
		refreshPortalLocks()
	end
end

local BANNER_DURATION: { [number]: number } = {
	[1] = 1.4, -- Catch
	[2] = 2.6, -- Banked
	[3] = 2.8, -- NewWorld
	[4] = 1.9, -- Upgrade
	[5] = 1.7, -- PenCollect
	[6] = 1.6, -- Info / Error / Portal
	[7] = 1.4, -- Treadmill training (banner only for LEVEL UP / POWER UP milestones)
}

local TRAIN_COMBO_GAP = 2.2
local TRAIN_POP_COLOR = Color3.fromRGB(127, 212, 255)
local trainStep = 0
local lastTrainTick = 0

local function localHeadPosition(): Vector3?
	local character = Players.LocalPlayer.Character
	local head = if character then character:FindFirstChild("Head") else nil
	if head and head:IsA("BasePart") then
		return head.Position + Vector3.new(0, 1.6, 0)
	end
	return nil
end

-- Routine treadmill ticks: rhythmic rising tick + a crisp floating "+Wind" pop over the player
local function onTrainTick(data: { title: string, subtitle: string })
	local now = os.clock()
	trainStep = if now - lastTrainTick <= TRAIN_COMBO_GAP then trainStep + 1 else 1
	lastTrainTick = now
	SoundEffects.playTrainTick(trainStep)
	local pos = localHeadPosition()
	if pos then
		local text = if data.subtitle ~= "" then data.subtitle else data.title
		popFloat(pos, text, TRAIN_POP_COLOR, 160)
	end
end

local function onWorldNotification(data: {
	kind: number,
	title: string,
	subtitle: string,
	accentR: number,
	accentG: number,
	accentB: number,
})
	local kind = data.kind
	local duration = BANNER_DURATION[kind] or 1.6
	if kind == 7 then
		local text = string.upper(data.title .. " " .. data.subtitle)
		if
			not (string.find(text, "LEVEL UP", 1, true) or string.find(text, "POWER UP", 1, true))
		then
			onTrainTick(data)
			return
		end
		SoundEffects.playTrainLevelUp()
	elseif kind == 2 then
		SoundEffects.playBank(1)
	elseif kind == 3 then
		SoundEffects.playNewWorld()
	elseif kind == 4 then
		SoundEffects.playUpgradeBuy()
	elseif kind == 5 then
		SoundEffects.playPenCollect()
	elseif kind == 6 then
		local text = string.upper(data.title)
		if string.find(text, "PORTAL", 1, true) or string.find(text, "TELEPORT", 1, true) then
			SoundEffects.playPortalTeleport()
		else
			SoundEffects.playError()
		end
	end
	if kind == 2 or kind == 3 or kind == 4 then
		importantBannerUntil = os.clock() + duration
	end
	InputController.showBanner(
		data.title,
		data.subtitle,
		Color3.fromRGB(data.accentR, data.accentG, data.accentB),
		duration
	)
end

--------------------------------------------------------------------------------------------------
-- Public API
--------------------------------------------------------------------------------------------------

-- Authoritative server player state (cash, levels, carry, worlds, pen income). Treat as read-only.
function LobbyController.getPlayerState(): PlayerState
	return state
end

-- os.clock() until which a server banner (Banked / NewWorld / Upgrade) should not be stomped
function LobbyController.getImportantBannerUntil(): number
	return importantBannerUntil
end

-- KiteController tells us when the local player is flying (CelShading highlights move there)
function LobbyController.setLocalFlying(flying: boolean)
	localFlying = flying
end

function LobbyController.init()
	ensureFolders()
	NetClient.PlayerStateSync.on(onPlayerStateSync)
	NetClient.PenSnapshots.on(onPenSnapshots)
	NetClient.WorldNotification.on(onWorldNotification)
end

function LobbyController.start()
	scanLobbyWorld()
	refreshPetBases()
	workspace.ChildAdded:Connect(function(child: Instance)
		if child.Name == "LobbyWorld" then
			task.defer(function()
				scanLobbyWorld()
				refreshPetBases()
			end)
		end
	end)

	RunService.PreRender:Connect(function(dt: number)
		local safeDt = math.min(dt, 0.1)
		animClock += safeDt
		local nowClock = os.clock()

		if nowClock - lastRescan >= RESCAN_SECONDS and watchedLobbyWorld == nil then
			scanLobbyWorld()
			refreshPetBases()
		end

		local cam = workspace.CurrentCamera
		local camPos = if cam then cam.CFrame.Position else Vector3.zero

		table.clear(bulkParts)
		table.clear(bulkCFrames)
		-- Lobby pens sit at y~0; atmosphere animations self-cull by distance so BreezeIsland
		-- windmill rotors (y~450) and high-altitude portals keep animating when nearby.
		if camPos.Y < 260 then
			animatePens(camPos, nowClock, safeDt)
		end
		animateAtmosphere(camPos)
		if #bulkParts > 0 then
			workspace:BulkMoveTo(bulkParts, bulkCFrames, Enum.BulkMoveMode.FireCFrameChanged)
		end

		if not localFlying then
			CelShading.updateHighlights(camPos)
		end
	end)
end

return LobbyController
