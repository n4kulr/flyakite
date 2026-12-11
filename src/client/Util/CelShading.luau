--!strict
-- Reusable cel-shading engine for all Fly A Kite pets (Sky Pets & Personal Pen Pets).
-- Combines:
--   1. True GPU inverted-hull cartoon ink outlines (negative SpecialMesh.Scale) with ZERO Highlight-limit cost
--   2. Crisp cel-shaded SmoothPlastic / Neon material styling
--   3. Pooled Highlight manager strictly capped at 22 Highlights (safe under Roblox's 31-Highlight limit)
--   4. Distinct handcrafted procedural cel-shaded 3D models for all 8 PetCatalog shape styles

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local PetCatalog = require(Shared.Config.PetCatalog)

export type CelTarget = {
	instance: Instance,
	getPosition: () -> Vector3,
	outlineColor: Color3?,
	fillColor: Color3?,
	fillTransparency: number?,
	priority: number?, -- higher = preferred (e.g. 2 for Pen pets, 1 for Sky pets)
}

export type CelPetPart = {
	part: BasePart,
	offset: CFrame,
	baseTransparency: number,
	wingSide: number, -- 0 = rigid, -1 = left wing, 1 = right wing
	hinge: CFrame?,
	fromHinge: CFrame?,
}

type RegisteredEntry = {
	id: number,
	target: CelTarget,
	active: boolean,
}

type ScoredTarget = {
	entry: RegisteredEntry,
	score: number,
}

local MAX_HIGHLIGHTS = 22
local HIGHLIGHT_UPDATE_INTERVAL = 0.12
local DEFAULT_INK_SCALE = 1.15
local DEFAULT_INK_COLOR = Color3.fromRGB(16, 18, 30)
local DEFAULT_OUTLINE_COLOR = Color3.fromRGB(14, 16, 28)
local DEFAULT_FILL_COLOR = Color3.new(1, 1, 1)
local DEFAULT_FILL_TRANSPARENCY = 0.84

local DULL_MATERIALS: { [Enum.Material]: boolean } = {
	[Enum.Material.Plastic] = true,
	[Enum.Material.Slate] = true,
	[Enum.Material.Concrete] = true,
}

local highlightFolder: Folder? = nil
local highlightPool: { Highlight } = {}
local slotEntry: { [number]: RegisteredEntry? } = {}
local entryToSlot: { [RegisteredEntry]: number } = {}
local registeredTargets: { RegisteredEntry } = {}
local nextEntryId = 0
local lastHighlightUpdate = -1

-- Reusable scratch tables to avoid per-update allocations
local scoredScratch: { ScoredTarget } = {}
local desiredSet: { [RegisteredEntry]: boolean } = {}

local function ensureHighlightPool()
	if highlightFolder and highlightFolder.Parent ~= nil and #highlightPool == MAX_HIGHLIGHTS then
		return
	end

	local existing = workspace:FindFirstChild("CelHighlightPool")
	if existing and existing:IsA("Folder") then
		existing:ClearAllChildren()
		highlightFolder = existing
	else
		if existing then
			existing:Destroy()
		end
		local folder = Instance.new("Folder")
		folder.Name = "CelHighlightPool"
		folder.Parent = workspace
		highlightFolder = folder
	end

	table.clear(highlightPool)
	table.clear(slotEntry)
	table.clear(entryToSlot)

	for i = 1, MAX_HIGHLIGHTS do
		local hl = Instance.new("Highlight")
		hl.Name = `CelHighlight_{i}`
		hl.DepthMode = Enum.HighlightDepthMode.Occluded
		hl.OutlineColor = DEFAULT_OUTLINE_COLOR
		hl.OutlineTransparency = 0
		hl.FillColor = DEFAULT_FILL_COLOR
		hl.FillTransparency = DEFAULT_FILL_TRANSPARENCY
		hl.Adornee = nil
		hl.Enabled = false
		hl.Parent = highlightFolder
		highlightPool[i] = hl
	end
end

local function clearSlot(slotIdx: number)
	local prev = slotEntry[slotIdx]
	if prev then
		entryToSlot[prev] = nil
		slotEntry[slotIdx] = nil
	end
	local hl = highlightPool[slotIdx]
	if hl then
		hl.Enabled = false
		hl.Adornee = nil
	end
end

local function applyTargetToSlot(slotIdx: number, entry: RegisteredEntry)
	local hl = highlightPool[slotIdx]
	if not hl then
		return
	end
	local target = entry.target
	slotEntry[slotIdx] = entry
	entryToSlot[entry] = slotIdx

	hl.DepthMode = Enum.HighlightDepthMode.Occluded
	hl.OutlineColor = target.outlineColor or DEFAULT_OUTLINE_COLOR
	hl.OutlineTransparency = 0
	hl.FillColor = target.fillColor or DEFAULT_FILL_COLOR
	hl.FillTransparency = target.fillTransparency or DEFAULT_FILL_TRANSPARENCY
	hl.Adornee = target.instance
	hl.Enabled = true
end

local function colorFromRgb(rgb: { number }): Color3
	return Color3.fromRGB(rgb[1] or 255, rgb[2] or 255, rgb[3] or 255)
end

local function styleBasePart(part: BasePart)
	part.CastShadow = false
	part.Reflectance = 0
	if DULL_MATERIALS[part.Material] then
		part.Material = Enum.Material.SmoothPlastic
	end
end

local CelShading = {}

-- Creates a GPU inverted-hull cartoon ink outline companion part using negative SpecialMesh.Scale.
function CelShading.createInkShell(
	basePart: BasePart,
	parent: Instance,
	thicknessScale: number?,
	inkColor: Color3?
): BasePart
	local s = thicknessScale or DEFAULT_INK_SCALE
	local shell = Instance.new("Part")
	shell.Name = `{basePart.Name}_Ink`
	shell.Color = inkColor or DEFAULT_INK_COLOR
	shell.Material = Enum.Material.SmoothPlastic
	shell.Reflectance = 0
	shell.Transparency = 0
	shell.Anchored = true
	shell.CanCollide = false
	shell.CanTouch = false
	shell.CanQuery = false
	shell.CastShadow = false
	shell.TopSurface = Enum.SurfaceType.Smooth
	shell.BottomSurface = Enum.SurfaceType.Smooth
	shell.CFrame = basePart.CFrame

	local existingMesh = basePart:FindFirstChildOfClass("SpecialMesh")
	local mesh = Instance.new("SpecialMesh")
	mesh.Name = "InkHullMesh"

	if existingMesh then
		shell.Size = basePart.Size
		mesh.MeshType = existingMesh.MeshType
		if existingMesh.MeshType == Enum.MeshType.FileMesh then
			mesh.MeshId = existingMesh.MeshId
		end
		mesh.Offset = existingMesh.Offset
		mesh.Scale = existingMesh.Scale * -s
	elseif basePart:IsA("Part") then
		if basePart.Shape == Enum.PartType.Ball then
			-- Roblox Ball parts render as a true sphere of diameter = min(X, Y, Z)
			local d = math.min(basePart.Size.X, basePart.Size.Y, basePart.Size.Z)
			shell.Size = Vector3.new(d, d, d)
			mesh.MeshType = Enum.MeshType.Sphere
		elseif basePart.Shape == Enum.PartType.Cylinder then
			shell.Size = basePart.Size
			mesh.MeshType = Enum.MeshType.Cylinder
		elseif basePart.Shape == Enum.PartType.Wedge then
			shell.Size = basePart.Size
			mesh.MeshType = Enum.MeshType.Wedge
		else
			shell.Size = basePart.Size
			mesh.MeshType = Enum.MeshType.Brick
		end
		mesh.Scale = Vector3.new(-s, -s, -s)
	elseif basePart:IsA("WedgePart") then
		shell.Size = basePart.Size
		mesh.MeshType = Enum.MeshType.Wedge
		mesh.Scale = Vector3.new(-s, -s, -s)
	else
		shell.Size = basePart.Size
		mesh.MeshType = Enum.MeshType.Brick
		mesh.Scale = Vector3.new(-s, -s, -s)
	end

	mesh.Parent = shell
	shell.Parent = parent
	return shell
end

-- Applies crisp cel-shaded material properties to root and all descendant BaseParts.
function CelShading.styleHierarchy(root: Instance)
	if root:IsA("BasePart") then
		styleBasePart(root)
	end
	for _, desc in root:GetDescendants() do
		if desc:IsA("BasePart") then
			styleBasePart(desc)
		end
	end
end

-- Registers a Model or BasePart into the 22-slot pooled Highlight manager.
-- Returns an idempotent unregister closure.
function CelShading.registerHighlightTarget(target: CelTarget): () -> ()
	ensureHighlightPool()

	nextEntryId += 1
	local entry: RegisteredEntry = {
		id = nextEntryId,
		target = target,
		active = true,
	}
	table.insert(registeredTargets, entry)
	-- Trigger an immediate refresh on the next updateHighlights() call
	lastHighlightUpdate = -1

	return function()
		if not entry.active then
			return
		end
		entry.active = false
		local assignedSlot = entryToSlot[entry]
		if assignedSlot then
			clearSlot(assignedSlot)
		end
		for i = #registeredTargets, 1, -1 do
			if registeredTargets[i] == entry then
				local lastIdx = #registeredTargets
				registeredTargets[i] = registeredTargets[lastIdx]
				registeredTargets[lastIdx] = nil
				break
			end
		end
	end
end

-- Throttled update (~0.12s) that assigns up to 22 pooled Highlights to the closest / highest-priority live targets.
function CelShading.updateHighlights(cameraPos: Vector3)
	if #registeredTargets == 0 then
		return
	end

	local now = os.clock()
	if lastHighlightUpdate >= 0 and (now - lastHighlightUpdate) < HIGHLIGHT_UPDATE_INTERVAL then
		return
	end
	lastHighlightUpdate = now

	ensureHighlightPool()
	table.clear(scoredScratch)
	table.clear(desiredSet)

	-- Collect live targets and prune any destroyed instances in-place
	local i = 1
	while i <= #registeredTargets do
		local entry = registeredTargets[i]
		local inst = entry.target.instance
		if not entry.active or inst.Parent == nil then
			local slotIdx = entryToSlot[entry]
			if slotIdx then
				clearSlot(slotIdx)
			end
			local lastIdx = #registeredTargets
			registeredTargets[i] = registeredTargets[lastIdx]
			registeredTargets[lastIdx] = nil
		else
			local pos = entry.target.getPosition()
			local dist = (pos - cameraPos).Magnitude
			local priority = math.max(0.5, entry.target.priority or 1)
			table.insert(scoredScratch, {
				entry = entry,
				score = dist / priority,
			})
			i += 1
		end
	end

	table.sort(scoredScratch, function(a: ScoredTarget, b: ScoredTarget): boolean
		return a.score < b.score
	end)

	local desiredCount = math.min(#scoredScratch, MAX_HIGHLIGHTS)
	for k = 1, desiredCount do
		desiredSet[scoredScratch[k].entry] = true
	end

	-- Release any slot whose current owner is no longer in the top 22
	for slotIdx = 1, MAX_HIGHLIGHTS do
		local current = slotEntry[slotIdx]
		if current and not desiredSet[current] then
			clearSlot(slotIdx)
		end
	end

	-- Assign newly entering winners to free slots (keeping existing winners in place to prevent flicker)
	local nextFreeSlot = 1
	for k = 1, desiredCount do
		local entry = scoredScratch[k].entry
		local existingSlot = entryToSlot[entry]
		if existingSlot then
			-- Refresh properties in case outline/fill changed dynamically
			applyTargetToSlot(existingSlot, entry)
		else
			while nextFreeSlot <= MAX_HIGHLIGHTS and slotEntry[nextFreeSlot] ~= nil do
				nextFreeSlot += 1
			end
			if nextFreeSlot <= MAX_HIGHLIGHTS then
				applyTargetToSlot(nextFreeSlot, entry)
				nextFreeSlot += 1
			end
		end
	end
end

-- Builds a handcrafted cel-shaded 3D pet Model + CelPetPart animation array (including lockstep ink shells).
function CelShading.buildProceduralCelPet(
	parent: Instance,
	namePrefix: string,
	species: PetCatalog.PetSpecies,
	mutationTint: Color3?,
	scaleMult: number?
): (Model, { CelPetPart })
	local s = scaleMult or 1
	local model = Instance.new("Model")
	model.Name = `{namePrefix}_{species.id}`
	model.Parent = parent

	local bodyCol = colorFromRgb(species.bodyColor)
	local accentCol = colorFromRgb(species.accentColor)
	local wingCol = if species.wingColor
		then colorFromRgb(species.wingColor)
		else bodyCol:Lerp(accentCol, 0.45)
	local bellyCol = bodyCol:Lerp(Color3.new(1, 1, 1), 0.36)
	local darkCol = bodyCol:Lerp(Color3.fromRGB(22, 24, 42), 0.48)
	local eyeBlack = Color3.fromRGB(16, 18, 30)
	local specWhite = Color3.new(1, 1, 1)
	local blushCol = accentCol:Lerp(Color3.fromRGB(255, 126, 162), 0.62)

	if mutationTint then
		bodyCol = bodyCol:Lerp(mutationTint, 0.42)
		accentCol = accentCol:Lerp(mutationTint, 0.55)
		wingCol = wingCol:Lerp(mutationTint, 0.45)
		bellyCol = bellyCol:Lerp(mutationTint, 0.28)
		darkCol = darkCol:Lerp(mutationTint, 0.25)
	end

	local parts: { CelPetPart } = {}
	local coreBodyPart: BasePart? = nil

	local function addPart(
		name: string,
		size: Vector3,
		offset: CFrame,
		color: Color3,
		material: Enum.Material,
		opts: {
			shape: Enum.PartType?,
			ellipsoid: boolean?,
			transparency: number?,
			inkScale: number?,
			wingSide: number?,
			hingePos: Vector3?,
			isCore: boolean?,
		}?
	): BasePart
		local shape = if opts then opts.shape else nil
		local ellipsoid = if opts then opts.ellipsoid == true else false
		local transparency = if opts and opts.transparency then opts.transparency else 0
		local inkScale = if opts then opts.inkScale else nil
		local wingSide = if opts and opts.wingSide then opts.wingSide else 0
		local hingePos = if opts then opts.hingePos else nil

		local scaledSize = size * s
		local scaledOffset = CFrame.new(offset.Position * s) * offset.Rotation

		local p = Instance.new("Part")
		p.Name = `{namePrefix}_{name}`
		p.Size = scaledSize
		p.Color = color
		p.Material = material
		p.Transparency = transparency
		p.Reflectance = 0
		p.Anchored = true
		p.CanCollide = false
		p.CanTouch = false
		p.CanQuery = false
		p.CastShadow = false
		p.TopSurface = Enum.SurfaceType.Smooth
		p.BottomSurface = Enum.SurfaceType.Smooth
		p.CFrame = scaledOffset

		if ellipsoid then
			local m = Instance.new("SpecialMesh")
			m.MeshType = Enum.MeshType.Sphere
			m.Parent = p
		elseif shape then
			p.Shape = shape
		end

		p.Parent = model

		local hingeCf: CFrame? = nil
		local fromHingeCf: CFrame? = nil
		if wingSide ~= 0 and hingePos then
			local scaledHinge = hingePos * s
			hingeCf = CFrame.new(scaledHinge)
			fromHingeCf = CFrame.new(-scaledHinge) * scaledOffset
		end

		local bp: BasePart = p
		table.insert(parts, {
			part = bp,
			offset = scaledOffset,
			baseTransparency = transparency,
			wingSide = wingSide,
			hinge = hingeCf,
			fromHinge = fromHingeCf,
		})

		if inkScale and inkScale > 1.0 then
			local shell = CelShading.createInkShell(p, model, inkScale, DEFAULT_INK_COLOR)
			table.insert(parts, {
				part = shell,
				offset = scaledOffset,
				baseTransparency = 0,
				wingSide = wingSide,
				hinge = hingeCf,
				fromHinge = fromHingeCf,
			})
		end

		if (opts and opts.isCore) or coreBodyPart == nil then
			coreBodyPart = p
		end

		return p
	end

	-- Glossy cartoon eyes with bright white specular dots facing +Z toward the camera!
	local function addCartoonEyes(
		cx: number,
		cy: number,
		cz: number,
		eyeDiameter: number,
		addBlush: boolean?
	)
		for _, side in { -1, 1 } do
			local tag = if side == -1 then "L" else "R"
			addPart(
				`Eye_{tag}`,
				Vector3.new(eyeDiameter, eyeDiameter * 1.12, eyeDiameter * 0.85),
				CFrame.new(side * cx, cy, cz),
				eyeBlack,
				Enum.Material.SmoothPlastic,
				{ ellipsoid = true }
			)
			addPart(
				`EyeSpec_{tag}`,
				Vector3.new(eyeDiameter * 0.42, eyeDiameter * 0.42, eyeDiameter * 0.35),
				CFrame.new(
					side * cx - eyeDiameter * 0.14,
					cy + eyeDiameter * 0.22,
					cz + eyeDiameter * 0.36
				),
				specWhite,
				Enum.Material.Neon,
				{ ellipsoid = true }
			)
			if addBlush then
				addPart(
					`Cheek_{tag}`,
					Vector3.new(eyeDiameter * 0.95, eyeDiameter * 0.48, eyeDiameter * 0.45),
					CFrame.new(
						side * (cx + eyeDiameter * 0.35),
						cy - eyeDiameter * 0.62,
						cz - eyeDiameter * 0.06
					),
					blushCol,
					Enum.Material.SmoothPlastic,
					{ ellipsoid = true }
				)
			end
		end
	end

	local style = species.shapeStyle

	if style == "bird" then
		-- Plump songbird/pigeon body, bright belly, cute orange beak, feathered tail fan, arched flapping wings, crest tuft
		addPart(
			"Body",
			Vector3.new(1.85, 1.5, 2.2),
			CFrame.new(0, 0, 0),
			bodyCol,
			Enum.Material.SmoothPlastic,
			{ ellipsoid = true, inkScale = 1.14, isCore = true }
		)
		addPart(
			"Belly",
			Vector3.new(1.42, 0.98, 1.72),
			CFrame.new(0, -0.34, 0.14),
			bellyCol,
			Enum.Material.SmoothPlastic,
			{ ellipsoid = true }
		)
		addPart(
			"NeckBand",
			Vector3.new(1.22, 0.34, 1.24),
			CFrame.new(0, 0.42, 0.62) * CFrame.Angles(math.rad(16), 0, 0),
			accentCol,
			Enum.Material.Neon,
			{ ellipsoid = true }
		)
		addPart(
			"Head",
			Vector3.new(1.26, 1.18, 1.24),
			CFrame.new(0, 0.84, 0.78),
			bodyCol,
			Enum.Material.SmoothPlastic,
			{ ellipsoid = true, inkScale = 1.15 }
		)
		addCartoonEyes(0.34, 0.92, 1.28, 0.28, true)

		-- Cute orange-gold beak
		local beakCol = Color3.fromRGB(255, 164, 48)
		addPart(
			"BeakUpper",
			Vector3.new(0.42, 0.28, 0.62),
			CFrame.new(0, 0.78, 1.48) * CFrame.Angles(math.rad(8), 0, 0),
			beakCol,
			Enum.Material.SmoothPlastic,
			{ shape = Enum.PartType.Wedge, inkScale = 1.18 }
		)
		addPart(
			"BeakLower",
			Vector3.new(0.32, 0.16, 0.44),
			CFrame.new(0, 0.64, 1.38) * CFrame.Angles(math.rad(-10), 0, 0),
			beakCol:Lerp(Color3.fromRGB(220, 108, 32), 0.35),
			Enum.Material.SmoothPlastic,
			{ inkScale = 1.18 }
		)

		-- Perky crest tuft
		addPart(
			"CrestMain",
			Vector3.new(0.24, 0.62, 0.34),
			CFrame.new(0, 1.54, 0.68) * CFrame.Angles(math.rad(-28), 0, 0),
			accentCol,
			Enum.Material.SmoothPlastic,
			{ ellipsoid = true, inkScale = 1.18 }
		)
		addPart(
			"CrestBack",
			Vector3.new(0.18, 0.46, 0.26),
			CFrame.new(0, 1.42, 0.42) * CFrame.Angles(math.rad(-44), 0, 0),
			wingCol,
			Enum.Material.SmoothPlastic,
			{ ellipsoid = true, inkScale = 1.18 }
		)

		-- Feathered tail fan
		for i = -1, 1 do
			addPart(
				`TailFeather_{i}`,
				Vector3.new(0.52, 0.18, 1.15),
				CFrame.new(i * 0.34, 0.18, -1.35)
					* CFrame.Angles(math.rad(16), math.rad(-i * 22), 0),
				if i == 0 then accentCol else wingCol,
				Enum.Material.SmoothPlastic,
				{ inkScale = 1.18 }
			)
		end

		-- Flapping arched wings
		for _, side in { -1, 1 } do
			local tag = if side == -1 then "L" else "R"
			local hinge = Vector3.new(side * 0.82, 0.24, -0.04)
			addPart(
				`WingBase_{tag}`,
				Vector3.new(1.55, 0.26, 1.18),
				CFrame.new(side * 1.48, 0.30, -0.08)
					* CFrame.Angles(0, side * math.rad(-10), side * math.rad(10)),
				wingCol,
				Enum.Material.SmoothPlastic,
				{ inkScale = 1.16, wingSide = side, hingePos = hinge }
			)
			addPart(
				`WingTip_{tag}`,
				Vector3.new(0.95, 0.22, 0.86),
				CFrame.new(side * 2.42, 0.38, -0.24)
					* CFrame.Angles(0, side * math.rad(-22), side * math.rad(4)),
				accentCol,
				Enum.Material.SmoothPlastic,
				{ inkScale = 1.18, wingSide = side, hingePos = hinge }
			)
		end
	elseif style == "sheep" then
		-- Fluffy cloud-puff cluster body (5+ overlapping spheres), dark-cheek face, floppy ears, glowing wool halo
		addPart(
			"BodyCore",
			Vector3.new(2.05, 1.75, 2.25),
			CFrame.new(0, 0, 0),
			bodyCol,
			Enum.Material.SmoothPlastic,
			{ ellipsoid = true, inkScale = 1.13, isCore = true }
		)
		local puffs = {
			{
				name = "PuffTop",
				sz = Vector3.new(1.55, 1.18, 1.55),
				pos = Vector3.new(0, 0.68, -0.1),
			},
			{
				name = "PuffL",
				sz = Vector3.new(1.32, 1.25, 1.42),
				pos = Vector3.new(-0.78, 0.12, -0.05),
			},
			{
				name = "PuffR",
				sz = Vector3.new(1.32, 1.25, 1.42),
				pos = Vector3.new(0.78, 0.12, -0.05),
			},
			{
				name = "PuffBack",
				sz = Vector3.new(1.48, 1.22, 1.32),
				pos = Vector3.new(0, 0.18, -0.82),
			},
			{
				name = "PuffChest",
				sz = Vector3.new(1.42, 1.12, 1.15),
				pos = Vector3.new(0, -0.15, 0.72),
			},
		}
		for _, pf in puffs do
			addPart(
				pf.name,
				pf.sz,
				CFrame.new(pf.pos),
				bodyCol,
				Enum.Material.SmoothPlastic,
				{ ellipsoid = true, inkScale = 1.14 }
			)
		end

		-- Cute dark-cheek head + wool bangs
		local faceCol = Color3.fromRGB(68, 62, 88)
		addPart(
			"Head",
			Vector3.new(1.12, 1.04, 1.1),
			CFrame.new(0, 0.28, 1.24),
			faceCol,
			Enum.Material.SmoothPlastic,
			{ ellipsoid = true, inkScale = 1.15 }
		)
		addPart(
			"Forelock",
			Vector3.new(0.95, 0.56, 0.78),
			CFrame.new(0, 0.76, 1.16),
			bodyCol,
			Enum.Material.SmoothPlastic,
			{ ellipsoid = true, inkScale = 1.16 }
		)
		addCartoonEyes(0.3, 0.34, 1.72, 0.26, true)

		-- Floppy ears + subtle flapping ear-cloud wings
		for _, side in { -1, 1 } do
			local tag = if side == -1 then "L" else "R"
			local earHinge = Vector3.new(side * 0.52, 0.38, 1.12)
			addPart(
				`Ear_{tag}`,
				Vector3.new(0.68, 0.3, 0.42),
				CFrame.new(side * 0.82, 0.24, 1.12) * CFrame.Angles(0, 0, side * math.rad(-26)),
				faceCol:Lerp(blushCol, 0.22),
				Enum.Material.SmoothPlastic,
				{ ellipsoid = true, inkScale = 1.18, wingSide = side, hingePos = earHinge }
			)
		end

		-- 4 cute tucked stubby hooves
		for _, sx in { -1, 1 } do
			for _, sz in { -1, 1 } do
				addPart(
					`Hoof_{sx}_{sz}`,
					Vector3.new(0.36, 0.52, 0.36),
					CFrame.new(sx * 0.52, -0.92, sz * 0.54),
					faceCol,
					Enum.Material.SmoothPlastic,
					{ inkScale = 1.18 }
				)
			end
		end

		-- Glowing wool halo floating above head!
		for h = 0, 5 do
			local ang = h * math.pi / 3
			addPart(
				`Halo_{h}`,
				Vector3.new(0.46, 0.16, 0.22),
				CFrame.new(math.cos(ang) * 0.68, 1.48, 0.92 + math.sin(ang) * 0.58)
					* CFrame.Angles(0, -ang + math.pi * 0.5, 0),
				accentCol,
				Enum.Material.Neon
			)
		end
	elseif style == "balloon" then
		-- Diamond festival-kite / lantern body, cute face, ribbon tassels, twin flapping side streamers
		addPart(
			"KiteCore",
			Vector3.new(1.85, 1.85, 1.25),
			CFrame.new(0, 0.15, 0) * CFrame.Angles(0, 0, math.rad(45)),
			bodyCol,
			Enum.Material.SmoothPlastic,
			{ inkScale = 1.14, isCore = true }
		)
		addPart(
			"LanternGlowBand",
			Vector3.new(1.38, 1.38, 1.34),
			CFrame.new(0, 0.15, 0) * CFrame.Angles(0, 0, math.rad(45)),
			accentCol,
			Enum.Material.Neon,
			{ transparency = 0.12 }
		)
		addPart(
			"TopCap",
			Vector3.new(0.76, 0.32, 0.76),
			CFrame.new(0, 1.52, 0),
			darkCol,
			Enum.Material.SmoothPlastic,
			{ inkScale = 1.16 }
		)
		addPart(
			"TopFinial",
			Vector3.new(0.38, 0.38, 0.38),
			CFrame.new(0, 1.82, 0),
			accentCol,
			Enum.Material.Neon,
			{ shape = Enum.PartType.Ball }
		)
		addCartoonEyes(0.36, 0.24, 0.72, 0.28, true)

		-- Twin flapping side festival streamers
		for _, side in { -1, 1 } do
			local tag = if side == -1 then "L" else "R"
			local hinge = Vector3.new(side * 1.12, 0.15, 0)
			addPart(
				`StreamerA_{tag}`,
				Vector3.new(1.15, 0.26, 0.42),
				CFrame.new(side * 1.65, 0.08, -0.1)
					* CFrame.Angles(0, side * math.rad(-16), side * math.rad(-14)),
				wingCol,
				Enum.Material.SmoothPlastic,
				{ inkScale = 1.18, wingSide = side, hingePos = hinge }
			)
			addPart(
				`StreamerB_{tag}`,
				Vector3.new(0.88, 0.2, 0.32),
				CFrame.new(side * 2.38, -0.14, -0.26)
					* CFrame.Angles(0, side * math.rad(-24), side * math.rad(-26)),
				accentCol,
				Enum.Material.Neon,
				{ wingSide = side, hingePos = hinge }
			)
		end

		-- Hanging diamond ribbon tassel tail
		for tIdx = 1, 3 do
			local ty = -1.15 - tIdx * 0.56
			local tz = -tIdx * 0.28
			addPart(
				`Tassel_{tIdx}`,
				Vector3.new(0.46, 0.46, 0.2),
				CFrame.new(0, ty, tz) * CFrame.Angles(math.rad(16), 0, math.rad(45)),
				if tIdx % 2 == 1 then accentCol else wingCol,
				if tIdx == 3 then Enum.Material.Neon else Enum.Material.SmoothPlastic,
				{ inkScale = 1.18 }
			)
		end
	elseif style == "whale" then
		-- Chubby sky-whale body, bright belly, wide tail fluke, flapping pectoral fins, water-sparkle spout!
		addPart(
			"Body",
			Vector3.new(2.15, 1.75, 3.05),
			CFrame.new(0, 0.05, 0.15),
			bodyCol,
			Enum.Material.SmoothPlastic,
			{ ellipsoid = true, inkScale = 1.13, isCore = true }
		)
		addPart(
			"Belly",
			Vector3.new(1.82, 0.92, 2.55),
			CFrame.new(0, -0.44, 0.26),
			bellyCol,
			Enum.Material.SmoothPlastic,
			{ ellipsoid = true }
		)
		-- Cute wide-set whale eyes on front cheeks
		addCartoonEyes(0.74, 0.14, 1.32, 0.3, true)

		-- Tapered tail stalk + wide horizontal fluke
		addPart(
			"TailStalk",
			Vector3.new(1.02, 0.82, 1.35),
			CFrame.new(0, -0.02, -1.62) * CFrame.Angles(math.rad(10), 0, 0),
			bodyCol,
			Enum.Material.SmoothPlastic,
			{ ellipsoid = true, inkScale = 1.15 }
		)
		for _, side in { -1, 1 } do
			local tag = if side == -1 then "L" else "R"
			addPart(
				`Fluke_{tag}`,
				Vector3.new(1.25, 0.24, 0.92),
				CFrame.new(side * 0.68, 0.16, -2.32)
					* CFrame.Angles(math.rad(12), side * math.rad(-26), 0),
				wingCol,
				Enum.Material.SmoothPlastic,
				{ ellipsoid = true, inkScale = 1.16 }
			)
		end

		-- Flapping pectoral fins
		for _, side in { -1, 1 } do
			local tag = if side == -1 then "L" else "R"
			local hinge = Vector3.new(side * 0.96, -0.26, 0.35)
			addPart(
				`Fin_{tag}`,
				Vector3.new(1.38, 0.24, 0.88),
				CFrame.new(side * 1.56, -0.34, 0.24)
					* CFrame.Angles(0, side * math.rad(-18), side * math.rad(-16)),
				wingCol,
				Enum.Material.SmoothPlastic,
				{ ellipsoid = true, inkScale = 1.16, wingSide = side, hingePos = hinge }
			)
		end

		-- Cute glowing water-sparkle spout fountain on top!
		addPart(
			"SpoutStem",
			Vector3.new(0.24, 0.72, 0.24),
			CFrame.new(0, 1.2, 0.45),
			accentCol,
			Enum.Material.Neon,
			{ ellipsoid = true }
		)
		for _, side in { -1, 1 } do
			addPart(
				`SpoutDrop_{side}`,
				Vector3.new(0.46, 0.34, 0.34),
				CFrame.new(side * 0.38, 1.58, 0.45) * CFrame.Angles(0, 0, side * math.rad(-35)),
				accentCol,
				Enum.Material.Neon,
				{ ellipsoid = true }
			)
		end
	elseif style == "ray" then
		-- Sleek manta-ray diamond body, sweeping neon-edged wings, twin horn fins, long electric whip tail
		addPart(
			"Body",
			Vector3.new(2.05, 0.68, 2.35),
			CFrame.new(0, 0, 0.1),
			bodyCol,
			Enum.Material.SmoothPlastic,
			{ ellipsoid = true, inkScale = 1.14, isCore = true }
		)
		addPart(
			"DorsalStripe",
			Vector3.new(0.42, 0.24, 1.85),
			CFrame.new(0, 0.3, 0.05),
			accentCol,
			Enum.Material.Neon,
			{ ellipsoid = true }
		)
		-- Twin cephalic front lobes
		for _, side in { -1, 1 } do
			addPart(
				`HornFin_{side}`,
				Vector3.new(0.32, 0.26, 0.85),
				CFrame.new(side * 0.56, -0.04, 1.28) * CFrame.Angles(0, side * math.rad(14), 0),
				wingCol,
				Enum.Material.SmoothPlastic,
				{ inkScale = 1.18 }
			)
		end
		addCartoonEyes(0.56, 0.26, 0.88, 0.26, false)

		-- Sweeping manta wings with glowing neon trailing edges
		for _, side in { -1, 1 } do
			local tag = if side == -1 then "L" else "R"
			local hinge = Vector3.new(side * 0.82, 0.0, 0.08)
			addPart(
				`RayWing_{tag}`,
				Vector3.new(1.85, 0.24, 1.55),
				CFrame.new(side * 1.65, 0.04, -0.06)
					* CFrame.Angles(0, side * math.rad(-20), side * math.rad(6)),
				bodyCol:Lerp(wingCol, 0.45),
				Enum.Material.SmoothPlastic,
				{ inkScale = 1.16, wingSide = side, hingePos = hinge }
			)
			addPart(
				`RayEdge_{tag}`,
				Vector3.new(1.52, 0.18, 0.34),
				CFrame.new(side * 2.15, 0.12, -0.58)
					* CFrame.Angles(0, side * math.rad(-32), side * math.rad(8)),
				accentCol,
				Enum.Material.Neon,
				{ wingSide = side, hingePos = hinge }
			)
		end

		-- Long electric whip tail
		addPart(
			"WhipTailA",
			Vector3.new(0.32, 0.24, 1.55),
			CFrame.new(0, -0.02, -1.65),
			darkCol,
			Enum.Material.SmoothPlastic,
			{ inkScale = 1.18 }
		)
		addPart(
			"WhipTailB",
			Vector3.new(0.18, 0.18, 1.35),
			CFrame.new(0, 0.04, -2.85) * CFrame.Angles(math.rad(8), 0, 0),
			accentCol,
			Enum.Material.Neon
		)
	elseif style == "dragon" then
		-- Fierce-cute snout, twin golden horns, swept wings, spiky neon back crest, curled tail
		addPart(
			"Body",
			Vector3.new(1.75, 1.45, 2.38),
			CFrame.new(0, 0, 0),
			bodyCol,
			Enum.Material.SmoothPlastic,
			{ ellipsoid = true, inkScale = 1.14, isCore = true }
		)
		addPart(
			"BellyArmor",
			Vector3.new(1.24, 0.65, 1.95),
			CFrame.new(0, -0.46, 0.12),
			bellyCol,
			Enum.Material.SmoothPlastic,
			{ ellipsoid = true }
		)
		addPart(
			"Head",
			Vector3.new(1.32, 1.12, 1.38),
			CFrame.new(0, 0.72, 1.12),
			bodyCol,
			Enum.Material.SmoothPlastic,
			{ ellipsoid = true, inkScale = 1.15 }
		)
		addPart(
			"Snout",
			Vector3.new(0.84, 0.58, 0.88),
			CFrame.new(0, 0.56, 1.78),
			bodyCol:Lerp(bellyCol, 0.18),
			Enum.Material.SmoothPlastic,
			{ inkScale = 1.16 }
		)
		addCartoonEyes(0.42, 0.86, 1.62, 0.28, false)

		-- Twin golden horns
		local hornGold = Color3.fromRGB(255, 214, 76)
		for _, side in { -1, 1 } do
			addPart(
				`Horn_{side}`,
				Vector3.new(0.24, 0.92, 0.24),
				CFrame.new(side * 0.44, 1.46, 0.88)
					* CFrame.Angles(math.rad(-32), 0, side * math.rad(-18)),
				hornGold,
				Enum.Material.SmoothPlastic,
				{ inkScale = 1.18 }
			)
		end

		-- Spiky neon back crest
		for sp = 0, 2 do
			addPart(
				`Spine_{sp}`,
				Vector3.new(0.22, 0.52 - sp * 0.06, 0.42),
				CFrame.new(0, 0.82 - sp * 0.08, 0.25 - sp * 0.62)
					* CFrame.Angles(math.rad(-20), 0, 0),
				accentCol,
				Enum.Material.Neon
			)
		end

		-- Swept dragon wings (wingSide = +-1)
		for _, side in { -1, 1 } do
			local tag = if side == -1 then "L" else "R"
			local hinge = Vector3.new(side * 0.78, 0.34, 0.08)
			addPart(
				`DragonWingArm_{tag}`,
				Vector3.new(1.75, 0.24, 0.34),
				CFrame.new(side * 1.56, 0.58, 0.12)
					* CFrame.Angles(0, side * math.rad(-16), side * math.rad(16)),
				darkCol,
				Enum.Material.SmoothPlastic,
				{ inkScale = 1.18, wingSide = side, hingePos = hinge }
			)
			addPart(
				`DragonWingWeb_{tag}`,
				Vector3.new(1.85, 0.16, 1.28),
				CFrame.new(side * 1.68, 0.36, -0.34)
					* CFrame.Angles(0, side * math.rad(-22), side * math.rad(12)),
				wingCol,
				Enum.Material.SmoothPlastic,
				{ inkScale = 1.16, wingSide = side, hingePos = hinge }
			)
		end

		-- Curled tail + neon spade tip
		addPart(
			"TailMid",
			Vector3.new(0.62, 0.56, 1.25),
			CFrame.new(0, 0.1, -1.52) * CFrame.Angles(math.rad(16), 0, 0),
			bodyCol,
			Enum.Material.SmoothPlastic,
			{ ellipsoid = true, inkScale = 1.16 }
		)
		addPart(
			"TailSpade",
			Vector3.new(0.64, 0.24, 0.64),
			CFrame.new(0, 0.42, -2.28) * CFrame.Angles(math.rad(28), math.rad(45), 0),
			accentCol,
			Enum.Material.Neon
		)
	elseif style == "jelly" then
		-- Luminous dome bell, glowing rim ring, adorable face, flapping side frills, trailing neon tentacles
		addPart(
			"BellOuter",
			Vector3.new(2.25, 1.62, 2.25),
			CFrame.new(0, 0.42, 0),
			bodyCol,
			Enum.Material.SmoothPlastic,
			{ ellipsoid = true, inkScale = 1.13, isCore = true }
		)
		addPart(
			"BellCoreGlow",
			Vector3.new(1.38, 1.05, 1.38),
			CFrame.new(0, 0.48, 0),
			accentCol,
			Enum.Material.Neon,
			{ ellipsoid = true, transparency = 0.25 }
		)
		addCartoonEyes(0.44, 0.36, 1.02, 0.28, true)

		-- Glowing scalloped rim ring around bell skirt
		for r = 0, 5 do
			local ang = r * math.pi / 3
			addPart(
				`RimRuffle_{r}`,
				Vector3.new(0.68, 0.28, 0.68),
				CFrame.new(math.cos(ang) * 0.92, -0.22, math.sin(ang) * 0.92),
				accentCol,
				Enum.Material.Neon,
				{ ellipsoid = true }
			)
		end

		-- Flapping translucent-accent side bell frills for swim pulse
		for _, side in { -1, 1 } do
			local tag = if side == -1 then "L" else "R"
			local hinge = Vector3.new(side * 0.95, -0.15, 0)
			addPart(
				`Frill_{tag}`,
				Vector3.new(0.86, 0.22, 0.72),
				CFrame.new(side * 1.32, -0.24, 0) * CFrame.Angles(0, 0, side * math.rad(-22)),
				wingCol,
				Enum.Material.Neon,
				{ transparency = 0.14, wingSide = side, hingePos = hinge }
			)
		end

		-- 4 trailing neon ribbon tentacles
		local tentacleOffsets = {
			Vector3.new(-0.52, -1.15, 0.32),
			Vector3.new(0.52, -1.25, 0.28),
			Vector3.new(-0.32, -1.42, -0.45),
			Vector3.new(0.36, -1.08, -0.48),
		}
		for idx, tPos in tentacleOffsets do
			addPart(
				`Tentacle_{idx}`,
				Vector3.new(0.2, 1.48 + (idx % 2) * 0.36, 0.2),
				CFrame.new(tPos) * CFrame.Angles(math.rad(-12), 0, math.rad((idx - 2.5) * 6)),
				if idx % 2 == 1 then accentCol else wingCol,
				Enum.Material.Neon,
				{ ellipsoid = true }
			)
		end
	else
		-- "fox" (Prism Fox): sleek fox body & head, big pointed tipped ears, twin glowing aurora tails!
		addPart(
			"Body",
			Vector3.new(1.48, 1.24, 2.2),
			CFrame.new(0, 0, 0),
			bodyCol,
			Enum.Material.SmoothPlastic,
			{ ellipsoid = true, inkScale = 1.14, isCore = true }
		)
		addPart(
			"ChestRuff",
			Vector3.new(1.26, 0.98, 1.05),
			CFrame.new(0, 0.08, 0.78),
			bellyCol,
			Enum.Material.SmoothPlastic,
			{ ellipsoid = true, inkScale = 1.15 }
		)
		addPart(
			"Head",
			Vector3.new(1.28, 1.08, 1.22),
			CFrame.new(0, 0.72, 1.02),
			bodyCol,
			Enum.Material.SmoothPlastic,
			{ ellipsoid = true, inkScale = 1.15 }
		)
		addPart(
			"Snout",
			Vector3.new(0.62, 0.46, 0.76),
			CFrame.new(0, 0.54, 1.62),
			bellyCol,
			Enum.Material.SmoothPlastic,
			{ ellipsoid = true, inkScale = 1.16 }
		)
		addPart(
			"Nose",
			Vector3.new(0.22, 0.18, 0.2),
			CFrame.new(0, 0.62, 1.98),
			eyeBlack,
			Enum.Material.SmoothPlastic,
			{ ellipsoid = true }
		)
		addCartoonEyes(0.36, 0.82, 1.52, 0.28, true)

		-- Big pointed fox ears with glowing neon tips
		for _, side in { -1, 1 } do
			local tag = if side == -1 then "L" else "R"
			addPart(
				`Ear_{tag}`,
				Vector3.new(0.42, 0.86, 0.34),
				CFrame.new(side * 0.46, 1.44, 0.92)
					* CFrame.Angles(math.rad(10), 0, side * math.rad(-14)),
				bodyCol,
				Enum.Material.SmoothPlastic,
				{ shape = Enum.PartType.Wedge, inkScale = 1.18 }
			)
			addPart(
				`EarTip_{tag}`,
				Vector3.new(0.22, 0.46, 0.16),
				CFrame.new(side * 0.48, 1.48, 1.04)
					* CFrame.Angles(math.rad(10), 0, side * math.rad(-14)),
				accentCol,
				Enum.Material.Neon
			)
		end

		-- Flapping aurora ribbon wisps at shoulders so Prism Fox dances in flight
		for _, side in { -1, 1 } do
			local tag = if side == -1 then "L" else "R"
			local hinge = Vector3.new(side * 0.74, 0.24, 0.24)
			addPart(
				`AuroraWisp_{tag}`,
				Vector3.new(1.18, 0.18, 0.56),
				CFrame.new(side * 1.28, 0.28, 0.08)
					* CFrame.Angles(0, side * math.rad(-18), side * math.rad(12)),
				wingCol,
				Enum.Material.Neon,
				{ transparency = 0.12, wingSide = side, hingePos = hinge }
			)
		end

		-- Twin glowing aurora fox tails!
		for _, side in { -1, 1 } do
			local tag = if side == -1 then "L" else "R"
			addPart(
				`TailBase_{tag}`,
				Vector3.new(0.68, 0.62, 1.42),
				CFrame.new(side * 0.48, 0.46, -1.48)
					* CFrame.Angles(math.rad(28), side * math.rad(-22), 0),
				if side == -1 then accentCol else wingCol,
				Enum.Material.SmoothPlastic,
				{ ellipsoid = true, inkScale = 1.16 }
			)
			addPart(
				`TailTip_{tag}`,
				Vector3.new(0.56, 0.52, 0.96),
				CFrame.new(side * 0.88, 0.94, -2.26)
					* CFrame.Angles(math.rad(38), side * math.rad(-28), 0),
				if side == -1 then wingCol else accentCol,
				Enum.Material.Neon,
				{ ellipsoid = true }
			)
		end
	end

	-- Mutation shimmer emitter on core part when mutated (Gold / Diamond / Rainbow / Aurora)
	if mutationTint and coreBodyPart then
		local sparkle = Instance.new("ParticleEmitter")
		sparkle.Name = "MutationSparkle"
		sparkle.Color = ColorSequence.new(Color3.new(1, 1, 1), mutationTint)
		sparkle.LightEmission = 1
		sparkle.LightInfluence = 0
		sparkle.Rate = 7
		sparkle.Lifetime = NumberRange.new(0.55, 1.0)
		sparkle.Speed = NumberRange.new(1.0, 2.8)
		sparkle.SpreadAngle = Vector2.new(180, 180)
		sparkle.Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.34 * s),
			NumberSequenceKeypoint.new(0.5, 0.22 * s),
			NumberSequenceKeypoint.new(1, 0),
		})
		sparkle.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.1),
			NumberSequenceKeypoint.new(1, 1),
		})
		sparkle.Parent = coreBodyPart
	end

	if coreBodyPart then
		model.PrimaryPart = coreBodyPart
	end

	CelShading.styleHierarchy(model)
	return model, parts
end

return CelShading
