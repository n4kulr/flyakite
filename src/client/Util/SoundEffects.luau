--!strict
-- Zero-403 client SFX engine powered by built-in Roblox client sounds (`rbxasset://sounds/...`)
-- shaped through a dedicated `FlyakiteSfx` SoundGroup with subtle EQ + Reverb, pitch variation,
-- musical semitone combo climbing, per-cue cooldowns, and optional `SoundService` override
-- attributes (`Sfx_Catch`, `Sfx_Launch`, etc.) for seamless future custom `rbxassetid://` swaps.

local SoundService = game:GetService("SoundService")

local SOUND_GROUP_NAME = "FlyakiteSfx"
local CLEANUP_FALLBACK_SEC = 3.0

-- 100% built-in Roblox client sound assets (zero HTTP 403 audio privacy errors in Studio & Live)
local BUILTIN = {
	Swoosh = "rbxasset://sounds/swoosh.wav",
	Snap = "rbxasset://sounds/snap.wav",
	RocketWhoosh = "rbxasset://sounds/Rocket whoosh 01.wav",
	Ping = "rbxasset://sounds/electronicpingshort.wav",
	Switch = "rbxasset://sounds/switch.wav",
	Button = "rbxasset://sounds/button.wav",
	Footstep = "rbxasset://sounds/action_footsteps_plastic.mp3",
	Click = "rbxasset://sounds/clickfast.wav",
}

local rng = Random.new()
local masterVolume = 1.0
local lastPlayedAt: { [string]: number } = {}

local function getOrCreateSoundGroup(): SoundGroup
	local existing = SoundService:FindFirstChild(SOUND_GROUP_NAME)
	if existing and existing:IsA("SoundGroup") then
		return existing
	end

	local group = Instance.new("SoundGroup")
	group.Name = SOUND_GROUP_NAME
	group.Volume = masterVolume

	-- Crisp, warm arcade shaping without harshness
	local eq = Instance.new("EqualizerSoundEffect")
	eq.Name = "SfxEq"
	eq.LowGain = 1.2
	eq.MidGain = 0.4
	eq.HighGain = 1.8
	eq.Priority = 0
	eq.Parent = group

	-- Very light air/space tail so chimes and whooshes feel open in the sky
	local reverb = Instance.new("ReverbSoundEffect")
	reverb.Name = "SfxReverb"
	reverb.DecayTime = 0.42
	reverb.Density = 0.45
	reverb.Diffusion = 0.55
	reverb.DryLevel = 0
	reverb.WetLevel = -19
	reverb.Priority = 1
	reverb.Parent = group

	group.Parent = SoundService
	return group
end

local sfxGroup: SoundGroup = getOrCreateSoundGroup()

local function jitter(basePitch: number, spread: number): number
	return math.max(0.25, basePitch + rng:NextNumber(-spread, spread))
end

local function checkCooldown(cueKey: string, cooldownSec: number): boolean
	local now = os.clock()
	local prev = lastPlayedAt[cueKey]
	if prev and (now - prev) < cooldownSec then
		return false
	end
	lastPlayedAt[cueKey] = now
	return true
end

local function getOverrideSoundId(attrName: string): string?
	local val = SoundService:GetAttribute(attrName)
	if type(val) == "string" and #val > 0 then
		return val
	end
	return nil
end

local function playOneShot(soundId: string, volume: number, pitch: number, timePosition: number?)
	if masterVolume <= 0.001 or volume <= 0.001 then
		return
	end

	local snd = Instance.new("Sound")
	snd.SoundId = soundId
	snd.Volume = math.clamp(volume, 0, 2)
	snd.PlaybackSpeed = math.clamp(pitch, 0.25, 4.0)
	snd.RollOffMaxDistance = 10000
	snd.SoundGroup = sfxGroup
	snd.Parent = sfxGroup
	if timePosition and timePosition > 0 then
		snd.TimePosition = timePosition
	end

	local cleaned = false
	local function cleanup()
		if cleaned then
			return
		end
		cleaned = true
		if snd.Parent ~= nil then
			snd:Destroy()
		end
	end

	snd.Ended:Once(cleanup)
	snd.Stopped:Once(cleanup)
	task.delay(CLEANUP_FALLBACK_SEC, cleanup)

	snd:Play()
end

local function playDelayed(
	delaySec: number,
	soundId: string,
	volume: number,
	pitch: number,
	timePosition: number?
)
	if delaySec <= 0 then
		playOneShot(soundId, volume, pitch, timePosition)
		return
	end
	task.delay(delaySec, function()
		playOneShot(soundId, volume, pitch, timePosition)
	end)
end

local SoundEffects = {}

function SoundEffects.setVolume(vol: number)
	masterVolume = math.clamp(vol, 0, 1)
	sfxGroup.Volume = masterVolume
end

function SoundEffects.getVolume(): number
	return masterVolume
end

-- Energetic kite launch
function SoundEffects.playLaunch()
	if not checkCooldown("Launch", 0.12) then
		return
	end
	local customId = getOverrideSoundId("Sfx_Launch")
	if customId then
		playOneShot(customId, 0.65, jitter(1.0, 0.03))
		return
	end
	playOneShot(BUILTIN.Swoosh, 0.56, jitter(1.15, 0.03))
	playOneShot(BUILTIN.Snap, 0.28, jitter(1.35, 0.04))
end

-- Punchy Kheench pump burst
function SoundEffects.playBurst()
	if not checkCooldown("Burst", 0.08) then
		return
	end
	local customId = getOverrideSoundId("Sfx_Burst")
	if customId then
		playOneShot(customId, 0.60, jitter(1.0, 0.05))
		return
	end
	playOneShot(BUILTIN.Swoosh, 0.50, jitter(1.45, 0.06), 0.02)
	playOneShot(BUILTIN.Snap, 0.16, jitter(1.65, 0.05))
end

-- Exhilarating gust boost hoop
function SoundEffects.playGust()
	if not checkCooldown("Gust", 0.10) then
		return
	end
	local customId = getOverrideSoundId("Sfx_Gust")
	if customId then
		playOneShot(customId, 0.65, jitter(1.0, 0.03))
		return
	end
	playOneShot(BUILTIN.RocketWhoosh, 0.45, jitter(1.35, 0.04))
	playOneShot(BUILTIN.Ping, 0.42, jitter(1.55, 0.03))
end

-- Satisfying pet snag climbing musically by semitones with combo streak
function SoundEffects.playCatch(comboIndex: number?)
	if not checkCooldown("Catch", 0.045) then
		return
	end
	local idx = math.max(1, math.floor(comboIndex or 1))
	local semitoneStep = math.min(idx - 1, 10)
	local scale = 2 ^ (semitoneStep / 12)

	local customId = getOverrideSoundId("Sfx_Catch")
	if customId then
		playOneShot(customId, 0.65, scale)
		return
	end
	playOneShot(BUILTIN.Ping, 0.52, 1.1 * scale)
	playOneShot(BUILTIN.Snap, 0.24, 1.25 + semitoneStep * 0.03)
end

-- Gentle alert double-blip when carry capacity is full
function SoundEffects.playCarryFull()
	if not checkCooldown("CarryFull", 0.35) then
		return
	end
	local customId = getOverrideSoundId("Sfx_CarryFull")
	if customId then
		playOneShot(customId, 0.55, 1.0)
		return
	end
	playOneShot(BUILTIN.Switch, 0.42, 1.25)
	playDelayed(0.09, BUILTIN.Switch, 0.42, 1.05)
end

-- Taut zip when starting reel-in
function SoundEffects.playReelStart()
	if not checkCooldown("ReelStart", 0.18) then
		return
	end
	local customId = getOverrideSoundId("Sfx_ReelStart")
	if customId then
		playOneShot(customId, 0.55, 1.0)
		return
	end
	playOneShot(BUILTIN.Swoosh, 0.45, jitter(0.85, 0.03))
	playOneShot(BUILTIN.Switch, 0.20, 1.30)
end

-- Celebratory cash-in arpeggio when banking caught sky pets
function SoundEffects.playBank(petCount: number?)
	if not checkCooldown("Bank", 0.20) then
		return
	end
	local count = math.max(1, math.floor(petCount or 1))
	local customId = getOverrideSoundId("Sfx_Bank")
	if customId then
		playOneShot(customId, 0.70, 1.0)
		return
	end
	playOneShot(BUILTIN.Button, 0.38, 1.35)
	playOneShot(BUILTIN.Ping, 0.46, 1.00)
	playDelayed(0.07, BUILTIN.Ping, 0.48, 1.26)
	playDelayed(0.14, BUILTIN.Ping, 0.52, 1.50)
	if count >= 4 then
		playDelayed(0.21, BUILTIN.Ping, 0.46, 1.89)
	end
end

-- Triumphant 4-note rising discovery fanfare for unlocking a new sky world
function SoundEffects.playNewWorld()
	if not checkCooldown("NewWorld", 0.50) then
		return
	end
	local customId = getOverrideSoundId("Sfx_NewWorld")
	if customId then
		playOneShot(customId, 0.75, 1.0)
		return
	end
	playOneShot(BUILTIN.Swoosh, 0.40, 0.95)
	playOneShot(BUILTIN.Ping, 0.48, 1.00)
	playDelayed(0.085, BUILTIN.Ping, 0.50, 1.26)
	playDelayed(0.17, BUILTIN.Ping, 0.52, 1.50)
	playDelayed(0.14, BUILTIN.Swoosh, 0.32, 1.38)
	playDelayed(0.255, BUILTIN.Ping, 0.56, 2.00)
end

-- Juicy coin pickup from Pet Pen pads
function SoundEffects.playPenCollect()
	if not checkCooldown("PenCollect", 0.07) then
		return
	end
	local customId = getOverrideSoundId("Sfx_PenCollect")
	if customId then
		playOneShot(customId, 0.60, jitter(1.0, 0.04))
		return
	end
	playOneShot(BUILTIN.Button, 0.42, jitter(1.65, 0.04))
	playDelayed(0.05, BUILTIN.Ping, 0.44, jitter(1.85, 0.03))
end

-- Crisp, non-fatiguing treadmill training cadence
function SoundEffects.playTrainTick(stepIndex: number?)
	if not checkCooldown("TrainTick", 0.09) then
		return
	end
	local step = math.floor(stepIndex or 0)
	local customId = getOverrideSoundId("Sfx_TrainTick")
	if customId then
		playOneShot(customId, 0.35, 1.0 + (step % 2) * 0.05)
		return
	end
	local stridePitch = 1.15 + (step % 2) * 0.06
	playOneShot(BUILTIN.Footstep, 0.26, jitter(stridePitch, 0.03), 0.02)
	playOneShot(BUILTIN.Swoosh, 0.14, jitter(1.60, 0.05), 0.03)
end

-- Bright ascending power-up chime on treadmill level-up
function SoundEffects.playTrainLevelUp()
	if not checkCooldown("TrainLevelUp", 0.25) then
		return
	end
	local customId = getOverrideSoundId("Sfx_TrainLevelUp")
	if customId then
		playOneShot(customId, 0.65, 1.0)
		return
	end
	playOneShot(BUILTIN.Ping, 0.48, 1.35)
	playDelayed(0.08, BUILTIN.Ping, 0.54, 1.75)
	playDelayed(0.08, BUILTIN.Button, 0.26, 1.60)
end

-- Magical warp whoosh for Sky Portal teleports
function SoundEffects.playPortalTeleport()
	if not checkCooldown("PortalTeleport", 0.30) then
		return
	end
	local customId = getOverrideSoundId("Sfx_PortalTeleport")
	if customId then
		playOneShot(customId, 0.70, 1.0)
		return
	end
	playOneShot(BUILTIN.RocketWhoosh, 0.48, 1.50)
	playOneShot(BUILTIN.Ping, 0.40, 0.90)
	playDelayed(0.09, BUILTIN.Ping, 0.46, 1.40)
end

-- Crisp purchase confirmation
function SoundEffects.playUpgradeBuy()
	if not checkCooldown("UpgradeBuy", 0.12) then
		return
	end
	local customId = getOverrideSoundId("Sfx_UpgradeBuy")
	if customId then
		playOneShot(customId, 0.65, 1.0)
		return
	end
	playOneShot(BUILTIN.Button, 0.45, 1.40)
	playDelayed(0.04, BUILTIN.Ping, 0.42, 1.25)
	playDelayed(0.11, BUILTIN.Ping, 0.46, 1.58)
end

-- Clean tactile UI click
function SoundEffects.playUiClick()
	if not checkCooldown("UiClick", 0.04) then
		return
	end
	local customId = getOverrideSoundId("Sfx_UiClick")
	if customId then
		playOneShot(customId, 0.45, jitter(1.0, 0.03))
		return
	end
	playOneShot(BUILTIN.Click, 0.35, jitter(1.15, 0.03))
end

-- Gentle low thud for invalid / insufficient-funds actions
function SoundEffects.playError()
	if not checkCooldown("Error", 0.18) then
		return
	end
	local customId = getOverrideSoundId("Sfx_Error")
	if customId then
		playOneShot(customId, 0.45, 1.0)
		return
	end
	playOneShot(BUILTIN.Switch, 0.35, 0.65)
end

return SoundEffects
