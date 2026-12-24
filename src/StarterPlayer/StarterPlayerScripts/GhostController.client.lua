--!strict
--[[
	GhostController.client.lua  (StarterPlayerScripts.GhostController)
	클라이언트 1등 고스트 기록기 & 재생기:
	  - 주행 중 0.1초 간격으로 위치(CFrame) + 상태(1=달리기, 2=점프, 3=와이어) 경량 기록
	  - 기록 갱신(ShouldUploadGhost) 시 서버로 경로 전송
	  - 새 판 출발과 동시에 반투명(Transparency 0.7) 단색 실루엣 고스트 재생
	  - 충돌·오라·잔상·파티클·조명 전부 꺼서 시야 방해 제거
	  - 머리 위에 작게 "1ST • 닉네임"(또는 "1ST")만 표시
]]

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Modules = ReplicatedStorage:WaitForChild("Modules")
local Config = require(Modules.Config)
local ClientBus = require(Modules.ClientBus)
local Remotes = ReplicatedStorage:WaitForChild("Remotes")

local LocalPlayer = Players.LocalPlayer
local States = Config.States
local ghostRemote = Remotes:WaitForChild("GhostEvent") :: RemoteEvent

local SAMPLE_INTERVAL = 0.1
local MAX_FRAMES = 3000
local GHOST_COLOR = Color3.fromRGB(186, 224, 255)
local GHOST_TRANSPARENCY = 0.7

type GhostFrame = { number }

type GhostRecord = {
	UserId: number,
	Name: string,
	Finished: boolean,
	FinishTime: number,
	Meters: number,
	SampleInterval: number,
	Frames: { GhostFrame },
}

type GhostRig = {
	Model: Model,
	Torso: BasePart,
	Head: BasePart,
	LeftArm: BasePart,
	RightArm: BasePart,
	LeftLeg: BasePart,
	RightLeg: BasePart,
}

-- 고스트 전용 폴더 (워크스페이스 정리)
local replayFolder = workspace:FindFirstChild("GhostReplay")
if not (replayFolder and replayFolder:IsA("Folder")) then
	local f = Instance.new("Folder")
	f.Name = "GhostReplay"
	f.Parent = workspace
	replayFolder = f
end

-- 기록 상태
local isRecording = false
local recordedRunId = 0
local recordedFrames: { GhostFrame } = {}
local sampleAccum = 0

-- 재생 상태
local bestGhost: GhostRecord? = nil
local ghostEnabled = ClientBus.State.ShowGhost ~= false
local activeRig: GhostRig? = nil
local playbackFrames: { GhostFrame }? = nil
local playbackInterval = SAMPLE_INTERVAL
local playbackElapsed = 0
local playbackEndHold = 0

local function sampleCurrentState(char: Model, root: BasePart): number
	if ClientBus.State.Swinging then
		return 3 -- 와이어
	end
	local hum = char:FindFirstChildOfClass("Humanoid")
	if (hum and hum.FloorMaterial == Enum.Material.Air) or math.abs(root.AssemblyLinearVelocity.Y) > 3.5 then
		return 2 -- 점프/공중
	end
	return 1 -- 달리기
end

local function appendFrame()
	if #recordedFrames >= MAX_FRAMES then
		return
	end
	local char = LocalPlayer.Character
	local root = char and (char:FindFirstChild("HumanoidRootPart") :: BasePart?)
	if not char or not root then
		return
	end
	local cf = root.CFrame
	local rx, ry, rz = cf:ToEulerAnglesYXZ()
	local state = sampleCurrentState(char, root)
	table.insert(recordedFrames, {
		math.floor(cf.X * 100 + 0.5) / 100,
		math.floor(cf.Y * 100 + 0.5) / 100,
		math.floor(cf.Z * 100 + 0.5) / 100,
		math.floor(rx * 1000 + 0.5) / 1000,
		math.floor(ry * 1000 + 0.5) / 1000,
		math.floor(rz * 1000 + 0.5) / 1000,
		state,
	})
end

local function makeSilhouettePart(name: string, size: Vector3, parent: Instance): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.Color = GHOST_COLOR
	p.Material = Enum.Material.SmoothPlastic
	p.Transparency = GHOST_TRANSPARENCY
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = parent
	return p
end

local function createGhostRig(holderName: string?): GhostRig
	local model = Instance.new("Model")
	model.Name = "FirstPlaceGhost"

	local torso = makeSilhouettePart("Torso", Vector3.new(1.8, 2.0, 1.0), model)
	local head = makeSilhouettePart("Head", Vector3.new(1.15, 1.15, 1.15), model)
	local leftArm = makeSilhouettePart("LeftArm", Vector3.new(0.7, 1.85, 0.7), model)
	local rightArm = makeSilhouettePart("RightArm", Vector3.new(0.7, 1.85, 0.7), model)
	local leftLeg = makeSilhouettePart("LeftLeg", Vector3.new(0.78, 1.95, 0.78), model)
	local rightLeg = makeSilhouettePart("RightLeg", Vector3.new(0.78, 1.95, 0.78), model)
	model.PrimaryPart = torso

	-- 머리 위 작은 1ST / 보유자 닉네임 태그 (오라·잔상·빛 일절 없음)
	local bb = Instance.new("BillboardGui")
	bb.Name = "GhostTag"
	bb.Adornee = head
	bb.Size = UDim2.fromOffset(148, 20)
	bb.StudsOffset = Vector3.new(0, 1.85, 0)
	bb.MaxDistance = 120
	bb.AlwaysOnTop = false
	bb.Parent = head

	local tagText = Instance.new("TextLabel")
	tagText.BackgroundTransparency = 1
	tagText.Size = UDim2.fromScale(1, 1)
	tagText.Font = Enum.Font.GothamBold
	tagText.TextScaled = true
	tagText.TextColor3 = Color3.fromRGB(224, 240, 255)
	tagText.TextTransparency = 0.16
	tagText.Text = (holderName and holderName ~= "") and ("1ST • " .. holderName) or "1ST"
	tagText.Parent = bb

	local tc = Instance.new("UITextSizeConstraint")
	tc.MaxTextSize = 13
	tc.Parent = tagText

	local stroke = Instance.new("UIStroke")
	stroke.Color = Color3.fromRGB(14, 20, 34)
	stroke.Thickness = 1.5
	stroke.Transparency = 0.25
	stroke.Parent = tagText

	model.Parent = replayFolder
	return {
		Model = model,
		Torso = torso,
		Head = head,
		LeftArm = leftArm,
		RightArm = rightArm,
		LeftLeg = leftLeg,
		RightLeg = rightLeg,
	}
end

local function frameToCFrame(f: GhostFrame): CFrame
	return CFrame.new(f[1], f[2], f[3]) * CFrame.fromEulerAnglesYXZ(f[4], f[5], f[6])
end

local function applyGhostPose(rig: GhostRig, rootCF: CFrame, state: number, t: number)
	local leanX = 0
	local laRot = 0
	local raRot = 0
	local llRot = 0
	local rlRot = 0

	if state == 3 then
		-- 와이어 스윙 자세: 한 팔 위로 뻗고 다리를 뒤로 젖힘
		leanX = math.rad(-22)
		raRot = math.rad(145)
		laRot = math.rad(-55)
		llRot = math.rad(-42)
		rlRot = math.rad(-28)
	elseif state == 2 then
		-- 점프/공중 자세
		leanX = math.rad(-12)
		laRot = math.rad(42)
		raRot = math.rad(-38)
		llRot = math.rad(36)
		rlRot = math.rad(-26)
	else
		-- 달리기 자세
		local swing = math.sin(t * 15)
		leanX = math.rad(-16)
		laRot = swing * math.rad(52)
		raRot = -swing * math.rad(52)
		llRot = -swing * math.rad(48)
		rlRot = swing * math.rad(48)
	end

	local torsoCF = rootCF * CFrame.new(0, 0.25, 0) * CFrame.Angles(leanX, 0, 0)
	rig.Torso.CFrame = torsoCF
	rig.Head.CFrame = torsoCF * CFrame.new(0, 1.58, 0)
	rig.LeftArm.CFrame = torsoCF * CFrame.new(-1.25, 0.65, 0) * CFrame.Angles(laRot, 0, 0) * CFrame.new(0, -0.65, 0)
	rig.RightArm.CFrame = torsoCF * CFrame.new(1.25, 0.65, 0) * CFrame.Angles(raRot, 0, 0) * CFrame.new(0, -0.65, 0)
	rig.LeftLeg.CFrame = torsoCF * CFrame.new(-0.46, -0.95, 0) * CFrame.Angles(llRot, 0, 0) * CFrame.new(0, -0.82, 0)
	rig.RightLeg.CFrame = torsoCF * CFrame.new(0.46, -0.95, 0) * CFrame.Angles(rlRot, 0, 0) * CFrame.new(0, -0.82, 0)
end

local function stopGhostPlayback()
	if activeRig then
		activeRig.Model:Destroy()
		activeRig = nil
	end
	playbackFrames = nil
	playbackElapsed = 0
	playbackEndHold = 0
end

local function startGhostPlayback()
	stopGhostPlayback()
	local rec = bestGhost
	if not ghostEnabled or not rec or #rec.Frames < 2 then
		return
	end
	local rig = createGhostRig(rec.Name)
	activeRig = rig
	playbackFrames = rec.Frames
	playbackInterval = (rec.SampleInterval and rec.SampleInterval > 0) and rec.SampleInterval or SAMPLE_INTERVAL
	playbackElapsed = 0
	playbackEndHold = 0

	local first = rec.Frames[1]
	applyGhostPose(rig, frameToCFrame(first), first[7] or 1, 0)
end

------------------------------------------------------------------------
-- 이벤트 연결
------------------------------------------------------------------------
ghostRemote.OnClientEvent:Connect(function(kind: any, payload: any)
	if kind == "BestGhost" and type(payload) == "table" and type(payload.Frames) == "table" and #payload.Frames >= 2 then
		bestGhost = payload :: GhostRecord
	end
end)

ClientBus.On("GhostToggleChanged", function(enabled: boolean)
	ghostEnabled = enabled == true
	if not ghostEnabled then
		stopGhostPlayback()
	end
end)

local matchStateRemote = Remotes:WaitForChild("MatchState") :: RemoteEvent
local raceEventRemote = Remotes:WaitForChild("RaceEvent") :: RemoteEvent

matchStateRemote.OnClientEvent:Connect(function(payload)
	if type(payload) ~= "table" then
		return
	end
	local phase = payload.Phase
	if phase == "Racing" then
		recordedRunId = (type(payload.RunId) == "number") and payload.RunId or 0
		recordedFrames = {}
		sampleAccum = 0
		isRecording = true
		task.defer(function()
			if isRecording then
				appendFrame()
			end
		end)
		startGhostPlayback()
	else
		isRecording = false
		stopGhostPlayback()
	end
end)

raceEventRemote.OnClientEvent:Connect(function(msg)
	if type(msg) ~= "table" then
		return
	end
	if msg.Kind == "Results" then
		if isRecording then
			appendFrame()
			isRecording = false
		end
		stopGhostPlayback()
		if msg.ShouldUploadGhost == true and msg.RunId == recordedRunId and #recordedFrames >= 2 then
			ghostRemote:FireServer("Upload", recordedRunId, recordedFrames)
		end
	end
end)

------------------------------------------------------------------------
-- 0.1초 간격 기록 루프 (Heartbeat)
------------------------------------------------------------------------
RunService.Heartbeat:Connect(function(dt: number)
	if not isRecording then
		return
	end
	if (LocalPlayer:GetAttribute("State") or States.Lobby) ~= States.Racing then
		return
	end
	sampleAccum += dt
	if sampleAccum >= SAMPLE_INTERVAL then
		sampleAccum -= SAMPLE_INTERVAL
		appendFrame()
	end
end)

------------------------------------------------------------------------
-- 60fps 고스트 보간 재생 루프 (RenderStepped)
------------------------------------------------------------------------
RunService.RenderStepped:Connect(function(dt: number)
	local rig = activeRig
	local frames = playbackFrames
	if not rig or not frames then
		return
	end
	if not ghostEnabled then
		stopGhostPlayback()
		return
	end

	local count = #frames
	playbackElapsed += dt

	local rawIdx = playbackElapsed / playbackInterval + 1
	if rawIdx >= count then
		local last = frames[count]
		applyGhostPose(rig, frameToCFrame(last), last[7] or 1, playbackElapsed)
		playbackEndHold += dt
		if playbackEndHold >= 0.35 then
			stopGhostPlayback()
		end
		return
	end

	local i0 = math.max(1, math.floor(rawIdx))
	local i1 = math.min(count, i0 + 1)
	local alpha = math.clamp(rawIdx - i0, 0, 1)
	local f0 = frames[i0]
	local f1 = frames[i1]
	local cf = frameToCFrame(f0):Lerp(frameToCFrame(f1), alpha)
	local state = (alpha < 0.5 and f0[7] or f1[7]) or 1
	applyGhostPose(rig, cf, state, playbackElapsed)
end)

-- 접속 직후 기존 서버 1등 고스트 요청
ghostRemote:FireServer("Request")
