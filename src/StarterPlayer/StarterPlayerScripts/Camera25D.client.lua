--[[
	Camera25D.client.lua  (StarterPlayerScripts.Camera25D)
	2.5D fixed side-scrolling camera for Countdown / Racing / Finished / Spectate,
	with smooth velocity look-ahead, speed-scaled FOV, subtle 3D parallax angle,
	swing tilt and impact shake. Restores Roblox's default camera in the Lobby.
]]

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ContextActionService = game:GetService("ContextActionService")
local UserInputService = game:GetService("UserInputService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Modules = ReplicatedStorage:WaitForChild("Modules")
local Config = require(Modules.Config)
local ClientBus = require(Modules.ClientBus)

local LocalPlayer = Players.LocalPlayer
local States = Config.States

local inSideView = false
local forceSnap = false
local savedMinZoom: number? = nil
local savedMaxZoom: number? = nil
local camPos = Vector3.new(0, 10, Config.Camera.Distance)
local lookPos = Vector3.new(8, 6, 0)
local curFov = Config.Camera.FOV
local curRoll = 0
local fovPunch = 0
local wireBoostFov = 0
local zoomPunch = 0
local shakePower = 0
local shakeTime = 0

LocalPlayer:GetAttributeChangedSignal("RunId"):Connect(function()
	forceSnap = true
end)

ClientBus.On("CameraShake", function(amount: number)
	shakePower = math.max(shakePower, amount or 0.6)
end)

ClientBus.On("WireAttached", function()
	-- Coiled-spring tension pull-in when grappling
	fovPunch = -2.2
	zoomPunch = -2.0
end)

ClientBus.On("SweetSpotReady", function()
	-- Subtle taut pinch right as you hit the sweet spot
	fovPunch = math.min(fovPunch, -1.5)
end)

ClientBus.On("WireReleased", function(_pos: Vector3, isPerfect: boolean?, chain: number?)
	-- Smooth speed-boost FOV widen on wire release (70 -> 82)
	local bonus = math.min(((chain or 1) - 1) * 1.0, 2.5)
	wireBoostFov = (Config.Camera.WireBoostFOV or 6.5) + (isPerfect and 2.5 or 0) + bonus
	zoomPunch = isPerfect and 3.5 or 1.8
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

ContextActionService:BindActionAtPriority("Camera25DLock", function()
	if isSideViewActive() then
		return Enum.ContextActionResult.Sink
	end
	return Enum.ContextActionResult.Pass
end, false, Enum.ContextActionPriority.High.Value + 100, Enum.UserInputType.MouseButton2, Enum.UserInputType.MouseWheel)

RunService:BindToRenderStep("Camera25D", Enum.RenderPriority.Camera.Value + 1, function(dt: number)
	local camera = workspace.CurrentCamera
	if not camera then
		return
	end

	local active = isSideViewActive()
	if not active then
		if inSideView then
			inSideView = false
			forceSnap = false
			fovPunch = 0
			wireBoostFov = 0
			zoomPunch = 0
			camera.CameraType = Enum.CameraType.Custom
			camera.FieldOfView = 70
			if savedMinZoom ~= nil then
				LocalPlayer.CameraMinZoomDistance = savedMinZoom
				savedMinZoom = nil
			end
			if savedMaxZoom ~= nil then
				LocalPlayer.CameraMaxZoomDistance = savedMaxZoom
				savedMaxZoom = nil
			end
		end
		return
	end

	local root = getTargetRoot()
	if not root then
		return
	end

	camera.CameraType = Enum.CameraType.Scriptable
	UserInputService.MouseBehavior = Enum.MouseBehavior.Default

	-- Decay spring punches smoothly
	fovPunch *= math.exp(-6.0 * dt)
	wireBoostFov *= math.exp(-2.8 * dt)
	zoomPunch *= math.exp(-4.5 * dt)

	local pos = root.Position
	local vel = root.AssemblyLinearVelocity
	local swinging = ClientBus.State.Swinging
	local charge = ClientBus.State.SwingCharge or 0

	-- PC 와이드 화면 좌측 30~35%에 캐릭터를 배치해 전방 지붕·낭떠러지 시야를 넓게 확보
	local vp = camera.ViewportSize
	local aspect = math.clamp(vp.X / math.max(vp.Y, 1), 1.0, 2.5)
	local zDist = Config.Camera.Distance + zoomPunch + (swinging and (charge * 3.5) or 0)
	local halfWidth = zDist * math.tan(math.rad(curFov * 0.5)) * aspect
	local baseForward = halfWidth * (Config.Camera.LeftOffsetRatio or 0.30)
	local velLead = math.clamp(vel.X * Config.Camera.LookAhead, 0, Config.Camera.MaxLead)
	local forwardX = baseForward + velLead
	local leadY = math.clamp(vel.Y * 0.085, -4, 7) + (swinging and 3.2 or 0)

	local targetCam = Vector3.new(pos.X + forwardX - 1.8, math.max(pos.Y + Config.Camera.Height + leadY, -14), zDist)
	local targetLook = Vector3.new(pos.X + forwardX + 1.8, math.max(pos.Y + 2.5 + leadY * 0.6, -18), -4)

	if not inSideView then
		inSideView = true
		forceSnap = false
		if savedMinZoom == nil then
			savedMinZoom = LocalPlayer.CameraMinZoomDistance
		end
		if savedMaxZoom == nil then
			savedMaxZoom = LocalPlayer.CameraMaxZoomDistance
		end
		LocalPlayer.CameraMinZoomDistance = Config.Camera.Distance
		LocalPlayer.CameraMaxZoomDistance = Config.Camera.Distance
		camPos = targetCam
		lookPos = targetLook
		curFov = Config.Camera.FOV
		wireBoostFov = 0
		curRoll = 0
	elseif forceSnap or (targetCam - camPos).Magnitude > 120 then
		forceSnap = false
		camPos = targetCam
		lookPos = targetLook
	else
		local alpha = 1 - math.exp(-Config.Camera.PositionSmooth * dt)
		local alphaY = 1 - math.exp(-(Config.Camera.PositionSmooth * 0.72) * dt)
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

	-- Dynamic FOV (Config.Camera.FOV -> Config.Camera.MaxFOV) & expressive swing roll
	local baseFov = Config.Camera.FOV or 70
	local maxFov = Config.Camera.MaxFOV or (baseFov + (Config.Camera.FOVBoost or 12))
	local fovSpan = math.max(maxFov - baseFov, 1)
	local speedT = math.clamp(ClientBus.State.SpeedRatio or 0, 0, 1.35)
	local speedFov = baseFov + math.min(speedT, 1) * (fovSpan * 0.75) + math.max(0, speedT - 1) * (fovSpan * 0.35)
	local targetFov = math.clamp(speedFov + wireBoostFov + fovPunch, baseFov - 6, maxFov)
	curFov += (targetFov - curFov) * (1 - math.exp(-7.5 * dt))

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
