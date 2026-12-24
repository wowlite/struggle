--[[
	LobbyBuilder.lua  (ServerScriptService.Services.LobbyBuilder)
	Builds the floating "Sky Plaza" lobby from code: stone plaza with inlaid
	gold rings, torii gate, cherry trees, Hall-of-Fame statue stage, gacha
	shrine, shop stall, wardrobe mirror, race board and firework points.
	If Workspace.Lobby already has hand-built content it is left untouched.
]]

local CollectionService = game:GetService("CollectionService")

local ChunkLibrary = require(script.Parent.ChunkLibrary)
local part = ChunkLibrary.Part
local signGui = ChunkLibrary.SignGui

local V3 = Vector3.new
local CF = CFrame.new
local RAD = math.rad

local LobbyBuilder = {}
LobbyBuilder.Center = V3(0, 40, 700)

local function solid(props, parent)
	props.CanCollide = true
	props.CanQuery = true
	return part(props, parent)
end

local function disc(parent, center: Vector3, diameter: number, thickness: number, color: Color3, material: Enum.Material, collide: boolean?)
	local props = {
		Name = "Disc",
		Shape = Enum.PartType.Cylinder,
		Size = V3(thickness, diameter, diameter),
		CFrame = CF(center) * CFrame.Angles(0, 0, RAD(90)),
		Color = color,
		Material = material,
	}
	return collide and solid(props, parent) or part(props, parent)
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

local function emitter(parent: Instance, props: { [string]: any })
	local e = Instance.new("ParticleEmitter")
	e.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	for k, v in pairs(props) do
		(e :: any)[k] = v
	end
	e.Parent = parent
	return e
end

local function prompt(parent: BasePart, action: string, object: string, panel: string)
	local p = Instance.new("ProximityPrompt")
	p.ActionText = action
	p.ObjectText = object
	p.HoldDuration = 0
	p.MaxActivationDistance = 14
	p.RequiresLineOfSight = false
	p.KeyboardKeyCode = Enum.KeyCode.E
	p.Style = Enum.ProximityPromptStyle.Default
	p:SetAttribute("OpenPanel", panel)
	p.Parent = parent
	return p
end

local function cherryTree(parent: Instance, pos: Vector3, rng: Random)
	local m = Instance.new("Model")
	m.Name = "CherryTree"
	m.Parent = parent
	local h = rng:NextNumber(12, 16)
	solid({ Name = "Trunk", Size = V3(1.8, h, 1.8), CFrame = CF(pos + V3(0, h / 2, 0)) * CFrame.Angles(0, 0, RAD(rng:NextNumber(-6, 6))), Color = Color3.fromRGB(70, 44, 40), Material = Enum.Material.Wood }, m)
	for _ = 1, 3 do
		local a = rng:NextNumber() * math.pi * 2
		part({ Name = "Branch", Size = V3(0.8, 6, 0.8), CFrame = CF(pos + V3(math.cos(a) * 2, h - 1, math.sin(a) * 2)) * CFrame.Angles(math.sin(a) * 0.8, 0, -math.cos(a) * 0.8), Color = Color3.fromRGB(70, 44, 40), Material = Enum.Material.Wood }, m)
	end
	local canopyCenter = pos + V3(0, h + 2, 0)
	for _ = 1, 7 do
		local s = rng:NextNumber(5, 8.5)
		part({
			Name = "Blossom",
			Shape = Enum.PartType.Ball,
			Size = V3(s, s, s),
			CFrame = CF(canopyCenter + V3(rng:NextNumber(-4.5, 4.5), rng:NextNumber(-1.5, 2.5), rng:NextNumber(-4.5, 4.5))),
			Color = Color3.fromRGB(255, 150, 190):Lerp(Color3.fromRGB(255, 220, 235), rng:NextNumber()),
			Material = Enum.Material.SmoothPlastic,
		}, m)
	end
	local petals = part({ Name = "Petals", Size = V3(10, 1, 10), CFrame = CF(canopyCenter), Transparency = 1 }, m)
	emitter(petals, {
		Color = ColorSequence.new(Color3.fromRGB(255, 170, 210), Color3.fromRGB(255, 230, 240)),
		Size = NumberSequence.new(0.35, 0.2),
		Squash = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.6), NumberSequenceKeypoint.new(0.5, -0.6), NumberSequenceKeypoint.new(1, 0.6) }),
		Lifetime = NumberRange.new(4, 6),
		Rate = 5,
		Speed = NumberRange.new(0.5, 1.5),
		SpreadAngle = Vector2.new(180, 180),
		Acceleration = V3(1.2, -2, 0.5),
		RotSpeed = NumberRange.new(-120, 120),
		LightEmission = 0.3,
	})
	return m
end

local function torii(parent: Instance, pos: Vector3, yaw: number, width: number, height: number, label: string?)
	local m = Instance.new("Model")
	m.Name = "Torii"
	m.Parent = parent
	local base = CF(pos) * CFrame.Angles(0, yaw, 0)
	local red = Color3.fromRGB(210, 36, 36)
	for _, x in ipairs({ -width / 2, width / 2 }) do
		solid({ Name = "Post", Shape = Enum.PartType.Cylinder, Size = V3(height, 2.6, 2.6), CFrame = base * CF(x, height / 2, 0) * CFrame.Angles(0, 0, RAD(90)), Color = red }, m)
		solid({ Name = "Foot", Size = V3(3.6, 1.6, 3.6), CFrame = base * CF(x, 0.8, 0), Color = Color3.fromRGB(26, 22, 28) }, m)
	end
	part({ Name = "Kasagi", Size = V3(width + 12, 2.4, 3.2), CFrame = base * CF(0, height + 1, 0), Color = Color3.fromRGB(26, 22, 28) }, m)
	for _, side in ipairs({ -1, 1 }) do
		part({ ClassName = "WedgePart", Name = "KasagiTip", Size = V3(3.2, 2.2, 3), CFrame = base * CF(side * (width / 2 + 7.4), height + 1.6, 0) * CFrame.Angles(0, RAD(side * -90), 0), Color = Color3.fromRGB(26, 22, 28) }, m)
	end
	part({ Name = "Shimaki", Size = V3(width + 8, 1.8, 2.8), CFrame = base * CF(0, height - 1, 0), Color = red }, m)
	part({ Name = "Nuki", Size = V3(width + 4, 1.4, 1.8), CFrame = base * CF(0, height - 6, 0), Color = red }, m)
	if label then
		local plaque = part({ Name = "Plaque", Size = V3(9, 4, 0.8), CFrame = base * CF(0, height - 3.4, 0), Color = Color3.fromRGB(20, 18, 28) }, m)
		signGui(plaque, Enum.NormalId.Front, label, Color3.fromRGB(255, 214, 110))
		signGui(plaque, Enum.NormalId.Back, label, Color3.fromRGB(255, 214, 110))
	end
	return m
end

local function lanternPost(parent: Instance, pos: Vector3, withLight: boolean)
	solid({ Name = "LanternBase", Size = V3(2.4, 1, 2.4), CFrame = CF(pos + V3(0, 0.5, 0)), Color = Color3.fromRGB(90, 86, 96), Material = Enum.Material.Slate }, parent)
	solid({ Name = "LanternPole", Size = V3(1.2, 4.5, 1.2), CFrame = CF(pos + V3(0, 3.2, 0)), Color = Color3.fromRGB(110, 104, 116), Material = Enum.Material.Slate }, parent)
	local box = part({ Name = "LanternBox", Size = V3(2.4, 2.2, 2.4), CFrame = CF(pos + V3(0, 6.5, 0)), Color = Color3.fromRGB(255, 190, 110), Material = Enum.Material.Neon }, parent)
	part({ ClassName = "WedgePart", Name = "LanternRoof", Size = V3(3.4, 1.2, 1.7), CFrame = CF(pos + V3(0, 8.2, 0.85)) * CFrame.Angles(0, math.pi, 0), Color = Color3.fromRGB(70, 66, 78), Material = Enum.Material.Slate }, parent)
	part({ ClassName = "WedgePart", Name = "LanternRoof", Size = V3(3.4, 1.2, 1.7), CFrame = CF(pos + V3(0, 8.2, -0.85)), Color = Color3.fromRGB(70, 66, 78), Material = Enum.Material.Slate }, parent)
	if withLight then
		light(box, Color3.fromRGB(255, 170, 90), 22, 1.6)
	end
end

local function pedestal(parent: Instance, pos: Vector3, colors: { Color3 }, title: string, key: string)
	local m = Instance.new("Model")
	m.Name = "Pedestal_" .. key
	m.Parent = parent
	disc(m, pos + V3(0, 1, 0), 14, 2, Color3.fromRGB(40, 36, 50), Enum.Material.Marble, true)
	disc(m, pos + V3(0, 2.1, 0), 14.6, 0.3, colors[1], Enum.Material.Neon)
	disc(m, pos + V3(0, 4.4, 0), 11, 4.4, Color3.fromRGB(235, 232, 240), Enum.Material.Marble, true)
	disc(m, pos + V3(0, 6.7, 0), 11.6, 0.3, colors[1], Enum.Material.Neon)
	local point = part({ Name = "StatuePoint_" .. key, Size = V3(1, 1, 1), CFrame = CF(pos + V3(0, 6.9, 0)) * CFrame.Angles(0, 0, 0), Transparency = 1 }, m)
	-- glowing beam column + sparkles
	local glow = part({ Name = "GlowColumn", Shape = Enum.PartType.Cylinder, Size = V3(30, 10, 10), CFrame = CF(pos + V3(0, 22, 0)) * CFrame.Angles(0, 0, RAD(90)), Color = colors[1], Material = Enum.Material.ForceField, Transparency = 0.6 }, m)
	local _ = glow
	emitter(point, {
		Color = ColorSequence.new(colors[1], colors[2] or colors[1]),
		LightEmission = 1,
		Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.6), NumberSequenceKeypoint.new(1, 0) }),
		Lifetime = NumberRange.new(1.5, 2.5),
		Rate = 14,
		Speed = NumberRange.new(2, 5),
		SpreadAngle = Vector2.new(25, 25),
		EmissionDirection = Enum.NormalId.Top,
	})
	local spot = part({ Name = "Spot", Size = V3(1, 1, 1), CFrame = CF(pos + V3(0, 30, 6)) * CFrame.Angles(RAD(-80), 0, 0), Transparency = 1 }, m)
	local sl = Instance.new("SpotLight")
	sl.Face = Enum.NormalId.Front
	sl.Angle = 40
	sl.Range = 40
	sl.Brightness = 4
	sl.Color = colors[1]
	sl.Parent = spot
	-- title sign above
	local sign = part({ Name = "TitleSign", Size = V3(16, 3.2, 0.6), CFrame = CF(pos + V3(0, 20, 0)), Color = Color3.fromRGB(18, 16, 28), Transparency = 0.2 }, m)
	signGui(sign, Enum.NormalId.Back, title, colors[1])
	-- name/stat plaque at the base
	local plaque = part({ Name = "Plaque", Size = V3(10, 3, 0.4), CFrame = CF(pos + V3(0, 3.6, 5.7)), Color = Color3.fromRGB(18, 16, 28) }, m)
	local gui = Instance.new("SurfaceGui")
	gui.Name = "PlaqueGui"
	gui.Face = Enum.NormalId.Back
	gui.LightInfluence = 0
	gui.Brightness = 2
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 40
	gui.Parent = plaque
	for i, nm in ipairs({ "NameText", "StatText" }) do
		local l = Instance.new("TextLabel")
		l.Name = nm
		l.BackgroundTransparency = 1
		l.Size = UDim2.fromScale(1, 0.5)
		l.Position = UDim2.fromScale(0, (i - 1) * 0.5)
		l.Font = i == 1 and Enum.Font.GothamBlack or Enum.Font.GothamBold
		l.TextScaled = true
		l.TextColor3 = i == 1 and Color3.new(1, 1, 1) or colors[1]
		l.Text = i == 1 and "???" or "첫 주인공이 되어보세요!"
		l.Parent = gui
	end
	return m, point
end

function LobbyBuilder.Build()
	local existing = workspace:FindFirstChild("Lobby")
	if existing and #existing:GetChildren() > 0 then
		return existing
	end
	local lobby = existing or Instance.new("Model")
	lobby.Name = "Lobby"
	lobby.Parent = workspace
	local rng = Random.new(7)
	local C = LobbyBuilder.Center
	local floorY = C.Y

	------------------------------------------------ plaza floor
	disc(lobby, V3(C.X, floorY - 3, C.Z), 176, 6, Color3.fromRGB(78, 72, 92), Enum.Material.Slate, true)
	disc(lobby, V3(C.X, floorY - 0.4, C.Z), 178, 0.8, Color3.fromRGB(255, 196, 80), Enum.Material.Neon)
	disc(lobby, V3(C.X, floorY - 0.2, C.Z), 174, 0.8, Color3.fromRGB(70, 64, 84), Enum.Material.Cobblestone, true)
	for _, r in ipairs({ 120, 64 }) do
		disc(lobby, V3(C.X, floorY + 0.05, C.Z), r + 1.6, 0.2, Color3.fromRGB(255, 200, 90), Enum.Material.Neon)
		disc(lobby, V3(C.X, floorY + 0.1, C.Z), r, 0.2, Color3.fromRGB(64, 58, 78), Enum.Material.Slate)
	end
	disc(lobby, V3(C.X, floorY + 0.15, C.Z), 30, 0.2, Color3.fromRGB(200, 40, 50), Enum.Material.Neon)
	disc(lobby, V3(C.X, floorY + 0.2, C.Z), 26, 0.2, Color3.fromRGB(40, 30, 50), Enum.Material.Marble)
	local emblem = part({ Name = "Emblem", Size = V3(20, 0.2, 20), CFrame = CF(C.X, floorY + 0.32, C.Z), Transparency = 1 }, lobby)
	local eg = Instance.new("SurfaceGui")
	eg.Face = Enum.NormalId.Top
	eg.LightInfluence = 0
	eg.Brightness = 2
	eg.Parent = emblem
	local el = Instance.new("TextLabel")
	el.BackgroundTransparency = 1
	el.Size = UDim2.fromScale(1, 1)
	el.Text = "風"
	el.TextScaled = true
	el.Font = Enum.Font.GothamBlack
	el.TextColor3 = Color3.fromRGB(255, 210, 110)
	el.Parent = eg
	-- red carpet to the statue stage
	part({ Name = "Carpet", Size = V3(12, 0.25, 70), CFrame = CF(C.X, floorY + 0.25, C.Z - 50), Color = Color3.fromRGB(160, 20, 34), Material = Enum.Material.Carpet }, lobby)
	for _, side in ipairs({ -1, 1 }) do
		part({ Name = "CarpetTrim", Size = V3(0.6, 0.3, 70), CFrame = CF(C.X + side * 6.2, floorY + 0.28, C.Z - 50), Color = Color3.fromRGB(255, 200, 80), Material = Enum.Material.Neon }, lobby)
	end

	------------------------------------------------ floating island underside
	local rock = Color3.fromRGB(58, 50, 64)
	disc(lobby, V3(C.X, floorY - 18, C.Z), 160, 26, rock, Enum.Material.Rock)
	disc(lobby, V3(C.X, floorY - 42, C.Z), 120, 24, rock, Enum.Material.Rock)
	disc(lobby, V3(C.X, floorY - 64, C.Z), 70, 22, rock, Enum.Material.Rock)
	disc(lobby, V3(C.X, floorY - 82, C.Z), 26, 16, rock, Enum.Material.Rock)
	for i = 1, 14 do
		local a = (i / 14) * math.pi * 2
		local r = rng:NextNumber(30, 70)
		local h = rng:NextNumber(6, 14)
		local crystal = part({
			Name = "Crystal",
			Size = V3(2.4, h, 2.4),
			CFrame = CF(C.X + math.cos(a) * r, floorY - 32 - rng:NextNumber(0, 30), C.Z + math.sin(a) * r) * CFrame.Angles(RAD(180 + rng:NextNumber(-20, 20)), a, RAD(rng:NextNumber(-20, 20))),
			Color = (i % 2 == 0) and Color3.fromRGB(150, 90, 255) or Color3.fromRGB(80, 220, 255),
			Material = Enum.Material.Neon,
		}, lobby)
		if i % 4 == 0 then
			light(crystal, crystal.Color, 30, 2)
		end
	end

	------------------------------------------------ railing + lanterns
	local posts = 40
	local railR = 86
	for i = 1, posts do
		local a = (i / posts) * math.pi * 2
		local p = V3(C.X + math.cos(a) * railR, floorY, C.Z + math.sin(a) * railR)
		local isGate = math.abs(math.cos(a) * railR) < 14 and math.sin(a) > 0
		if not isGate then
			if i % 4 == 0 then
				lanternPost(lobby, p, i % 8 == 0)
			else
				solid({ Name = "Post", Size = V3(1.6, 4, 1.6), CFrame = CF(p + V3(0, 2, 0)), Color = Color3.fromRGB(180, 40, 40), Material = Enum.Material.Wood }, lobby)
			end
			local a2 = ((i + 1) / posts) * math.pi * 2
			local p2 = V3(C.X + math.cos(a2) * railR, floorY, C.Z + math.sin(a2) * railR)
			local nextGate = math.abs(math.cos(a2) * railR) < 14 and math.sin(a2) > 0
			if not nextGate then
				local mid = (p + p2) / 2
				solid({ Name = "Rail", Size = V3(0.8, 0.8, (p2 - p).Magnitude), CFrame = CF(mid + V3(0, 3.6, 0), p2 + V3(0, 3.6, 0)), Color = Color3.fromRGB(150, 30, 30), Material = Enum.Material.Wood }, lobby)
			end
		end
	end

	------------------------------------------------ torii + spawn
	torii(lobby, V3(C.X, floorY, C.Z + railR), 0, 22, 30, "와이어 러시")
	local spawn = Instance.new("SpawnLocation")
	spawn.Name = "LobbySpawn"
	spawn.Size = V3(14, 1, 14)
	spawn.CFrame = CF(C.X, floorY + 0.1, C.Z + 58)
	spawn.Anchored = true
	spawn.Neutral = true
	spawn.Duration = 0
	spawn.Transparency = 1
	spawn.CanCollide = false
	spawn.Parent = lobby
	disc(lobby, V3(C.X, floorY + 0.3, C.Z + 58), 16, 0.2, Color3.fromRGB(80, 220, 255), Enum.Material.Neon)
	disc(lobby, V3(C.X, floorY + 0.35, C.Z + 58), 14, 0.2, Color3.fromRGB(40, 36, 60), Enum.Material.Marble)

	------------------------------------------------ Hall of Fame stage
	local stageZ = C.Z - 62
	for i, s in ipairs({ { 70, 30 }, { 60, 24 }, { 50, 18 } }) do
		solid({ Name = "Stage", Size = V3(s[1], 1.4, s[2]), CFrame = CF(C.X, floorY + (i - 0.5) * 1.4, stageZ - (i - 1) * 3), Color = (i % 2 == 1) and Color3.fromRGB(235, 230, 240) or Color3.fromRGB(60, 50, 74), Material = Enum.Material.Marble }, lobby)
		part({ Name = "StageTrim", Size = V3(s[1] + 0.4, 0.25, 0.4), CFrame = CF(C.X, floorY + i * 1.4 - 0.1, stageZ - (i - 1) * 3 + s[2] / 2), Color = Color3.fromRGB(255, 200, 80), Material = Enum.Material.Neon }, lobby)
	end
	local stageTop = floorY + 4.2
	pedestal(lobby, V3(C.X - 15, stageTop, stageZ - 6), { Color3.fromRGB(255, 210, 70), Color3.fromRGB(255, 150, 30) }, "👑 최다 우승", "Wins")
	pedestal(lobby, V3(C.X + 15, stageTop, stageZ - 6), { Color3.fromRGB(120, 230, 255), Color3.fromRGB(190, 110, 255) }, "💎 최다 후원", "Donor")
	-- backdrop wall with the global top-10 board
	solid({ Name = "Backdrop", Size = V3(74, 34, 3), CFrame = CF(C.X, floorY + 17, stageZ - 16), Color = Color3.fromRGB(34, 26, 44), Material = Enum.Material.Wood }, lobby)
	part({ ClassName = "WedgePart", Name = "BackdropRoof", Size = V3(84, 5, 8), CFrame = CF(C.X, floorY + 36.5, stageZ - 12) * CFrame.Angles(0, math.pi, 0), Color = Color3.fromRGB(40, 46, 70), Material = Enum.Material.ClayRoofTiles }, lobby)
	local board = part({ Name = "HallBoard", Size = V3(16, 22, 0.6), CFrame = CF(C.X, floorY + 17, stageZ - 14.3), Color = Color3.fromRGB(14, 12, 24) }, lobby)
	part({ Name = "HallBoardFrame", Size = V3(17, 23, 0.4), CFrame = CF(C.X, floorY + 17, stageZ - 14.5), Color = Color3.fromRGB(255, 200, 80), Material = Enum.Material.Neon }, lobby)
	local bg = Instance.new("SurfaceGui")
	bg.Name = "BoardGui"
	bg.Face = Enum.NormalId.Back
	bg.LightInfluence = 0
	bg.Brightness = 1.6
	bg.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	bg.PixelsPerStud = 30
	bg.Parent = board
	local hallAnchor = part({ Name = "HallPromptAnchor", Size = V3(4, 4, 2), CFrame = CF(C.X, floorY + 6.5, stageZ - 11.5), Transparency = 1 }, lobby)
	prompt(hallAnchor, "순위표 열기", "명예의 전당", "Leaderboard")
	local hallTitle = part({ Name = "HallTitle", Size = V3(40, 5, 0.5), CFrame = CF(C.X, floorY + 30.5, stageZ - 14.3), Transparency = 1 }, lobby)
	signGui(hallTitle, Enum.NormalId.Back, "명예의 전당", Color3.fromRGB(255, 214, 110), Enum.Font.GothamBlack)
	for _, side in ipairs({ -1, 1 }) do
		local banner = part({ Name = "HallBanner", Size = V3(6, 22, 0.4), CFrame = CF(C.X + side * 30, floorY + 17, stageZ - 14.3), Color = Color3.fromRGB(190, 30, 40), Material = Enum.Material.Fabric }, lobby)
		signGui(banner, Enum.NormalId.Back, side < 0 and "勝" or "王", Color3.fromRGB(255, 220, 130), Enum.Font.GothamBlack)
	end

	------------------------------------------------ Gacha shrine (east)
	local shrine = Instance.new("Model")
	shrine.Name = "GachaShrine"
	shrine.Parent = lobby
	local sp = V3(C.X + 58, floorY, C.Z)
	solid({ Name = "ShrineBase", Size = V3(22, 2, 22), CFrame = CF(sp + V3(0, 1, 0)), Color = Color3.fromRGB(70, 60, 80), Material = Enum.Material.Slate }, shrine)
	for _, d in ipairs({ V3(-9, 0, -9), V3(9, 0, -9), V3(-9, 0, 9), V3(9, 0, 9) }) do
		solid({ Name = "Pillar", Shape = Enum.PartType.Cylinder, Size = V3(16, 1.8, 1.8), CFrame = CF(sp + d + V3(0, 10, 0)) * CFrame.Angles(0, 0, RAD(90)), Color = Color3.fromRGB(200, 36, 36) }, shrine)
	end
	part({ Name = "ShrineCeiling", Size = V3(24, 1.2, 24), CFrame = CF(sp + V3(0, 18.6, 0)), Color = Color3.fromRGB(40, 30, 30), Material = Enum.Material.Wood }, shrine)
	part({ ClassName = "WedgePart", Name = "ShrineRoof", Size = V3(32, 7, 16), CFrame = CF(sp + V3(0, 22.7, 8)) * CFrame.Angles(0, math.pi, 0), Color = Color3.fromRGB(44, 50, 80), Material = Enum.Material.ClayRoofTiles }, shrine)
	part({ ClassName = "WedgePart", Name = "ShrineRoof", Size = V3(32, 7, 16), CFrame = CF(sp + V3(0, 22.7, -8)), Color = Color3.fromRGB(44, 50, 80), Material = Enum.Material.ClayRoofTiles }, shrine)
	local altar = solid({ Name = "Altar", Size = V3(6, 4, 6), CFrame = CF(sp + V3(0, 4, 0)), Color = Color3.fromRGB(30, 24, 40), Material = Enum.Material.Marble }, shrine)
	local orb = part({ Name = "GachaOrb", Shape = Enum.PartType.Ball, Size = V3(5, 5, 5), CFrame = CF(sp + V3(0, 9, 0)), Color = Color3.fromRGB(190, 100, 255), Material = Enum.Material.Neon }, shrine)
	CollectionService:AddTag(orb, "Floaty")
	light(orb, Color3.fromRGB(200, 120, 255), 30, 3)
	emitter(orb, {
		Color = ColorSequence.new(Color3.fromRGB(255, 220, 120), Color3.fromRGB(200, 120, 255)),
		LightEmission = 1,
		Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.8), NumberSequenceKeypoint.new(1, 0) }),
		Lifetime = NumberRange.new(1, 1.6),
		Rate = 25,
		Speed = NumberRange.new(2, 4),
		SpreadAngle = Vector2.new(180, 180),
	})
	prompt(altar, "뽑기 열기", "행운의 신사", "Gacha")
	local gsign = part({ Name = "GachaSign", Size = V3(0.6, 4, 14), CFrame = CF(sp + V3(-12.4, 16, 0)), Color = Color3.fromRGB(20, 16, 30) }, shrine)
	signGui(gsign, Enum.NormalId.Left, "✨ 뽑기 ✨", Color3.fromRGB(255, 200, 255), Enum.Font.GothamBlack)

	------------------------------------------------ Shop stall (west)
	local shop = Instance.new("Model")
	shop.Name = "ShopStall"
	shop.Parent = lobby
	local sh = V3(C.X - 58, floorY, C.Z)
	solid({ Name = "Counter", Size = V3(6, 4, 18), CFrame = CF(sh + V3(4, 2, 0)), Color = Color3.fromRGB(120, 70, 40), Material = Enum.Material.WoodPlanks }, shop)
	part({ Name = "CounterTop", Size = V3(6.6, 0.5, 18.6), CFrame = CF(sh + V3(4, 4.25, 0)), Color = Color3.fromRGB(200, 40, 40), Material = Enum.Material.Wood }, shop)
	for _, z in ipairs({ -9, 9 }) do
		solid({ Name = "StallPost", Size = V3(1.2, 14, 1.2), CFrame = CF(sh + V3(6.5, 7, z)), Color = Color3.fromRGB(90, 50, 30), Material = Enum.Material.Wood }, shop)
		solid({ Name = "StallPost", Size = V3(1.2, 14, 1.2), CFrame = CF(sh + V3(-4, 7, z)), Color = Color3.fromRGB(90, 50, 30), Material = Enum.Material.Wood }, shop)
	end
	for i = 0, 5 do
		part({ ClassName = "WedgePart", Name = "Awning", Size = V3(3, 3, 13), CFrame = CF(sh + V3(1.5, 15, -7.5 + i * 3)) * CFrame.Angles(0, RAD(-90), 0), Color = (i % 2 == 0) and Color3.fromRGB(230, 40, 50) or Color3.fromRGB(255, 240, 230), Material = Enum.Material.Fabric }, shop)
	end
	local coinPile = part({ Name = "CoinPile", Shape = Enum.PartType.Ball, Size = V3(3, 3, 3), CFrame = CF(sh + V3(4, 5.2, -4)), Color = Color3.fromRGB(255, 200, 60), Material = Enum.Material.Metal }, shop)
	light(coinPile, Color3.fromRGB(255, 200, 80), 16, 1.5)
	prompt(part({ Name = "ShopPrompt", Size = V3(2, 2, 2), CFrame = CF(sh + V3(7, 4, 0)), Transparency = 1 }, shop), "상점 열기", "상인", "Shop")
	local ssign = part({ Name = "ShopSign", Size = V3(0.6, 4, 14), CFrame = CF(sh + V3(7, 18, 0)), Color = Color3.fromRGB(20, 16, 30) }, shop)
	signGui(ssign, Enum.NormalId.Right, "🪙 상점", Color3.fromRGB(255, 220, 110), Enum.Font.GothamBlack)

	------------------------------------------------ Wardrobe mirror
	local mirrorPos = V3(C.X - 40, floorY, C.Z - 40)
	local frame = solid({ Name = "MirrorFrame", Size = V3(9, 14, 1.2), CFrame = CF(mirrorPos + V3(0, 7, 0)) * CFrame.Angles(0, RAD(45), 0), Color = Color3.fromRGB(255, 200, 80), Material = Enum.Material.Metal }, lobby)
	part({ Name = "Mirror", Size = V3(7.6, 12.4, 0.3), CFrame = frame.CFrame * CF(0, 0, -0.5), Color = Color3.fromRGB(190, 220, 255), Material = Enum.Material.Glass, Reflectance = 0.6, Transparency = 0.1 }, lobby)
	prompt(frame, "옷장 열기", "스킨 장착", "Inventory")

	------------------------------------------------ Race board (south-east)
	local boardPos = V3(C.X + 34, floorY, C.Z + 56)
	solid({ Name = "BoardPole", Size = V3(1.4, 12, 1.4), CFrame = CF(boardPos + V3(0, 6, 0)), Color = Color3.fromRGB(40, 36, 50), Material = Enum.Material.Metal }, lobby)
	local raceBoard = part({ Name = "RaceBoard", Size = V3(18, 8, 0.8), CFrame = CF(boardPos + V3(0, 15, 0)) * CFrame.Angles(0, RAD(-25), 0), Color = Color3.fromRGB(14, 12, 24) }, lobby)
	local rbg = Instance.new("SurfaceGui")
	rbg.Name = "BoardGui"
	rbg.Face = Enum.NormalId.Back
	rbg.LightInfluence = 0
	rbg.Brightness = 2
	rbg.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	rbg.PixelsPerStud = 30
	rbg.Parent = raceBoard
	local rbl = Instance.new("TextLabel")
	rbl.Name = "BoardText"
	rbl.BackgroundTransparency = 1
	rbl.Size = UDim2.fromScale(1, 1)
	rbl.Font = Enum.Font.GothamBlack
	rbl.TextScaled = true
	rbl.TextColor3 = Color3.fromRGB(120, 240, 255)
	rbl.Text = "다음 레이스 준비 중"
	rbl.Parent = rbg

	------------------------------------------------ decor
	for i, a in ipairs({ 30, 70, 110, 150, 210, 250, 290, 330 }) do
		local rad = RAD(a)
		local r = (i % 2 == 0) and 74 or 70
		cherryTree(lobby, V3(C.X + math.cos(rad) * r, floorY, C.Z + math.sin(rad) * r), rng)
	end
	local fw = Instance.new("Folder")
	fw.Name = "FireworkPoints"
	fw.Parent = lobby
	for i = 1, 6 do
		local a = (i / 6) * math.pi * 2
		local p = part({ Name = "FireworkPoint", Size = V3(1, 1, 1), CFrame = CF(C.X + math.cos(a) * 60, floorY + 2, C.Z + math.sin(a) * 60), Transparency = 1 }, fw)
		CollectionService:AddTag(p, "FireworkPoint")
	end

	------------------------------------------------ distant lobby backdrop (pagodas below the island)
	for i = 1, 14 do
		local a = (i / 14) * math.pi * 2 + rng:NextNumber(-0.1, 0.1)
		local r = rng:NextNumber(260, 380)
		local px, pz = C.X + math.cos(a) * r, C.Z + math.sin(a) * r
		local y = floorY - 140
		local base = rng:NextNumber(26, 36)
		for k = 0, rng:NextInteger(4, 6) do
			local w = base - k * 3.4
			local th = k == 0 and 90 or 12
			part({ Name = "PagodaBody", Size = V3(w, th, w), CFrame = CF(px, y + th / 2, pz), Color = Color3.fromRGB(36, 30, 56), Material = Enum.Material.Wood }, lobby)
			part({ Name = "PagodaWindow", Size = V3(w * 0.5, 3, w + 0.4), CFrame = CF(px, y + th - 4.5, pz), Color = Color3.fromRGB(255, 170, 90), Material = Enum.Material.Neon }, lobby)
			y += th
			part({ Name = "PagodaRoof", Size = V3(w + 10, 1.6, w + 10), CFrame = CF(px, y + 0.8, pz), Color = Color3.fromRGB(40, 46, 70), Material = Enum.Material.ClayRoofTiles }, lobby)
			y += 1.6
		end
	end
	return lobby
end

return LobbyBuilder
