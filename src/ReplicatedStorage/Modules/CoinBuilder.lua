--[[
	CoinBuilder.lua  (ReplicatedStorage.Modules.CoinBuilder)
	시안(image_3.png) 반영 전통 컨셉 입체 3D 코인 3종 생성 및 로더:
	  1) Normal (황금 엽전): 묵직한 팔각/원형 테두리 + 실제 네모 구멍이 뚫린 입체 놋쇠/황금 엽전
	  2) Bonus  (비취 오라 용문양 은화): 은빛 두툼한 주화 + 황금 중앙 용문양 양각 + 빛나는 비취 오라 링
	  3) Boost  (비취·루비 보석 결정): 황금 연꽃 받침 위 비취색 다면체 메인 결정 + 루비빛 측면 결정

	★ 외부 3D 메시 교체 방법:
	  Roblox Studio에서 ReplicatedStorage.CoinTemplates 폴더 안에
	  `Normal`, `Bonus`, `Boost` 이름으로 원하는 MeshPart나 Model을 넣어두면
	  자동으로 해당 커스텀 3D 모델이 불러와집니다!
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CosmeticBuilder = require(script.Parent.CosmeticBuilder)

local V3 = Vector3.new
local CF = CFrame.new
local RAD = math.rad

local CoinBuilder = {}

local function makePart(props: { [string]: any }, parent: Instance): BasePart
	local p = Instance.new(props.ClassName or "Part") :: any
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	for k, v in pairs(props) do
		if k ~= "ClassName" then
			p[k] = v
		end
	end
	p.Parent = parent
	return p
end

------------------------------------------------------------------------
-- 1) 일반 황금 엽전: 실제 네모 구멍이 뻥 뚫린 두툼한 놋쇠/황금 엽전
------------------------------------------------------------------------
local function buildYeopjeonTemplate(): Model
	local m = Instance.new("Model")
	m.Name = "Normal"

	local core = makePart({
		Name = "Core",
		Size = V3(0.4, 0.4, 0.4),
		CFrame = CF(0, 0, 0),
		Transparency = 1,
	}, m)
	m.PrimaryPart = core

	local brass = Color3.fromRGB(228, 176, 52)
	local brassRim = Color3.fromRGB(255, 220, 96)
	local brassDark = Color3.fromRGB(164, 112, 22)

	-- 가운데 실제 네모 구멍을 둘러싼 두툼한 상·하·좌·우 몸체
	makePart({ Name = "BodyTop", Size = V3(2.08, 0.72, 0.42), CFrame = CF(0, 0.80, 0), Color = brass, Material = Enum.Material.Metal, Reflectance = 0.28 }, m)
	makePart({ Name = "BodyBot", Size = V3(2.08, 0.72, 0.42), CFrame = CF(0, -0.80, 0), Color = brass, Material = Enum.Material.Metal, Reflectance = 0.28 }, m)
	makePart({ Name = "BodyLeft", Size = V3(0.72, 0.96, 0.42), CFrame = CF(-0.80, 0, 0), Color = brass, Material = Enum.Material.Metal, Reflectance = 0.28 }, m)
	makePart({ Name = "BodyRight", Size = V3(0.72, 0.96, 0.42), CFrame = CF(0.80, 0, 0), Color = brass, Material = Enum.Material.Metal, Reflectance = 0.28 }, m)

	-- 팔각·원형 양각 바깥 테두리 (12각 두툼한 테두리 링)
	local rimSegs = 12
	local r = 1.32
	for i = 1, rimSegs do
		local a = (i / rimSegs) * math.pi * 2
		makePart({
			Name = "OuterRim",
			Size = V3(0.82, 0.30, 0.56),
			CFrame = CF(math.cos(a) * r, math.sin(a) * r, 0) * CFrame.Angles(0, 0, a + math.pi / 2),
			Color = brassRim,
			Material = Enum.Material.Metal,
			Reflectance = 0.36,
		}, m)
	end

	-- 중앙 네모 구멍 양각 내곽
	makePart({ Name = "HoleRimT", Size = V3(1.12, 0.16, 0.52), CFrame = CF(0, 0.49, 0), Color = brassDark, Material = Enum.Material.Metal }, m)
	makePart({ Name = "HoleRimB", Size = V3(1.12, 0.16, 0.52), CFrame = CF(0, -0.49, 0), Color = brassDark, Material = Enum.Material.Metal }, m)
	makePart({ Name = "HoleRimL", Size = V3(0.16, 1.12, 0.52), CFrame = CF(-0.49, 0, 0), Color = brassDark, Material = Enum.Material.Metal }, m)
	makePart({ Name = "HoleRimR", Size = V3(0.16, 1.12, 0.52), CFrame = CF(0.49, 0, 0), Color = brassDark, Material = Enum.Material.Metal }, m)

	-- 앞/뒷면 전통 사각 장식 양각 돌기 (乾通寶財 문양 느낌)
	for _, ox in ipairs({ -0.82, 0.82 }) do
		makePart({ Name = "EmbossX", Size = V3(0.24, 0.48, 0.50), CFrame = CF(ox, 0, 0), Color = brassRim, Material = Enum.Material.Metal }, m)
	end
	for _, oy in ipairs({ -0.82, 0.82 }) do
		makePart({ Name = "EmbossY", Size = V3(0.48, 0.24, 0.50), CFrame = CF(0, oy, 0), Color = brassRim, Material = Enum.Material.Metal }, m)
	end

	local pl = Instance.new("PointLight")
	pl.Color = Color3.fromRGB(255, 206, 92)
	pl.Range = 8
	pl.Brightness = 0.72
	pl.Shadows = false
	pl.Parent = core

	CosmeticBuilder.Emitter("sparkle", Color3.fromRGB(255, 224, 120), core, {
		Rate = 4,
		Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.28), NumberSequenceKeypoint.new(1, 0) }),
		Speed = NumberRange.new(0.4, 1.8),
		Lifetime = NumberRange.new(0.4, 0.8),
	})

	return m
end

------------------------------------------------------------------------
-- 2) 비취 오라 용문양 은화 (공중·위험 루트 고득점)
------------------------------------------------------------------------
local function buildSilverDragonCoinTemplate(): Model
	local m = Instance.new("Model")
	m.Name = "Bonus"

	local core = makePart({
		Name = "Core",
		Size = V3(0.4, 0.4, 0.4),
		CFrame = CF(0, 0, 0),
		Transparency = 1,
	}, m)
	m.PrimaryPart = core

	local silver = Color3.fromRGB(216, 224, 234)
	local silverEdge = Color3.fromRGB(168, 178, 194)
	local goldDragon = Color3.fromRGB(246, 198, 66)
	local goldBright = Color3.fromRGB(255, 228, 118)
	local jadeAura = Color3.fromRGB(64, 240, 158)

	-- 두툼한 은빛 주화 원반 + 각진 은빛 테두리
	makePart({
		Name = "SilverDisc",
		Shape = Enum.PartType.Cylinder,
		Size = V3(0.56, 2.75, 2.75),
		CFrame = CF(0, 0, 0) * CFrame.Angles(0, RAD(90), 0),
		Color = silver,
		Material = Enum.Material.Metal,
		Reflectance = 0.48,
	}, m)
	local rimSegs = 12
	local rr = 1.46
	for i = 1, rimSegs do
		local a = (i / rimSegs) * math.pi * 2
		makePart({
			Name = "SilverRim",
			Size = V3(0.84, 0.24, 0.66),
			CFrame = CF(math.cos(a) * rr, math.sin(a) * rr, 0) * CFrame.Angles(0, 0, a + math.pi / 2),
			Color = silverEdge,
			Material = Enum.Material.Metal,
			Reflectance = 0.52,
		}, m)
	end

	-- 앞/뒷면 황금 용문양 중앙 메달리온 + 둥글게 감싼 황금 용 호
	makePart({
		Name = "DragonCenter",
		Shape = Enum.PartType.Cylinder,
		Size = V3(0.68, 1.02, 1.02),
		CFrame = CF(0, 0, 0) * CFrame.Angles(0, RAD(90), 0),
		Color = goldDragon,
		Material = Enum.Material.Metal,
		Reflectance = 0.45,
	}, m)
	for i = 0, 7 do
		local a = (i / 8) * math.pi * 2 + 0.25
		local rad = (i % 2 == 0) and 0.86 or 0.96
		makePart({
			Name = "DragonCoil",
			Size = V3(0.32, 0.36, 0.72),
			CFrame = CF(math.cos(a) * rad, math.sin(a) * rad, 0) * CFrame.Angles(0, 0, a + math.pi / 2),
			Color = (i == 0 or i == 4) and goldBright or goldDragon,
			Material = Enum.Material.Metal,
			Reflectance = 0.42,
		}, m)
	end

	-- 은화 바깥을 감싸는 빛나는 비취(Jade) 오라 링!
	local auraSegs = 16
	local ar = 2.02
	for i = 1, auraSegs do
		local a = (i / auraSegs) * math.pi * 2
		makePart({
			Name = "JadeAuraRing",
			Size = V3(0.88, 0.16, 0.16),
			CFrame = CF(math.cos(a) * ar, math.sin(a) * ar, 0) * CFrame.Angles(0, 0, a + math.pi / 2),
			Color = jadeAura,
			Material = Enum.Material.Neon,
			Transparency = 0.18,
		}, m)
	end

	local pl = Instance.new("PointLight")
	pl.Color = jadeAura
	pl.Range = 13
	pl.Brightness = 1.45
	pl.Shadows = false
	pl.Parent = core

	CosmeticBuilder.Emitter("sparkle", jadeAura, core, {
		Rate = 10,
		Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.45), NumberSequenceKeypoint.new(1, 0) }),
		Speed = NumberRange.new(0.8, 3.0),
		Lifetime = NumberRange.new(0.4, 0.85),
	})

	return m
end

------------------------------------------------------------------------
-- 3) 비취·루비 보석 결정 (황금 연꽃 받침 + 비취 메인 결정 + 루비 보조 결정)
------------------------------------------------------------------------
local function buildGemClusterTemplate(): Model
	local m = Instance.new("Model")
	m.Name = "Boost"

	local core = makePart({
		Name = "Core",
		Size = V3(0.4, 0.4, 0.4),
		CFrame = CF(0, 0, 0),
		Transparency = 1,
	}, m)
	m.PrimaryPart = core

	local jadeMain = Color3.fromRGB(48, 224, 148)
	local jadeBright = Color3.fromRGB(122, 255, 200)
	local rubyMain = Color3.fromRGB(238, 56, 72)
	local rubyBright = Color3.fromRGB(255, 118, 128)
	local goldBase = Color3.fromRGB(238, 186, 48)
	local goldRim = Color3.fromRGB(255, 222, 102)

	-- 하단 황금 연꽃/왕관 받침 컵
	makePart({ Name = "LotusBase", Shape = Enum.PartType.Ball, Size = V3(1.65, 1.0, 1.65), CFrame = CF(0, -1.05, 0), Color = goldBase, Material = Enum.Material.Metal, Reflectance = 0.4 }, m)
	for i = 0, 5 do
		local a = (i / 6) * math.pi * 2
		makePart({
			ClassName = "WedgePart",
			Name = "LotusPetal",
			Size = V3(0.68, 0.96, 0.56),
			CFrame = CF(math.cos(a) * 0.82, -0.72, math.sin(a) * 0.82) * CFrame.Angles(0, -a - math.pi / 2, RAD(-22)),
			Color = goldRim,
			Material = Enum.Material.Metal,
			Reflectance = 0.45,
		}, m)
	end

	-- 중앙 대형 비취(Jade) 다면체 결정
	makePart({ Name = "JadeTower", Size = V3(1.02, 2.25, 0.92), CFrame = CF(0, 0.12, 0), Color = jadeMain, Material = Enum.Material.Glass, Reflectance = 0.5, Transparency = 0.08 }, m)
	makePart({ Name = "JadeTip", Size = V3(0.82, 0.82, 0.82), CFrame = CF(0, 1.24, 0) * CFrame.Angles(RAD(45), RAD(45), 0), Color = jadeBright, Material = Enum.Material.Neon, Transparency = 0.15 }, m)

	-- 좌/우 비취 보조 결정
	makePart({ Name = "JadeSideL", Size = V3(0.68, 1.52, 0.64), CFrame = CF(-0.62, -0.08, 0.16) * CFrame.Angles(0, 0, RAD(24)), Color = jadeMain, Material = Enum.Material.Glass, Reflectance = 0.48, Transparency = 0.12 }, m)
	makePart({ Name = "JadeSideTipL", Size = V3(0.52, 0.52, 0.52), CFrame = CF(-0.9, 0.58, 0.16) * CFrame.Angles(RAD(45), RAD(45), RAD(24)), Color = jadeBright, Material = Enum.Material.Neon, Transparency = 0.2 }, m)

	-- 우/좌 루비(Ruby) 빛 결정
	makePart({ Name = "RubyMainR", Size = V3(0.76, 1.68, 0.72), CFrame = CF(0.68, -0.02, 0.12) * CFrame.Angles(0, 0, RAD(-28)), Color = rubyMain, Material = Enum.Material.Glass, Reflectance = 0.5, Transparency = 0.1 }, m)
	makePart({ Name = "RubyTipR", Size = V3(0.56, 0.56, 0.56), CFrame = CF(1.06, 0.66, 0.12) * CFrame.Angles(RAD(45), RAD(45), RAD(-28)), Color = rubyBright, Material = Enum.Material.Neon, Transparency = 0.14 }, m)

	makePart({ Name = "RubySmallL", Size = V3(0.54, 1.16, 0.52), CFrame = CF(-0.95, -0.26, -0.14) * CFrame.Angles(0, 0, RAD(36)), Color = rubyMain, Material = Enum.Material.Neon, Transparency = 0.22 }, m)
	makePart({ Name = "JadeSmallR", Size = V3(0.48, 1.05, 0.48), CFrame = CF(0.95, -0.34, -0.18) * CFrame.Angles(0, 0, RAD(-40)), Color = jadeBright, Material = Enum.Material.Neon, Transparency = 0.22 }, m)

	local pl = Instance.new("PointLight")
	pl.Color = jadeBright
	pl.Range = 14
	pl.Brightness = 1.6
	pl.Shadows = false
	pl.Parent = core

	CosmeticBuilder.Emitter("star", jadeBright, core, {
		Rate = 10,
		Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.42), NumberSequenceKeypoint.new(1, 0) }),
		Speed = NumberRange.new(0.8, 3.4),
		Lifetime = NumberRange.new(0.4, 0.8),
	})
	CosmeticBuilder.Emitter("sparkle", rubyBright, core, {
		Rate = 6,
		Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.36), NumberSequenceKeypoint.new(1, 0) }),
		Speed = NumberRange.new(0.8, 2.8),
		Lifetime = NumberRange.new(0.35, 0.72),
	})

	return m
end

------------------------------------------------------------------------
-- ReplicatedStorage.CoinTemplates 폴더 초기화 및 복제
------------------------------------------------------------------------
function CoinBuilder.GetFolder(): Folder
	local folder = ReplicatedStorage:FindFirstChild("CoinTemplates")
	if not folder then
		folder = Instance.new("Folder")
		folder.Name = "CoinTemplates"
		folder.Parent = ReplicatedStorage
	end
	return folder :: Folder
end

function CoinBuilder.EnsureTemplates(): Folder
	local folder = CoinBuilder.GetFolder()
	if not folder:FindFirstChild("Normal") then
		buildYeopjeonTemplate().Parent = folder
	end
	if not folder:FindFirstChild("Bonus") then
		buildSilverDragonCoinTemplate().Parent = folder
	end
	if not folder:FindFirstChild("Boost") then
		buildGemClusterTemplate().Parent = folder
	end
	return folder
end

function CoinBuilder.Clone(kind: string, pos: Vector3, parent: Instance): (Model, BasePart)
	local folder = CoinBuilder.EnsureTemplates()
	local template = folder:FindFirstChild(kind) or folder:FindFirstChild("Normal")

	local model: Model
	if template and template:IsA("Model") then
		model = template:Clone()
	elseif template and template:IsA("BasePart") then
		model = Instance.new("Model")
		model.Name = kind
		local clonedPart = template:Clone()
		clonedPart.Name = "Core"
		clonedPart.Anchored = true
		clonedPart.CanCollide = false
		clonedPart.CanQuery = false
		clonedPart.CanTouch = false
		clonedPart.Parent = model
		model.PrimaryPart = clonedPart
	else
		model = buildYeopjeonTemplate()
	end

	local core: BasePart? = model.PrimaryPart
	for _, d in ipairs(model:GetDescendants()) do
		if d:IsA("BasePart") then
			d.Anchored = true
			d.CanCollide = false
			d.CanQuery = false
			d.CanTouch = false
			if not core then
				core = d
			end
		end
	end
	if not core then
		core = makePart({ Name = "Core", Size = V3(1, 1, 1), Transparency = 1 }, model)
	end
	model.PrimaryPart = core

	if not model:FindFirstChildWhichIsA("PointLight", true) then
		local pl = Instance.new("PointLight")
		pl.Color = kind == "Boost" and Color3.fromRGB(92, 244, 186) or (kind == "Bonus" and Color3.fromRGB(64, 240, 158) or Color3.fromRGB(255, 214, 96))
		pl.Range = 9
		pl.Brightness = 0.9
		pl.Shadows = false
		pl.Parent = core
	end
	if not model:FindFirstChildWhichIsA("ParticleEmitter", true) then
		CosmeticBuilder.Emitter("sparkle", Color3.fromRGB(255, 224, 120), core, {
			Rate = 5,
			Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.3), NumberSequenceKeypoint.new(1, 0) }),
			Speed = NumberRange.new(0.5, 2.0),
			Lifetime = NumberRange.new(0.35, 0.75),
		})
	end

	model:PivotTo(CF(pos))
	model.Parent = parent
	return model, core :: BasePart
end

return CoinBuilder
