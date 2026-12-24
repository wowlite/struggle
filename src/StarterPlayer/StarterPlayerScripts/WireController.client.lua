--[[
	WireController.client.lua  (StarterPlayerScripts.WireController)
	High-feel 2.5D Gogunbuntu-style auto-runner + one-button Jump & Wire Swing:
	  - PC (Space / Left Click / W / Up) & Mobile (full-screen touch) unified
	  - Ground tap -> snappy jump (coyote time + jump buffer)
	  - Air hold -> hooks closest glowing WireAnchor ahead OR dynamic 48-deg sky hook
	  - Deterministic 2D pendulum physics via LinearVelocity (zero double-gravity drag!)
	    converts downward fall speed into forward tangential whip speed
	  - Hold builds wire tension into the rising Sweet Spot -> crisp audio/visual cue
	  - Release -> 32ms impact hit-stop (on Perfect), slingshot launch boost, 360 flip,
	    air-chain multiplier, shockwave & afterimage trail!
]]

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local ContextActionService = game:GetService("ContextActionService")
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Modules = ReplicatedStorage:WaitForChild("Modules")
local Config = require(Modules.Config)
local CosmeticsData = require(Modules.CosmeticsData)
local CosmeticBuilder = require(Modules.CosmeticBuilder)
local ClientBus = require(Modules.ClientBus)
local UIKit = require(Modules.UIKit)
local Remotes = ReplicatedStorage:WaitForChild("Remotes")

local CharacterAnimator = require(script.Parent:WaitForChild("CharacterAnimator"))

local LocalPlayer = Players.LocalPlayer
local States = Config.States

------------------------------------------------------------------------
-- Optional Roblox PlayerModule controls toggle (disables WASD/thumbstick while racing)
------------------------------------------------------------------------
local controlsObj: any = nil
local controlsEnabled = true
task.spawn(function()
	local ps = LocalPlayer:WaitForChild("PlayerScripts", 10)
	local pm = ps and ps:WaitForChild("PlayerModule", 10)
	if pm then
		local ok, mod = pcall(require, pm)
		if ok and mod and mod.GetControls then
			controlsObj = mod:GetControls()
			if not controlsEnabled then
				controlsObj:Disable()
			end
		end
	end
end)

local function setDefaultControls(enabled: boolean)
	if controlsEnabled == enabled then
		return
	end
	controlsEnabled = enabled
	if controlsObj then
		if enabled then
			controlsObj:Enable()
		else
			controlsObj:Disable()
		end
	end
end

------------------------------------------------------------------------
-- Character & mover references
------------------------------------------------------------------------
local rootPart: BasePart? = nil
local humanoid: Humanoid? = nil
local rootAtt: Attachment? = nil
local handAtt: Attachment? = nil
local linearVel: LinearVelocity? = nil
local alignOri: AlignOrientation? = nil
local animator: CharacterAnimator.AnimatorHandle? = nil

-- Active race & movement state
local raceElapsed = 0
local extraMomentum = 0
local grounded = false
local wasGrounded = false
local coyoteTimer = 0
local jumpBuffer = 0
local holding = false
local holdingWire = false
local holdTime = 0
local jumpedThisPress = false
local releaseCooldown = 0
local invulnUntil = 0
local lastAirVy = 0
local hitObstacles: { [BasePart]: number } = {}
local localDeadLock = false

-- Active wire swing & slingshot state
local swinging = false
local wireAnchorPart: BasePart? = nil
local wireAnchorPos = Vector3.zero
local wireIsRoofEdge = false
local lastReleasedAnchor: BasePart? = nil
local lastReleasedAt = 0
local wireRopeLen = 24
local wireShootAlpha = 0
local wireHandle: any = nil
local wireTargetAtt: Attachment? = nil
local swingVel = Vector3.zero
local swingHoldTime = 0
local swingCharge = 0
local inSweetSpot = false
local sweetSpotAnnounced = false
local swingChain = 0

-- Micro hit-stop (impact freeze-frame on Perfect Slingshot!)
local hitStopTimer = 0
local pendingLaunchVel: Vector3? = nil

local FACING_RIGHT = CFrame.lookAt(Vector3.zero, Vector3.new(1, 0, 0))

local wireMissCooldown = 0

local function getBaseRunSpeed(): number
	local meters = 0
	if rootPart then
		local startX = ClientBus.State.TrackStartX or Config.Track.StartX
		meters = math.max(0, (rootPart.Position.X - startX) / Config.Track.StudsPerMeter)
	end
	local ramp = meters * (Config.Movement.SpeedRampPerMeter or 0.009)
	return math.min(Config.Movement.BaseSpeed + ramp, Config.Movement.MaxSpeed)
end

------------------------------------------------------------------------
-- Wire visuals
------------------------------------------------------------------------
local function destroyWireVisual()
	if wireHandle then
		wireHandle.Destroy()
		wireHandle = nil
	end
	if wireTargetAtt then
		wireTargetAtt:Destroy()
		wireTargetAtt = nil
	end
end

local function createWireVisual()
	destroyWireVisual()
	if not rootPart then
		return
	end
	local rawSkinId = (LocalPlayer:GetAttribute("WireSkin") :: string?) or "wire_classic_rope"
	local skinId = CosmeticsData.ResolveId(rawSkinId) or "wire_classic_rope"
	local def = CosmeticsData.ById[skinId] or CosmeticsData.ById["wire_classic_rope"]

	local originAtt = handAtt or rootAtt
	if not originAtt then
		return
	end

	wireTargetAtt = Instance.new("Attachment")
	wireTargetAtt.Name = "WireTargetAtt"
	wireTargetAtt.WorldPosition = originAtt.WorldPosition
	wireTargetAtt.Parent = workspace.Terrain

	wireShootAlpha = 0
	wireHandle = CosmeticBuilder.CreateWire(def, originAtt, wireTargetAtt, workspace.Terrain)
end

------------------------------------------------------------------------
-- Wire 3-stage sound system (Attach / Swing loop / Release)
------------------------------------------------------------------------
local wireSwingSound: Sound? = nil
local wireSwingTween: Tween? = nil
local wireSwingGen = 0
local wireSwingFadeInElapsed = 0
local wireSwingActive = false

local function randomPitchOffset(minOff: number?, maxOff: number?): number
	local lo = minOff or 0
	local hi = maxOff or 0
	if hi <= lo then
		return lo
	end
	return lo + math.random() * (hi - lo)
end

local function ensureWireSwingSound(): Sound
	local s = wireSwingSound
	if s and s.Parent then
		return s
	end
	local swingCfg = Config.WireSounds and Config.WireSounds.Swing
	local sound = Instance.new("Sound")
	sound.Name = "WireSwingWindLoop"
	sound.SoundId = (swingCfg and swingCfg.SoundId) or Config.Sounds.Fall
	sound.Volume = 0
	sound.PlaybackSpeed = (swingCfg and swingCfg.PlaybackSpeed) or 0.90
	sound.Looped = true
	sound.Parent = SoundService
	wireSwingSound = sound
	return sound
end

local function playWireAttachSound(isRoofEdge: boolean)
	local cfg = Config.WireSounds and Config.WireSounds.Attach
	local primaryId = (cfg and cfg.SoundId) or Config.Sounds.WireClink
	local primaryVol = (cfg and cfg.Volume) or 0.46
	local basePitch = (cfg and cfg.PlaybackSpeed) or 2.25
	local pitchDelta = randomPitchOffset(cfg and cfg.PitchRandomMin, cfg and cfg.PitchRandomMax)
	local roofBonus = isRoofEdge and 0.10 or 0
	if primaryId and primaryId ~= "" then
		UIKit.PlaySound(primaryId, primaryVol, math.max(0.2, basePitch + roofBonus + pitchDelta))
	end
	local secondaryId = cfg and cfg.SecondarySoundId
	if secondaryId and secondaryId ~= "" then
		local secVol = cfg.SecondaryVolume or 0.34
		local secPitch = cfg.SecondaryPlaybackSpeed or 1.92
		UIKit.PlaySound(secondaryId, secVol, math.max(0.2, secPitch + pitchDelta * 0.8))
	end
end

local function startWireSwingSound()
	local cfg = Config.WireSounds and Config.WireSounds.Swing
	if not cfg or not cfg.SoundId or cfg.SoundId == "" then
		return
	end
	wireSwingGen += 1
	wireSwingActive = true
	wireSwingFadeInElapsed = 0
	if wireSwingTween then
		wireSwingTween:Cancel()
		wireSwingTween = nil
	end
	local sound = ensureWireSwingSound()
	if sound.SoundId ~= cfg.SoundId then
		sound.SoundId = cfg.SoundId
	end
	sound.Volume = 0
	sound.PlaybackSpeed = cfg.PlaybackSpeed or 0.90
	sound.Looped = true
	if not sound.IsPlaying then
		sound:Play()
	end
end

local function updateWireSwingSound(speed: number, baseRun: number, dt: number)
	if not wireSwingActive then
		return
	end
	local cfg = Config.WireSounds and Config.WireSounds.Swing
	local sound = wireSwingSound
	if not cfg or not sound or not sound.Parent then
		return
	end
	wireSwingFadeInElapsed += dt
	local fadeInTime = math.max(cfg.FadeInTime or 0.08, 0.01)
	local fadeAlpha = math.clamp(wireSwingFadeInElapsed / fadeInTime, 0, 1)

	local maxRef = math.max(Config.Wire.MaxSwingSpeed or 88, baseRun + 1)
	local minRef = math.max(baseRun * 0.75, 1)
	local spdT = math.clamp((speed - minRef) / math.max(maxRef - minRef, 1), 0, 1)

	local minVol = cfg.Volume or 0.18
	local maxVol = cfg.MaxVolume or 0.54
	local minPitch = cfg.PlaybackSpeed or 0.90
	local maxPitch = cfg.MaxPlaybackSpeed or 1.55

	sound.Volume = (minVol + (maxVol - minVol) * spdT) * fadeAlpha
	sound.PlaybackSpeed = minPitch + (maxPitch - minPitch) * spdT
end

local function stopWireSwingSound(instant: boolean?)
	wireSwingGen += 1
	local myGen = wireSwingGen
	wireSwingActive = false
	wireSwingFadeInElapsed = 0
	if wireSwingTween then
		wireSwingTween:Cancel()
		wireSwingTween = nil
	end
	local sound = wireSwingSound
	if not sound or not sound.Parent then
		return
	end
	local cfg = Config.WireSounds and Config.WireSounds.Swing
	local fadeOut = (cfg and cfg.FadeOutTime) or 0.14
	if instant or fadeOut <= 0.01 or not sound.IsPlaying then
		sound:Stop()
		sound.Volume = 0
		return
	end
	local tw = TweenService:Create(sound, TweenInfo.new(fadeOut, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		Volume = 0,
	})
	wireSwingTween = tw
	tw.Completed:Connect(function()
		if wireSwingGen == myGen and sound.Parent then
			sound:Stop()
			sound.Volume = 0
			wireSwingTween = nil
		end
	end)
	tw:Play()
end

local function playWireReleaseSound(wasPerfect: boolean)
	local cfg = Config.WireSounds and Config.WireSounds.Release
	local soundId = (cfg and cfg.SoundId) or Config.Sounds.Release
	if not soundId or soundId == "" then
		return
	end
	local vol = wasPerfect and ((cfg and cfg.PerfectVolume) or 0.68) or ((cfg and cfg.Volume) or 0.56)
	local basePitch = wasPerfect and ((cfg and cfg.PerfectPlaybackSpeed) or 1.34) or ((cfg and cfg.PlaybackSpeed) or 1.18)
	local pitchDelta = randomPitchOffset(cfg and cfg.PitchRandomMin, cfg and cfg.PitchRandomMax)
	UIKit.PlaySound(soundId, vol, math.max(0.2, basePitch + pitchDelta))
end

local function applyLaunchVelocity(vel: Vector3)
	if not rootPart or not linearVel then
		return
	end
	local baseRun = getBaseRunSpeed()
	local maxMom = Config.Wire.BoostMaxMomentum or 30
	extraMomentum = math.clamp(vel.X - baseRun, 0, maxMom)
	linearVel.MaxAxesForce = Vector3.new(1e5, 0, 1e5)
	linearVel.VectorVelocity = Vector3.new(baseRun + extraMomentum, 0, -rootPart.Position.Z * 30)
	rootPart.AssemblyLinearVelocity = Vector3.new(vel.X, vel.Y, 0)
	if humanoid then
		humanoid:ChangeState(Enum.HumanoidStateType.Freefall)
	end
end

local function detachWire(applyBoost: boolean)
	if not swinging then
		stopWireSwingSound(true)
		return
	end
	stopWireSwingSound(not applyBoost)

	local wasPerfect = inSweetSpot or (swingCharge >= 0.62 and swingVel.Y > 4)
	local launchRefVel = swingVel
	lastReleasedAnchor = wireAnchorPart
	lastReleasedAt = os.clock()

	swinging = false
	wireAnchorPart = nil
	wireIsRoofEdge = false
	swingHoldTime = 0
	swingCharge = 0
	inSweetSpot = false
	sweetSpotAnnounced = false
	releaseCooldown = Config.Wire.CooldownAfterRelease

	ClientBus.State.Swinging = false
	ClientBus.State.SwingCharge = 0
	ClientBus.State.InSweetSpot = false
	ClientBus.State.ActiveAnchorPos = nil

	destroyWireVisual()
	Remotes.WireAction:FireServer("Detach")

	if applyBoost and rootPart then
		swingChain += 1
		ClientBus.State.SwingChain = swingChain

		local baseRun = getBaseRunSpeed()
		local pb = Config.Wire.PerfectBoost
		local rb = Config.Wire.ReleaseBoost
		local boostX = wasPerfect and (Config.Wire.PerfectBoostImpulse or pb.X) or (Config.Wire.ReleaseBoostImpulse or rb.X)
		local boostY = wasPerfect and pb.Y or rb.Y
		local maxExitVx = math.min(baseRun + (Config.Wire.BoostMaxMomentum or 30), Config.Wire.MaxSwingSpeed)
		local nextVx = math.clamp(math.max(launchRefVel.X, baseRun) + boostX, baseRun + boostX * 0.6, maxExitVx)
		local nextVy = math.clamp(math.max(launchRefVel.Y, 10) + boostY, Config.Wire.ReleaseMinVy or 46, Config.Wire.ReleaseMaxVy or 70)
		local launchVec = Vector3.new(nextVx, nextVy, 0)

		applyLaunchVelocity(launchVec)

		if animator then
			animator.TriggerFlip()
		end

		playWireReleaseSound(wasPerfect)

		ClientBus.Fire("WireReleased", rootPart.Position, wasPerfect, swingChain)
		ClientBus.Fire("CameraShake", wasPerfect and 0.45 or 0.24)
	else
		extraMomentum = math.min(extraMomentum, 4)
	end
end

------------------------------------------------------------------------
-- Anchor targeting: RoofEdge (처마 끝) 우선 + WireAnchor (목조 처마)
-- ★ 허공 와이어 절대 금지!
------------------------------------------------------------------------
local function findBestAnchor(origin: Vector3): BasePart?
	local best: BasePart? = nil
	local bestScore = math.huge
	local cfg = Config.Wire
	local now = os.clock()

	local function consider(inst: Instance, maxRange: number, minDy: number, minDx: number, priorityBias: number)
		if inst:IsA("BasePart") and inst.Parent then
			if inst == lastReleasedAnchor and (now - lastReleasedAt) < 0.45 then
				return
			end
			local delta = inst.Position - origin
			local dx, dy = delta.X, delta.Y
			if dx >= minDx and dx <= maxRange and dy >= minDy then
				local dist = math.sqrt(dx * dx + dy * dy)
				if dist <= maxRange and dist >= 5.5 then
					local angleDeg = math.deg(math.atan2(dy, math.max(dx, 0.1)))
					local angleErr = math.abs(angleDeg - cfg.PreferredAngle)
					local score = dist + angleErr * cfg.AnglePenalty + priorityBias
					if score < bestScore then
						bestScore = score
						best = inst
					end
				end
			end
		end
	end

	-- 1) 실제 한옥 지붕 처마 끝 (RoofEdge 태그) — 높은 지붕 당겨 오르기 최우선!
	local edgeRange = (cfg.RoofEdgeMaxRange or cfg.MaxRange) - 1
	local edgeMinH = cfg.RoofEdgeMinHeight or -2.0
	for _, inst in ipairs(CollectionService:GetTagged("RoofEdge")) do
		consider(inst, edgeRange, edgeMinH, 4, -8)
	end

	-- 2) 목조 한옥 처마 지지대 (WireAnchor 태그)
	for _, inst in ipairs(CollectionService:GetTagged("WireAnchor")) do
		consider(inst, cfg.MaxRange - 1, cfg.MinHeightAbove, 2, 0)
	end

	return best
end

-- 허공 발사 시 짧게 뻗었다가 빗나가는 실패 연출 (절대 매달리지 않음)
local function triggerWireMiss()
	if not rootPart or wireMissCooldown > 0 then
		return
	end
	wireMissCooldown = Config.Wire.MissCooldown or 0.28
	local originAtt = handAtt or rootAtt
	local startPos = originAtt and originAtt.WorldPosition or rootPart.Position
	local rad = math.rad(Config.Wire.PreferredAngle)
	local dist = Config.Wire.MissRange or 20
	local missPos = Vector3.new(startPos.X + math.cos(rad) * dist, startPos.Y + math.sin(rad) * dist, 0)

	UIKit.PlaySound(Config.Sounds.WireMiss or Config.Sounds.Release, 0.32, 0.68)
	ClientBus.Fire("WireMissed", originAtt, missPos)
end

local function tryAttachWire(playMissFx: boolean?): boolean
	if swinging or releaseCooldown > 0 or hitStopTimer > 0 or not rootPart then
		return false
	end

	local pos = rootPart.Position
	local targetAnchor = findBestAnchor(pos)
	if not targetAnchor then
		-- 허공 와이어 절대 금지: 빈 공간에 쏘면 짧은 실패 연출만 출력
		if playMissFx then
			triggerWireMiss()
		end
		return false
	end

	local targetPos = targetAnchor.Position
	local isRoofEdge = CollectionService:HasTag(targetAnchor, "RoofEdge")

	swinging = true
	wireAnchorPart = targetAnchor
	wireIsRoofEdge = isRoofEdge
	wireAnchorPos = targetPos
	wireRopeLen = math.clamp((pos - wireAnchorPos).Magnitude, Config.Wire.MinRopeLength, Config.Wire.MaxRange - 1)
	swingHoldTime = 0
	swingCharge = 0
	inSweetSpot = false
	sweetSpotAnnounced = false

	-- 고군분투식 당김 시작: 현재 기본 속도 기반 제한(폭주 방지) + 처마 끝으로 앞·위 당김 성분 부여
	local curVel = rootPart.AssemblyLinearVelocity
	local baseRun = getBaseRunSpeed()
	local maxAllowed = math.min(baseRun * (Config.Wire.SpeedMultiplier or 1.18), Config.Wire.MaxSwingSpeed)

	if isRoofEdge then
		local toAnchor = wireAnchorPos - pos
		local pullDir = toAnchor.Magnitude > 0.5 and toAnchor.Unit or Vector3.new(0.7, 0.7, 0)
		local vx = math.clamp(math.max(curVel.X, baseRun) + 3, baseRun, maxAllowed)
		local vy = math.clamp(math.max(curVel.Y * 0.5, 8) + pullDir.Y * 26, 10, 48)
		swingVel = Vector3.new(vx, vy, 0)
	else
		local rel = Vector3.new(pos.X - wireAnchorPos.X, pos.Y - wireAnchorPos.Y, 0)
		local dist = math.max(rel.Magnitude, 1)
		local rUnit = rel / dist
		local tangent = Vector3.new(-rUnit.Y, rUnit.X, 0)
		if tangent.X < 0 then
			tangent = -tangent
		end
		local tangSpeed = math.clamp(math.max(curVel:Dot(tangent), baseRun), baseRun * 0.95, maxAllowed)
		swingVel = tangent * tangSpeed
	end

	ClientBus.State.Swinging = true
	ClientBus.State.SwingCharge = 0
	ClientBus.State.InSweetSpot = false
	ClientBus.State.ActiveAnchorPos = wireAnchorPos

	createWireVisual()
	Remotes.WireAction:FireServer("Attach", wireAnchorPos)
	playWireAttachSound(isRoofEdge)
	startWireSwingSound()
	ClientBus.Fire("WireAttached", wireAnchorPos, true)
	ClientBus.Fire("CameraShake", 0.18)
	return true
end

------------------------------------------------------------------------
-- Ground jump
------------------------------------------------------------------------
local function doJump()
	if not rootPart or not humanoid then
		return
	end
	humanoid:ChangeState(Enum.HumanoidStateType.Jumping)
	local vel = rootPart.AssemblyLinearVelocity
	rootPart.AssemblyLinearVelocity = Vector3.new(vel.X, Config.Movement.JumpPower, 0)
	grounded = false
	coyoteTimer = 0
	jumpBuffer = 0
	jumpedThisPress = true

	UIKit.PlaySound(Config.Sounds.Jump, 0.45, 1.0 + math.random() * 0.08)
	if animator then
		animator.TriggerJump()
	end
	ClientBus.Fire("Jumped", rootPart.Position)
end

------------------------------------------------------------------------
-- Unified one-button press / release
------------------------------------------------------------------------
local function isRacing(): boolean
	return (LocalPlayer:GetAttribute("State") or States.Lobby) == States.Racing
end

local function onActionPress()
	if not isRacing() then
		return
	end
	holding = true
	holdTime = 0
	jumpedThisPress = false

	if grounded or coyoteTimer > 0 then
		doJump()
	else
		if not tryAttachWire(true) then
			jumpBuffer = Config.Movement.JumpBuffer
		end
	end
end

local function onActionRelease()
	holding = false
	holdTime = 0
	jumpedThisPress = false
	if swinging then
		detachWire(true)
	end
end

local function onJumpPress()
	if not isRacing() or swinging then
		return
	end
	if grounded or coyoteTimer > 0 then
		doJump()
	else
		jumpBuffer = Config.Movement.JumpBuffer
	end
end

local function onWirePress()
	if not isRacing() then
		return
	end
	holdingWire = true
	if not swinging then
		if not grounded then
			tryAttachWire(true)
		else
			local target = rootPart and findBestAnchor(rootPart.Position) or nil
			if target and CollectionService:HasTag(target, "RoofEdge") then
				tryAttachWire(true)
			elseif not target then
				triggerWireMiss()
			end
		end
	end
end

local function onWireRelease()
	holdingWire = false
	if swinging and not holding then
		detachWire(true)
	end
end

ContextActionService:BindActionAtPriority("WireRushJump", function(_, inputState)
	if not isRacing() then
		return Enum.ContextActionResult.Pass
	end
	if inputState == Enum.UserInputState.Begin then
		onJumpPress()
	end
	return Enum.ContextActionResult.Sink
end, false, Enum.ContextActionPriority.High.Value + 50, Enum.KeyCode.Space, Enum.KeyCode.W, Enum.KeyCode.Up)

ContextActionService:BindActionAtPriority("WireRushWire", function(_, inputState)
	if not isRacing() then
		return Enum.ContextActionResult.Pass
	end
	if inputState == Enum.UserInputState.Begin then
		onWirePress()
	elseif inputState == Enum.UserInputState.End then
		onWireRelease()
	end
	return Enum.ContextActionResult.Sink
end, false, Enum.ContextActionPriority.High.Value + 50, Enum.KeyCode.LeftShift, Enum.KeyCode.RightShift)

UserInputService.InputBegan:Connect(function(input, gameProcessed)
	if gameProcessed or not isRacing() then
		return
	end
	if input.UserInputType == Enum.UserInputType.MouseButton1 then
		onWirePress()
	elseif input.UserInputType == Enum.UserInputType.Touch then
		onActionPress()
	end
end)

UserInputService.InputEnded:Connect(function(input)
	if input.UserInputType == Enum.UserInputType.MouseButton1 then
		if holdingWire or (swinging and not holding) then
			onWireRelease()
		end
	elseif input.UserInputType == Enum.UserInputType.Touch then
		if holding or swinging then
			onActionRelease()
		end
	end
end)

ClientBus.On("TouchAction", function(down: boolean)
	if down then
		onActionPress()
	else
		onActionRelease()
	end
end)

------------------------------------------------------------------------
-- Character setup
------------------------------------------------------------------------
local function setupCharacter(char: Model)
	detachWire(false)
	stopWireSwingSound(true)
	hitStopTimer = 0
	pendingLaunchVel = nil
	if animator then
		animator.Destroy()
		animator = nil
	end

	rootPart = char:WaitForChild("HumanoidRootPart", 10) :: BasePart?
	humanoid = char:WaitForChild("Humanoid", 10) :: Humanoid?
	if not rootPart or not humanoid then
		return
	end

	humanoid.UseJumpPower = true
	humanoid.JumpPower = Config.Movement.JumpPower
	humanoid.AutoRotate = true
	humanoid:SetStateEnabled(Enum.HumanoidStateType.FallingDown, false)
	humanoid:SetStateEnabled(Enum.HumanoidStateType.Ragdoll, false)

	rootAtt = rootPart:FindFirstChild("RootAttachment") :: Attachment?
	if not rootAtt then
		rootAtt = Instance.new("Attachment")
		rootAtt.Name = "RootAttachment"
		rootAtt.Parent = rootPart
	end

	local rightHand = (char:FindFirstChild("RightHand") or char:FindFirstChild("Right Arm") or rootPart) :: BasePart
	handAtt = Instance.new("Attachment")
	handAtt.Name = "WireHandAtt"
	handAtt.Position = Vector3.new(0, -0.3, 0)
	handAtt.Parent = rightHand

	linearVel = Instance.new("LinearVelocity")
	linearVel.Name = "RunnerVelocity"
	linearVel.Attachment0 = rootAtt
	linearVel.RelativeTo = Enum.ActuatorRelativeTo.World
	linearVel.VelocityConstraintMode = Enum.VelocityConstraintMode.Vector
	linearVel.ForceLimitMode = Enum.ForceLimitMode.PerAxis
	linearVel.MaxAxesForce = Vector3.new(0, 0, 0)
	linearVel.VectorVelocity = Vector3.zero
	linearVel.Enabled = false
	linearVel.Parent = rootPart

	alignOri = Instance.new("AlignOrientation")
	alignOri.Name = "RunnerFacing"
	alignOri.Mode = Enum.OrientationAlignmentMode.OneAttachment
	alignOri.Attachment0 = rootAtt
	alignOri.CFrame = FACING_RIGHT
	alignOri.MaxTorque = 1e6
	alignOri.Responsiveness = 40
	alignOri.Enabled = false
	alignOri.Parent = rootPart

	animator = CharacterAnimator.Attach(char)
end

LocalPlayer.CharacterAdded:Connect(setupCharacter)
if LocalPlayer.Character then
	task.spawn(setupCharacter, LocalPlayer.Character)
end

------------------------------------------------------------------------
-- Run state resets (수동 시작 / 즉시 재도전 / 로비 대기)
------------------------------------------------------------------------
local function resetRunVars()
	detachWire(false)
	stopWireSwingSound(true)
	wireIsRoofEdge = false
	lastReleasedAnchor = nil
	lastReleasedAt = 0
	localDeadLock = false
	hitStopTimer = 0
	pendingLaunchVel = nil
	raceElapsed = 0
	extraMomentum = 0
	swingChain = 0
	ClientBus.State.SwingChain = 0
	holding = false
	holdingWire = false
	holdTime = 0
	jumpedThisPress = false
	jumpBuffer = 0
	coyoteTimer = 0
	hitObstacles = {}
end

LocalPlayer:GetAttributeChangedSignal("RunId"):Connect(resetRunVars)

Remotes.MatchState.OnClientEvent:Connect(function(payload)
	if type(payload) ~= "table" then
		return
	end
	if payload.Phase == "Racing" and typeof(payload.SpawnCF) == "CFrame" then
		resetRunVars()
		local char = LocalPlayer.Character
		local root = char and (char:FindFirstChild("HumanoidRootPart") :: BasePart?)
		if char and root then
			local spawnCF: CFrame = payload.SpawnCF
			if root.Position.Y < (Config.Track.FallY + 12) or (root.Position - spawnCF.Position).Magnitude > 12 then
				char:PivotTo(spawnCF)
				root.AssemblyLinearVelocity = Vector3.zero
				root.AssemblyAngularVelocity = Vector3.zero
			end
		end
	end
end)

LocalPlayer:GetAttributeChangedSignal("State"):Connect(function()
	local st = LocalPlayer:GetAttribute("State") or States.Ready
	if st == States.Racing then
		localDeadLock = false
		if raceElapsed == 0 then
			extraMomentum = 0
			swingChain = 0
			ClientBus.State.SwingChain = 0
			hitObstacles = {}
		end
	elseif st == States.Ready or st == States.Countdown or st == States.Lobby then
		resetRunVars()
	else
		detachWire(false)
		hitStopTimer = 0
		pendingLaunchVel = nil
		holding = false
		holdingWire = false
	end
end)

------------------------------------------------------------------------
-- Ground raycast helper
------------------------------------------------------------------------
local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Include

local function checkGrounded(root: BasePart, hum: Humanoid): boolean
	if hum.FloorMaterial ~= Enum.Material.Air then
		return true
	end
	local track = workspace:FindFirstChild("ActiveTrack")
	if not track then
		return false
	end
	rayParams.FilterDescendantsInstances = { track }
	local hipDist = hum.HipHeight + root.Size.Y * 0.5 + 0.55
	local hit = workspace:Raycast(root.Position, Vector3.new(0, -hipDist, 0), rayParams)
	return hit ~= nil
end

------------------------------------------------------------------------
-- Obstacles (충돌 시 즉시 정지 + 결과창)
------------------------------------------------------------------------
local function checkTrackTriggers(root: BasePart, now: number)
	if localDeadLock then
		return
	end
	local pos = root.Position

	if now >= invulnUntil then
		for _, obs in ipairs(CollectionService:GetTagged("Obstacle")) do
			if obs:IsA("BasePart") and obs.Parent then
				local lastHit = hitObstacles[obs]
				if not lastHit or now - lastHit > 2 then
					local d = pos - obs.Position
					if math.abs(d.X) <= obs.Size.X * 0.5 + 1.3 and math.abs(d.Y) <= obs.Size.Y * 0.5 + 1.5 and math.abs(d.Z) <= 4 then
						hitObstacles[obs] = now
						localDeadLock = true
						extraMomentum = 0
						swingChain = 0
						ClientBus.State.SwingChain = 0
						if swinging then
							detachWire(false)
						end
						if linearVel then
							linearVel.Enabled = false
						end
						root.AssemblyLinearVelocity = Vector3.zero
						if animator then
							animator.TriggerStumble()
						end
						UIKit.PlaySound(Config.Sounds.Stumble, 0.7, 0.9)
						Remotes.RunAction:FireServer("Died", "Obstacle")
						ClientBus.Fire("Stumbled", root.Position)
						ClientBus.Fire("CameraShake", 1.1)
						break
					end
				end
			end
		end
	end
end

-- Apply configurable world gravity from Config.Tuning
if Config.Movement.WorldGravity then
	workspace.Gravity = Config.Movement.WorldGravity
end

------------------------------------------------------------------------
-- Main Heartbeat physics & animation loop
------------------------------------------------------------------------
RunService.Heartbeat:Connect(function(dt: number)
	dt = math.min(dt, 0.05)
	local state = (LocalPlayer:GetAttribute("State") :: string?) or States.Lobby

	local inRaceMode = (state == States.Ready or state == States.Racing or state == States.Countdown or state == States.Finished)
	setDefaultControls(state == States.Lobby)

	if not rootPart or not humanoid or not linearVel or not alignOri then
		ClientBus.State.TargetAnchor = nil
		return
	end

	if not inRaceMode then
		linearVel.Enabled = false
		alignOri.Enabled = false
		humanoid.AutoRotate = true
		ClientBus.State.TargetAnchor = nil
		ClientBus.State.Speed = 0
		ClientBus.State.SpeedRatio = 0
		if animator then
			animator.SetEnabled(false)
		end
		return
	end

	humanoid.AutoRotate = false
	alignOri.Enabled = true
	alignOri.CFrame = FACING_RIGHT
	if animator then
		animator.SetEnabled(true)
	end

	if state == States.Ready or state == States.Countdown then
		linearVel.Enabled = false
		ClientBus.State.TargetAnchor = nil
		ClientBus.State.Speed = 0
		ClientBus.State.SpeedRatio = 0
		if animator then
			animator.SetState("Countdown", 0)
		end
		return
	end

	if state == States.Finished then
		linearVel.Enabled = true
		linearVel.MaxAxesForce = Vector3.new(1e5, 0, 1e5)
		linearVel.VectorVelocity = Vector3.new(0, 0, -rootPart.Position.Z * 25)
		ClientBus.State.TargetAnchor = nil
		ClientBus.State.Speed = 0
		ClientBus.State.SpeedRatio = 0
		if animator then
			animator.SetState("Finish", 0)
		end
		return
	end

	-- Active Racing!
	if localDeadLock then
		linearVel.Enabled = false
		return
	end

	-- 낙사 즉시 감지 -> 클라이언트 즉시 멈춤 + 서버 결과창 요청
	if raceElapsed >= 0.35 and rootPart.Position.Y < Config.Track.FallY then
		localDeadLock = true
		detachWire(false)
		linearVel.Enabled = false
		rootPart.AssemblyLinearVelocity = Vector3.zero
		UIKit.PlaySound(Config.Sounds.Fall, 0.55, 1)
		ClientBus.Fire("FellOff")
		Remotes.RunAction:FireServer("Died", "Fall")
		return
	end

	local now = os.clock()
	raceElapsed += dt

	-- Handle micro impact hit-stop before firing Perfect launch velocity
	if hitStopTimer > 0 then
		hitStopTimer -= dt
		if hitStopTimer <= 0 and pendingLaunchVel then
			local v = pendingLaunchVel
			pendingLaunchVel = nil
			applyLaunchVelocity(v)
		end
		return
	end

	if releaseCooldown > 0 then
		releaseCooldown = math.max(0, releaseCooldown - dt)
	end
	if wireMissCooldown > 0 then
		wireMissCooldown = math.max(0, wireMissCooldown - dt)
	end
	if jumpBuffer > 0 then
		jumpBuffer = math.max(0, jumpBuffer - dt)
	end

	-- Keep target anchor updated for the glowing lock-on reticle
	ClientBus.State.TargetAnchor = swinging and wireAnchorPart or findBestAnchor(rootPart.Position)

	-- Ground detection & coyote time
	wasGrounded = grounded
	grounded = (not swinging) and checkGrounded(rootPart, humanoid)
	if grounded then
		coyoteTimer = Config.Movement.CoyoteTime
		if not wasGrounded then
			swingChain = 0
			ClientBus.State.SwingChain = 0
			if lastAirVy < -4 then
				if lastAirVy < -10 and animator then
					animator.TriggerLand()
				end
				local landVol = math.clamp(0.22 + math.abs(lastAirVy) * 0.0045, 0.24, 0.44)
				local landPitch = 1.06 + math.random() * 0.1
				UIKit.PlaySound(Config.Sounds.Land, landVol, landPitch)
				ClientBus.Fire("Landed", math.abs(lastAirVy), rootPart.Position)
				if lastAirVy < -(Config.Movement.JumpPower + 12) then
					ClientBus.Fire("CameraShake", 0.32)
				end
				if lastAirVy < -(Config.Movement.JumpPower + 18) then
					ClientBus.Fire("CloseCall", rootPart.Position)
				end
			end
		end
		if jumpBuffer > 0 then
			doJump()
		end
	else
		coyoteTimer = math.max(0, coyoteTimer - dt)
		lastAirVy = rootPart.AssemblyLinearVelocity.Y
	end

	-- Hold-to-wire while airborne: attaches ONLY when a real WireAnchor / RoofEdge enters range!
	if holding and not swinging and not grounded then
		local prevHold = holdTime
		holdTime += dt
		local delayNeeded = jumpedThisPress and Config.Wire.HoldToWireDelay or 0
		if holdTime >= delayNeeded then
			local justPassedDelay = jumpedThisPress and prevHold < delayNeeded
			tryAttachWire(justPassedDelay)
		end
	elseif holdingWire and not swinging and not grounded then
		tryAttachWire(false)
	end

	-- Base speed ramp + momentum carry
	local baseRun = getBaseRunSpeed()
	if extraMomentum > 0 then
		local decay = grounded and Config.Movement.MomentumDecay or Config.Movement.AirMomentumDecay
		extraMomentum = math.max(0, extraMomentum - decay * dt)
	end

	local pos = rootPart.Position

	if swinging then
		swingHoldTime += dt

		-- [자동 해제 1] 와이어가 걸린 상태로 바닥(지붕)에 착지하면 즉시 해제
		if swingHoldTime >= 0.08 and checkGrounded(rootPart, humanoid) then
			detachWire(false)
			local targetVx = baseRun + extraMomentum
			linearVel.Enabled = true
			linearVel.MaxAxesForce = Vector3.new(1e5, 0, 1e5)
			linearVel.VectorVelocity = Vector3.new(targetVx, 0, -pos.Z * 30)
		else
			local rel = Vector3.new(pos.X - wireAnchorPos.X, pos.Y - wireAnchorPos.Y, 0)
			local dist = rel.Magnitude
			local maxAllowed = math.min(baseRun * (Config.Wire.SpeedMultiplier or 1.18), Config.Wire.MaxSwingSpeed)

			-- [자동 해제 2] 앵커와의 거리가 최대 사거리를 초과하면 강제 해제 (관성 점프 유지)
			if dist > Config.Wire.MaxRange then
				detachWire(true)
			-- [자동 해제 3] 앵커를 앞으로 일정 거리(PassDistance) 이상 지나치면 자동 해제
			elseif (pos.X - wireAnchorPos.X) >= (Config.Wire.PassDistance or 12) then
				detachWire(true)
			else
				local angleDeg = 0
				if dist > 0.25 then
					local rUnit = rel / dist
					local tangent = Vector3.new(-rUnit.Y, rUnit.X, 0)
					if tangent.X < 0 then
						tangent = -tangent
					end
					angleDeg = math.deg(math.atan2(rel.X, -rel.Y))

					if wireIsRoofEdge then
						-- 고군분투식 처마 끝(RoofEdge) 당겨 올리기: 앵커 쪽 앞·위로 경쾌하게 끌어올림!
						local toAnchor = (wireAnchorPos - pos)
						local pullDir = toAnchor.Magnitude > 0.25 and toAnchor.Unit or Vector3.new(0.7, 0.7, 0)
						swingVel += Vector3.new(pullDir.X * (Config.Wire.PullAccel * 0.5), math.max(pullDir.Y, 0.35) * Config.Wire.PullAccel, 0) * dt
						swingVel = Vector3.new(swingVel.X, swingVel.Y - (Config.Wire.Gravity * 0.35) * dt, 0)
						wireRopeLen = math.max(Config.Wire.MinRopeLength, wireRopeLen - wireRopeLen * (Config.Wire.RoofEdgeReelIn or 0.45) * dt)
					else
						-- 목조 처마 앵커: 완만한 진자 호 + 과하지 않은 전방 당김
						swingVel = Vector3.new(swingVel.X, swingVel.Y - Config.Wire.Gravity * dt, 0)
						swingVel += tangent * (Config.Wire.PumpAccel * dt)
						wireRopeLen = math.max(Config.Wire.MinRopeLength, wireRopeLen - wireRopeLen * (Config.Wire.ReelInPerSecond or 0.28) * dt)
					end

					if dist >= wireRopeLen * 0.96 then
						local outward = swingVel:Dot(rUnit)
						if outward > 0 then
							swingVel -= rUnit * outward
						end
						local stretch = dist - wireRopeLen
						if stretch > 0 then
							swingVel -= rUnit * math.min(stretch * 14, 32)
						end
					end

					-- 뒤로 밀리거나 급정지하지 않게 최소 전방 속도 유지
					if swingVel.X < baseRun * 0.95 then
						swingVel = Vector3.new(baseRun * 0.95, swingVel.Y, 0)
					end

					-- 긴장도 및 최적 해제 구간
					swingCharge = math.clamp(swingHoldTime / 0.38 + math.max(0, angleDeg) / 70, 0, 1)
					inSweetSpot = (swingHoldTime >= Config.Wire.PerfectMinHold)
						and (angleDeg >= Config.Wire.SweetSpotMinDeg and angleDeg <= Config.Wire.SweetSpotMaxDeg)
						and (swingVel.Y > -4)

					if inSweetSpot and not sweetSpotAnnounced then
						sweetSpotAnnounced = true
						UIKit.PlaySound(Config.Sounds.Coin, 0.32, 1.58)
						ClientBus.Fire("SweetSpotReady", wireAnchorPos)
					end
				end

				-- 속도 폭주 방지: 현재 기본 달리기 속도 대비 SpeedMultiplier 상한선 적용
				if swingVel.Magnitude > maxAllowed then
					swingVel = swingVel.Unit * maxAllowed
				end

				linearVel.Enabled = true
				linearVel.MaxAxesForce = Vector3.new(35000, 35000, 1e5)
				linearVel.VectorVelocity = Vector3.new(swingVel.X, swingVel.Y, -pos.Z * 35)

				ClientBus.State.SwingCharge = swingCharge
				ClientBus.State.InSweetSpot = inSweetSpot
				updateWireSwingSound(swingVel.Magnitude, baseRun, dt)

				-- 갈고리 비행 및 줄 이펙트 갱신
				if wireTargetAtt and handAtt then
					if wireShootAlpha < 1 then
						wireShootAlpha = math.min(1, wireShootAlpha + dt / Config.Wire.ShootTime)
						wireTargetAtt.WorldPosition = handAtt.WorldPosition:Lerp(wireAnchorPos, wireShootAlpha)
						if wireShootAlpha >= 1 and wireHandle then
							wireHandle.Flash()
						end
					else
						wireTargetAtt.WorldPosition = wireAnchorPos
					end
				end
				if wireHandle then
					wireHandle.SetTension(swingCharge, inSweetSpot)
					wireHandle.Update(dt)
				end

				-- [자동 해제 4] 스윙 최고점 전방 각도 한계 또는 앵커 상단 초과 시 자동 해제 (관성 점프 유지)
				if
					(swingHoldTime >= 0.12 and angleDeg >= (Config.Wire.MaxForwardDeg or 52))
					or (pos.Y > wireAnchorPos.Y + (Config.Wire.AutoReleaseOverAnchor or 2.0) and swingVel.Y > 0)
				then
					detachWire(true)
				end
			end
		end
	else
		-- Auto-run forward on X, lock Z to 0, natural gravity on Y
		local targetVx = baseRun + extraMomentum
		linearVel.Enabled = true
		linearVel.MaxAxesForce = Vector3.new(1e5, 0, 1e5)
		linearVel.VectorVelocity = Vector3.new(targetVx, 0, -pos.Z * 30)
	end

	-- Hard safety clamp if Z ever drifts
	if math.abs(pos.Z) > Config.Movement.ZLockTolerance then
		local cf = rootPart.CFrame
		rootPart.CFrame = CFrame.new(pos.X, pos.Y, Config.Track.SafeZ) * (cf - cf.Position)
	end

	-- Track triggers (obstacles & boost rings)
	checkTrackTriggers(rootPart, now)

	-- Update shared speed & procedural character animation
	local speedX = math.max(0, swinging and swingVel.X or rootPart.AssemblyLinearVelocity.X)
	local ratio = math.clamp((speedX - Config.Movement.BaseSpeed) / math.max(Config.Movement.MaxSpeed - Config.Movement.BaseSpeed, 1), 0, 1.45)
	ClientBus.State.Speed = speedX
	ClientBus.State.SpeedRatio = ratio

	if animator then
		if swinging then
			animator.SetState("Swing", ratio, wireAnchorPos)
		elseif grounded then
			animator.SetState("Run", ratio)
		elseif rootPart.AssemblyLinearVelocity.Y > 2 then
			animator.SetState("Jump", ratio)
		elseif rootPart.AssemblyLinearVelocity.Y < -(Config.Movement.JumpPower * 0.72) then
			animator.SetState("PanicFall", ratio)
		else
			animator.SetState("Fall", ratio)
		end
	end
end)
