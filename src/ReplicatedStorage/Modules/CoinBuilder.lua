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
local AssetLoader = require(script.Parent.AssetLoader)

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

	local brass = Color3.fromRGB(248, 194, 24)
	local brassRim = Color3.fromRGB(255, 224, 68)
	local brassDark = Color3.fromRGB(148, 92, 12)

	-- 가운데 실제 네모 구멍을 둘러싼 두툼한 상·하·좌·우 몸체 (푸른 달빛 반사 차단 + 은은한 황금 자체 발광)
	makePart({ Name = "BodyTop", Size = V3(2.32, 0.80, 0.48), CFrame = CF(0, 0.90, 0), Color = brass, Material = Enum.Material.Neon, Reflectance = 0 }, m)
	makePart({ Name = "BodyBot", Size = V3(2.32, 0.80, 0.48), CFrame = CF(0, -0.90, 0), Color = brass, Material = Enum.Material.Neon, Reflectance = 0 }, m)
	makePart({ Name = "BodyLeft", Size = V3(0.80, 1.08, 0.48), CFrame = CF(-0.90, 0, 0), Color = brass, Material = Enum.Material.Neon, Reflectance = 0 }, m)
	makePart({ Name = "BodyRight", Size = V3(0.80, 1.08, 0.48), CFrame = CF(0.90, 0, 0), Color = brass, Material = Enum.Material.Neon, Reflectance = 0 }, m)

	-- 팔각·원형 양각 바깥 테두리 (12각 두툼한 테두리 링, 반사 없는 밝은 황금색)
	local rimSegs = 12
	local r = 1.48
	for i = 1, rimSegs do
		local a = (i / rimSegs) * math.pi * 2
		makePart({
			Name = "OuterRim",
			Size = V3(0.92, 0.34, 0.62),
			CFrame = CF(math.cos(a) * r, math.sin(a) * r, 0) * CFrame.Angles(0, 0, a + math.pi / 2),
			Color = brassRim,
			Material = Enum.Material.SmoothPlastic,
			Reflectance = 0,
		}, m)
	end

	-- 중앙 네모 구멍 양각 내곽
	makePart({ Name = "HoleRimT", Size = V3(1.24, 0.18, 0.58), CFrame = CF(0, 0.55, 0), Color = brassDark, Material = Enum.Material.SmoothPlastic, Reflectance = 0 }, m)
	makePart({ Name = "HoleRimB", Size = V3(1.24, 0.18, 0.58), CFrame = CF(0, -0.55, 0), Color = brassDark, Material = Enum.Material.SmoothPlastic, Reflectance = 0 }, m)
	makePart({ Name = "HoleRimL", Size = V3(0.18, 1.24, 0.58), CFrame = CF(-0.55, 0, 0), Color = brassDark, Material = Enum.Material.SmoothPlastic, Reflectance = 0 }, m)
	makePart({ Name = "HoleRimR", Size = V3(0.18, 1.24, 0.58), CFrame = CF(0.55, 0, 0), Color = brassDark, Material = Enum.Material.SmoothPlastic, Reflectance = 0 }, m)

	-- 앞/뒷면 전통 사각 장식 양각 돌기 (乾通寶財 문양 느낌)
	for _, ox in ipairs({ -0.92, 0.92 }) do
		makePart({ Name = "EmbossX", Size = V3(0.28, 0.54, 0.56), CFrame = CF(ox, 0, 0), Color = brassRim, Material = Enum.Material.SmoothPlastic, Reflectance = 0 }, m)
	end
	for _, oy in ipairs({ -0.92, 0.92 }) do
		makePart({ Name = "EmbossY", Size = V3(0.54, 0.28, 0.56), CFrame = CF(0, oy, 0), Color = brassRim, Material = Enum.Material.SmoothPlastic, Reflectance = 0 }, m)
	end

	local pl = Instance.new("PointLight")
	pl.Color = Color3.fromRGB(255, 212, 56)
	pl.Range = 8.5
	pl.Brightness = 1.35
	pl.Shadows = false
	pl.Parent = core

	CosmeticBuilder.Emitter("sparkle", Color3.fromRGB(255, 232, 128), core, {
		Rate = 4,
		Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.2), NumberSequenceKeypoint.new(1, 0) }),
		Speed = NumberRange.new(0.3, 1.2),
		Lifetime = NumberRange.new(0.3, 0.6),
	})

	return m
end

------------------------------------------------------------------------
-- 2) 용문양 은화 (공중·위험 루트 고득점, 과한 초록 링 제거)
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

	local silver = Color3.fromRGB(236, 244, 255)
	local silverEdge = Color3.fromRGB(186, 198, 218)
	local goldDragon = Color3.fromRGB(246, 194, 30)
	local goldBright = Color3.fromRGB(255, 224, 72)
	local jadeSpark = Color3.fromRGB(140, 224, 188)

	-- 두툼한 은빛 주화 원반 + 각진 은빛 테두리 (반사광을 낮춰 푸른 조명 물듬 방지)
	makePart({
		Name = "SilverDisc",
		Shape = Enum.PartType.Cylinder,
		Size = V3(0.62, 3.05, 3.05),
		CFrame = CF(0, 0, 0) * CFrame.Angles(0, RAD(90), 0),
		Color = silver,
		Material = Enum.Material.Metal,
		Reflectance = 0.15,
	}, m)
	local rimSegs = 12
	local rr = 1.62
	for i = 1, rimSegs do
		local a = (i / rimSegs) * math.pi * 2
		makePart({
			Name = "SilverRim",
			Size = V3(0.92, 0.26, 0.72),
			CFrame = CF(math.cos(a) * rr, math.sin(a) * rr, 0) * CFrame.Angles(0, 0, a + math.pi / 2),
			Color = silverEdge,
			Material = Enum.Material.Metal,
			Reflectance = 0.15,
		}, m)
	end

	-- 앞/뒷면 황금 용문양 중앙 메달리온 + 둥글게 감싼 황금 용 호
	makePart({
		Name = "DragonCenter",
		Shape = Enum.PartType.Cylinder,
		Size = V3(0.74, 1.12, 1.12),
		CFrame = CF(0, 0, 0) * CFrame.Angles(0, RAD(90), 0),
		Color = goldDragon,
		Material = Enum.Material.Neon,
		Reflectance = 0,
	}, m)
	for i = 0, 7 do
		local a = (i / 8) * math.pi * 2 + 0.25
		local rad = (i % 2 == 0) and 0.94 or 1.05
		makePart({
			Name = "DragonCoil",
			Size = V3(0.36, 0.4, 0.78),
			CFrame = CF(math.cos(a) * rad, math.sin(a) * rad, 0) * CFrame.Angles(0, 0, a + math.pi / 2),
			Color = (i == 0 or i == 4) and goldBright or goldDragon,
			Material = Enum.Material.Neon,
			Reflectance = 0,
		}, m)
	end

	local pl = Instance.new("PointLight")
	pl.Color = jadeSpark
	pl.Range = 7.5
	pl.Brightness = 0.9
	pl.Shadows = false
	pl.Parent = core

	CosmeticBuilder.Emitter("sparkle", jadeSpark, core, {
		Rate = 4,
		Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.2), NumberSequenceKeypoint.new(1, 0) }),
		Speed = NumberRange.new(0.4, 1.5),
		Lifetime = NumberRange.new(0.3, 0.65),
	})

	return m
end

------------------------------------------------------------------------
-- 3) 비취·루비 보석 결정 (황금 연꽃 받침 + 은은한 유리 광택 결정)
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

	local jadeMain = Color3.fromRGB(54, 194, 144)
	local jadeBright = Color3.fromRGB(118, 224, 184)
	local rubyMain = Color3.fromRGB(214, 66, 78)
	local rubyBright = Color3.fromRGB(238, 118, 128)
	local goldBase = Color3.fromRGB(224, 178, 56)
	local goldRim = Color3.fromRGB(244, 210, 102)

	-- 하단 황금 연꽃/왕관 받침 컵
	makePart({ Name = "LotusBase", Shape = Enum.PartType.Ball, Size = V3(1.55, 0.94, 1.55), CFrame = CF(0, -1.02, 0), Color = goldBase, Material = Enum.Material.Metal, Reflectance = 0.36 }, m)
	for i = 0, 5 do
		local a = (i / 6) * math.pi * 2
		makePart({
			ClassName = "WedgePart",
			Name = "LotusPetal",
			Size = V3(0.64, 0.9, 0.52),
			CFrame = CF(math.cos(a) * 0.78, -0.7, math.sin(a) * 0.78) * CFrame.Angles(0, -a - math.pi / 2, RAD(-22)),
			Color = goldRim,
			Material = Enum.Material.Metal,
			Reflectance = 0.4,
		}, m)
	end

	-- 중앙 대형 비취(Jade) 다면체 결정 (은은한 Glass 광택)
	makePart({ Name = "JadeTower", Size = V3(0.96, 2.1, 0.86), CFrame = CF(0, 0.1, 0), Color = jadeMain, Material = Enum.Material.Glass, Reflectance = 0.45, Transparency = 0.08 }, m)
	makePart({ Name = "JadeTip", Size = V3(0.76, 0.76, 0.76), CFrame = CF(0, 1.15, 0) * CFrame.Angles(RAD(45), RAD(45), 0), Color = jadeBright, Material = Enum.Material.Glass, Reflectance = 0.45, Transparency = 0.1 }, m)

	-- 좌/우 비취 보조 결정
	makePart({ Name = "JadeSideL", Size = V3(0.64, 1.44, 0.6), CFrame = CF(-0.58, -0.08, 0.15) * CFrame.Angles(0, 0, RAD(24)), Color = jadeMain, Material = Enum.Material.Glass, Reflectance = 0.45, Transparency = 0.1 }, m)
	makePart({ Name = "JadeSideTipL", Size = V3(0.48, 0.48, 0.48), CFrame = CF(-0.84, 0.54, 0.15) * CFrame.Angles(RAD(45), RAD(45), RAD(24)), Color = jadeBright, Material = Enum.Material.Glass, Reflectance = 0.45, Transparency = 0.12 }, m)

	-- 우/좌 루비(Ruby) 빛 결정
	makePart({ Name = "RubyMainR", Size = V3(0.72, 1.58, 0.68), CFrame = CF(0.64, -0.02, 0.12) * CFrame.Angles(0, 0, RAD(-28)), Color = rubyMain, Material = Enum.Material.Glass, Reflectance = 0.45, Transparency = 0.1 }, m)
	makePart({ Name = "RubyTipR", Size = V3(0.52, 0.52, 0.52), CFrame = CF(0.98, 0.62, 0.12) * CFrame.Angles(RAD(45), RAD(45), RAD(-28)), Color = rubyBright, Material = Enum.Material.Glass, Reflectance = 0.45, Transparency = 0.12 }, m)

	makePart({ Name = "RubySmallL", Size = V3(0.5, 1.08, 0.48), CFrame = CF(-0.9, -0.24, -0.14) * CFrame.Angles(0, 0, RAD(36)), Color = rubyMain, Material = Enum.Material.Glass, Reflectance = 0.45, Transparency = 0.14 }, m)
	makePart({ Name = "JadeSmallR", Size = V3(0.44, 0.98, 0.44), CFrame = CF(0.9, -0.32, -0.16) * CFrame.Angles(0, 0, RAD(-40)), Color = jadeBright, Material = Enum.Material.Glass, Reflectance = 0.45, Transparency = 0.14 }, m)

	local pl = Instance.new("PointLight")
	pl.Color = Color3.fromRGB(244, 212, 146)
	pl.Range = 8
	pl.Brightness = 0.95
	pl.Shadows = false
	pl.Parent = core

	CosmeticBuilder.Emitter("sparkle", jadeBright, core, {
		Rate = 4,
		Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.2), NumberSequenceKeypoint.new(1, 0) }),
		Speed = NumberRange.new(0.4, 1.6),
		Lifetime = NumberRange.new(0.3, 0.65),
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
		local tpl = buildYeopjeonTemplate()
		tpl:SetAttribute("IsProceduralFallback", true)
		tpl.Parent = folder
	end
	if not folder:FindFirstChild("Bonus") then
		local tpl = buildSilverDragonCoinTemplate()
		tpl:SetAttribute("IsProceduralFallback", true)
		tpl.Parent = folder
	end
	if not folder:FindFirstChild("Boost") then
		local tpl = buildGemClusterTemplate()
		tpl:SetAttribute("IsProceduralFallback", true)
		tpl.Parent = folder
	end
	return folder
end

function CoinBuilder.Clone(kind: string, pos: Vector3, parent: Instance): (Model, BasePart)
	local model: Model
	-- 1순위(Assets/Coins) -> 기존 CoinTemplates 사용자 모델 -> 2순위(AssetConfig.Coins/InsertService) -> 3순위 폴백
	local resolved = AssetLoader.Resolve("Coins", { kind, "Normal" }, { LegacyFolder = "CoinTemplates" })
	if resolved then
		model = AssetLoader.WrapAsModel(resolved, kind)
	else
		local folder = CoinBuilder.EnsureTemplates()
		local template = folder:FindFirstChild(kind) or folder:FindFirstChild("Normal")
		if template and template:IsA("Model") then
			model = template:Clone()
		elseif template and template:IsA("BasePart") then
			model = AssetLoader.WrapAsModel(template:Clone(), kind)
		else
			model = buildYeopjeonTemplate()
		end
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
		pl.Color = kind == "Boost" and Color3.fromRGB(118, 224, 184) or (kind == "Bonus" and Color3.fromRGB(140, 224, 188) or Color3.fromRGB(255, 212, 56))
		pl.Range = kind == "Normal" and 8.5 or 7.5
		pl.Brightness = kind == "Normal" and 1.35 or 0.9
		pl.Shadows = false
		pl.Parent = core
	end
	if not model:FindFirstChildWhichIsA("ParticleEmitter", true) then
		CosmeticBuilder.Emitter("sparkle", Color3.fromRGB(255, 224, 120), core, {
			Rate = 4,
			Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.2), NumberSequenceKeypoint.new(1, 0) }),
			Speed = NumberRange.new(0.4, 1.5),
			Lifetime = NumberRange.new(0.3, 0.65),
		})
	end

	model:PivotTo(CF(pos))
	model.Parent = parent
	return model, core :: BasePart
end

return CoinBuilder
