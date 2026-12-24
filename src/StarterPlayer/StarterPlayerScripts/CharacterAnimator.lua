--[[
	CharacterAnimator.lua  (StarterPlayerScripts.CharacterAnimator)
	Expressive procedural animation layer for both R15 and R6 avatars.
	Layers smoothly on top of Motor6D.Transform during Stepped:
	  - Sprinter ready crouch (Countdown)
	  - Forward-leaning ninja roof sprint scaled to run speed
	  - Snappy tucked jump / airborne arc
	  - Dynamic wire-swing pose with grappling arm aimed right at the anchor!
	  - 360° forward somersault flip on wire-release boost
	  - Landing squash, stumble recoil, and finish celebration
]]

local RunService = game:GetService("RunService")

local CharacterAnimator = {}

type JointMap = { [string]: Motor6D }

export type AnimatorHandle = {
	SetState: (state: string, speedRatio: number?, anchorPos: Vector3?) -> (),
	TriggerFlip: () -> (),
	TriggerLand: () -> (),
	TriggerStumble: () -> (),
	SetEnabled: (enabled: boolean) -> (),
	Destroy: () -> (),
}

local function collectJoints(character: Model): (JointMap, boolean)
	local joints: JointMap = {}
	local isR15 = character:FindFirstChild("UpperTorso") ~= nil
	for _, d in ipairs(character:GetDescendants()) do
		if d:IsA("Motor6D") then
			joints[d.Name] = d
		end
	end
	return joints, isR15
end

local function setLerp(cache: { [string]: CFrame }, joint: Motor6D?, target: CFrame, alpha: number)
	if not joint or not joint.Parent then
		return
	end
	local prev = cache[joint.Name] or CFrame.identity
	local nextCF = prev:Lerp(target, math.clamp(alpha, 0, 1))
	cache[joint.Name] = nextCF
	joint.Transform = nextCF
end

local RAD = math.rad
local ANG = CFrame.Angles
local CF = CFrame.new

function CharacterAnimator.Attach(character: Model): AnimatorHandle
	local joints, isR15 = collectJoints(character)
	local poseCache: { [string]: CFrame } = {}
	local root = character:WaitForChild("HumanoidRootPart", 5) :: BasePart?
	local enabled = false
	local state = "Idle"
	local speedRatio = 0
	local anchorWorld: Vector3? = nil

	local phase = 0
	local flipTime = 0
	local landTime = 0
	local stumbleTime = 0

	local conn: RBXScriptConnection? = nil

	local function pose(joint: Motor6D?, target: CFrame, alpha: number)
		setLerp(poseCache, joint, target, alpha)
	end

	local function computeSwingArmPitch(): number
		if not root or not anchorWorld then
			return RAD(135)
		end
		local dir = anchorWorld - root.Position
		local angle = math.atan2(dir.Y, math.max(math.abs(dir.X), 1))
		return math.clamp(RAD(90) + angle, RAD(35), RAD(170))
	end

	local function stepR15(dt: number, blend: number)
		local rootJ = joints["Root"]
		local waist = joints["Waist"]
		local neck = joints["Neck"]
		local rSh = joints["RightShoulder"]
		local lSh = joints["LeftShoulder"]
		local rEl = joints["RightElbow"]
		local lEl = joints["LeftElbow"]
		local rHip = joints["RightHip"]
		local lHip = joints["LeftHip"]
		local rKn = joints["RightKnee"]
		local lKn = joints["LeftKnee"]

		-- Priority 1: Stumble recoil
		if stumbleTime > 0 then
			local k = stumbleTime / 0.45
			local wobble = math.sin(phase * 28) * 0.4 * k
			pose(rootJ, CF(0, -0.25 * k, 0) * ANG(RAD(22 * k), wobble, wobble * 0.5), 0.35)
			pose(waist, ANG(RAD(15 * k), -wobble, 0), 0.35)
			pose(rSh, ANG(RAD(90 + 35 * math.sin(phase * 22)), 0, RAD(35)), 0.35)
			pose(lSh, ANG(RAD(90 - 35 * math.sin(phase * 22)), 0, RAD(-35)), 0.35)
			pose(rEl, ANG(RAD(45), 0, 0), 0.35)
			pose(lEl, ANG(RAD(45), 0, 0), 0.35)
			return
		end

		-- Priority 2: Wire-release 360° somersault!
		if flipTime > 0 then
			local p = 1 - (flipTime / 0.42)
			local spin = -p * math.pi * 2
			pose(rootJ, ANG(spin, 0, 0), 0.85)
			pose(waist, ANG(RAD(-28), 0, 0), 0.5)
			pose(rHip, ANG(RAD(85), 0, 0), 0.5)
			pose(lHip, ANG(RAD(85), 0, 0), 0.5)
			pose(rKn, ANG(RAD(-110), 0, 0), 0.5)
			pose(lKn, ANG(RAD(-110), 0, 0), 0.5)
			pose(rSh, ANG(RAD(50), 0, RAD(-25)), 0.5)
			pose(lSh, ANG(RAD(50), 0, RAD(25)), 0.5)
			pose(rEl, ANG(RAD(90), 0, 0), 0.5)
			pose(lEl, ANG(RAD(90), 0, 0), 0.5)
			return
		end

		if state == "Countdown" then
			local breath = math.sin(phase * 4) * 0.04
			pose(rootJ, CF(0, -0.65 + breath, 0) * ANG(RAD(-26), 0, 0), blend)
			pose(waist, ANG(RAD(-18), 0, 0), blend)
			pose(neck, ANG(RAD(34), 0, 0), blend)
			pose(rHip, ANG(RAD(68), 0, 0), blend)
			pose(lHip, ANG(RAD(22), 0, 0), blend)
			pose(rKn, ANG(RAD(-80), 0, 0), blend)
			pose(lKn, ANG(RAD(-52), 0, 0), blend)
			pose(rSh, ANG(RAD(38), 0, RAD(8)), blend)
			pose(lSh, ANG(RAD(-38), 0, RAD(-8)), blend)
			pose(rEl, ANG(RAD(65), 0, 0), blend)
			pose(lEl, ANG(RAD(70), 0, 0), blend)
		elseif state == "Swing" then
			local armPitch = computeSwingArmPitch()
			local vy = root and root.AssemblyLinearVelocity.Y or 0
			local vx = root and root.AssemblyLinearVelocity.X or 40
			-- Dynamic centrifugal body swing tilt along the pendulum arc
			local velTilt = math.clamp(vy * 0.011, -0.45, 0.55)
			local gSweep = math.clamp(vx / 70, 0.4, 1.2)
			pose(rootJ, ANG(RAD(-8) + velTilt, RAD(-14), 0), blend)
			pose(waist, ANG(RAD(-12) + velTilt * 0.35, RAD(18), 0), blend)
			pose(neck, ANG(RAD(16) - velTilt * 0.4, RAD(-8), 0), blend)
			-- Grappling right arm reaches straight & taut toward the anchor!
			pose(rSh, ANG(armPitch, 0, RAD(8)), 0.65)
			pose(rEl, ANG(RAD(6), 0, 0), 0.65)
			-- Free left arm sweeps wide back for dramatic 2.5D silhouette
			pose(lSh, ANG(RAD(-68), 0, RAD(-34)), blend)
			pose(lEl, ANG(RAD(32), 0, 0), blend)
			-- Legs trail dynamically behind under centrifugal G-force (and whip forward on ascent!)
			local whipKick = math.clamp(vy * 0.65, -24, 38)
			pose(rHip, ANG(RAD(-28 * gSweep + whipKick), 0, RAD(6)), blend)
			pose(lHip, ANG(RAD(-48 * gSweep + whipKick * 0.75), 0, RAD(-6)), blend)
			pose(rKn, ANG(RAD(-52 - gSweep * 24), 0, 0), blend)
			pose(lKn, ANG(RAD(-68 - gSweep * 24), 0, 0), blend)
		elseif state == "Jump" or state == "Fall" then
			local rising = state == "Jump"
			pose(rootJ, ANG(RAD(rising and -20 or -8), 0, 0), blend)
			pose(waist, ANG(RAD(rising and -12 or 8), 0, 0), blend)
			pose(neck, ANG(RAD(rising and 18 or -10), 0, 0), blend)
			if rising then
				pose(rHip, ANG(RAD(78), 0, 0), blend)
				pose(lHip, ANG(RAD(-30), 0, 0), blend)
				pose(rKn, ANG(RAD(-106), 0, 0), blend)
				pose(lKn, ANG(RAD(-46), 0, 0), blend)
				pose(rSh, ANG(RAD(76), 0, RAD(18)), blend)
				pose(lSh, ANG(RAD(-54), 0, RAD(-18)), blend)
			else
				pose(rHip, ANG(RAD(28), 0, RAD(8)), blend)
				pose(lHip, ANG(RAD(-22), 0, RAD(-8)), blend)
				pose(rKn, ANG(RAD(-48), 0, 0), blend)
				pose(lKn, ANG(RAD(-34), 0, 0), blend)
				pose(rSh, ANG(RAD(104), 0, RAD(38)), blend)
				pose(lSh, ANG(RAD(94), 0, RAD(-38)), blend)
			end
			pose(rEl, ANG(RAD(42), 0, 0), blend)
			pose(lEl, ANG(RAD(42), 0, 0), blend)
		elseif state == "Run" then
			-- Mixamo Fast Run / Ninja Run: deep forward pitch + crisp knee drive
			local freq = 14.5 + speedRatio * 8.0
			local s = math.sin(phase * freq)
			local c = math.cos(phase * freq)
			local bounce = math.abs(s) * 0.26 - 0.12
			local landDip = landTime > 0 and (-0.48 * (landTime / 0.18)) or 0
			local lean = RAD(-24 - math.clamp(speedRatio, 0, 1.2) * 14)

			pose(rootJ, CF(0, bounce + landDip, 0) * ANG(lean, s * 0.14, -s * 0.06), blend)
			pose(waist, ANG(RAD(-12 - math.clamp(speedRatio, 0, 1.2) * 8), -s * 0.18, 0), blend)
			pose(neck, ANG(-lean * 0.78, 0, 0), blend)

			-- Exaggerated side-profile leg drive
			local stride = 1.08 + math.clamp(speedRatio, 0, 1.2) * 0.32
			pose(rHip, ANG(s * stride + 0.12, 0, 0), blend)
			pose(lHip, ANG(-s * stride + 0.12, 0, 0), blend)
			pose(rKn, ANG(-math.max(0, -c) * 1.48 - 0.22, 0, 0), blend)
			pose(lKn, ANG(-math.max(0, c) * 1.48 - 0.22, 0, 0), blend)

			-- Arms transition smoothly into full Ninja Run sweep as speed builds!
			local ninja = math.clamp((speedRatio - 0.22) / 0.5, 0, 1)
			local rArm = (-s * 0.95) * (1 - ninja) + (RAD(-74) + s * 0.14) * ninja
			local lArm = (s * 0.95) * (1 - ninja) + (RAD(-74) - s * 0.14) * ninja
			pose(rSh, ANG(rArm, 0, RAD(12 + ninja * 18)), blend)
			pose(lSh, ANG(lArm, 0, RAD(-12 - ninja * 18)), blend)
			pose(rEl, ANG(RAD(88 * (1 - ninja) + 14 * ninja), 0, 0), blend)
			pose(lEl, ANG(RAD(88 * (1 - ninja) + 14 * ninja), 0, 0), blend)
		elseif state == "Finish" then
			local cheer = math.abs(math.sin(phase * 7)) * 0.35
			pose(rootJ, CF(0, cheer, 0), blend)
			pose(waist, ANG(RAD(6), 0, 0), blend)
			pose(rSh, ANG(RAD(155), 0, RAD(22)), blend)
			pose(lSh, ANG(RAD(155), 0, RAD(-22)), blend)
			pose(rEl, ANG(RAD(18), 0, 0), blend)
			pose(lEl, ANG(RAD(18), 0, 0), blend)
		end
	end

	local function stepR6(dt: number, blend: number)
		local rootJ = joints["RootJoint"]
		local rSh = joints["Right Shoulder"]
		local lSh = joints["Left Shoulder"]
		local rHip = joints["Right Hip"]
		local lHip = joints["Left Hip"]

		if flipTime > 0 then
			local p = 1 - (flipTime / 0.42)
			pose(rootJ, ANG(-p * math.pi * 2, 0, 0), 0.85)
			pose(rHip, ANG(0, 0, RAD(55)), 0.5)
			pose(lHip, ANG(0, 0, RAD(-55)), 0.5)
			return
		end

		if state == "Swing" then
			local armPitch = computeSwingArmPitch()
			pose(rootJ, ANG(RAD(-12), 0, 0), blend)
			pose(rSh, ANG(0, 0, armPitch), 0.55)
			pose(lSh, ANG(0, 0, RAD(45)), blend)
			pose(rHip, ANG(0, 0, RAD(40)), blend)
			pose(lHip, ANG(0, 0, RAD(-20)), blend)
		elseif state == "Run" then
			local freq = 13 + speedRatio * 7.5
			local s = math.sin(phase * freq)
			local lean = RAD(-18 - speedRatio * 14)
			pose(rootJ, CF(0, math.abs(s) * 0.22, 0) * ANG(lean, 0, 0), blend)
			pose(rHip, ANG(0, 0, s * 0.9), blend)
			pose(lHip, ANG(0, 0, s * 0.9), blend)
			pose(rSh, ANG(0, 0, -RAD(55)), blend)
			pose(lSh, ANG(0, 0, RAD(55)), blend)
		elseif state == "Jump" or state == "Fall" then
			pose(rootJ, ANG(RAD(-14), 0, 0), blend)
			pose(rHip, ANG(0, 0, RAD(42)), blend)
			pose(lHip, ANG(0, 0, RAD(18)), blend)
			pose(rSh, ANG(0, 0, RAD(85)), blend)
			pose(lSh, ANG(0, 0, RAD(-85)), blend)
		elseif state == "Countdown" then
			pose(rootJ, CF(0, -0.5, 0) * ANG(RAD(-28), 0, 0), blend)
		elseif state == "Finish" then
			pose(rootJ, CF(0, math.abs(math.sin(phase * 7)) * 0.35, 0), blend)
			pose(rSh, ANG(0, 0, RAD(155)), blend)
			pose(lSh, ANG(0, 0, RAD(-155)), blend)
		end
	end

	conn = RunService.Stepped:Connect(function(_, dt)
		if not character.Parent then
			if conn then
				conn:Disconnect()
			end
			return
		end
		if not enabled then
			return
		end
		phase += dt
		if flipTime > 0 then
			flipTime = math.max(0, flipTime - dt)
		end
		if landTime > 0 then
			landTime = math.max(0, landTime - dt)
		end
		if stumbleTime > 0 then
			stumbleTime = math.max(0, stumbleTime - dt)
		end
		local blend = math.clamp(dt * 18, 0.15, 0.65)
		if isR15 then
			stepR15(dt, blend)
		else
			stepR6(dt, blend)
		end
	end)

	local handle: AnimatorHandle = {
		SetState = function(newState: string, ratio: number?, anchorPos: Vector3?)
			state = newState
			if ratio ~= nil then
				speedRatio = ratio
			end
			anchorWorld = anchorPos
		end,
		TriggerFlip = function()
			flipTime = 0.42
		end,
		TriggerLand = function()
			landTime = 0.18
		end,
		TriggerStumble = function()
			stumbleTime = 0.45
		end,
		SetEnabled = function(v: boolean)
			if not v and enabled then
				table.clear(poseCache)
			end
			enabled = v
		end,
		Destroy = function()
			if conn then
				conn:Disconnect()
				conn = nil
			end
		end,
	}
	return handle
end

return CharacterAnimator
