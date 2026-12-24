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
task.spawn(function()
	local ps = LocalPlayer:WaitForChild("PlayerScripts", 10)
	local pm = ps and ps:FindFirstChild("PlayerModule")
	if pm then
		local ok, mod = pcall(require, pm)
		if ok and mod and mod.GetControls then
			controlsObj = mod:GetControls()
		end
	end
end)

local controlsEnabled = true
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
local holdTime = 0
local jumpedThisPress = false
local releaseCooldown = 0
local stumbleUntil = 0
local invulnUntil = 0
local lastAirVy = 0
local hitObstacles: { [BasePart]: number } = {}
local hitRings: { [BasePart]: number } = {}

-- Active wire swing & slingshot state
local swinging = false
local wireAnchorPart: BasePart? = nil
local wireAnchorPos = Vector3.zero
local wireIsStatic = false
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
	local ramp = meters * (Config.Movement.SpeedRampPerMeter or 0.015)
	local base = math.min(Config.Movement.BaseSpeed + ramp, Config.Movement.MaxSpeed)
	if os.clock() < stumbleUntil then
		base *= Config.Movement.StumbleSpeedMult
	end
	return base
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

local function applyLaunchVelocity(vel: Vector3)
	if not rootPart or not linearVel then
		return
	end
	local baseRun = getBaseRunSpeed()
	extraMomentum = math.max(extraMomentum, vel.X - baseRun)
	linearVel.MaxAxesForce = Vector3.new(1e5, 0, 1e5)
	linearVel.VectorVelocity = Vector3.new(baseRun + extraMomentum, 0, -rootPart.Position.Z * 30)
	rootPart.AssemblyLinearVelocity = Vector3.new(vel.X, vel.Y, 0)
	if humanoid then
		humanoid:ChangeState(Enum.HumanoidStateType.Freefall)
	end
end

local function detachWire(applyBoost: boolean)
	if not swinging then
		return
	end
	local wasPerfect = inSweetSpot or (swingCharge >= 0.62 and swingVel.Y > 5)
	local launchRefVel = swingVel

	swinging = false
	wireAnchorPart = nil
	wireIsStatic = false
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
		local chainBonus = math.min((swingChain - 1) * 3.0, 12)
		local nextVx: number
		local nextVy: number

		if wasPerfect then
			local pb = Config.Wire.PerfectBoost
			nextVx = math.max(launchRefVel.X + pb.X + chainBonus, baseRun + 15 + chainBonus)
			nextVy = math.clamp(math.max(launchRefVel.Y, 12) + pb.Y, 34, 62)
		else
			local rb = Config.Wire.ReleaseBoost
			nextVx = math.max(launchRefVel.X + rb.X + chainBonus * 0.5, baseRun + 8 + chainBonus * 0.5)
			nextVy = math.clamp(math.max(launchRefVel.Y, 8) + rb.Y, 26, 52)
		end

		local launchVec = Vector3.new(math.min(nextVx, Config.Wire.MaxSwingSpeed), nextVy, 0)

		if wasPerfect and Config.Wire.HitStopDuration > 0 then
			-- Short impact freeze-frame before launch
			hitStopTimer = Config.Wire.HitStopDuration
			pendingLaunchVel = launchVec
			if linearVel then
				linearVel.Enabled = true
				linearVel.MaxAxesForce = Vector3.new(1e5, 1e5, 1e5)
				linearVel.VectorVelocity = Vector3.new(launchRefVel.X * 0.12, launchRefVel.Y * 0.12, 0)
			end
		else
			applyLaunchVelocity(launchVec)
		end

		if animator then
			animator.TriggerFlip()
		end

		UIKit.PlaySound(Config.Sounds.Release, wasPerfect and 0.68 or 0.52, wasPerfect and (1.16 + math.min(swingChain * 0.04, 0.2)) or 1.02)
		if wasPerfect then
			UIKit.PlaySound(Config.Sounds.Go, 0.4, 1.32 + math.min(swingChain * 0.05, 0.3))
		end

		ClientBus.Fire("WireReleased", rootPart.Position, wasPerfect, swingChain)
		ClientBus.Fire("CameraShake", wasPerfect and 0.65 or 0.32)
	end
end

------------------------------------------------------------------------
-- Anchor targeting: ONLY real WireAnchor (누각 처마) & RoofEdge (지붕 처마 끝)
-- ★ 허공 와이어 절대 금지!
------------------------------------------------------------------------
local function findBestAnchor(origin: Vector3): BasePart?
	local best: BasePart? = nil
	local bestScore = math.huge
	local cfg = Config.Wire

	local function consider(inst: Instance, maxRange: number, minDy: number, minDx: number, priorityBias: number)
		if inst:IsA("BasePart") and inst.Parent then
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

	-- 1) 높은 기와 누각 · 처마 아랫면 (WireAnchor 태그)
	for _, inst in ipairs(CollectionService:GetTagged("WireAnchor")) do
		consider(inst, cfg.MaxRange, cfg.MinHeightAbove, cfg.MinForward, -6)
	end

	-- 2) 실제 한옥 지붕 처마 끝 (RoofEdge 태그)
	local edgeRange = cfg.RoofEdgeMaxRange or (cfg.MaxRange * 0.78)
	local edgeMinH = cfg.RoofEdgeMinHeight or 1.5
	for _, inst in ipairs(CollectionService:GetTagged("RoofEdge")) do
		consider(inst, edgeRange, edgeMinH, 2, 0)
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
	local dist = Config.Wire.MissRange or 22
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
	local isPrimaryAnchor = CollectionService:HasTag(targetAnchor, "WireAnchor")

	swinging = true
	wireAnchorPart = targetAnchor
	wireIsStatic = isPrimaryAnchor
	wireAnchorPos = targetPos
	wireRopeLen = math.clamp((pos - wireAnchorPos).Magnitude, Config.Wire.MinRopeLength, Config.Wire.MaxRange)
	swingHoldTime = 0
	swingCharge = 0
	inSweetSpot = false
	sweetSpotAnnounced = false

	-- Energy conversion: turn falling speed into smooth forward tangential swing speed
	local curVel = rootPart.AssemblyLinearVelocity
	local rel = Vector3.new(pos.X - wireAnchorPos.X, pos.Y - wireAnchorPos.Y, 0)
	local dist = math.max(rel.Magnitude, 1)
	local rUnit = rel / dist
	local tangent = Vector3.new(-rUnit.Y, rUnit.X, 0)
	if tangent.X < 0 then
		tangent = -tangent
	end

	local incomingSpeed = math.sqrt(curVel.X * curVel.X + curVel.Y * curVel.Y * 0.85)
	local baseRun = getBaseRunSpeed()
	local bonus = isPrimaryAnchor and Config.Wire.AnchorBonusSpeed or 2
	local tangSpeed = math.max(curVel:Dot(tangent) + 4, incomingSpeed * 0.98, baseRun * 1.12) + bonus
	swingVel = tangent * math.min(tangSpeed, Config.Wire.MaxSwingSpeed)

	ClientBus.State.Swinging = true
	ClientBus.State.SwingCharge = 0
	ClientBus.State.InSweetSpot = false
	ClientBus.State.ActiveAnchorPos = wireAnchorPos

	createWireVisual()
	Remotes.WireAction:FireServer("Attach", wireAnchorPos)
	UIKit.PlaySound(Config.Sounds.Wire, 0.62, isPrimaryAnchor and 1.08 or 0.96)
	ClientBus.Fire("WireAttached", wireAnchorPos, true)
	ClientBus.Fire("CameraShake", 0.24)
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

ContextActionService:BindActionAtPriority("WireRushAction", function(_, inputState)
	if not isRacing() then
		return Enum.ContextActionResult.Pass
	end
	if inputState == Enum.UserInputState.Begin then
		onActionPress()
		return Enum.ContextActionResult.Sink
	elseif inputState == Enum.UserInputState.End then
		onActionRelease()
		return Enum.ContextActionResult.Sink
	end
	return Enum.ContextActionResult.Sink
end, false, Enum.ContextActionPriority.High.Value + 50, Enum.KeyCode.Space, Enum.KeyCode.W, Enum.KeyCode.Up)

UserInputService.InputBegan:Connect(function(input, gameProcessed)
	if gameProcessed or not isRacing() then
		return
	end
	if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
		onActionPress()
	end
end)

UserInputService.InputEnded:Connect(function(input)
	if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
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

-- Short speed surge when picking up a Boost Coin (does not alter movement/jump/wire physics)
ClientBus.On("BoostCoin", function()
	local boost = Config.Rewards.BoostCoinSpeed or 16
	extraMomentum = math.max(extraMomentum + boost * 0.65, boost)
end)

------------------------------------------------------------------------
-- Character setup
------------------------------------------------------------------------
local function setupCharacter(char: Model)
	detachWire(false)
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
-- Revive invulnerability & state resets
------------------------------------------------------------------------
Remotes.RevivePrompt.OnClientEvent:Connect(function(msg)
	if type(msg) ~= "table" then
		return
	end
	if msg.Action == "Revived" then
		detachWire(false)
		hitStopTimer = 0
		pendingLaunchVel = nil
		extraMomentum = 0
		swingChain = 0
		ClientBus.State.SwingChain = 0
		invulnUntil = os.clock() + (msg.Invuln or Config.Revive.InvulnerableTime)
		ClientBus.Fire("CameraShake", 0.4)
	elseif msg.Action == "Offer" then
		detachWire(false)
		hitStopTimer = 0
		pendingLaunchVel = nil
		UIKit.PlaySound(Config.Sounds.Fall, 0.55, 1)
		ClientBus.Fire("FellOff")
	end
end)

LocalPlayer:GetAttributeChangedSignal("State"):Connect(function()
	local st = LocalPlayer:GetAttribute("State") or States.Lobby
	if st == States.Racing then
		if raceElapsed == 0 then
			extraMomentum = 0
			swingChain = 0
			ClientBus.State.SwingChain = 0
			hitObstacles = {}
			hitRings = {}
		end
	elseif st == States.Countdown then
		detachWire(false)
		hitStopTimer = 0
		pendingLaunchVel = nil
		raceElapsed = 0
		extraMomentum = 0
		swingChain = 0
		ClientBus.State.SwingChain = 0
		holding = false
		hitObstacles = {}
		hitRings = {}
	elseif st ~= States.Racing then
		detachWire(false)
		hitStopTimer = 0
		pendingLaunchVel = nil
		holding = false
		if st == States.Lobby then
			raceElapsed = 0
			extraMomentum = 0
			swingChain = 0
			ClientBus.State.SwingChain = 0
		end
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
-- Obstacles & Boost Rings
------------------------------------------------------------------------
local function checkTrackTriggers(root: BasePart, now: number)
	local pos = root.Position

	-- Obstacles
	if now >= invulnUntil and now >= stumbleUntil then
		for _, obs in ipairs(CollectionService:GetTagged("Obstacle")) do
			if obs:IsA("BasePart") and obs.Parent then
				local lastHit = hitObstacles[obs]
				if not lastHit or now - lastHit > 2 then
					local d = pos - obs.Position
					if math.abs(d.X) <= obs.Size.X * 0.5 + 1.3 and math.abs(d.Y) <= obs.Size.Y * 0.5 + 1.5 and math.abs(d.Z) <= 4 then
						hitObstacles[obs] = now
						stumbleUntil = now + Config.Movement.StumbleTime
						extraMomentum = 0
						swingChain = 0
						ClientBus.State.SwingChain = 0
						if swinging then
							detachWire(false)
						end
						if animator then
							animator.TriggerStumble()
						end
						UIKit.PlaySound(Config.Sounds.Stumble, 0.7, 0.9)
						Remotes.Stumble:FireServer()
						ClientBus.Fire("Stumbled", root.Position)
						ClientBus.Fire("CameraShake", 1.1)
						break
					end
				end
			end
		end
	end

	-- Boost Rings
	for _, ring in ipairs(CollectionService:GetTagged("BoostRing")) do
		if ring:IsA("BasePart") and ring.Parent then
			local lastHit = hitRings[ring]
			if not lastHit or now - lastHit > 2 then
				if (pos - ring.Position).Magnitude <= 5.8 then
					hitRings[ring] = now
					extraMomentum = math.max(extraMomentum + Config.Movement.BoostRingSpeed, Config.Movement.BoostRingSpeed)
					if swinging then
						swingVel += Vector3.new(15, 11, 0)
					else
						local vel = root.AssemblyLinearVelocity
						root.AssemblyLinearVelocity = Vector3.new(vel.X + 14, math.max(vel.Y, 24), 0)
					end
					if animator then
						animator.TriggerFlip()
					end
					UIKit.PlaySound(Config.Sounds.Go, 0.6, 1.42)
					ClientBus.Fire("BoostRing", ring.Position)
					ClientBus.Fire("CameraShake", 0.52)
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

	local inRaceMode = (state == States.Racing or state == States.Countdown or state == States.Finished)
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

	if state == States.Countdown then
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
			if lastAirVy < -14 then
				if animator then
					animator.TriggerLand()
				end
				UIKit.PlaySound(Config.Sounds.Land, 0.35, 1.0)
				ClientBus.Fire("Landed", math.abs(lastAirVy), rootPart.Position)
				if lastAirVy < -45 then
					ClientBus.Fire("CameraShake", 0.35)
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

		-- Deterministic 2D pendulum solver (LinearVelocity overrides gravity -> 0 jitter!)
		swingVel = Vector3.new(swingVel.X, swingVel.Y - Config.Wire.Gravity * dt, 0)

		local rel = Vector3.new(pos.X - wireAnchorPos.X, pos.Y - wireAnchorPos.Y, 0)
		local dist = rel.Magnitude
		if dist > 0.25 then
			local rUnit = rel / dist
			local tangent = Vector3.new(-rUnit.Y, rUnit.X, 0)
			if tangent.X < 0 then
				tangent = -tangent
			end

			-- Tangential whip pump (extra juicy as you accelerate through the bottom & up!)
			local angleRad = math.atan2(rel.X, -rel.Y)
			local angleDeg = math.deg(angleRad)
			local arcBoost = (angleDeg > -25 and angleDeg < 45) and 1.3 or 1.0
			swingVel += tangent * (Config.Wire.PumpAccel * arcBoost * dt)

			-- Slight reel-in pulls you into a tighter, faster upward arc
			wireRopeLen = math.max(Config.Wire.MinRopeLength, wireRopeLen - wireRopeLen * Config.Wire.ReelInPerSecond * dt)

			-- Enforce taut circular rope arc
			if dist >= wireRopeLen * 0.96 then
				local outward = swingVel:Dot(rUnit)
				if outward > 0 then
					swingVel -= rUnit * outward
				end
				local stretch = dist - wireRopeLen
				if stretch > 0 then
					swingVel -= rUnit * math.min(stretch * 18, 42)
				end
			end

			-- Never lose forward flow mid-swing
			local tangSpeed = swingVel:Dot(tangent)
			local minTang = baseRun * 1.12 + (wireIsStatic and Config.Wire.AnchorBonusSpeed or 0)
			if tangSpeed < minTang then
				swingVel += tangent * (minTang - tangSpeed)
			end

			-- Compute tension charge (0..1) and Sweet-Spot release window!
			swingCharge = math.clamp(swingHoldTime / 0.42 + math.max(0, angleDeg) / 95, 0, 1)
			inSweetSpot = (swingHoldTime >= Config.Wire.PerfectMinHold)
				and (angleDeg >= Config.Wire.SweetSpotMinDeg and angleDeg <= Config.Wire.SweetSpotMaxDeg)
				and (swingVel.Y > -4)

			if inSweetSpot and not sweetSpotAnnounced then
				sweetSpotAnnounced = true
				UIKit.PlaySound(Config.Sounds.Coin, 0.35, 1.65)
				ClientBus.Fire("SweetSpotReady", wireAnchorPos)
			end
		end

		-- Roof-skim guard: if swinging super low into a roof, glide smoothly along it!
		if swingVel.Y < 0 and checkGrounded(rootPart, humanoid) then
			swingVel = Vector3.new(math.max(swingVel.X, baseRun * 1.15), 8, 0)
		end

		if swingVel.Magnitude > Config.Wire.MaxSwingSpeed then
			swingVel = swingVel.Unit * Config.Wire.MaxSwingSpeed
		end

		linearVel.Enabled = true
		linearVel.MaxAxesForce = Vector3.new(35000, 35000, 1e5)
		linearVel.VectorVelocity = Vector3.new(swingVel.X, swingVel.Y, -pos.Z * 35)

		ClientBus.State.SwingCharge = swingCharge
		ClientBus.State.InSweetSpot = inSweetSpot

		-- Animate hook travel & dynamic wire tension glow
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

		-- Auto-release with full slingshot boost if whipped past the top of the arc
		if pos.Y > wireAnchorPos.Y + Config.Wire.AutoReleaseOverAnchor and swingVel.Y > 0 then
			detachWire(true)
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
		else
			animator.SetState("Fall", ratio)
		end
	end
end)
