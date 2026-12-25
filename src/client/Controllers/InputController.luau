--!strict
-- Dual-mode HUD & controls:
--   * ON FOOT (Lobby / Sky Islands, default): free walking + ProximityPrompts, cash pill and a
--     compact Lobby Status Pill (world, String Lv, pen income, launch prompt, LOBBY return).
--   * KITE FLIGHT (setFlightActive(true)): character locked, flight widgets shown, Q / LAND exits.
-- Flight has two actions + one button:
--   * Move Mouse = STEER (A/D, gamepad stick, and the mobile STEER pad work silently as backups)
--   * Hold Left-Click / Space = CLIMB, release = GLIDE (mobile: hold the CLIMB button)
--   * REEL IN button on screen (desktop AND mobile; R / ButtonX are silent shortcuts)
-- Binds to Kaif's PlayerGui/HUD if present; otherwise builds the fallback simulator-style flight
-- HUD below (pure GuiObjects, zero image assets): cash medallion, zone crest, vertical island
-- tracker, 4-slot pet carry tray, chunky REEL IN button, event ribbon, and touch controls.

local ContextActionService = game:GetService("ContextActionService")
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterGui = game:GetService("StarterGui")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local FlightConfig = require(Shared.Config.FlightConfig)
local FlightTuning = require(Shared.FlightTuning)

local SoundEffects = require(script.Parent.Parent.Util.SoundEffects)

export type InputSnapshot = {
	steerX: number,
	climbing: boolean,
	active: boolean,
}

export type CaughtSlot = {
	color: Color3,
	value: number,
	label: string,
}

export type IslandMilestone = {
	name: string, -- full crest / banner name ("BREEZE MEADOW")
	shortName: string, -- tracker callout name ("BREEZE")
	altitude: number,
	color: Color3,
	bonus: number,
}

export type TelemetryData = {
	altitude: number,
	layerName: string,
	zoneIndex: number,
	isPvP: boolean,
	carryCount: number,
	carryCap: number,
	cash: number,
	mode: string,
	climbing: boolean,
	atCap: boolean,
	caughtSlots: { CaughtSlot },
	discoveredIslands: { [number]: boolean },
	isFlying: boolean,
	stringLevel: number,
	penCashPerSec: number,
	currentWorld: number,
	pendingPenCash: number,
	windPower: number,
	carryLevel: number,
	reelLevel: number,
	penSlots: number,
}

export type Callbacks = {
	onReel: (() -> ())?,
	onExitFlight: (() -> ())?,
	onReturnLobby: (() -> ())?,
	-- 1 = String, 2 = Carry, 3 = Reel, 4 = Pen slot (server validates cost & max level)
	onRequestUpgrade: ((kind: number) -> ())?,
	-- Studio-only silent test helpers (no on-screen hints)
	onCycleCarry: (() -> ())?,
	onTriggerGust: (() -> ())?,
	onToggleFreeCamera: ((free: boolean) -> ())?,
	onDebugAddCash: (() -> ())?,
	onDebugLevelUp: (() -> ())?,
}

type Palette = {
	top: Color3,
	bottom: Color3,
	lip: Color3,
}

-- A chunky 3D simulator card: darker lip 4px below, 2-stop gradient face, top gloss, ink strokes
type Tactile = {
	root: GuiObject,
	face: Frame,
	lip: Frame,
	gradient: UIGradient,
	gloss: Frame,
}

type PetSlotUi = {
	root: Frame,
	scale: UIScale,
	socket: Frame,
	socketStroke: UIStroke,
	card: Tactile,
	label: TextLabel,
	icon: Frame,
	iconGradient: UIGradient,
	valueChip: Frame,
	valueLabel: TextLabel,
	filled: boolean,
	color: Color3?,
	value: number,
	text: string,
}

type TrackerNodeUi = {
	root: Frame,
	scale: UIScale,
	glow: Frame,
	gradient: UIGradient,
	discovered: boolean?,
}

type UpgradeRowUi = {
	kind: number,
	nameLabel: TextLabel,
	descLabel: TextLabel,
	button: TextButton,
	buttonCard: Tactile,
	buttonLabel: TextLabel,
	scale: UIScale,
	cost: number?, -- nil = MAXED
	lastClick: number,
}

local LOCAL_PLAYER = Players.LocalPlayer
local FLIGHT_SINK_ACTION = "FlyakiteFlightKeys"
local SINK_PRIORITY = Enum.ContextActionPriority.High.Value + 50
local TOUCH_DRAG_MAX_PX = 84
local GAMEPAD_DEADZONE = 0.12
-- Mouse reaches full steer at 65% of the half-screen: small hand moves = direct, responsive turns
local MOUSE_FULL_STEER_FRAC = 0.65
-- Hint line fades out once the player has held CLIMB for this many seconds in total
local HINT_FADE_AFTER_CLIMB_SECONDS = 3

-- Simulator style tokens: chunky Cartoon for headers/numbers/buttons, Builder Sans for body copy
local FONT = Enum.Font.Cartoon
local FONT_BODY = Enum.Font.BuilderSansBold
local INK = Color3.fromRGB(16, 22, 38)
local WHITE = Color3.new(1, 1, 1)
local LIP = 4
local PRESS_DEPTH = 3
local GLOSS_TRANSPARENCY = 0.82
local CARD_STROKE = 3
local TEXT_STROKE = 2

local COLOR_GOLD = Color3.fromRGB(255, 210, 64)
local COLOR_PVP = "#FF705C"
local COLOR_ALT_CAP = Color3.fromRGB(255, 150, 70)

-- Mirrors PenSystem's max levels so maxed rows read MAXED before the server says so
local MAX_STRING_LEVEL = 60
local MAX_CARRY_LEVEL = 9
local MAX_REEL_LEVEL = 20
local MAX_PEN_SLOTS = 8
local REEL_PCT_PER_LEVEL = 15
local UPGRADE_CARD_SIZE = Vector2.new(540, 452)
local UPGRADE_CLICK_COOLDOWN = 0.18

local PET_SLOT_COUNT = 4
local SLOT_SIZE = 60
local SLOT_GAP = 8
local TRAY_PAD = 12
local TRAY_HEIGHT = 80
local TRAY_WIDTH = PET_SLOT_COUNT * SLOT_SIZE + (PET_SLOT_COUNT - 1) * SLOT_GAP + TRAY_PAD * 2
local DOCK_GAP = 14
local REEL_DESKTOP = Vector2.new(200, 64)
local REEL_TOUCH = Vector2.new(150, 56)
local DOCK_BOTTOM = 18

local function palette(top: Color3, bottom: Color3, lip: Color3): Palette
	return { top = top, bottom = bottom, lip = lip }
end

local PAL_CASH =
	palette(Color3.fromRGB(46, 232, 122), Color3.fromRGB(20, 168, 88), Color3.fromRGB(10, 110, 56))
local PAL_COIN = palette(
	Color3.fromRGB(255, 238, 112),
	Color3.fromRGB(246, 168, 34),
	Color3.fromRGB(178, 104, 12)
)
local PAL_NAVY =
	palette(Color3.fromRGB(58, 72, 122), Color3.fromRGB(28, 36, 68), Color3.fromRGB(12, 16, 30))
local PAL_GLASS =
	palette(Color3.fromRGB(48, 62, 104), Color3.fromRGB(22, 30, 56), Color3.fromRGB(10, 14, 26))
local PAL_SKY_TRACK =
	palette(Color3.fromRGB(70, 44, 150), Color3.fromRGB(60, 170, 240), Color3.fromRGB(14, 20, 48))
local PAL_LAND =
	palette(Color3.fromRGB(255, 132, 108), Color3.fromRGB(226, 62, 52), Color3.fromRGB(140, 28, 24))
local PAL_UPGRADE = palette(
	Color3.fromRGB(118, 196, 255),
	Color3.fromRGB(58, 118, 236),
	Color3.fromRGB(24, 56, 140)
)
local PAL_DISABLED =
	palette(Color3.fromRGB(112, 120, 142), Color3.fromRGB(78, 84, 104), Color3.fromRGB(42, 46, 60))
local PAL_CLIMB =
	palette(Color3.fromRGB(255, 214, 84), Color3.fromRGB(246, 138, 30), Color3.fromRGB(170, 78, 10))
-- REEL IN: 0 empty (slate-blue) · 1 pets aboard (gold) · 2 full (fiery orange) · 3 reeling (emerald)
local PAL_REEL: { [number]: Palette } = {
	[0] = palette(
		Color3.fromRGB(104, 126, 176),
		Color3.fromRGB(62, 80, 124),
		Color3.fromRGB(34, 44, 74)
	),
	[1] = palette(
		Color3.fromRGB(255, 232, 96),
		Color3.fromRGB(245, 166, 35),
		Color3.fromRGB(176, 108, 14)
	),
	[2] = palette(
		Color3.fromRGB(255, 168, 74),
		Color3.fromRGB(255, 88, 30),
		Color3.fromRGB(170, 50, 12)
	),
	[3] = palette(
		Color3.fromRGB(46, 232, 122),
		Color3.fromRGB(20, 168, 88),
		Color3.fromRGB(10, 110, 56)
	),
}
local REEL_GLOW: { [number]: Color3 } = {
	[0] = Color3.fromRGB(120, 150, 220),
	[1] = Color3.fromRGB(255, 214, 72),
	[2] = Color3.fromRGB(255, 120, 40),
	[3] = Color3.fromRGB(60, 240, 140),
}

local callbacks: Callbacks = {}
local islands: { IslandMilestone } = {}
-- Tracker top (the crown node sits below this so the track spans 0m -> 8,000m)
local trackerTopAltitude = 0
-- false = ON FOOT in the Lobby / Sky Island (walking + prompts), true = kite flight mode
local flightActive = false

-- Held input sources (tracked individually so releasing one never clobbers another)
local mouseClimbHeld = false
local keyClimbHeld = false
local gamepadClimbHeld = false
local touchClimbInput: InputObject? = nil
local touchClimbIsMouse = false

local steerLeftHeld = false
local steerRightHeld = false
local gamepadSteerX = 0
local mouseMovedSinceFocus = true
local freeCameraMode = false

local touchSteerInput: InputObject? = nil
local touchSteerIsMouse = false
local touchSteerOriginX = 0
local touchSteerX = 0

local playerControls: { Enable: (any) -> (), Disable: (any) -> () }? = nil

-- Fallback HUD references
local hudGui: ScreenGui? = nil
local hudTouchContainer: Frame? = nil
local hudSteerKnob: Frame? = nil
local hudClimb: Tactile? = nil
local hudHintLabel: TextLabel? = nil
local hudHintStroke: UIStroke? = nil

local hudCashLabel: TextLabel? = nil
local hudCashScale: UIScale? = nil

local hudCrestRoot: Frame? = nil
local hudCrest: Tactile? = nil
local hudCrestGem: UIGradient? = nil
local hudZoneLabel: TextLabel? = nil
local hudAltLabel: TextLabel? = nil

local hudTracker: Frame? = nil
local hudTrackerWell: Frame? = nil
local hudTrackerFill: Frame? = nil
local hudTrackerMarker: Frame? = nil
local hudCallout: Frame? = nil
local hudCalloutName: TextLabel? = nil
local hudCalloutUp: TextLabel? = nil
local trackerNodes: { TrackerNodeUi } = {}

local hudTray: Frame? = nil
local hudTrayScale: UIScale? = nil
local hudTrayOverflow: TextLabel? = nil
local petSlots: { PetSlotUi } = {}

local hudReelBtn: TextButton? = nil
local hudReel: Tactile? = nil
local hudReelLabel: TextLabel? = nil
local hudReelGlow: Frame? = nil
local hudReelScale: UIScale? = nil
local reelPressInput: InputObject? = nil

local hudLandBtn: TextButton? = nil
local hudLandLabel: TextLabel? = nil
local hudLobbyPill: Frame? = nil
local hudLobbyScale: UIScale? = nil
local hudLobbyCard: Tactile? = nil
local hudLobbyInfo: TextLabel? = nil
local hudLobbyPrompt: TextLabel? = nil
local hudLobbyReturnBtn: TextButton? = nil
local lobbyInfoText = ""
local lobbyPromptText = ""
local lobbyWorldShown = -1

local hudBanner: Frame? = nil
local hudBannerCard: Tactile? = nil
local hudBannerTails: { Frame } = {}
local hudBannerTitle: TextLabel? = nil
local hudBannerSub: TextLabel? = nil
local hudBannerScale: UIScale? = nil
local bannerToken = 0

local hudUpgradesBtn: TextButton? = nil
local hudUpgradesScale: UIScale? = nil
local hudUpgradesModal: TextButton? = nil -- full-screen scrim (click outside the card closes)
local hudUpgradesCardScale: UIScale? = nil
local hudUpgradesFitScale: UIScale? = nil
local hudUpgradesCash: TextLabel? = nil
local hudUpgradesNote: TextLabel? = nil
local upgradeRows: { UpgradeRowUi } = {}
local upgradesOpen = false
local upgradesKey = ""
local lastTelemetry: TelemetryData? = nil

local boundHoldBtn: GuiButton? = nil
local boundReelBtn: GuiButton? = nil
local boundSteerZone: GuiObject? = nil

-- HUD state caches (avoid redundant property writes every frame)
local reelStateKey = -1
local reelText = ""
local lastCash: number? = nil
local cashText = ""
local crestKey = ""
local altText = ""
local calloutIndex = -1
local calloutText = ""
local trackerFrac = -1
local overflowCount = -1
local slotCapShown = -1
local climbPressedShown = false
local climbSecondsTotal = 0
local hintFaded = false
local lastTelemetryClock = os.clock()

local function isTouchPreferred(): boolean
	return UserInputService.PreferredInput == Enum.PreferredInput.Touch
end

local function hasBoundTouchControls(): boolean
	return boundHoldBtn ~= nil or boundSteerZone ~= nil
end

local function setKnob(x: number)
	if hudSteerKnob then
		hudSteerKnob.Position = UDim2.fromScale(0.5 + x * 0.34, 0.6)
	end
end

local function clearAllHeldInputs()
	mouseClimbHeld = false
	keyClimbHeld = false
	gamepadClimbHeld = false
	touchClimbInput = nil
	touchClimbIsMouse = false
	steerLeftHeld = false
	steerRightHeld = false
	gamepadSteerX = 0
	touchSteerInput = nil
	touchSteerIsMouse = false
	touchSteerX = 0
	mouseMovedSinceFocus = false
	setKnob(0)
end

local function handleFlightKeysAction(
	_actionName: string,
	inputState: Enum.UserInputState,
	inputObject: InputObject
): Enum.ContextActionResult
	-- Allow normal typing when a chat/code TextBox is focused
	if UserInputService:GetFocusedTextBox() ~= nil then
		return Enum.ContextActionResult.Pass
	end

	local isDown = (inputState == Enum.UserInputState.Begin)
	local isUp = (inputState == Enum.UserInputState.End or inputState == Enum.UserInputState.Cancel)
	if not isDown and not isUp then
		return Enum.ContextActionResult.Sink
	end

	local kc = inputObject.KeyCode
	if kc == Enum.KeyCode.Space or kc == Enum.KeyCode.W or kc == Enum.KeyCode.Up then
		keyClimbHeld = isDown
	elseif kc == Enum.KeyCode.A or kc == Enum.KeyCode.Left then
		steerLeftHeld = isDown
	elseif kc == Enum.KeyCode.D or kc == Enum.KeyCode.Right then
		steerRightHeld = isDown
	end

	return Enum.ContextActionResult.Sink
end

local function shouldLockMovement(): boolean
	return flightActive and not freeCameraMode
end

local function applyMovementLock(locked: boolean)
	if locked then
		ContextActionService:BindActionAtPriority(
			FLIGHT_SINK_ACTION,
			handleFlightKeysAction,
			false,
			SINK_PRIORITY,
			Enum.KeyCode.Space,
			Enum.KeyCode.W,
			Enum.KeyCode.A,
			Enum.KeyCode.S,
			Enum.KeyCode.D,
			Enum.KeyCode.Up,
			Enum.KeyCode.Down,
			Enum.KeyCode.Left,
			Enum.KeyCode.Right
		)
		if playerControls then
			pcall(function()
				(playerControls :: any):Disable()
			end)
		end
	else
		ContextActionService:UnbindAction(FLIGHT_SINK_ACTION)
		if playerControls then
			pcall(function()
				(playerControls :: any):Enable()
			end)
		end
	end

	-- Only hide Roblox default thumbstick if we actually have flight touch controls bound
	if isTouchPreferred() and hasBoundTouchControls() then
		GuiService.TouchControlsEnabled = not locked
	else
		GuiService.TouchControlsEnabled = true
	end
end

--------------------------------------------------------------------------------------------------
-- Style primitives (pure GuiObjects: no image assets that could fail to load)
--------------------------------------------------------------------------------------------------

local function corner(parent: Instance, radius: UDim)
	local c = Instance.new("UICorner")
	c.CornerRadius = radius
	c.Parent = parent
end

local function addStroke(
	parent: Instance,
	thickness: number,
	color: Color3,
	transparency: number?
): UIStroke
	local s = Instance.new("UIStroke")
	s.Thickness = thickness
	s.Color = color
	s.Transparency = transparency or 0
	s.LineJoinMode = Enum.LineJoinMode.Round
	s.Parent = parent
	return s
end

local function verticalSequence(top: Color3, bottom: Color3): ColorSequence
	return ColorSequence.new(top, bottom)
end

local function addGradient(parent: Instance, top: Color3, bottom: Color3): UIGradient
	local g = Instance.new("UIGradient")
	g.Rotation = 90 -- keypoint 0 at the top, 1 at the bottom
	g.Color = verticalSequence(top, bottom)
	g.Parent = parent
	return g
end

local function makeFrame(parent: Instance, name: string, color: Color3): Frame
	local f = Instance.new("Frame")
	f.Name = name
	f.BackgroundColor3 = color
	f.BorderSizePixel = 0
	f.Active = false
	f.Parent = parent
	return f
end

local function makeText(
	parent: Instance,
	name: string,
	text: string,
	maxSize: number,
	color: Color3,
	align: Enum.TextXAlignment,
	strokeThickness: number?,
	font: Enum.Font?
): (TextLabel, UIStroke)
	local lbl = Instance.new("TextLabel")
	lbl.Name = name
	lbl.BackgroundTransparency = 1
	lbl.Font = font or FONT
	lbl.Text = text
	lbl.TextColor3 = color
	lbl.TextSize = maxSize
	lbl.TextScaled = true
	lbl.TextWrapped = true
	lbl.TextXAlignment = align
	lbl.AutoLocalize = false
	lbl.ZIndex = 3
	lbl.Parent = parent
	local limit = Instance.new("UITextSizeConstraint")
	limit.MaxTextSize = maxSize
	limit.MinTextSize = 11
	limit.Parent = lbl
	local s = addStroke(lbl, strokeThickness or TEXT_STROKE, INK)
	return lbl, s
end

local function setPalette(t: Tactile, pal: Palette)
	t.gradient.Color = verticalSequence(pal.top, pal.bottom)
	t.lip.BackgroundColor3 = pal.lip
end

-- root is sized to include the lip: face = full width x (height - LIP), lip peeks LIP px below
local function buildTactile(root: GuiObject, radius: UDim, pal: Palette): Tactile
	root.BackgroundTransparency = 1
	root.BorderSizePixel = 0

	local lip = makeFrame(root, "Lip", pal.lip)
	lip.Position = UDim2.fromOffset(0, LIP)
	lip.Size = UDim2.new(1, 0, 1, -LIP)
	lip.ZIndex = 1
	corner(lip, radius)
	addStroke(lip, CARD_STROKE, INK)

	local face = makeFrame(root, "Face", WHITE)
	face.Size = UDim2.new(1, 0, 1, -LIP)
	face.ZIndex = 2
	corner(face, radius)
	local grad = addGradient(face, pal.top, pal.bottom)
	addStroke(face, CARD_STROKE, INK)

	local gloss = makeFrame(face, "Gloss", WHITE)
	gloss.Position = UDim2.fromOffset(5, 3)
	gloss.Size = UDim2.new(1, -10, 0.36, 0)
	gloss.BackgroundTransparency = GLOSS_TRANSPARENCY
	gloss.ZIndex = 1
	corner(gloss, radius)

	return { root = root, face = face, lip = lip, gradient = grad, gloss = gloss }
end

local function setPressed(t: Tactile, pressed: boolean)
	t.face.Position = UDim2.fromOffset(0, if pressed then PRESS_DEPTH else 0)
end

-- 1.0 -> peak -> 1.0 juicy pop (a newer pop cancels the chained settle of an older one)
local function popScale(scale: UIScale, from: number, peak: number, upTime: number)
	scale.Scale = from
	local up = TweenService:Create(
		scale,
		TweenInfo.new(upTime, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
		{ Scale = peak }
	)
	up.Completed:Once(function(state: Enum.PlaybackState)
		if state == Enum.PlaybackState.Completed then
			TweenService:Create(
				scale,
				TweenInfo.new(0.22, Enum.EasingStyle.Back, Enum.EasingDirection.Out),
				{ Scale = 1 }
			):Play()
		end
	end)
	up:Play()
end

local function formatCash(amount: number): string
	local n = math.floor(amount + 0.5)
	local s: string
	if n >= 1000000 then
		s = string.format("%.1fM", n / 1000000)
	elseif n >= 1000 then
		s = string.format("%.1fK", n / 1000)
	else
		return `${n}`
	end
	return "$" .. string.gsub(s, "%.0([KM])$", "%1")
end

--------------------------------------------------------------------------------------------------
-- Layout (desktop dock vs touch thumbs) & touch binding
--------------------------------------------------------------------------------------------------

local function hintText(): string
	if isTouchPreferred() then
		return "Drag STEER to Steer  •  Hold CLIMB to Climb"
	end
	return "Move Mouse to Steer  •  Hold Click to Climb"
end

-- Desktop: [pet tray][REEL IN] centered at the bottom, tracker right-center.
-- Touch: STEER pad bottom-left, CLIMB + REEL IN bottom-right, tray squeezed between them,
-- tracker shortened up top so it never collides with the thumb buttons.
local function layoutForInput()
	local gui = hudGui
	if not gui then
		return
	end
	local touch = isTouchPreferred()
	local width = gui.AbsoluteSize.X

	if hudLandLabel then
		hudLandLabel.Text = if touch then "LAND" else "LAND [Q]"
	end
	lobbyPromptText = "" -- re-render the touch/desktop specific lobby prompt

	if hudHintLabel then
		hudHintLabel.Text = hintText()
		hudHintLabel.Position = if touch
			then UDim2.new(0.5, 0, 1, -152)
			else UDim2.new(0.5, 0, 1, -(DOCK_BOTTOM + TRAY_HEIGHT + LIP + 10))
	end

	local tracker = hudTracker
	if tracker then
		if touch then
			tracker.AnchorPoint = Vector2.new(1, 0)
			tracker.Position = UDim2.new(1, -20, 0, 76)
			tracker.Size = UDim2.new(0, 24, 0.5, -40)
		else
			tracker.AnchorPoint = Vector2.new(1, 0.5)
			tracker.Position = UDim2.new(1, -24, 0.44, 0)
			tracker.Size = UDim2.fromOffset(24, 270)
		end
	end

	local dockWidth = TRAY_WIDTH + DOCK_GAP + REEL_DESKTOP.X
	local tray = hudTray
	local trayScale = hudTrayScale
	if tray and trayScale then
		if touch then
			-- Fit between the STEER pad (right edge ~224px) and REEL IN (left edge ~W-296px)
			local avail = width - 224 - 296
			trayScale.Scale = math.clamp((avail - 16) / TRAY_WIDTH, 0.5, 0.85)
			tray.Position = UDim2.new(0, 224 + avail / 2, 1, -16)
		else
			trayScale.Scale = 1
			tray.Position = UDim2.new(0.5, -dockWidth / 2 + TRAY_WIDTH / 2, 1, -DOCK_BOTTOM)
		end
	end

	local fit = hudUpgradesFitScale
	if fit then
		local h = gui.AbsoluteSize.Y
		fit.Scale = math.clamp(
			math.min((width - 32) / UPGRADE_CARD_SIZE.X, (h - 32) / (UPGRADE_CARD_SIZE.Y + LIP)),
			0.5,
			1
		)
	end

	local btn = hudReelBtn
	if btn then
		if touch then
			btn.AnchorPoint = Vector2.new(1, 1)
			btn.Position = UDim2.new(1, -146, 1, -24)
			btn.Size = UDim2.fromOffset(REEL_TOUCH.X, REEL_TOUCH.Y + LIP)
		else
			btn.AnchorPoint = Vector2.new(0.5, 1)
			btn.Position = UDim2.new(0.5, dockWidth / 2 - REEL_DESKTOP.X / 2, 1, -(DOCK_BOTTOM + 8))
			btn.Size = UDim2.fromOffset(REEL_DESKTOP.X, REEL_DESKTOP.Y + LIP)
		end
	end
end

local function updateTouchVisibility()
	local touch = isTouchPreferred()
	if hudTouchContainer then
		hudTouchContainer.Visible = touch and shouldLockMovement()
	end
	layoutForInput()
	if shouldLockMovement() and hasBoundTouchControls() then
		GuiService.TouchControlsEnabled = not touch
	else
		GuiService.TouchControlsEnabled = true
	end
end

local function bindTouchControls(holdBtn: GuiButton?, reelBtn: GuiButton?, steerZone: GuiObject?)
	if holdBtn and holdBtn ~= boundHoldBtn then
		boundHoldBtn = holdBtn
		holdBtn.InputBegan:Connect(function(input: InputObject)
			if input.UserInputType == Enum.UserInputType.Touch then
				touchClimbInput = input
				touchClimbIsMouse = false
			elseif input.UserInputType == Enum.UserInputType.MouseButton1 then
				touchClimbInput = input
				touchClimbIsMouse = true
			end
		end)
	end

	if reelBtn and reelBtn ~= boundReelBtn then
		boundReelBtn = reelBtn
		reelBtn.Activated:Connect(function()
			SoundEffects.playUiClick()
			if callbacks.onReel then
				callbacks.onReel()
			end
		end)
	end

	if steerZone and steerZone ~= boundSteerZone then
		boundSteerZone = steerZone
		steerZone.InputBegan:Connect(function(input: InputObject)
			if touchSteerInput ~= nil then
				return
			end
			if
				input.UserInputType == Enum.UserInputType.Touch
				or input.UserInputType == Enum.UserInputType.MouseButton1
			then
				touchSteerInput = input
				touchSteerIsMouse = input.UserInputType == Enum.UserInputType.MouseButton1
				touchSteerOriginX = input.Position.X
				touchSteerX = 0
			end
		end)
	end

	updateTouchVisibility()
end

local function tryBindProductionHud(playerGui: PlayerGui): boolean
	local hud = playerGui:FindFirstChild("HUD")
	if not hud or not hud:IsA("ScreenGui") then
		return false
	end
	local bottomRight = hud:FindFirstChild("BottomRight")
	local bottomLeft = hud:FindFirstChild("BottomLeft")
	local holdBtn = if bottomRight then bottomRight:FindFirstChild("HoldClimbBtn") else nil
	local reelBtn = if bottomRight then bottomRight:FindFirstChild("ReelBtn") else nil
	local steerZone = if bottomLeft then bottomLeft:FindFirstChild("SteerZone") else nil

	local validHold = if holdBtn and holdBtn:IsA("GuiButton") then holdBtn else nil
	local validReel = if reelBtn and reelBtn:IsA("GuiButton") then reelBtn else nil
	local validSteer = if steerZone and steerZone:IsA("GuiObject") then steerZone else nil

	if validHold or validReel or validSteer then
		bindTouchControls(validHold, validReel, validSteer)
		if hudGui then
			hudGui.Enabled = false
		end
		return true
	end
	return false
end

--------------------------------------------------------------------------------------------------
-- Fallback HUD builders
--------------------------------------------------------------------------------------------------

-- Top-left: emerald cash pill with a chunky gold coin badge overlapping its left edge
local function buildCashPill(gui: ScreenGui)
	local root = makeFrame(gui, "CashPill", WHITE)
	root.AnchorPoint = Vector2.new(0.5, 0.5)
	root.Position = UDim2.fromOffset(36 + 88, 14 + 25)
	root.Size = UDim2.fromOffset(176, 46 + LIP)
	local pill = buildTactile(root, UDim.new(1, 0), PAL_CASH)

	local scale = Instance.new("UIScale")
	scale.Parent = root
	hudCashScale = scale

	local cashLbl = makeText(pill.face, "CashLabel", "$0", 30, WHITE, Enum.TextXAlignment.Left)
	cashLbl.Position = UDim2.fromOffset(36, 4)
	cashLbl.Size = UDim2.new(1, -50, 1, -8)
	hudCashLabel = cashLbl

	local coinRoot = makeFrame(root, "CoinBadge", WHITE)
	coinRoot.AnchorPoint = Vector2.new(0.5, 0.5)
	coinRoot.Position = UDim2.new(0, 4, 0.5, -1)
	coinRoot.Size = UDim2.fromOffset(56, 56 + LIP)
	coinRoot.ZIndex = 5
	local coin = buildTactile(coinRoot, UDim.new(1, 0), PAL_COIN)

	local ring = makeFrame(coin.face, "Ring", WHITE)
	ring.BackgroundTransparency = 1
	ring.AnchorPoint = Vector2.new(0.5, 0.5)
	ring.Position = UDim2.fromScale(0.5, 0.5)
	ring.Size = UDim2.fromScale(0.68, 0.68)
	ring.ZIndex = 2
	corner(ring, UDim.new(1, 0))
	addStroke(ring, 2.5, Color3.fromRGB(196, 116, 14), 0.1)

	local dollar = makeText(coin.face, "Symbol", "$", 30, WHITE, Enum.TextXAlignment.Center)
	dollar.Size = UDim2.fromScale(1, 1)
	dollar.Position = UDim2.fromOffset(0, 1)
end

-- Top-center: compact navy crest with zone gem, zone name, and gold altitude chip
local function buildZoneCrest(gui: ScreenGui)
	local root = makeFrame(gui, "ZoneCrest", WHITE)
	root.AnchorPoint = Vector2.new(0.5, 0)
	root.Position = UDim2.new(0.5, 0, 0, 14)
	root.Size = UDim2.fromOffset(310, 46 + LIP)
	local crest = buildTactile(root, UDim.new(1, 0), PAL_NAVY)
	hudCrestRoot = root
	hudCrest = crest

	local gem = makeFrame(crest.face, "ZoneGem", WHITE)
	gem.AnchorPoint = Vector2.new(0, 0.5)
	gem.Position = UDim2.new(0, 12, 0.5, 0)
	gem.Size = UDim2.fromOffset(20, 20)
	gem.ZIndex = 2
	corner(gem, UDim.new(1, 0))
	addStroke(gem, TEXT_STROKE, INK)
	hudCrestGem = addGradient(gem, WHITE, COLOR_GOLD)
	local gemShine = makeFrame(gem, "Shine", WHITE)
	gemShine.Position = UDim2.fromOffset(4, 3)
	gemShine.Size = UDim2.fromOffset(7, 5)
	gemShine.BackgroundTransparency = 0.25
	corner(gemShine, UDim.new(1, 0))

	local zoneLbl =
		makeText(crest.face, "ZoneLabel", "ROOFTOPS", 19, WHITE, Enum.TextXAlignment.Left)
	zoneLbl.RichText = true
	zoneLbl.Position = UDim2.fromOffset(40, 6)
	zoneLbl.Size = UDim2.new(1, -40 - 92, 1, -12)
	hudZoneLabel = zoneLbl

	local chip = makeFrame(crest.face, "AltChip", INK)
	chip.AnchorPoint = Vector2.new(1, 0.5)
	chip.Position = UDim2.new(1, -7, 0.5, 0)
	chip.Size = UDim2.fromOffset(82, 32)
	chip.BackgroundTransparency = 0.2
	chip.ZIndex = 2
	corner(chip, UDim.new(1, 0))
	addStroke(chip, 1.5, COLOR_GOLD, 0.45)

	local altLbl = makeText(chip, "AltLabel", "0m", 22, COLOR_GOLD, Enum.TextXAlignment.Center)
	altLbl.Position = UDim2.fromOffset(6, 3)
	altLbl.Size = UDim2.new(1, -12, 1, -6)
	hudAltLabel = altLbl
end

-- Number of evenly spaced track segments (one extra segment above the crown node when the
-- tracker top altitude reaches past the last island, e.g. Aurora 5,000m -> 8,000m)
local function trackerSegments(): number
	local n = #islands
	if n >= 1 and trackerTopAltitude > islands[n].altitude then
		return n
	end
	return math.max(1, n - 1)
end

local function trackerFraction(altitude: number): number
	local n = #islands
	if n < 1 or altitude <= islands[1].altitude then
		return 0
	end
	local segs = trackerSegments()
	-- Piecewise-linear so milestone nodes sit evenly spaced along the track
	for i = 2, n do
		local a = islands[i - 1].altitude
		local b = islands[i].altitude
		if altitude < b then
			return ((i - 2) + (altitude - a) / math.max(b - a, 1)) / segs
		end
	end
	local last = islands[n].altitude
	if trackerTopAltitude > last then
		local over = math.clamp((altitude - last) / (trackerTopAltitude - last), 0, 1)
		return math.min(1, ((n - 1) + over) / segs)
	end
	return 1
end

local function nodeFraction(index: number): number
	local n = #islands
	if n < 2 and trackerTopAltitude <= 0 then
		return 0
	end
	return (index - 1) / trackerSegments()
end

local function rebuildTrackerNodes()
	local well = hudTrackerWell
	if not well then
		return
	end
	for _, node in trackerNodes do
		node.root:Destroy()
	end
	table.clear(trackerNodes)
	calloutIndex = -1

	for i, island in islands do
		local isCrown = i == #islands and #islands > 1
		local root = makeFrame(well, `Node{i}`, WHITE)
		root.BackgroundTransparency = 1
		root.AnchorPoint = Vector2.new(0.5, 0.5)
		root.Position = UDim2.fromScale(0.5, 1 - nodeFraction(i))
		root.Size = UDim2.fromOffset(if isCrown then 30 else 24, if isCrown then 30 else 24)
		root.ZIndex = 4

		local scale = Instance.new("UIScale")
		scale.Parent = root

		local glow = makeFrame(root, "Glow", COLOR_GOLD)
		glow.AnchorPoint = Vector2.new(0.5, 0.5)
		glow.Position = UDim2.fromScale(0.5, 0.5)
		glow.Size = UDim2.new(1, 14, 1, 14)
		glow.BackgroundTransparency = 1
		glow.ZIndex = 1
		corner(glow, UDim.new(1, 0))

		local dot = makeFrame(root, "Dot", WHITE)
		dot.AnchorPoint = Vector2.new(0.5, 0.5)
		dot.Position = UDim2.fromScale(0.5, 0.5)
		dot.Size = UDim2.fromScale(1, 1)
		dot.ZIndex = 2
		corner(dot, UDim.new(1, 0))
		addStroke(dot, CARD_STROKE, INK)
		local top = if isCrown then COLOR_GOLD else island.color:Lerp(WHITE, 0.45)
		local grad = addGradient(dot, top, island.color)

		if isCrown then
			-- Gold-magenta crown star: a white diamond gem inside the top node
			local star = makeFrame(dot, "Star", WHITE)
			star.AnchorPoint = Vector2.new(0.5, 0.5)
			star.Position = UDim2.fromScale(0.5, 0.5)
			star.Size = UDim2.fromOffset(11, 11)
			star.Rotation = 45
			star.ZIndex = 2
			corner(star, UDim.new(0, 2))
			addStroke(star, 1.5, INK)
		else
			local shine = makeFrame(dot, "Shine", WHITE)
			shine.Position = UDim2.fromScale(0.2, 0.14)
			shine.Size = UDim2.fromScale(0.34, 0.24)
			shine.BackgroundTransparency = 0.3
			shine.ZIndex = 2
			corner(shine, UDim.new(1, 0))
		end

		table.insert(trackerNodes, {
			root = root,
			scale = scale,
			glow = glow,
			gradient = grad,
			discovered = nil,
		})
	end
end

-- Right side: Bubble-Gum-Sim-style vertical island height tracker with milestone nodes
local function buildIslandTracker(gui: ScreenGui)
	local root = makeFrame(gui, "IslandTracker", WHITE)
	root.AnchorPoint = Vector2.new(1, 0.5)
	root.Position = UDim2.new(1, -24, 0.44, 0)
	root.Size = UDim2.fromOffset(24, 270)
	root.BackgroundTransparency = 1
	hudTracker = root

	local track = makeFrame(root, "Track", WHITE)
	track.Size = UDim2.new(1, 0, 1, LIP)
	local trackCard = buildTactile(track, UDim.new(1, 0), PAL_SKY_TRACK)
	trackCard.face.BackgroundTransparency = 0.08
	trackCard.gloss.Size = UDim2.new(0.36, 0, 1, -10)
	trackCard.gloss.Position = UDim2.fromOffset(4, 5)

	-- Inner well (4px inset) hosts fill, nodes and marker so they share one coordinate space
	local well = makeFrame(root, "Well", WHITE)
	well.BackgroundTransparency = 1
	well.Position = UDim2.fromOffset(4, 4)
	well.Size = UDim2.new(1, -8, 1, -8)
	well.ZIndex = 3
	hudTrackerWell = well

	local fill = makeFrame(well, "Fill", WHITE)
	fill.AnchorPoint = Vector2.new(0, 1)
	fill.Position = UDim2.fromScale(0, 1)
	fill.Size = UDim2.fromScale(1, 0)
	fill.ZIndex = 1
	corner(fill, UDim.new(1, 0))
	addGradient(fill, Color3.fromRGB(255, 255, 214), Color3.fromRGB(255, 190, 36))
	local fillShine = makeFrame(fill, "Shine", WHITE)
	fillShine.Position = UDim2.fromOffset(2, 2)
	fillShine.Size = UDim2.new(0.4, 0, 1, -4)
	fillShine.BackgroundTransparency = 0.55
	corner(fillShine, UDim.new(1, 0))
	hudTrackerFill = fill

	-- "You are here" kite marker (white diamond) riding the top of the fill
	local marker = makeFrame(well, "KiteMarker", WHITE)
	marker.AnchorPoint = Vector2.new(0.5, 0.5)
	marker.Position = UDim2.fromScale(0.5, 1)
	marker.Size = UDim2.fromOffset(17, 17)
	marker.Rotation = 45
	marker.ZIndex = 8
	corner(marker, UDim.new(0, 4))
	addStroke(marker, CARD_STROKE, INK)
	addGradient(marker, WHITE, Color3.fromRGB(150, 228, 255))
	hudTrackerMarker = marker

	-- Callout tag to the LEFT of the next undiscovered island ("BREEZE 180m" / "72m UP!")
	local callout = makeFrame(root, "NextIslandCallout", WHITE)
	callout.AnchorPoint = Vector2.new(1, 0.5)
	callout.Size = UDim2.fromOffset(112, 44 + LIP)
	callout.Visible = false
	callout.ZIndex = 6
	local calloutCard = buildTactile(callout, UDim.new(0, 12), PAL_NAVY)
	local pointer = makeFrame(callout, "Pointer", PAL_NAVY.bottom)
	pointer.AnchorPoint = Vector2.new(0.5, 0.5)
	pointer.Position = UDim2.new(1, 0, 0.5, -LIP / 2)
	pointer.Size = UDim2.fromOffset(12, 12)
	pointer.Rotation = 45
	pointer.ZIndex = 1
	corner(pointer, UDim.new(0, 2))
	addStroke(pointer, CARD_STROKE, INK)

	local nameLbl = makeText(calloutCard.face, "Name", "", 15, WHITE, Enum.TextXAlignment.Center)
	nameLbl.Position = UDim2.fromOffset(8, 4)
	nameLbl.Size = UDim2.new(1, -16, 0.5, -3)
	local upLbl = makeText(calloutCard.face, "Up", "", 16, COLOR_GOLD, Enum.TextXAlignment.Center)
	upLbl.Position = UDim2.new(0, 8, 0.5, -1)
	upLbl.Size = UDim2.new(1, -16, 0.5, -3)
	hudCallout = callout
	hudCalloutName = nameLbl
	hudCalloutUp = upLbl

	rebuildTrackerNodes()
end

-- Bottom dock: 4 frosted-glass pet sockets that pop into glossy rarity cards when filled
local function buildPetTray(gui: ScreenGui)
	local root = makeFrame(gui, "PetTray", WHITE)
	root.AnchorPoint = Vector2.new(0.5, 1)
	root.Size = UDim2.fromOffset(TRAY_WIDTH, TRAY_HEIGHT + LIP)
	local tray = buildTactile(root, UDim.new(0, 20), PAL_GLASS)
	tray.face.BackgroundTransparency = 0.1
	tray.lip.BackgroundTransparency = 0.1
	local trayScale = Instance.new("UIScale")
	trayScale.Parent = root
	hudTray = root
	hudTrayScale = trayScale

	for i = 1, PET_SLOT_COUNT do
		local slot = makeFrame(tray.face, `PetSlot{i}`, WHITE)
		slot.BackgroundTransparency = 1
		slot.AnchorPoint = Vector2.new(0.5, 0.5)
		slot.Position =
			UDim2.new(0, TRAY_PAD + SLOT_SIZE / 2 + (i - 1) * (SLOT_SIZE + SLOT_GAP), 0.5, -1)
		slot.Size = UDim2.fromOffset(SLOT_SIZE, SLOT_SIZE)
		slot.ZIndex = 2
		local slotScale = Instance.new("UIScale")
		slotScale.Parent = slot

		-- Empty: dark frosted glass socket
		local socket = makeFrame(slot, "Socket", Color3.fromRGB(8, 12, 26))
		socket.Size = UDim2.fromScale(1, 1)
		socket.BackgroundTransparency = 0.35
		corner(socket, UDim.new(0, 14))
		local socketStroke = addStroke(socket, CARD_STROKE, INK, 0.15)
		local socketGloss = makeFrame(socket, "Gloss", WHITE)
		socketGloss.Position = UDim2.fromOffset(5, 4)
		socketGloss.Size = UDim2.new(1, -10, 0.32, 0)
		socketGloss.BackgroundTransparency = 0.9
		corner(socketGloss, UDim.new(0, 10))
		local socketDot = makeFrame(socket, "Dot", WHITE)
		socketDot.AnchorPoint = Vector2.new(0.5, 0.5)
		socketDot.Position = UDim2.fromScale(0.5, 0.55)
		socketDot.Size = UDim2.fromOffset(10, 10)
		socketDot.BackgroundTransparency = 0.82
		corner(socketDot, UDim.new(1, 0))

		-- Filled: glossy rarity card with a cute pet face icon, name and value chip
		local cardRoot = makeFrame(slot, "PetCard", WHITE)
		cardRoot.Size = UDim2.fromScale(1, 1)
		cardRoot.Visible = false
		cardRoot.ZIndex = 2
		local card = buildTactile(cardRoot, UDim.new(0, 14), PAL_COIN)

		local label = makeText(card.face, "PetName", "", 12, WHITE, Enum.TextXAlignment.Center, 1.5)
		label.Position = UDim2.fromOffset(4, 3)
		label.Size = UDim2.new(1, -8, 0, 14)

		local icon = makeFrame(card.face, "PetIcon", WHITE)
		icon.AnchorPoint = Vector2.new(0.5, 0.5)
		icon.Position = UDim2.new(0.5, 0, 0.5, 3)
		icon.Size = UDim2.fromOffset(26, 24)
		icon.ZIndex = 2
		corner(icon, UDim.new(1, 0))
		addStroke(icon, TEXT_STROKE, INK)
		local iconGradient = addGradient(icon, WHITE, COLOR_GOLD)
		for side = -1, 1, 2 do
			local eye = makeFrame(icon, "Eye", INK)
			eye.AnchorPoint = Vector2.new(0.5, 0.5)
			eye.Position = UDim2.new(0.5, side * 5, 0.5, 0)
			eye.Size = UDim2.fromOffset(4, 6)
			eye.ZIndex = 3
			corner(eye, UDim.new(1, 0))
		end

		local chip = makeFrame(cardRoot, "ValueChip", INK)
		chip.AnchorPoint = Vector2.new(0.5, 0.5)
		chip.Position = UDim2.new(0.5, 0, 1, -LIP)
		chip.Size = UDim2.fromOffset(46, 18)
		chip.ZIndex = 4
		corner(chip, UDim.new(1, 0))
		addStroke(chip, TEXT_STROKE, COLOR_GOLD)
		local valueLabel =
			makeText(chip, "Value", "", 14, COLOR_GOLD, Enum.TextXAlignment.Center, 1)
		valueLabel.Position = UDim2.fromOffset(3, 1)
		valueLabel.Size = UDim2.new(1, -6, 1, -2)

		table.insert(petSlots, {
			root = slot,
			scale = slotScale,
			socket = socket,
			socketStroke = socketStroke,
			card = card,
			label = label,
			icon = icon,
			iconGradient = iconGradient,
			valueChip = chip,
			valueLabel = valueLabel,
			filled = false,
			color = nil,
			value = 0,
			text = "",
		})
	end

	local overflow = makeText(root, "Overflow", "", 16, COLOR_GOLD, Enum.TextXAlignment.Center)
	overflow.AnchorPoint = Vector2.new(1, 0)
	overflow.Position = UDim2.new(1, 6, 0, -12)
	overflow.Size = UDim2.fromOffset(40, 20)
	overflow.ZIndex = 6
	overflow.Visible = false
	hudTrayOverflow = overflow
end

-- Chunky 3D glossy REEL IN button (Active GuiButton => its click is gameProcessed, never CLIMB)
local function buildReelButton(gui: ScreenGui): TextButton
	local btn = Instance.new("TextButton")
	btn.Name = "ReelBtn"
	btn.Text = ""
	btn.AutoLocalize = false
	btn.AutoButtonColor = false
	btn.Active = true
	btn.Selectable = true
	btn.ZIndex = 4
	btn.Parent = gui

	local glow = makeFrame(btn, "Glow", REEL_GLOW[1])
	glow.AnchorPoint = Vector2.new(0.5, 0.5)
	glow.Position = UDim2.new(0.5, 0, 0.5, LIP / 2)
	glow.Size = UDim2.new(1, 18, 1, 16)
	glow.BackgroundTransparency = 1
	glow.ZIndex = 0
	corner(glow, UDim.new(0, 26))

	local reel = buildTactile(btn, UDim.new(0, 18), PAL_REEL[0])
	local label = makeText(reel.face, "Label", "REEL IN", 28, WHITE, Enum.TextXAlignment.Center)
	label.Position = UDim2.fromOffset(12, 8)
	label.Size = UDim2.new(1, -24, 1, -16)

	local scale = Instance.new("UIScale")
	scale.Parent = btn

	btn.InputBegan:Connect(function(input: InputObject)
		if
			input.UserInputType == Enum.UserInputType.MouseButton1
			or input.UserInputType == Enum.UserInputType.Touch
		then
			reelPressInput = input
			setPressed(reel, true)
		end
	end)
	btn.MouseLeave:Connect(function()
		reelPressInput = nil
		setPressed(reel, false)
	end)

	hudReelBtn = btn
	hudReel = reel
	hudReelLabel = label
	hudReelGlow = glow
	hudReelScale = scale
	return btn
end

-- Top-right flight-only "LAND [Q]" button (clean exit from kite mode at any time)
local function buildLandButton(gui: ScreenGui)
	local btn = Instance.new("TextButton")
	btn.Name = "LandBtn"
	btn.Text = ""
	btn.AutoLocalize = false
	btn.AutoButtonColor = false
	btn.Active = true
	btn.Selectable = true
	btn.AnchorPoint = Vector2.new(1, 0)
	btn.Position = UDim2.new(1, -18, 0, 14)
	btn.Size = UDim2.fromOffset(128, 44 + LIP)
	btn.ZIndex = 4
	btn.Visible = false
	btn.Parent = gui
	local card = buildTactile(btn, UDim.new(1, 0), PAL_LAND)
	local label = makeText(card.face, "Label", "LAND [Q]", 22, WHITE, Enum.TextXAlignment.Center)
	label.Position = UDim2.fromOffset(10, 6)
	label.Size = UDim2.new(1, -20, 1, -12)

	btn.InputBegan:Connect(function(input: InputObject)
		if
			input.UserInputType == Enum.UserInputType.MouseButton1
			or input.UserInputType == Enum.UserInputType.Touch
		then
			setPressed(card, true)
		end
	end)
	btn.InputEnded:Connect(function()
		setPressed(card, false)
	end)
	btn.MouseLeave:Connect(function()
		setPressed(card, false)
	end)
	btn.Activated:Connect(function()
		if flightActive and callbacks.onExitFlight then
			SoundEffects.playUiClick()
			callbacks.onExitFlight()
		end
	end)

	hudLandBtn = btn
	hudLandLabel = label
end

-- Top-center on-foot Lobby Status Pill: world name, String Lv, pen income + launch prompt,
-- with a gold LOBBY quick-return button when standing on Sky Islands (worlds 2..5).
local function buildLobbyPill(gui: ScreenGui)
	local root = makeFrame(gui, "LobbyPill", WHITE)
	root.AnchorPoint = Vector2.new(0.5, 0)
	root.Position = UDim2.new(0.5, 0, 0, 14)
	root.Size = UDim2.fromOffset(460, 60 + LIP)
	root.Visible = false
	local card = buildTactile(root, UDim.new(0, 22), PAL_NAVY)
	local scale = Instance.new("UIScale")
	scale.Parent = root

	local info = makeText(card.face, "InfoLabel", "", 19, WHITE, Enum.TextXAlignment.Center)
	info.RichText = true
	info.Position = UDim2.fromOffset(14, 5)
	info.Size = UDim2.new(1, -28, 0, 26)

	local prompt = makeText(
		card.face,
		"PromptLabel",
		"",
		15,
		Color3.fromRGB(214, 226, 255),
		Enum.TextXAlignment.Center,
		1.5,
		FONT_BODY
	)
	prompt.Position = UDim2.fromOffset(14, 32)
	prompt.Size = UDim2.new(1, -28, 0, 20)

	local back = Instance.new("TextButton")
	back.Name = "LobbyReturnBtn"
	back.Text = ""
	back.AutoLocalize = false
	back.AutoButtonColor = false
	back.Active = true
	back.Selectable = true
	back.AnchorPoint = Vector2.new(0, 0)
	back.Position = UDim2.new(1, 10, 0, 6)
	back.Size = UDim2.fromOffset(96, 44 + LIP)
	back.ZIndex = 4
	back.Visible = false
	back.Parent = root
	local backCard = buildTactile(back, UDim.new(1, 0), PAL_COIN)
	local backLbl = makeText(backCard.face, "Label", "LOBBY", 20, WHITE, Enum.TextXAlignment.Center)
	backLbl.Position = UDim2.fromOffset(8, 6)
	backLbl.Size = UDim2.new(1, -16, 1, -12)
	back.Activated:Connect(function()
		if not flightActive and callbacks.onReturnLobby then
			SoundEffects.playUiClick()
			callbacks.onReturnLobby()
		end
	end)

	hudLobbyPill = root
	hudLobbyScale = scale
	hudLobbyCard = card
	hudLobbyInfo = info
	hudLobbyPrompt = prompt
	hudLobbyReturnBtn = back
end

--------------------------------------------------------------------------------------------------
-- Upgrades window (Lobby only): String / Carry / Reel / Pen slots bought from one clean modal
--------------------------------------------------------------------------------------------------

local UPGRADE_NAMES = { "STRING LENGTH", "CARRY BAG", "REEL SPEED", "PEN CAPACITY" }
local UPGRADE_ACCENTS = {
	Color3.fromRGB(96, 196, 255),
	Color3.fromRGB(92, 236, 132),
	Color3.fromRGB(255, 168, 72),
	Color3.fromRGB(255, 124, 208),
}

local function makeTactileButton(
	parent: Instance,
	name: string,
	text: string,
	maxText: number,
	radius: UDim,
	pal: Palette
): (TextButton, Tactile, TextLabel)
	local btn = Instance.new("TextButton")
	btn.Name = name
	btn.Text = ""
	btn.AutoLocalize = false
	btn.AutoButtonColor = false
	btn.Active = true
	btn.Selectable = true
	btn.BackgroundTransparency = 1
	btn.ZIndex = 4
	btn.Parent = parent
	local card = buildTactile(btn, radius, pal)
	local label = makeText(card.face, "Label", text, maxText, WHITE, Enum.TextXAlignment.Center)
	label.Position = UDim2.fromOffset(8, 5)
	label.Size = UDim2.new(1, -16, 1, -10)

	btn.InputBegan:Connect(function(input: InputObject)
		if
			input.UserInputType == Enum.UserInputType.MouseButton1
			or input.UserInputType == Enum.UserInputType.Touch
		then
			setPressed(card, true)
		end
	end)
	btn.InputEnded:Connect(function()
		setPressed(card, false)
	end)
	btn.MouseLeave:Connect(function()
		setPressed(card, false)
	end)
	return btn, card, label
end

local function setUpgradesOpen(open: boolean)
	local modal = hudUpgradesModal
	if open and flightActive then
		open = false
	end
	if open == upgradesOpen or not modal then
		upgradesOpen = open and modal ~= nil
		return
	end
	upgradesOpen = open
	upgradesKey = "" -- force a fresh row render
	modal.Visible = open
	if open and hudUpgradesCardScale then
		popScale(hudUpgradesCardScale, 0.6, 1.04, 0.12)
	end
end

local function onUpgradeRowClicked(row: UpgradeRowUi)
	if flightActive or not upgradesOpen then
		return
	end
	local now = os.clock()
	if now - row.lastClick < UPGRADE_CLICK_COOLDOWN then
		return
	end
	row.lastClick = now
	popScale(row.scale, 0.9, 1.08, 0.08)
	if row.cost == nil then
		SoundEffects.playError()
		return
	end
	SoundEffects.playUiClick()
	-- Server validates cash & max level (a short NOT ENOUGH CASH banner explains any refusal)
	if callbacks.onRequestUpgrade then
		callbacks.onRequestUpgrade(row.kind)
	end
end

local function buildUpgradeRow(parent: Instance, kind: number, y: number): UpgradeRowUi
	local accent = UPGRADE_ACCENTS[kind]
	local row = makeFrame(parent, `Upgrade{kind}`, Color3.fromRGB(14, 20, 40))
	row.BackgroundTransparency = 0.25
	row.Position = UDim2.fromOffset(18, y)
	row.Size = UDim2.new(1, -36, 0, 72)
	row.ZIndex = 2
	corner(row, UDim.new(0, 16))
	addStroke(row, 2, INK, 0.1)
	local scale = Instance.new("UIScale")
	scale.Parent = row

	local bar = makeFrame(row, "Accent", accent)
	bar.Position = UDim2.fromOffset(8, 10)
	bar.Size = UDim2.new(0, 8, 1, -20)
	bar.ZIndex = 3
	corner(bar, UDim.new(1, 0))

	local nameLbl = makeText(row, "Name", UPGRADE_NAMES[kind], 22, WHITE, Enum.TextXAlignment.Left)
	nameLbl.RichText = true
	nameLbl.Position = UDim2.fromOffset(26, 8)
	nameLbl.Size = UDim2.new(1, -200, 0, 28)

	local descLbl = makeText(
		row,
		"Desc",
		"",
		16,
		Color3.fromRGB(206, 220, 255),
		Enum.TextXAlignment.Left,
		1.5,
		FONT_BODY
	)
	descLbl.RichText = true
	descLbl.Position = UDim2.fromOffset(26, 40)
	descLbl.Size = UDim2.new(1, -200, 0, 22)

	local btn, card, btnLbl = makeTactileButton(row, "BuyBtn", "BUY", 22, UDim.new(0, 14), PAL_CASH)
	btn.AnchorPoint = Vector2.new(1, 0.5)
	btn.Position = UDim2.new(1, -12, 0.5, 0)
	btn.Size = UDim2.fromOffset(156, 50 + LIP)

	local ui: UpgradeRowUi = {
		kind = kind,
		nameLabel = nameLbl,
		descLabel = descLbl,
		button = btn,
		buttonCard = card,
		buttonLabel = btnLbl,
		scale = scale,
		cost = nil,
		lastClick = 0,
	}
	btn.Activated:Connect(function()
		onUpgradeRowClicked(ui)
	end)
	return ui
end

local function buildUpgradesModal(gui: ScreenGui)
	-- Left-rail UPGRADES button just under the cash pill (>= 48px tall for thumbs)
	local openBtn, _, openLbl =
		makeTactileButton(gui, "UpgradesBtn", "UPGRADES", 22, UDim.new(1, 0), PAL_UPGRADE)
	openBtn.Position = UDim2.fromOffset(20, 82)
	openBtn.Size = UDim2.fromOffset(168, 48 + LIP)
	openBtn.Visible = false
	openLbl.Position = UDim2.fromOffset(12, 5)
	openLbl.Size = UDim2.new(1, -24, 1, -10)
	local openScale = Instance.new("UIScale")
	openScale.Parent = openBtn
	openBtn.Activated:Connect(function()
		if flightActive then
			return
		end
		SoundEffects.playUiClick()
		popScale(openScale, 0.88, 1.08, 0.08)
		setUpgradesOpen(not upgradesOpen)
	end)
	hudUpgradesBtn = openBtn
	hudUpgradesScale = openScale

	-- Semi-transparent scrim: clicking outside the card closes the window
	local scrim = Instance.new("TextButton")
	scrim.Name = "UpgradesModal"
	scrim.Text = ""
	scrim.AutoLocalize = false
	scrim.AutoButtonColor = false
	scrim.Active = true
	scrim.BackgroundColor3 = Color3.fromRGB(6, 8, 18)
	scrim.BackgroundTransparency = 0.45
	scrim.BorderSizePixel = 0
	scrim.Size = UDim2.fromScale(1, 1)
	scrim.ZIndex = 7 -- above the HUD, below the event banner (upgrade banners stay visible)
	scrim.Visible = false
	scrim.Parent = gui
	scrim.Activated:Connect(function()
		if upgradesOpen then
			SoundEffects.playUiClick()
			setUpgradesOpen(false)
		end
	end)
	hudUpgradesModal = scrim

	-- The card itself is a TextButton so clicks on it never fall through to the scrim
	local cardRoot = Instance.new("TextButton")
	cardRoot.Name = "Card"
	cardRoot.Text = ""
	cardRoot.AutoLocalize = false
	cardRoot.AutoButtonColor = false
	cardRoot.Active = true
	cardRoot.Selectable = false
	cardRoot.AnchorPoint = Vector2.new(0.5, 0.5)
	cardRoot.Position = UDim2.fromScale(0.5, 0.5)
	cardRoot.Size = UDim2.fromOffset(UPGRADE_CARD_SIZE.X, UPGRADE_CARD_SIZE.Y + LIP)
	cardRoot.Parent = scrim
	local card = buildTactile(cardRoot, UDim.new(0, 24), PAL_NAVY)
	local fitScale = Instance.new("UIScale")
	fitScale.Parent = cardRoot
	hudUpgradesFitScale = fitScale
	-- Pop animation lives on an inner frame so it never fights the screen-fit scale
	local popHolder = makeFrame(card.face, "Content", WHITE)
	popHolder.BackgroundTransparency = 1
	popHolder.Size = UDim2.fromScale(1, 1)
	popHolder.ZIndex = 2
	local popScaleObj = Instance.new("UIScale")
	popScaleObj.Parent = popHolder
	hudUpgradesCardScale = popScaleObj

	local title = makeText(popHolder, "Title", "UPGRADES", 36, COLOR_GOLD, Enum.TextXAlignment.Left)
	title.Position = UDim2.fromOffset(22, 12)
	title.Size = UDim2.new(1, -110, 0, 40)

	local cash = makeText(
		popHolder,
		"Cash",
		"$0",
		24,
		Color3.fromRGB(92, 245, 154),
		Enum.TextXAlignment.Left
	)
	cash.Position = UDim2.fromOffset(22, 54)
	cash.Size = UDim2.new(1, -110, 0, 26)
	hudUpgradesCash = cash

	local note = makeText(
		popHolder,
		"Note",
		"Train on South Treadmills for free Wind Power!",
		15,
		Color3.fromRGB(170, 210, 255),
		Enum.TextXAlignment.Left,
		1.5,
		FONT_BODY
	)
	note.RichText = true
	note.Position = UDim2.fromOffset(22, 82)
	note.Size = UDim2.new(1, -44, 0, 20)
	hudUpgradesNote = note

	local closeBtn = makeTactileButton(popHolder, "CloseBtn", "X", 26, UDim.new(1, 0), PAL_LAND)
	closeBtn.AnchorPoint = Vector2.new(1, 0)
	closeBtn.Position = UDim2.new(1, -16, 0, 14)
	closeBtn.Size = UDim2.fromOffset(52, 48 + LIP)
	closeBtn.Activated:Connect(function()
		SoundEffects.playUiClick()
		setUpgradesOpen(false)
	end)

	table.clear(upgradeRows)
	for kind = 1, 4 do
		table.insert(upgradeRows, buildUpgradeRow(popHolder, kind, 112 + (kind - 1) * 82))
	end
end

-- Per-frame while open; everything keyed so unchanged values cost one string compare
local function refreshUpgradesModal(data: TelemetryData)
	local stringLv = math.max(1, math.floor(data.stringLevel))
	local carryLv = math.max(1, math.floor(data.carryLevel))
	local reelLv = math.max(1, math.floor(data.reelLevel))
	local slots = math.max(0, math.floor(data.penSlots))
	local wind = math.max(0, math.floor(data.windPower))
	local cash = math.floor(data.cash)
	local key = `{cash}|{stringLv}|{carryLv}|{reelLv}|{slots}|{wind}|{data.carryCap}`
	if key == upgradesKey then
		return
	end
	upgradesKey = key

	if hudUpgradesCash then
		hudUpgradesCash.Text = `{formatCash(cash)}`
	end
	if hudUpgradesNote then
		hudUpgradesNote.Text =
			`<font color="#FFD240">Wind Power {wind}</font>  •  Train on South Treadmills for free Wind Power!`
	end

	for _, row in upgradeRows do
		local level: number
		local desc: string
		local cost: number?
		if row.kind == 1 then
			level = stringLv
			local alt = FlightConfig.maxAltitudeForStringLevel(stringLv, wind)
			local speed = FlightConfig.speedScaleForLevel(stringLv, wind)
			desc = `Max {alt}m  •  {string.format("%.1f", speed)}x Speed`
			cost = if stringLv >= MAX_STRING_LEVEL
				then nil
				else FlightConfig.stringUpgradeCost(stringLv)
		elseif row.kind == 2 then
			level = carryLv
			desc = `Carry {data.carryCap} Pets`
			cost = if carryLv >= MAX_CARRY_LEVEL
				then nil
				else FlightConfig.carryUpgradeCost(carryLv)
		elseif row.kind == 3 then
			level = reelLv
			desc = `+{(reelLv - 1) * REEL_PCT_PER_LEVEL}% Faster Reel`
			cost = if reelLv >= MAX_REEL_LEVEL then nil else FlightConfig.reelUpgradeCost(reelLv)
		else
			level = slots
			desc = `{slots}/{MAX_PEN_SLOTS} Pets  •  More Free-Roam Pets`
			cost = if slots >= MAX_PEN_SLOTS then nil else FlightConfig.penSlotUpgradeCost(slots)
		end
		row.cost = cost
		row.nameLabel.Text = if row.kind == 4
			then UPGRADE_NAMES[4]
			else `{UPGRADE_NAMES[row.kind]}  <font color="#FFD240">Lv {level}</font>`
		row.descLabel.Text = desc

		if cost == nil then
			row.buttonLabel.Text = "MAXED"
			setPalette(row.buttonCard, PAL_COIN)
			row.buttonCard.face.BackgroundTransparency = 0
			row.buttonLabel.TextTransparency = 0
		else
			local affordable = cash >= cost
			row.buttonLabel.Text = `BUY {formatCash(cost)}`
			setPalette(row.buttonCard, if affordable then PAL_CASH else PAL_DISABLED)
			row.buttonLabel.TextTransparency = if affordable then 0 else 0.25
		end
	end
end

-- Flight-only widgets vs on-foot Lobby pill (cash pill + event banner stay in both modes)
local function applyModeVisibility()
	local flying = flightActive
	if hudCrestRoot then
		hudCrestRoot.Visible = flying
	end
	if hudTracker then
		hudTracker.Visible = flying
	end
	if hudTray then
		hudTray.Visible = flying
	end
	if hudReelBtn then
		hudReelBtn.Visible = flying
	end
	if hudHintLabel then
		hudHintLabel.Visible = flying
	end
	if hudLandBtn then
		hudLandBtn.Visible = flying
	end
	local pill = hudLobbyPill
	if pill then
		local wasVisible = pill.Visible
		pill.Visible = not flying
		if not flying and not wasVisible and hudLobbyScale then
			popScale(hudLobbyScale, 0.7, 1.06, 0.12)
		end
	end
	local upgradesBtn = hudUpgradesBtn
	if upgradesBtn then
		local wasVisible = upgradesBtn.Visible
		upgradesBtn.Visible = not flying
		if not flying and not wasVisible and hudUpgradesScale then
			popScale(hudUpgradesScale, 0.7, 1.06, 0.12)
		end
	end
	if flying and upgradesOpen then
		setUpgradesOpen(false)
	end
	if hudTouchContainer then
		hudTouchContainer.Visible = isTouchPreferred() and shouldLockMovement()
	end
end

-- Center-top glossy event ribbon (NEW ISLAND!, +1 PET!, BOOST!, BANKED!)
local function buildBanner(gui: ScreenGui)
	local root = makeFrame(gui, "EventBanner", WHITE)
	root.BackgroundTransparency = 1
	root.AnchorPoint = Vector2.new(0.5, 0)
	root.Position = UDim2.new(0.5, 0, 0, 78)
	root.Size = UDim2.fromOffset(420, 70 + LIP)
	root.Visible = false
	root.ZIndex = 8

	local tails: { Frame } = {}
	for side = 0, 1 do
		local tail = makeFrame(root, if side == 0 then "TailL" else "TailR", COLOR_GOLD)
		tail.AnchorPoint = Vector2.new(side, 0)
		tail.Position = UDim2.new(side, if side == 0 then -24 else 24, 0, 18)
		tail.Size = UDim2.fromOffset(52, 46)
		tail.ZIndex = 0
		corner(tail, UDim.new(0, 10))
		addStroke(tail, CARD_STROKE, INK)
		table.insert(tails, tail)
	end

	local card = buildTactile(root, UDim.new(0, 18), PAL_COIN)
	local panel = makeFrame(card.face, "Panel", WHITE)
	panel.Position = UDim2.fromOffset(6, 6)
	panel.Size = UDim2.new(1, -12, 1, -12)
	panel.ZIndex = 2
	corner(panel, UDim.new(0, 13))
	addGradient(panel, Color3.fromRGB(44, 56, 102), Color3.fromRGB(20, 26, 52))
	local panelGloss = makeFrame(panel, "Gloss", WHITE)
	panelGloss.Position = UDim2.fromOffset(4, 2)
	panelGloss.Size = UDim2.new(1, -8, 0.36, 0)
	panelGloss.BackgroundTransparency = 0.88
	corner(panelGloss, UDim.new(0, 10))

	for side = 0, 1 do
		local sparkle = makeFrame(card.face, "Sparkle", WHITE)
		sparkle.AnchorPoint = Vector2.new(0.5, 0.5)
		sparkle.Position = UDim2.new(side, if side == 0 then 20 else -20, 0.5, 0)
		sparkle.Size = UDim2.fromOffset(9, 9)
		sparkle.Rotation = 45
		sparkle.BackgroundTransparency = 0.1
		sparkle.ZIndex = 4
		corner(sparkle, UDim.new(0, 2))
	end

	local title = makeText(panel, "Title", "", 28, COLOR_GOLD, Enum.TextXAlignment.Center)
	title.Position = UDim2.fromOffset(28, 4)
	title.Size = UDim2.new(1, -56, 0, 32)
	local sub = makeText(panel, "Sub", "", 17, WHITE, Enum.TextXAlignment.Center, nil, FONT_BODY)
	sub.Position = UDim2.fromOffset(28, 35)
	sub.Size = UDim2.new(1, -56, 0, 19)

	local scale = Instance.new("UIScale")
	scale.Parent = root

	hudBanner = root
	hudBannerCard = card
	hudBannerTails = tails
	hudBannerTitle = title
	hudBannerSub = sub
	hudBannerScale = scale
end

-- Touch-only controls: left STEER drag pad + right round CLIMB button
local function buildTouchControls(gui: ScreenGui): (GuiButton, GuiObject)
	local touchRoot = Instance.new("Frame")
	touchRoot.Name = "TouchControls"
	touchRoot.Size = UDim2.fromScale(1, 1)
	touchRoot.BackgroundTransparency = 1
	touchRoot.Visible = isTouchPreferred()
	touchRoot.Parent = gui
	hudTouchContainer = touchRoot

	local steerZone = makeFrame(touchRoot, "SteerZone", WHITE)
	steerZone.AnchorPoint = Vector2.new(0, 1)
	steerZone.Position = UDim2.new(0, 24, 1, -24)
	steerZone.Size = UDim2.fromOffset(200, 112 + LIP)
	steerZone.Active = true
	local steer = buildTactile(steerZone, UDim.new(0, 24), PAL_GLASS)
	steer.face.BackgroundTransparency = 0.2
	steer.lip.BackgroundTransparency = 0.2

	local steerText =
		makeText(steer.face, "SteerLabel", "<   STEER   >", 18, WHITE, Enum.TextXAlignment.Center)
	steerText.Position = UDim2.fromOffset(10, 6)
	steerText.Size = UDim2.new(1, -20, 0, 24)

	local rail = makeFrame(steer.face, "Rail", INK)
	rail.AnchorPoint = Vector2.new(0.5, 0.5)
	rail.Position = UDim2.fromScale(0.5, 0.6)
	rail.Size = UDim2.new(0.76, 0, 0, 10)
	rail.BackgroundTransparency = 0.35
	rail.ZIndex = 2
	corner(rail, UDim.new(1, 0))

	local knob = makeFrame(steer.face, "Knob", WHITE)
	knob.AnchorPoint = Vector2.new(0.5, 0.5)
	knob.Position = UDim2.fromScale(0.5, 0.6)
	knob.Size = UDim2.fromOffset(48, 48 + LIP)
	knob.ZIndex = 4
	buildTactile(knob, UDim.new(1, 0), PAL_COIN)
	hudSteerKnob = knob

	local holdBtn = Instance.new("TextButton")
	holdBtn.Name = "HoldClimbBtn"
	holdBtn.Text = ""
	holdBtn.AutoLocalize = false
	holdBtn.AutoButtonColor = false
	holdBtn.Active = true
	holdBtn.AnchorPoint = Vector2.new(1, 1)
	holdBtn.Position = UDim2.new(1, -24, 1, -24)
	holdBtn.Size = UDim2.fromOffset(112, 112 + LIP)
	holdBtn.Parent = touchRoot
	local climb = buildTactile(holdBtn, UDim.new(1, 0), PAL_CLIMB)
	local climbLbl = makeText(climb.face, "Label", "CLIMB", 26, WHITE, Enum.TextXAlignment.Center)
	climbLbl.Position = UDim2.fromOffset(12, 30)
	climbLbl.Size = UDim2.new(1, -24, 0, 34)
	local chevron = makeText(climb.face, "Arrow", "^", 30, WHITE, Enum.TextXAlignment.Center)
	chevron.Position = UDim2.fromOffset(12, 64)
	chevron.Size = UDim2.new(1, -24, 0, 22)
	hudClimb = climb

	return holdBtn, steerZone
end

-- Fallback flight HUD (used until Kaif's StarterGui/HUD binds its own flight controls)
local function createFallbackHud(playerGui: PlayerGui)
	if hudGui then
		return
	end

	local gui = Instance.new("ScreenGui")
	gui.Name = "FlightHudFallback"
	gui.ResetOnSpawn = false
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets
	gui.DisplayOrder = 10
	gui.Parent = playerGui
	hudGui = gui

	-- Non-Active frames let clicks pass through to CLIMB; only buttons/steer pad are Active.
	buildCashPill(gui)
	buildZoneCrest(gui)
	buildLobbyPill(gui)
	buildUpgradesModal(gui)
	buildLandButton(gui)
	buildIslandTracker(gui)
	buildPetTray(gui)
	local reelBtn = buildReelButton(gui)
	buildBanner(gui)

	local hint, hintStroke = makeText(
		gui,
		"HintLabel",
		hintText(),
		17,
		WHITE,
		Enum.TextXAlignment.Center,
		nil,
		FONT_BODY
	)
	hint.AnchorPoint = Vector2.new(0.5, 1)
	hint.Size = UDim2.fromOffset(460, 22)
	hint.TextTransparency = 0.05
	hudHintLabel = hint
	hudHintStroke = hintStroke

	local holdBtn, steerZone = buildTouchControls(gui)

	gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(layoutForInput)
	bindTouchControls(holdBtn, reelBtn, steerZone)
	applyModeVisibility()
end

--------------------------------------------------------------------------------------------------
-- Per-frame HUD updates (all writes cached so unchanged values cost nothing)
--------------------------------------------------------------------------------------------------

local function computeMouseSteer(cfg: FlightConfig.FlightConfigData): number
	if not mouseMovedSinceFocus or isTouchPreferred() then
		return 0
	end
	local camera = workspace.CurrentCamera
	if not camera then
		return 0
	end
	local vpWidth = camera.ViewportSize.X
	if vpWidth <= 1 then
		return 0
	end
	local mousePos = UserInputService:GetMouseLocation()
	local raw = math.clamp(((mousePos.X / vpWidth) * 2 - 1) / MOUSE_FULL_STEER_FRAC, -1, 1)
	local absRaw = math.abs(raw)
	local dz = math.clamp(cfg.MOUSE_DEADZONE, 0, 0.5)
	if absRaw <= dz then
		return 0
	end
	local x = (absRaw - dz) / (1 - dz)
	-- Mostly linear (direct, predictable) with a little extra bite near the screen edges
	local curved = 0.7 * x + 0.3 * x * x
	return if raw < 0 then -curved else curved
end

local function islandColor(index: number): Color3
	local island = islands[index]
	return if island then island.color else COLOR_GOLD
end

local function updateCash(cash: number)
	local label = hudCashLabel
	if not label then
		return
	end
	local text = formatCash(cash)
	if text ~= cashText then
		cashText = text
		label.Text = text
	end
	local prev = lastCash
	if prev ~= nil and cash > prev and hudCashScale then
		popScale(hudCashScale, 1, 1.22, 0.09)
	end
	lastCash = cash
end

local function updateCrest(data: TelemetryData)
	local crest = hudCrest
	local zoneLbl = hudZoneLabel
	local altLbl = hudAltLabel
	if not crest or not zoneLbl or not altLbl then
		return
	end
	local key = `{data.layerName}|{data.zoneIndex}|{data.isPvP}`
	if key ~= crestKey then
		crestKey = key
		local zc = islandColor(data.zoneIndex)
		zoneLbl.Text = if data.isPvP
			then `{data.layerName} <font color="{COLOR_PVP}">• PVP</font>`
			else data.layerName
		crest.gradient.Color = verticalSequence(PAL_NAVY.top:Lerp(zc, 0.32), PAL_NAVY.bottom)
		if hudCrestGem then
			hudCrestGem.Color = verticalSequence(zc:Lerp(WHITE, 0.55), zc)
		end
	end
	local text = `{math.floor(data.altitude + 0.5)}m`
	local capKey = if data.atCap then text .. "!" else text
	if capKey ~= altText then
		altText = capKey
		altLbl.Text = text
		altLbl.TextColor3 = if data.atCap then COLOR_ALT_CAP else COLOR_GOLD
	end
end

local function updateTracker(data: TelemetryData, now: number)
	local fill = hudTrackerFill
	local marker = hudTrackerMarker
	local callout = hudCallout
	local tracker = hudTracker
	if not fill or not marker or not callout or not tracker then
		return
	end

	local frac = math.floor(trackerFraction(data.altitude) * 1000 + 0.5) / 1000
	if frac ~= trackerFrac then
		trackerFrac = frac
		fill.Size = UDim2.fromScale(1, frac)
		marker.Position = UDim2.fromScale(0.5, 1 - frac)
	end

	local nextIndex = 0
	for i, node in trackerNodes do
		local found = data.discoveredIslands[i] == true
		if found ~= node.discovered then
			local wasKnown = node.discovered ~= nil
			node.discovered = found
			local c = if found then COLOR_GOLD else islandColor(i)
			-- The crown island keeps its gold-to-magenta gem look until discovered
			local top = if not found
					and i == #trackerNodes
					and i > 1
				then COLOR_GOLD
				else c:Lerp(WHITE, 0.5)
			node.gradient.Color = verticalSequence(top, c)
			node.glow.BackgroundTransparency = if found then 0.5 else 1
			if found and wasKnown then
				popScale(node.scale, 0.6, 1.5, 0.14)
			end
		end
		if not found and nextIndex == 0 then
			nextIndex = i
		end
	end

	-- Glowing pulse on discovered nodes
	local glowAlpha = 0.48 + 0.14 * math.sin(now * 3)
	for _, node in trackerNodes do
		if node.discovered then
			node.glow.BackgroundTransparency = glowAlpha
		end
	end

	if nextIndex == 0 then
		if callout.Visible then
			callout.Visible = false
		end
		calloutIndex = 0
		return
	end

	local island = islands[nextIndex]
	if nextIndex ~= calloutIndex then
		calloutIndex = nextIndex
		callout.Visible = true
		if hudCalloutName then
			hudCalloutName.Text = `{island.shortName} {island.altitude}m`
		end
	end
	local up = math.max(0, math.ceil(island.altitude - data.altitude))
	local upText = if up > 0 then `{up}m UP!` else "ALMOST!"
	if upText ~= calloutText then
		calloutText = upText
		if hudCalloutUp then
			hudCalloutUp.Text = upText
		end
	end
	-- Node centre in tracker space (well is inset 4px), with a gentle "come here" bob
	local nf = 1 - nodeFraction(nextIndex)
	local bob = math.sin(now * 4) * 3
	callout.Position = UDim2.new(0, -14 - bob, nf, 4 - 8 * nf - LIP / 2)
end

local function updatePetSlots(data: TelemetryData)
	local slots = data.caughtSlots
	for i, slot in petSlots do
		local info = if i <= data.carryCount then slots[i] else nil
		if info then
			local changed = not slot.filled
				or slot.color ~= info.color
				or slot.value ~= info.value
				or slot.text ~= info.label
			if changed then
				slot.filled = true
				slot.color = info.color
				slot.value = info.value
				slot.text = info.label
				local c = info.color
				setPalette(slot.card, palette(c:Lerp(WHITE, 0.4), c, c:Lerp(INK, 0.5)))
				slot.iconGradient.Color = verticalSequence(WHITE, c:Lerp(WHITE, 0.35))
				slot.label.Text = info.label
				slot.valueLabel.Text = formatCash(info.value)
				slot.card.root.Visible = true
				slot.socket.Visible = false
				popScale(slot.scale, 0.6, 1.25, 0.12)
			end
		elseif slot.filled then
			slot.filled = false
			slot.color = nil
			slot.value = 0
			slot.text = ""
			slot.card.root.Visible = false
			slot.socket.Visible = true
			slot.scale.Scale = 1
		end
		-- Sockets beyond the current carry capacity look locked (dimmer glass)
		if data.carryCap ~= slotCapShown then
			local locked = i > data.carryCap
			slot.socket.BackgroundTransparency = if locked then 0.7 else 0.35
			slot.socketStroke.Transparency = if locked then 0.6 else 0.15
		end
	end
	slotCapShown = data.carryCap

	local extra = math.max(0, data.carryCount - PET_SLOT_COUNT)
	if extra ~= overflowCount and hudTrayOverflow then
		overflowCount = extra
		hudTrayOverflow.Visible = extra > 0
		hudTrayOverflow.Text = `+{extra}`
	end
end

-- 0 = empty, 1 = has pets, 2 = full, 3 = reeling
local function updateReelButton(data: TelemetryData, now: number)
	local reel = hudReel
	local label = hudReelLabel
	local glow = hudReelGlow
	local scale = hudReelScale
	if not reel or not label or not glow or not scale then
		return
	end

	local full = data.carryCount >= data.carryCap
	local key = if data.mode == "Reeling"
		then 3
		elseif full then 2
		elseif data.carryCount > 0 then 1
		else 0

	if key ~= reelStateKey then
		reelStateKey = key
		setPalette(reel, PAL_REEL[key])
		glow.BackgroundColor3 = REEL_GLOW[key]
		glow.BackgroundTransparency = if key == 3 then 0.6 else 1
		scale.Scale = 1
	end

	local text: string
	if key == 3 then
		text = "REELING IN..."
	elseif key == 2 then
		text = "FULL! REEL IN!"
	elseif key == 1 then
		local total = 0
		for i = 1, math.min(data.carryCount, #data.caughtSlots) do
			total += data.caughtSlots[i].value
		end
		text = if total > 0 then `REEL IN • {formatCash(total)}` else "REEL IN"
	else
		text = "REEL IN"
	end
	if text ~= reelText then
		reelText = text
		label.Text = text
	end

	-- Glowing pulse when there are pets to bank (faster + bigger + fiery when FULL)
	if reelPressInput == nil and (key == 1 or key == 2) then
		local speed = if key == 2 then 9 else 5
		local wave = 0.5 + 0.5 * math.sin(now * speed)
		scale.Scale = 1 + wave * (if key == 2 then 0.08 else 0.04)
		glow.BackgroundTransparency = 0.82 - wave * (if key == 2 then 0.42 else 0.3)
	elseif reelPressInput ~= nil and scale.Scale ~= 1 then
		scale.Scale = 1
	end
end

local function lobbyPrompt(data: TelemetryData): string
	local touch = isTouchPreferred()
	if data.currentWorld >= 2 then
		local layer = FlightConfig.getLayerByIndex(data.currentWorld)
		local verb = if touch then "Tap" else "Press [E]"
		return `{verb} on Launch Pad for +{layer.minAltitude}m Boost!`
	end
	return if touch
		then "Center Pad: tap FLY  •  South Treadmills to Train"
		else "Center Pad [E] to Fly  •  South Treadmills to Train"
end

local function updateLobbyPill(data: TelemetryData)
	local info = hudLobbyInfo
	local prompt = hudLobbyPrompt
	local card = hudLobbyCard
	if not info or not prompt or not card then
		return
	end
	local layer = FlightConfig.getLayerByIndex(data.currentWorld)
	if data.currentWorld ~= lobbyWorldShown then
		lobbyWorldShown = data.currentWorld
		local c = layer.color
		local accent = Color3.fromRGB(c[1], c[2], c[3])
		card.gradient.Color = verticalSequence(PAL_NAVY.top:Lerp(accent, 0.34), PAL_NAVY.bottom)
		if hudLobbyReturnBtn then
			hudLobbyReturnBtn.Visible = data.currentWorld >= 2
		end
	end

	local penText = `Pen +{formatCash(data.penCashPerSec)}/s`
	if data.pendingPenCash >= 1 then
		penText ..= ` • {formatCash(data.pendingPenCash)} ready`
	end
	local stats = `<font color="#FFD240">String Lv {math.floor(data.stringLevel)}</font>`
		.. `  •  <font color="#7FD4FF">Wind Power {math.floor(data.windPower)}</font>`
		.. `  •  <font color="#5CF59A">{penText}</font>`
	-- Sky Islands prefix their world name (the Lobby pill is tinted per world already)
	local text = if data.currentWorld >= 2 then `{layer.name}  •  {stats}` else stats
	if text ~= lobbyInfoText then
		lobbyInfoText = text
		info.Text = text
	end
	local p = lobbyPrompt(data)
	if p ~= lobbyPromptText then
		lobbyPromptText = p
		prompt.Text = p
	end
end

local InputController = {}

function InputController.showBanner(
	title: string,
	subtitle: string,
	accent: Color3,
	duration: number?
)
	local frame = hudBanner
	local card = hudBannerCard
	local titleLbl = hudBannerTitle
	local subLbl = hudBannerSub
	local scale = hudBannerScale
	if not frame or not card or not titleLbl or not subLbl or not scale then
		return
	end

	bannerToken += 1
	local myToken = bannerToken

	local lip = accent:Lerp(INK, 0.45)
	setPalette(card, palette(accent:Lerp(WHITE, 0.5), accent, lip))
	for _, tail in hudBannerTails do
		tail.BackgroundColor3 = accent:Lerp(INK, 0.25)
	end
	titleLbl.Text = title
	titleLbl.TextColor3 = accent:Lerp(WHITE, 0.15)
	subLbl.Text = subtitle
	frame.Visible = true
	scale.Scale = 0.4

	TweenService:Create(
		scale,
		TweenInfo.new(0.32, Enum.EasingStyle.Back, Enum.EasingDirection.Out),
		{ Scale = 1.0 }
	):Play()

	local holdTime = duration or 1.35
	task.delay(holdTime, function()
		if bannerToken ~= myToken then
			return
		end
		local out = TweenService:Create(
			scale,
			TweenInfo.new(0.22, Enum.EasingStyle.Back, Enum.EasingDirection.In),
			{ Scale = 0 }
		)
		out.Completed:Once(function()
			if bannerToken == myToken then
				frame.Visible = false
			end
		end)
		out:Play()
	end)
end

function InputController.setCallbacks(cbs: Callbacks)
	callbacks = cbs
end

-- Island milestones for the vertical tracker (bottom -> top). Safe to call before or after start.
function InputController.setIslands(list: { IslandMilestone }, topAltitude: number?)
	islands = list
	trackerTopAltitude = topAltitude or 0
	rebuildTrackerNodes()
	trackerFrac = -1
end

function InputController.isFreeCamera(): boolean
	return freeCameraMode
end

function InputController.isFlightActive(): boolean
	return flightActive
end

-- Lobby Upgrades window (closes itself whenever kite flight starts)
function InputController.setUpgradesOpen(open: boolean)
	setUpgradesOpen(open)
	local data = lastTelemetry
	if upgradesOpen and data then
		refreshUpgradesModal(data)
	end
end

function InputController.isUpgradesOpen(): boolean
	return upgradesOpen
end

-- false (default) = ON FOOT: free walking, jumping & ProximityPrompts, Lobby Status Pill.
-- true = KITE FLIGHT: character locked, mouse steer, hold-to-climb, R reel, Q land.
function InputController.setFlightActive(active: boolean)
	if flightActive == active then
		return
	end
	flightActive = active
	clearAllHeldInputs()
	if not active and freeCameraMode then
		-- Leaving flight always drops the Studio free-cam so the next launch starts clean
		freeCameraMode = false
		if callbacks.onToggleFreeCamera then
			callbacks.onToggleFreeCamera(false)
		end
	end
	applyMovementLock(shouldLockMovement())
	updateTouchVisibility()
	applyModeVisibility()
	lobbyWorldShown = -1
end

function InputController.getInput(): InputSnapshot
	if not flightActive then
		return {
			steerX = 0,
			climbing = false,
			active = false,
		}
	end
	if freeCameraMode then
		return {
			steerX = 0,
			climbing = false,
			active = true,
		}
	end

	local cfg = FlightTuning.get()
	local climbing = mouseClimbHeld or keyClimbHeld or gamepadClimbHeld or (touchClimbInput ~= nil)

	local steerX = 0
	if touchSteerInput ~= nil then
		steerX = touchSteerX
	elseif steerLeftHeld ~= steerRightHeld then
		steerX = if steerRightHeld then 1 else -1
	elseif math.abs(gamepadSteerX) > 0 then
		steerX = gamepadSteerX
	else
		steerX = computeMouseSteer(cfg)
	end

	return {
		steerX = math.clamp(steerX, -1, 1),
		climbing = climbing,
		active = true,
	}
end

function InputController.updateTelemetry(data: TelemetryData)
	local now = os.clock()
	local dt = math.min(now - lastTelemetryClock, 0.1)
	lastTelemetryClock = now

	if not hudGui or not hudGui.Enabled then
		return
	end

	lastTelemetry = data
	updateCash(data.cash)
	if not flightActive then
		updateLobbyPill(data)
		if upgradesOpen then
			refreshUpgradesModal(data)
		end
		return
	end
	updateCrest(data)
	updateTracker(data, now)
	updatePetSlots(data)
	updateReelButton(data, now)

	local climbPressed = touchClimbInput ~= nil
	if climbPressed ~= climbPressedShown and hudClimb then
		climbPressedShown = climbPressed
		setPressed(hudClimb, climbPressed)
	end

	-- Fade the hint softly once the player has clearly figured out CLIMB
	if not hintFaded and hudHintLabel then
		if data.climbing and data.mode == "Flying" then
			climbSecondsTotal += dt
		end
		if climbSecondsTotal >= HINT_FADE_AFTER_CLIMB_SECONDS then
			hintFaded = true
			local fade = TweenInfo.new(1.4, Enum.EasingStyle.Sine, Enum.EasingDirection.Out)
			TweenService:Create(hudHintLabel, fade, { TextTransparency = 1 }):Play()
			if hudHintStroke then
				TweenService:Create(hudHintStroke, fade, { Transparency = 1 }):Play()
			end
		end
	end
end

function InputController.init()
	pcall(function()
		StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.Backpack, false)
	end)

	-- Fetch default PlayerModule controls so we can disable walking during flight cleanly
	task.spawn(function()
		local playerScripts = LOCAL_PLAYER:WaitForChild("PlayerScripts", 10)
		if not playerScripts then
			return
		end
		local pm = playerScripts:WaitForChild("PlayerModule", 10)
		if pm and pm:IsA("ModuleScript") then
			local ok, mod = pcall(require, pm)
			if ok and typeof(mod) == "table" and typeof((mod :: any).GetControls) == "function" then
				playerControls = (mod :: any):GetControls()
				applyMovementLock(shouldLockMovement())
			end
		end
	end)

	UserInputService.InputBegan:Connect(function(input: InputObject, gameProcessed: boolean)
		-- Ignore UI/chat clicks (e.g. the REEL IN button) so they never trigger CLIMB.
		-- Flight movement keys are handled inside handleFlightKeysAction (which Sinks them).
		if gameProcessed then
			return
		end

		if input.UserInputType == Enum.UserInputType.MouseButton1 then
			if flightActive then
				mouseClimbHeld = true
			end
			return
		end

		if input.UserInputType == Enum.UserInputType.Gamepad1 then
			if not flightActive then
				return
			end
			if input.KeyCode == Enum.KeyCode.ButtonA or input.KeyCode == Enum.KeyCode.ButtonR2 then
				gamepadClimbHeld = true
			elseif
				input.KeyCode == Enum.KeyCode.ButtonX or input.KeyCode == Enum.KeyCode.ButtonL2
			then
				if callbacks.onReel then
					callbacks.onReel()
				end
			elseif input.KeyCode == Enum.KeyCode.ButtonB then
				if callbacks.onExitFlight then
					callbacks.onExitFlight()
				end
			end
			return
		end

		if input.UserInputType ~= Enum.UserInputType.Keyboard then
			return
		end

		local kc = input.KeyCode
		if not flightActive and kc == Enum.KeyCode.U and hudUpgradesModal then
			SoundEffects.playUiClick()
			setUpgradesOpen(not upgradesOpen)
			local data = lastTelemetry
			if upgradesOpen and data then
				refreshUpgradesModal(data)
			end
		elseif flightActive and kc == Enum.KeyCode.R then
			if callbacks.onReel then
				callbacks.onReel()
			end
		elseif flightActive and kc == Enum.KeyCode.Q then
			if callbacks.onExitFlight then
				callbacks.onExitFlight()
			end
		elseif RunService:IsStudio() then
			-- Silent Studio-only test helpers (never shown on the HUD)
			if kc == Enum.KeyCode.RightBracket or kc == Enum.KeyCode.Equals then
				if callbacks.onDebugLevelUp then
					callbacks.onDebugLevelUp()
				end
			elseif kc == Enum.KeyCode.M then
				if callbacks.onDebugAddCash then
					callbacks.onDebugAddCash()
				end
			elseif not flightActive then
				return
			elseif kc == Enum.KeyCode.C and callbacks.onCycleCarry then
				callbacks.onCycleCarry()
			elseif kc == Enum.KeyCode.G and callbacks.onTriggerGust then
				callbacks.onTriggerGust()
			elseif kc == Enum.KeyCode.V then
				freeCameraMode = not freeCameraMode
				clearAllHeldInputs()
				applyMovementLock(shouldLockMovement())
				updateTouchVisibility()
				if callbacks.onToggleFreeCamera then
					callbacks.onToggleFreeCamera(freeCameraMode)
				end
			end
		end
	end)

	UserInputService.InputChanged:Connect(function(input: InputObject)
		if input.UserInputType == Enum.UserInputType.MouseMovement then
			mouseMovedSinceFocus = true
			if touchSteerInput ~= nil and touchSteerIsMouse then
				touchSteerX =
					math.clamp((input.Position.X - touchSteerOriginX) / TOUCH_DRAG_MAX_PX, -1, 1)
				setKnob(touchSteerX)
			end
			return
		end

		if touchSteerInput ~= nil and not touchSteerIsMouse and input == touchSteerInput then
			touchSteerX =
				math.clamp((input.Position.X - touchSteerOriginX) / TOUCH_DRAG_MAX_PX, -1, 1)
			setKnob(touchSteerX)
			return
		end

		if
			input.UserInputType == Enum.UserInputType.Gamepad1
			and input.KeyCode == Enum.KeyCode.Thumbstick1
		then
			local raw = input.Position.X
			local absRaw = math.abs(raw)
			if absRaw <= GAMEPAD_DEADZONE then
				gamepadSteerX = 0
			else
				local scaled = (absRaw - GAMEPAD_DEADZONE) / (1 - GAMEPAD_DEADZONE)
				gamepadSteerX = if raw < 0 then -scaled else scaled
			end
		end
	end)

	-- NEVER check gameProcessed on InputEnded: guarantees held climb/steer can never stick
	-- if the pointer/finger slides over a UI frame or leaves a button before release.
	UserInputService.InputEnded:Connect(function(input: InputObject)
		if reelPressInput ~= nil then
			if
				input == reelPressInput
				or (
					reelPressInput.UserInputType == Enum.UserInputType.MouseButton1
					and input.UserInputType == Enum.UserInputType.MouseButton1
				)
			then
				reelPressInput = nil
				if hudReel then
					setPressed(hudReel, false)
				end
			end
		end

		if touchClimbInput ~= nil then
			if
				(not touchClimbIsMouse and input == touchClimbInput)
				or (touchClimbIsMouse and input.UserInputType == Enum.UserInputType.MouseButton1)
			then
				touchClimbInput = nil
				touchClimbIsMouse = false
			end
		end

		if touchSteerInput ~= nil then
			if
				(not touchSteerIsMouse and input == touchSteerInput)
				or (touchSteerIsMouse and input.UserInputType == Enum.UserInputType.MouseButton1)
			then
				touchSteerInput = nil
				touchSteerIsMouse = false
				touchSteerX = 0
				setKnob(0)
			end
		end

		if input.UserInputType == Enum.UserInputType.MouseButton1 then
			mouseClimbHeld = false
			return
		end

		if input.UserInputType == Enum.UserInputType.Gamepad1 then
			if input.KeyCode == Enum.KeyCode.ButtonA or input.KeyCode == Enum.KeyCode.ButtonR2 then
				gamepadClimbHeld = false
			end
		end
	end)

	UserInputService.WindowFocusReleased:Connect(clearAllHeldInputs)
	UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(updateTouchVisibility)
end

function InputController.start()
	local playerGui = LOCAL_PLAYER:WaitForChild("PlayerGui", 10)
	if playerGui and playerGui:IsA("PlayerGui") then
		if not tryBindProductionHud(playerGui) then
			createFallbackHud(playerGui)
		end
		playerGui.ChildAdded:Connect(function(child: Instance)
			if child.Name == "HUD" then
				task.defer(function()
					tryBindProductionHud(playerGui)
				end)
			end
		end)
	end

	applyMovementLock(shouldLockMovement())
	updateTouchVisibility()
	applyModeVisibility()
end

return InputController
