--[[
	EffectsController.client.lua  (StarterPlayerScripts.EffectsController)
	전통 한옥 밤하늘 비주얼 & 60fps 클라이언트 연출:
	  - 깊은 밤하늘 Lighting / Atmosphere / Bloom 부드러운 전환
	  - 커다란 보름달 + 달무리 + 은은하게 흐르는 밤구름 4겹 + 밤공기 금빛 입자
	  - ReplicatedStorage.CoinTemplates에서 불러오는 입체 3D 엽전·금괴·보석 코인 + 회전/둥실거림 + 금가루 획득 파티클
	  - 허공 와이어 발사 시 짧게 뻗었다가 빗나가는 실패 연출 (WireMissed)
	  - 유효 와이어 지점(누각 처마 WireAnchor / 지붕 처마 끝 RoofEdge) 사거리 접근 시 타겟 표시 & 조명 반응
	  - 원격 플레이어 와이어 스킨 복제, 로비 불꽃놀이, ProximityPrompt UI 연동
]]

local Players = game:GetService("Players")
local Lighting = game:GetService("Lighting")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local CollectionService = game:GetService("CollectionService")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Debris = game:GetService("Debris")

local Modules = ReplicatedStorage:WaitForChild("Modules")
local Config = require(Modules.Config)
local Themes = require(Modules.Themes)
local CosmeticsData = require(Modules.CosmeticsData)
local CosmeticBuilder = require(Modules.CosmeticBuilder)
local CoinBuilder = require(Modules.CoinBuilder)
local ClientBus = require(Modules.ClientBus)
local UIKit = require(Modules.UIKit)
local Remotes = ReplicatedStorage:WaitForChild("Remotes")

local LocalPlayer = Players.LocalPlayer
local States = Config.States

CoinBuilder.EnsureTemplates()

------------------------------------------------------------------------
-- Lighting & Post-Processing setup
------------------------------------------------------------------------
local function ensureEffect<T>(className: string, name: string): T
	local existing = Lighting:FindFirstChild(name)
	if existing then
		return existing :: any
	end
	local inst = Instance.new(className)
	inst.Name = name
	inst.Parent = Lighting
	return inst :: any
end

local atmosphere: Atmosphere = ensureEffect("Atmosphere", "WireAtmosphere")
local colorCorr: ColorCorrectionEffect = ensureEffect("ColorCorrectionEffect", "WireColorCorrection")
local bloom: BloomEffect = ensureEffect("BloomEffect", "WireBloom")
local sunRays: SunRaysEffect = ensureEffect("SunRaysEffect", "WireSunRays")
local sky: Sky = ensureEffect("Sky", "WireSky")
for _, child in ipairs(Lighting:GetChildren()) do
	if child:IsA("Sky") and child ~= sky then
		child:Destroy()
	end
end
Lighting.ChildAdded:Connect(function(child)
	if child:IsA("Sky") and child ~= sky then
		task.defer(function()
			if child.Parent then
				child:Destroy()
			end
		end)
	end
end)
sky.StarCount = 3400
sky.CelestialBodiesShown = false
sky.MoonAngularSize = 0
sky.SunAngularSize = 0
sky.MoonTextureId = ""
sky.SunTextureId = ""
Lighting.EnvironmentDiffuseScale = 0.65
Lighting.EnvironmentSpecularScale = 0.35

local fxFolder = Instance.new("Folder")
fxFolder.Name = "ClientFX"
fxFolder.Parent = workspace

------------------------------------------------------------------------
-- 깔끔한 단일 보름달 + 은은한 밤구름 (2.5D 패럴랙스, 중복 달 완전 제거)
------------------------------------------------------------------------
for _, desc in ipairs(workspace:GetDescendants()) do
	if desc:IsA("BasePart") and (desc.Name == "BackdropMoon" or desc.Name == "FullMoon" or desc.Name == "MoonHalo") then
		desc:Destroy()
	end
end

local moonPart = Instance.new("Part")
moonPart.Name = "BackdropMoon"
moonPart.Shape = Enum.PartType.Ball
moonPart.Size = Vector3.new(225, 225, 225)
moonPart.Anchored = true
moonPart.CanCollide = false
moonPart.CanQuery = false
moonPart.CanTouch = false
moonPart.CastShadow = false
moonPart.Reflectance = 0
moonPart.Material = Enum.Material.Neon
moonPart.Color = Themes.OrientalNight.MoonColor
moonPart.Parent = fxFolder

-- 은은하게 밤하늘을 스쳐 지나가는 부드러운 밤구름 (보름달 가림 제거)
local skyClouds: { { Part: BasePart, OffsetX: number, OffsetY: number, Z: number, Speed: number } } = {}
for i, cfg in ipairs({
	{ w = 210, h = 16, ox = -180, oy = 84, z = -760, spd = -3.8, tr = 0.88 },
	{ w = 250, h = 18, ox = 420, oy = 76, z = -800, spd = -2.6, tr = 0.9 },
	{ w = 170, h = 14, ox = 60, oy = 68, z = -720, spd = -5.2, tr = 0.9 },
	{ w = 220, h = 15, ox = -30, oy = 192, z = -780, spd = -3.2, tr = 0.89 },
}) do
	local cl = Instance.new("Part")
	cl.Name = "MoonCloud_" .. i
	cl.Size = Vector3.new(cfg.w, cfg.h, 12)
	cl.Material = Enum.Material.SmoothPlastic
	cl.Color = Themes.OrientalNight.CloudColor
	cl.Transparency = cfg.tr
	cl.Anchored = true
	cl.CanCollide = false
	cl.CanQuery = false
	cl.CanTouch = false
	cl.CastShadow = false
	cl.Parent = fxFolder
	table.insert(skyClouds, { Part = cl, OffsetX = cfg.ox, OffsetY = cfg.oy, Z = cfg.z, Speed = cfg.spd })
end

local ambientCarrier = Instance.new("Part")
ambientCarrier.Name = "AmbientParticles"
ambientCarrier.Size = Vector3.new(120, 45, 50)
ambientCarrier.Transparency = 1
ambientCarrier.Anchored = true
ambientCarrier.CanCollide = false
ambientCarrier.CanQuery = false
ambientCarrier.CanTouch = false
ambientCarrier.Parent = fxFolder

local ambientEmitter = Instance.new("ParticleEmitter")
ambientEmitter.Texture = CosmeticBuilder.Textures.Sparkle
ambientEmitter.Color = ColorSequence.new(Themes.OrientalNight.ParticleColor, Color3.fromRGB(255, 246, 224))
ambientEmitter.LightEmission = 0.65
ambientEmitter.Size = NumberSequence.new({
	NumberSequenceKeypoint.new(0, 0),
	NumberSequenceKeypoint.new(0.2, 0.42),
	NumberSequenceKeypoint.new(0.85, 0.32),
	NumberSequenceKeypoint.new(1, 0),
})
ambientEmitter.Squash = NumberSequence.new({
	NumberSequenceKeypoint.new(0, 0.4),
	NumberSequenceKeypoint.new(0.5, -0.4),
	NumberSequenceKeypoint.new(1, 0.4),
})
ambientEmitter.Lifetime = NumberRange.new(4, 6.5)
ambientEmitter.Rate = 18
ambientEmitter.Speed = NumberRange.new(1.5, 4)
ambientEmitter.SpreadAngle = Vector2.new(180, 180)
ambientEmitter.Acceleration = Vector3.new(-2.4, -1.6, 0)
ambientEmitter.RotSpeed = NumberRange.new(-110, 110)
ambientEmitter.Parent = ambientCarrier

-- 밤바람에 흩날리는 낙엽/벚꽃잎
CosmeticBuilder.Emitter("petal", Color3.fromRGB(238, 136, 150), ambientCarrier, {
	Rate = 6,
	Speed = NumberRange.new(2, 5),
	Size = NumberSequence.new(0.28, 0.14),
	LightEmission = 0.2,
	Lifetime = NumberRange.new(3.5, 6),
	Acceleration = Vector3.new(-8.5, -2.6, 0),
})

-- 질주 시 화면을 스치는 은은한 바람줄기 풀 (10개)
type WindStreak = { Part: Part, Ox: number, Oy: number, Oz: number, Speed: number, Len: number }
local windStreaks: { WindStreak } = {}
for i = 1, 10 do
	local ws = Instance.new("Part")
	ws.Name = "WindStreak_" .. i
	ws.Size = Vector3.new(9, 0.06, 0.06)
	ws.Material = Enum.Material.SmoothPlastic
	ws.Color = Color3.fromRGB(224, 234, 250)
	ws.Transparency = 1
	ws.Anchored = true
	ws.CanCollide = false
	ws.CanQuery = false
	ws.CanTouch = false
	ws.CastShadow = false
	ws.Reflectance = 0
	ws.Parent = fxFolder
	table.insert(windStreaks, {
		Part = ws,
		Ox = (math.random() - 0.5) * 70,
		Oy = -5 + math.random() * 22,
		Oz = -10 + math.random() * 22,
		Speed = 65 + math.random() * 45,
		Len = 7 + math.random() * 6,
	})
end

local currentThemeId = ""

local function applyTheme(themeId: string, instant: boolean?)
	if currentThemeId == themeId then
		return
	end
	currentThemeId = themeId
	local theme = Themes.Get(themeId)
	local l = theme.Lighting
	local dur = instant and 0 or 0.9
	local ti = TweenInfo.new(dur, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)

	local function tw(inst: Instance, props: { [string]: any })
		if dur == 0 then
			for k, v in pairs(props) do
				(inst :: any)[k] = v
			end
		else
			TweenService:Create(inst, ti, props):Play()
		end
	end

	tw(Lighting, {
		ClockTime = l.ClockTime,
		Brightness = l.Brightness,
		Ambient = l.Ambient,
		OutdoorAmbient = l.OutdoorAmbient,
		ColorShift_Top = l.ColorShift_Top or Color3.new(0, 0, 0),
		ColorShift_Bottom = l.ColorShift_Bottom or Color3.new(0, 0, 0),
		ExposureCompensation = l.ExposureCompensation,
	})
	tw(atmosphere, l.Atmosphere)
	tw(colorCorr, l.ColorCorrection)
	tw(bloom, l.Bloom)
	tw(sunRays, l.SunRays)

	moonPart.Color = theme.MoonColor or Color3.fromRGB(246, 236, 206)
	for _, cl in ipairs(skyClouds) do
		cl.Part.Color = theme.CloudColor or Color3.fromRGB(48, 54, 74)
	end

	ambientEmitter.Color = ColorSequence.new(theme.ParticleColor or Color3.fromRGB(255, 214, 140), Color3.fromRGB(255, 248, 232))
	ambientEmitter.Acceleration = Vector3.new(-2.4, -1.6, 0)
	ambientEmitter.LightEmission = 0.65
end

applyTheme("OrientalNight", true)

------------------------------------------------------------------------
-- 배경 건물·실루엣 외곽선(Highlight/SelectionBox/SelectionSphere/Beam/Adornment) 방어 제거
------------------------------------------------------------------------
local function scrubOutlineOnly(inst: Instance)
	if inst:IsA("Highlight") or inst:IsA("SelectionBox") or inst:IsA("SelectionSphere") or inst:IsA("SurfaceSelection") or inst:IsA("LineHandleAdornment") or inst:IsA("BoxHandleAdornment") then
		inst:Destroy()
	end
end

local function scrubBackgroundInstance(inst: Instance)
	if inst:IsA("Beam") then
		inst:Destroy()
		return
	end
	scrubOutlineOnly(inst)
	if inst.Parent and inst:IsA("BasePart") and not CollectionService:HasTag(inst, "SkyLantern") then
		inst.CastShadow = false
		inst.Reflectance = 0
		if inst.Material == Enum.Material.Neon then
			inst.Material = Enum.Material.SmoothPlastic
		end
	end
end

local function watchBackgroundFolder(bg: Instance)
	for _, d in ipairs(bg:GetDescendants()) do
		scrubBackgroundInstance(d)
	end
	bg.DescendantAdded:Connect(scrubBackgroundInstance)
end

local function watchActiveTrack(track: Instance)
	for _, d in ipairs(track:GetDescendants()) do
		scrubOutlineOnly(d)
	end
	track.DescendantAdded:Connect(scrubOutlineOnly)
	local bg = track:FindFirstChild("Background")
	if bg then
		watchBackgroundFolder(bg)
	end
	track.ChildAdded:Connect(function(child)
		if child.Name == "Background" then
			watchBackgroundFolder(child)
		end
	end)
end

local existingTrack = workspace:FindFirstChild("ActiveTrack")
if existingTrack then
	watchActiveTrack(existingTrack)
end
workspace.ChildAdded:Connect(function(child)
	if child.Name == "ActiveTrack" then
		watchActiveTrack(child)
	end
end)

------------------------------------------------------------------------
-- Burst particle & shockwave helpers
------------------------------------------------------------------------
local function burstAt(pos: Vector3, preset: string, color: Color3, count: number, overrides: { [string]: any }?)
	local att = Instance.new("Attachment")
	att.WorldPosition = pos
	att.Parent = workspace.Terrain
	local o = overrides or {}
	o.Rate = 0
	local e = CosmeticBuilder.Emitter(preset, color, att, o)
	e:Emit(count)
	Debris:AddItem(att, 1.4)
end

local function getWireColor(): Color3
	local raw = (LocalPlayer:GetAttribute("WireSkin") :: string?) or "wire_classic_rope"
	local skinId = CosmeticsData.ResolveId(raw) or "wire_classic_rope"
	local def = CosmeticsData.ById[skinId]
	if def and def.Colors and def.Colors[1] then
		return def.Colors[1]
	end
	return Color3.fromRGB(255, 214, 96)
end

local function spawnShockwave(pos: Vector3, color: Color3, maxRadius: number)
	local ring = Instance.new("Part")
	ring.Name = "Shockwave"
	ring.Shape = Enum.PartType.Cylinder
	ring.Size = Vector3.new(0.4, 2, 2)
	ring.CFrame = CFrame.new(pos) * CFrame.Angles(0, math.rad(90), 0)
	ring.Color = color
	ring.Material = Enum.Material.Neon
	ring.Transparency = 0.25
	ring.Anchored = true
	ring.CanCollide = false
	ring.CanQuery = false
	ring.CanTouch = false
	ring.CastShadow = false
	ring.Parent = fxFolder

	local tw = TweenService:Create(ring, TweenInfo.new(0.32, Enum.EasingStyle.Quart, Enum.EasingDirection.Out), {
		Size = Vector3.new(0.15, maxRadius * 2, maxRadius * 2),
		Transparency = 1,
	})
	tw:Play()
	Debris:AddItem(ring, 0.36)
end

local function spawnAfterimages(count: number, color: Color3)
	task.spawn(function()
		for i = 1, count do
			local char = LocalPlayer.Character
			if not char or not char.Parent then
				break
			end
			local ghost = Instance.new("Model")
			ghost.Name = "Afterimage"
			ghost.Parent = fxFolder
			for _, p in ipairs(char:GetChildren()) do
				if p:IsA("BasePart") and p.Name ~= "HumanoidRootPart" and p.Transparency < 0.9 then
					local clone = Instance.new("Part")
					clone.Size = p.Size
					clone.CFrame = p.CFrame
					clone.Color = color
					clone.Material = Enum.Material.SmoothPlastic
					clone.Reflectance = 0
					clone.Transparency = math.clamp(0.66 + (i - 1) * 0.05, 0.65, 0.85)
					clone.Anchored = true
					clone.CanCollide = false
					clone.CanQuery = false
					clone.CanTouch = false
					clone.CastShadow = false
					clone.Parent = ghost
					TweenService:Create(clone, TweenInfo.new(0.28, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
						Transparency = 1,
						Size = p.Size * 0.9,
					}):Play()
				end
			end
			Debris:AddItem(ghost, 0.32)
			task.wait(0.065)
		end
	end)
end

-- ★ 허공 와이어 발사 실패 연출 (짧게 뻗었다가 빗나가며 되돌아옴!)
local function playWireMissAnimation(originAtt: Attachment?, missPos: Vector3)
	if not originAtt or not originAtt.Parent then
		return
	end
	local raw = (LocalPlayer:GetAttribute("WireSkin") :: string?) or "wire_classic_rope"
	local skinId = CosmeticsData.ResolveId(raw) or "wire_classic_rope"
	local def = CosmeticsData.ById[skinId] or CosmeticsData.ById["wire_classic_rope"]

	local tipAtt = Instance.new("Attachment")
	tipAtt.Name = "WireMissTip"
	tipAtt.WorldPosition = originAtt.WorldPosition
	tipAtt.Parent = workspace.Terrain

	local handle = CosmeticBuilder.CreateWire(def, originAtt, tipAtt, fxFolder)
	local dur = Config.Wire.MissDuration or 0.22
	local half = dur * 0.48
	local t0 = os.clock()

	task.spawn(function()
		while tipAtt.Parent and originAtt.Parent do
			local dt = os.clock() - t0
			if dt >= dur then
				break
			end
			local originPos = originAtt.WorldPosition
			if dt < half then
				local a = dt / half
				tipAtt.WorldPosition = originPos:Lerp(missPos, a)
			else
				local a = (dt - half) / math.max(dur - half, 0.05)
				local droop = missPos + Vector3.new(0, -3.5 * a, 0)
				tipAtt.WorldPosition = droop:Lerp(originPos, a)
			end
			handle.Update(0.016)
			RunService.RenderStepped:Wait()
		end
		handle.Destroy()
		tipAtt:Destroy()
	end)

	-- 빗나간 끝에 약한 먼지/연기 퍼프
	task.delay(half * 0.9, function()
		burstAt(missPos, "sparkle", Color3.fromRGB(186, 194, 214), 6, {
			Speed = NumberRange.new(2, 6),
			Size = NumberSequence.new(0.35, 0),
			Lifetime = NumberRange.new(0.18, 0.32),
		})
	end)
end

ClientBus.On("WireMissed", function(originAtt: Attachment?, missPos: Vector3)
	playWireMissAnimation(originAtt, missPos)
end)

ClientBus.On("Footstep", function(footPos: Vector3, _speedRatio: number?)
	burstAt(footPos, "smoke", Color3.fromRGB(205, 198, 186), 3, {
		Color = ColorSequence.new(Color3.fromRGB(208, 202, 190), Color3.fromRGB(132, 128, 122)),
		LightEmission = 0,
		LightInfluence = 0.4,
		Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.18),
			NumberSequenceKeypoint.new(1, 0.48),
		}),
		Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.56),
			NumberSequenceKeypoint.new(1, 1),
		}),
		Speed = NumberRange.new(1.5, 4),
		Drag = 6,
		Lifetime = NumberRange.new(0.16, 0.28),
		Acceleration = Vector3.new(-4, 2, 0),
	})
	UIKit.PlaySound(Config.Sounds.Land, 0.09, 1.62 + math.random() * 0.24)
end)

ClientBus.On("Jumped", function(pos: Vector3)
	local footPos = pos - Vector3.new(0, 2.4, 0)
	burstAt(footPos, "smoke", Color3.fromRGB(205, 198, 186), 5, {
		Color = ColorSequence.new(Color3.fromRGB(212, 206, 196), Color3.fromRGB(136, 132, 126)),
		LightEmission = 0,
		LightInfluence = 0.4,
		Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.24),
			NumberSequenceKeypoint.new(1, 0.68),
		}),
		Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.5),
			NumberSequenceKeypoint.new(1, 1),
		}),
		Speed = NumberRange.new(2, 5.5),
		Drag = 5,
		Lifetime = NumberRange.new(0.2, 0.36),
		Acceleration = Vector3.new(-3, 2, 0),
	})
	burstAt(pos - Vector3.new(0, 2.2, 0), "sparkle", Color3.fromRGB(230, 236, 250), 8, {
		Speed = NumberRange.new(4, 9),
		Size = NumberSequence.new(0.36, 0),
		Lifetime = NumberRange.new(0.22, 0.38),
	})
end)

ClientBus.On("FellOff", function()
	UIKit.PlaySound(Config.Sounds.Fall, 0.36, 1.04)
	ClientBus.Fire("CameraShake", 0.4)
end)

ClientBus.On("Landed", function(impact: number, pos: Vector3)
	local footPos = pos - Vector3.new(0, 2.6, 0)
	local puffCount = math.clamp(math.floor(impact / 5) + 4, 6, 12)
	burstAt(footPos, "smoke", Color3.fromRGB(205, 198, 186), puffCount, {
		Color = ColorSequence.new(Color3.fromRGB(208, 202, 190), Color3.fromRGB(132, 128, 122)),
		LightEmission = 0,
		LightInfluence = 0.4,
		Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.28),
			NumberSequenceKeypoint.new(0.45, 0.56),
			NumberSequenceKeypoint.new(1, 0.85),
		}),
		Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.46),
			NumberSequenceKeypoint.new(1, 1),
		}),
		Speed = NumberRange.new(2, 6),
		Drag = 5,
		Lifetime = NumberRange.new(0.22, 0.42),
		Acceleration = Vector3.new(-2, 2.5, 0),
	})
	burstAt(footPos, "sparkle", Color3.fromRGB(218, 212, 198), math.clamp(math.floor(impact / 8) + 3, 4, 8), {
		LightEmission = 0.15,
		Speed = NumberRange.new(3, 8),
		Size = NumberSequence.new(0.18, 0),
		Lifetime = NumberRange.new(0.18, 0.32),
		Acceleration = Vector3.new(0, -14, 0),
	})
end)

ClientBus.On("WireAttached", function(anchorPos: Vector3)
	burstAt(anchorPos, "spark", Color3.fromRGB(255, 226, 128), 14, {
		Size = NumberSequence.new(0.24, 0),
		Speed = NumberRange.new(8, 18),
		Drag = 7,
		Lifetime = NumberRange.new(0.14, 0.28),
	})
	burstAt(anchorPos, "sparkle", Color3.fromRGB(255, 250, 224), 6, {
		Size = NumberSequence.new(0.22, 0),
		Speed = NumberRange.new(3, 8),
		Lifetime = NumberRange.new(0.10, 0.20),
	})
end)

ClientBus.On("SweetSpotReady", function(anchorPos: Vector3)
	local gold = Color3.fromRGB(255, 228, 96)
	spawnShockwave(anchorPos, gold, 8)
	burstAt(anchorPos, "star", gold, 14, {
		Speed = NumberRange.new(6, 14),
		Size = NumberSequence.new(0.68, 0),
		Lifetime = NumberRange.new(0.25, 0.45),
	})
end)

------------------------------------------------------------------------
-- 화면 가장자리 반투명 스피드라인 (바람 선 — 중앙 75% 시야 확보, HUDController 무수정)
------------------------------------------------------------------------
type EdgeSpeedLine = {
	Frame: Frame,
	Edge: number, -- 1=좌, 2=우, 3=상, 4=하
	BasePos: number,
	BaseLen: number,
	Thickness: number,
	Speed: number,
	Phase: number,
	Drift: number,
}
local speedLineBoostPulse = 0
local speedLinesGui = Instance.new("ScreenGui")
speedLinesGui.Name = "WireSpeedLines"
speedLinesGui.DisplayOrder = 1
speedLinesGui.IgnoreGuiInset = true
speedLinesGui.ResetOnSpawn = false
speedLinesGui.Enabled = false
speedLinesGui.Parent = LocalPlayer:WaitForChild("PlayerGui")

local speedLinesLayer = Instance.new("Frame")
speedLinesLayer.Name = "SpeedLinesLayer"
speedLinesLayer.BackgroundTransparency = 1
speedLinesLayer.Size = UDim2.fromScale(1, 1)
speedLinesLayer.Parent = speedLinesGui

local edgeSpeedLines: { EdgeSpeedLine } = {}
do
	local slCfg = Config.SpeedLines
	local count = (slCfg and slCfg.LineCount) or 26
	for i = 1, count do
		local edge = ((i - 1) % 4) + 1
		local frame = Instance.new("Frame")
		frame.Name = "SpeedLine_" .. i
		frame.BorderSizePixel = 0
		frame.BackgroundColor3 = (i % 3 == 0) and Color3.fromRGB(220, 238, 255) or Color3.fromRGB(244, 248, 255)
		frame.BackgroundTransparency = 1

		local grad = Instance.new("UIGradient")
		if edge == 1 then
			-- 좌측 가장자리: 왼쪽 불투명 -> 중앙 투명
			frame.AnchorPoint = Vector2.new(0, 0.5)
			grad.Rotation = 0
			grad.Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 0.12),
				NumberSequenceKeypoint.new(0.65, 0.52),
				NumberSequenceKeypoint.new(1, 1),
			})
		elseif edge == 2 then
			-- 우측 가장자리: 오른쪽 불투명 -> 중앙 투명
			frame.AnchorPoint = Vector2.new(1, 0.5)
			grad.Rotation = 180
			grad.Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 0.12),
				NumberSequenceKeypoint.new(0.65, 0.52),
				NumberSequenceKeypoint.new(1, 1),
			})
		elseif edge == 3 then
			-- 상단 가장자리: 위쪽 불투명 -> 아래쪽 투명
			frame.AnchorPoint = Vector2.new(0.5, 0)
			grad.Rotation = 90
			grad.Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 0.18),
				NumberSequenceKeypoint.new(0.65, 0.58),
				NumberSequenceKeypoint.new(1, 1),
			})
		else
			-- 하단 가장자리: 아래쪽 불투명 -> 위쪽 투명
			frame.AnchorPoint = Vector2.new(0.5, 1)
			grad.Rotation = 270
			grad.Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 0.18),
				NumberSequenceKeypoint.new(0.65, 0.58),
				NumberSequenceKeypoint.new(1, 1),
			})
		end
		grad.Parent = frame
		frame.Parent = speedLinesLayer

		local baseLen = (edge <= 2) and (0.075 + math.random() * 0.055) or (0.055 + math.random() * 0.045)
		local thickness = (i % 3 == 0) and 3 or 2
		table.insert(edgeSpeedLines, {
			Frame = frame,
			Edge = edge,
			BasePos = 0.04 + math.random() * 0.92,
			BaseLen = baseLen,
			Thickness = thickness,
			Speed = 2.4 + math.random() * 2.8,
			Phase = math.random() * math.pi * 2,
			Drift = math.random(),
		})
	end
end

ClientBus.On("WireReleased", function(pos: Vector3, isPerfect: boolean?, chain: number?)
	speedLineBoostPulse = isPerfect and 1.0 or 0.78
	local col = isPerfect and Color3.fromRGB(255, 220, 96) or getWireColor()
	spawnShockwave(pos, col, isPerfect and 9.5 or 5.5)
	if isPerfect then
		spawnShockwave(pos, Color3.fromRGB(112, 232, 198), 12.5)
	end
	burstAt(pos, isPerfect and "star" or "spark", col, isPerfect and 24 or 14, {
		Speed = NumberRange.new(8, isPerfect and 22 or 15),
		Size = NumberSequence.new(isPerfect and 0.8 or 0.48, 0),
		Lifetime = NumberRange.new(0.25, isPerfect and 0.5 or 0.38),
	})
	spawnAfterimages(isPerfect and math.min(3 + (chain or 1), 5) or 2, isPerfect and Color3.fromRGB(255, 226, 120) or col)
end)

ClientBus.On("BoostRing", function(pos: Vector3)
	spawnShockwave(pos, Color3.fromRGB(255, 218, 86), 12)
	burstAt(pos, "star", Color3.fromRGB(255, 218, 86), 24, {
		Speed = NumberRange.new(8, 20),
		Size = NumberSequence.new(0.85, 0),
		Lifetime = NumberRange.new(0.35, 0.7),
	})
	spawnAfterimages(4, Color3.fromRGB(255, 218, 86))
end)

ClientBus.On("Stumbled", function(pos: Vector3)
	burstAt(pos, "spark", Color3.fromRGB(228, 66, 60), 18, {
		Speed = NumberRange.new(8, 18),
		Lifetime = NumberRange.new(0.25, 0.45),
	})
end)

------------------------------------------------------------------------
-- 유효 와이어 지점 타겟 표시 (전방 사거리 내 처마 끝에만 뜨는 작고 깔끔한 원형 마커)
------------------------------------------------------------------------
local reticleGui = Instance.new("BillboardGui")
reticleGui.Name = "WireReticle"
reticleGui.Size = UDim2.fromOffset(36, 36)
reticleGui.AlwaysOnTop = true
reticleGui.Enabled = false
reticleGui.Parent = LocalPlayer:WaitForChild("PlayerGui")

local reticleRing = Instance.new("Frame")
reticleRing.BackgroundTransparency = 1
reticleRing.AnchorPoint = Vector2.new(0.5, 0.5)
reticleRing.Position = UDim2.fromScale(0.5, 0.5)
reticleRing.Size = UDim2.fromScale(0.84, 0.84)
reticleRing.Parent = reticleGui
UIKit.Round(reticleRing)
local reticleStroke = UIKit.Stroke(reticleRing, Color3.fromRGB(246, 248, 255), 2.4)

local reticleDot = Instance.new("Frame")
reticleDot.BackgroundColor3 = Color3.fromRGB(255, 226, 128)
reticleDot.BorderSizePixel = 0
reticleDot.AnchorPoint = Vector2.new(0.5, 0.5)
reticleDot.Position = UDim2.fromScale(0.5, 0.5)
reticleDot.Size = UDim2.fromScale(0.24, 0.24)
reticleDot.Parent = reticleGui
UIKit.Round(reticleDot)

------------------------------------------------------------------------
-- 전통 입체 3D 코인 (ReplicatedStorage.CoinTemplates에서 로드) + 금가루 파티클
------------------------------------------------------------------------
local coinsFolder = Instance.new("Folder")
coinsFolder.Name = "ClientCoins"
coinsFolder.Parent = fxFolder

type CoinEntry = {
	Id: number,
	Kind: string,
	Model: Model,
	Core: BasePart,
	HomePos: Vector3,
	Collected: boolean,
	Magnetized: boolean,
}

local activeCoins: { CoinEntry } = {}
local localCombo = 0
local localLastCoinTime = 0

local function clearCoins()
	coinsFolder:ClearAllChildren()
	table.clear(activeCoins)
	localCombo = 0
end

local function spawnCoins(coinList: { any })
	clearCoins()
	for id, raw in ipairs(coinList) do
		local pos: Vector3 = typeof(raw) == "Vector3" and raw or raw.Pos
		local kind: string = typeof(raw) == "table" and (raw.Kind or "Normal") or "Normal"
		if typeof(pos) == "Vector3" then
			local model, core = CoinBuilder.Clone(kind, pos, coinsFolder)
			model.Name = kind .. "Coin_" .. tostring(id)
			table.insert(activeCoins, {
				Id = id,
				Kind = kind,
				Model = model,
				Core = core,
				HomePos = pos,
				Collected = false,
				Magnetized = false,
			})
		end
	end
end

local function collectCoin(entry: CoinEntry)
	if entry.Collected then
		return
	end
	entry.Collected = true
	local pos = entry.Core.Position
	local kind = entry.Kind
	entry.Model:Destroy()

	local now = os.clock()
	if now - localLastCoinTime <= Config.Rewards.ComboWindow then
		localCombo += 1
	else
		localCombo = 1
	end
	localLastCoinTime = now

	local comboStep = (localCombo - 1) * 0.04
	if kind == "Bonus" then
		-- 용문양 은화: 작고 깔끔한 은빛/비취 반짝임
		local pitch = math.min(1.06 + comboStep, 1.5)
		UIKit.PlaySound(Config.Sounds.Coin, 0.5, pitch)
		burstAt(pos, "sparkle", Color3.fromRGB(168, 236, 206), 12, {
			Speed = NumberRange.new(4, 10),
			Size = NumberSequence.new(0.28, 0),
			Lifetime = NumberRange.new(0.24, 0.44),
			Acceleration = Vector3.new(0, -10, 0),
		})
	elseif kind == "Boost" then
		-- 비취·루비 보석 결정: 작고 깔끔한 금빛/옥빛 반짝임 (급가속 없음)
		local pitch = math.min(1.10 + comboStep, 1.5)
		UIKit.PlaySound(Config.Sounds.Go, 0.48, pitch)
		burstAt(pos, "sparkle", Color3.fromRGB(142, 238, 202), 14, {
			Speed = NumberRange.new(4, 11),
			Size = NumberSequence.new(0.3, 0),
			Lifetime = NumberRange.new(0.26, 0.48),
			Acceleration = Vector3.new(0, -10, 0),
		})
		burstAt(pos, "sparkle", Color3.fromRGB(255, 224, 128), 8, {
			Speed = NumberRange.new(3, 9),
			Size = NumberSequence.new(0.24, 0),
			Lifetime = NumberRange.new(0.22, 0.42),
			Acceleration = Vector3.new(0, -10, 0),
		})
	else
		-- 일반 엽전: 작고 깔끔한 금빛 반짝임
		local pitch = math.min(1.0 + comboStep, 1.5)
		UIKit.PlaySound(Config.Sounds.Coin, 0.42, pitch)
		burstAt(pos, "sparkle", Color3.fromRGB(255, 220, 112), 10, {
			Speed = NumberRange.new(3, 8),
			Size = NumberSequence.new(0.24, 0),
			Lifetime = NumberRange.new(0.22, 0.4),
			Acceleration = Vector3.new(0, -10, 0),
		})
	end

	Remotes.CoinCollect:FireServer(entry.Id)
	ClientBus.Fire("CoinCollected", localCombo, pos, kind)
end

Remotes.MatchState.OnClientEvent:Connect(function(payload)
	if type(payload) ~= "table" then
		return
	end
	ClientBus.State.Phase = payload.Phase or "Lobby"
	ClientBus.State.Theme = payload.ThemeId or "Lobby"
	ClientBus.State.TrackStartX = payload.StartX or 0
	ClientBus.State.TrackFinishX = payload.FinishX or Config.Track.LengthStuds

	if payload.Phase == "Lobby" then
		applyTheme("Lobby")
		clearCoins()
	elseif payload.Phase == "Ready" then
		applyTheme(payload.ThemeId or "OrientalNight")
		if payload.Coins then
			spawnCoins(payload.Coins)
		else
			clearCoins()
		end
	else
		applyTheme(payload.ThemeId or "OrientalNight")
		if payload.Coins then
			spawnCoins(payload.Coins)
		end
	end
end)

------------------------------------------------------------------------
-- Other Players' Wire Replication
------------------------------------------------------------------------
type RemoteWire = {
	Handle: any,
	OriginAtt: Attachment,
	TargetAtt: Attachment,
}
local remoteWires: { [Player]: RemoteWire } = {}

local function clearRemoteWire(player: Player)
	local rw = remoteWires[player]
	if not rw then
		return
	end
	rw.Handle.Destroy()
	rw.OriginAtt:Destroy()
	rw.TargetAtt:Destroy()
	remoteWires[player] = nil
end

Remotes.WireAction.OnClientEvent:Connect(function(player: Player, action: string, anchorPos: Vector3?, skinId: string?)
	if player == LocalPlayer then
		return
	end
	if action == "Detach" then
		clearRemoteWire(player)
		return
	end
	if action == "Attach" and typeof(anchorPos) == "Vector3" then
		clearRemoteWire(player)
		local char = player.Character
		local hand = char and ((char:FindFirstChild("RightHand") or char:FindFirstChild("Right Arm") or char:FindFirstChild("HumanoidRootPart")) :: BasePart?)
		if not hand then
			return
		end
		local originAtt = Instance.new("Attachment")
		originAtt.Name = "RemoteWireOrigin"
		originAtt.Parent = hand

		local targetAtt = Instance.new("Attachment")
		targetAtt.Name = "RemoteWireTarget"
		targetAtt.WorldPosition = anchorPos
		targetAtt.Parent = workspace.Terrain

		local resolvedWire = CosmeticsData.ResolveId(skinId) or "wire_classic_rope"
		local def = CosmeticsData.ById[resolvedWire] or CosmeticsData.ById["wire_classic_rope"]
		local handle = CosmeticBuilder.CreateWire(def, originAtt, targetAtt, fxFolder)
		handle.Flash()
		remoteWires[player] = {
			Handle = handle,
			OriginAtt = originAtt,
			TargetAtt = targetAtt,
		}
	end
end)

Players.PlayerRemoving:Connect(clearRemoteWire)

------------------------------------------------------------------------
-- Lobby Celebration Fireworks (전통 오방색 불꽃놀이)
------------------------------------------------------------------------
local FIREWORK_COLORS = {
	Color3.fromRGB(255, 214, 72),
	Color3.fromRGB(228, 66, 58),
	Color3.fromRGB(82, 224, 178),
	Color3.fromRGB(255, 168, 84),
	Color3.fromRGB(255, 246, 220),
}

local function launchFireworks()
	local points = CollectionService:GetTagged("FireworkPoint")
	if #points == 0 then
		return
	end
	task.spawn(function()
		for i = 1, 14 do
			local pt = points[((i - 1) % #points) + 1]
			if pt:IsA("BasePart") and pt.Parent then
				local col = FIREWORK_COLORS[((i - 1) % #FIREWORK_COLORS) + 1]
				local rocket = Instance.new("Part")
				rocket.Shape = Enum.PartType.Ball
				rocket.Size = Vector3.new(1.2, 1.2, 1.2)
				rocket.Color = col
				rocket.Material = Enum.Material.Neon
				rocket.Anchored = true
				rocket.CanCollide = false
				rocket.Position = pt.Position
				rocket.Parent = fxFolder

				local trail = CosmeticBuilder.Emitter("spark", col, rocket, { Rate = 45, Speed = NumberRange.new(1, 3) })
				local peak = pt.Position + Vector3.new(math.random(-14, 14), math.random(44, 68), math.random(-14, 14))
				local tw = TweenService:Create(rocket, TweenInfo.new(0.85, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Position = peak })
				tw:Play()
				tw.Completed:Connect(function()
					trail.Enabled = false
					rocket.Transparency = 1
					burstAt(peak, "star", col, 48, {
						Speed = NumberRange.new(16, 36),
						Size = NumberSequence.new(1.1, 0),
						Lifetime = NumberRange.new(0.8, 1.5),
						Acceleration = Vector3.new(0, -14, 0),
						Drag = 1.5,
					})
					UIKit.PlaySound(Config.Sounds.Go, 0.25, 0.7 + math.random() * 0.5)
					Debris:AddItem(rocket, 1.2)
				end)
			end
			task.wait(0.28)
		end
	end)
end

Remotes.Announce.OnClientEvent:Connect(function(data)
	if type(data) == "table" and data.Fireworks then
		launchFireworks()
	end
end)

-- 완주(클리어) 축하 금빛 폭죽 & 충격파 연출
local function launchFinishCelebration(origin: Vector3)
	task.spawn(function()
		local cols = {
			Color3.fromRGB(255, 224, 96),
			Color3.fromRGB(238, 72, 62),
			Color3.fromRGB(92, 240, 194),
			Color3.fromRGB(255, 248, 224),
		}
		for i = 1, 8 do
			local burstPos = origin + Vector3.new(math.random(-20, 20), math.random(18, 36), math.random(-12, 12))
			local col = cols[((i - 1) % #cols) + 1]
			spawnShockwave(burstPos, col, 14)
			burstAt(burstPos, "star", col, 42, {
				Speed = NumberRange.new(14, 32),
				Size = NumberSequence.new(1.05, 0),
				Lifetime = NumberRange.new(0.7, 1.3),
				Acceleration = Vector3.new(0, -14, 0),
				Drag = 1.4,
			})
			UIKit.PlaySound(Config.Sounds.Go, 0.35, 1.1 + (i % 3) * 0.14)
			task.wait(0.24)
		end
	end)
end

Remotes.RaceEvent.OnClientEvent:Connect(function(msg)
	if type(msg) == "table" and msg.Kind == "PlayerFinished" and msg.UserId == LocalPlayer.UserId then
		local char = LocalPlayer.Character
		local root = char and (char:FindFirstChild("HumanoidRootPart") :: BasePart?)
		local center = root and root.Position or Vector3.new(ClientBus.State.TrackFinishX or 0, 12, 0)
		launchFinishCelebration(center)
	end
end)

------------------------------------------------------------------------
-- ProximityPrompt bridge (Lobby NPCs / Shrine / Mirror -> UI modals)
------------------------------------------------------------------------
ProximityPromptService.PromptTriggered:Connect(function(prompt, player)
	if player ~= LocalPlayer then
		return
	end
	local panel = prompt:GetAttribute("OpenPanel")
	if type(panel) == "string" then
		ClientBus.Fire("OpenPanel", panel)
	end
end)

------------------------------------------------------------------------
-- Main RenderStepped loop (60 fps VFX & coins)
------------------------------------------------------------------------
local elapsed = 0
local floatyHomes: { [BasePart]: Vector3 } = {}
local lanternHomes: { [Instance]: CFrame } = {}
local lanternWake: { [Instance]: number } = {}
local parallaxHomes: { [Instance]: CFrame } = {}

RunService.RenderStepped:Connect(function(dt: number)
	dt = math.min(dt, 0.05)
	elapsed += dt

	local myState = LocalPlayer:GetAttribute("State") or States.Lobby
	local camera = workspace.CurrentCamera
	if camera then
		local camPos = camera.CFrame.Position
		-- 밤하늘 깔끔한 단일 보름달 + 은은히 흐르는 구름
		local moonPos = Vector3.new(camPos.X + 245, math.max(camPos.Y * 0.24 + 148, 102), -880)
		moonPart.Position = moonPos
		for _, cl in ipairs(skyClouds) do
			local drift = ((elapsed * cl.Speed) % 520) - 260
			cl.Part.Position = Vector3.new(camPos.X + cl.OffsetX + drift, math.max(camPos.Y * 0.2 + cl.OffsetY, 62), cl.Z)
		end
		ambientCarrier.Position = camPos + Vector3.new(18, 14, -22)

		-- 3겹 패럴랙스 배경 스크롤 (멀수록 더 천천히 따라옴)
		for _, inst in ipairs(CollectionService:GetTagged("ParallaxLayer")) do
			if inst:IsA("Model") and inst.Parent then
				local baseCF = parallaxHomes[inst]
				if not baseCF then
					baseCF = inst:GetPivot()
					parallaxHomes[inst] = baseCF
				end
				local factor = (inst:GetAttribute("ParallaxFactor") :: number?) or 0.5
				local shiftX = (myState == States.Lobby) and 0 or (camPos.X * factor)
				local shiftY = (myState == States.Lobby) and 0 or ((camPos.Y - 6) * factor * 0.14)
				inst:PivotTo(baseCF + Vector3.new(shiftX, shiftY, 0))
			else
				parallaxHomes[inst] = nil
			end
		end
	end

	-- 유효 와이어 지점(누각 처마 / 지붕 처마 끝) 타겟 표시 및 절제된 등불 반응
	local targetAnchor = ClientBus.State.TargetAnchor
	local localChar = LocalPlayer.Character
	local localRoot = localChar and (localChar:FindFirstChild("HumanoidRootPart") :: BasePart?)

	if myState == States.Racing and localRoot then
		local pPos = localRoot.Position
		local maxR = Config.Wire.MaxRange
		local targetPos = (targetAnchor and targetAnchor.Parent) and targetAnchor.Position or nil

		for _, inst in ipairs(CollectionService:GetTagged("AnchorLight")) do
			if inst:IsA("PointLight") and inst.Parent then
				local aPos = inst:GetAttribute("AnchorPos")
				if typeof(aPos) == "Vector3" then
					local d = (pPos - aPos).Magnitude
					local baseB = (inst:GetAttribute("BaseBrightness") :: number?) or 0.36
					if d <= maxR then
						local prox = 1 - (d / maxR)
						local locked = targetPos ~= nil and (aPos - targetPos).Magnitude < 1.5
						inst.Brightness = baseB + prox * 0.25 + (locked and 0.2 or 0)
						inst.Range = 9 + prox * 3
					else
						inst.Brightness = baseB
						inst.Range = 8
					end
				end
			end
		end

		for _, inst in ipairs(CollectionService:GetTagged("AnchorGlow")) do
			if inst:IsA("BasePart") and inst.Parent then
				local aPos = inst:GetAttribute("AnchorPos")
				local baseCol = inst:GetAttribute("BaseColor")
				if typeof(aPos) == "Vector3" and typeof(baseCol) == "Color3" and math.abs(aPos.X - pPos.X) < maxR + 40 then
					local d = (pPos - aPos).Magnitude
					if d <= maxR then
						local prox = 1 - (d / maxR)
						local locked = targetPos ~= nil and (aPos - targetPos).Magnitude < 1.5
						local hot = locked and (0.28 + math.sin(elapsed * 14) * 0.08) or (prox * 0.14)
						inst.Color = baseCol:Lerp(Color3.fromRGB(240, 232, 212), math.clamp(hot, 0, 0.38))
					else
						inst.Color = baseCol
					end
				end
			end
		end
	end

	local adornee: BasePart? = nil
	if myState == States.Racing and targetAnchor and targetAnchor.Parent then
		adornee = targetAnchor
	end

	if adornee then
		reticleGui.Adornee = adornee
		reticleGui.Enabled = true
		local inSweet = ClientBus.State.InSweetSpot
		local charge = ClientBus.State.SwingCharge or 0
		local pulse = 1 + math.sin(elapsed * (inSweet and 18 or 9)) * (inSweet and 0.10 or 0.06)
		reticleRing.Size = UDim2.fromScale((0.78 + charge * 0.10) * pulse, (0.78 + charge * 0.10) * pulse)
		if ClientBus.State.Swinging then
			if inSweet then
				reticleStroke.Color = Color3.fromRGB(255, 232, 132)
				reticleStroke.Transparency = 0.05
				reticleDot.BackgroundColor3 = Color3.fromRGB(255, 248, 214)
				reticleDot.BackgroundTransparency = 0.05
			else
				reticleStroke.Color = Color3.fromRGB(224, 234, 248)
				reticleStroke.Transparency = 0.42
				reticleDot.BackgroundColor3 = Color3.fromRGB(238, 244, 255)
				reticleDot.BackgroundTransparency = 0.35
			end
		else
			reticleStroke.Color = Color3.fromRGB(246, 248, 255)
			reticleStroke.Transparency = 0.12
			reticleDot.BackgroundColor3 = Color3.fromRGB(255, 226, 128)
			reticleDot.BackgroundTransparency = 0.08
		end
	else
		reticleGui.Enabled = false
	end

	-- 전통 3D 코인 천천히 회전 + 위아래 둥실거림 + 자석 흡수
	if #activeCoins > 0 then
		local char = LocalPlayer.Character
		local root = char and (char:FindFirstChild("HumanoidRootPart") :: BasePart?)
		local racing = myState == States.Racing and root ~= nil
		local animateNearby = (myState == States.Racing or myState == States.Ready) and root ~= nil
		local hasMagnet = LocalPlayer:GetAttribute("Pass_CoinMagnet") == true
		local pullRadius = hasMagnet and Config.Coin.MagnetRadius or 0
		local pickupR = Config.Coin.PickupRadius
		local spinCF = CFrame.Angles(0, elapsed * Config.Coin.SpinSpeed, 0)

		for _, entry in ipairs(activeCoins) do
			if not entry.Collected and entry.Model.Parent then
				if racing and root then
					local rootPos = root.Position
					local curPos = entry.Core.Position
					local dist = (rootPos - curPos).Magnitude

					if dist <= pickupR then
						collectCoin(entry)
						continue
					elseif hasMagnet and (entry.Magnetized or dist <= pullRadius) then
						entry.Magnetized = true
						local newPos = curPos:Lerp(rootPos, math.clamp(dt * 14, 0.15, 0.85))
						entry.Model:PivotTo(CFrame.new(newPos) * spinCF)
						if (rootPos - newPos).Magnitude <= pickupR then
							collectCoin(entry)
						end
						continue
					end
				end

				if animateNearby and root then
					if math.abs(entry.HomePos.X - root.Position.X) < 160 then
						local bob = math.sin(elapsed * 3.0 + entry.Id * 0.45) * 0.45
						entry.Model:PivotTo(CFrame.new(entry.HomePos + Vector3.new(0, bob, 0)) * spinCF)
					end
				end
			end
		end
	end

	-- Update remote players' animated wires
	for player, rw in pairs(remoteWires) do
		if not player.Parent or not rw.OriginAtt.Parent then
			clearRemoteWire(player)
		else
			rw.Handle.Update(dt)
		end
	end

	-- AuraOrbit attachments
	for _, inst in ipairs(CollectionService:GetTagged("AuraOrbit")) do
		if inst:IsA("Attachment") and inst.Parent then
			local radius = (inst:GetAttribute("Radius") :: number?) or 2.8
			local speed = (inst:GetAttribute("Speed") :: number?) or 2.4
			local phase = (inst:GetAttribute("Phase") :: number?) or 0
			local height = (inst:GetAttribute("Height") :: number?) or 0
			local tilt = math.rad((inst:GetAttribute("Tilt") :: number?) or 0)
			local bob = (inst:GetAttribute("Bob") :: number?) or 0
			local offset = (inst:GetAttribute("Offset") :: number?) or 0

			local a = elapsed * speed + phase
			local x = math.cos(a) * radius
			local z = math.sin(a) * radius
			local y = height + math.sin(a * 2) * bob * 0.5 + math.sin(a) * math.sin(tilt) * radius + offset
			inst.Position = Vector3.new(y, -x, z)
		end
	end

	-- AuraSpin welds
	for _, inst in ipairs(CollectionService:GetTagged("AuraSpin")) do
		if inst:IsA("Weld") and inst.Parent then
			local base = inst:GetAttribute("BaseC0")
			local speed = (inst:GetAttribute("SpinSpeed") :: number?) or 1.4
			local axis = inst:GetAttribute("SpinAxis")
			if typeof(base) == "CFrame" then
				local bob = math.sin(elapsed * 2.5) * 0.14
				if axis == "Z" then
					inst.C0 = base * CFrame.new(0, bob, 0) * CFrame.Angles(0, 0, elapsed * speed)
				else
					inst.C0 = base * CFrame.new(0, bob, 0) * CFrame.Angles(0, elapsed * speed, 0)
				end
			end
		end
	end

	-- AuraFlicker lights
	for _, inst in ipairs(CollectionService:GetTagged("AuraFlicker")) do
		if inst:IsA("PointLight") and inst.Parent then
			local base = (inst:GetAttribute("BaseBrightness") :: number?) or 2
			inst.Brightness = base * (0.78 + math.sin(elapsed * 23 + inst.Range) * 0.15 + math.cos(elapsed * 37) * 0.12)
		end
	end

	-- AuraRainbow lights
	for _, inst in ipairs(CollectionService:GetTagged("AuraRainbow")) do
		if inst:IsA("PointLight") and inst.Parent then
			inst.Color = Color3.fromHSV((elapsed * 0.28) % 1, 0.72, 1)
		end
	end

	-- Floaty props
	for _, inst in ipairs(CollectionService:GetTagged("Floaty")) do
		if inst:IsA("BasePart") and inst.Parent then
			local home = floatyHomes[inst]
			if not home then
				home = inst.Position
				floatyHomes[inst] = home
			end
			inst.CFrame = CFrame.new(home + Vector3.new(0, math.sin(elapsed * 2.4) * 1.1, 0)) * CFrame.Angles(0, elapsed * 0.9, 0)
		end
	end

	-- 밤하늘 풍등 상승 모션
	local camX = camera and camera.CFrame.Position.X or 0
	for _, inst in ipairs(CollectionService:GetTagged("SkyLantern")) do
		if inst:IsA("BasePart") and inst.Parent and math.abs(inst.Position.X - camX) < 340 then
			local p = (inst:GetAttribute("Phase") :: number?) or 0
			inst.Position += Vector3.new(math.sin(elapsed * 0.7 + p) * dt * 1.2, dt * 1.6, 0)
			if inst.Position.Y > 145 then
				inst.Position = Vector3.new(inst.Position.X, 18, inst.Position.Z)
			end
		end
	end

	-- 질주 바람줄기 애니메이션 (달리는 중에만 은은하게 표시)
	local runSpeed = ClientBus.State.Speed or 0
	local runRatio = math.clamp(ClientBus.State.SpeedRatio or 0, 0, 1.4)
	if myState == States.Racing and localRoot and runSpeed > 18 then
		local rp = localRoot.Position
		local alpha = math.clamp(0.86 - runRatio * 0.14, 0.70, 0.86)
		for _, ws in ipairs(windStreaks) do
			ws.Ox -= ws.Speed * (0.75 + runRatio * 0.65) * dt
			if ws.Ox < -40 then
				ws.Ox = 42 + math.random() * 28
				ws.Oy = -5 + math.random() * 22
				ws.Oz = -10 + math.random() * 22
			end
			ws.Part.Size = Vector3.new(ws.Len * (0.85 + runRatio * 0.45), 0.06, 0.06)
			ws.Part.Transparency = alpha
			ws.Part.Position = Vector3.new(rp.X + ws.Ox, rp.Y + ws.Oy, ws.Oz)
		end
	else
		for _, ws in ipairs(windStreaks) do
			ws.Part.Transparency = 1
		end
	end

	-- 화면 가장자리 반투명 스피드라인(바람 선) 갱신
	local slCfg = Config.SpeedLines
	local slEnabled = not slCfg or slCfg.Enabled ~= false
	local decayRate = (slCfg and slCfg.BoostPulseDecay) or 2.6
	speedLineBoostPulse *= math.exp(-decayRate * dt)
	local startRatio = (slCfg and slCfg.StartRatio) or 0.22
	local maxOpacity = (slCfg and slCfg.MaxOpacity) or 0.42
	local speedIntensity = math.clamp((runRatio - startRatio) / math.max(1 - startRatio, 0.01), 0, 1)
	local intensity = (slEnabled and myState == States.Racing) and math.clamp(math.max(speedIntensity * 0.82, speedLineBoostPulse), 0, 1) or 0

	if intensity > 0.01 then
		speedLinesGui.Enabled = true
		for _, line in ipairs(edgeSpeedLines) do
			local flicker = 0.55 + 0.45 * math.sin(elapsed * (line.Speed * 4.2) + line.Phase)
			local drift = (line.Drift + elapsed * line.Speed * 0.09) % 1
			local pos = 0.04 + ((line.BasePos + drift * 0.14) % 0.92)
			local alpha = math.clamp(intensity * maxOpacity * (0.45 + 0.55 * flicker), 0, maxOpacity)
			line.Frame.BackgroundTransparency = 1 - alpha
			if line.Edge == 1 then
				local len = math.min(line.BaseLen * (0.72 + 0.36 * intensity) * (0.85 + 0.25 * flicker), 0.125)
				line.Frame.Position = UDim2.fromScale(0, pos)
				line.Frame.Size = UDim2.new(len, 0, 0, line.Thickness)
			elseif line.Edge == 2 then
				local len = math.min(line.BaseLen * (0.72 + 0.36 * intensity) * (0.85 + 0.25 * flicker), 0.125)
				line.Frame.Position = UDim2.fromScale(1, pos)
				line.Frame.Size = UDim2.new(len, 0, 0, line.Thickness)
			elseif line.Edge == 3 then
				local len = math.min(line.BaseLen * (0.72 + 0.36 * intensity) * (0.85 + 0.25 * flicker), 0.11)
				line.Frame.Position = UDim2.fromScale(pos, 0)
				line.Frame.Size = UDim2.new(0, line.Thickness, len, 0)
			else
				local len = math.min(line.BaseLen * (0.72 + 0.36 * intensity) * (0.85 + 0.25 * flicker), 0.11)
				line.Frame.Position = UDim2.fromScale(pos, 1)
				line.Frame.Size = UDim2.new(0, line.Thickness, len, 0)
			end
		end
	else
		speedLinesGui.Enabled = false
	end

	-- 처마 청사초롱 밤바람 살랑거림 + 닌자 통과 시 바람 반동
	for _, inst in ipairs(CollectionService:GetTagged("SwayLantern")) do
		if inst:IsA("Model") and inst.Parent then
			local baseCF = lanternHomes[inst]
			if not baseCF then
				baseCF = inst:GetPivot()
				lanternHomes[inst] = baseCF
			end
			local basePos = baseCF.Position
			if math.abs(basePos.X - camX) < 160 then
				local wake = lanternWake[inst] or 0
				if localRoot and myState == States.Racing then
					local dx = localRoot.Position.X - basePos.X
					local dy = localRoot.Position.Y - basePos.Y
					if math.abs(dx) < 8 and math.abs(dy) < 18 then
						wake = math.max(wake, 0.28 + runRatio * 0.16)
					end
				end
				wake *= math.exp(-3.4 * dt)
				lanternWake[inst] = wake
				local phase = (inst:GetAttribute("Phase") :: number?) or 0
				local breeze = math.sin(elapsed * 2.1 + phase) * 0.06
				local gust = math.sin(elapsed * 8.5 + phase) * wake
				inst:PivotTo(baseCF * CFrame.Angles(0, 0, breeze + gust + wake * 0.45))
			end
		else
			lanternHomes[inst] = nil
			lanternWake[inst] = nil
		end
	end
end)

------------------------------------------------------------------------
-- 포즈 복제 풀바디 잔상 (산데비스탄 / 사이버 글리치 / 수묵화 먹물)
------------------------------------------------------------------------
local SANDEVISTAN_COLORS = {
	Color3.fromRGB(48, 240, 255), -- 시안
	Color3.fromRGB(148, 255, 68), -- 라임
	Color3.fromRGB(255, 226, 56), -- 노랑
	Color3.fromRGB(255, 58, 198), -- 마젠타
}
local GLITCH_COLORS = {
	Color3.fromRGB(54, 240, 255),
	Color3.fromRGB(255, 56, 186),
}
local afterimageTimers: { [Player]: number } = {}
local afterimageCycle: { [Player]: number } = {}

local function clonePoseGhost(character: Model, color: Color3, startAlpha: number, fadeDur: number, offset: Vector3)
	local ghost = Instance.new("Model")
	ghost.Name = "PoseAfterimage"
	ghost.Parent = fxFolder
	local clampedAlpha = math.clamp(startAlpha, 0.65, 0.85)
	for _, p in ipairs(character:GetChildren()) do
		if p:IsA("BasePart") and p.Name ~= "HumanoidRootPart" and p.Transparency < 0.9 then
			local clone = Instance.new("Part")
			clone.Size = p.Size
			clone.CFrame = p.CFrame + offset
			clone.Color = color
			clone.Material = Enum.Material.SmoothPlastic
			clone.Reflectance = 0
			clone.Transparency = clampedAlpha
			clone.Anchored = true
			clone.CanCollide = false
			clone.CanQuery = false
			clone.CanTouch = false
			clone.CastShadow = false
			clone.Parent = ghost
			TweenService:Create(clone, TweenInfo.new(fadeDur, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
				Transparency = 1,
			}):Play()
		end
	end
	for _, d in ipairs(ghost:GetDescendants()) do
		scrubOutlineOnly(d)
	end
	Debris:AddItem(ghost, fadeDur + 0.05)
end

RunService.Heartbeat:Connect(function(dt: number)
	for _, plr in ipairs(Players:GetPlayers()) do
		local rawAura = plr:GetAttribute("AuraId")
		local auraId = type(rawAura) == "string" and CosmeticsData.ResolveId(rawAura) or nil
		if auraId == "aura_sandevistan" or auraId == "aura_cyber_glitch" or auraId == "aura_sumi_ink" then
			local char = plr.Character
			local root = char and (char:FindFirstChild("HumanoidRootPart") :: BasePart?)
			if char and root and root.AssemblyLinearVelocity.Magnitude > 8 then
				local acc = (afterimageTimers[plr] or 0) + dt
				if acc >= 0.065 then
					afterimageTimers[plr] = 0
					local idx = (afterimageCycle[plr] or 0) + 1
					afterimageCycle[plr] = idx
					if auraId == "aura_sandevistan" then
						local col = SANDEVISTAN_COLORS[((idx - 1) % #SANDEVISTAN_COLORS) + 1]
						clonePoseGhost(char, col, 0.68, 0.36, Vector3.zero)
					elseif auraId == "aura_cyber_glitch" then
						local col = GLITCH_COLORS[((idx - 1) % #GLITCH_COLORS) + 1]
						local ox = (math.random() * 2 - 1) * 0.28
						local oy = (math.random() * 2 - 1) * 0.28
						clonePoseGhost(char, col, 0.72, 0.26, Vector3.new(ox, oy, 0))
					elseif auraId == "aura_sumi_ink" then
						clonePoseGhost(char, Color3.fromRGB(16, 16, 22), 0.74, 0.34, Vector3.new(-0.08, 0, 0))
					end
				else
					afterimageTimers[plr] = acc
				end
			end
		end
	end
end)

Players.PlayerRemoving:Connect(function(plr)
	afterimageTimers[plr] = nil
	afterimageCycle[plr] = nil
end)
