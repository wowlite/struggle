--[[
	WireController.client.lua  (StarterPlayerScripts.WireController)
	2.5D auto-runner + one-button Jump & Wire Swing controller:
	  - PC (Space / Left Click / W / Up) & Mobile (full-screen touch) unified
	  - LinearVelocity forward auto-run + Z=0 axis lock + AlignOrientation facing +X
	  - Ground jump with coyote time & jump buffer
	  - Hold in air -> hooks best WireAnchor ahead (~45 deg up) with custom pendulum
	    swing physics, tangential pump, slight reel-in & animated Beam wire skin
	  - Release -> parabolic forward/upward boost + 360 somersault flip
	  - Obstacle stumble & BoostRing velocity surge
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

-- Active race & physics state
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

-- Active wire state
local swinging = false
local wireAnchorPart: BasePart? = nil
local wireAnchorPos = Vector3.zero
local wireRopeLen = 20
local wireShootAlpha = 0
local wireHandle: any = nil
local wireTargetAtt: Attachment? = nil

local FACING_RIGHT = CFrame.lookAt(Vector3.zero, Vector3.new(1, 0, 0))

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

local function createWireVisual(anchorPos: Vector3)
	destroyWireVisual()
	if not rootPart then
		return
	end
	local skinId = (LocalPlayer:GetAttribute("WireSkin") :: string?) or "wire_hemp"
	local def = CosmeticsData.ById[skinId] or CosmeticsData.ById["wire_hemp"]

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

local function detachWire(applyBoost: boolean)
	if not swinging then
		return
	end
	swinging = false
	wireAnchorPart = nil
	releaseCooldown = Config.Wire.CooldownAfterRelease
	ClientBus.State.Swinging = false

	destroyWireVisual()
	Remotes.WireAction:FireServer("Detach")

	if applyBoost and rootPart then
		local curVel = rootPart.AssemblyLinearVelocity
		local baseRun = math.min(Config.Movement.BaseSpeed + raceElapsed * Config.Movement.SpeedRampPerSecond, Config.Movement.MaxSpeed)
		local boost = Config.Wire.ReleaseBoost
		local nextVx = math.max(curVel.X + boost.X, baseRun + 8)
		local nextVy = math.clamp(math.max(curVel.Y, 8) + boost.Y, 20, 78)
		rootPart.AssemblyLinearVelocity = Vector3.new(nextVx, nextVy, 0)
		extraMomentum = math.max(extraMomentum, nextVx - baseRun)

		if animator then
			animator.TriggerFlip()
		end
		UIKit.PlaySound(Config.Sounds.Release, 0.55, 1.05 + math.random() * 0.12)
		ClientBus.Fire("WireReleased", rootPart.Position)
		ClientBus.Fire("CameraShake", 0.35)
	end
end

------------------------------------------------------------------------
-- Anchor targeting (~45 deg forward & above)
------------------------------------------------------------------------
local function findBestAnchor(origin: Vector3): BasePart?
	local best: BasePart? = nil
	local bestScore = math.huge
	local cfg = Config.Wire

	for _, inst in ipairs(CollectionService:GetTagged("WireAnchor")) do
		if inst:IsA("BasePart") and inst.Parent then
			local delta = inst.Position - origin
			local dx, dy = delta.X, delta.Y
			if dx >= cfg.MinForward and dx <= cfg.MaxRange and dy >= cfg.MinHeightAbove then
				local dist = math.sqrt(dx * dx + dy * dy)
				if dist <= cfg.MaxRange and dist >= 6 then
					local angleDeg = math.deg(math.atan2(dy, math.max(dx, 0.1)))
					local angleErr = math.abs(angleDeg - cfg.PreferredAngle)
					local score = dist + angleErr * cfg.AnglePenalty
					if score < bestScore then
						bestScore = score
						best = inst
					end
				end
			end
		end
	end
	return best
end

local function tryAttachWire(): boolean
	if swinging or releaseCooldown > 0 or not rootPart then
		return false
	end
	local target = findBestAnchor(rootPart.Position)
	if not target then
		return false
	end

	swinging = true
	wireAnchorPart = target
	wireAnchorPos = target.Position
	wireRopeLen = math.clamp((rootPart.Position - wireAnchorPos).Magnitude, Config.Wire.MinRopeLength, Config.Wire.MaxRange)
	ClientBus.State.Swinging = true

	-- Ensure lively initial forward speed entering the swing
	local vel = rootPart.AssemblyLinearVelocity
	local baseRun = math.min(Config.Movement.BaseSpeed + raceElapsed * Config.Movement.SpeedRampPerSecond, Config.Movement.MaxSpeed)
	if vel.X < baseRun then
		rootPart.AssemblyLinearVelocity = Vector3.new(baseRun, vel.Y, 0)
	end

	createWireVisual(wireAnchorPos)
	Remotes.WireAction:FireServer("Attach", wireAnchorPos)
	UIKit.PlaySound(Config.Sounds.Wire, 0.6, 0.95 + math.random() * 0.15)
	ClientBus.Fire("WireAttached", wireAnchorPos)
	ClientBus.Fire("CameraShake", 0.25)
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
		if not tryAttachWire() then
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

------------------------------------------------------------------------
-- Character setup
------------------------------------------------------------------------
local function setupCharacter(char: Model)
	detachWire(false)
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
		extraMomentum = 0
		invulnUntil = os.clock() + (msg.Invuln or Config.Revive.InvulnerableTime)
		ClientBus.Fire("CameraShake", 0.4)
	elseif msg.Action == "Offer" then
		detachWire(false)
		UIKit.PlaySound(Config.Sounds.Fall, 0.55, 1)
		ClientBus.Fire("FellOff")
	end
end)

LocalPlayer:GetAttributeChangedSignal("State"):Connect(function()
	local st = LocalPlayer:GetAttribute("State") or States.Lobby
	if st == States.Racing then
		if raceElapsed == 0 then
			extraMomentum = 0
			hitObstacles = {}
			hitRings = {}
		end
	elseif st == States.Countdown then
		detachWire(false)
		raceElapsed = 0
		extraMomentum = 0
		holding = false
		hitObstacles = {}
		hitRings = {}
	elseif st ~= States.Racing then
		detachWire(false)
		holding = false
		if st == States.Lobby then
			raceElapsed = 0
			extraMomentum = 0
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
				if (pos - ring.Position).Magnitude <= 5.6 then
					hitRings[ring] = now
					extraMomentum = math.max(extraMomentum + Config.Movement.BoostRingSpeed, Config.Movement.BoostRingSpeed)
					local vel = root.AssemblyLinearVelocity
					root.AssemblyLinearVelocity = Vector3.new(vel.X + 18, math.max(vel.Y, 26), 0)
					if animator then
						animator.TriggerFlip()
					end
					UIKit.PlaySound(Config.Sounds.Go, 0.65, 1.45)
					ClientBus.Fire("BoostRing", ring.Position)
					ClientBus.Fire("CameraShake", 0.65)
				end
			end
		end
	end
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
	if releaseCooldown > 0 then
		releaseCooldown = math.max(0, releaseCooldown - dt)
	end
	if jumpBuffer > 0 then
		jumpBuffer = math.max(0, jumpBuffer - dt)
	end

	-- Keep target anchor updated for the glowing HUD/world lock-on reticle
	ClientBus.State.TargetAnchor = swinging and wireAnchorPart or findBestAnchor(rootPart.Position)

	-- Ground detection & coyote time
	wasGrounded = grounded
	grounded = (not swinging) and checkGrounded(rootPart, humanoid)
	if grounded then
		coyoteTimer = Config.Movement.CoyoteTime
		if not wasGrounded and lastAirVy < -14 then
			if animator then
				animator.TriggerLand()
			end
			UIKit.PlaySound(Config.Sounds.Land, 0.35, 1.0)
			ClientBus.Fire("Landed", math.abs(lastAirVy), rootPart.Position)
			if lastAirVy < -45 then
				ClientBus.Fire("CameraShake", 0.35)
			end
		end
		-- Execute buffered jump immediately on landing
		if jumpBuffer > 0 then
			doJump()
		end
	else
		coyoteTimer = math.max(0, coyoteTimer - dt)
		lastAirVy = rootPart.AssemblyLinearVelocity.Y
	end

	-- Hold-to-wire while airborne (supports both tap-hold jump->wire and hold-in-air chain swings)
	if holding and not swinging and not grounded then
		holdTime += dt
		local delayNeeded = jumpedThisPress and Config.Wire.HoldToWireDelay or 0
		if holdTime >= delayNeeded then
			tryAttachWire()
		end
	end

	-- Base speed ramp + momentum decay
	local baseRun = math.min(Config.Movement.BaseSpeed + raceElapsed * Config.Movement.SpeedRampPerSecond, Config.Movement.MaxSpeed)
	if now < stumbleUntil then
		baseRun *= Config.Movement.StumbleSpeedMult
	end

	if extraMomentum > 0 then
		local decay = grounded and Config.Movement.MomentumDecay or (Config.Movement.MomentumDecay * 0.25)
		extraMomentum = math.max(0, extraMomentum - decay * dt)
	end

	local pos = rootPart.Position

	if swinging then
		-- Custom pendulum physics solver (zero rope jitter + juicy tangential pump!)
		linearVel.Enabled = true
		linearVel.MaxAxesForce = Vector3.new(0, 0, 1e5)
		linearVel.VectorVelocity = Vector3.new(0, 0, -pos.Z * 30)

		local vel = rootPart.AssemblyLinearVelocity
		local grav = workspace.Gravity * Config.Wire.GravityMult
		vel = Vector3.new(vel.X, vel.Y - grav * dt, 0)

		local rel = Vector3.new(pos.X - wireAnchorPos.X, pos.Y - wireAnchorPos.Y, 0)
		local dist = rel.Magnitude
		if dist > 0.1 then
			local rUnit = rel / dist
			-- Forward (+X) tangent along the bottom of the arc
			local tangent = Vector3.new(-rUnit.Y, rUnit.X, 0)
			if tangent.X < 0 then
				tangent = -tangent
			end
			vel += tangent * (Config.Wire.PumpAccel * dt)

			-- Slight reel-in tightens the arc and builds whip speed
			wireRopeLen = math.max(Config.Wire.MinRopeLength, wireRopeLen - wireRopeLen * Config.Wire.ReelInPerSecond * dt)

			if dist >= wireRopeLen then
				local outward = vel:Dot(rUnit)
				if outward > 0 then
					vel -= rUnit * outward
				end
				-- Soft position correction back onto the rope arc
				local stretch = dist - wireRopeLen
				if stretch > 0 then
					vel -= rUnit * math.min(stretch * 14, 30)
				end
			end
		end

		if vel.Magnitude > Config.Wire.MaxSwingSpeed then
			vel = vel.Unit * Config.Wire.MaxSwingSpeed
		end
		rootPart.AssemblyLinearVelocity = Vector3.new(vel.X, vel.Y, -pos.Z * 25)

		-- Animate wire shoot-out & effects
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
			wireHandle.Update(dt)
		end

		-- Auto-release if you whip all the way above the anchor
		if pos.Y > wireAnchorPos.Y + Config.Wire.AutoReleaseOverAnchor and vel.Y > 0 then
			detachWire(true)
		end
	else
		-- Auto-run forward on X, lock Z to 0, let natural gravity handle Y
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
	local speedX = math.max(0, rootPart.AssemblyLinearVelocity.X)
	local ratio = math.clamp((speedX - Config.Movement.BaseSpeed) / math.max(Config.Movement.MaxSpeed - Config.Movement.BaseSpeed, 1), 0, 1.3)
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
