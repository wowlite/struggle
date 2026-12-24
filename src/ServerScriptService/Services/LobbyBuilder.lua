--[[
	LobbyBuilder.lua  (ServerScriptService.Services.LobbyBuilder)
	전용 3D 한옥 마당 대기 로비 생성기:
	  - 화강암 박석 바닥 + 대청마루 목재 보행로 + 사방 전통 기와 담장 + 소나무/벚나무 + 석등
	  - 북쪽 중앙: 한옥 출발 대문 + 출발 포탈 발판(StartPortal) — 밟거나 [게임 시작] 버튼으로 즉시 트랙 출발
	  - 동쪽: 3D 랭킹 보드(최고 기록/최단 클리어) + 최다 우승/최다 후원 동상 단상
	  - 서쪽: 3D 스킨 미리보기 거치대 3기 (대표 닌자 스킨 3종 실시간 전시) + 옷장 열기 안내
	  - 남서쪽: 한옥 상점 매대 / 남동쪽: 행운의 신사(뽑기)
	  - 과한 네온 바닥 링·보라색 크리스탈 완전 제거 (따뜻한 목재·돌·먹색 기와·은은한 주황 석등)
]]

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Modules = ReplicatedStorage:WaitForChild("Modules")
local CosmeticsData = require(Modules:WaitForChild("CosmeticsData"))
local CosmeticBuilder = require(Modules:WaitForChild("CosmeticBuilder"))

local ChunkLibrary = require(script.Parent.ChunkLibrary)
local part = ChunkLibrary.Part
local signGui = ChunkLibrary.SignGui

local V3 = Vector3.new
local CF = CFrame.new
local RAD = math.rad

local LobbyBuilder = {}
LobbyBuilder.Center = V3(0, 40, 700)

function LobbyBuilder.GetSpawnCFrame(): CFrame
	local C = LobbyBuilder.Center
	-- 마당 남쪽 중앙에서 북쪽(-Z) 출발 한옥 대문을 바라보며 스폰
	return CF(C.X, C.Y + 4, C.Z + 38)
end

local function solid(props, parent)
	props.CanCollide = true
	props.CanQuery = true
	return part(props, parent)
end

local function light(parent: Instance, color: Color3, range: number, brightness: number)
	local l = Instance.new("PointLight")
	l.Color = color
	l.Range = range
	l.Brightness = brightness
	l.Shadows = false
	l.Parent = parent
	return l
end

local function prompt(parent: BasePart, action: string, object: string, panel: string?, startRun: boolean?)
	local p = Instance.new("ProximityPrompt")
	p.ActionText = action
	p.ObjectText = object
	p.HoldDuration = 0
	p.MaxActivationDistance = 14
	p.RequiresLineOfSight = false
	p.KeyboardKeyCode = Enum.KeyCode.E
	p.Style = Enum.ProximityPromptStyle.Default
	if panel then
		p:SetAttribute("OpenPanel", panel)
	end
	if startRun then
		p:SetAttribute("StartRun", true)
	end
	p.Parent = parent
	return p
end

local function pitchedRoof(parent: Instance, center: Vector3, width: number, depth: number, height: number, yaw: number, roofColor: Color3)
	local base = CF(center) * CFrame.Angles(0, yaw, 0)
	part({
		ClassName = "WedgePart",
		Name = "RoofF",
		Size = V3(width, height, depth / 2),
		CFrame = base * CF(0, height / 2, depth / 4) * CFrame.Angles(0, math.pi, 0),
		Color = roofColor,
		Material = Enum.Material.Slate,
	}, parent)
	part({
		ClassName = "WedgePart",
		Name = "RoofB",
		Size = V3(width, height, depth / 2),
		CFrame = base * CF(0, height / 2, -depth / 4),
		Color = roofColor,
		Material = Enum.Material.Slate,
	}, parent)
	part({
		Name = "Ridge",
		Size = V3(width + 0.8, 0.55, 1.0),
		CFrame = base * CF(0, height + 0.2, 0),
		Color = Color3.fromRGB(168, 164, 156),
		Material = Enum.Material.Slate,
	}, parent)
end

local function stoneLantern(parent: Instance, pos: Vector3, withLight: boolean)
	local stone = Color3.fromRGB(118, 114, 110)
	local giwa = Color3.fromRGB(48, 52, 62)
	solid({ Name = "LanternBase", Size = V3(2.4, 1.0, 2.4), CFrame = CF(pos + V3(0, 0.5, 0)), Color = stone, Material = Enum.Material.Cobblestone }, parent)
	solid({ Name = "LanternPole", Size = V3(1.1, 4.4, 1.1), CFrame = CF(pos + V3(0, 3.2, 0)), Color = stone, Material = Enum.Material.Cobblestone }, parent)
	local box = part({ Name = "LanternBox", Size = V3(2.1, 2.0, 2.1), CFrame = CF(pos + V3(0, 6.4, 0)), Color = Color3.fromRGB(242, 174, 92), Material = Enum.Material.SmoothPlastic, Transparency = 0.08 }, parent)
	pitchedRoof(parent, pos + V3(0, 7.4, 0), 3.6, 3.6, 1.3, 0, giwa)
	if withLight then
		light(box, Color3.fromRGB(255, 184, 102), 24, 1.25)
	end
end

local function courtyardTree(parent: Instance, pos: Vector3, rng: Random, isPine: boolean)
	local m = Instance.new("Model")
	m.Name = isPine and "PineTree" or "CherryTree"
	m.Parent = parent
	local h = rng:NextNumber(11, 15)
	solid({ Name = "Trunk", Size = V3(1.6, h, 1.6), CFrame = CF(pos + V3(0, h / 2, 0)) * CFrame.Angles(0, 0, RAD(rng:NextNumber(-5, 5))), Color = Color3.fromRGB(68, 44, 34), Material = Enum.Material.Wood }, m)
	local canopyCenter = pos + V3(0, h + 1.5, 0)
	for i = 1, 6 do
		local s = rng:NextNumber(4.8, 7.8)
		local col = isPine
			and Color3.fromRGB(36, 62, 48):Lerp(Color3.fromRGB(52, 82, 62), rng:NextNumber())
			or Color3.fromRGB(224, 154, 178):Lerp(Color3.fromRGB(242, 206, 218), rng:NextNumber())
		part({
			Name = "Foliage_" .. i,
			Shape = Enum.PartType.Ball,
			Size = V3(s, s * 0.72, s),
			CFrame = CF(canopyCenter + V3(rng:NextNumber(-3.6, 3.6), rng:NextNumber(-1.0, 2.0), rng:NextNumber(-3.6, 3.6))),
			Color = col,
			Material = Enum.Material.SmoothPlastic,
		}, m)
	end
	return m
end

local function pedestal(parent: Instance, pos: Vector3, accentColor: Color3, title: string, key: string)
	local m = Instance.new("Model")
	m.Name = "Pedestal_" .. key
	m.Parent = parent
	local stone = Color3.fromRGB(132, 128, 122)
	local wood = Color3.fromRGB(72, 46, 32)
	solid({ Name = "Base1", Size = V3(11, 1.8, 11), CFrame = CF(pos + V3(0, 0.9, 0)), Color = stone, Material = Enum.Material.Cobblestone }, m)
	solid({ Name = "Base2", Size = V3(8.6, 3.6, 8.6), CFrame = CF(pos + V3(0, 3.6, 0)), Color = wood, Material = Enum.Material.WoodPlanks }, m)
	part({ Name = "Rim", Size = V3(9.2, 0.4, 9.2), CFrame = CF(pos + V3(0, 5.45, 0)), Color = accentColor, Material = Enum.Material.Metal }, m)
	local point = part({ Name = "StatuePoint_" .. key, Size = V3(1, 1, 1), CFrame = CF(pos + V3(0, 5.7, 0)), Transparency = 1 }, m)

	local sign = part({ Name = "TitleSign", Size = V3(12, 2.4, 0.5), CFrame = CF(pos + V3(0, 17.5, 0)) * CFrame.Angles(0, RAD(-90), 0), Color = Color3.fromRGB(30, 22, 20), Material = Enum.Material.Wood }, m)
	signGui(sign, Enum.NormalId.Back, title, accentColor)
	signGui(sign, Enum.NormalId.Front, title, accentColor)

	local plaque = part({ Name = "Plaque", Size = V3(8.2, 2.6, 0.4), CFrame = CF(pos + V3(-4.5, 3.6, 0)) * CFrame.Angles(0, RAD(-90), 0), Color = Color3.fromRGB(24, 18, 20), Material = Enum.Material.Wood }, m)
	local gui = Instance.new("SurfaceGui")
	gui.Name = "PlaqueGui"
	gui.Face = Enum.NormalId.Back
	gui.LightInfluence = 0
	gui.Brightness = 1.6
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 36
	gui.Parent = plaque
	for i, nm in ipairs({ "NameText", "StatText" }) do
		local l = Instance.new("TextLabel")
		l.Name = nm
		l.BackgroundTransparency = 1
		l.Size = UDim2.fromScale(1, 0.5)
		l.Position = UDim2.fromScale(0, (i - 1) * 0.5)
		l.Font = i == 1 and Enum.Font.GothamBlack or Enum.Font.GothamBold
		l.TextScaled = true
		l.TextColor3 = i == 1 and Color3.fromRGB(252, 246, 232) or accentColor
		l.Text = i == 1 and "---" or "첫 주인공 도전!"
		l.Parent = gui
	end
	return m, point
end

-- 서쪽 3D 스킨 미리보기 거치대 (CosmeticBuilder.BuildSkin으로 실제 스킨 장착 전시)
local function buildSkinStand(parent: Instance, pos: Vector3, skinId: string, faceYaw: number)
	local def = CosmeticsData.ById[skinId]
	local stand = Instance.new("Model")
	stand.Name = "SkinStand_" .. skinId
	stand.Parent = parent

	local baseCF = CF(pos) * CFrame.Angles(0, faceYaw, 0)
	local wood = Color3.fromRGB(76, 48, 32)
	local stone = Color3.fromRGB(122, 118, 112)
	solid({ Name = "StandStone", Size = V3(6.8, 1.2, 6.8), CFrame = baseCF * CF(0, 0.6, 0), Color = stone, Material = Enum.Material.Cobblestone }, stand)
	solid({ Name = "StandDeck", Size = V3(5.6, 0.6, 5.6), CFrame = baseCF * CF(0, 1.5, 0), Color = wood, Material = Enum.Material.WoodPlanks }, stand)
	part({ Name = "StandTrim", Size = V3(5.8, 0.2, 5.8), CFrame = baseCF * CF(0, 1.85, 0), Color = (def and def.Colors and def.Colors[1]) or Color3.fromRGB(204, 162, 82), Material = Enum.Material.Metal }, stand)

	-- 마네킹 모델 (CosmeticBuilder.BuildSkin 호환 R15 파트명)
	local mannequin = Instance.new("Model")
	mannequin.Name = "Mannequin"
	mannequin.Parent = stand
	local figBase = baseCF * CF(0, 4.9, 0)
	local torso = part({ Name = "UpperTorso", Size = V3(2.0, 1.8, 1.0), CFrame = figBase * CF(0, 0.2, 0), Color = Color3.fromRGB(38, 36, 50), Material = Enum.Material.Fabric }, mannequin)
	part({ Name = "LowerTorso", Size = V3(1.9, 0.6, 0.96), CFrame = figBase * CF(0, -1.0, 0), Color = Color3.fromRGB(32, 30, 44), Material = Enum.Material.Fabric }, mannequin)
	local head = part({ Name = "Head", Size = V3(1.3, 1.3, 1.3), CFrame = figBase * CF(0, 1.85, 0), Color = Color3.fromRGB(224, 192, 164), Material = Enum.Material.SmoothPlastic }, mannequin)
	local headMesh = Instance.new("SpecialMesh")
	headMesh.MeshType = Enum.MeshType.Head
	headMesh.Scale = V3(1.2, 1.2, 1.2)
	headMesh.Parent = head
	part({ Name = "LeftUpperArm", Size = V3(0.85, 1.7, 0.85), CFrame = figBase * CF(-1.45, 0.15, 0), Color = Color3.fromRGB(36, 34, 48), Material = Enum.Material.Fabric }, mannequin)
	part({ Name = "RightUpperArm", Size = V3(0.85, 1.7, 0.85), CFrame = figBase * CF(1.45, 0.15, 0), Color = Color3.fromRGB(36, 34, 48), Material = Enum.Material.Fabric }, mannequin)
	part({ Name = "LeftLowerLeg", Size = V3(0.85, 1.7, 0.85), CFrame = figBase * CF(-0.52, -2.15, 0), Color = Color3.fromRGB(30, 28, 42), Material = Enum.Material.Fabric }, mannequin)
	part({ Name = "RightLowerLeg", Size = V3(0.85, 1.7, 0.85), CFrame = figBase * CF(0.52, -2.15, 0), Color = Color3.fromRGB(30, 28, 42), Material = Enum.Material.Fabric }, mannequin)
	mannequin.PrimaryPart = torso

	if def then
		pcall(function()
			CosmeticBuilder.BuildSkin(def, mannequin)
		end)
		for _, d in ipairs(mannequin:GetDescendants()) do
			if d:IsA("BasePart") then
				d.Anchored = true
				d.CanCollide = false
				d.CanQuery = false
				d.CanTouch = false
			end
		end
	end

	local label = part({ Name = "StandSign", Size = V3(6.2, 1.8, 0.35), CFrame = baseCF * CF(0, 9.2, 0), Color = Color3.fromRGB(28, 20, 20), Material = Enum.Material.Wood }, stand)
	local skinName = def and def.Name or skinId
	signGui(label, Enum.NormalId.Front, skinName, Color3.fromRGB(242, 214, 148))
	signGui(label, Enum.NormalId.Back, skinName, Color3.fromRGB(242, 214, 148))
	prompt(torso, "스킨 옷장 열기", skinName, "Inventory", false)
	return stand
end

function LobbyBuilder.Build()
	local existing = workspace:FindFirstChild("Lobby")
	if existing and #existing:GetChildren() > 0 then
		return existing
	end
	local lobby = existing or Instance.new("Model")
	lobby.Name = "Lobby"
	lobby.Parent = workspace

	local rng = Random.new(2026)
	local C = LobbyBuilder.Center
	local floorY = C.Y
	local giwa = Color3.fromRGB(40, 44, 54)
	local timber = Color3.fromRGB(72, 46, 30)
	local plaster = Color3.fromRGB(204, 196, 182)
	local stone = Color3.fromRGB(108, 106, 102)
	local crimson = Color3.fromRGB(168, 44, 38)
	local brass = Color3.fromRGB(212, 174, 92)

	------------------------------------------------ 1. 한옥 마당 바닥 & 대청마루 보행로
	solid({ Name = "CourtyardGround", Size = V3(148, 6, 148), CFrame = CF(C.X, floorY - 3, C.Z), Color = stone, Material = Enum.Material.Cobblestone }, lobby)
	solid({ Name = "CourtyardSlab", Size = V3(144, 0.5, 144), CFrame = CF(C.X, floorY + 0.05, C.Z), Color = Color3.fromRGB(92, 90, 88), Material = Enum.Material.Slate }, lobby)
	-- 중앙 십자 목재 보행로 (북쪽 출발 대문 ↔ 동쪽 랭킹 보드 ↔ 서쪽 스킨 거치대)
	part({ Name = "WalkwayNS", Size = V3(14, 0.3, 126), CFrame = CF(C.X, floorY + 0.25, C.Z), Color = Color3.fromRGB(96, 66, 44), Material = Enum.Material.WoodPlanks }, lobby)
	part({ Name = "WalkwayEW", Size = V3(122, 0.3, 12), CFrame = CF(C.X, floorY + 0.25, C.Z), Color = Color3.fromRGB(96, 66, 44), Material = Enum.Material.WoodPlanks }, lobby)
	-- 마당 중앙 전통 우물/돌 원반 장식
	part({ Name = "CenterStone", Shape = Enum.PartType.Cylinder, Size = V3(0.45, 22, 22), CFrame = CF(C.X, floorY + 0.28, C.Z) * CFrame.Angles(0, 0, RAD(90)), Color = Color3.fromRGB(122, 118, 112), Material = Enum.Material.Cobblestone }, lobby)
	part({ Name = "CenterInner", Shape = Enum.PartType.Cylinder, Size = V3(0.5, 18, 18), CFrame = CF(C.X, floorY + 0.3, C.Z) * CFrame.Angles(0, 0, RAD(90)), Color = Color3.fromRGB(58, 52, 48), Material = Enum.Material.Slate }, lobby)

	-- 사방 전통 한옥 기와 담장 (WedgePart 먹색 Slate 지붕)
	local half = 72
	for _, cfg in ipairs({
		{ pos = V3(C.X, floorY, C.Z + half), w = 148, yaw = 0 },
		{ pos = V3(C.X, floorY, C.Z - half), w = 148, yaw = 0 },
		{ pos = V3(C.X - half, floorY, C.Z), w = 148, yaw = RAD(90) },
		{ pos = V3(C.X + half, floorY, C.Z), w = 148, yaw = RAD(90) },
	}) do
		local wallCF = CF(cfg.pos) * CFrame.Angles(0, cfg.yaw, 0)
		solid({ Name = "WallBase", Size = V3(cfg.w, 3.2, 3.2), CFrame = wallCF * CF(0, 1.6, 0), Color = stone, Material = Enum.Material.Cobblestone }, lobby)
		solid({ Name = "WallBody", Size = V3(cfg.w, 7.6, 2.4), CFrame = wallCF * CF(0, 7.0, 0), Color = plaster, Material = Enum.Material.SmoothPlastic }, lobby)
		pitchedRoof(lobby, (wallCF * CF(0, 10.8, 0)).Position, cfg.w + 2, 5.6, 2.4, cfg.yaw, giwa)
	end

	------------------------------------------------ 2. SpawnLocation (남쪽 마당 중앙)
	local spawn = Instance.new("SpawnLocation")
	spawn.Name = "LobbySpawn"
	spawn.Size = V3(12, 1, 12)
	spawn.CFrame = CF(C.X, floorY + 0.3, C.Z + 38)
	spawn.Anchored = true
	spawn.Neutral = true
	spawn.Duration = 0
	spawn.Transparency = 1
	spawn.CanCollide = false
	spawn.Parent = lobby

	------------------------------------------------ 3. 북쪽 중앙: 출발 한옥 대문 & 출발 포탈 발판
	local gatePos = V3(C.X, floorY, C.Z - 54)
	local gateModel = Instance.new("Model")
	gateModel.Name = "StartGate"
	gateModel.Parent = lobby
	solid({ Name = "GateBaseL", Size = V3(4.2, 1.4, 4.2), CFrame = CF(gatePos + V3(-9.5, 0.7, 0)), Color = stone, Material = Enum.Material.Cobblestone }, gateModel)
	solid({ Name = "GateBaseR", Size = V3(4.2, 1.4, 4.2), CFrame = CF(gatePos + V3(9.5, 0.7, 0)), Color = stone, Material = Enum.Material.Cobblestone }, gateModel)
	solid({ Name = "GatePostL", Shape = Enum.PartType.Cylinder, Size = V3(18, 2.2, 2.2), CFrame = CF(gatePos + V3(-9.5, 10.4, 0)) * CFrame.Angles(0, 0, RAD(90)), Color = crimson, Material = Enum.Material.Wood }, gateModel)
	solid({ Name = "GatePostR", Shape = Enum.PartType.Cylinder, Size = V3(18, 2.2, 2.2), CFrame = CF(gatePos + V3(9.5, 10.4, 0)) * CFrame.Angles(0, 0, RAD(90)), Color = crimson, Material = Enum.Material.Wood }, gateModel)
	part({ Name = "GateBeam", Size = V3(26, 2.2, 3.6), CFrame = CF(gatePos + V3(0, 18.8, 0)), Color = timber, Material = Enum.Material.Wood }, gateModel)
	pitchedRoof(gateModel, gatePos + V3(0, 19.9, 0), 30, 11.5, 4.4, 0, giwa)
	local gateSign = part({ Name = "GateSign", Size = V3(14, 3.2, 0.6), CFrame = CF(gatePos + V3(0, 16.0, 2.0)), Color = Color3.fromRGB(28, 20, 20), Material = Enum.Material.Wood }, gateModel)
	signGui(gateSign, Enum.NormalId.Back, "출발 · 지붕 코스", brass)
	stoneLantern(lobby, gatePos + V3(-14, 0, 5), true)
	stoneLantern(lobby, gatePos + V3(14, 0, 5), true)

	-- 출발 포탈 발판 (밟거나 E키로 즉시 지붕 코스 출발)
	local portalFrame = part({ Name = "StartPortalBorder", Size = V3(16.8, 0.35, 8.8), CFrame = CF(gatePos + V3(0, 0.38, 1.5)), Color = brass, Material = Enum.Material.Metal }, gateModel)
	local portal = part({
		Name = "StartPortal",
		Size = V3(15.2, 6.0, 7.2),
		CFrame = CF(gatePos + V3(0, 3.4, 1.5)),
		Color = Color3.fromRGB(242, 196, 104),
		Material = Enum.Material.ForceField,
		Transparency = 0.72,
		CanCollide = false,
		CanTouch = true,
		CanQuery = true,
	}, gateModel)
	light(portalFrame, Color3.fromRGB(255, 208, 112), 20, 1.2)
	prompt(portal, "달리기 시작", "한옥 지붕 코스 출발", nil, true)

	------------------------------------------------ 4. 동쪽: 3D 랭킹 보드 + 명예의 전당 단상
	local eastX = C.X + 46
	local rankPav = Instance.new("Model")
	rankPav.Name = "RankingPavilion"
	rankPav.Parent = lobby
	solid({ Name = "RankBase", Size = V3(22, 1.8, 36), CFrame = CF(eastX, floorY + 0.9, C.Z - 2), Color = stone, Material = Enum.Material.Cobblestone }, rankPav)
	for _, dz in ipairs({ -15, 15 }) do
		solid({ Name = "RankPost", Size = V3(1.6, 19, 1.6), CFrame = CF(eastX + 4, floorY + 11, C.Z - 2 + dz), Color = timber, Material = Enum.Material.Wood }, rankPav)
	end
	pitchedRoof(rankPav, V3(eastX + 4, floorY + 20.5, C.Z - 2), 36, 14, 4.2, RAD(90), giwa)
	local board = part({ Name = "HallBoard", Size = V3(24, 15, 0.7), CFrame = CF(eastX + 3.2, floorY + 11.5, C.Z - 2) * CFrame.Angles(0, RAD(-90), 0), Color = Color3.fromRGB(24, 20, 26), Material = Enum.Material.Wood }, rankPav)
	part({ Name = "HallBoardFrame", Size = V3(25.2, 16.2, 0.5), CFrame = CF(eastX + 3.4, floorY + 11.5, C.Z - 2) * CFrame.Angles(0, RAD(-90), 0), Color = brass, Material = Enum.Material.Metal }, rankPav)
	local bg = Instance.new("SurfaceGui")
	bg.Name = "BoardGui"
	bg.Face = Enum.NormalId.Back
	bg.LightInfluence = 0
	bg.Brightness = 1.6
	bg.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	bg.PixelsPerStud = 30
	bg.Parent = board
	local hallAnchor = part({ Name = "HallPromptAnchor", Size = V3(4, 4, 4), CFrame = CF(eastX - 2, floorY + 5, C.Z - 2), Transparency = 1 }, rankPav)
	prompt(hallAnchor, "순위표 열기", "3D 랭킹 보드", "Leaderboard", false)

	pedestal(lobby, V3(eastX - 8, floorY + 1.8, C.Z - 32), Color3.fromRGB(238, 198, 92), "최다 우승", "Wins")
	pedestal(lobby, V3(eastX - 8, floorY + 1.8, C.Z + 28), Color3.fromRGB(118, 206, 224), "최다 후원", "Donor")

	------------------------------------------------ 5. 서쪽: 3D 스킨 미리보기 거치대 3기
	local westX = C.X - 46
	local showcaseSkins = { "skin_ninja_basic", "skin_spirit_white", "skin_gold_shogun" }
	for idx, skinId in ipairs(showcaseSkins) do
		local sz = C.Z - 18 + (idx - 1) * 18
		buildSkinStand(lobby, V3(westX, floorY, sz), skinId, RAD(-90))
	end
	stoneLantern(lobby, V3(westX + 10, floorY, C.Z - 28), true)
	stoneLantern(lobby, V3(westX + 10, floorY, C.Z + 28), true)

	------------------------------------------------ 6. 남서쪽: 한옥 상점 매대
	local shopPos = V3(C.X - 40, floorY, C.Z + 44)
	local shop = Instance.new("Model")
	shop.Name = "ShopStall"
	shop.Parent = lobby
	solid({ Name = "Counter", Size = V3(14, 3.8, 5.2), CFrame = CF(shopPos + V3(0, 1.9, 0)), Color = timber, Material = Enum.Material.WoodPlanks }, shop)
	for _, ox in ipairs({ -6.5, 6.5 }) do
		solid({ Name = "Post", Size = V3(1.1, 11, 1.1), CFrame = CF(shopPos + V3(ox, 5.5, -2.2)), Color = crimson, Material = Enum.Material.Wood }, shop)
	end
	pitchedRoof(shop, shopPos + V3(0, 11, 0), 18, 9, 3.0, 0, giwa)
	local ssign = part({ Name = "ShopSign", Size = V3(10, 2.8, 0.5), CFrame = CF(shopPos + V3(0, 9.6, -4.4)), Color = Color3.fromRGB(28, 20, 20), Material = Enum.Material.Wood }, shop)
	signGui(ssign, Enum.NormalId.Front, "한옥 상점", brass)
	prompt(part({ Name = "ShopPrompt", Size = V3(3, 3, 3), CFrame = CF(shopPos + V3(0, 4, -3)), Transparency = 1 }, shop), "상점 열기", "한옥 상점", "Shop", false)

	------------------------------------------------ 7. 남동쪽: 행운의 신사 (뽑기)
	local gachaPos = V3(C.X + 40, floorY, C.Z + 44)
	local shrine = Instance.new("Model")
	shrine.Name = "GachaShrine"
	shrine.Parent = lobby
	solid({ Name = "ShrineBase", Size = V3(14, 1.6, 14), CFrame = CF(gachaPos + V3(0, 0.8, 0)), Color = stone, Material = Enum.Material.Cobblestone }, shrine)
	for _, d in ipairs({ V3(-5.5, 0, -5.5), V3(5.5, 0, -5.5), V3(-5.5, 0, 5.5), V3(5.5, 0, 5.5) }) do
		solid({ Name = "Pillar", Size = V3(1.2, 11, 1.2), CFrame = CF(gachaPos + d + V3(0, 7.1, 0)), Color = crimson, Material = Enum.Material.Wood }, shrine)
	end
	pitchedRoof(shrine, gachaPos + V3(0, 12.6, 0), 18, 18, 4.0, 0, giwa)
	local altar = solid({ Name = "Altar", Size = V3(4.8, 3.6, 4.8), CFrame = CF(gachaPos + V3(0, 3.4, 0)), Color = timber, Material = Enum.Material.WoodPlanks }, shrine)
	local gsign = part({ Name = "GachaSign", Size = V3(10, 2.8, 0.5), CFrame = CF(gachaPos + V3(0, 10.6, -7.2)), Color = Color3.fromRGB(28, 20, 20), Material = Enum.Material.Wood }, shrine)
	signGui(gsign, Enum.NormalId.Front, "행운 뽑기", brass)
	prompt(altar, "뽑기 열기", "행운의 신사", "Gacha", false)

	------------------------------------------------ 8. 안내 현판 (RaceBoard) & 조경
	local boardPos = V3(C.X + 18, floorY, C.Z + 38)
	solid({ Name = "BoardPole", Size = V3(1.2, 9, 1.2), CFrame = CF(boardPos + V3(0, 4.5, 0)), Color = timber, Material = Enum.Material.Wood }, lobby)
	local raceBoard = part({ Name = "RaceBoard", Size = V3(14, 5.6, 0.6), CFrame = CF(boardPos + V3(0, 10.5, 0)) * CFrame.Angles(0, RAD(-20), 0), Color = Color3.fromRGB(26, 20, 22), Material = Enum.Material.Wood }, lobby)
	local rbg = Instance.new("SurfaceGui")
	rbg.Name = "BoardGui"
	rbg.Face = Enum.NormalId.Back
	rbg.LightInfluence = 0
	rbg.Brightness = 1.6
	rbg.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	rbg.PixelsPerStud = 30
	rbg.Parent = raceBoard
	local rbl = Instance.new("TextLabel")
	rbl.Name = "BoardText"
	rbl.BackgroundTransparency = 1
	rbl.Size = UDim2.fromScale(1, 1)
	rbl.Font = Enum.Font.GothamBlack
	rbl.TextScaled = true
	rbl.TextColor3 = brass
	rbl.Text = "출발 대문으로 이동하거나\n[게임 시작]을 눌러주세요!"
	rbl.Parent = rbg

	for i, pt in ipairs({
		V3(C.X - 58, floorY, C.Z - 58),
		V3(C.X + 58, floorY, C.Z - 58),
		V3(C.X - 58, floorY, C.Z + 58),
		V3(C.X + 58, floorY, C.Z + 58),
		V3(C.X - 24, floorY, C.Z - 52),
		V3(C.X + 24, floorY, C.Z - 52),
	}) do
		courtyardTree(lobby, pt, rng, i % 2 == 1)
	end
	stoneLantern(lobby, V3(C.X - 10, floorY, C.Z + 22), true)
	stoneLantern(lobby, V3(C.X + 10, floorY, C.Z + 22), true)

	local fw = Instance.new("Folder")
	fw.Name = "FireworkPoints"
	fw.Parent = lobby
	for i = 1, 6 do
		local a = (i / 6) * math.pi * 2
		local p = part({ Name = "FireworkPoint", Size = V3(1, 1, 1), CFrame = CF(C.X + math.cos(a) * 52, floorY + 2, C.Z + math.sin(a) * 52), Transparency = 1 }, fw)
		CollectionService:AddTag(p, "FireworkPoint")
	end

	return lobby
end

return LobbyBuilder
