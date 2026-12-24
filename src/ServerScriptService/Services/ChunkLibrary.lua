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
	label.Font = font or Enum.Font.LuckiestGuy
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
		Coins = {} :: { Vector3 },
		SafeSpots = {} :: { Vector3 },
		LightBudget = 0,
	}, Context)
	return ctx
end

function Context:Pick(list: { any }): any
	return list[self.Rng:NextInteger(1, #list)]
end

function Context:Coin(pos: Vector3)
	table.insert(self.Coins, pos)
end

function Context:CoinLine(a: Vector3, b: Vector3, count: number)
	count = math.max(count, 1)
	for i = 0, count - 1 do
		local t = count == 1 and 0.5 or i / (count - 1)
		self:Coin(a:Lerp(b, t))
	end
end

-- arc upward (height > 0) or a hanging smile-curve (height < 0)
function Context:CoinArc(a: Vector3, b: Vector3, height: number, count: number)
	for i = 0, count - 1 do
		local t = count == 1 and 0.5 or i / (count - 1)
		local p = a:Lerp(b, t)
		self:Coin(p + V3(0, math.sin(t * math.pi) * height, 0))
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
	m.Name = "Building"
	m.Parent = self.Folder
	local xc = x0 + len / 2

	-- walkable ridge
	solid({ Name = "Roof", Size = V3(len, 2, 8), CFrame = CF(xc, top - 1, 0), Color = t.RoofColor, Material = t.RoofMaterial }, m)
	-- ridge rails (decor)
	for _, z in ipairs({ -4.1, 4.1 }) do
		part({ Name = "RidgeRail", Size = V3(len, 0.6, 0.5), CFrame = CF(xc, top - 0.2, z), Color = t.RidgeColor, Material = Enum.Material.Slate }, m)
	end
	-- tiled slopes (front faces the camera)
	part({ ClassName = "WedgePart", Name = "SlopeFront", Size = V3(len + 2, 7, 11), CFrame = CF(xc, top - 4.5, 9.5) * CFrame.Angles(0, math.pi, 0), Color = t.RoofTileColor, Material = Enum.Material.ClayRoofTiles }, m)
	part({ ClassName = "WedgePart", Name = "SlopeBack", Size = V3(len + 2, 7, 11), CFrame = CF(xc, top - 4.5, -9.5), Color = t.RoofTileColor, Material = Enum.Material.ClayRoofTiles }, m)
	-- eave beam + upturned golden tips
	part({ Name = "Eave", Size = V3(len + 3, 0.9, 1.3), CFrame = CF(xc, top - 8.3, 15.3), Color = t.RidgeColor, Material = Enum.Material.Wood }, m)
	for _, side in ipairs({ -1, 1 }) do
		local ex = xc + side * (len / 2 + 1.6)
		part({ ClassName = "WedgePart", Name = "EaveTip", Size = V3(1, 2.6, 2.4), CFrame = CF(ex, top - 7.2, 15.2) * CFrame.Angles(0, RAD(side * 90), 0), Color = t.EaveTipColor, Material = Enum.Material.Metal }, m)
		-- chiwei ridge ornament
		part({ Name = "Ornament", Size = V3(1.2, 3.2, 2), CFrame = CF(xc + side * (len / 2 - 0.6), top + 1.2, 0), Color = t.RidgeColor, Material = Enum.Material.Slate }, m)
		part({ ClassName = "WedgePart", Name = "OrnamentTip", Size = V3(2, 1.6, 1.2), CFrame = CF(xc + side * (len / 2 - 0.6), top + 3.6, 0) * CFrame.Angles(0, RAD(side * 90), 0), Color = t.EaveTipColor, Material = Enum.Material.Metal }, m)
	end

	-- walls
	local wallTop = top - 8
	local wallH = 34
	part({ Name = "Wall", Size = V3(len - 3, wallH, 18), CFrame = CF(xc, wallTop - wallH / 2, 0), Color = t.WallColor, Material = t.WallMaterial }, m)
	part({ Name = "Base", Size = V3(len - 3, 130, 18), CFrame = CF(xc, wallTop - wallH - 65, 0), Color = t.BaseColor, Material = Enum.Material.Brick }, m)
	-- second-tier eave (pagoda layering)
	part({ ClassName = "WedgePart", Name = "LowerEave", Size = V3(len + 1, 3, 5), CFrame = CF(xc, wallTop - 14.5, 11.5) * CFrame.Angles(0, math.pi, 0), Color = t.RoofTileColor, Material = Enum.Material.ClayRoofTiles }, m)
	part({ Name = "LowerEaveBeam", Size = V3(len + 1, 0.6, 0.8), CFrame = CF(xc, wallTop - 16.2, 14), Color = t.RidgeColor, Material = Enum.Material.Wood }, m)

	-- pillars + glowing paper windows
	local bays = math.max(1, math.floor((len - 3) / 14))
	local bayW = (len - 3) / bays
	for b = 0, bays do
		local px = x0 + 1.5 + b * bayW
		part({ Name = "Pillar", Size = V3(1.4, wallH, 1.4), CFrame = CF(px, wallTop - wallH / 2, 9.3), Color = t.PillarColor, Material = Enum.Material.Wood }, m)
	end
	for b = 0, bays - 1 do
		local bx = x0 + 1.5 + (b + 0.5) * bayW
		for row, wy in ipairs({ wallTop - 6.5, wallTop - 22 }) do
			local lit = rng:NextNumber() > 0.18
			local col = lit and self:Pick(t.WindowColors) or Color3.fromRGB(30, 26, 40)
			local w = part({
				Name = "Window",
				Size = V3(bayW * 0.6, row == 1 and 5.5 or 6.5, 0.4),
				CFrame = CF(bx, wy, 9.15),
				Color = col,
				Material = lit and Enum.Material.Neon or Enum.Material.Glass,
				Transparency = lit and 0.08 or 0,
			}, m)
			if lit then
				part({ Name = "Lattice", Size = V3(0.25, w.Size.Y, 0.2), CFrame = CF(bx, wy, 9.4), Color = t.RidgeColor }, m)
				part({ Name = "Lattice", Size = V3(w.Size.X, 0.25, 0.2), CFrame = CF(bx, wy, 9.4), Color = t.RidgeColor }, m)
			end
		end
	end

	-- hanging lanterns under the front eave
	local lanternCount = math.max(1, math.floor(len / 24))
	for i = 1, lanternCount do
		local lx = x0 + (i - 0.5) * (len / lanternCount)
		part({ Name = "String", Size = V3(0.15, 2.2, 0.15), CFrame = CF(lx, top - 9.8, 15.3), Color = Color3.fromRGB(30, 20, 20) }, m)
		local body = part({ Name = "Lantern", Shape = Enum.PartType.Ball, Size = V3(2.3, 2.3, 2.3), CFrame = CF(lx, top - 12, 15.3), Color = t.LanternColor, Material = Enum.Material.Neon }, m)
		part({ Name = "LanternCap", Shape = Enum.PartType.Cylinder, Size = V3(0.4, 1.4, 1.4), CFrame = CF(lx, top - 10.9, 15.3) * CFrame.Angles(0, 0, RAD(90)), Color = Color3.fromRGB(30, 20, 20) }, m)
		part({ Name = "LanternCap", Shape = Enum.PartType.Cylinder, Size = V3(0.4, 1.4, 1.4), CFrame = CF(lx, top - 13.1, 15.3) * CFrame.Angles(0, 0, RAD(90)), Color = Color3.fromRGB(30, 20, 20) }, m)
		if i % 2 == 1 then
			self:Light(body, t.LanternColor, 16, 1.4)
		end
	end

	-- vertical banner with kanji
	if len >= 34 and rng:NextNumber() < 0.6 then
		local banner = part({ Name = "Banner", Size = V3(3.2, 9, 0.3), CFrame = CF(x0 + 1.5 + bayW, wallTop - 9, 10.2), Color = t.AccentColor, Material = Enum.Material.Fabric }, m)
		signGui(banner, Enum.NormalId.Back, self:Pick(KANJI), Color3.fromRGB(255, 236, 200), Enum.Font.GothamBlack)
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

function Context:Building(x0: number, len: number, top: number, opts: { [string]: any }?)
	if self.Theme.BackgroundStyle == "Skyscraper" then
		return self:CyberBuilding(x0, len, top, opts)
	end
	return self:OrientalBuilding(x0, len, top, opts)
end

------------------------------------------------------------------------
-- gameplay props
------------------------------------------------------------------------
function Context:Anchor(pos: Vector3)
	local t = self.Theme
	local m = Instance.new("Model")
	m.Name = "WireAnchor"
	m.Parent = self.AnchorFolder
	local hook = part({ Name = "Hook", Size = V3(1, 1, 1), CFrame = CF(pos), Transparency = 1 }, m)
	CollectionService:AddTag(hook, "WireAnchor")
	m.PrimaryPart = hook

	-- golden hook ring (faces camera)
	for i = 1, 8 do
		local a = (i / 8) * math.pi * 2
		part({ Name = "Ring", Size = V3(0.35, 0.9, 0.35), CFrame = CF(pos) * CFrame.Angles(0, 0, a) * CF(0, 1.1, 0), Color = Color3.fromRGB(255, 210, 90), Material = Enum.Material.Neon }, m)
	end

	if t.AnchorStyle == "Drone" then
		local body = part({ Name = "DroneBody", Size = V3(3, 1, 3), CFrame = CF(pos + V3(0, 2.2, 0)), Color = Color3.fromRGB(30, 32, 44), Material = Enum.Material.Metal }, m)
		for _, d in ipairs({ V3(2, 0, 2), V3(-2, 0, 2), V3(2, 0, -2), V3(-2, 0, -2) }) do
			part({ Name = "Arm", Size = V3(0.3, 0.3, 0.3), CFrame = CF(pos + V3(0, 2.4, 0) + d * 0.6), Color = Color3.fromRGB(60, 60, 70) }, m)
			part({ Name = "Rotor", Shape = Enum.PartType.Cylinder, Size = V3(0.15, 2.2, 2.2), CFrame = CF(pos + V3(0, 2.6, 0) + d) * CFrame.Angles(0, 0, RAD(90)), Color = t.AnchorColor, Material = Enum.Material.Neon, Transparency = 0.35 }, m)
		end
		part({ Name = "Eye", Shape = Enum.PartType.Ball, Size = V3(1.2, 1.2, 1.2), CFrame = CF(pos + V3(0, 1.6, 0.9)), Color = t.AnchorColor, Material = Enum.Material.Neon }, m)
		self:Light(body, t.AnchorColor, 18, 2)
	else
		-- floating paper sky-lantern holding the hook
		part({ Name = "Cord", Size = V3(0.12, 2, 0.12), CFrame = CF(pos + V3(0, 2.2, 0)), Color = Color3.fromRGB(40, 30, 30) }, m)
		local body = part({ Name = "Paper", Shape = Enum.PartType.Cylinder, Size = V3(3.6, 3, 3), CFrame = CF(pos + V3(0, 5, 0)) * CFrame.Angles(0, 0, RAD(90)), Color = t.AnchorColor, Material = Enum.Material.Neon }, m)
		part({ Name = "Cap", Shape = Enum.PartType.Cylinder, Size = V3(0.5, 3.3, 3.3), CFrame = CF(pos + V3(0, 6.9, 0)) * CFrame.Angles(0, 0, RAD(90)), Color = Color3.fromRGB(60, 20, 20), Material = Enum.Material.Wood }, m)
		part({ Name = "Cap", Shape = Enum.PartType.Cylinder, Size = V3(0.5, 3.3, 3.3), CFrame = CF(pos + V3(0, 3.1, 0)) * CFrame.Angles(0, 0, RAD(90)), Color = Color3.fromRGB(60, 20, 20), Material = Enum.Material.Wood }, m)
		local tassel = part({ Name = "Tassel", Size = V3(0.3, 1.4, 0.3), CFrame = CF(pos + V3(0, 1.8, 0.8)), Color = Color3.fromRGB(255, 220, 80), Material = Enum.Material.Neon }, m)
		local _ = tassel
		self:Light(body, t.AnchorColor, 20, 2)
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
	if t.AnchorStyle == "Drone" then
		for _, z in ipairs({ -3.2, 3.2 }) do
			part({ Name = "Post", Size = V3(0.8, 5.4, 0.8), CFrame = CF(x, top + 2.7, z), Color = Color3.fromRGB(50, 50, 60), Material = Enum.Material.Metal }, m)
		end
		for _, y in ipairs({ 1.6, 3.2, 4.8 }) do
			part({ Name = "Laser", Size = V3(0.25, 0.25, 6.4), CFrame = CF(x, top + y, 0), Color = Color3.fromRGB(255, 40, 120), Material = Enum.Material.Neon }, m)
		end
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
				-- Overhead sky-lantern anchor lets skilled runners wire-sling across multiple roofs!
				if i % 2 == 1 then
					local ax = cx + len + gap * 0.5
					local ay = math.max(h, heights[i + 1]) + 28
					ctx:Anchor(V3(ax, ay, 0))
					ctx:CoinArc(V3(ax - 12, ay - 14, 0), V3(ax + 16, ay - 12, 0), -4, 5)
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
			-- High-speed wire route right above the obstacles
			ctx:Anchor(V3(ox + 4, top + 30 + (idx % 2) * 3, 0))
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
		ctx:CoinArc(V3(gx + 6, top + 4, 0), V3(gx + gap - 4, top2 + 5, 0), -8, 9)
		if rng:NextNumber() < 0.55 then
			ctx:BoostRing(V3(ax + 22, ay - 13, 0))
		end
		local l2 = rng:NextInteger(44, 58)
		ctx:Building(gx + gap, l2, top2)
		ctx:CoinLine(V3(gx + gap + 8, top2 + 3, 0), V3(gx + gap + l2 - 5, top2 + 3, 0), math.floor(l2 / 7))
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
				ctx:CoinArc(V3(prev.X + 4, prev.Y - 20, 0), V3(ax - 4, ay - 20, 0), -6, 5)
			end
			prev = V3(ax, ay, 0)
		end
		ctx:BoostRing(V3((first + lastX) / 2, top + 16, 0))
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
		ctx:CoinArc(V3(gx - 6, top + 4, 0), V3(gx + gap + 6, top2 + 4, 0), 15, 13)
		ctx:Anchor(V3(gx + gap * 0.5, top + 36, 0))
		local l2 = rng:NextInteger(38, 48)
		ctx:Building(gx + gap, l2, top2)
		ctx:CoinLine(V3(gx + gap + 8, top2 + 3, 0), V3(gx + gap + l2 - 5, top2 + 3, 0), math.floor(l2 / 7))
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
			ctx:CoinLine(V3(cx + 4, h + 3, 0), V3(cx + len - 4, h + 3, 0), 3)
			cx += len + 7
			if i < 4 then
				h = math.min(h + 3, 20)
			end
		end
		cx += 9
		local low = math.max(h - 10, -12)
		ctx:CoinArc(V3(cx - 16, h + 4, 0), V3(cx + 4, low + 4, 0), 4, 5)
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
		ctx:CoinArc(V3(gx + 4, top + 5, 0), V3(gx + gap, low + 5, 0), 10, 8)
		local l2 = rng:NextInteger(50, 62)
		ctx:Building(gx + gap, l2, low)
		ctx:CoinLine(V3(gx + gap + 8, low + 3, 0), V3(gx + gap + l2 - 5, low + 3, 0), math.floor(l2 / 7))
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

function ChunkLibrary.BuildStart(ctx, top: number)
	local x0 = Config.Track.StartX - 40
	local len = 110
	ctx:Building(x0, len, top)
	local color = ctx.Theme.AccentColor
	toriiGate(ctx, Config.Track.StartX + 16, top, color, 11, 14, "START")
	part({ Name = "StartLine", Size = V3(1.2, 0.12, 8), CFrame = CF(Config.Track.StartX + 16, top + 0.06, 0), Color = Color3.new(1, 1, 1), Material = Enum.Material.Neon }, ctx.Folder)
	ctx:CoinLine(V3(Config.Track.StartX + 24, top + 3, 0), V3(x0 + len - 6, top + 3, 0), 8)
	local spawn = CFrame.new(Config.Track.StartX + 4, top + 4, 0) * CFrame.Angles(0, -math.pi / 2, 0)
	return x0 + len + 10, spawn
end

function ChunkLibrary.BuildFinish(ctx, x: number, top: number)
	local len = 170
	ctx:Building(x, len, top)
	local finishX = x + 34
	toriiGate(ctx, finishX, top, Color3.fromRGB(255, 200, 60), 11, 16, "FINISH")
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
			ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 80, 80)),
			ColorSequenceKeypoint.new(0.33, Color3.fromRGB(255, 220, 60)),
			ColorSequenceKeypoint.new(0.66, Color3.fromRGB(80, 220, 255)),
			ColorSequenceKeypoint.new(1, Color3.fromRGB(200, 90, 255)),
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
	local cyber = t.BackgroundStyle == "Skyscraper"

	-- glowing mist floor between the roofs
	local span = x1 - x0
	local mist = part({ Name = "Mist", Size = V3(span + 600, 1, 900), CFrame = CF((x0 + x1) / 2, -62, -300), Color = t.Lighting.Atmosphere.Color, Material = Enum.Material.Neon, Transparency = 0.82 }, bg)
	local _ = mist

	-- MID LAYER (z -55..-130)
	local x = x0
	while x < x1 do
		local w = rng:NextInteger(18, 34)
		local z = -rng:NextInteger(58, 130)
		local h = rng:NextInteger(-18, 30)
		local col = t.MidColor:Lerp(Color3.new(0, 0, 0), rng:NextNumber() * 0.3)
		part({ Name = "Mid", Size = V3(w, 140, 16), CFrame = CF(x, h - 70, z), Color = col, Material = cyber and Enum.Material.Metal or Enum.Material.Wood }, bg)
		if cyber then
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
		x += w + rng:NextInteger(4, 14)
	end

	-- FAR LAYER (z -260..-460): pagodas / skyscrapers
	x = x0 - 100
	while x < x1 + 200 do
		local z = -rng:NextInteger(260, 460)
		if cyber then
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
			local tiers = rng:NextInteger(4, 7)
			local base = rng:NextInteger(26, 36)
			local y = -70
			for k = 0, tiers - 1 do
				local w = base - k * 3.2
				local th = (k == 0) and 60 or 11
				part({ Name = "PagodaBody", Size = V3(w, th, w), CFrame = CF(x, y + th / 2, z), Color = t.FarColor, Material = Enum.Material.Wood }, bg)
				part({ Name = "PagodaWindow", Size = V3(w * 0.5, 3, 0.3), CFrame = CF(x, y + th - 4.5, z + w / 2 + 0.1), Color = t.FarLightColor, Material = Enum.Material.Neon }, bg)
				y += th
				part({ Name = "PagodaRoof", Size = V3(w + 10, 1.6, w + 10), CFrame = CF(x, y + 0.8, z), Color = t.RoofTileColor, Material = Enum.Material.ClayRoofTiles }, bg)
				for _, side in ipairs({ -1, 1 }) do
					part({ ClassName = "WedgePart", Name = "PagodaTip", Size = V3(1.2, 2.4, 3), CFrame = CF(x + side * (w / 2 + 5.4), y + 1.6, z + w / 2 + 4) * CFrame.Angles(0, RAD(side * 90), 0), Color = t.EaveTipColor, Material = Enum.Material.Metal }, bg)
				end
				y += 1.6
			end
			part({ Name = "Spire", Size = V3(0.8, 12, 0.8), CFrame = CF(x, y + 6, z), Color = t.EaveTipColor, Material = Enum.Material.Metal }, bg)
			x += base + rng:NextInteger(70, 150)
		end
	end

	-- MOUNTAINS / MEGA SILHOUETTES (z ~ -1000)
	x = x0 - 400
	while x < x1 + 600 do
		local z = -rng:NextInteger(950, 1150)
		local w = rng:NextInteger(320, 520)
		local h = rng:NextInteger(220, 380)
		if cyber then
			part({ Name = "Mega", Size = V3(w * 0.35, h * 1.6, 80), CFrame = CF(x, h * 0.8 - 160, z), Color = t.MountainColor, Material = Enum.Material.Glass }, bg)
			part({ Name = "MegaCrown", Size = V3(w * 0.35, 4, 4), CFrame = CF(x, h * 1.6 - 160, z + 40), Color = ctx:Pick(t.WindowColors), Material = Enum.Material.Neon }, bg)
		else
			part({ ClassName = "WedgePart", Name = "Mountain", Size = V3(w, h, 200), CFrame = CF(x - w / 4, h / 2 - 140, z) * CFrame.Angles(0, RAD(90), 0), Color = t.MountainColor, Material = Enum.Material.Rock }, bg)
			part({ ClassName = "WedgePart", Name = "Mountain", Size = V3(w, h, 200), CFrame = CF(x + w / 4, h / 2 - 140, z) * CFrame.Angles(0, RAD(-90), 0), Color = t.MountainColor, Material = Enum.Material.Rock }, bg)
		end
		x += w * 0.8
	end

	-- FLOATING SKY LANTERNS / FLYING CARS (animated client-side)
	for _ = 1, math.floor(span / 45) do
		local px = x0 + rng:NextNumber() * span
		local pz = -rng:NextNumber(40, 260)
		local py = rng:NextNumber(18, 120)
		if cyber then
			local car = part({ Name = "FlyingCar", Size = V3(3.4, 0.9, 1.6), CFrame = CF(px, py, pz), Color = ctx:Pick(t.WindowColors), Material = Enum.Material.Neon }, bg)
			car:SetAttribute("Speed", rng:NextNumber(-40, 60))
			CollectionService:AddTag(car, "FlyingCar")
		else
			local l = part({ Name = "SkyLantern", Size = V3(1.4, 1.8, 1.4), CFrame = CF(px, py, pz), Color = Color3.fromRGB(255, 150, 70), Material = Enum.Material.Neon }, bg)
			l:SetAttribute("Phase", rng:NextNumber() * math.pi * 2)
			CollectionService:AddTag(l, "SkyLantern")
		end
	end

	-- FOREGROUND (z +18..+26, below roof line => depth framing at the bottom of the screen)
	x = x0
	while x < x1 do
		local z = rng:NextNumber(19, 26)
		local fy = rng:NextNumber(-26, -16)
		if cyber then
			part({ Name = "FgPole", Size = V3(0.8, 60, 0.8), CFrame = CF(x, fy - 30, z), Color = Color3.fromRGB(20, 20, 28), Material = Enum.Material.Metal }, bg)
			local sign = part({ Name = "FgSign", Size = V3(1, 9, 4), CFrame = CF(x, fy + 2, z), Color = ctx:Pick(t.WindowColors), Material = Enum.Material.Neon, Transparency = 0.15 }, bg)
			local _ = sign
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
		x += rng:NextInteger(70, 130)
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
			for _, pos in ipairs(ctx.Coins) do
				part({ Name = "CoinSpot", Size = V3(1, 1, 1), CFrame = CF(pos), Transparency = 1 }, model)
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
