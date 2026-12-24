--[[
	Camera25D.client.lua  (StarterPlayerScripts.Camera25D)
	2.5D fixed side-scrolling camera for Countdown / Racing / Finished / Spectate,
	with smooth velocity look-ahead, speed-scaled FOV, subtle 3D parallax angle,
	swing tilt and impact shake. Restores Roblox's default camera in the Lobby.
]]

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Modules = ReplicatedStorage:WaitForChild("Modules")
local Config = require(Modules.Config)
local ClientBus = require(Modules.ClientBus)

local LocalPlayer = Players.LocalPlayer
local States = Config.States

local inSideView = false
local camPos = Vector3.new(0, 10, Config.Camera.Distance)
local lookPos = Vector3.new(8, 6, 0)
local curFov = Config.Camera.FOV
local curRoll = 0
local fovPunch = 0
local zoomPunch = 0
local shakePower = 0
local shakeTime = 0

ClientBus.On("CameraShake", function(amount: number)
	shakePower = math.max(shakePower, amount or 0.6)
end)

ClientBus.On("WireAttached", function()
	-- Coiled-spring tension pull-in when grappling!
	fovPunch = -4.5
	zoomPunch = -3.2
end)

ClientBus.On("SweetSpotReady", function()
	-- Subtle taut pinch right as you hit the sweet spot
	fovPunch = math.min(fovPunch, -2.5)
end)

ClientBus.On("WireReleased", function(_pos: Vector3, isPerfect: boolean?, chain: number?)
	-- Explosive cannon-kick FOV widen on release!
	local bonus = math.min(((chain or 1) - 1) * 1.5, 5)
	fovPunch = (isPerfect and 12.5 or 6.5) + bonus
	zoomPunch = isPerfect and 5.5 or 2.5
end)

local function getTargetRoot(): BasePart?
	local myState = LocalPlayer:GetAttribute("State") or States.Lobby
	if myState == States.Lobby then
		return nil
	end

	-- Spectate another racer if eliminated/finished and a target is chosen
	if myState == States.Eliminated or myState == States.Finished then
		local spec = ClientBus.State.SpectateTarget
		if spec and spec.Parent and spec.Character then
			local r = spec.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
			if r then
				return r
			end
		end
	end

	local char = LocalPlayer.Character
	return char and (char:FindFirstChild("HumanoidRootPart") :: BasePart?) or nil
end

local function isSideViewActive(): boolean
	local myState = LocalPlayer:GetAttribute("State") or States.Lobby
	return myState ~= States.Lobby
end

RunService:BindToRenderStep("Camera25D", Enum.RenderPriority.Camera.Value + 1, function(dt: number)
	local camera = workspace.CurrentCamera
	if not camera then
		return
	end

	local active = isSideViewActive()
	if not active then
		if inSideView then
			inSideView = false
			fovPunch = 0
			zoomPunch = 0
			camera.CameraType = Enum.CameraType.Custom
			camera.FieldOfView = 70
		end
		return
	end

	local root = getTargetRoot()
	if not root then
		return
	end

	-- Decay spring punches smoothly
	fovPunch *= math.exp(-5.5 * dt)
	zoomPunch *= math.exp(-4.8 * dt)

	local pos = root.Position
	local vel = root.AssemblyLinearVelocity
	local swinging = ClientBus.State.Swinging
	local charge = ClientBus.State.SwingCharge or 0
	local leadX = math.clamp(vel.X * Config.Camera.LookAhead + 7.5, 4, Config.Camera.MaxLead + 8)
	local leadY = math.clamp(vel.Y * 0.09, -4, 7) + (swinging and 3.8 or 0)
	local zDist = Config.Camera.Distance + zoomPunch + (swinging and (charge * 3.5) or 0)

	-- Slightly offset eye & look targets create rich 3D depth across roof eaves and background layers
	local targetCam = Vector3.new(pos.X + leadX - 3.5, math.max(pos.Y + Config.Camera.Height + leadY, -14), zDist)
	local targetLook = Vector3.new(pos.X + leadX + 3.0, math.max(pos.Y + 2.5 + leadY * 0.6, -18), -4)

	if not inSideView then
		inSideView = true
		camera.CameraType = Enum.CameraType.Scriptable
		camPos = targetCam
		lookPos = targetLook
		curFov = Config.Camera.FOV
		curRoll = 0
	else
		camera.CameraType = Enum.CameraType.Scriptable
		local alpha = 1 - math.exp(-Config.Camera.PositionSmooth * dt)
		local alphaY = 1 - math.exp(-(Config.Camera.PositionSmooth * 0.78) * dt)
		camPos = Vector3.new(
			camPos.X + (targetCam.X - camPos.X) * alpha,
			camPos.Y + (targetCam.Y - camPos.Y) * alphaY,
			camPos.Z + (targetCam.Z - camPos.Z) * alpha
		)
		lookPos = Vector3.new(
			lookPos.X + (targetLook.X - lookPos.X) * alpha,
			lookPos.Y + (targetLook.Y - lookPos.Y) * alphaY,
			lookPos.Z + (targetLook.Z - lookPos.Z) * alpha
		)
	end

	-- Dynamic FOV & expressive swing roll
	local speedRatio = math.clamp(ClientBus.State.SpeedRatio or 0, 0, 1.5)
	local targetFov = math.clamp(Config.Camera.FOV + speedRatio * Config.Camera.FOVBoost + fovPunch, 44, 88)
	curFov += (targetFov - curFov) * (1 - math.exp(-11 * dt))

	local targetRoll = swinging and math.clamp(-vel.Y * 0.065, -4.2, 4.2) or math.clamp(-vel.Y * 0.018, -1.4, 1.4)
	curRoll += (targetRoll - curRoll) * (1 - math.exp(-8 * dt))

	-- Impact / stumble shake
	local shakeOffset = Vector3.zero
	if shakePower > 0.01 then
		shakeTime += dt * 52
		shakeOffset = Vector3.new(
			math.sin(shakeTime * 1.3) * shakePower,
			math.cos(shakeTime * 1.9) * shakePower * 0.85,
			0
		)
		shakePower = math.max(0, shakePower - Config.Camera.ShakeDecay * dt)
	else
		shakePower = 0
	end

	local cf = CFrame.lookAt(camPos + shakeOffset, lookPos + shakeOffset * 0.35) * CFrame.Angles(0, 0, math.rad(curRoll))
	camera.CFrame = cf
	camera.FieldOfView = curFov
end)
