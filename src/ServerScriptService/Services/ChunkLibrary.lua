--[[
	ChunkLibrary.lua  (ServerScriptService.Services.ChunkLibrary)
	Procedural, themeable roof "chunks" + 3D parallax backdrop.

	Every chunk generator builds directly in world space starting at (x, top)
	and returns (endX, endTop). Designers may ALSO drop hand-made models in
	ReplicatedStorage.MapChunks.<ThemeId> (attribute `Length`, pivot at the
	chunk's start, roof top at y = 0); TrackService mixes them in.

	Tags used:  WireAnchor (hook points)  Obstacle  BoostRing  SkyLantern  FlyingCar
	Studio helper:  require(game.ServerScriptService.Services.ChunkLibrary).BakeAll()
	                -> bakes sample chunks into ReplicatedStorage.MapChunks for editing.
]]

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Modules = ReplicatedStorage:WaitForChild("Modules")
local Config = require(Modules.Config)
local Themes = require(Modules.Themes)

local V3 = Vector3.new
local CF = CFrame.new
local RAD = math.rad

local ChunkLibrary = {}

------------------------------------------------------------------------
-- part helper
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
	gui.Brightness = 2.5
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
	stroke.Color = color:Lerp(Color3.new(0, 0, 0), 0.6)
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
	h = math.min(h, prev + 4) -- never an impossible climb
	return math.clamp(h, -12, 20)
end

------------------------------------------------------------------------
-- buildings
------------------------------------------------------------------------
local KANJI = { "疾", "風", "走", "夜", "月", "龍", "忍", "空", "飛", "雷" }
local NEON_WORDS = { "WIRE RUSH", "ネオン", "疾走", "SPEED", "電脳", "ZERO-G", "サイバー", "RUSH", "夜市", "BOOST" }

function Context:OrientalBuilding(x0: number, len: number, top: number, opts: { [string]: any }?)
	local t = self.Theme
	local rng = self.Rng
	local m = Instance.new("Model")
	m.Name = "HanokBuilding"
	m.Parent = self.Folder
	local xc = x0 + len / 2
	local timber = t.TimberColor or Color3.fromRGB(64, 40, 28)
	local whiteCap = t.RidgeColor or Color3.fromRGB(232, 230, 224)

	-- 1. Walkable charcoal Giwa roof ridge (crystal-clear jump/landing edge!)
	solid({ Name = "Roof", Size = V3(len, 2, 8.2), CFrame = CF(xc, top - 1, 0), Color = t.RoofColor, Material = t.RoofMaterial }, m)
	-- Bright white traditional lime-plaster ridge beam (용마루) for unmistakable 2.5D silhouette
	part({ Name = "Yongmaru", Size = V3(len + 1.6, 0.75, 1.4), CFrame = CF(xc, top + 0.15, -3.6), Color = whiteCap, Material = Enum.Material.SmoothPlastic }, m)
	part({ Name = "FrontEdgeTrim", Size = V3(len + 1.6, 0.4, 0.55), CFrame = CF(xc, top - 0.15, 4.15), Color = Color3.fromRGB(92, 98, 114), Material = Enum.Material.Slate }, m)

	-- 2. Sweeping charcoal Giwa tiled slopes (front slope faces camera)
	part({ ClassName = "WedgePart", Name = "SlopeFront", Size = V3(len + 3.6, 7.2, 11.4), CFrame = CF(xc, top - 4.6, 9.8) * CFrame.Angles(0, math.pi, 0), Color = t.RoofTileColor, Material = Enum.Material.Slate }, m)
	part({ ClassName = "WedgePart", Name = "SlopeBack", Size = V3(len + 3.6, 7.2, 11.4), CFrame = CF(xc, top - 4.6, -9.8), Color = t.RoofTileColor, Material = Enum.Material.Slate }, m)

	-- Sculpted vertical Giwa ribs (수키와) along the front slope (distinct Hanok texture!)
	local ribStep = 3.8
	local ribCount = math.max(3, math.floor((len + 2) / ribStep))
	local slopeLen = math.sqrt(7.2 * 7.2 + 11.4 * 11.4)
	local slopePitch = math.atan2(7.2, 11.4)
	for i = 0, ribCount do
		local rx = (x0 - 1.2) + (i / ribCount) * (len + 2.4)
		part({
			Name = "GiwaRib",
			Size = V3(0.45, 0.45, slopeLen),
			CFrame = CF(rx, top - 4.45, 9.85) * CFrame.Angles(-slopePitch, 0, 0),
			Color = Color3.fromRGB(64, 70, 84),
			Material = Enum.Material.Slate,
		}, m)
	end

	-- Eave timber beam + upturned curved eave tips + white Mangwa (망와) corner caps!
	part({ Name = "EaveBeam", Size = V3(len + 4.4, 1.0, 1.5), CFrame = CF(xc, top - 8.5, 15.6), Color = timber, Material = Enum.Material.Wood }, m)
	part({ Name = "EaveSoffit", Size = V3(len + 3.6, 0.5, 3.8), CFrame = CF(xc, top - 8.4, 13.4), Color = timber:Lerp(Color3.fromRGB(110, 74, 48), 0.35), Material = Enum.Material.WoodPlanks }, m)
	for _, side in ipairs({ -1, 1 }) do
		local ex = xc + side * (len / 2 + 1.8)
		-- Curved upturned corner eave wing (처마 끝 곡선)
		part({
			ClassName = "WedgePart",
			Name = "EaveSweep",
			Size = V3(2.2, 3.4, 3.8),
			CFrame = CF(ex + side * 0.9, top - 6.8, 15.2) * CFrame.Angles(0, RAD(side * 90), RAD(side * -14)),
			Color = t.RoofTileColor,
			Material = Enum.Material.Slate,
		}, m)
		-- Crisp white Mangwa ridge ornaments (like Hanok reference!)
		part({ Name = "MangwaLower", Size = V3(1.5, 2.0, 2.0), CFrame = CF(ex, top - 6.4, 15.1), Color = whiteCap, Material = Enum.Material.SmoothPlastic }, m)
		part({ Name = "MangwaRoof", Size = V3(1.4, 2.6, 2.2), CFrame = CF(xc + side * (len / 2 - 0.3), top + 1.0, -3.5), Color = whiteCap, Material = Enum.Material.SmoothPlastic }, m)
		part({ Name = "CornerRidge", Size = V3(1.1, 1.1, slopeLen + 1.2), CFrame = CF(ex - side * 0.8, top - 4.2, 9.6) * CFrame.Angles(-slopePitch, RAD(side * 6), 0), Color = Color3.fromRGB(78, 84, 98), Material = Enum.Material.Slate }, m)
	end

	-- 3. Warm Ivory Hanok Plaster Wall (회벽 — high contrast under charcoal roof!)
	local wallTop = top - 8.5
	local wallH = 22
	part({ Name = "PlasterWall", Size = V3(len - 2.6, wallH, 17.6), CFrame = CF(xc, wallTop - wallH / 2, 0), Color = t.WallColor, Material = t.WallMaterial }, m)
	-- Horizontal walnut timber lintels (상인방 / 중인방 / 하인방)
	for _, wy in ipairs({ wallTop - 0.8, wallTop - 7.5, wallTop - wallH + 0.8 }) do
		part({ Name = "Beam", Size = V3(len - 2.2, 1.1, 18.2), CFrame = CF(xc, wy, 0), Color = timber, Material = Enum.Material.Wood }, m)
	end

	-- Wooden columns + glowing warm Changhoji lattice doors (격자 창호지 문)
	local bays = math.max(1, math.floor((len - 3) / 13))
	local bayW = (len - 3) / bays
	for b = 0, bays do
		local px = x0 + 1.5 + b * bayW
		part({ Name = "Pillar", Size = V3(1.3, wallH + 0.5, 1.3), CFrame = CF(px, wallTop - wallH / 2, 9.0), Color = t.PillarColor, Material = Enum.Material.Wood }, m)
		-- Stone column plinth (주춧돌)
		part({ Name = "Plinth", Size = V3(1.8, 1.4, 1.8), CFrame = CF(px, wallTop - wallH + 0.3, 9.0), Color = Color3.fromRGB(168, 164, 158), Material = Enum.Material.Cobblestone }, m)
	end
	for b = 0, bays - 1 do
		local bx = x0 + 1.5 + (b + 0.5) * bayW
		local lit = rng:NextNumber() > 0.14
		local col = lit and self:Pick(t.WindowColors) or Color3.fromRGB(64, 54, 48)
		local dw = bayW * 0.62
		local dh = 12.2
		local dy = wallTop - 14.5
		-- Dark wood door frame
		part({ Name = "DoorFrame", Size = V3(dw + 1.0, dh + 1.0, 0.5), CFrame = CF(bx, dy, 8.95), Color = timber, Material = Enum.Material.Wood }, m)
		-- Glowing Hanji paper pane
		part({
			Name = "Changhoji",
			Size = V3(dw, dh, 0.35),
			CFrame = CF(bx, dy, 9.1),
			Color = col,
			Material = lit and Enum.Material.Neon or Enum.Material.SmoothPlastic,
			Transparency = lit and 0.12 or 0,
		}, m)
		-- Traditional fine wooden lattice bars (창살)
		for _, ox in ipairs({ -dw * 0.25, 0, dw * 0.25 }) do
			part({ Name = "LatticeV", Size = V3(0.22, dh, 0.25), CFrame = CF(bx + ox, dy, 9.3), Color = timber }, m)
		end
		for _, oy in ipairs({ -dh * 0.28, 0, dh * 0.28 }) do
			part({ Name = "LatticeH", Size = V3(dw, 0.22, 0.25), CFrame = CF(bx, dy + oy, 9.3), Color = timber }, m)
		end
	end

	-- 4. Wooden Maru Veranda (대청마루) + Layered Granite Stone Terrace (기단 석축)
	local maruY = wallTop - wallH - 0.6
	part({ Name = "MaruDeck", Size = V3(len + 0.4, 1.3, 21.4), CFrame = CF(xc, maruY, 1.2), Color = Color3.fromRGB(92, 60, 38), Material = Enum.Material.WoodPlanks }, m)
	-- Tiered carved stone terrace foundation (matching Hanok reference!)
	part({ Name = "StoneTerrace1", Size = V3(len + 3.2, 5.4, 24.4), CFrame = CF(xc, maruY - 3.3, 1.6), Color = Color3.fromRGB(136, 132, 124), Material = Enum.Material.Cobblestone }, m)
	part({ Name = "StoneTerrace2", Size = V3(len + 6.0, 6.2, 27.2), CFrame = CF(xc, maruY - 9.1, 2.0), Color = t.BaseColor, Material = Enum.Material.Cobblestone }, m)
	part({ Name = "FoundationCliff", Size = V3(len + 2.0, 125, 22), CFrame = CF(xc, maruY - 74.5, 0.5), Color = Color3.fromRGB(54, 52, 62), Material = Enum.Material.Slate }, m)

	-- Warm hanging lanterns under the front Hanok eave
	local lanternCount = math.max(1, math.floor(len / 26))
	for i = 1, lanternCount do
		local lx = x0 + (i - 0.5) * (len / lanternCount)
		part({ Name = "String", Size = V3(0.14, 2.2, 0.14), CFrame = CF(lx, top - 10.0, 15.6), Color = timber }, m)
		local body = part({ Name = "Lantern", Shape = Enum.PartType.Ball, Size = V3(2.2, 2.4, 2.2), CFrame = CF(lx, top - 12.1, 15.6), Color = t.LanternColor, Material = Enum.Material.Neon }, m)
		part({ Name = "LanternCap", Shape = Enum.PartType.Cylinder, Size = V3(0.35, 1.4, 1.4), CFrame = CF(lx, top - 11.0, 15.6) * CFrame.Angles(0, 0, RAD(90)), Color = timber }, m)
		part({ Name = "LanternCap", Shape = Enum.PartType.Cylinder, Size = V3(0.35, 1.4, 1.4), CFrame = CF(lx, top - 13.2, 15.6) * CFrame.Angles(0, 0, RAD(90)), Color = timber }, m)
		if i % 2 == 1 then
			self:Light(body, t.LanternColor, 18, 1.5)
		end
	end

	-- Optional vermilion plaque / banner with Korean-Chinese brushwork character
	if len >= 34 and rng:NextNumber() < 0.55 then
		local banner = part({ Name = "Banner", Size = V3(3.2, 8.6, 0.3), CFrame = CF(x0 + 1.5 + bayW, wallTop - 7.5, 10.0), Color = t.AccentColor, Material = Enum.Material.Fabric }, m)
		signGui(banner, Enum.NormalId.Back, self:Pick(KANJI), Color3.fromRGB(255, 236, 196), Enum.Font.GothamBlack)
	end

	self:Safe(V3(x0 + math.min(8, len / 2), top + 3.5, 0))
	return m
end

function Context:CyberBuilding(x0: number, len: number, top: number, opts: { [string]: any }?)
	local t = self.Theme
	local rng = self.Rng
	local m = Instance.new("Model")
	m.Name = "Building"
	m.Parent = self.Folder
	local xc = x0 + len / 2

	solid({ Name = "Roof", Size = V3(len, 2, 10), CFrame = CF(xc, top - 1, 0), Color = t.RoofColor, Material = t.RoofMaterial }, m)
	part({ Name = "Slab", Size = V3(len, 1.4, 20), CFrame = CF(xc, top - 1.9, 0), Color = t.RoofTileColor, Material = Enum.Material.Metal }, m)
	-- neon trims
	part({ Name = "TrimFront", Size = V3(len, 0.35, 0.35), CFrame = CF(xc, top - 1.2, 10.1), Color = t.RidgeColor, Material = Enum.Material.Neon }, m)
	part({ Name = "TrimLane", Size = V3(len, 0.15, 0.3), CFrame = CF(xc, top + 0.02, 4.6), Color = t.EaveTipColor, Material = Enum.Material.Neon }, m)
	-- body
	part({ Name = "Wall", Size = V3(len - 1, 170, 18), CFrame = CF(xc, top - 2.6 - 85, 0), Color = t.WallColor, Material = t.WallMaterial }, m)
	for i = 0, 3 do
		local y = top - 6 - i * 9
		local col = (i % 2 == 0) and t.WindowColors[1] or t.WindowColors[2]
		part({ Name = "Band", Size = V3(len - 2, 0.5, 0.3), CFrame = CF(xc, y, 9.15), Color = col, Material = Enum.Material.Neon }, m)
		part({ Name = "Glass", Size = V3(len - 3, 5.5, 0.3), CFrame = CF(xc, y - 4, 9.05), Color = Color3.fromRGB(20, 26, 50), Material = Enum.Material.Glass, Transparency = 0.1 }, m)
		local lit = rng:NextInteger(1, math.max(1, math.floor(len / 14)))
		for _ = 1, lit do
			local wx = x0 + 3 + rng:NextNumber() * (len - 6)
			part({ Name = "LitWindow", Size = V3(rng:NextNumber(2, 5), 4, 0.3), CFrame = CF(wx, y - 4, 9.2), Color = self:Pick(t.WindowColors), Material = Enum.Material.Neon, Transparency = 0.25 }, m)
		end
	end
	for _, side in ipairs({ -1, 1 }) do
		part({ Name = "EdgeStrip", Size = V3(0.4, 60, 0.4), CFrame = CF(xc + side * (len / 2 - 0.7), top - 32, 9.3), Color = t.EaveTipColor, Material = Enum.Material.Neon }, m)
	end
	-- rooftop props (behind the lane)
	if len >= 30 then
		local ax = x0 + rng:NextNumber(4, len - 8)
		part({ Name = "ACUnit", Size = V3(5, 3.2, 4), CFrame = CF(ax, top + 1.6, -7), Color = Color3.fromRGB(70, 74, 90), Material = Enum.Material.DiamondPlate }, m)
		part({ Name = "Fan", Shape = Enum.PartType.Cylinder, Size = V3(0.3, 2.6, 2.6), CFrame = CF(ax, top + 3.3, -7) * CFrame.Angles(0, 0, RAD(90)), Color = Color3.fromRGB(30, 30, 40), Material = Enum.Material.Metal }, m)
	end
	if len >= 40 and rng:NextNumber() < 0.7 then
		local bx = x0 + rng:NextNumber(10, len - 10)
		local col = self:Pick(t.WindowColors)
		for _, side in ipairs({ -1, 1 }) do
			part({ Name = "Pole", Size = V3(0.5, 8, 0.5), CFrame = CF(bx + side * 6, top + 4, -8), Color = Color3.fromRGB(40, 40, 50), Material = Enum.Material.Metal }, m)
		end
		local board = part({ Name = "Billboard", Size = V3(15, 6, 0.6), CFrame = CF(bx, top + 10, -8), Color = Color3.fromRGB(10, 10, 20), Material = Enum.Material.SmoothPlastic }, m)
		part({ Name = "BillboardFrame", Size = V3(15.6, 0.3, 0.7), CFrame = CF(bx, top + 13.1, -8), Color = col, Material = Enum.Material.Neon }, m)
		part({ Name = "BillboardFrame", Size = V3(15.6, 0.3, 0.7), CFrame = CF(bx, top + 6.9, -8), Color = col, Material = Enum.Material.Neon }, m)
		signGui(board, Enum.NormalId.Back, self:Pick(NEON_WORDS), col)
		self:Light(board, col, 18, 1.6)
	end
	if rng:NextNumber() < 0.5 then
		local ax = x0 + rng:NextNumber(2, len - 2)
		part({ Name = "Antenna", Size = V3(0.3, 10, 0.3), CFrame = CF(ax, top + 5, -9), Color = Color3.fromRGB(60, 60, 70), Material = Enum.Material.Metal }, m)
		part({ Name = "Beacon", Shape = Enum.PartType.Ball, Size = V3(0.8, 0.8, 0.8), CFrame = CF(ax, top + 10.2, -9), Color = Color3.fromRGB(255, 40, 60), Material = Enum.Material.Neon }, m)
	end
	self:Safe(V3(x0 + math.min(8, len / 2), top + 3.5, 0))
	return m
end

local SUNSET_SIGNS = { "RUN", "질주", "네온", "SPEED", "점프", "부스트", "GO!", "RUSH" }

local function buildACUnit(x: number, y: number, z: number, parent: Instance)
	part({ Name = "ACBox", Size = V3(4.6, 3.0, 2.6), CFrame = CF(x, y + 1.5, z), Color = Color3.fromRGB(162, 166, 178), Material = Enum.Material.Metal }, parent)
	part({ Name = "ACGrille", Shape = Enum.PartType.Cylinder, Size = V3(0.25, 2.1, 2.1), CFrame = CF(x - 0.7, y + 1.5, z + 1.32) * CFrame.Angles(0, RAD(90), 0), Color = Color3.fromRGB(40, 44, 54), Material = Enum.Material.Metal }, parent)
	part({ Name = "ACVent", Size = V3(1.2, 2.0, 0.2), CFrame = CF(x + 1.3, y + 1.5, z + 1.32), Color = Color3.fromRGB(58, 62, 74), Material = Enum.Material.DiamondPlate }, parent)
end

local function buildChainFence(x0: number, fenceLen: number, y: number, z: number, parent: Instance)
	local xc = x0 + fenceLen / 2
	local h = 5.4
	local posts = math.max(2, math.floor(fenceLen / 6) + 1)
	for i = 0, posts - 1 do
		local px = x0 + (i / (posts - 1)) * fenceLen
		part({ Name = "FencePost", Size = V3(0.32, h, 0.32), CFrame = CF(px, y + h / 2, z), Color = Color3.fromRGB(92, 98, 114), Material = Enum.Material.Metal }, parent)
	end
	part({ Name = "FenceTopRail", Size = V3(fenceLen + 0.4, 0.28, 0.28), CFrame = CF(xc, y + h, z), Color = Color3.fromRGB(108, 114, 128), Material = Enum.Material.Metal }, parent)
	part({ Name = "FenceMidRail", Size = V3(fenceLen + 0.4, 0.2, 0.2), CFrame = CF(xc, y + h * 0.5, z), Color = Color3.fromRGB(92, 98, 114), Material = Enum.Material.Metal }, parent)
	-- Semi-transparent chain-link wire panel
	part({ Name = "FenceMesh", Size = V3(fenceLen, h - 0.3, 0.08), CFrame = CF(xc, y + h / 2, z), Color = Color3.fromRGB(140, 150, 172), Material = Enum.Material.DiamondPlate, Transparency = 0.62 }, parent)
end

local function buildWaterTower(x: number, y: number, z: number, parent: Instance)
	local steel = Color3.fromRGB(64, 58, 72)
	local rust = Color3.fromRGB(124, 92, 76)
	local legH = 14
	for _, ox in ipairs({ -3.0, 3.0 }) do
		for _, oz in ipairs({ -3.0, 3.0 }) do
			part({ Name = "WTLeg", Size = V3(0.55, legH, 0.55), CFrame = CF(x + ox, y + legH / 2, z + oz), Color = steel, Material = Enum.Material.Metal }, parent)
		end
	end
	-- Cross struts & catwalk platform
	part({ Name = "WTBrace1", Size = V3(6.4, 0.35, 6.4), CFrame = CF(x, y + legH * 0.45, z), Color = steel, Material = Enum.Material.Metal, Transparency = 0.2 }, parent)
	part({ Name = "WTCatwalk", Size = V3(8.6, 0.6, 8.6), CFrame = CF(x, y + legH, z), Color = steel, Material = Enum.Material.DiamondPlate }, parent)
	-- Cylindrical weathered tank + iron bands + cone cap
	part({ Name = "WTTank", Shape = Enum.PartType.Cylinder, Size = V3(8.5, 7.6, 7.6), CFrame = CF(x, y + legH + 4.5, z) * CFrame.Angles(0, 0, RAD(90)), Color = rust, Material = Enum.Material.CorrodedMetal }, parent)
	for _, by in ipairs({ 2.2, 4.6, 7.0 }) do
		part({ Name = "WTBand", Shape = Enum.PartType.Cylinder, Size = V3(0.35, 7.9, 7.9), CFrame = CF(x, y + legH + by, z) * CFrame.Angles(0, 0, RAD(90)), Color = steel, Material = Enum.Material.Metal }, parent)
	end
	part({ Name = "WTRoof1", Shape = Enum.PartType.Cylinder, Size = V3(1.1, 8.8, 8.8), CFrame = CF(x, y + legH + 9.2, z) * CFrame.Angles(0, 0, RAD(90)), Color = Color3.fromRGB(98, 82, 74), Material = Enum.Material.Metal }, parent)
	part({ Name = "WTRoof2", Shape = Enum.PartType.Cylinder, Size = V3(1.8, 5.2, 5.2), CFrame = CF(x, y + legH + 10.6, z) * CFrame.Angles(0, 0, RAD(90)), Color = Color3.fromRGB(98, 82, 74), Material = Enum.Material.Metal }, parent)
	part({ Name = "WTCap", Shape = Enum.PartType.Ball, Size = V3(1.6, 1.6, 1.6), CFrame = CF(x, y + legH + 12.0, z), Color = steel, Material = Enum.Material.Metal }, parent)
end

local function buildHazardLedge(xEdge: number, top: number, zFront: number, side: number, parent: Instance)
	-- High-visibility Yellow/Black safety hazard stripe bar right at the jump/landing ledge!
	local stripeW = 1.0
	local totalW = 5.0
	local startX = side < 0 and xEdge or (xEdge - totalW)
	for i = 0, 4 do
		local isYellow = (i % 2 == 0)
		part({
			Name = "SafetyLedge",
			Size = V3(stripeW, 0.32, 9.4),
			CFrame = CF(startX + (i + 0.5) * stripeW, top + 0.08, 0),
			Color = isYellow and Color3.fromRGB(255, 212, 42) or Color3.fromRGB(26, 26, 34),
			Material = isYellow and Enum.Material.Neon or Enum.Material.SmoothPlastic,
		}, parent)
		-- Front lip stripe visible from 2.5D side camera
		part({
			Name = "SafetyLip",
			Size = V3(stripeW, 1.15, 0.45),
			CFrame = CF(startX + (i + 0.5) * stripeW, top - 0.5, zFront),
			Color = isYellow and Color3.fromRGB(255, 212, 42) or Color3.fromRGB(26, 26, 34),
			Material = isYellow and Enum.Material.Neon or Enum.Material.SmoothPlastic,
		}, parent)
	end
end

function Context:SunsetRooftopBuilding(x0: number, len: number, top: number, opts: { [string]: any }?)
	local t = self.Theme
	local rng = self.Rng
	local m = Instance.new("Model")
	m.Name = "SunsetRooftop"
	m.Parent = self.Folder
	local xc = x0 + len / 2
	local neonCol = (rng:NextNumber() < 0.5) and t.RidgeColor or t.EaveTipColor
	local altNeon = (neonCol == t.RidgeColor) and t.EaveTipColor or t.RidgeColor

	-- 1. Walkable Concrete Rooftop Slab + Parapet Rim
	solid({ Name = "Roof", Size = V3(len, 2.2, 9.2), CFrame = CF(xc, top - 1.1, 0), Color = t.RoofColor, Material = Enum.Material.Concrete }, m)
	-- Full concrete rooftop deck extending slightly forward & back for 3D depth
	part({ Name = "RoofDeck", Size = V3(len + 1.2, 2.0, 21.0), CFrame = CF(xc, top - 1.3, 0), Color = t.RoofTileColor, Material = Enum.Material.Concrete }, m)
	-- Front parapet coping + glowing Cyan/Magenta Neon Ledge Line (crystal-clear platform edge!)
	part({ Name = "NeonRimFront", Size = V3(len + 1.4, 0.42, 0.48), CFrame = CF(xc, top - 0.22, 10.65), Color = neonCol, Material = Enum.Material.Neon }, m)
	part({ Name = "NeonLaneTrim", Size = V3(len, 0.16, 0.32), CFrame = CF(xc, top + 0.04, 4.55), Color = altNeon, Material = Enum.Material.Neon }, m)
	-- High-contrast Yellow/Black Safety Hazard Ledge Stripes on both ends (jump timing!)
	buildHazardLedge(x0, top, 10.65, -1, m)
	buildHazardLedge(x0 + len, top, 10.65, 1, m)

	-- 2. Modern Urban Concrete Building Facade below the roof
	local wallH = 165
	part({ Name = "Wall", Size = V3(len - 0.8, wallH, 19.2), CFrame = CF(xc, top - 2.3 - wallH / 2, 0), Color = t.WallColor, Material = Enum.Material.Concrete }, m)
	-- Subtle concrete floor ledge moldings + glowing apartment windows
	local cols = math.max(2, math.floor((len - 6) / 10))
	local colW = (len - 6) / cols
	for row = 0, 3 do
		local wy = top - 8 - row * 12
		part({ Name = "FloorTrim", Size = V3(len - 0.2, 0.7, 0.5), CFrame = CF(xc, wy + 5.2, 9.8), Color = Color3.fromRGB(68, 62, 78), Material = Enum.Material.Concrete }, m)
		for c = 0, cols - 1 do
			local wx = x0 + 3 + (c + 0.5) * colW
			local lit = rng:NextNumber() > 0.42
			local wcol = lit and self:Pick(t.WindowColors) or Color3.fromRGB(36, 36, 52)
			part({ Name = "WinFrame", Size = V3(4.6, 6.4, 0.45), CFrame = CF(wx, wy, 9.6), Color = Color3.fromRGB(46, 44, 58), Material = Enum.Material.Metal }, m)
			part({
				Name = "Window",
				Size = V3(3.9, 5.7, 0.35),
				CFrame = CF(wx, wy, 9.75),
				Color = wcol,
				Material = lit and Enum.Material.Neon or Enum.Material.Glass,
				Transparency = lit and 0.14 or 0.08,
			}, m)
		end
	end

	-- Metallic air-vent duct & yellow fire-escape ladder on the building front wall
	if len >= 28 then
		local dx = x0 + 4.5
		part({ Name = "WallPipe", Size = V3(1.6, 26, 1.6), CFrame = CF(dx, top - 16, 10.2), Color = Color3.fromRGB(98, 102, 114), Material = Enum.Material.Metal }, m)
		local lx = x0 + len - 4.2
		for _, sx in ipairs({ -0.8, 0.8 }) do
			part({ Name = "LadderRail", Size = V3(0.22, 18, 0.22), CFrame = CF(lx + sx, top - 9, 10.3), Color = Color3.fromRGB(230, 174, 48), Material = Enum.Material.Metal }, m)
		end
		for r = 0, 7 do
			part({ Name = "LadderRung", Size = V3(1.6, 0.18, 0.18), CFrame = CF(lx, top - 2 - r * 2.1, 10.3), Color = Color3.fromRGB(230, 174, 48), Material = Enum.Material.Metal }, m)
		end
	end

	-- Glowing Neon Chevron Arrow Sign (>>>) on front facade pointing forward!
	if len >= 34 and rng:NextNumber() < 0.65 then
		local arrowBoard = part({ Name = "NeonChevron", Size = V3(10, 4.2, 0.35), CFrame = CF(xc, top - 5.2, 10.1), Transparency = 1 }, m)
		signGui(arrowBoard, Enum.NormalId.Back, ">>>", neonCol, Enum.Font.GothamBlack)
	end

	-- 3. Non-Colliding Rooftop Props (CanCollide = false, behind runner lane z = -6..-9)
	-- Chain-link fence along back edge
	if len >= 24 and rng:NextNumber() < 0.72 then
		local fLen = math.min(len - 10, rng:NextInteger(14, 28))
		local fx = x0 + rng:NextNumber(4, math.max(5, len - fLen - 4))
		buildChainFence(fx, fLen, top, -9.4, m)
	end

	-- AC Outdoor Units (에어컨 실외기)
	if len >= 22 then
		local acCount = rng:NextInteger(1, len >= 60 and 3 or 2)
		for i = 1, acCount do
			local ax = x0 + 6 + (i - 0.5) * ((len - 12) / acCount) + rng:NextNumber(-2, 2)
			buildACUnit(ax, top, -7.2, m)
		end
	end

	-- Water Tower (물탱크) on medium/large rooftops
	if len >= 36 and rng:NextNumber() < 0.55 then
		local wx = x0 + rng:NextNumber(10, len - 10)
		buildWaterTower(wx, top, -7.6, m)
	end

	-- Rooftop Penthouse Stairwell Hut + Glowing Neon Sign (네온 간판)
	if len >= 34 and rng:NextNumber() < 0.68 then
		local px = x0 + rng:NextNumber(10, len - 10)
		local signCol = self:Pick(t.NeonColors)
		part({ Name = "Penthouse", Size = V3(12, 8.2, 6.2), CFrame = CF(px, top + 4.1, -7.5), Color = Color3.fromRGB(98, 92, 108), Material = Enum.Material.Concrete }, m)
		part({ Name = "PenthouseDoor", Size = V3(3.2, 6.0, 0.3), CFrame = CF(px - 2.2, top + 3.0, -4.3), Color = Color3.fromRGB(64, 62, 74), Material = Enum.Material.Metal }, m)
		part({ Name = "PenthouseNeon", Size = V3(12.6, 0.45, 6.8), CFrame = CF(px, top + 8.3, -7.5), Color = signCol, Material = Enum.Material.Neon }, m)
		-- Neon Sign Frame on top of penthouse
		for _, sx in ipairs({ -4.2, 4.2 }) do
			part({ Name = "SignPole", Size = V3(0.35, 3.2, 0.35), CFrame = CF(px + sx, top + 9.8, -7.5), Color = Color3.fromRGB(50, 50, 62), Material = Enum.Material.Metal }, m)
		end
		local signBox = part({ Name = "NeonSign", Size = V3(10.5, 4.6, 0.55), CFrame = CF(px, top + 12.2, -7.5), Color = Color3.fromRGB(22, 16, 34), Material = Enum.Material.SmoothPlastic }, m)
		part({ Name = "SignBorderT", Size = V3(11.0, 0.32, 0.65), CFrame = CF(px, top + 14.6, -7.5), Color = signCol, Material = Enum.Material.Neon }, m)
		part({ Name = "SignBorderB", Size = V3(11.0, 0.32, 0.65), CFrame = CF(px, top + 9.8, -7.5), Color = signCol, Material = Enum.Material.Neon }, m)
		signGui(signBox, Enum.NormalId.Back, self:Pick(SUNSET_SIGNS), signCol, Enum.Font.GothamBlack)
		self:Light(signBox, signCol, 18, 1.3)
	elseif len >= 30 and rng:NextNumber() < 0.55 then
		-- Angled Solar Panels (태양광 패널)
		local sx0 = x0 + rng:NextNumber(8, len - 14)
		for i = 0, 2 do
			part({ Name = "SolarPanel", Size = V3(3.2, 0.25, 4.0), CFrame = CF(sx0 + i * 3.8, top + 1.5, -7.2) * CFrame.Angles(RAD(24), 0, 0), Color = Color3.fromRGB(48, 72, 128), Material = Enum.Material.Glass }, m)
			part({ Name = "SolarFrame", Size = V3(3.4, 0.2, 4.2), CFrame = CF(sx0 + i * 3.8, top + 1.35, -7.2) * CFrame.Angles(RAD(24), 0, 0), Color = Color3.fromRGB(140, 146, 164), Material = Enum.Material.Metal }, m)
		end
	end

	self:Safe(V3(x0 + math.min(8, len / 2), top + 3.5, 0))
	return m
end

function Context:Building(x0: number, len: number, top: number, opts: { [string]: any }?)
	if self.Theme.BackgroundStyle == "SunsetCity" then
		return self:SunsetRooftopBuilding(x0, len, top, opts)
	elseif self.Theme.BackgroundStyle == "Skyscraper" then
		return self:CyberBuilding(x0, len, top, opts)
	end
	return self:OrientalBuilding(x0, len, top, opts)
end

------------------------------------------------------------------------
-- Stylized Multi-Tier Oriental Pagoda Tower (kept for OrientalNight theme)
------------------------------------------------------------------------
function Context:PagodaTower(x: number, eaveY: number, z: number, tiers: number, baseW: number, parent: Instance)
	local t = self.Theme
	local roofCol = t.RoofTileColor or Color3.fromRGB(40, 42, 52)
	local redCol = t.PagodaRed or Color3.fromRGB(168, 36, 30)
	local glowCol = t.FarLightColor or Color3.fromRGB(255, 174, 68)
	local gold = Color3.fromRGB(255, 210, 88)

	local m = Instance.new("Model")
	m.Name = "PagodaTower"
	m.Parent = parent

	local tierH = 6.2
	local roofH = 1.6
	local totalBodyH = tiers * (tierH + roofH)
	local baseY = eaveY - totalBodyH + 8

	part({ Name = "Pedestal", Size = V3(baseW + 8, 95, baseW + 8), CFrame = CF(x, baseY - 47.5, z), Color = Color3.fromRGB(92, 90, 96), Material = Enum.Material.Cobblestone }, m)
	part({ Name = "PedestalTrim", Size = V3(baseW + 10, 2.2, baseW + 10), CFrame = CF(x, baseY + 1.1, z), Color = Color3.fromRGB(132, 128, 124), Material = Enum.Material.Cobblestone }, m)

	local y = baseY + 2.2
	for k = 0, tiers - 1 do
		local w = math.max(baseW - k * 2.1, 7)
		local eaveW = w + 7.2
		part({ Name = "GlowCore", Size = V3(w - 1.2, tierH - 0.8, w - 1.2), CFrame = CF(x, y + tierH / 2, z), Color = glowCol, Material = Enum.Material.Neon }, m)
		for _, sx in ipairs({ -1, 1 }) do
			for _, sz in ipairs({ -1, 1 }) do
				part({ Name = "Col", Size = V3(1.1, tierH, 1.1), CFrame = CF(x + sx * (w / 2 - 0.5), y + tierH / 2, z + sz * (w / 2 - 0.5)), Color = redCol, Material = Enum.Material.Wood }, m)
			end
		end
		part({ Name = "Railing", Size = V3(w + 1.6, 1.2, w + 1.6), CFrame = CF(x, y + 0.7, z), Color = redCol, Material = Enum.Material.Wood }, m)
		y += tierH
		part({ Name = "EaveRoof", Size = V3(eaveW, roofH, eaveW), CFrame = CF(x, y + roofH / 2, z), Color = roofCol, Material = Enum.Material.Slate }, m)
		part({ Name = "EaveUnder", Size = V3(eaveW - 1.2, 0.55, eaveW - 1.2), CFrame = CF(x, y - 0.15, z), Color = redCol, Material = Enum.Material.Wood }, m)
		for _, sx in ipairs({ -1, 1 }) do
			part({
				ClassName = "WedgePart",
				Name = "CornerCurl",
				Size = V3(2.2, 2.0, 2.4),
				CFrame = CF(x + sx * (eaveW / 2 + 0.8), y + 1.4, z + eaveW / 2 - 0.5) * CFrame.Angles(0, RAD(sx * 90), 0),
				Color = roofCol,
				Material = Enum.Material.Slate,
			}, m)
		end
		y += roofH
	end

	local topW = math.max(baseW - (tiers - 1) * 2.1, 7) + 4
	part({ Name = "Crown1", Size = V3(topW * 0.72, 2.4, topW * 0.72), CFrame = CF(x, y + 1.2, z), Color = roofCol, Material = Enum.Material.Slate }, m)
	part({ Name = "Crown2", Size = V3(topW * 0.4, 2.2, topW * 0.4), CFrame = CF(x, y + 3.4, z), Color = roofCol, Material = Enum.Material.Slate }, m)
	part({ Name = "Spire", Shape = Enum.PartType.Cylinder, Size = V3(8.5, 1.0, 1.0), CFrame = CF(x, y + 8.4, z) * CFrame.Angles(0, 0, RAD(90)), Color = gold, Material = Enum.Material.Neon }, m)
	return m
end

------------------------------------------------------------------------
-- gameplay props (Wire Anchors: Tower Crane Hook / Glowing Cyan-Magenta Neon Ring)
------------------------------------------------------------------------
local function tagAnchorGlow(p: BasePart, baseCol: Color3, anchorPos: Vector3)
	p:SetAttribute("BaseColor", baseCol)
	p:SetAttribute("AnchorPos", anchorPos)
	CollectionService:AddTag(p, "AnchorGlow")
end

function Context:Anchor(pos: Vector3, withTower: boolean?)
	local t = self.Theme
	local m = Instance.new("Model")
	m.Name = "WireAnchor"
	m.Parent = self.AnchorFolder
	local hook = part({ Name = "Hook", Size = V3(1, 1, 1), CFrame = CF(pos), Transparency = 1 }, m)
	CollectionService:AddTag(hook, "WireAnchor")
	m.PrimaryPart = hook

	if t.AnchorStyle == "TowerCrane" then
		-- Alternate signature Cyan & Magenta glowing neon anchors!
		local neonCol = (self.Rng:NextNumber() < 0.55) and Color3.fromRGB(0, 236, 255) or Color3.fromRGB(255, 62, 212)
		local craneCol = t.CraneColor or Color3.fromRGB(186, 114, 62)

		-- Outer glowing Neon Ring (10 segments for smooth luminous circle facing camera)
		for i = 1, 10 do
			local a = (i / 10) * math.pi * 2
			local seg = part({
				Name = "NeonRing",
				Size = V3(0.42, 1.18, 0.42),
				CFrame = CF(pos) * CFrame.Angles(0, 0, a) * CF(0, 1.65, 0),
				Color = neonCol,
				Material = Enum.Material.Neon,
			}, m)
			tagAnchorGlow(seg, neonCol, pos)
		end
		-- Inner concentric neon core ring
		for i = 1, 8 do
			local a = (i / 8) * math.pi * 2
			local inner = part({
				Name = "NeonRingInner",
				Size = V3(0.24, 0.72, 0.24),
				CFrame = CF(pos) * CFrame.Angles(0, 0, a) * CF(0, 0.9, 0),
				Color = neonCol:Lerp(Color3.new(1, 1, 1), 0.35),
				Material = Enum.Material.Neon,
			}, m)
			tagAnchorGlow(inner, neonCol, pos)
		end

		if withTower ~= false then
			-- Towering urban Construction Crane behind the chasm (z = -18) + glowing laser drop cable!
			local craneZ = -18
			local jibY = pos.Y + 18
			local mastX = pos.X + (self.Rng:NextNumber() < 0.5 and 16 or -16)
			local dir = mastX > pos.X and -1 or 1

			-- Crane steel lattice mast extending down into the dusk mist
			part({ Name = "CraneMast", Size = V3(3.4, 140, 3.4), CFrame = CF(mastX, jibY - 66, craneZ), Color = craneCol, Material = Enum.Material.Metal }, m)
			-- Operator cab
			part({ Name = "CraneCab", Size = V3(4.6, 5.2, 4.6), CFrame = CF(mastX + dir * 2.2, jibY - 4.2, craneZ + 1.8), Color = Color3.fromRGB(64, 68, 82), Material = Enum.Material.Metal }, m)
			part({ Name = "CraneCabWin", Size = V3(3.6, 2.4, 0.3), CFrame = CF(mastX + dir * 2.2, jibY - 3.6, craneZ + 4.2), Color = Color3.fromRGB(255, 198, 116), Material = Enum.Material.Neon }, m)
			-- Horizontal jib arm extending across the gap + forward trolley boom to z = 0
			part({ Name = "CraneJib", Size = V3(36, 2.6, 2.8), CFrame = CF(mastX + dir * 12, jibY, craneZ), Color = craneCol, Material = Enum.Material.Metal }, m)
			part({ Name = "CraneApex", ClassName = "WedgePart", Size = V3(3.0, 9.0, 3.0), CFrame = CF(mastX, jibY + 5.6, craneZ), Color = craneCol, Material = Enum.Material.Metal }, m)
			-- Forward boom reaching to the runner plane (z = 0)
			part({ Name = "CraneBoom", Size = V3(1.6, 1.6, math.abs(craneZ) + 2), CFrame = CF(pos.X, jibY - 0.5, craneZ / 2), Color = craneCol, Material = Enum.Material.Metal }, m)
			-- Trolley clamp + glowing neon drop cable straight down to the grapple ring!
			part({ Name = "CraneTrolley", Size = V3(2.8, 1.8, 2.4), CFrame = CF(pos.X, jibY - 1.4, 0), Color = Color3.fromRGB(54, 58, 72), Material = Enum.Material.Metal }, m)
			local cable = part({ Name = "NeonCable", Size = V3(0.32, jibY - pos.Y - 2.6, 0.32), CFrame = CF(pos.X, (jibY + pos.Y) * 0.5 - 0.3, 0), Color = neonCol, Material = Enum.Material.Neon }, m)
			tagAnchorGlow(cable, neonCol, pos)
		else
			-- Floating glowing hover-clamp above roofs (clean & readable)
			local cap = part({ Name = "HoverCap", Size = V3(2.4, 0.7, 2.4), CFrame = CF(pos + V3(0, 2.3, 0)), Color = Color3.fromRGB(48, 52, 68), Material = Enum.Material.Metal }, m)
			local trim = part({ Name = "HoverTrim", Size = V3(2.7, 0.28, 2.7), CFrame = CF(pos + V3(0, 2.3, 0)), Color = neonCol, Material = Enum.Material.Neon }, m)
			tagAnchorGlow(trim, neonCol, pos)
			local _ = cap
		end

		local anchorLight = self:Light(hook, neonCol, 22, 1.6)
		anchorLight:SetAttribute("BaseBrightness", 1.6)
		anchorLight:SetAttribute("AnchorPos", pos)
		CollectionService:AddTag(anchorLight, "AnchorLight")
		return hook
	end

	-- Fallback ring for OrientalNight / CyberNeon themes
	for i = 1, 8 do
		local a = (i / 8) * math.pi * 2
		local seg = part({ Name = "Ring", Size = V3(0.38, 0.95, 0.38), CFrame = CF(pos) * CFrame.Angles(0, 0, a) * CF(0, 1.15, 0), Color = Color3.fromRGB(255, 218, 96), Material = Enum.Material.Neon }, m)
		tagAnchorGlow(seg, Color3.fromRGB(255, 218, 96), pos)
	end

	if t.AnchorStyle == "Drone" then
		local body = part({ Name = "DroneBody", Size = V3(3, 1, 3), CFrame = CF(pos + V3(0, 2.2, 0)), Color = Color3.fromRGB(30, 32, 44), Material = Enum.Material.Metal }, m)
		for _, d in ipairs({ V3(2, 0, 2), V3(-2, 0, 2), V3(2, 0, -2), V3(-2, 0, -2) }) do
			part({ Name = "Arm", Size = V3(0.3, 0.3, 0.3), CFrame = CF(pos + V3(0, 2.4, 0) + d * 0.6), Color = Color3.fromRGB(60, 60, 70) }, m)
			part({ Name = "Rotor", Shape = Enum.PartType.Cylinder, Size = V3(0.15, 2.2, 2.2), CFrame = CF(pos + V3(0, 2.6, 0) + d) * CFrame.Angles(0, 0, RAD(90)), Color = t.AnchorColor, Material = Enum.Material.Neon, Transparency = 0.35 }, m)
		end
		part({ Name = "Eye", Shape = Enum.PartType.Ball, Size = V3(1.2, 1.2, 1.2), CFrame = CF(pos + V3(0, 1.6, 0.9)), Color = t.AnchorColor, Material = Enum.Material.Neon }, m)
		local l = self:Light(body, t.AnchorColor, 18, 2)
		l:SetAttribute("BaseBrightness", 2)
		l:SetAttribute("AnchorPos", pos)
		CollectionService:AddTag(l, "AnchorLight")
	elseif t.AnchorStyle == "PagodaEave" and withTower ~= false then
		local towerZ = -15
		self:PagodaTower(pos.X, pos.Y + 4, towerZ, 4, 15, m)
		part({ Name = "CraneArm", Size = V3(1.1, 1.1, math.abs(towerZ) + 2), CFrame = CF(pos.X, pos.Y + 4.2, towerZ / 2), Color = t.PagodaRed or Color3.fromRGB(168, 36, 30), Material = Enum.Material.Wood }, m)
		part({ Name = "CraneGoldTip", Size = V3(1.4, 1.4, 1.4), CFrame = CF(pos.X, pos.Y + 4.2, 0.8), Color = Color3.fromRGB(255, 210, 88), Material = Enum.Material.Metal }, m)
		part({ Name = "Cord", Size = V3(0.16, 2.8, 0.16), CFrame = CF(pos + V3(0, 2.6, 0)), Color = Color3.fromRGB(48, 30, 24) }, m)
		local lantern = part({ Name = "PaperLantern", Shape = Enum.PartType.Cylinder, Size = V3(3.0, 2.6, 2.6), CFrame = CF(pos + V3(0, 2.4, 0)) * CFrame.Angles(0, 0, RAD(90)), Color = t.AnchorColor, Material = Enum.Material.Neon }, m)
		part({ Name = "CapTop", Shape = Enum.PartType.Cylinder, Size = V3(0.4, 2.9, 2.9), CFrame = CF(pos + V3(0, 4.0, 0)) * CFrame.Angles(0, 0, RAD(90)), Color = Color3.fromRGB(58, 26, 20), Material = Enum.Material.Wood }, m)
		part({ Name = "CapBot", Shape = Enum.PartType.Cylinder, Size = V3(0.4, 2.9, 2.9), CFrame = CF(pos + V3(0, 0.8, 0)) * CFrame.Angles(0, 0, RAD(90)), Color = Color3.fromRGB(58, 26, 20), Material = Enum.Material.Wood }, m)
		local l = self:Light(lantern, t.AnchorColor, 24, 2.2)
		l:SetAttribute("BaseBrightness", 2.2)
		l:SetAttribute("AnchorPos", pos)
		CollectionService:AddTag(l, "AnchorLight")
	else
		part({ Name = "Cord", Size = V3(0.12, 2, 0.12), CFrame = CF(pos + V3(0, 2.2, 0)), Color = Color3.fromRGB(40, 30, 30) }, m)
		local body = part({ Name = "Paper", Shape = Enum.PartType.Cylinder, Size = V3(3.6, 3, 3), CFrame = CF(pos + V3(0, 5, 0)) * CFrame.Angles(0, 0, RAD(90)), Color = t.AnchorColor, Material = Enum.Material.Neon }, m)
		part({ Name = "Cap", Shape = Enum.PartType.Cylinder, Size = V3(0.5, 3.3, 3.3), CFrame = CF(pos + V3(0, 6.9, 0)) * CFrame.Angles(0, 0, RAD(90)), Color = Color3.fromRGB(60, 20, 20), Material = Enum.Material.Wood }, m)
		part({ Name = "Cap", Shape = Enum.PartType.Cylinder, Size = V3(0.5, 3.3, 3.3), CFrame = CF(pos + V3(0, 3.1, 0)) * CFrame.Angles(0, 0, RAD(90)), Color = Color3.fromRGB(60, 20, 20), Material = Enum.Material.Wood }, m)
		part({ Name = "Tassel", Size = V3(0.3, 1.4, 0.3), CFrame = CF(pos + V3(0, 1.8, 0.8)), Color = Color3.fromRGB(255, 220, 80), Material = Enum.Material.Neon }, m)
		local l = self:Light(body, t.AnchorColor, 20, 2)
		l:SetAttribute("BaseBrightness", 2)
		l:SetAttribute("AnchorPos", pos)
		CollectionService:AddTag(l, "AnchorLight")
	end
	return hook
end

function Context:Obstacle(x: number, top: number)
	local t = self.Theme
	local m = Instance.new("Model")
	m.Name = "Obstacle"
	m.Parent = self.Folder
	local hit = part({ Name = "Hitbox", Size = V3(3.6, 5.2, 6), CFrame = CF(x, top + 2.6, 0), Transparency = 1, CanQuery = true }, m)
	CollectionService:AddTag(hit, "Obstacle")
	if t.AnchorStyle == "Drone" or t.AnchorStyle == "TowerCrane" then
		-- Urban rooftop neon hazard barricade (clear visual silhouette!)
		for _, z in ipairs({ -3.2, 3.2 }) do
			part({ Name = "Post", Size = V3(0.8, 5.2, 0.8), CFrame = CF(x, top + 2.6, z), Color = Color3.fromRGB(52, 54, 68), Material = Enum.Material.Metal }, m)
		end
		for _, y in ipairs({ 1.6, 3.2, 4.7 }) do
			part({ Name = "Laser", Size = V3(0.28, 0.28, 6.4), CFrame = CF(x, top + y, 0), Color = Color3.fromRGB(255, 58, 160), Material = Enum.Material.Neon }, m)
		end
		part({ Name = "BarricadeBase", Size = V3(2.8, 1.2, 6.6), CFrame = CF(x, top + 0.6, 0), Color = Color3.fromRGB(255, 208, 42), Material = Enum.Material.Concrete }, m)
	else
		part({ Name = "Crate", Size = V3(3.6, 3.4, 4.4), CFrame = CF(x, top + 1.7, 0) * CFrame.Angles(0, RAD(self.Rng:NextNumber(-8, 8)), 0), Color = t.ObstacleColor, Material = Enum.Material.WoodPlanks }, m)
		part({ Name = "Crate", Size = V3(2.6, 2.2, 3), CFrame = CF(x + 0.2, top + 4.5, 0) * CFrame.Angles(0, RAD(self.Rng:NextNumber(-20, 20)), 0), Color = t.ObstacleColor:Lerp(Color3.new(1, 1, 1), 0.15), Material = Enum.Material.WoodPlanks }, m)
		part({ Name = "Seal", Size = V3(1.2, 1.2, 0.1), CFrame = CF(x, top + 1.8, 2.25), Color = t.AccentColor, Material = Enum.Material.Neon }, m)
	end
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
			Size = V3(0.6, r * 2 * math.pi / segments * 1.05, 0.6),
			CFrame = CF(pos) * CFrame.Angles(0, 0, a) * CF(r, 0, 0),
			Color = Color3.fromRGB(255, 220, 60),
			Material = Enum.Material.Neon,
		}, m)
	end
	self:Light(center, Color3.fromRGB(255, 210, 80), 14, 2)
	return center
end

------------------------------------------------------------------------
-- CHUNKS
------------------------------------------------------------------------
local Chunks = {}

Chunks.Hops = {
	Weight = 2.5,
	Build = function(ctx, x: number, top: number)
		local rng = ctx.Rng
		local n = rng:NextInteger(3, 4)
		local heights = { top }
		for i = 2, n do
			heights[i] = ctx:NextTop(heights[i - 1], -4, 3)
		end
		local cx = x
		for i = 1, n do
			local len = rng:NextInteger(26, 42)
			local h = heights[i]
			ctx:Building(cx, len, h)
			ctx:CoinLine(V3(cx + 5, h + 3, 0), V3(cx + len - 6, h + 3, 0), math.floor(len / 6))
			local gap = rng:NextInteger(11, 16)
			if i < n then
				ctx:CoinArc(V3(cx + len - 1, h + 3.5, 0), V3(cx + len + gap + 1, heights[i + 1] + 3.5, 0), 6, 4)
				-- Overhead anchor lets skilled runners wire-sling across multiple roofs for Bonus coins!
				if i % 2 == 1 then
					local ax = cx + len + gap * 0.5
					local ay = math.max(h, heights[i + 1]) + 28
					ctx:Anchor(V3(ax, ay, 0))
					ctx:CoinArc(V3(ax - 12, ay - 14, 0), V3(ax + 16, ay - 12, 0), -4, 5, "Bonus")
				end
			end
			cx += len + gap
		end
		return cx, heights[n]
	end,
}

Chunks.LongRun = {
	Weight = 2,
	Build = function(ctx, x: number, top: number)
		local rng = ctx.Rng
		local len = rng:NextInteger(130, 170)
		ctx:Building(x, len, top)
		local obstacleXs = { x + len * 0.33, x + len * 0.66 }
		if len > 150 then
			obstacleXs = { x + len * 0.28, x + len * 0.55, x + len * 0.8 }
		end
		local last = x + 6
		for idx, ox in ipairs(obstacleXs) do
			ctx:Obstacle(ox, top)
			ctx:CoinLine(V3(last, top + 3, 0), V3(ox - 12, top + 3, 0), math.max(2, math.floor((ox - 12 - last) / 5)))
			ctx:CoinArc(V3(ox - 9, top + 4, 0), V3(ox + 9, top + 4, 0), 7, 5)
			-- High-speed wire route right above the obstacles + Bonus coin in the sky!
			ctx:Anchor(V3(ox + 4, top + 30 + (idx % 2) * 3, 0), false)
			ctx:Coin(V3(ox + 4, top + 16, 0), "Bonus")
			if idx == 1 then
				ctx:Coin(V3(ox + 15, top + 3.4, 0), "Boost")
			end
			last = ox + 12
		end
		ctx:CoinLine(V3(last, top + 3, 0), V3(x + len - 6, top + 3, 0), math.max(2, math.floor((x + len - 6 - last) / 5)))
		return x + len + rng:NextInteger(10, 14), top
	end,
}

Chunks.WireGap = {
	Weight = 3.5,
	Build = function(ctx, x: number, top: number)
		local rng = ctx.Rng
		local l1 = rng:NextInteger(30, 40)
		ctx:Building(x, l1, top)
		ctx:CoinLine(V3(x + 5, top + 3, 0), V3(x + l1 - 5, top + 3, 0), math.floor(l1 / 6))
		local gap = rng:NextInteger(56, 78)
		local gx = x + l1
		local ax = gx + gap * 0.42
		local ay = top + rng:NextInteger(28, 33)
		ctx:Anchor(V3(ax, ay, 0))
		local top2 = ctx:NextTop(top, -5, 3)
		-- Airborne wire swing arc filled with high-score Bonus coins!
		ctx:CoinArc(V3(gx + 6, top + 4, 0), V3(gx + gap - 4, top2 + 5, 0), -8, 7, "Bonus")
		if rng:NextNumber() < 0.55 then
			ctx:BoostRing(V3(ax + 22, ay - 13, 0))
		else
			ctx:Coin(V3(ax + 18, ay - 14, 0), "Boost")
		end
		local l2 = rng:NextInteger(44, 58)
		ctx:Building(gx + gap, l2, top2)
		ctx:Coin(V3(gx + gap + 6, top2 + 3.4, 0), "Boost")
		ctx:CoinLine(V3(gx + gap + 12, top2 + 3, 0), V3(gx + gap + l2 - 5, top2 + 3, 0), math.max(2, math.floor((l2 - 12) / 7)))
		return gx + gap + l2 + rng:NextInteger(10, 14), top2
	end,
}

Chunks.WireChain = {
	Weight = 3,
	Build = function(ctx, x: number, top: number)
		local rng = ctx.Rng
		local l1 = rng:NextInteger(28, 34)
		ctx:Building(x, l1, top)
		local gx = x + l1
		local gap = rng:NextInteger(130, 175)
		local n = math.max(3, math.floor(gap / 42))
		local first = gx + 20
		local lastX = gx + gap - 24
		local prev
		for i = 1, n do
			local ax = first + (lastX - first) * ((i - 1) / (n - 1))
			local ay = top + ((i % 2 == 0) and rng:NextInteger(31, 35) or rng:NextInteger(27, 31))
			ctx:Anchor(V3(ax, ay, 0))
			if prev then
				ctx:CoinArc(V3(prev.X + 4, prev.Y - 20, 0), V3(ax - 4, ay - 20, 0), -6, 5, "Bonus")
			end
			prev = V3(ax, ay, 0)
		end
		ctx:Coin(V3((first + lastX) / 2, top + 16, 0), "Boost")
		local top2 = ctx:NextTop(top, -6, 2)
		local l2 = rng:NextInteger(50, 64)
		ctx:Building(gx + gap, l2, top2)
		ctx:CoinLine(V3(gx + gap + 8, top2 + 3, 0), V3(gx + gap + l2 - 5, top2 + 3, 0), math.floor(l2 / 7))
		return gx + gap + l2 + rng:NextInteger(9, 12), top2
	end,
}

Chunks.CoinArch = {
	Weight = 2,
	Build = function(ctx, x: number, top: number)
		local rng = ctx.Rng
		local l1 = rng:NextInteger(34, 40)
		ctx:Building(x, l1, top)
		local gx = x + l1
		local gap = rng:NextInteger(18, 24)
		local top2 = ctx:NextTop(top, -3, 2)
		ctx:CoinArc(V3(gx - 6, top + 4, 0), V3(gx + gap + 6, top2 + 4, 0), 15, 9, "Bonus")
		ctx:Anchor(V3(gx + gap * 0.5, top + 36, 0))
		local l2 = rng:NextInteger(38, 48)
		ctx:Building(gx + gap, l2, top2)
		ctx:Coin(V3(gx + gap + 7, top2 + 3.4, 0), "Boost")
		ctx:CoinLine(V3(gx + gap + 13, top2 + 3, 0), V3(gx + gap + l2 - 5, top2 + 3, 0), math.max(2, math.floor((l2 - 12) / 7)))
		return gx + gap + l2 + rng:NextInteger(9, 12), top2
	end,
}

Chunks.Steps = {
	Weight = 1.5,
	Build = function(ctx, x: number, top: number)
		local rng = ctx.Rng
		local cx = x
		local h = top
		for i = 1, 4 do
			local len = rng:NextInteger(22, 26)
			ctx:Building(cx, len, h)
			if i == 4 then
				ctx:Coin(V3(cx + len * 0.5, h + 3.4, 0), "Boost")
			else
				ctx:CoinLine(V3(cx + 4, h + 3, 0), V3(cx + len - 4, h + 3, 0), 3)
			end
			cx += len + 7
			if i < 4 then
				h = math.min(h + 3, 20)
			end
		end
		cx += 9
		local low = math.max(h - 10, -12)
		ctx:CoinArc(V3(cx - 16, h + 4, 0), V3(cx + 4, low + 4, 0), 4, 5, "Bonus")
		local len = rng:NextInteger(46, 56)
		ctx:Building(cx, len, low)
		ctx:CoinLine(V3(cx + 8, low + 3, 0), V3(cx + len - 5, low + 3, 0), math.floor(len / 7))
		return cx + len + rng:NextInteger(9, 12), low
	end,
}

Chunks.DropWire = {
	Weight = 1.5,
	Build = function(ctx, x: number, top: number)
		local rng = ctx.Rng
		local l1 = rng:NextInteger(36, 44)
		ctx:Building(x, l1, top)
		ctx:CoinLine(V3(x + 5, top + 3, 0), V3(x + l1 - 5, top + 3, 0), math.floor(l1 / 6))
		local gx = x + l1
		local gap = rng:NextInteger(34, 42)
		local low = math.max(top - rng:NextInteger(7, 11), -12)
		ctx:Anchor(V3(gx + gap * 0.45, top + 34, 0))
		ctx:CoinArc(V3(gx + 4, top + 5, 0), V3(gx + gap, low + 5, 0), 10, 7, "Bonus")
		local l2 = rng:NextInteger(50, 62)
		ctx:Building(gx + gap, l2, low)
		ctx:Coin(V3(gx + gap + 8, low + 3.4, 0), "Boost")
		ctx:CoinLine(V3(gx + gap + 14, low + 3, 0), V3(gx + gap + l2 - 5, low + 3, 0), math.max(2, math.floor((l2 - 14) / 7)))
		return gx + gap + l2 + rng:NextInteger(9, 12), low
	end,
}

ChunkLibrary.Chunks = Chunks

------------------------------------------------------------------------
-- start / finish
------------------------------------------------------------------------
local function toriiGate(ctx, x: number, top: number, color: Color3, width: number, height: number, label: string?)
	local m = Instance.new("Model")
	m.Name = "Gate"
	m.Parent = ctx.Folder
	for _, z in ipairs({ -width / 2, width / 2 }) do
		part({ Name = "Post", Shape = Enum.PartType.Cylinder, Size = V3(height, 1.6, 1.6), CFrame = CF(x, top + height / 2, z) * CFrame.Angles(0, 0, RAD(90)), Color = color, Material = Enum.Material.SmoothPlastic }, m)
		part({ Name = "Foot", Size = V3(2.2, 1, 2.2), CFrame = CF(x, top + 0.5, z), Color = Color3.fromRGB(20, 20, 24) }, m)
	end
	local lintel = part({ Name = "Kasagi", Size = V3(2.2, 1.6, width + 7), CFrame = CF(x, top + height + 0.6, 0), Color = Color3.fromRGB(24, 20, 26) }, m)
	part({ Name = "Shimaki", Size = V3(1.8, 1.2, width + 5), CFrame = CF(x, top + height - 0.8, 0), Color = color }, m)
	part({ Name = "Nuki", Size = V3(1.2, 1, width + 2), CFrame = CF(x, top + height - 4, 0), Color = color }, m)
	if label then
		local plaque = part({ Name = "Plaque", Size = V3(0.6, 3, 6), CFrame = CF(x + 0.9, top + height - 2.4, 0), Color = Color3.fromRGB(20, 18, 28) }, m)
		signGui(plaque, Enum.NormalId.Right, label, Color3.fromRGB(255, 220, 120))
		local front = part({ Name = "FrontSign", Size = V3(10, 3.4, 0.4), CFrame = CF(x, top + height + 3.4, width / 2 + 1), Color = Color3.fromRGB(20, 18, 28) }, m)
		signGui(front, Enum.NormalId.Back, label, Color3.fromRGB(255, 220, 120))
	end
	local _ = lintel
	return m
end

local function urbanNeonGate(ctx, x: number, top: number, color: Color3, width: number, height: number, label: string)
	local m = Instance.new("Model")
	m.Name = "NeonGate"
	m.Parent = ctx.Folder
	local steel = Color3.fromRGB(48, 50, 64)
	for _, z in ipairs({ -width / 2, width / 2 }) do
		part({ Name = "Pillar", Size = V3(1.6, height, 1.6), CFrame = CF(x, top + height / 2, z), Color = steel, Material = Enum.Material.Metal }, m)
		part({ Name = "PillarStrip", Size = V3(1.75, height - 1, 0.35), CFrame = CF(x, top + height / 2, z + (z > 0 and 0.7 or -0.7)), Color = color, Material = Enum.Material.Neon }, m)
	end
	part({ Name = "GantryTop", Size = V3(2.2, 1.8, width + 3.6), CFrame = CF(x, top + height + 0.6, 0), Color = steel, Material = Enum.Material.Metal }, m)
	part({ Name = "GantryNeon", Size = V3(2.5, 0.45, width + 4.0), CFrame = CF(x, top + height + 1.6, 0), Color = color, Material = Enum.Material.Neon }, m)
	local front = part({ Name = "FrontSign", Size = V3(11.5, 3.8, 0.55), CFrame = CF(x, top + height + 3.8, width / 2 + 0.4), Color = Color3.fromRGB(20, 16, 32) }, m)
	signGui(front, Enum.NormalId.Back, label, color, Enum.Font.GothamBlack)
	return m
end

function ChunkLibrary.BuildStart(ctx, top: number)
	local x0 = Config.Track.StartX - 40
	local len = 110
	ctx:Building(x0, len, top)
	local color = ctx.Theme.RidgeColor or ctx.Theme.AccentColor
	if ctx.Theme.BackgroundStyle == "SunsetCity" or ctx.Theme.BackgroundStyle == "Skyscraper" then
		urbanNeonGate(ctx, Config.Track.StartX + 16, top, color, 11, 14, "출발")
	else
		toriiGate(ctx, Config.Track.StartX + 16, top, ctx.Theme.AccentColor, 11, 14, "출발")
	end
	part({ Name = "StartLine", Size = V3(1.2, 0.12, 8), CFrame = CF(Config.Track.StartX + 16, top + 0.06, 0), Color = Color3.new(1, 1, 1), Material = Enum.Material.Neon }, ctx.Folder)
	ctx:CoinLine(V3(Config.Track.StartX + 24, top + 3, 0), V3(x0 + len - 6, top + 3, 0), 8)
	local spawn = CFrame.new(Config.Track.StartX + 4, top + 4, 0) * CFrame.Angles(0, -math.pi / 2, 0)
	return x0 + len + 10, spawn
end

function ChunkLibrary.BuildFinish(ctx, x: number, top: number)
	local len = 170
	ctx:Building(x, len, top)
	local finishX = x + 34
	if ctx.Theme.BackgroundStyle == "SunsetCity" or ctx.Theme.BackgroundStyle == "Skyscraper" then
		urbanNeonGate(ctx, finishX, top, Color3.fromRGB(255, 212, 72), 11, 16, "결승선")
	else
		toriiGate(ctx, finishX, top, Color3.fromRGB(255, 200, 60), 11, 16, "결승선")
	end
	for i = 0, 7 do
		for j = 0, 1 do
			local white = (i + j) % 2 == 0
			part({
				Name = "Checker",
				Size = V3(1, 0.12, 1),
				CFrame = CF(finishX - 0.5 + j, top + 0.06, -3.5 + i),
				Color = white and Color3.new(1, 1, 1) or Color3.fromRGB(20, 20, 20),
				Material = white and Enum.Material.Neon or Enum.Material.SmoothPlastic,
			}, ctx.Folder)
		end
	end
	-- confetti cannons
	for _, z in ipairs({ -6, 6 }) do
		local cannon = part({ Name = "Confetti", Size = V3(1, 1, 1), CFrame = CF(finishX, top + 17, z), Transparency = 1 }, ctx.Folder)
		local e = Instance.new("ParticleEmitter")
		e.Texture = "rbxasset://textures/particles/sparkles_main.dds"
		e.Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.fromRGB(0, 236, 255)),
			ColorSequenceKeypoint.new(0.33, Color3.fromRGB(255, 220, 60)),
			ColorSequenceKeypoint.new(0.66, Color3.fromRGB(255, 70, 210)),
			ColorSequenceKeypoint.new(1, Color3.fromRGB(255, 255, 255)),
		})
		e.LightEmission = 1
		e.Size = NumberSequence.new(0.5, 0.2)
		e.Lifetime = NumberRange.new(1.2, 2)
		e.Rate = 30
		e.Speed = NumberRange.new(8, 16)
		e.SpreadAngle = Vector2.new(50, 50)
		e.Acceleration = Vector3.new(0, -12, 0)
		e.RotSpeed = NumberRange.new(-300, 300)
		e.Parent = cannon
	end
	ctx:CoinLine(V3(x + 6, top + 3, 0), V3(finishX - 4, top + 3, 0), 6)
	return finishX, x + len
end

------------------------------------------------------------------------
-- 3D parallax backdrop
------------------------------------------------------------------------
function ChunkLibrary.BuildBackground(ctx, x0: number, x1: number)
	local t = ctx.Theme
	local rng = ctx.Rng
	local bg = Instance.new("Folder")
	bg.Name = "Background"
	bg.Parent = ctx.Folder
	local sunset = t.BackgroundStyle == "SunsetCity"
	local cyber = t.BackgroundStyle == "Skyscraper"

	-- glowing purple-pink mist floor between the buildings
	local span = x1 - x0
	part({
		Name = "Mist",
		Size = V3(span + 600, 1, 900),
		CFrame = CF((x0 + x1) / 2, -62, -300),
		Color = sunset and Color3.fromRGB(168, 86, 152) or t.Lighting.Atmosphere.Color,
		Material = Enum.Material.Neon,
		Transparency = sunset and 0.78 or 0.82,
	}, bg)

	-- MID LAYER (z -55..-135): Midground dusk apartment buildings with warm lit windows
	local x = x0
	while x < x1 do
		local w = rng:NextInteger(20, 38)
		local z = -rng:NextInteger(58, 132)
		local h = rng:NextInteger(-14, 34)
		local col = t.MidColor:Lerp(Color3.new(0, 0, 0), rng:NextNumber() * 0.28)
		part({ Name = "Mid", Size = V3(w, 150, 18), CFrame = CF(x, h - 75, z), Color = col, Material = (sunset or cyber) and Enum.Material.Concrete or Enum.Material.Wood }, bg)
		if sunset then
			-- Warm apartment window grid + occasional cyan/magenta rooftop trim
			if rng:NextNumber() < 0.45 then
				part({ Name = "MidNeon", Size = V3(w + 0.4, 0.5, 0.5), CFrame = CF(x, h - 0.3, z + 9.2), Color = ctx:Pick(t.NeonColors), Material = Enum.Material.Neon }, bg)
			end
			for r = 0, 3 do
				for c = -1, 1 do
					if rng:NextNumber() < 0.65 then
						part({
							Name = "MidWin",
							Size = V3(w * 0.22, 3.6, 0.3),
							CFrame = CF(x + c * (w * 0.28), h - 6 - r * 8.5, z + 9.15),
							Color = ctx:Pick(t.WindowColors),
							Material = Enum.Material.Neon,
							Transparency = 0.2,
						}, bg)
					end
				end
			end
		elseif cyber then
			local nc = ctx:Pick(t.WindowColors)
			for k = 0, 2 do
				part({ Name = "MidBand", Size = V3(w - 2, 0.5, 0.3), CFrame = CF(x, h - 6 - k * 10, z + 8.1), Color = nc, Material = Enum.Material.Neon }, bg)
			end
		else
			part({ ClassName = "WedgePart", Name = "MidRoof", Size = V3(w + 4, 5, 9), CFrame = CF(x, h + 2.5, z + 4.5) * CFrame.Angles(0, math.pi, 0), Color = t.RoofTileColor, Material = Enum.Material.ClayRoofTiles }, bg)
			part({ ClassName = "WedgePart", Name = "MidRoof", Size = V3(w + 4, 5, 9), CFrame = CF(x, h + 2.5, z - 4.5), Color = t.RoofTileColor, Material = Enum.Material.ClayRoofTiles }, bg)
			if rng:NextNumber() < 0.75 then
				part({ Name = "MidWindow", Size = V3(w * 0.6, 3.5, 0.3), CFrame = CF(x, h - 5, z + 8.1), Color = ctx:Pick(t.WindowColors), Material = Enum.Material.Neon }, bg)
			end
		end
		x += w + rng:NextInteger(5, 16)
	end

	-- FAR LAYER (z -240..-460): Dark skyscraper silhouettes with glowing lit office windows!
	x = x0 - 120
	while x < x1 + 240 do
		local z = -rng:NextInteger(240, 460)
		if sunset then
			local w = rng:NextInteger(28, 52)
			local h = rng:NextInteger(110, 240)
			local towerCol = t.FarColor:Lerp(Color3.fromRGB(30, 20, 46), rng:NextNumber() * 0.45)
			local topY = h - 70
			part({ Name = "Skyscraper", Size = V3(w, h + 90, w * 0.8), CFrame = CF(x, topY - (h + 90) / 2, z), Color = towerCol, Material = Enum.Material.SmoothPlastic }, bg)
			-- Optional stepped crown & thin spire antenna
			if rng:NextNumber() < 0.55 then
				part({ Name = "SkyCrown", Size = V3(w * 0.62, 16, w * 0.55), CFrame = CF(x, topY + 8, z), Color = towerCol, Material = Enum.Material.SmoothPlastic }, bg)
				part({ Name = "SkySpire", Size = V3(1.1, 24, 1.1), CFrame = CF(x, topY + 28, z), Color = towerCol, Material = Enum.Material.Metal }, bg)
				part({ Name = "SkyBeacon", Shape = Enum.PartType.Ball, Size = V3(2.4, 2.4, 2.4), CFrame = CF(x, topY + 40.5, z), Color = Color3.fromRGB(255, 70, 90), Material = Enum.Material.Neon }, bg)
			end
			-- Warm lit skyscraper window clusters (depth + lively dusk city vibe!)
			local winRows = rng:NextInteger(5, 10)
			for r = 1, winRows do
				local wy = topY - r * rng:NextInteger(10, 16)
				if wy > -50 then
					for c = -1, 1 do
						if rng:NextNumber() < 0.62 then
							part({
								Name = "FarWin",
								Size = V3(rng:NextNumber(w * 0.16, w * 0.28), 3.2, 0.5),
								CFrame = CF(x + c * (w * 0.28), wy, z + w * 0.4 + 0.3),
								Color = t.FarLightColor,
								Material = Enum.Material.Neon,
								Transparency = 0.25,
							}, bg)
						end
					end
				end
			end
			x += w + rng:NextInteger(14, 42)
		elseif cyber then
			local w = rng:NextInteger(26, 46)
			local h = rng:NextInteger(90, 240)
			part({ Name = "Tower", Size = V3(w, h + 100, w), CFrame = CF(x, (h - 100) / 2 - 50, z), Color = t.FarColor, Material = Enum.Material.Glass }, bg)
			local nc = ctx:Pick(t.WindowColors)
			for _, sx in ipairs({ -w / 2 + 1, w / 2 - 1 }) do
				part({ Name = "TowerStrip", Size = V3(0.8, h + 100, 0.8), CFrame = CF(x + sx, (h - 100) / 2 - 50, z + w / 2), Color = nc, Material = Enum.Material.Neon }, bg)
			end
			for k = 1, rng:NextInteger(3, 7) do
				part({ Name = "TowerBand", Size = V3(w, 1, 0.6), CFrame = CF(x, h - 50 - k * rng:NextInteger(12, 22), z + w / 2), Color = ctx:Pick(t.WindowColors), Material = Enum.Material.Neon, Transparency = 0.2 }, bg)
			end
			part({ Name = "TowerBeacon", Shape = Enum.PartType.Ball, Size = V3(3, 3, 3), CFrame = CF(x, h - 48, z), Color = Color3.fromRGB(255, 40, 80), Material = Enum.Material.Neon }, bg)
			if rng:NextNumber() < 0.35 then
				local holo = part({ Name = "Holo", Size = V3(w * 1.2, w * 0.6, 0.5), CFrame = CF(x, h - 80, z + w / 2 + 4), Color = Color3.fromRGB(10, 10, 20), Transparency = 0.3 }, bg)
				signGui(holo, Enum.NormalId.Back, ctx:Pick(NEON_WORDS), nc)
			end
			x += w + rng:NextInteger(30, 70)
		else
			local tiers = rng:NextInteger(5, 7)
			local base = rng:NextInteger(30, 42)
			local y = -76
			local redCol = t.PagodaRed or Color3.fromRGB(168, 36, 30)
			for k = 0, tiers - 1 do
				local w = base - k * 3.0
				local th = (k == 0) and 58 or 11.5
				part({ Name = "PagodaBody", Size = V3(w, th, w), CFrame = CF(x, y + th / 2, z), Color = k == 0 and t.FarColor or redCol, Material = Enum.Material.Wood }, bg)
				part({ Name = "PagodaGlow", Size = V3(w * 0.72, k == 0 and 6 or 4.5, 0.5), CFrame = CF(x, y + th - 5.2, z + w / 2 + 0.2), Color = t.FarLightColor, Material = Enum.Material.Neon }, bg)
				y += th
				part({ Name = "PagodaRoof", Size = V3(w + 12, 2.0, w + 12), CFrame = CF(x, y + 1.0, z), Color = t.RoofTileColor, Material = Enum.Material.Slate }, bg)
				for _, side in ipairs({ -1, 1 }) do
					part({ ClassName = "WedgePart", Name = "PagodaTip", Size = V3(1.6, 3.0, 3.6), CFrame = CF(x + side * (w / 2 + 6.4), y + 2.0, z + w / 2 + 4.5) * CFrame.Angles(0, RAD(side * 90), 0), Color = t.RoofTileColor, Material = Enum.Material.Slate }, bg)
				end
				y += 2.0
			end
			part({ Name = "Spire", Size = V3(1.2, 16, 1.2), CFrame = CF(x, y + 8, z), Color = Color3.fromRGB(255, 214, 96), Material = Enum.Material.Neon }, bg)
			x += base + rng:NextInteger(75, 145)
		end
	end

	-- HORIZON MEGA SILHOUETTES (z ~ -860..-1050)
	x = x0 - 400
	while x < x1 + 600 do
		local z = -rng:NextInteger(860, 1080)
		local w = rng:NextInteger(220, 400)
		local h = rng:NextInteger(220, 380)
		if sunset then
			part({ Name = "HorizonTower", Size = V3(w * 0.34, h * 1.35, 70), CFrame = CF(x, h * 0.65 - 150, z), Color = t.MountainColor, Material = Enum.Material.SmoothPlastic }, bg)
		elseif cyber then
			part({ Name = "Mega", Size = V3(w * 0.35, h * 1.6, 80), CFrame = CF(x, h * 0.8 - 160, z), Color = t.MountainColor, Material = Enum.Material.Glass }, bg)
			part({ Name = "MegaCrown", Size = V3(w * 0.35, 4, 4), CFrame = CF(x, h * 1.6 - 160, z + 40), Color = ctx:Pick(t.WindowColors), Material = Enum.Material.Neon }, bg)
		else
			part({ ClassName = "WedgePart", Name = "Mountain", Size = V3(w, h, 200), CFrame = CF(x - w / 4, h / 2 - 140, z) * CFrame.Angles(0, RAD(90), 0), Color = t.MountainColor, Material = Enum.Material.Rock }, bg)
			part({ ClassName = "WedgePart", Name = "Mountain", Size = V3(w, h, 200), CFrame = CF(x + w / 4, h / 2 - 140, z) * CFrame.Angles(0, RAD(-90), 0), Color = t.MountainColor, Material = Enum.Material.Rock }, bg)
		end
		x += sunset and (w * 0.42) or (w * 0.8)
	end

	-- FLOATING AMBIENT CITY DRONES / SKY LANTERNS (animated client-side)
	for _ = 1, math.floor(span / 55) do
		local px = x0 + rng:NextNumber() * span
		local pz = -rng:NextNumber(55, 280)
		local py = rng:NextNumber(18, 120)
		if sunset or cyber then
			local car = part({ Name = "FlyingCar", Size = V3(3.2, 0.8, 1.4), CFrame = CF(px, py, pz), Color = ctx:Pick(t.NeonColors or t.WindowColors), Material = Enum.Material.Neon }, bg)
			car:SetAttribute("Speed", rng:NextNumber(-36, 52))
			CollectionService:AddTag(car, "FlyingCar")
		else
			local l = part({ Name = "SkyLantern", Size = V3(1.4, 1.8, 1.4), CFrame = CF(px, py, pz), Color = Color3.fromRGB(255, 150, 70), Material = Enum.Material.Neon }, bg)
			l:SetAttribute("Phase", rng:NextNumber() * math.pi * 2)
			CollectionService:AddTag(l, "SkyLantern")
		end
	end

	-- FOREGROUND PARALLAX (z +19..+26, below roof line)
	x = x0
	while x < x1 do
		local z = rng:NextNumber(19, 26)
		local fy = rng:NextNumber(-26, -16)
		if sunset or cyber then
			part({ Name = "FgPole", Size = V3(0.8, 60, 0.8), CFrame = CF(x, fy - 30, z), Color = Color3.fromRGB(34, 30, 44), Material = Enum.Material.Metal }, bg)
			part({ Name = "FgSign", Size = V3(1.1, 8.5, 3.6), CFrame = CF(x, fy + 2, z), Color = ctx:Pick(t.NeonColors or t.WindowColors), Material = Enum.Material.Neon, Transparency = 0.2 }, bg)
		else
			part({ Name = "FgTrunk", Size = V3(1.6, 50, 1.6), CFrame = CF(x, fy - 25, z) * CFrame.Angles(0, 0, RAD(rng:NextNumber(-8, 8))), Color = Color3.fromRGB(50, 32, 30), Material = Enum.Material.Wood }, bg)
			for _ = 1, 4 do
				local s = rng:NextNumber(5, 9)
				part({
					Name = "FgBlossom",
					Shape = Enum.PartType.Ball,
					Size = V3(s, s, s),
					CFrame = CF(x + rng:NextNumber(-5, 5), fy + rng:NextNumber(-1, 4), z + rng:NextNumber(-2, 2)),
					Color = Color3.fromRGB(255, 150, 190):Lerp(Color3.fromRGB(255, 210, 230), rng:NextNumber()),
					Material = Enum.Material.SmoothPlastic,
				}, bg)
			end
		end
		x += rng:NextInteger(75, 135)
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
	for _, themeId in ipairs({ "OrientalNight", "CyberNeon" }) do
		local theme = Themes.Get(themeId)
		local themeFolder = root:FindFirstChild(themeId) or Instance.new("Folder")
		themeFolder.Name = themeId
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
	end
	print("[ChunkLibrary] Baked chunks into ReplicatedStorage.MapChunks (set Enabled=true attribute on a theme folder to use them).")
end

return ChunkLibrary
