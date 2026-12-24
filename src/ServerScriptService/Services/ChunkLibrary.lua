--[[
	ChunkLibrary.lua  (ServerScriptService.Services.ChunkLibrary)
	원작 '고군분투' 스타일의 전통 한옥 기와지붕 청크 + 보름달 밤하늘 2.5D 원경 생성기.

	- 현대 도시·네온 요소 완전 제거
	- 바닥 발판: 회색/먹색 기와, 나무 서까래, 따뜻한 회벽, 창호지 격자창, 화강암 돌기단
	- 처마 끝단: 점프 타이밍 시인성을 위한 밝은 처마 엣지 + 청사초롱(등불) + RoofEdge 태그
	- 와이어 앵커: 실제 높은 기와 누각/처마 아랫면(WireAnchor 태그)에만 체결 가능 (허공 와이어 금지)
	- 원경: 어두운 산 능선 + 한옥 기와지붕 실루엣 + 따뜻한 주황빛 창문/초롱불 + 풍등
]]

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Modules = ReplicatedStorage:WaitForChild("Modules")
local Config = require(Modules.Config)
local Themes = require(Modules.Themes)
local AssetConfig = require(Modules.AssetConfig)
local AssetLoader = require(Modules.AssetLoader)
AssetLoader.EnsureFolders()

local V3 = Vector3.new
local CF = CFrame.new
local RAD = math.rad

local ChunkLibrary = {}

------------------------------------------------------------------------
-- part helpers
------------------------------------------------------------------------
local function part(props: { [string]: any }, parent: Instance): BasePart
	local className = props.ClassName or "Part"
	local p = Instance.new(className) :: any
	p.Anchored = true
	p.CanCollide = false
	p.CanTouch = false
	p.CanQuery = false
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Material = Enum.Material.SmoothPlastic
	for k, v in pairs(props) do
		if k ~= "ClassName" then
			p[k] = v
		end
	end
	p.Parent = parent
	return p
end
ChunkLibrary.Part = part

local function solid(props: { [string]: any }, parent: Instance): BasePart
	props.CanCollide = true
	props.CanQuery = true
	props.CanTouch = true
	return part(props, parent)
end

local function signGui(p: BasePart, face: Enum.NormalId, text: string, color: Color3, font: Enum.Font?)
	local gui = Instance.new("SurfaceGui")
	gui.Face = face
	gui.LightInfluence = 0
	gui.Brightness = 2.2
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 30
	gui.Parent = p
	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.Size = UDim2.fromScale(1, 1)
	label.Text = text
	label.TextScaled = true
	label.Font = font or Enum.Font.GothamBlack
	label.TextColor3 = color
	label.Parent = gui
	local stroke = Instance.new("UIStroke")
	stroke.Color = color:Lerp(Color3.new(0, 0, 0), 0.65)
	stroke.Thickness = 3
	stroke.Parent = label
	return gui
end
ChunkLibrary.SignGui = signGui

------------------------------------------------------------------------
-- context
------------------------------------------------------------------------
local Context = {}
Context.__index = Context

function ChunkLibrary.NewContext(theme: any, rng: Random, folder: Instance, anchorFolder: Instance)
	local ctx = setmetatable({
		Theme = theme,
		Rng = rng,
		Folder = folder,
		AnchorFolder = anchorFolder,
		Coins = {} :: { { Pos: Vector3, Kind: string } },
		SafeSpots = {} :: { Vector3 },
		LightBudget = 0,
	}, Context)
	return ctx
end

function Context:Pick(list: { any }): any
	return list[self.Rng:NextInteger(1, #list)]
end

function Context:Coin(pos: Vector3, kind: string?)
	table.insert(self.Coins, { Pos = pos, Kind = kind or "Normal" })
end

function Context:CoinLine(a: Vector3, b: Vector3, count: number, kind: string?)
	count = math.max(count, 1)
	for i = 0, count - 1 do
		local t = count == 1 and 0.5 or i / (count - 1)
		self:Coin(a:Lerp(b, t), kind)
	end
end

-- arc upward (height > 0) or a hanging smile-curve (height < 0)
function Context:CoinArc(a: Vector3, b: Vector3, height: number, count: number, kind: string?)
	for i = 0, count - 1 do
		local t = count == 1 and 0.5 or i / (count - 1)
		local p = a:Lerp(b, t)
		self:Coin(p + V3(0, math.sin(t * math.pi) * height, 0), kind)
	end
end

function Context:Safe(pos: Vector3)
	table.insert(self.SafeSpots, pos)
end

function Context:Light(parent: Instance, color: Color3, range: number, brightness: number)
	local l = Instance.new("PointLight")
	l.Color = color
	l.Range = range
	l.Brightness = brightness
	l.Shadows = false
	l.Parent = parent
	return l
end

function Context:NextTop(prev: number, minDelta: number, maxDelta: number): number
	local h = prev + self.Rng:NextInteger(minDelta, maxDelta)
	h = math.min(h, prev + 4)
	return math.clamp(h, -10, 18)
end

------------------------------------------------------------------------
-- 전통 청사초롱 (Cheongsachorong — blue & red silk lantern)
------------------------------------------------------------------------
local function tagAnchorGlow(p: BasePart, baseCol: Color3, anchorPos: Vector3)
	p:SetAttribute("BaseColor", baseCol)
	p:SetAttribute("AnchorPos", anchorPos)
	CollectionService:AddTag(p, "AnchorGlow")
end

function Context:Cheongsachorong(pos: Vector3, parent: Instance, scale: number?, withLight: boolean?, anchorPos: Vector3?)
	local t = self.Theme
	local s = scale or 1.0
	local timber = t.TimberColor or Color3.fromRGB(68, 42, 28)
	local redSilk = Color3.fromRGB(118, 56, 52)
	local warmHanji = Color3.fromRGB(152, 114, 78)

	local pivotPos = pos + V3(0, 2.75 * s, 0)
	local lanternModel = Instance.new("Model")
	lanternModel.Name = "SwayLantern"
	lanternModel:SetAttribute("Phase", self.Rng:NextNumber() * math.pi * 2)
	local pivotPart = part({ Name = "LanternPivot", Size = V3(0.2, 0.2, 0.2), CFrame = CF(pivotPos), Transparency = 1, CastShadow = false }, lanternModel)
	lanternModel.PrimaryPart = pivotPart
	lanternModel.Parent = parent
	CollectionService:AddTag(lanternModel, "SwayLantern")

	-- 끈 & 나무 등불 틀
	part({ Name = "LanternCord", Size = V3(0.14 * s, 1.8 * s, 0.14 * s), CFrame = CF(pos + V3(0, 1.85 * s, 0)), Color = timber, Material = Enum.Material.Wood, CastShadow = false }, lanternModel)
	part({ Name = "LanternCapT", Shape = Enum.PartType.Cylinder, Size = V3(0.28 * s, 1.48 * s, 1.48 * s), CFrame = CF(pos + V3(0, 0.96 * s, 0)) * CFrame.Angles(0, 0, RAD(90)), Color = timber, Material = Enum.Material.Wood, CastShadow = false }, lanternModel)
	part({ Name = "LanternCapB", Shape = Enum.PartType.Cylinder, Size = V3(0.28 * s, 1.48 * s, 1.48 * s), CFrame = CF(pos + V3(0, -0.96 * s, 0)) * CFrame.Angles(0, 0, RAD(90)), Color = timber, Material = Enum.Material.Wood, CastShadow = false }, lanternModel)
	-- 채도·밝기를 낮춘 은은한 배경 등불 몸통 (코인 시인성 방해 방지)
	local midBand = part({ Name = "LanternCore", Shape = Enum.PartType.Cylinder, Size = V3(1.68 * s, 1.38 * s, 1.38 * s), CFrame = CF(pos) * CFrame.Angles(0, 0, RAD(90)), Color = warmHanji, Material = Enum.Material.SmoothPlastic, Transparency = 0.18, CastShadow = false }, lanternModel)
	local trimBand = part({ Name = "LanternTrim", Shape = Enum.PartType.Cylinder, Size = V3(0.22 * s, 1.46 * s, 1.46 * s), CFrame = CF(pos) * CFrame.Angles(0, 0, RAD(90)), Color = redSilk, Material = Enum.Material.Fabric, CastShadow = false }, lanternModel)
	-- 차분한 실 술
	part({ Name = "LanternTassel", Size = V3(0.18 * s, 0.72 * s, 0.18 * s), CFrame = CF(pos + V3(0, -1.38 * s, 0)), Color = redSilk, Material = Enum.Material.Fabric, CastShadow = false }, lanternModel)

	if anchorPos then
		tagAnchorGlow(midBand, warmHanji, anchorPos)
		tagAnchorGlow(trimBand, redSilk, anchorPos)
	end

	if withLight then
		local l = self:Light(midBand, Color3.fromRGB(224, 158, 96), 8 * s, 0.36)
		if anchorPos then
			l:SetAttribute("BaseBrightness", 0.36)
			l:SetAttribute("AnchorPos", anchorPos)
			CollectionService:AddTag(l, "AnchorLight")
		end
	end
	return midBand
end

------------------------------------------------------------------------
-- 전통 한옥 기와지붕 건물 (경사진 WedgePart 먹색 Slate 기와 + WoodPlanks 처마 + RoofEdge)
------------------------------------------------------------------------
local HANOK_GLYPHS = { "風", "月", "疾", "走", "夜", "雲", "龍", "忍", "空", "飛" }

function Context:Building(x0: number, len: number, top: number, _opts: { [string]: any }?)
	local t = self.Theme
	local rng = self.Rng
	local m = Instance.new("Model")
	m.Name = "HanokBuilding"
	m.Parent = self.Folder
	local xc = x0 + len / 2
	local timber = t.TimberColor or Color3.fromRGB(68, 42, 28)
	local rafterCol = t.RafterColor or Color3.fromRGB(98, 62, 38)
	local ridgeCap = t.RidgeColor or Color3.fromRGB(218, 230, 246)
	local eaveHighlight = t.EaveTipColor or Color3.fromRGB(228, 236, 248)
	local topGiwa = t.RoofColor or Color3.fromRGB(136, 154, 182)
	local slopeGiwa = t.RoofTileColor or Color3.fromRGB(92, 110, 140)
	local ribGiwa = topGiwa:Lerp(Color3.fromRGB(210, 224, 246), 0.34)

	-- 1·2순위: ReplicatedStorage/Assets/Roofs 또는 AssetConfig.Roofs 커스텀 3D 모델 자동 적용
	local tierKey = len <= 32 and "Short" or (len <= 60 and "Medium" or "Long")
	local customRoof = AssetLoader.Resolve("Roofs", { tierKey, "Default" }, { AllowAny = true, Rng = rng })
	if customRoof then
		-- 삼각형 메시 단차로 발이 걸리지 않도록 정확한 Y = top 투명 충돌 발판 유지
		solid({ Name = "Roof", Size = V3(len, 2, 8.6), CFrame = CF(xc, top - 1, 0), Transparency = 1 }, m)

		local baseTile = AssetLoader.WrapAsModel(customRoof, "CustomRoofTile")
		for _, d in ipairs(baseTile:GetDescendants()) do
			if d:IsA("BasePart") then
				d.Anchored = true
				d.CanCollide = false
				d.CanQuery = false
				d.CanTouch = false
			end
		end
		local bbCF, bbSize = baseTile:GetBoundingBox()
		local dy = top - (bbCF.Position.Y + bbSize.Y * 0.5)
		local autoTile = AssetConfig.Options and AssetConfig.Options.AutoTileRoofs ~= false
		local count = 1
		if autoTile and bbSize.X > 1 and len > bbSize.X * 1.35 then
			count = math.max(1, math.round(len / bbSize.X))
		end
		local stepX = len / count
		for i = 1, count do
			local tile = (i == 1) and baseTile or baseTile:Clone()
			local targetX = x0 + (i - 0.5) * stepX
			local pivot = tile:GetPivot()
			local offset = Vector3.new(targetX - bbCF.Position.X, dy, -bbCF.Position.Z)
			tile:PivotTo(pivot + offset)
			tile.Parent = m
		end

		local leadEdgePos = V3(x0 + 0.5, top + 0.15, 0)
		local roofEdgeHook = part({ Name = "RoofEdgeHook", Size = V3(1, 1, 1), CFrame = CF(leadEdgePos), Transparency = 1 }, m)
		CollectionService:AddTag(roofEdgeHook, "RoofEdge")
		self:Safe(V3(x0 + math.min(8, len / 2), top + 3.5, 0))
		return m
	end

	-- 3순위 폴백: 달빛을 받아 또렷한 청회색 한옥 기와(Slate) + 나무 처마(WoodPlanks) + 은은한 초롱불
	-- 1. 밟고 달리는 밝은 청회색 한옥 기와 상판 (충돌면 정확히 Y = top)
	solid({ Name = "Roof", Size = V3(len, 2, 8.6), CFrame = CF(xc, top - 1, 0), Color = topGiwa, Material = Enum.Material.Slate }, m)
	-- 뒷면 전통 용마루 (푸른 밤하늘에서 지붕 실루엣을 선명하게 분리)
	part({ Name = "Yongmaru", Size = V3(len + 1.8, 0.72, 1.35), CFrame = CF(xc, top + 0.24, -3.75), Color = ridgeCap, Material = Enum.Material.Slate }, m)
	-- 앞면 지붕선 기와 단차
	part({ Name = "FrontEdgeTrim", Size = V3(len + 1.8, 0.42, 0.65), CFrame = CF(xc, top - 0.14, 4.3), Color = topGiwa:Lerp(Color3.fromRGB(232, 240, 255), 0.42), Material = Enum.Material.Slate }, m)

	-- 2. 경사진 2단 한옥 기와 경사면 (WedgePart + 촘촘한 수키와 골)
	part({ ClassName = "WedgePart", Name = "SlopeFrontUpper", Size = V3(len + 3.4, 3.8, 6.2), CFrame = CF(xc, top - 2.4, 7.2) * CFrame.Angles(0, math.pi, 0), Color = topGiwa:Lerp(slopeGiwa, 0.45), Material = Enum.Material.Slate }, m)
	part({ ClassName = "WedgePart", Name = "SlopeFrontLower", Size = V3(len + 4.4, 3.6, 7.4), CFrame = CF(xc, top - 5.9, 12.2) * CFrame.Angles(0, math.pi, 0), Color = slopeGiwa, Material = Enum.Material.Slate }, m)
	part({ ClassName = "WedgePart", Name = "SlopeBack", Size = V3(len + 3.6, 7.2, 11.4), CFrame = CF(xc, top - 4.6, -9.8), Color = slopeGiwa, Material = Enum.Material.Slate }, m)

	local ribStep = 2.6
	local ribCount = math.max(5, math.floor((len + 2.8) / ribStep))
	local slopeLen = math.sqrt(6.8 * 6.8 + 11.6 * 11.6)
	local slopePitch = math.atan2(6.8, 11.6)
	for i = 0, ribCount do
		local rx = (x0 - 1.4) + (i / ribCount) * (len + 2.8)
		part({
			Name = "GiwaRib",
			Size = V3(0.42, 0.5, slopeLen),
			CFrame = CF(rx, top - 4.05, 9.85) * CFrame.Angles(-slopePitch, 0, 0),
			Color = ribGiwa,
			Material = Enum.Material.Slate,
		}, m)
	end

	-- 3. 나무 처마·서까래(WoodPlanks/Wood) + 곡선 처마 끝단
	part({ Name = "EaveBeam", Size = V3(len + 4.8, 1.15, 1.7), CFrame = CF(xc, top - 8.15, 15.65), Color = timber, Material = Enum.Material.Wood }, m)
	part({ Name = "EaveSoffit", Size = V3(len + 4.0, 0.55, 5.2), CFrame = CF(xc, top - 7.95, 13.0), Color = timber:Lerp(rafterCol, 0.4), Material = Enum.Material.WoodPlanks }, m)

	local rafterCount = math.max(5, math.floor((len + 2) / 2.6))
	for i = 0, rafterCount do
		local rx = (x0 - 1.0) + (i / rafterCount) * (len + 2.0)
		part({
			Name = "Rafter",
			Shape = Enum.PartType.Cylinder,
			Size = V3(4.8, 0.62, 0.62),
			CFrame = CF(rx, top - 8.45, 13.8) * CFrame.Angles(0, RAD(90), 0),
			Color = rafterCol,
			Material = Enum.Material.WoodPlanks,
		}, m)
	end

	-- 양쪽 처마 끝단: 위로 치켜올라간 곡선 처마(귀솟음/추녀) + 차분한 망와 + 은은한 등불
	for _, side in ipairs({ -1, 1 }) do
		local ex = xc + side * (len / 2 + 1.8)
		-- 상단 용마루 끝단 위로 들림 (비충돌)
		part({
			ClassName = "WedgePart",
			Name = "UpturnedRidge",
			Size = V3(2.8, 1.5, 1.6),
			CFrame = CF(xc + side * (len / 2 + 1.1), top + 0.85, -3.75) * CFrame.Angles(0, RAD(side * 90), RAD(side * -18)),
			Color = ridgeCap,
			Material = Enum.Material.Slate,
		}, m)
		-- 상단 기와 처마 끝 살짝 들림 (2.5D 옆면 네모 판자 느낌 제거, 충돌면 Roof 무변경)
		part({
			Name = "UpturnedTopEave",
			Size = V3(3.4, 0.55, 9.2),
			CFrame = CF(xc + side * (len / 2 + 1.25), top + 0.32, 0.2) * CFrame.Angles(0, 0, RAD(side * 19)),
			Color = topGiwa,
			Material = Enum.Material.Slate,
		}, m)
		-- 하단 처마 추녀 서까래 + 크게 말려 올라간 기와 날개
		part({
			Name = "ChunyeoBeam",
			Size = V3(3.6, 0.55, 1.1),
			CFrame = CF(ex + side * 0.6, top - 7.3, 15.3) * CFrame.Angles(0, 0, RAD(side * 22)),
			Color = rafterCol,
			Material = Enum.Material.WoodPlanks,
		}, m)
		part({
			ClassName = "WedgePart",
			Name = "EaveSweep",
			Size = V3(2.6, 3.6, 4.4),
			CFrame = CF(ex + side * 1.1, top - 5.9, 15.2) * CFrame.Angles(0, RAD(side * 90), RAD(side * -24)),
			Color = slopeGiwa,
			Material = Enum.Material.Slate,
		}, m)
		part({
			ClassName = "WedgePart",
			Name = "UpturnedEaveTip",
			Size = V3(1.8, 2.2, 3.0),
			CFrame = CF(ex + side * 2.2, top - 4.7, 15.3) * CFrame.Angles(0, RAD(side * 90), RAD(side * -30)),
			Color = ridgeCap,
			Material = Enum.Material.Slate,
		}, m)
		-- 점프 타이밍 구분을 위한 차분한 기와 끝단 마감
		part({
			Name = "EaveEdgeHighlight",
			Size = V3(2.2, 0.24, 8.8),
			CFrame = CF(xc + side * (len / 2 - 1.1), top + 0.05, 0),
			Color = eaveHighlight,
			Material = Enum.Material.Slate,
		}, m)
		part({ Name = "MangwaLower", Size = V3(1.4, 1.8, 1.8), CFrame = CF(ex, top - 6.0, 15.2), Color = eaveHighlight, Material = Enum.Material.Slate }, m)
		part({ Name = "MangwaRoof", Size = V3(1.3, 2.1, 2.0), CFrame = CF(xc + side * (len / 2 - 0.3), top + 0.9, -3.7), Color = eaveHighlight, Material = Enum.Material.Slate }, m)
		part({ Name = "CornerRidge", Size = V3(1.1, 1.0, slopeLen + 1.4), CFrame = CF(ex - side * 0.8, top - 3.9, 9.6) * CFrame.Angles(-slopePitch, RAD(side * 6), 0), Color = slopeGiwa:Lerp(topGiwa, 0.5), Material = Enum.Material.Slate }, m)

		local lanternPos = V3(xc + side * (len / 2 - 0.4), top + 2.4, -4.6)
		part({ Name = "EdgePost", Size = V3(0.45, 4.6, 0.45), CFrame = CF(lanternPos.X, top + 2.2, -4.6), Color = timber, Material = Enum.Material.Wood }, m)
		part({ Name = "EdgeArm", Size = V3(0.35, 0.35, 1.5), CFrame = CF(lanternPos.X, top + 4.4, -3.9), Color = timber, Material = Enum.Material.Wood }, m)
		self:Cheongsachorong(V3(lanternPos.X, top + 2.7, -3.3), m, 0.68, side == 1)
	end

	-- 실제 한옥 지붕 처마 끝(RoofEdge) 와이어 체결 지점 (황동 고리 Metal, 비네온)
	local leadEdgePos = V3(x0 + 0.5, top + 0.15, 0)
	local roofEdgeHook = part({ Name = "RoofEdgeHook", Size = V3(1, 1, 1), CFrame = CF(leadEdgePos), Transparency = 1 }, m)
	CollectionService:AddTag(roofEdgeHook, "RoofEdge")
	local edgePin = part({ Name = "RoofEdgePin", Shape = Enum.PartType.Cylinder, Size = V3(1.8, 0.85, 0.85), CFrame = CF(x0 + 0.3, top - 0.1, 4.4) * CFrame.Angles(0, RAD(90), 0), Color = Color3.fromRGB(196, 154, 78), Material = Enum.Material.Metal }, m)
	tagAnchorGlow(edgePin, Color3.fromRGB(196, 154, 78), leadEdgePos)

	-- 4. 달빛 한옥 벽면 + 목재 기둥 + 간헐적 따뜻한 주황빛 창호지 문
	local darkWallCol = Color3.fromRGB(78, 82, 96)
	local darkTimberCol = Color3.fromRGB(58, 40, 30)
	local wallTop = top - 8.2
	local wallH = 22
	part({ Name = "PlasterWall", Size = V3(len - 2.6, wallH, 17.6), CFrame = CF(xc, wallTop - wallH / 2, 0), Color = darkWallCol, Material = Enum.Material.SmoothPlastic, Reflectance = 0 }, m)
	for _, wy in ipairs({ wallTop - 0.8, wallTop - 7.5, wallTop - wallH + 0.8 }) do
		part({ Name = "Beam", Size = V3(len - 2.2, 1.1, 18.2), CFrame = CF(xc, wy, 0), Color = darkTimberCol, Material = Enum.Material.WoodPlanks }, m)
	end

	local bays = math.max(1, math.floor((len - 3) / 13))
	local bayW = (len - 3) / bays
	for b = 0, bays do
		local px = x0 + 1.5 + b * bayW
		part({ Name = "Pillar", Size = V3(1.3, wallH + 0.5, 1.3), CFrame = CF(px, wallTop - wallH / 2, 9.0), Color = darkTimberCol, Material = Enum.Material.Wood }, m)
		part({ Name = "Plinth", Size = V3(1.8, 1.4, 1.8), CFrame = CF(px, wallTop - wallH + 0.3, 9.0), Color = Color3.fromRGB(96, 92, 88), Material = Enum.Material.Cobblestone }, m)
	end
	local litPlaced = 0
	local forceLitBay = (len >= 40) and rng:NextInteger(0, bays - 1) or -1
	for b = 0, bays - 1 do
		local isForced = (b == forceLitBay)
		local hasDoor = isForced or (bays == 1) or (rng:NextNumber() < 0.65)
		if hasDoor then
			local bx = x0 + 1.5 + (b + 0.5) * bayW
			local lit = isForced or (rng:NextNumber() < 0.55)
			if lit then
				litPlaced += 1
			end
			local dw = bayW * 0.62
			local dh = 12.0
			local dy = wallTop - 14.4
			part({ Name = "DoorFrame", Size = V3(dw + 1.0, dh + 1.0, 0.5), CFrame = CF(bx, dy, 8.95), Color = darkTimberCol, Material = Enum.Material.Wood }, m)
			local paper = part({
				Name = "Changhoji",
				Size = V3(dw, dh, 0.35),
				CFrame = CF(bx, dy, 9.1),
				Color = lit and Color3.fromRGB(168, 102, 48) or Color3.fromRGB(34, 30, 28),
				Material = lit and Enum.Material.Neon or Enum.Material.SmoothPlastic,
				Transparency = lit and 0.06 or 0,
				CastShadow = false,
				Reflectance = 0,
			}, m)
			if lit and litPlaced <= 2 then
				local sl = Instance.new("SurfaceLight")
				sl.Face = Enum.NormalId.Back
				sl.Color = Color3.fromRGB(255, 172, 92)
				sl.Brightness = 0.45
				sl.Range = 8
				sl.Shadows = false
				sl.Parent = paper
			end
			for _, ox in ipairs({ -dw * 0.25, 0, dw * 0.25 }) do
				part({ Name = "LatticeV", Size = V3(0.22, dh, 0.25), CFrame = CF(bx + ox, dy, 9.3), Color = darkTimberCol, Material = Enum.Material.Wood }, m)
			end
			for _, oy in ipairs({ -dh * 0.28, 0, dh * 0.28 }) do
				part({ Name = "LatticeH", Size = V3(dw, 0.22, 0.25), CFrame = CF(bx, dy + oy, 9.3), Color = darkTimberCol, Material = Enum.Material.Wood }, m)
			end
		end
	end

	-- 5. 대청마루 + 화강암 돌기단 석축
	local maruY = wallTop - wallH - 0.6
	part({ Name = "MaruDeck", Size = V3(len + 0.4, 1.3, 21.4), CFrame = CF(xc, maruY, 1.2), Color = Color3.fromRGB(92, 60, 38), Material = Enum.Material.WoodPlanks }, m)
	part({ Name = "StoneTerrace1", Size = V3(len + 3.2, 5.4, 24.4), CFrame = CF(xc, maruY - 3.3, 1.6), Color = Color3.fromRGB(122, 120, 114), Material = Enum.Material.Cobblestone }, m)
	part({ Name = "StoneTerrace2", Size = V3(len + 6.0, 6.2, 27.2), CFrame = CF(xc, maruY - 9.1, 2.0), Color = t.BaseColor, Material = Enum.Material.Cobblestone }, m)
	part({ Name = "FoundationCliff", Size = V3(len + 2.0, 125, 22), CFrame = CF(xc, maruY - 74.5, 0.5), Color = Color3.fromRGB(42, 54, 78), Material = Enum.Material.Slate }, m)

	-- 처마 밑 은은한 주황빛 초롱불
	local lanternCount = math.max(1, math.floor(len / 34))
	for i = 1, lanternCount do
		local lx = x0 + (i - 0.5) * (len / lanternCount)
		self:Cheongsachorong(V3(lx, top - 11.2, 15.7), m, 0.78, i == 1)
	end

	-- 한자 현판/족자 (선택)
	if len >= 34 and rng:NextNumber() < 0.45 then
		local banner = part({ Name = "Banner", Size = V3(3.2, 8.2, 0.3), CFrame = CF(x0 + 1.5 + bayW, wallTop - 7.5, 10.0), Color = t.AccentColor, Material = Enum.Material.Fabric }, m)
		signGui(banner, Enum.NormalId.Back, self:Pick(HANOK_GLYPHS), Color3.fromRGB(242, 224, 188), Enum.Font.GothamBlack)
	end

	self:Safe(V3(x0 + math.min(8, len / 2), top + 3.5, 0))
	return m
end

------------------------------------------------------------------------
-- 전통 목조 망루 처마 (공중 거대 네온 탑 제거, 차분한 기와·목조 구조)
------------------------------------------------------------------------
function Context:PagodaTower(x: number, eaveY: number, z: number, tiers: number, baseW: number, parent: Instance)
	local t = self.Theme
	local roofCol = t.RoofTileColor or Color3.fromRGB(38, 42, 54)
	local timber = t.TimberColor or Color3.fromRGB(74, 46, 30)
	local wallCol = Color3.fromRGB(164, 154, 138)

	local m = Instance.new("Model")
	m.Name = "WoodenWatchEave"
	m.Parent = parent

	local cappedTiers = math.min(tiers, 2)
	local tierH = 6.0
	local roofH = 1.8
	local totalBodyH = cappedTiers * (tierH + roofH)
	local baseY = eaveY - totalBodyH + 3.5

	part({ Name = "StoneBase", Size = V3(baseW + 3, 92, baseW + 3), CFrame = CF(x, baseY - 46, z), Color = Color3.fromRGB(84, 84, 90), Material = Enum.Material.Cobblestone }, m)
	local y = baseY
	for k = 0, cappedTiers - 1 do
		local w = math.max(baseW - k * 2.4, 7)
		local eaveW = w + 6.4
		part({ Name = "WallCore", Size = V3(w - 1.2, tierH - 0.6, w - 1.2), CFrame = CF(x, y + tierH / 2, z), Color = wallCol, Material = Enum.Material.SmoothPlastic }, m)
		for _, sx in ipairs({ -1, 1 }) do
			for _, sz in ipairs({ -1, 1 }) do
				part({ Name = "Col", Size = V3(1.1, tierH, 1.1), CFrame = CF(x + sx * (w / 2 - 0.5), y + tierH / 2, z + sz * (w / 2 - 0.5)), Color = timber, Material = Enum.Material.Wood }, m)
			end
		end
		y += tierH
		part({ ClassName = "WedgePart", Name = "EaveRoofF", Size = V3(eaveW, roofH + 1.4, eaveW / 2), CFrame = CF(x, y + (roofH + 1.4) / 2, z + eaveW / 4) * CFrame.Angles(0, math.pi, 0), Color = roofCol, Material = Enum.Material.Slate }, m)
		part({ ClassName = "WedgePart", Name = "EaveRoofB", Size = V3(eaveW, roofH + 1.4, eaveW / 2), CFrame = CF(x, y + (roofH + 1.4) / 2, z - eaveW / 4), Color = roofCol, Material = Enum.Material.Slate }, m)
		y += roofH + 1.0
	end
	return m
end

------------------------------------------------------------------------
-- 와이어 앵커: 전통 목조 한옥 처마 지지대 (WireAnchor 태그, 비네온 황동 고리)
------------------------------------------------------------------------
function Context:Anchor(pos: Vector3, _withTower: boolean?)
	local t = self.Theme
	local timber = t.TimberColor or Color3.fromRGB(68, 42, 28)
	local rafterCol = t.RafterColor or Color3.fromRGB(98, 62, 38)
	local roofCol = t.RoofTileColor or Color3.fromRGB(38, 42, 54)
	local brassCol = Color3.fromRGB(204, 162, 82)

	local m = Instance.new("Model")
	m.Name = "WireAnchor"
	m.Parent = self.AnchorFolder

	local hook = part({ Name = "Hook", Size = V3(1, 1, 1), CFrame = CF(pos), Transparency = 1 }, m)
	CollectionService:AddTag(hook, "WireAnchor")
	m.PrimaryPart = hook

	-- 1·2순위: ReplicatedStorage/Assets/Roofs/WireAnchor 또는 AssetConfig.Roofs.WireAnchor
	local customAnchor = AssetLoader.Resolve("Roofs", { "WireAnchor" }, { AllowAny = false })
	if customAnchor then
		local model = AssetLoader.WrapAsModel(customAnchor, "CustomWireAnchor")
		for _, d in ipairs(model:GetDescendants()) do
			if d:IsA("BasePart") then
				d.Anchored = true
				d.CanCollide = false
				d.CanQuery = false
				d.CanTouch = false
			end
		end
		model:PivotTo(CF(pos))
		model.Parent = m
		return hook
	end

	-- 3순위 폴백: 어두운 황동 고리 (눈부신 Neon 제거, 사거리 접근 시 은은하게 강조)
	for i = 1, 8 do
		local a = (i / 8) * math.pi * 2
		local seg = part({
			Name = "BrassHookRing",
			Size = V3(0.32, 0.78, 0.32),
			CFrame = CF(pos) * CFrame.Angles(0, 0, a) * CF(0, 0.95, 0),
			Color = brassCol,
			Material = Enum.Material.Metal,
		}, m)
		tagAnchorGlow(seg, brassCol, pos)
	end

	-- 아담한 목조 처마 & 경사진 기와 소지붕 (WedgePart + Slate/WoodPlanks)
	local eaveY = pos.Y + 2.8
	part({ Name = "EaveBeamArm", Size = V3(7.4, 0.85, 3.8), CFrame = CF(pos.X, eaveY, 0), Color = timber, Material = Enum.Material.WoodPlanks }, m)
	part({ ClassName = "WedgePart", Name = "EaveRoofF", Size = V3(9.4, 2.2, 3.0), CFrame = CF(pos.X, eaveY + 1.5, 1.5) * CFrame.Angles(0, math.pi, 0), Color = roofCol, Material = Enum.Material.Slate }, m)
	part({ ClassName = "WedgePart", Name = "EaveRoofB", Size = V3(9.4, 2.2, 3.0), CFrame = CF(pos.X, eaveY + 1.5, -1.5), Color = roofCol, Material = Enum.Material.Slate }, m)
	part({ Name = "EaveRidgeCap", Size = V3(9.8, 0.45, 0.95), CFrame = CF(pos.X, eaveY + 2.65, 0), Color = Color3.fromRGB(168, 164, 156), Material = Enum.Material.Slate }, m)

	-- 처마 아래 은은한 주황 초롱불 1개
	self:Cheongsachorong(pos + V3(0, 1.55, 0), m, 0.82, true, pos)

	-- 뒤쪽(z = -12)에 자연스럽게 서 있는 목조 지지 기둥 (공중 부유감 제거!)
	local postZ = -12
	part({ Name = "BackPillar", Size = V3(1.5, 58, 1.5), CFrame = CF(pos.X, eaveY - 28.5, postZ), Color = timber, Material = Enum.Material.Wood }, m)
	part({ Name = "CantileverBeam", Size = V3(1.25, 1.0, math.abs(postZ) + 2), CFrame = CF(pos.X, eaveY + 0.15, postZ / 2), Color = rafterCol, Material = Enum.Material.WoodPlanks }, m)
	part({ Name = "SupportBrace", Size = V3(0.85, 0.85, 9), CFrame = CF(pos.X, eaveY - 2.6, postZ * 0.6) * CFrame.Angles(RAD(32), 0, 0), Color = timber, Material = Enum.Material.Wood }, m)

	return hook
end

------------------------------------------------------------------------
-- 전통 장애물 (한옥 목재 궤짝 & 장독) & 황금 가속 고리
------------------------------------------------------------------------
function Context:Obstacle(x: number, top: number)
	local t = self.Theme
	local m = Instance.new("Model")
	m.Name = "Obstacle"
	m.Parent = self.Folder
	local hit = part({ Name = "Hitbox", Size = V3(3.6, 5.0, 6), CFrame = CF(x, top + 2.5, 0), Transparency = 1, CanQuery = true }, m)
	CollectionService:AddTag(hit, "Obstacle")

	-- 1·2순위: ReplicatedStorage/Assets/Obstacles 또는 AssetConfig.Obstacles 커스텀 모델
	local customObs = AssetLoader.Resolve("Obstacles", { "Default", "Crate", "Jar" }, { AllowAny = true, Rng = self.Rng })
	if customObs then
		local obsModel = AssetLoader.WrapAsModel(customObs, "CustomObstacle")
		for _, d in ipairs(obsModel:GetDescendants()) do
			if d:IsA("BasePart") then
				d.Anchored = true
				d.CanCollide = false
				d.CanQuery = false
				d.CanTouch = false
			end
		end
		local bbCF, bbSize = obsModel:GetBoundingBox()
		local dy = top - (bbCF.Position.Y - bbSize.Y * 0.5)
		local pivot = obsModel:GetPivot()
		obsModel:PivotTo(pivot + Vector3.new(x - bbCF.Position.X, dy, -bbCF.Position.Z))
		obsModel.Parent = m
		return hit
	end

	-- 3순위 폴백: 목재 궤짝 (비네온 부적)
	part({ Name = "Crate", Size = V3(3.6, 3.3, 4.4), CFrame = CF(x, top + 1.65, 0) * CFrame.Angles(0, RAD(self.Rng:NextNumber(-8, 8)), 0), Color = t.ObstacleColor, Material = Enum.Material.WoodPlanks }, m)
	part({ Name = "CrateTop", Size = V3(2.5, 2.1, 3.0), CFrame = CF(x + 0.2, top + 4.35, 0) * CFrame.Angles(0, RAD(self.Rng:NextNumber(-18, 18)), 0), Color = t.ObstacleColor:Lerp(Color3.new(1, 1, 1), 0.14), Material = Enum.Material.WoodPlanks }, m)
	part({ Name = "TalismanSeal", Size = V3(1.1, 1.5, 0.12), CFrame = CF(x, top + 1.8, 2.25), Color = Color3.fromRGB(224, 184, 72), Material = Enum.Material.SmoothPlastic }, m)
	return hit
end

function Context:BoostRing(pos: Vector3)
	local m = Instance.new("Model")
	m.Name = "BoostRing"
	m.Parent = self.Folder
	local center = part({ Name = "Center", Size = V3(1, 1, 1), CFrame = CF(pos), Transparency = 1 }, m)
	CollectionService:AddTag(center, "BoostRing")
	local segments = 16
	local r = 4.6
	for i = 1, segments do
		local a = (i / segments) * math.pi * 2
		part({
			Name = "Seg",
			Size = V3(0.55, r * 2 * math.pi / segments * 1.05, 0.55),
			CFrame = CF(pos) * CFrame.Angles(0, 0, a) * CF(r, 0, 0),
			Color = Color3.fromRGB(255, 212, 74),
			Material = Enum.Material.Neon,
		}, m)
	end
	self:Light(center, Color3.fromRGB(255, 200, 74), 14, 1.8)
	return center
end

------------------------------------------------------------------------
-- CHUNKS (감속된 고군분투 템포 & 실제 처마/누각 앵커 간격에 맞춘 코스 설계)
------------------------------------------------------------------------
local Chunks = {}

Chunks.Hops = {
	Weight = 3.2,
	Build = function(ctx, x: number, top: number)
		local rng = ctx.Rng
		local n = rng:NextInteger(3, 5)
		local heights = { top }
		for i = 2, n do
			-- 낮은 지붕 ↔ 높은 지붕 고군분투 리듬 (-4 ~ +6)
			local delta = (i % 2 == 0) and rng:NextInteger(2, 6) or rng:NextInteger(-4, 2)
			heights[i] = math.clamp(heights[i - 1] + delta, -10, 18)
		end
		local cx = x
		for i = 1, n do
			local len = rng:NextInteger(24, 38)
			local h = heights[i]
			ctx:Building(cx, len, h)
			ctx:CoinLine(V3(cx + 5, h + 3, 0), V3(cx + len - 6, h + 3, 0), math.floor(len / 6), "Normal")
			local gap = rng:NextInteger(9, 14)
			if i < n then
				-- 점프 정점의 고득점 은화
				ctx:CoinArc(V3(cx + len - 1, h + 3.5, 0), V3(cx + len + gap + 1, heights[i + 1] + 3.5, 0), 6.2, 3, "Normal")
				if heights[i + 1] >= h + 4 then
					ctx:Coin(V3(cx + len + gap * 0.65, heights[i + 1] + 5.2, 0), "Bonus")
				end
			end
			cx += len + gap
		end
		return cx, heights[n]
	end,
}

Chunks.LongRun = {
	Weight = 2.4,
	Build = function(ctx, x: number, top: number)
		local rng = ctx.Rng
		local len = rng:NextInteger(110, 145)
		ctx:Building(x, len, top)
		local obstacleXs = { x + len * 0.34, x + len * 0.68 }
		if len > 130 then
			obstacleXs = { x + len * 0.28, x + len * 0.55, x + len * 0.8 }
		end
		local last = x + 6
		for idx, ox in ipairs(obstacleXs) do
			ctx:Obstacle(ox, top)
			ctx:CoinLine(V3(last, top + 3, 0), V3(ox - 10, top + 3, 0), math.max(2, math.floor((ox - 10 - last) / 5)), "Normal")
			ctx:CoinArc(V3(ox - 8, top + 4, 0), V3(ox + 8, top + 4, 0), 7.2, 3, "Normal")
			ctx:Coin(V3(ox, top + 11.4, 0), "Bonus")
			if idx == 1 then
				ctx:Coin(V3(ox + 14, top + 3.6, 0), "Boost")
			end
			last = ox + 11
		end
		-- 선택적 목조 처마 앵커 1개만 유지 (과한 공중 탑 제거)
		ctx:Anchor(V3(x + len * 0.52, top + 20, 0), false)
		ctx:CoinLine(V3(last, top + 3, 0), V3(x + len - 6, top + 3, 0), math.max(2, math.floor((x + len - 6 - last) / 5)), "Normal")
		return x + len + rng:NextInteger(8, 12), top
	end,
}

Chunks.WireGap = {
	Weight = 3.0,
	Build = function(ctx, x: number, top: number, progress: number?)
		local rng = ctx.Rng
		local l1 = rng:NextInteger(28, 38)
		ctx:Building(x, l1, top)
		ctx:CoinLine(V3(x + 5, top + 3, 0), V3(x + l1 - 5, top + 3, 0), math.floor(l1 / 6), "Normal")
		local gap = rng:NextInteger(36, 48)
		local gx = x + l1
		local ax = gx + gap * 0.45
		local ay = top + rng:NextInteger(18, 21)
		ctx:Anchor(V3(ax, ay, 0))
		local top2 = ctx:NextTop(top, -3, 4)
		ctx:CoinArc(V3(gx + 5, top + 4, 0), V3(gx + gap - 4, top2 + 5, 0), -4, 5, "Bonus")
		ctx:Coin(V3(ax + 10, ay - 9, 0), "Boost")
		if (progress or 0) >= (Config.Track.GuidePhaseEnd or 0.30) then
			local baitY = math.min(top, top2) - rng:NextNumber(5.0, 7.5)
			ctx:Coin(V3(gx + gap * 0.65, baitY, 0), "Boost")
			ctx:Coin(V3(gx + gap * 0.54, baitY + 2.5, 0), "Bonus")
		end
		local l2 = rng:NextInteger(40, 52)
		ctx:Building(gx + gap, l2, top2)
		ctx:Coin(V3(gx + gap + 6, top2 + 3.6, 0), "Boost")
		ctx:CoinLine(V3(gx + gap + 12, top2 + 3, 0), V3(gx + gap + l2 - 5, top2 + 3, 0), math.max(2, math.floor((l2 - 12) / 7)), "Normal")
		return gx + gap + l2 + rng:NextInteger(8, 12), top2
	end,
}

-- 고군분투식 고저차 지붕 도약 구간 (연속 공중 탑 제거 → 낮은 지붕 ↔ 높은 지붕 처마 낚아채기)
Chunks.WireChain = {
	Weight = 2.6,
	Build = function(ctx, x: number, top: number)
		local rng = ctx.Rng
		local l1 = rng:NextInteger(28, 36)
		ctx:Building(x, l1, top)
		ctx:CoinLine(V3(x + 5, top + 3, 0), V3(x + l1 - 5, top + 3, 0), 4, "Normal")

		-- 낮은 지붕 → 높은 한옥 지붕 (+8~10) — 처마 끝(RoofEdge) 와이어로 당겨 오르기!
		local g1 = rng:NextInteger(12, 18)
		local highTop = math.clamp(top + rng:NextInteger(8, 10), -6, 18)
		local xHigh = x + l1 + g1
		local lHigh = rng:NextInteger(30, 40)
		ctx:CoinArc(V3(x + l1 + 2, top + 4, 0), V3(xHigh + 4, highTop + 3.5, 0), 5, 4, "Bonus")
		ctx:Building(xHigh, lHigh, highTop)
		ctx:CoinLine(V3(xHigh + 6, highTop + 3, 0), V3(xHigh + lHigh - 6, highTop + 3, 0), 4, "Normal")

		-- 넓은 지붕 사이 목조 처마 앵커 1기
		local g2 = rng:NextInteger(36, 46)
		local xMid = xHigh + lHigh + g2
		local midTop = math.clamp(highTop - rng:NextInteger(1, 3), -8, 18)
		ctx:Anchor(V3(xHigh + lHigh + g2 * 0.48, highTop + 18, 0))
		ctx:CoinArc(V3(xHigh + lHigh + 5, highTop + 4, 0), V3(xMid - 4, midTop + 4, 0), -3, 4, "Bonus")
		ctx:Coin(V3(xHigh + lHigh + g2 * 0.55, highTop + 8.5, 0), "Boost")

		local lMid = rng:NextInteger(28, 36)
		ctx:Building(xMid, lMid, midTop)
		ctx:CoinLine(V3(xMid + 6, midTop + 3, 0), V3(xMid + lMid - 5, midTop + 3, 0), 3, "Normal")

		-- 하강 착지 지붕
		local g3 = rng:NextInteger(12, 17)
		local lowTop = math.clamp(midTop - rng:NextInteger(6, 9), -10, 14)
		local xLow = xMid + lMid + g3
		local lLow = rng:NextInteger(44, 56)
		ctx:CoinArc(V3(xMid + lMid + 2, midTop + 3, 0), V3(xLow + 4, lowTop + 3.5, 0), 3.5, 4, "Normal")
		ctx:Building(xLow, lLow, lowTop)
		ctx:CoinLine(V3(xLow + 8, lowTop + 3, 0), V3(xLow + lLow - 5, lowTop + 3, 0), math.floor(lLow / 8), "Normal")
		return xLow + lLow + rng:NextInteger(8, 11), lowTop
	end,
}

Chunks.CoinArch = {
	Weight = 2.2,
	Build = function(ctx, x: number, top: number)
		local rng = ctx.Rng
		local l1 = rng:NextInteger(30, 38)
		ctx:Building(x, l1, top)
		local gx = x + l1
		local gap = rng:NextInteger(13, 18)
		local top2 = ctx:NextTop(top, -3, 4)
		ctx:CoinArc(V3(gx - 5, top + 4, 0), V3(gx + gap + 5, top2 + 4, 0), 11, 6, "Bonus")
		ctx:Anchor(V3(gx + gap * 0.5, math.max(top, top2) + 20, 0))
		local l2 = rng:NextInteger(34, 44)
		ctx:Building(gx + gap, l2, top2)
		ctx:Coin(V3(gx + gap + 7, top2 + 3.6, 0), "Boost")
		ctx:CoinLine(V3(gx + gap + 13, top2 + 3, 0), V3(gx + gap + l2 - 5, top2 + 3, 0), math.max(2, math.floor((l2 - 12) / 7)), "Normal")
		return gx + gap + l2 + rng:NextInteger(8, 11), top2
	end,
}

Chunks.Steps = {
	Weight = 2.0,
	Build = function(ctx, x: number, top: number)
		local rng = ctx.Rng
		local cx = x
		local h = top
		for i = 1, 4 do
			local len = rng:NextInteger(22, 28)
			ctx:Building(cx, len, h)
			if i == 4 then
				ctx:Coin(V3(cx + len * 0.5, h + 3.6, 0), "Boost")
			else
				ctx:CoinLine(V3(cx + 4, h + 3, 0), V3(cx + len - 4, h + 3, 0), 3, "Normal")
			end
			cx += len + rng:NextInteger(8, 12)
			if i < 4 then
				h = math.min(h + 4, 18)
			end
		end
		cx += 6
		local low = math.max(h - 9, -10)
		ctx:CoinArc(V3(cx - 12, h + 4, 0), V3(cx + 4, low + 4, 0), 4, 5, "Bonus")
		local len = rng:NextInteger(44, 54)
		ctx:Building(cx, len, low)
		ctx:CoinLine(V3(cx + 8, low + 3, 0), V3(cx + len - 5, low + 3, 0), math.floor(len / 7), "Normal")
		return cx + len + rng:NextInteger(8, 11), low
	end,
}

Chunks.DropWire = {
	Weight = 1.8,
	Build = function(ctx, x: number, top: number, progress: number?)
		local rng = ctx.Rng
		local l1 = rng:NextInteger(32, 40)
		ctx:Building(x, l1, top)
		ctx:CoinLine(V3(x + 5, top + 3, 0), V3(x + l1 - 5, top + 3, 0), math.floor(l1 / 6), "Normal")
		local gx = x + l1
		local gap = rng:NextInteger(28, 38)
		local low = math.max(top - rng:NextInteger(6, 10), -10)
		ctx:Anchor(V3(gx + gap * 0.45, top + 19, 0))
		ctx:CoinArc(V3(gx + 4, top + 5, 0), V3(gx + gap, low + 5, 0), 6, 5, "Bonus")
		if (progress or 0) >= (Config.Track.GuidePhaseEnd or 0.30) then
			ctx:Coin(V3(gx + gap * 0.55, low - 4.8, 0), "Boost")
		end
		local l2 = rng:NextInteger(46, 56)
		ctx:Building(gx + gap, l2, low)
		ctx:Coin(V3(gx + gap + 8, low + 3.6, 0), "Boost")
		ctx:CoinLine(V3(gx + gap + 14, low + 3, 0), V3(gx + gap + l2 - 5, low + 3, 0), math.max(2, math.floor((l2 - 14) / 7)), "Normal")
		return gx + gap + l2 + rng:NextInteger(8, 11), low
	end,
}

-- [중후반 30~100% 낚시·함정 청크 1] 낭떠러지 유혹 드롭
Chunks.BaitDrop = {
	Weight = 2.4,
	MinProgress = 0.30,
	IsTrap = true,
	Build = function(ctx, x: number, top: number)
		local rng = ctx.Rng
		local l1 = rng:NextInteger(28, 36)
		ctx:Building(x, l1, top)
		ctx:CoinLine(V3(x + 5, top + 3, 0), V3(x + l1 - 6, top + 3, 0), 4, "Normal")

		local gx = x + l1
		local gap = rng:NextInteger(42, 54)
		local top2 = ctx:NextTop(top, -2, 3)

		ctx:CoinArc(V3(gx + 6, top + 1, 0), V3(gx + gap * 0.55, top - 10, 0), -3.5, 4, "Bonus")
		ctx:Coin(V3(gx + gap * 0.52, top - 11, 0), "Boost")

		ctx:Anchor(V3(gx + gap * 0.44, top + 19, 0))
		ctx:CoinArc(V3(gx + 10, top + 7, 0), V3(gx + gap - 8, top2 + 7, 0), 3.5, 3, "Normal")

		local l2 = rng:NextInteger(44, 56)
		ctx:Building(gx + gap, l2, top2)
		ctx:CoinLine(V3(gx + gap + 8, top2 + 3, 0), V3(gx + gap + l2 - 6, top2 + 3, 0), math.floor(l2 / 8), "Normal")
		return gx + gap + l2 + rng:NextInteger(9, 12), top2
	end,
}

-- [중후반 30~100% 낚시·함정 청크 2] 가짜 정점(Fake Peak)
Chunks.BaitFakePeak = {
	Weight = 2.1,
	MinProgress = 0.30,
	IsTrap = true,
	Build = function(ctx, x: number, top: number)
		local rng = ctx.Rng
		local l1 = rng:NextInteger(30, 38)
		ctx:Building(x, l1, top)
		ctx:CoinLine(V3(x + 5, top + 3, 0), V3(x + l1 - 6, top + 3, 0), 4, "Normal")

		local gx = x + l1
		local gap = rng:NextInteger(40, 52)
		local top2 = ctx:NextTop(top, -3, 2)

		ctx:CoinArc(V3(gx + 3, top + 5, 0), V3(gx + gap * 0.62, top + 12, 0), 8, 5, "Bonus")
		ctx:Coin(V3(gx + gap * 0.72, top2 - 2.2, 0), "Boost")

		ctx:Anchor(V3(gx + gap * 0.44, top + 20, 0))

		local l2 = rng:NextInteger(44, 54)
		ctx:Building(gx + gap, l2, top2)
		ctx:Coin(V3(gx + gap + 6, top2 + 3.6, 0), "Boost")
		ctx:CoinLine(V3(gx + gap + 12, top2 + 3, 0), V3(gx + gap + l2 - 6, top2 + 3, 0), math.floor((l2 - 12) / 8), "Normal")
		return gx + gap + l2 + rng:NextInteger(8, 12), top2
	end,
}

-- [중후반 30~100% 낚시·함정 청크 3] 갈림길 허공 낚시
Chunks.BaitSplitVoid = {
	Weight = 2.2,
	MinProgress = 0.30,
	IsTrap = true,
	Build = function(ctx, x: number, top: number)
		local rng = ctx.Rng
		local l1 = rng:NextInteger(28, 34)
		ctx:Building(x, l1, top)
		ctx:CoinLine(V3(x + 5, top + 3, 0), V3(x + l1 - 6, top + 3, 0), 3, "Normal")

		local gx = x + l1
		local gap = rng:NextInteger(48, 60)
		local top2 = ctx:NextTop(top, -3, 3)

		ctx:Anchor(V3(gx + gap * 0.32, top + 19, 0))
		ctx:Anchor(V3(gx + gap * 0.7, top2 + 19, 0))
		ctx:CoinArc(V3(gx + 8, top + 8, 0), V3(gx + gap - 8, top2 + 8, 0), 3, 5, "Normal")

		ctx:CoinLine(V3(gx + 14, top - 5.5, 0), V3(gx + gap * 0.56, top - 8, 0), 4, "Bonus")
		ctx:Coin(V3(gx + gap * 0.62, top - 8.5, 0), "Boost")

		local l2 = rng:NextInteger(48, 60)
		ctx:Building(gx + gap, l2, top2)
		ctx:CoinLine(V3(gx + gap + 8, top2 + 3, 0), V3(gx + gap + l2 - 6, top2 + 3, 0), math.floor(l2 / 8), "Normal")
		return gx + gap + l2 + rng:NextInteger(9, 12), top2
	end,
}

ChunkLibrary.Chunks = Chunks

------------------------------------------------------------------------
-- 전통 한옥 소형 일주문(출발) / 대궐 결승 누각 (Finish Pavilion)
------------------------------------------------------------------------
local function hanokGate(ctx, x: number, top: number, color: Color3, width: number, height: number, label: string?)
	local m = Instance.new("Model")
	m.Name = "HanokGate"
	m.Parent = ctx.Folder
	local roofCol = ctx.Theme.RoofTileColor or Color3.fromRGB(38, 42, 54)
	for _, z in ipairs({ -width / 2, width / 2 }) do
		part({ Name = "Post", Shape = Enum.PartType.Cylinder, Size = V3(height, 1.35, 1.35), CFrame = CF(x, top + height / 2, z) * CFrame.Angles(0, 0, RAD(90)), Color = color, Material = Enum.Material.Wood }, m)
		part({ Name = "Foot", Size = V3(2.2, 1.0, 2.2), CFrame = CF(x, top + 0.5, z), Color = Color3.fromRGB(130, 126, 120), Material = Enum.Material.Cobblestone }, m)
	end
	part({ ClassName = "WedgePart", Name = "RoofF", Size = V3(width + 6, 2.0, 2.2), CFrame = CF(x + 1.1, top + height + 1.0, 0) * CFrame.Angles(0, RAD(-90), 0), Color = roofCol, Material = Enum.Material.Slate }, m)
	part({ ClassName = "WedgePart", Name = "RoofB", Size = V3(width + 6, 2.0, 2.2), CFrame = CF(x - 1.1, top + height + 1.0, 0) * CFrame.Angles(0, RAD(90), 0), Color = roofCol, Material = Enum.Material.Slate }, m)
	part({ Name = "Shimaki", Size = V3(1.5, 1.0, width + 4.4), CFrame = CF(x, top + height - 0.6, 0), Color = color, Material = Enum.Material.Wood }, m)
	if label then
		local plaque = part({ Name = "Plaque", Size = V3(0.5, 2.4, 5.2), CFrame = CF(x + 0.7, top + height - 1.8, 0), Color = Color3.fromRGB(28, 22, 22), Material = Enum.Material.Wood }, m)
		signGui(plaque, Enum.NormalId.Right, label, Color3.fromRGB(242, 214, 148))
		local front = part({ Name = "FrontSign", Size = V3(6.2, 2.1, 0.35), CFrame = CF(x, top + height - 0.5, width / 2 + 0.6), Color = Color3.fromRGB(28, 22, 22), Material = Enum.Material.Wood }, m)
		signGui(front, Enum.NormalId.Back, label, Color3.fromRGB(242, 214, 148))
	end
	return m
end

function ChunkLibrary.BuildStart(ctx, top: number)
	local x0 = Config.Track.StartX - 40
	local len = 104
	ctx:Building(x0, len, top)
	hanokGate(ctx, Config.Track.StartX + 16, top, ctx.Theme.AccentColor, 10, 11, "출발")
	part({ Name = "StartLine", Size = V3(1.1, 0.12, 8.2), CFrame = CF(Config.Track.StartX + 16, top + 0.06, 0), Color = Color3.fromRGB(204, 168, 92), Material = Enum.Material.Metal }, ctx.Folder)
	ctx:CoinLine(V3(Config.Track.StartX + 24, top + 3, 0), V3(x0 + len - 6, top + 3, 0), 8, "Normal")
	local spawn = CFrame.new(Config.Track.StartX + 4, top + 4, 0) * CFrame.Angles(0, -math.pi / 2, 0)
	return x0 + len + 9, spawn
end

function ChunkLibrary.BuildFinish(ctx, x: number, top: number)
	local len = 190
	ctx:Building(x, len, top)
	local finishX = x + 44
	local roofCol = ctx.Theme.RoofTileColor or Color3.fromRGB(36, 40, 54)
	local crimson = Color3.fromRGB(168, 42, 38)
	local gold = Color3.fromRGB(224, 182, 84)
	local pav = Instance.new("Model")
	pav.Name = "FinishPavilion"
	pav.Parent = ctx.Folder

	for _, px in ipairs({ finishX - 10, finishX + 10 }) do
		for _, pz in ipairs({ -7.5, 7.5 }) do
			part({ Name = "Foot", Size = V3(3.2, 1.8, 3.2), CFrame = CF(px, top + 0.9, pz), Color = Color3.fromRGB(148, 144, 138), Material = Enum.Material.Cobblestone }, pav)
			part({ Name = "RoyalPillar", Shape = Enum.PartType.Cylinder, Size = V3(22, 2.0, 2.0), CFrame = CF(px, top + 12.2, pz) * CFrame.Angles(0, 0, RAD(90)), Color = crimson, Material = Enum.Material.Wood }, pav)
			part({ Name = "GoldBand", Shape = Enum.PartType.Cylinder, Size = V3(1.1, 2.35, 2.35), CFrame = CF(px, top + 18.5, pz) * CFrame.Angles(0, 0, RAD(90)), Color = gold, Material = Enum.Material.Metal }, pav)
		end
	end

	for _, lx in ipairs({ finishX - 24, finishX + 24 }) do
		for _, lz in ipairs({ -6.5, 6.5 }) do
			part({ Name = "LampPost", Size = V3(0.9, 10, 0.9), CFrame = CF(lx, top + 5, lz), Color = Color3.fromRGB(72, 42, 30), Material = Enum.Material.Wood }, pav)
			local orb = part({ Name = "LampOrb", Shape = Enum.PartType.Ball, Size = V3(2.0, 2.3, 2.0), CFrame = CF(lx, top + 10.4, lz), Color = Color3.fromRGB(242, 178, 96), Material = Enum.Material.SmoothPlastic }, pav)
			ctx:Light(orb, Color3.fromRGB(255, 192, 112), 16, 1.2)
		end
	end

	part({ Name = "BeamL1", Size = V3(24, 2.2, 18.5), CFrame = CF(finishX, top + 21.8, 0), Color = crimson, Material = Enum.Material.Wood }, pav)
	part({ Name = "RoofL1", Size = V3(30, 2.8, 24), CFrame = CF(finishX, top + 24.1, 0), Color = roofCol, Material = Enum.Material.Slate }, pav)
	part({ Name = "RoofL1Trim", Size = V3(31, 0.7, 25), CFrame = CF(finishX, top + 23.0, 0), Color = gold, Material = Enum.Material.Metal }, pav)
	part({ Name = "CoreL2", Size = V3(18, 6.5, 13), CFrame = CF(finishX, top + 28.5, 0), Color = Color3.fromRGB(218, 168, 104), Material = Enum.Material.SmoothPlastic }, pav)
	part({ Name = "RoofL2", Size = V3(24, 2.4, 19), CFrame = CF(finishX, top + 32.8, 0), Color = roofCol, Material = Enum.Material.Slate }, pav)
	part({ Name = "RidgeGold", Size = V3(25, 0.9, 1.8), CFrame = CF(finishX, top + 34.3, 0), Color = gold, Material = Enum.Material.Metal }, pav)
	part({ Name = "Spire", Shape = Enum.PartType.Cylinder, Size = V3(8.5, 1.1, 1.1), CFrame = CF(finishX, top + 38.8, 0) * CFrame.Angles(0, 0, RAD(90)), Color = gold, Material = Enum.Material.Metal }, pav)

	for _, sx in ipairs({ -1, 1 }) do
		part({
			ClassName = "WedgePart",
			Name = "CornerCurlL1",
			Size = V3(3.2, 3.2, 4.4),
			CFrame = CF(finishX + sx * 16.5, top + 25.0, 11.2) * CFrame.Angles(0, RAD(sx * 90), 0),
			Color = roofCol,
			Material = Enum.Material.Slate,
		}, pav)
		part({
			ClassName = "WedgePart",
			Name = "CornerCurlL2",
			Size = V3(2.8, 2.8, 3.8),
			CFrame = CF(finishX + sx * 13.2, top + 33.8, 8.8) * CFrame.Angles(0, RAD(sx * 90), 0),
			Color = roofCol,
			Material = Enum.Material.Slate,
		}, pav)
	end

	local signFront = part({ Name = "FinishSignSide", Size = V3(20, 4.6, 0.7), CFrame = CF(finishX, top + 20.6, 9.6), Color = Color3.fromRGB(28, 18, 20), Material = Enum.Material.Wood }, pav)
	signGui(signFront, Enum.NormalId.Back, "결승선 · 완주!", gold)
	local signIn = part({ Name = "FinishPlaque", Size = V3(0.7, 4.0, 11), CFrame = CF(finishX - 10.6, top + 18.2, 0), Color = Color3.fromRGB(28, 18, 20), Material = Enum.Material.Wood }, pav)
	signGui(signIn, Enum.NormalId.Left, "결승선 · 완주!", gold)

	part({ Name = "RoyalCarpet", Size = V3(46, 0.08, 6.2), CFrame = CF(finishX, top + 0.04, 0), Color = crimson, Material = Enum.Material.Fabric }, pav)
	for i = 0, 7 do
		for j = 0, 1 do
			local white = (i + j) % 2 == 0
			part({
				Name = "Checker",
				Size = V3(1.2, 0.14, 1.0),
				CFrame = CF(finishX - 0.6 + j * 1.2, top + 0.07, -3.5 + i),
				Color = white and Color3.fromRGB(238, 230, 214) or Color3.fromRGB(30, 28, 34),
				Material = Enum.Material.SmoothPlastic,
			}, ctx.Folder)
		end
	end

	for _, z in ipairs({ -7.5, 7.5 }) do
		local cannon = part({ Name = "Confetti", Size = V3(1, 1, 1), CFrame = CF(finishX, top + 20, z), Transparency = 1 }, pav)
		local e = Instance.new("ParticleEmitter")
		e.Texture = "rbxasset://textures/particles/sparkles_main.dds"
		e.Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.fromRGB(242, 204, 92)),
			ColorSequenceKeypoint.new(0.5, Color3.fromRGB(204, 68, 58)),
			ColorSequenceKeypoint.new(1, Color3.fromRGB(242, 234, 216)),
		})
		e.LightEmission = 0.55
		e.Size = NumberSequence.new(0.45, 0.15)
		e.Lifetime = NumberRange.new(1.2, 2.0)
		e.Rate = 24
		e.Speed = NumberRange.new(8, 16)
		e.SpreadAngle = Vector2.new(50, 50)
		e.Acceleration = Vector3.new(0, -12, 0)
		e.RotSpeed = NumberRange.new(-240, 240)
		e.Parent = cannon
	end

	ctx:CoinLine(V3(x + 6, top + 3, 0), V3(finishX - 4, top + 3, 0), 8, "Normal")
	ctx:Coin(V3(finishX, top + 5.5, 0), "Bonus")
	return finishX, x + len
end

------------------------------------------------------------------------
-- 2.5D 밤하늘 원경 (눈부신 Neon 제거, 차분한 한옥 기와 실루엣 & 은은한 불빛)
------------------------------------------------------------------------
function ChunkLibrary.BuildBackground(ctx, x0: number, x1: number)
	local t = ctx.Theme
	local rng = ctx.Rng
	local bg = Instance.new("Folder")
	bg.Name = "Background"
	bg.Parent = ctx.Folder

	local span = x1 - x0
	part({
		Name = "NightMist",
		Size = V3(span + 600, 1, 900),
		CFrame = CF((x0 + x1) / 2, -60, -300),
		Color = Color3.fromRGB(22, 36, 68),
		Material = Enum.Material.SmoothPlastic,
		Transparency = 0.88,
		CastShadow = false,
		Reflectance = 0,
	}, bg)

	-- 3겹 패럴랙스 배경 레이어 헬퍼 (멀수록 ParallaxFactor가 커서 카메라를 더 따라옴 = 천천히 이동)
	local function makeParallaxLayer(name: string, factor: number, zRef: number): Model
		local lm = Instance.new("Model")
		lm.Name = name
		lm:SetAttribute("ParallaxFactor", factor)
		local root = part({ Name = "LayerRoot", Size = V3(1, 1, 1), CFrame = CF(0, 0, zRef), Transparency = 1, CastShadow = false, Reflectance = 0 }, lm)
		lm.PrimaryPart = root
		lm.Parent = bg
		CollectionService:AddTag(lm, "ParallaxLayer")
		return lm
	end

	-- [근경 레이어] 가까운 밤 한옥 기와지붕 실루엣 (z -56..-102, ParallaxFactor = 0.22)
	local nearLayer = makeParallaxLayer("ParallaxNear", 0.22, -78)
	local nearRoofCol = t.MidColor:Lerp(Color3.fromRGB(16, 28, 56), 0.25)
	local x = x0 - 120
	local nearEnd = x0 + span * 0.86 + 600
	local bgIter = 0
	while x < nearEnd do
		bgIter += 1
		if bgIter % 25 == 0 then
			task.wait()
		end
		local w = rng:NextInteger(34, 54)
		local z = -rng:NextInteger(56, 102)
		local h = rng:NextInteger(-16, 22)
		local bodyCol = t.MidColor:Lerp(Color3.fromRGB(12, 22, 46), rng:NextNumber() * 0.22)
		part({ Name = "MidHanok", Size = V3(w, 130, 16), CFrame = CF(x, h - 65, z), Color = bodyCol, Material = Enum.Material.SmoothPlastic, CastShadow = false, Reflectance = 0 }, nearLayer)
		part({ ClassName = "WedgePart", Name = "MidRoofF", Size = V3(w + 6, 5.5, 9.5), CFrame = CF(x, h + 2.75, z + 4.75) * CFrame.Angles(0, math.pi, 0), Color = nearRoofCol, Material = Enum.Material.SmoothPlastic, CastShadow = false, Reflectance = 0 }, nearLayer)
		part({ ClassName = "WedgePart", Name = "MidRoofB", Size = V3(w + 6, 5.5, 9.5), CFrame = CF(x, h + 2.75, z - 4.75), Color = nearRoofCol, Material = Enum.Material.SmoothPlastic, CastShadow = false, Reflectance = 0 }, nearLayer)
		for _, side in ipairs({ -1, 1 }) do
			part({ ClassName = "WedgePart", Name = "MidTip", Size = V3(2.4, 2.8, 3.2), CFrame = CF(x + side * (w / 2 + 3.6), h + 1.6, z + 8.6) * CFrame.Angles(0, RAD(side * 90), RAD(side * -18)), Color = nearRoofCol, Material = Enum.Material.SmoothPlastic, CastShadow = false, Reflectance = 0 }, nearLayer)
		end
		if rng:NextNumber() < 0.45 then
			local winCount = rng:NextInteger(1, 2)
			for wi = 1, winCount do
				local wx = x + (wi - (winCount + 1) / 2) * (w * 0.3)
				part({ Name = "MidWindow", Size = V3(w * 0.14, 3.0, 0.35), CFrame = CF(wx, h - 5.5, z + 8.2), Color = Color3.fromRGB(128, 96, 66), Material = Enum.Material.SmoothPlastic, Transparency = 0.42, CastShadow = false, Reflectance = 0 }, nearLayer)
			end
		end
		if rng:NextNumber() < 0.35 then
			part({ Name = "MidLantern", Shape = Enum.PartType.Ball, Size = V3(1.1, 1.3, 1.1), CFrame = CF(x + w * 0.45, h - 1.5, z + 9.2), Color = Color3.fromRGB(128, 96, 66), Material = Enum.Material.SmoothPlastic, Transparency = 0.42, CastShadow = false, Reflectance = 0 }, nearLayer)
		end
		x += w + rng:NextInteger(24, 46)
	end

	-- [중경 레이어] 다층 한옥 누각 실루엣 + 중경 능선 (z -190..-320, ParallaxFactor = 0.52)
	local midLayer = makeParallaxLayer("ParallaxMid", 0.52, -250)
	local farRoofCol = t.FarColor:Lerp(Color3.fromRGB(12, 22, 48), 0.25)
	local midEnd = x0 + span * 0.56 + 1000
	x = x0 - 300
	bgIter = 0
	while x < midEnd do
		bgIter += 1
		if bgIter % 15 == 0 then
			task.wait()
		end
		local z = -rng:NextInteger(190, 320)
		local tiers = rng:NextInteger(3, 5)
		local base = rng:NextInteger(26, 38)
		local y = -74
		for k = 0, tiers - 1 do
			local w = base - k * 3.0
			local th = (k == 0) and 56 or 10.5
			part({ Name = "FarPagodaBody", Size = V3(w, th, w), CFrame = CF(x, y + th / 2, z), Color = t.FarColor, Material = Enum.Material.SmoothPlastic, CastShadow = false, Reflectance = 0 }, midLayer)
			if k > 0 and rng:NextNumber() < 0.45 then
				part({ Name = "FarPagodaGlow", Size = V3(w * 0.4, 2.8, 0.5), CFrame = CF(x, y + th - 5.0, z + w / 2 + 0.2), Color = Color3.fromRGB(122, 92, 64), Material = Enum.Material.SmoothPlastic, Transparency = 0.46, CastShadow = false, Reflectance = 0 }, midLayer)
			end
			y += th
			part({ Name = "FarPagodaRoof", Size = V3(w + 12, 2.0, w + 12), CFrame = CF(x, y + 1.0, z), Color = farRoofCol, Material = Enum.Material.SmoothPlastic, CastShadow = false, Reflectance = 0 }, midLayer)
			for _, side in ipairs({ -1, 1 }) do
				part({ ClassName = "WedgePart", Name = "FarPagodaTip", Size = V3(1.8, 3.0, 3.6), CFrame = CF(x + side * (w / 2 + 6.2), y + 1.9, z + w / 2 + 4.2) * CFrame.Angles(0, RAD(side * 90), RAD(side * -16)), Color = farRoofCol, Material = Enum.Material.SmoothPlastic, CastShadow = false, Reflectance = 0 }, midLayer)
			end
			y += 2.0
		end
		part({ Name = "FarSpire", Size = V3(1.0, 11, 1.0), CFrame = CF(x, y + 5.5, z), Color = Color3.fromRGB(62, 76, 108), Material = Enum.Material.SmoothPlastic, CastShadow = false, Reflectance = 0 }, midLayer)
		x += base + rng:NextInteger(115, 195)
	end
	-- 중경 낮은 산 능선
	local midMountainCol = t.FarColor:Lerp(t.MountainColor, 0.45)
	x = x0 - 340
	bgIter = 0
	while x < midEnd + 200 do
		bgIter += 1
		if bgIter % 25 == 0 then
			task.wait()
		end
		local z = -rng:NextInteger(280, 360)
		local w = rng:NextInteger(160, 260)
		local h = rng:NextInteger(110, 175)
		part({ ClassName = "WedgePart", Name = "MidMountainL", Size = V3(w, h, 140), CFrame = CF(x - w / 4, h / 2 - 122, z) * CFrame.Angles(0, RAD(90), 0), Color = midMountainCol, Material = Enum.Material.SmoothPlastic, CastShadow = false, Reflectance = 0 }, midLayer)
		part({ ClassName = "WedgePart", Name = "MidMountainR", Size = V3(w, h, 140), CFrame = CF(x + w / 4, h / 2 - 122, z) * CFrame.Angles(0, RAD(-90), 0), Color = midMountainCol, Material = Enum.Material.SmoothPlastic, CastShadow = false, Reflectance = 0 }, midLayer)
		x += w * 0.78
	end

	-- [원경 레이어] 웅장한 산맥 능선 2겹 (z -520..-840, ParallaxFactor = 0.80)
	local farLayer = makeParallaxLayer("ParallaxFar", 0.80, -680)
	local farEnd = x0 + span * 0.28 + 1400
	for layerIdx, cfg in ipairs({
		{ zMin = 520, zMax = 650, wMin = 190, wMax = 310, hMin = 150, hMax = 240, col = t.FarColor:Lerp(t.MountainColor, 0.7), yOff = -125 },
		{ zMin = 740, zMax = 880, wMin = 250, wMax = 420, hMin = 220, hMax = 360, col = t.MountainColor, yOff = -140 },
	}) do
		x = x0 - 500
		bgIter = 0
		while x < farEnd do
			bgIter += 1
			if bgIter % 25 == 0 then
				task.wait()
			end
			local z = -rng:NextInteger(cfg.zMin, cfg.zMax)
			local w = rng:NextInteger(cfg.wMin, cfg.wMax)
			local h = rng:NextInteger(cfg.hMin, cfg.hMax)
			part({ ClassName = "WedgePart", Name = "MountainL_" .. layerIdx, Size = V3(w, h, 180), CFrame = CF(x - w / 4, h / 2 + cfg.yOff, z) * CFrame.Angles(0, RAD(90), 0), Color = cfg.col, Material = Enum.Material.SmoothPlastic, CastShadow = false, Reflectance = 0 }, farLayer)
			part({ ClassName = "WedgePart", Name = "MountainR_" .. layerIdx, Size = V3(w, h, 180), CFrame = CF(x + w / 4, h / 2 + cfg.yOff, z) * CFrame.Angles(0, RAD(-90), 0), Color = cfg.col, Material = Enum.Material.SmoothPlastic, CastShadow = false, Reflectance = 0 }, farLayer)
			x += w * 0.74
		end
	end

	-- 채도·밝기를 확 낮춘 원경 풍등 (코인 동선 방해 방지)
	local lanternTotal = math.floor(span / 85)
	for li = 1, lanternTotal do
		if li % 40 == 0 then
			task.wait()
		end
		local px = x0 + rng:NextNumber() * span
		local pz = -rng:NextNumber(80, 320)
		local py = rng:NextNumber(22, 120)
		local l = part({ Name = "SkyLantern", Size = V3(1.0, 1.4, 1.0), CFrame = CF(px, py, pz), Color = Color3.fromRGB(148, 112, 74), Material = Enum.Material.SmoothPlastic, Transparency = 0.46, CastShadow = false, Reflectance = 0 }, bg)
		l:SetAttribute("Phase", rng:NextNumber() * math.pi * 2)
		CollectionService:AddTag(l, "SkyLantern")
	end

	-- 전경 실루엣 (지붕선 아래 z +20..+26 소나무·벚꽃 가지)
	x = x0
	bgIter = 0
	while x < x1 do
		bgIter += 1
		if bgIter % 25 == 0 then
			task.wait()
		end
		local z = rng:NextNumber(20, 26)
		local fy = rng:NextNumber(-26, -16)
		part({ Name = "FgTrunk", Size = V3(1.6, 50, 1.6), CFrame = CF(x, fy - 25, z) * CFrame.Angles(0, 0, RAD(rng:NextNumber(-8, 8))), Color = Color3.fromRGB(46, 30, 26), Material = Enum.Material.Wood }, bg)
		for _ = 1, 4 do
			local s = rng:NextNumber(5, 8.5)
			part({
				Name = "FgCanopy",
				Shape = Enum.PartType.Ball,
				Size = V3(s, s, s),
				CFrame = CF(x + rng:NextNumber(-5, 5), fy + rng:NextNumber(-1, 4), z + rng:NextNumber(-2, 2)),
				Color = Color3.fromRGB(38, 48, 56):Lerp(Color3.fromRGB(58, 72, 74), rng:NextNumber()),
				Material = Enum.Material.SmoothPlastic,
			}, bg)
		end
		x += rng:NextInteger(80, 145)
	end

	return bg
end

------------------------------------------------------------------------
-- Studio helper: bake sample chunks into ReplicatedStorage.MapChunks
------------------------------------------------------------------------
function ChunkLibrary.BakeAll()
	local root = ReplicatedStorage:FindFirstChild("MapChunks") or Instance.new("Folder")
	root.Name = "MapChunks"
	root.Parent = ReplicatedStorage
	local theme = Themes.Get("OrientalNight")
	local themeFolder = root:FindFirstChild("OrientalNight") or Instance.new("Folder")
	themeFolder.Name = "OrientalNight"
	themeFolder.Parent = root
	for name, chunk in pairs(Chunks) do
		local model = Instance.new("Model")
		model.Name = "Baked_" .. name
		local ctx = ChunkLibrary.NewContext(theme, Random.new(), model, model)
		local endX, endTop = chunk.Build(ctx, 0, 0)
		for _, entry in ipairs(ctx.Coins) do
			local spot = part({ Name = "CoinSpot", Size = V3(1, 1, 1), CFrame = CF(entry.Pos), Transparency = 1 }, model)
			spot:SetAttribute("Kind", entry.Kind)
		end
		model:SetAttribute("Length", endX)
		model:SetAttribute("ExitY", endTop)
		model:SetAttribute("Weight", 1)
		model.WorldPivot = CFrame.new()
		model.Parent = themeFolder
	end
	print("[ChunkLibrary] Baked OrientalNight chunks into ReplicatedStorage.MapChunks.")
end

return ChunkLibrary
