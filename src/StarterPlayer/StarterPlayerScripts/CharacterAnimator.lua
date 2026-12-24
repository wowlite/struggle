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
			local velTilt = root and math.clamp(root.AssemblyLinearVelocity.Y * 0.008, -0.35, 0.45) or 0
			pose(rootJ, ANG(RAD(-10) + velTilt, RAD(-12), 0), blend)
			pose(waist, ANG(RAD(-8), RAD(16), 0), blend)
			pose(neck, ANG(RAD(12), RAD(-6), 0), blend)
			-- Grappling right arm reaches straight toward anchor!
			pose(rSh, ANG(armPitch, 0, RAD(10)), 0.55)
			pose(rEl, ANG(RAD(12), 0, 0), 0.55)
			-- Left arm sweeps back dramatically
			pose(lSh, ANG(RAD(-55), 0, RAD(-28)), blend)
			pose(lEl, ANG(RAD(40), 0, 0), blend)
			-- Tucked agile legs
			pose(rHip, ANG(RAD(62), 0, RAD(6)), blend)
			pose(lHip, ANG(RAD(28), 0, RAD(-6)), blend)
			pose(rKn, ANG(RAD(-92), 0, 0), blend)
			pose(lKn, ANG(RAD(-72), 0, 0), blend)
		elseif state == "Jump" or state == "Fall" then
			local rising = state == "Jump"
			pose(rootJ, ANG(RAD(rising and -16 or -6), 0, 0), blend)
			pose(waist, ANG(RAD(rising and -10 or 6), 0, 0), blend)
			pose(neck, ANG(RAD(rising and 14 or -8), 0, 0), blend)
			if rising then
				pose(rHip, ANG(RAD(72), 0, 0), blend)
				pose(lHip, ANG(RAD(-24), 0, 0), blend)
				pose(rKn, ANG(RAD(-98), 0, 0), blend)
				pose(lKn, ANG(RAD(-42), 0, 0), blend)
				pose(rSh, ANG(RAD(68), 0, RAD(18)), blend)
				pose(lSh, ANG(RAD(-45), 0, RAD(-18)), blend)
			else
				pose(rHip, ANG(RAD(26), 0, RAD(8)), blend)
				pose(lHip, ANG(RAD(-16), 0, RAD(-8)), blend)
				pose(rKn, ANG(RAD(-44), 0, 0), blend)
				pose(lKn, ANG(RAD(-30), 0, 0), blend)
				pose(rSh, ANG(RAD(98), 0, RAD(36)), blend)
				pose(lSh, ANG(RAD(88), 0, RAD(-36)), blend)
			end
			pose(rEl, ANG(RAD(42), 0, 0), blend)
			pose(lEl, ANG(RAD(42), 0, 0), blend)
		elseif state == "Run" then
			local freq = 13 + speedRatio * 7.5
			local s = math.sin(phase * freq)
			local c = math.cos(phase * freq)
			local bounce = math.abs(s) * 0.24 - 0.1
			local landDip = landTime > 0 and (-0.42 * (landTime / 0.18)) or 0
			local lean = RAD(-18 - speedRatio * 14)

			pose(rootJ, CF(0, bounce + landDip, 0) * ANG(lean, s * 0.12, -s * 0.05), blend)
			pose(waist, ANG(RAD(-8 - speedRatio * 6), -s * 0.16, 0), blend)
			pose(neck, ANG(-lean * 0.72, 0, 0), blend)

			-- Dynamic leg drive
			local stride = 0.95 + speedRatio * 0.3
			pose(rHip, ANG(s * stride, 0, 0), blend)
			pose(lHip, ANG(-s * stride, 0, 0), blend)
			pose(rKn, ANG(-math.max(0, -c) * 1.35 - 0.18, 0, 0), blend)
			pose(lKn, ANG(-math.max(0, c) * 1.35 - 0.18, 0, 0), blend)

			-- Arms smoothly sweep back into a ninja-dash silhouette at high speed!
			local ninja = math.clamp((speedRatio - 0.35) / 0.55, 0, 1)
			local rArm = (-s * 0.85) * (1 - ninja) + (RAD(-64) + s * 0.16) * ninja
			local lArm = (s * 0.85) * (1 - ninja) + (RAD(-64) - s * 0.16) * ninja
			pose(rSh, ANG(rArm, 0, RAD(10 + ninja * 14)), blend)
			pose(lSh, ANG(lArm, 0, RAD(-10 - ninja * 14)), blend)
			pose(rEl, ANG(RAD(82 * (1 - ninja) + 18 * ninja), 0, 0), blend)
			pose(lEl, ANG(RAD(82 * (1 - ninja) + 18 * ninja), 0, 0), blend)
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
