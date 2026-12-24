--[[
	CoinBuilder.lua  (ReplicatedStorage.Modules.CoinBuilder)
	전통 컨셉 입체 3D 코인 3종 생성 및 로더:
	  1) Normal (일반 엽전): 가운데 실제 네모 구멍이 뚫린 입체 놋쇠/황금 엽전
	  2) Bonus  (은전 / 금괴): 묵직하고 빛나는 전통 황금 주괴(금덩이)
	  3) Boost  (비취/루비 보석): 다면체로 깎인 전통 옥/루비 보석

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
-- 1) 일반 엽전: 실제 네모 구멍이 뻥 뚫린 입체 놋쇠/황금 엽전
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

	local brass = Color3.fromRGB(238, 186, 56)
	local brassRim = Color3.fromRGB(255, 218, 98)
	local brassDark = Color3.fromRGB(174, 122, 26)

	-- 가운데 네모 구멍(0.86 x 0.86)을 둘러싼 상·하·좌·우 입체 동전 본체 (진짜 관통 구멍!)
	makePart({ Name = "BodyTop", Size = V3(1.96, 0.68, 0.34), CFrame = CF(0, 0.77, 0), Color = brass, Material = Enum.Material.Metal, Reflectance = 0.25 }, m)
	makePart({ Name = "BodyBot", Size = V3(1.96, 0.68, 0.34), CFrame = CF(0, -0.77, 0), Color = brass, Material = Enum.Material.Metal, Reflectance = 0.25 }, m)
	makePart({ Name = "BodyLeft", Size = V3(0.68, 0.92, 0.34), CFrame = CF(-0.77, 0, 0), Color = brass, Material = Enum.Material.Metal, Reflectance = 0.25 }, m)
	makePart({ Name = "BodyRight", Size = V3(0.68, 0.92, 0.34), CFrame = CF(0.77, 0, 0), Color = brass, Material = Enum.Material.Metal, Reflectance = 0.25 }, m)

	-- 바깥 둥근 테두리 (12각 입체 양각 테두리 링)
	local rimSegs = 12
	local r = 1.24
	for i = 1, rimSegs do
		local a = (i / rimSegs) * math.pi * 2
		makePart({
			Name = "OuterRim",
			Size = V3(0.74, 0.26, 0.44),
			CFrame = CF(math.cos(a) * r, math.sin(a) * r, 0) * CFrame.Angles(0, 0, a + math.pi / 2),
			Color = brassRim,
			Material = Enum.Material.Metal,
			Reflectance = 0.32,
		}, m)
	end

	-- 중앙 네모 구멍 테두리 양각 (전통 엽전 특유의 사각 내곽)
	makePart({ Name = "HoleRimT", Size = V3(1.06, 0.14, 0.42), CFrame = CF(0, 0.47, 0), Color = brassDark, Material = Enum.Material.Metal }, m)
	makePart({ Name = "HoleRimB", Size = V3(1.06, 0.14, 0.42), CFrame = CF(0, -0.47, 0), Color = brassDark, Material = Enum.Material.Metal }, m)
	makePart({ Name = "HoleRimL", Size = V3(0.14, 1.06, 0.42), CFrame = CF(-0.47, 0, 0), Color = brassDark, Material = Enum.Material.Metal }, m)
	makePart({ Name = "HoleRimR", Size = V3(0.14, 1.06, 0.42), CFrame = CF(0.47, 0, 0), Color = brassDark, Material = Enum.Material.Metal }, m)

	-- 은은한 황금빛 조명
	local pl = Instance.new("PointLight")
	pl.Color = Color3.fromRGB(255, 206, 92)
	pl.Range = 8
	pl.Brightness = 0.7
	pl.Shadows = false
	pl.Parent = core

	CosmeticBuilder.Emitter("sparkle", Color3.fromRGB(255, 224, 120), core, {
		Rate = 4,
		Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.26), NumberSequenceKeypoint.new(1, 0) }),
		Speed = NumberRange.new(0.4, 1.8),
		Lifetime = NumberRange.new(0.4, 0.8),
	})

	return m
end

------------------------------------------------------------------------
-- 2) 은전 / 금괴: 빛나는 전통 황금 주괴 (점프 정점 · 와이어 구간 고득점)
------------------------------------------------------------------------
local function buildGoldIngotTemplate(): Model
	local m = Instance.new("Model")
	m.Name = "Bonus"

	local core = makePart({
		Name = "Core",
		Size = V3(0.4, 0.4, 0.4),
		CFrame = CF(0, 0, 0),
		Transparency = 1,
	}, m)
	m.PrimaryPart = core

	local goldBright = Color3.fromRGB(255, 214, 72)
	local goldDeep = Color3.fromRGB(224, 158, 28)
	local silverTrim = Color3.fromRGB(238, 242, 250)

	-- 묵직한 전통 금괴(원보/금덩이) 입체 층상 구조
	makePart({ Name = "IngotBase", Size = V3(2.35, 0.58, 1.35), CFrame = CF(0, -0.42, 0), Color = goldDeep, Material = Enum.Material.Metal, Reflectance = 0.35 }, m)
	makePart({ Name = "IngotMid", Size = V3(2.85, 0.62, 1.55), CFrame = CF(0, 0.08, 0), Color = goldBright, Material = Enum.Material.Metal, Reflectance = 0.42 }, m)
	-- 양쪽 살짝 치켜올라간 전통 원보(금괴) 날개
	for _, side in ipairs({ -1, 1 }) do
		makePart({
			ClassName = "WedgePart",
			Name = "IngotWing",
			Size = V3(1.52, 0.85, 0.72),
			CFrame = CF(side * 1.48, 0.44, 0) * CFrame.Angles(0, RAD(side * 90), 0),
			Color = goldBright,
			Material = Enum.Material.Metal,
			Reflectance = 0.45,
		}, m)
	end
	-- 중앙 볼록한 금빛 보주(원보 중앙 돌기) + 은빛 테두리 띠
	makePart({
		Name = "IngotPearl",
		Shape = Enum.PartType.Ball,
		Size = V3(1.25, 1.05, 1.15),
		CFrame = CF(0, 0.52, 0),
		Color = Color3.fromRGB(255, 236, 134),
		Material = Enum.Material.Neon,
		Transparency = 0.15,
	}, m)
	makePart({ Name = "SilverBand", Size = V3(2.94, 0.16, 1.62), CFrame = CF(0, -0.14, 0), Color = silverTrim, Material = Enum.Material.Metal, Reflectance = 0.5 }, m)

	local pl = Instance.new("PointLight")
	pl.Color = Color3.fromRGB(255, 220, 102)
	pl.Range = 12
	pl.Brightness = 1.35
	pl.Shadows = false
	pl.Parent = core

	CosmeticBuilder.Emitter("sparkle", Color3.fromRGB(255, 234, 146), core, {
		Rate = 9,
		Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.42), NumberSequenceKeypoint.new(1, 0) }),
		Speed = NumberRange.new(0.8, 2.8),
		Lifetime = NumberRange.new(0.4, 0.85),
	})

	return m
end

------------------------------------------------------------------------
-- 3) 보석 (비취 / 루비): 다면체로 깎인 전통 보석 (가속 + 고득점)
------------------------------------------------------------------------
local function buildGemTemplate(): Model
	local m = Instance.new("Model")
	m.Name = "Boost"

	local core = makePart({
		Name = "Core",
		Size = V3(0.4, 0.4, 0.4),
		CFrame = CF(0, 0, 0),
		Transparency = 1,
	}, m)
	m.PrimaryPart = core

	local jade = Color3.fromRGB(48, 218, 152)
	local jadeLight = Color3.fromRGB(132, 255, 206)
	local rubyCore = Color3.fromRGB(242, 68, 96)
	local goldClaw = Color3.fromRGB(255, 210, 82)

	-- 다면체 팔면체(Octahedron) 컷 보석: 교차 회전된 두 다이아몬드 프리즘 + 상하 뾰족 컷
	makePart({
		Name = "GemFacetA",
		Size = V3(1.85, 1.85, 1.85),
		CFrame = CF(0, 0, 0) * CFrame.Angles(RAD(45), RAD(45), 0),
		Color = jade,
		Material = Enum.Material.Glass,
		Reflectance = 0.45,
		Transparency = 0.14,
	}, m)
	makePart({
		Name = "GemFacetB",
		Size = V3(1.65, 2.15, 1.65),
		CFrame = CF(0, 0, 0) * CFrame.Angles(RAD(45), RAD(0), RAD(45)),
		Color = jadeLight,
		Material = Enum.Material.Glass,
		Reflectance = 0.5,
		Transparency = 0.25,
	}, m)
	-- 내부에서 은은히 빛나는 루비/비취 핵
	makePart({
		Name = "GemCore",
		Size = V3(1.05, 1.45, 1.05),
		CFrame = CF(0, 0, 0) * CFrame.Angles(RAD(45), RAD(22), RAD(45)),
		Color = rubyCore,
		Material = Enum.Material.Neon,
		Transparency = 0.12,
	}, m)
	-- 보석 허리를 감싸는 전통 황금 세공 띠
	for i = 0, 3 do
		local a = RAD(i * 90)
		makePart({
			Name = "GoldSetting",
			Size = V3(0.22, 0.55, 0.22),
			CFrame = CF(math.cos(a) * 1.18, 0, math.sin(a) * 1.18) * CFrame.Angles(0, -a, 0),
			Color = goldClaw,
			Material = Enum.Material.Metal,
			Reflectance = 0.4,
		}, m)
	end

	local pl = Instance.new("PointLight")
	pl.Color = Color3.fromRGB(92, 244, 186)
	pl.Range = 13
	pl.Brightness = 1.5
	pl.Shadows = false
	pl.Parent = core

	CosmeticBuilder.Emitter("star", Color3.fromRGB(160, 255, 220), core, {
		Rate = 10,
		Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.44), NumberSequenceKeypoint.new(1, 0) }),
		Speed = NumberRange.new(1.0, 3.6),
		Lifetime = NumberRange.new(0.4, 0.8),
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

-- 폴더에 외부 커스텀 3D 모델이 없으면 기본 전통 3D 프리팹 3종을 자동 배치
function CoinBuilder.EnsureTemplates(): Folder
	local folder = CoinBuilder.GetFolder()
	if not folder:FindFirstChild("Normal") then
		buildYeopjeonTemplate().Parent = folder
	end
	if not folder:FindFirstChild("Bonus") then
		buildGoldIngotTemplate().Parent = folder
	end
	if not folder:FindFirstChild("Boost") then
		buildGemTemplate().Parent = folder
	end
	return folder
end

-- 템플릿을 복제해 월드 좌표에 배치 (사용자가 커스텀 MeshPart를 넣어도 자동 호환!)
function CoinBuilder.Clone(kind: string, pos: Vector3, parent: Instance): (Model, BasePart)
	local folder = CoinBuilder.EnsureTemplates()
	local template = folder:FindFirstChild(kind) or folder:FindFirstChild("Normal")

	local model: Model
	if template and template:IsA("Model") then
		model = template:Clone()
	elseif template and template:IsA("BasePart") then
		-- 사용자가 단일 MeshPart만 넣어둔 경우에도 자동으로 Model로 감싸 지원!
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

	-- 모든 파츠를 비충돌·고정 상태로 안전하게 보정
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

	-- 커스텀 3D 메시에도 은은한 조명과 반짝임이 없다면 자동 추가
	if not model:FindFirstChildWhichIsA("PointLight", true) then
		local pl = Instance.new("PointLight")
		pl.Color = kind == "Boost" and Color3.fromRGB(92, 244, 186) or Color3.fromRGB(255, 214, 96)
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
