--!strict
-- Close kite-chase camera: rides right behind and slightly above the kite along the wind
-- axis, looking a little ahead and up past it into the sky. The kite stays big and centered
-- at any altitude while the glowing string sweeps down below to the rooftop.
-- Built from yaw + clamped pitch + small bank roll (no CFrame.lookAt gimbal flip), smoothed
-- as an OFFSET from the kite (zero lag at 50+ studs/s climbs), raycast-guarded near rooftops,
-- and stepped directly at the end of KiteController's PreRender loop.
-- Dual mode: ON FOOT in the Lobby / Sky Islands the default Roblox Custom camera follows the
-- Humanoid; setFlightActive(true) switches to the Scriptable chase cam and eases in from the
-- current on-foot view behind the launching kite.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local FlightConfig = require(Shared.Config.FlightConfig)
local FlightTuning = require(Shared.FlightTuning)

export type CameraFrameInput = {
	anchorPos: Vector3,
	kitePos: Vector3,
	altitude: number,
	tension: number,
	vAlt: number,
	vLateral: number,
	climbing: boolean,
	gustActive: boolean,
	atCap: boolean,
	fullCarry: boolean,
	skyFolder: Instance?,
	-- Bursty Kheench pump currently surging (snappy FOV punch + pull-back surge)
	burstActive: boolean?,
	-- Progression speed multiplier (FlightConfig.speedScaleForLevel) so OP climbs scale FOV smoothly
	speedScale: number?,
}

local LOCAL_PLAYER = Players.LocalPlayer
local EASE_IN_SECONDS = 0.75
local BURST_FOV_PUNCH = 5
local BURST_PULLBACK = 2.2

local freeMode = false
local flightActive = false
local easeFromCf: CFrame? = nil
local easeFromFov = FlightConfig.DEFAULTS.CAM_FOV_BASE
local easeT = 1
local smoothBurst = 0
local hasInitPose = false
local smoothCamOffset = Vector3.zero
local smoothLookOffset = Vector3.zero
local smoothFov = FlightConfig.DEFAULTS.CAM_FOV_BASE
local smoothRoll = 0
local rumblePhase = 0
local punchStrength = 0
local punchFov = 0

-- Reusable RaycastParams (zero per-frame allocation; Players group ignores all player avatars)
local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Exclude
rayParams.CollisionGroup = "Players"
local lastExcludedFolder: Instance? = nil
local lastExcludedCharacter: Model? = nil

local function dampAlpha(rate: number, dt: number): number
	if rate <= 0 or dt <= 0 then
		return 0
	end
	return 1 - math.exp(-rate * dt)
end

local function buildSafeCFrame(
	camPos: Vector3,
	lookPos: Vector3,
	roll: number,
	cfg: FlightConfig.FlightConfigData
): CFrame
	local delta = lookPos - camPos
	local horizDist = math.sqrt(delta.X * delta.X + delta.Z * delta.Z)

	-- Fallback horizontal direction along global wind if nearly straight overhead
	local yaw: number
	if horizDist > 0.05 then
		-- Roblox camera looks along -Z, so yaw = atan2(-dx, -dz)
		yaw = math.atan2(-delta.X, -delta.Z)
	else
		yaw = math.atan2(-cfg.WIND_X, -cfg.WIND_Z)
	end

	local rawPitch = math.atan2(delta.Y, math.max(horizDist, 0.05))
	local pitch =
		math.clamp(rawPitch, math.rad(cfg.CAM_MIN_PITCH_DEG), math.rad(cfg.CAM_MAX_PITCH_DEG))

	return CFrame.new(camPos) * CFrame.fromOrientation(pitch, yaw, roll)
end

local function refreshRayExcludes(skyFolder: Instance?)
	local char = LOCAL_PLAYER.Character
	if skyFolder == lastExcludedFolder and char == lastExcludedCharacter then
		return
	end
	lastExcludedFolder = skyFolder
	lastExcludedCharacter = char

	local excludes: { Instance } = {}
	if skyFolder then
		table.insert(excludes, skyFolder)
	end
	if char then
		table.insert(excludes, char)
	end
	rayParams.FilterDescendantsInstances = excludes
end

local CameraController = {}

function CameraController.init()
	-- Camera is driven by KiteController's PreRender loop.
end

function CameraController.start()
	-- Start ON FOOT: make sure the default Roblox follow camera is active.
	if not flightActive then
		local cam = workspace.CurrentCamera
		if cam and cam.CameraType == Enum.CameraType.Scriptable then
			cam.CameraType = Enum.CameraType.Custom
		end
	end
end

local function restoreHumanoidSubject(cam: Camera)
	local char = LOCAL_PLAYER.Character
	local humanoid = if char then char:FindFirstChildOfClass("Humanoid") else nil
	if humanoid then
		cam.CameraSubject = humanoid
	end
end

function CameraController.isFlightActive(): boolean
	return flightActive
end

-- false = on-foot Lobby / Sky Island camera (Roblox Custom), true = Scriptable kite chase camera
function CameraController.setFlightActive(active: boolean)
	if flightActive == active then
		return
	end
	flightActive = active
	hasInitPose = false
	punchStrength = 0
	punchFov = 0
	smoothBurst = 0
	local cam = workspace.CurrentCamera
	if not cam then
		return
	end
	if active then
		-- Ease in from wherever the on-foot camera currently looks
		easeFromCf = cam.CFrame
		easeFromFov = cam.FieldOfView
		easeT = 0
		if not freeMode then
			cam.CameraType = Enum.CameraType.Scriptable
		end
	else
		easeFromCf = nil
		easeT = 1
		cam.CameraType = Enum.CameraType.Custom
		cam.FieldOfView = FlightTuning.get().CAM_FOV_BASE
		restoreHumanoidSubject(cam)
	end
end

function CameraController.triggerPunch(strength: number, fovKick: number?)
	punchStrength = math.max(punchStrength, math.clamp(strength, 0, 1.5))
	if fovKick then
		punchFov = math.max(punchFov, math.clamp(fovKick, 0, 14))
	end
end

function CameraController.setFreeMode(enabled: boolean)
	freeMode = enabled
	local cam = workspace.CurrentCamera
	if not cam then
		return
	end
	if enabled then
		cam.CameraType = Enum.CameraType.Custom
		cam.FieldOfView = FlightTuning.get().CAM_FOV_BASE
	else
		hasInitPose = false
		if flightActive then
			cam.CameraType = Enum.CameraType.Scriptable
		else
			restoreHumanoidSubject(cam)
		end
	end
end

function CameraController.updateCamera(dt: number, frame: CameraFrameInput)
	local cam = workspace.CurrentCamera
	if not cam or freeMode or not flightActive then
		return
	end

	if cam.CameraType ~= Enum.CameraType.Scriptable then
		cam.CameraType = Enum.CameraType.Scriptable
	end

	local cfg = FlightTuning.get()
	local windForward = Vector3.new(cfg.WIND_X, 0, cfg.WIND_Z)
	if windForward.Magnitude < 0.001 then
		windForward = Vector3.new(0, 0, -1)
	else
		windForward = windForward.Unit
	end
	local windRight = Vector3.new(-windForward.Z, 0, windForward.X)

	-- Normalize against the level- & Wind-Power-scaled speeds (mirrors FlightSim's lateral/climb
	-- scaling) so OP flight banks and widens FOV smoothly instead of pegging at max right away.
	local levelScale = math.max(1, frame.speedScale or 1)
	local scaledLateral = cfg.LATERAL_MAX_SPEED * math.min(2.6, 1 + (levelScale - 1) * 0.14)
	local latNorm = math.clamp(frame.vLateral / math.max(1, scaledLateral), -1, 1)
	local scaledClimb = cfg.CLIMB_SPEED * levelScale
	local climbNorm = math.clamp(frame.vAlt / math.max(1, scaledClimb), -1, 1.6)

	-- Kheench burst surge: snaps in fast, bleeds out a touch slower (kinetic & weighty)
	local burstTarget = if frame.burstActive then 1 else 0
	local burstRate = if burstTarget > smoothBurst then 22 else 7
	smoothBurst += (burstTarget - smoothBurst) * dampAlpha(burstRate, dt)

	-- Chase offset: behind the kite (toward the rooftop) and a touch above.
	-- Near launch (< 32m) sit slightly higher & further back looking gently downward toward the
	-- kite so the player sees the lantern rooftop & city skyline as they launch into the sky!
	local launchBlend = 1 - math.clamp((frame.altitude - 14) / 26, 0, 1)
	local chaseDist = cfg.CAM_CHASE_DIST * (if frame.fullCarry or frame.atCap then 0.92 else 1)
		+ launchBlend * 7.5
		+ smoothBurst * BURST_PULLBACK
	local targetCamOffset = -windForward * chaseDist
		+ Vector3.new(0, cfg.CAM_CHASE_HEIGHT - math.max(0, climbNorm) * 1.4 + launchBlend * 2.2, 0)
		- windRight * (latNorm * 2.4)
	local targetLookOffset = windForward * cfg.CAM_LOOK_AHEAD
		+ Vector3.new(0, cfg.CAM_LOOK_UP - launchBlend * 4.5, 0)
		+ windRight * (latNorm * 7)

	-- Decay catch/boost tactile punch smoothly
	if punchStrength > 0.005 then
		punchStrength *= math.exp(-12 * dt)
	else
		punchStrength = 0
	end
	if punchFov > 0.02 then
		punchFov *= math.exp(-8 * dt)
	else
		punchFov = 0
	end

	-- FOV: widens as climb speed builds, big snappy kick on BOOST, tightens on heavy load
	local targetFov = cfg.CAM_FOV_BASE
		+ math.clamp(climbNorm, 0, 1) * (cfg.CAM_FOV_CLIMB - cfg.CAM_FOV_BASE)
		+ smoothBurst * BURST_FOV_PUNCH
		+ punchFov
	if frame.gustActive then
		targetFov = cfg.CAM_FOV_GUST + punchFov * 0.4
	elseif frame.fullCarry or frame.atCap then
		targetFov = math.min(targetFov, cfg.CAM_FOV_FULL_LOAD) + punchFov * 0.5
	end

	-- Subtle bank roll into carves (same sign as the kite's own bank)
	local targetRoll = -latNorm * math.rad(cfg.CAM_BANK_MAX_DEG)

	if not hasInitPose then
		hasInitPose = true
		smoothCamOffset = targetCamOffset
		smoothLookOffset = targetLookOffset
		smoothFov = targetFov
		smoothRoll = targetRoll
	else
		local posAlpha = dampAlpha(cfg.CAM_SMOOTH_RATE, dt)
		smoothCamOffset = smoothCamOffset:Lerp(targetCamOffset, posAlpha)
		smoothLookOffset = smoothLookOffset:Lerp(targetLookOffset, posAlpha)
		-- FOV opens fast (kick) and settles back a bit slower
		local fovRate = if targetFov > smoothFov
			then cfg.CAM_FOV_SMOOTH_RATE * 1.6
			else cfg.CAM_FOV_SMOOTH_RATE * 0.6
		smoothFov += (targetFov - smoothFov) * dampAlpha(fovRate, dt)
		smoothRoll += (targetRoll - smoothRoll) * dampAlpha(8, dt)
	end

	local rawCamPos = frame.kitePos + smoothCamOffset
	local lookPos = frame.kitePos + smoothLookOffset

	-- Raycast kite -> camera so low launches never clip into roofs/walls
	refreshRayExcludes(frame.skyFolder)
	local rayVec = rawCamPos - frame.kitePos
	local camPos = rawCamPos
	if rayVec.Magnitude > 0.05 then
		local hit = workspace:Raycast(frame.kitePos, rayVec, rayParams)
		if hit then
			local hitDist = (hit.Position - frame.kitePos).Magnitude
			camPos = frame.kitePos + rayVec.Unit * math.max(1.5, hitDist - 1.2)
		end
	end

	-- Light tension thrum + catch/boost tactile micro-punch
	if punchStrength > 0.01 then
		rumblePhase += dt * 52
		local amp = punchStrength * 0.65
		camPos += Vector3.new(
			math.sin(rumblePhase * 1.7) * amp,
			math.cos(rumblePhase * 2.3) * amp * 0.8,
			0
		)
	elseif (frame.atCap or frame.fullCarry) and frame.tension > 0.72 then
		rumblePhase += dt * 36
		local intensity = (frame.tension - 0.72) * 0.3
		camPos += Vector3.new(
			math.sin(rumblePhase * 1.3) * intensity,
			math.cos(rumblePhase * 1.9) * intensity * 0.7,
			0
		)
	end

	local finalCf = buildSafeCFrame(camPos, lookPos, smoothRoll, cfg)
	local finalFov = smoothFov

	-- Smooth ease-in from the on-foot view right after launch
	local fromCf = easeFromCf
	if fromCf and easeT < 1 then
		easeT = math.min(1, easeT + dt / EASE_IN_SECONDS)
		local a = easeT * easeT * (3 - 2 * easeT)
		finalCf = fromCf:Lerp(finalCf, a)
		finalFov = easeFromFov + (finalFov - easeFromFov) * a
		if easeT >= 1 then
			easeFromCf = nil
		end
	end

	cam.CFrame = finalCf
	cam.FieldOfView = finalFov
end

return CameraController
