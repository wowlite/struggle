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
local shakePower = 0
local shakeTime = 0

ClientBus.On("CameraShake", function(amount: number)
	shakePower = math.max(shakePower, amount or 0.6)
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
			camera.CameraType = Enum.CameraType.Custom
			camera.FieldOfView = 70
		end
		return
	end

	local root = getTargetRoot()
	if not root then
		return
	end

	local pos = root.Position
	local vel = root.AssemblyLinearVelocity
	local leadX = math.clamp(vel.X * Config.Camera.LookAhead + 7, 4, Config.Camera.MaxLead + 6)
	local leadY = math.clamp(vel.Y * 0.08, -4, 6) + (ClientBus.State.Swinging and 3.5 or 0)

	-- Slightly offset eye & look targets create rich 3D depth across roof eaves and background layers
	local targetCam = Vector3.new(pos.X + leadX - 3.5, math.max(pos.Y + Config.Camera.Height + leadY, -14), Config.Camera.Distance)
	local targetLook = Vector3.new(pos.X + leadX + 2.5, math.max(pos.Y + 2.5 + leadY * 0.6, -18), -4)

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
		local alphaY = 1 - math.exp(-(Config.Camera.PositionSmooth * 0.75) * dt)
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

	-- Dynamic FOV & subtle swing roll
	local speedRatio = math.clamp(ClientBus.State.SpeedRatio or 0, 0, 1.35)
	local targetFov = Config.Camera.FOV + speedRatio * Config.Camera.FOVBoost + (ClientBus.State.Swinging and 3 or 0)
	curFov += (targetFov - curFov) * (1 - math.exp(-6 * dt))

	local targetRoll = ClientBus.State.Swinging and math.clamp(-vel.Y * 0.055, -2.8, 2.8) or 0
	curRoll += (targetRoll - curRoll) * (1 - math.exp(-7 * dt))

	-- Impact / stumble shake
	local shakeOffset = Vector3.zero
	if shakePower > 0.01 then
		shakeTime += dt * 48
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
