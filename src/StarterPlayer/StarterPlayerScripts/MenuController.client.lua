--[[
	MenuController.client.lua  (StarterPlayerScripts.MenuController)
	Interactive glossy modals with live rotating 3D ViewportFrame previews:
	  - Shop: GamePasses (2x Coins, Coin Magnet, VIP), Server 2x Boost, Coin Packs
	  - Wardrobe (Inventory): Wires, Trails, Auras & Hoods with 3D live showcase
	  - Gacha: Lantern / Neon / Dragon Crates + animated dramatic unbox ceremony
]]

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Modules = ReplicatedStorage:WaitForChild("Modules")
local Config = require(Modules.Config)
local CosmeticsData = require(Modules.CosmeticsData)
local CosmeticBuilder = require(Modules.CosmeticBuilder)
local ClientBus = require(Modules.ClientBus)
local UIKit = require(Modules.UIKit)
local Remotes = ReplicatedStorage:WaitForChild("Remotes")

local LocalPlayer = Players.LocalPlayer
local PlayerGui = LocalPlayer:WaitForChild("PlayerGui")
local P = UIKit.Palette
local C3 = Color3.fromRGB

local screen = UIKit.ScreenGui("WireRushMenus", 20, PlayerGui)
local root = UIKit.ScaledRoot(screen, 920)

------------------------------------------------------------------------
-- Local profile cache
------------------------------------------------------------------------
local profile: any = {
	Coins = 0,
	Owned = {},
	Equipped = {},
	Passes = {},
}

local activePanel: string? = nil
local isRolling = false

------------------------------------------------------------------------
-- 3D Live ViewportFrame Showcase Builder
------------------------------------------------------------------------
type PreviewEntry = {
	Viewport: ViewportFrame,
	Pivot: Model,
	Angle: number,
	Speed: number,
}
local activePreviews: { PreviewEntry } = {}

local function clearViewport(vp: ViewportFrame)
	for i = #activePreviews, 1, -1 do
		if activePreviews[i].Viewport == vp or not activePreviews[i].Viewport.Parent then
			table.remove(activePreviews, i)
		end
	end
	vp:ClearAllChildren()
end

local function makePart(props: { [string]: any }, parent: Instance): BasePart
	local p = Instance.new(props.ClassName or "Part") :: any
	p.Anchored = true
	p.CanCollide = false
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

local function build3DPreview(vp: ViewportFrame, item: any)
	clearViewport(vp)
	vp.Ambient = C3(150, 140, 190)
	vp.LightColor = C3(255, 245, 230)
	vp.LightDirection = Vector3.new(-1, -1, -1)

	local world = Instance.new("WorldModel")
	world.Parent = vp

	local model = Instance.new("Model")
	model.Name = "Showcase"
	model.Parent = world

	local cam = Instance.new("Camera")
	cam.FieldOfView = 36
	cam.Parent = vp
	vp.CurrentCamera = cam

	local colors = item.Colors or { P.Gold }
	local c1 = colors[1]
	local c2 = colors[2] or c1
	local c3 = colors[3] or c2

	if item.Category == "Outfit" then
		-- Render the real procedural hood/mask welded onto a sleek mannequin head!
		local head = makePart({
			Name = "Head",
			Size = Vector3.new(2, 2, 2),
			CFrame = CFrame.new(0, 0, 0),
			Color = C3(46, 42, 68),
			Material = Enum.Material.SmoothPlastic,
		}, model)
		local mesh = Instance.new("SpecialMesh")
		mesh.MeshType = Enum.MeshType.Head
		mesh.Scale = Vector3.new(1.25, 1.25, 1.25)
		mesh.Parent = head

		CosmeticBuilder.BuildOutfit(item, model)
		for _, d in ipairs(model:GetDescendants()) do
			if d:IsA("BasePart") then
				d.Anchored = true
			end
		end
		model.PrimaryPart = head
		cam.CFrame = CFrame.lookAt(Vector3.new(0, 0.5, -5.8), Vector3.new(0, 0.1, 0))
	elseif item.Category == "Wire" then
		-- Glowing lantern hook + stylized wire arc in 3D space
		local anchor = makePart({
			Name = "Hub",
			Size = Vector3.new(0.2, 0.2, 0.2),
			Transparency = 1,
			CFrame = CFrame.new(),
		}, model)
		model.PrimaryPart = anchor

		makePart({
			Shape = Enum.PartType.Ball,
			Size = Vector3.new(1.1, 1.1, 1.1),
			CFrame = CFrame.new(2.2, 1.5, 0),
			Color = P.Gold,
			Material = Enum.Material.Neon,
		}, model)
		makePart({
			Shape = Enum.PartType.Ball,
			Size = Vector3.new(0.75, 0.75, 0.75),
			CFrame = CFrame.new(-2.2, -1.5, 0),
			Color = c1,
			Material = Enum.Material.Neon,
		}, model)

		local segs = 12
		local prev = Vector3.new(-2.2, -1.5, 0)
		local isLightning = item.Style and item.Style.Lightning
		for i = 1, segs do
			local t = i / segs
			local nextPt = Vector3.new(-2.2 + 4.4 * t, -1.5 + 3.0 * t + math.sin(t * math.pi) * (isLightning and ((i % 2 == 0) and 0.45 or -0.45) or -0.4), 0)
			local mid = (prev + nextPt) / 2
			local len = (nextPt - prev).Magnitude
			local col = (t < 0.5) and c1:Lerp(c2, t * 2) or c2:Lerp(c3, (t - 0.5) * 2)
			makePart({
				Size = Vector3.new(0.32, 0.32, len + 0.08),
				CFrame = CFrame.lookAt(mid, nextPt),
				Color = col,
				Material = (item.Style and (item.Style.Emission or 0) > 0) and Enum.Material.Neon or Enum.Material.Fabric,
			}, model)
			if item.Style and item.Style.Glow then
				makePart({
					Size = Vector3.new(0.62, 0.62, len + 0.05),
					CFrame = CFrame.lookAt(mid, nextPt),
					Color = col,
					Material = Enum.Material.Neon,
					Transparency = 0.65,
				}, model)
			end
			prev = nextPt
		end
		cam.CFrame = CFrame.lookAt(Vector3.new(0, 0.2, 7.2), Vector3.new(0, 0, 0))
	elseif item.Category == "Trail" then
		local hub = makePart({ Name = "Hub", Size = Vector3.new(0.2, 0.2, 0.2), Transparency = 1, CFrame = CFrame.new() }, model)
		model.PrimaryPart = hub
		local segs = 16
		local prev: Vector3? = nil
		for i = 0, segs do
			local t = i / segs
			local angle = t * math.pi * 1.45 - math.pi * 0.7
			local p = Vector3.new(math.cos(angle) * 2.1, math.sin(angle * 2) * 0.65, math.sin(angle) * 1.6)
			if prev then
				local mid = (prev + p) / 2
				local len = (p - prev).Magnitude
				local col = (t < 0.5) and c1:Lerp(c2, t * 2) or c2:Lerp(c3, (t - 0.5) * 2)
				makePart({
					Size = Vector3.new(0.18, 1.35 * (1 - t * 0.55), len + 0.08),
					CFrame = CFrame.lookAt(mid, p),
					Color = col,
					Material = Enum.Material.Neon,
					Transparency = t * 0.5,
				}, model)
			end
			prev = p
		end
		cam.CFrame = CFrame.lookAt(Vector3.new(0, 1.6, 6.8), Vector3.new(0, 0, 0))
	elseif item.Category == "Aura" then
		-- Stylized ninja silhouette surrounded by 3D glowing aura rings & floating crystals!
		local core = makePart({
			Name = "Torso",
			Size = Vector3.new(1.5, 2.0, 0.9),
			CFrame = CFrame.new(0, 0, 0),
			Color = C3(38, 34, 62),
			Material = Enum.Material.SmoothPlastic,
		}, model)
		model.PrimaryPart = core
		makePart({
			Shape = Enum.PartType.Ball,
			Size = Vector3.new(1.2, 1.2, 1.2),
			CFrame = CFrame.new(0, 1.7, 0),
			Color = C3(46, 42, 74),
		}, model)

		-- Multi-layered tilted 3D aura rings
		for rIdx, cfg in ipairs({
			{ Radius = 2.1, Y = -0.9, Tilt = 8, Col = c1 },
			{ Radius = 1.9, Y = 0.2, Tilt = -24, Col = c2 },
			{ Radius = 1.6, Y = 1.1, Tilt = 22, Col = c3 },
		}) do
			local segs = 14
			for i = 1, segs do
				local a = (i / segs) * math.pi * 2
				local cf = CFrame.new(0, cfg.Y, 0) * CFrame.Angles(math.rad(cfg.Tilt), a, 0) * CFrame.new(cfg.Radius, 0, 0)
				makePart({
					Size = Vector3.new(0.18, 0.16, cfg.Radius * 2 * math.pi / segs * 1.12),
					CFrame = cf,
					Color = cfg.Col,
					Material = Enum.Material.Neon,
					Transparency = rIdx == 1 and 0.1 or 0.25,
				}, model)
			end
		end
		-- Floating energy sparks
		for i = 1, 8 do
			local a = (i / 8) * math.pi * 2
			makePart({
				Size = Vector3.new(0.32, 0.32, 0.32),
				CFrame = CFrame.new(math.cos(a) * 1.8, -0.8 + (i % 4) * 0.9, math.sin(a) * 1.8) * CFrame.Angles(a, a, 0),
				Color = (i % 2 == 0) and c1 or c2,
				Material = Enum.Material.Neon,
			}, model)
		end
		cam.CFrame = CFrame.lookAt(Vector3.new(0, 1.2, 7.6), Vector3.new(0, 0.35, 0))
	else
		-- 3D Glowing Crate (for Gacha cards)
		local body = makePart({
			Name = "Crate",
			Size = Vector3.new(2.6, 2.2, 2.6),
			CFrame = CFrame.new(),
			Color = c2,
			Material = Enum.Material.SmoothPlastic,
		}, model)
		model.PrimaryPart = body
		makePart({ Size = Vector3.new(2.85, 0.5, 2.85), CFrame = CFrame.new(0, 0.95, 0), Color = c1, Material = Enum.Material.Neon }, model)
		makePart({ Size = Vector3.new(0.55, 2.35, 2.75), CFrame = CFrame.new(), Color = P.Gold, Material = Enum.Material.Neon }, model)
		makePart({ Size = Vector3.new(2.75, 2.35, 0.55), CFrame = CFrame.new(), Color = P.Gold, Material = Enum.Material.Neon }, model)
		cam.CFrame = CFrame.lookAt(Vector3.new(0, 2.2, 6.2), Vector3.new(0, 0, 0))
	end

	table.insert(activePreviews, {
		Viewport = vp,
		Pivot = model,
		Angle = 0,
		Speed = item.Category == "Aura" and 1.1 or 0.85,
	})
end

RunService.RenderStepped:Connect(function(dt: number)
	for i = #activePreviews, 1, -1 do
		local entry = activePreviews[i]
		if not entry.Viewport.Parent or not entry.Pivot.Parent then
			table.remove(activePreviews, i)
		elseif entry.Viewport.Visible then
			entry.Angle += dt * entry.Speed
			entry.Pivot:PivotTo(CFrame.Angles(0, entry.Angle, 0))
		end
	end
end)

------------------------------------------------------------------------
-- Shared Modal Backdrop
------------------------------------------------------------------------
local backdrop = UIKit.Create("TextButton", {
	Name = "ModalBackdrop",
	Text = "",
	AutoButtonColor = false,
	BackgroundColor3 = C3(8, 6, 18),
	BackgroundTransparency = 0.35,
	Size = UDim2.fromScale(1, 1),
	Visible = false,
	ZIndex = 1,
	Parent = root,
})

local panels: { [string]: Frame } = {}

local function closeAll()
	if isRolling then
		return
	end
	activePanel = nil
	backdrop.Visible = false
	for _, f in pairs(panels) do
		f.Visible = false
	end
end

backdrop.Activated:Connect(closeAll)

local function openPanel(name: string)
	if isRolling then
		return
	end
	if activePanel == name then
		closeAll()
		return
	end
	for k, f in pairs(panels) do
		f.Visible = (k == name)
	end
	if panels[name] then
		activePanel = name
		backdrop.Visible = true
		UIKit.Pop(panels[name], 0.84, 1, 0.28)
	end
end

UserInputService.InputBegan:Connect(function(input, gp)
	if not gp and input.KeyCode == Enum.KeyCode.Escape and activePanel then
		closeAll()
	end
end)

-- Auto-close modals whenever a race begins
Remotes.MatchState.OnClientEvent:Connect(function(payload)
	if type(payload) == "table" and payload.Phase ~= "Lobby" then
		isRolling = false
		closeAll()
	end
end)

------------------------------------------------------------------------
-- Helper: Modal shell
------------------------------------------------------------------------
local function makeModal(name: string, title: string, accent: Color3, width: number, height: number): (Frame, Frame)
	local frame = UIKit.Panel({
		Name = name .. "Modal",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(width, height),
		Colors = { P.PanelLight, P.Panel },
		StrokeColor = accent,
		Radius = 22,
		Ornaments = true,
		Visible = false,
		ZIndex = 5,
		Parent = root,
	})
	UIKit.CloseButton(frame, closeAll)

	local header = UIKit.Panel({
		Name = "Header",
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, -26),
		Size = UDim2.fromOffset(400, 56),
		Colors = { accent, accent:Lerp(P.Ink, 0.55) },
		StrokeColor = P.Ink,
		Radius = 18,
		ZIndex = 12,
		Parent = frame,
	})
	UIKit.EaveCrest(header, C3(44, 48, 60), P.Gold, 15)
	UIKit.Text({
		Text = title,
		Font = UIKit.Fonts.Title,
		TextColor3 = P.White,
		MaxTextSize = 30,
		StrokeThickness = 3,
		ZIndex = 14,
		Parent = header,
	})

	local body = UIKit.Create("Frame", {
		Name = "Body",
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(24, 46),
		Size = UDim2.new(1, -48, 1, -68),
		ZIndex = 8,
		Parent = frame,
	})
	panels[name] = frame
	return frame, body
end

------------------------------------------------------------------------
-- 1. SHOP MODAL
------------------------------------------------------------------------
local _, shopBody = makeModal("Shop", "🪙 WIRE SHOP", P.Gold, 880, 620)

local shopScroll = UIKit.Create("ScrollingFrame", {
	BackgroundTransparency = 1,
	Size = UDim2.fromScale(1, 1),
	CanvasSize = UDim2.new(0, 0, 0, 0),
	AutomaticCanvasSize = Enum.AutomaticSize.Y,
	ScrollBarThickness = 6,
	ScrollBarImageColor3 = P.Gold,
	ZIndex = 8,
	Parent = shopBody,
})
UIKit.List(shopScroll, true, 16, Enum.HorizontalAlignment.Center, Enum.VerticalAlignment.Top)
UIKit.Padding(shopScroll, 6, 8)

local passButtons: { [string]: any } = {}

local function sectionTitle(parent: Instance, order: number, text: string, color: Color3)
	return UIKit.Text({
		Text = text,
		Font = UIKit.Fonts.Title,
		TextColor3 = color,
		TextXAlignment = Enum.TextXAlignment.Left,
		Size = UDim2.new(1, -8, 0, 32),
		MaxTextSize = 24,
		LayoutOrder = order,
		ZIndex = 9,
		Parent = parent,
	})
end

local function makeRow(parent: Instance, order: number, height: number): Frame
	local row = UIKit.Create("Frame", {
		BackgroundTransparency = 1,
		Size = UDim2.new(1, 0, 0, height),
		LayoutOrder = order,
		ZIndex = 9,
		Parent = parent,
	})
	UIKit.List(row, false, 14, Enum.HorizontalAlignment.Center, Enum.VerticalAlignment.Center)
	return row
end

local function shopCard(parent: Instance, width: number, height: number, info: any, kind: "Pass" | "Product", key: string, order: number)
	local colors = info.Colors or { P.Gold, P.GoldDeep }
	local card = UIKit.Panel({
		Name = key,
		Size = UDim2.fromOffset(width, height),
		Colors = { colors[1]:Lerp(C3(36, 28, 70), 0.55), C3(24, 18, 50) },
		StrokeColor = colors[1],
		Radius = 22,
		LayoutOrder = order,
		ZIndex = 10,
		Parent = parent,
	})
	UIKit.Text({
		Text = info.Icon or "✨",
		Position = UDim2.fromOffset(0, 12),
		Size = UDim2.new(1, 0, 0, 52),
		StrokeColor = false,
		ZIndex = 12,
		Parent = card,
	})
	UIKit.Text({
		Text = string.upper(info.Name),
		Font = UIKit.Fonts.Title,
		TextColor3 = P.White,
		Position = UDim2.fromOffset(12, 66),
		Size = UDim2.new(1, -24, 0, 30),
		MaxTextSize = 24,
		ZIndex = 12,
		Parent = card,
	})
	UIKit.Text({
		Text = info.Description,
		Font = UIKit.Fonts.Body,
		TextColor3 = P.TextDim,
		TextWrapped = true,
		Position = UDim2.fromOffset(14, 98),
		Size = UDim2.new(1, -28, 0, 52),
		MaxTextSize = 15,
		StrokeThickness = 1.5,
		ZIndex = 12,
		Parent = card,
	})
	local btn = UIKit.Button({
		Text = string.format("R$ %d", info.Price or 0),
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -14),
		Size = UDim2.new(1, -30, 0, 50),
		Colors = colors,
		TextSize = 22,
		Radius = 16,
		ZIndex = 12,
		OnClick = function()
			Remotes.BuyItem:FireServer(kind, key)
		end,
		Parent = card,
	})
	UIKit.Shine(btn.Face, 2.2, 0.45)
	if kind == "Pass" then
		passButtons[key] = btn
	end
	return card
end

sectionTitle(shopScroll, 1, "👑 PERMANENT GAMEPASSES", P.Gold)
local passRow = makeRow(shopScroll, 2, 224)
shopCard(passRow, 256, 220, Config.GamePasses.DoubleCoins, "Pass", "DoubleCoins", 1)
shopCard(passRow, 256, 220, Config.GamePasses.CoinMagnet, "Pass", "CoinMagnet", 2)
shopCard(passRow, 256, 220, Config.GamePasses.VIP, "Pass", "VIP", 3)

sectionTitle(shopScroll, 3, "🎆 SERVER FLEX & COIN PACKS", P.Cyan)
local prodRow = makeRow(shopScroll, 4, 224)
shopCard(prodRow, 256, 220, Config.Products.ServerBoost, "Product", "ServerBoost", 1)
shopCard(prodRow, 256, 220, Config.Products.CoinsSmall, "Product", "CoinsSmall", 2)
shopCard(prodRow, 256, 220, Config.Products.CoinsLarge, "Product", "CoinsLarge", 3)

local function refreshShopState()
	for key, btn in pairs(passButtons) do
		if profile.Passes and profile.Passes[key] then
			btn.SetText("✓ OWNED")
			btn.SetColors({ P.Green, P.GreenDeep })
		else
			local info = Config.GamePasses[key]
			btn.SetText(string.format("R$ %d", info and info.Price or 0))
			btn.SetColors(info and info.Colors or { P.Gold, P.GoldDeep })
		end
	end
end

------------------------------------------------------------------------
-- 2. WARDROBE / SKINS MODAL (with 3D ViewportFrame Showcase!)
------------------------------------------------------------------------
local _, invBody = makeModal("Inventory", "🥷 COSMETIC WARDROBE", P.Cyan, 920, 620)

local tabBar = UIKit.Create("Frame", {
	BackgroundTransparency = 1,
	Size = UDim2.new(1, 0, 0, 54),
	ZIndex = 10,
	Parent = invBody,
})
UIKit.List(tabBar, false, 12, Enum.HorizontalAlignment.Left, Enum.VerticalAlignment.Center)

local selectedCategory = "Wire"
local selectedItemId = "wire_hemp"
local tabButtons: { [string]: any } = {}

-- Left: Scrollable grid of items
local gridScroll = UIKit.Create("ScrollingFrame", {
	BackgroundColor3 = C3(16, 12, 36),
	BackgroundTransparency = 0.25,
	Position = UDim2.fromOffset(0, 66),
	Size = UDim2.new(0.6, -12, 1, -66),
	CanvasSize = UDim2.new(0, 0, 0, 0),
	AutomaticCanvasSize = Enum.AutomaticSize.Y,
	ScrollBarThickness = 6,
	ScrollBarImageColor3 = P.Cyan,
	ZIndex = 9,
	Parent = invBody,
})
UIKit.Corner(gridScroll, 20)
UIKit.Stroke(gridScroll, P.Line, 2)
UIKit.Padding(gridScroll, 12, 12)
UIKit.Create("UIGridLayout", {
	CellSize = UDim2.fromOffset(152, 152),
	CellPadding = UDim2.fromOffset(12, 12),
	SortOrder = Enum.SortOrder.LayoutOrder,
	Parent = gridScroll,
})

-- Right: Live 3D Showcase Panel
local showcasePanel = UIKit.Panel({
	Name = "Showcase",
	Position = UDim2.new(0.6, 8, 0, 66),
	Size = UDim2.new(0.4, -8, 1, -66),
	Colors = { C3(44, 34, 90), C3(18, 14, 42) },
	StrokeColor = P.Gold,
	Radius = 22,
	ZIndex = 9,
	Parent = invBody,
})

local showcaseVpFrame = UIKit.Create("Frame", {
	BackgroundColor3 = C3(12, 10, 28),
	Position = UDim2.fromOffset(16, 16),
	Size = UDim2.new(1, -32, 0, 250),
	ZIndex = 10,
	Parent = showcasePanel,
})
UIKit.Corner(showcaseVpFrame, 18)
UIKit.Stroke(showcaseVpFrame, P.Line, 2)
local showcaseRays = UIKit.Rays(showcaseVpFrame, P.Cyan, 10, 280, 10)
UIKit.Spin(showcaseRays, 12)

local showcaseVp = UIKit.Create("ViewportFrame", {
	BackgroundTransparency = 1,
	Size = UDim2.fromScale(1, 1),
	ZIndex = 12,
	Parent = showcaseVpFrame,
})

local showcaseRarity = UIKit.Text({
	Text = "LEGENDARY",
	Font = UIKit.Fonts.Title,
	TextColor3 = P.Gold,
	Position = UDim2.fromOffset(16, 276),
	Size = UDim2.new(1, -32, 0, 26),
	MaxTextSize = 20,
	ZIndex = 12,
	Parent = showcasePanel,
})
local showcaseName = UIKit.Text({
	Text = "Dragon Fire",
	Font = UIKit.Fonts.Title,
	TextColor3 = P.White,
	Position = UDim2.fromOffset(16, 304),
	Size = UDim2.new(1, -32, 0, 38),
	MaxTextSize = 30,
	ZIndex = 12,
	Parent = showcasePanel,
})
local showcaseDesc = UIKit.Text({
	Text = "Wire Effect",
	Font = UIKit.Fonts.Body,
	TextColor3 = P.TextDim,
	TextWrapped = true,
	Position = UDim2.fromOffset(16, 346),
	Size = UDim2.new(1, -32, 0, 44),
	MaxTextSize = 15,
	StrokeThickness = 1.5,
	ZIndex = 12,
	Parent = showcasePanel,
})

local equipBtn = UIKit.Button({
	Text = "EQUIP",
	AnchorPoint = Vector2.new(0.5, 1),
	Position = UDim2.new(0.5, 0, 1, -18),
	Size = UDim2.new(1, -36, 0, 62),
	Colors = { P.Green, P.GreenDeep },
	TextSize = 26,
	Radius = 18,
	ZIndex = 12,
	OnClick = function()
		local item = CosmeticsData.ById[selectedItemId]
		if not item then
			return
		end
		local owned = profile.Owned and profile.Owned[item.Id]
		if not owned then
			if item.Exclusive == "VIP" then
				openPanel("Shop")
			else
				openPanel("Gacha")
			end
			return
		end
		local isEq = profile.Equipped and profile.Equipped[item.Category] == item.Id
		if isEq and (item.Category == "Aura" or item.Category == "Outfit") then
			Remotes.EquipItem:InvokeServer(item.Category, nil)
		elseif not isEq then
			Remotes.EquipItem:InvokeServer(item.Category, item.Id)
		end
	end,
	Parent = showcasePanel,
})

local function updateShowcase(itemId: string)
	selectedItemId = itemId
	local item = CosmeticsData.ById[itemId]
	if not item then
		return
	end
	local rar = CosmeticsData.Rarities[item.Rarity] or CosmeticsData.Rarities.Common
	showcaseRarity.Text = "★ " .. rar.Display .. " " .. string.upper(item.Category)
	showcaseRarity.TextColor3 = rar.Color
	showcaseName.Text = item.Name

	local stroke = showcasePanel:FindFirstChildOfClass("UIStroke")
	if stroke then
		stroke.Color = rar.Color
	end
	for _, r in ipairs(showcaseRays:GetChildren()) do
		if r:IsA("Frame") then
			r.BackgroundColor3 = rar.Color
		end
	end

	local owned = profile.Owned and profile.Owned[item.Id]
	local equipped = profile.Equipped and profile.Equipped[item.Category] == item.Id
	if owned then
		if equipped then
			if item.Category == "Aura" or item.Category == "Outfit" then
				equipBtn.SetText("UNEQUIP")
				equipBtn.SetColors({ P.Red, P.RedDeep })
			else
				equipBtn.SetText("✓ EQUIPPED")
				equipBtn.SetColors({ C3(90, 82, 130), C3(54, 48, 86) })
			end
		else
			equipBtn.SetText("EQUIP NOW")
			equipBtn.SetColors({ P.Green, P.GreenDeep })
		end
		showcaseDesc.Text = item.Exclusive == "VIP" and "👑 Exclusive VIP Cosmetic — Ready to Flex!" or "✨ Unlocked! Equip to flex in Sky Plaza & races."
	else
		if item.Exclusive == "VIP" then
			equipBtn.SetText("👑 UNLOCK WITH VIP")
			equipBtn.SetColors({ P.Gold, P.GoldDeep })
			showcaseDesc.Text = "Included exclusively with the permanent VIP GamePass."
		else
			equipBtn.SetText("✨ GET IN GACHA")
			equipBtn.SetColors({ C3(215, 95, 255), C3(130, 35, 210) })
			showcaseDesc.Text = "Locked — Open crates in the Lucky Shrine Gacha to unlock!"
		end
	end

	build3DPreview(showcaseVp, item)
end

local function rebuildWardrobeGrid()
	for _, c in ipairs(gridScroll:GetChildren()) do
		if c:IsA("TextButton") then
			c:Destroy()
		end
	end

	local items = {}
	for _, item in ipairs(CosmeticsData.Items) do
		if item.Category == selectedCategory then
			table.insert(items, item)
		end
	end
	table.sort(items, function(a, b)
		local ra = (CosmeticsData.Rarities[a.Rarity] and CosmeticsData.Rarities[a.Rarity].Order) or 1
		local rb = (CosmeticsData.Rarities[b.Rarity] and CosmeticsData.Rarities[b.Rarity].Order) or 1
		if ra ~= rb then
			return ra < rb
		end
		return a.Name < b.Name
	end)

	local foundSelected = false
	for idx, item in ipairs(items) do
		if item.Id == selectedItemId then
			foundSelected = true
		end
		local rar = CosmeticsData.Rarities[item.Rarity] or CosmeticsData.Rarities.Common
		local owned = profile.Owned and profile.Owned[item.Id] == true
		local equipped = profile.Equipped and profile.Equipped[item.Category] == item.Id

		local card = UIKit.Create("TextButton", {
			Name = item.Id,
			Text = "",
			AutoButtonColor = false,
			BackgroundColor3 = Color3.new(1, 1, 1),
			LayoutOrder = idx,
			ZIndex = 10,
			Parent = gridScroll,
		})
		UIKit.Corner(card, 18)
		UIKit.Gradient(card, {
			owned and rar.Color:Lerp(C3(36, 28, 70), 0.55) or C3(34, 30, 50),
			C3(18, 15, 36),
		}, 90)
		UIKit.Stroke(card, equipped and P.Green or (selectedItemId == item.Id and P.White or rar.Color), equipped and 4 or 3)

		-- Vibrant color swatch orb inside card
		local orb = UIKit.Create("Frame", {
			BackgroundColor3 = Color3.new(1, 1, 1),
			AnchorPoint = Vector2.new(0.5, 0),
			Position = UDim2.new(0.5, 0, 0, 16),
			Size = UDim2.fromOffset(66, 66),
			ZIndex = 11,
			Parent = card,
		})
		UIKit.Round(orb)
		UIKit.Gradient(orb, item.Colors or { rar.Color }, 45)
		UIKit.Stroke(orb, P.Ink, 3)

		UIKit.Text({
			Text = owned and (CosmeticsData.CategoryInfo[item.Category].Icon or "✨") or "🔒",
			Size = UDim2.fromScale(1, 1),
			StrokeColor = false,
			ZIndex = 12,
			Parent = orb,
		})

		UIKit.Text({
			Text = item.Name,
			Font = UIKit.Fonts.Bold,
			TextColor3 = owned and P.White or P.TextDim,
			Position = UDim2.fromOffset(8, 90),
			Size = UDim2.new(1, -16, 0, 32),
			MaxTextSize = 17,
			ZIndex = 12,
			Parent = card,
		})
		UIKit.Text({
			Text = equipped and "✓ EQUIPPED" or (item.Exclusive == "VIP" and "👑 VIP" or rar.Display),
			Font = UIKit.Fonts.Title,
			TextColor3 = equipped and P.Green or rar.Color,
			Position = UDim2.fromOffset(8, 122),
			Size = UDim2.new(1, -16, 0, 20),
			MaxTextSize = 14,
			StrokeThickness = 1.5,
			ZIndex = 12,
			Parent = card,
		})

		card.Activated:Connect(function()
			UIKit.PlaySound(Config.Sounds.Click, 0.4, 1.05)
			updateShowcase(item.Id)
			rebuildWardrobeGrid()
		end)
	end

	if not foundSelected and items[1] then
		updateShowcase(items[1].Id)
	elseif foundSelected then
		updateShowcase(selectedItemId)
	end
end

for idx, cat in ipairs(CosmeticsData.Categories) do
	local info = CosmeticsData.CategoryInfo[cat]
	local btn = UIKit.Button({
		Icon = info.Icon,
		Text = info.Display,
		Size = UDim2.fromOffset(172, 48),
		Colors = (cat == selectedCategory) and { P.Cyan, P.CyanDeep } or { C3(64, 52, 114), C3(36, 28, 74) },
		TextSize = 20,
		IconSize = 24,
		LipDepth = 4,
		Radius = 15,
		LayoutOrder = idx,
		ZIndex = 10,
		OnClick = function()
			selectedCategory = cat
			for cName, tb in pairs(tabButtons) do
				tb.SetColors((cName == selectedCategory) and { P.Cyan, P.CyanDeep } or { C3(64, 52, 114), C3(36, 28, 74) })
			end
			rebuildWardrobeGrid()
		end,
		Parent = tabBar,
	})
	tabButtons[cat] = btn
end

------------------------------------------------------------------------
-- 3. GACHA MODAL + DRAMATIC UNBOX CEREMONY
------------------------------------------------------------------------
local _, gachaBody = makeModal("Gacha", "✨ LUCKY SHRINE GACHA", C3(215, 95, 255), 900, 580)

local crateRow = UIKit.Create("Frame", {
	BackgroundTransparency = 1,
	Position = UDim2.fromOffset(0, 10),
	Size = UDim2.new(1, 0, 1, -20),
	ZIndex = 10,
	Parent = gachaBody,
})
UIKit.List(crateRow, false, 18, Enum.HorizontalAlignment.Center, Enum.VerticalAlignment.Center)

-- Unbox reveal overlay (on top of everything)
local revealOverlay = UIKit.Create("Frame", {
	Name = "GachaReveal",
	BackgroundColor3 = C3(8, 4, 20),
	BackgroundTransparency = 0.12,
	Size = UDim2.fromScale(1, 1),
	Visible = false,
	ZIndex = 50,
	Parent = root,
})
local revealRays = UIKit.Rays(revealOverlay, P.Gold, 16, 860, 50)
UIKit.Spin(revealRays, 22)

local revealCard = UIKit.Panel({
	Name = "RevealCard",
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.fromScale(0.5, 0.5),
	Size = UDim2.fromOffset(480, 520),
	Colors = { C3(54, 40, 112), C3(18, 12, 42) },
	StrokeColor = P.Gold,
	Radius = 30,
	ZIndex = 52,
	Parent = revealOverlay,
})
local revealBadge = UIKit.Text({
	Text = "MYTHIC UNBOXED!",
	Font = UIKit.Fonts.Title,
	TextColor3 = P.Gold,
	Position = UDim2.fromOffset(20, 18),
	Size = UDim2.new(1, -40, 0, 44),
	MaxTextSize = 38,
	StrokeThickness = 4,
	ZIndex = 54,
	Parent = revealCard,
})
local revealVpHolder = UIKit.Create("Frame", {
	BackgroundColor3 = C3(14, 10, 32),
	Position = UDim2.fromOffset(40, 72),
	Size = UDim2.new(1, -80, 0, 240),
	ZIndex = 54,
	Parent = revealCard,
})
UIKit.Corner(revealVpHolder, 22)
UIKit.Stroke(revealVpHolder, P.Gold, 3)
local revealVp = UIKit.Create("ViewportFrame", {
	BackgroundTransparency = 1,
	Size = UDim2.fromScale(1, 1),
	ZIndex = 56,
	Parent = revealVpHolder,
})
local revealName = UIKit.Text({
	Text = "Celestial Dragon",
	Font = UIKit.Fonts.Title,
	TextColor3 = P.White,
	Position = UDim2.fromOffset(20, 324),
	Size = UDim2.new(1, -40, 0, 44),
	MaxTextSize = 36,
	ZIndex = 54,
	Parent = revealCard,
})
local revealSub = UIKit.Text({
	Text = "NEW AURA UNLOCKED!",
	Font = UIKit.Fonts.Body,
	TextColor3 = P.Green,
	Position = UDim2.fromOffset(20, 370),
	Size = UDim2.new(1, -40, 0, 28),
	MaxTextSize = 20,
	ZIndex = 54,
	Parent = revealCard,
})

local revealEquipItem: any = nil
local revealEquipBtn = UIKit.Button({
	Text = "✨ EQUIP NOW",
	AnchorPoint = Vector2.new(0, 1),
	Position = UDim2.new(0, 26, 1, -22),
	Size = UDim2.fromOffset(220, 62),
	Colors = { P.Green, P.GreenDeep },
	TextSize = 24,
	Radius = 18,
	ZIndex = 56,
	OnClick = function()
		if revealEquipItem then
			Remotes.EquipItem:InvokeServer(revealEquipItem.Category, revealEquipItem.Id)
		end
		revealOverlay.Visible = false
		isRolling = false
	end,
	Parent = revealCard,
})
UIKit.Button({
	Text = "AWESOME!",
	AnchorPoint = Vector2.new(1, 1),
	Position = UDim2.new(1, -26, 1, -22),
	Size = UDim2.fromOffset(192, 62),
	Colors = { P.Gold, P.GoldDeep },
	TextSize = 24,
	Radius = 18,
	ZIndex = 56,
	OnClick = function()
		revealOverlay.Visible = false
		isRolling = false
	end,
	Parent = revealCard,
})

-- Dramatic shake animation before popping open the winning 3D item
local crateShakeIcon = UIKit.Text({
	Text = "🏮",
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.fromScale(0.5, 0.5),
	Size = UDim2.fromOffset(180, 180),
	StrokeColor = false,
	Visible = false,
	ZIndex = 58,
	Parent = revealOverlay,
})

local function playRevealSequence(result: any)
	local item = result and CosmeticsData.ById[result.ItemId]
	if not item then
		isRolling = false
		return
	end
	local crate = CosmeticsData.CrateById[result.CrateId or "lantern"]
	local rar = CosmeticsData.Rarities[item.Rarity] or CosmeticsData.Rarities.Common

	isRolling = true
	revealOverlay.Visible = true
	revealCard.Visible = false
	revealRays.Visible = false
	crateShakeIcon.Visible = true
	crateShakeIcon.Text = crate and crate.Icon or "✨"

	-- Accelerating crate wobble anticipation!
	for step = 1, 9 do
		local rot = (step % 2 == 0) and (10 + step * 2.2) or -(10 + step * 2.2)
		UIKit.Tween(crateShakeIcon, 0.08, { Rotation = rot })
		UIKit.Punch(crateShakeIcon, 0.1 + step * 0.025)
		UIKit.PlaySound(Config.Sounds.Countdown, 0.45, 0.9 + step * 0.08)
		task.wait(0.095)
	end

	crateShakeIcon.Visible = false
	crateShakeIcon.Rotation = 0

	-- Burst reveal!
	for _, r in ipairs(revealRays:GetChildren()) do
		if r:IsA("Frame") then
			r.BackgroundColor3 = rar.Color
		end
	end
	local cardStroke = revealCard:FindFirstChildOfClass("UIStroke")
	if cardStroke then
		cardStroke.Color = rar.Color
	end
	local vpStroke = revealVpHolder:FindFirstChildOfClass("UIStroke")
	if vpStroke then
		vpStroke.Color = rar.Color
	end

	revealBadge.Text = "★ " .. rar.Display .. " " .. string.upper(item.Category) .. " ★"
	revealBadge.TextColor3 = rar.Color
	revealName.Text = item.Name
	if result.IsNew then
		revealSub.Text = "✨ BRAND NEW UNLOCK!"
		revealSub.TextColor3 = P.Green
	else
		revealSub.Text = string.format("DUPLICATE REFUND: +%s COINS 🪙", UIKit.Format(result.Refund or 0))
		revealSub.TextColor3 = P.Gold
	end

	revealEquipItem = item
	revealEquipBtn.Instance.Visible = true
	build3DPreview(revealVp, item)

	revealRays.Visible = true
	revealCard.Visible = true
	UIKit.Pop(revealCard, 0.45, 1, 0.42)
	UIKit.PlaySound(Config.Sounds.Go, 0.75, rar.Order >= 4 and 1.35 or 1.05)
end

-- Build the 3 Crate Cards in the Gacha modal
for idx, crate in ipairs(CosmeticsData.Crates) do
	local card = UIKit.Panel({
		Name = crate.Id,
		Size = UDim2.fromOffset(266, 480),
		Colors = { crate.Colors[1]:Lerp(C3(36, 26, 70), 0.55), C3(20, 14, 44) },
		StrokeColor = crate.Colors[1],
		Radius = 24,
		LayoutOrder = idx,
		ZIndex = 10,
		Parent = crateRow,
	})

	local vpFrame = UIKit.Create("Frame", {
		BackgroundColor3 = C3(14, 10, 30),
		Position = UDim2.fromOffset(18, 16),
		Size = UDim2.new(1, -36, 0, 168),
		ZIndex = 11,
		Parent = card,
	})
	UIKit.Corner(vpFrame, 18)
	UIKit.Stroke(vpFrame, crate.Colors[1], 2)
	local vp = UIKit.Create("ViewportFrame", {
		BackgroundTransparency = 1,
		Size = UDim2.fromScale(1, 1),
		ZIndex = 12,
		Parent = vpFrame,
	})
	build3DPreview(vp, { Category = "Crate", Colors = crate.Colors })

	UIKit.Text({
		Text = crate.Icon .. " " .. string.upper(crate.Name),
		Font = UIKit.Fonts.Title,
		TextColor3 = P.White,
		Position = UDim2.fromOffset(12, 194),
		Size = UDim2.new(1, -24, 0, 34),
		MaxTextSize = 24,
		ZIndex = 12,
		Parent = card,
	})

	-- Drop odds list
	local oddsHolder = UIKit.Create("Frame", {
		BackgroundColor3 = C3(16, 12, 36),
		BackgroundTransparency = 0.25,
		Position = UDim2.fromOffset(18, 236),
		Size = UDim2.new(1, -36, 0, 154),
		ZIndex = 11,
		Parent = card,
	})
	UIKit.Corner(oddsHolder, 14)
	UIKit.Padding(oddsHolder, 10, 8)
	UIKit.List(oddsHolder, true, 4, Enum.HorizontalAlignment.Center, Enum.VerticalAlignment.Top)

	for order, rarName in ipairs(CosmeticsData.RarityOrder) do
		local weight = crate.Weights[rarName] or 0
		if weight > 0 then
			local rar = CosmeticsData.Rarities[rarName]
			local line = UIKit.Create("Frame", {
				BackgroundTransparency = 1,
				Size = UDim2.new(1, 0, 0, 24),
				LayoutOrder = order,
				ZIndex = 12,
				Parent = oddsHolder,
			})
			UIKit.Text({
				Text = rar.Display,
				Font = UIKit.Fonts.Title,
				TextColor3 = rar.Color,
				TextXAlignment = Enum.TextXAlignment.Left,
				Size = UDim2.fromScale(0.65, 1),
				MaxTextSize = 15,
				StrokeThickness = 1.5,
				ZIndex = 12,
				Parent = line,
			})
			UIKit.Text({
				Text = string.format("%g%%", weight),
				Font = UIKit.Fonts.Body,
				TextColor3 = P.White,
				TextXAlignment = Enum.TextXAlignment.Right,
				Position = UDim2.fromScale(0.65, 0),
				Size = UDim2.fromScale(0.35, 1),
				MaxTextSize = 15,
				StrokeThickness = 1.5,
				ZIndex = 12,
				Parent = line,
			})
		end
	end

	local priceText = crate.Currency == "Robux"
		and string.format("R$ %d OPEN", crate.Price)
		or string.format("🪙 %s", UIKit.Format(crate.Price))

	local openBtn = UIKit.Button({
		Text = priceText,
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -16),
		Size = UDim2.new(1, -36, 0, 58),
		Colors = crate.Colors,
		TextSize = 24,
		Radius = 18,
		ZIndex = 12,
		OnClick = function()
			if isRolling then
				return
			end
			if crate.Currency == "Robux" then
				Remotes.BuyItem:FireServer("Product", crate.ProductKey)
				return
			end
			if (profile.Coins or 0) < crate.Price then
				UIKit.PlaySound(Config.Sounds.Stumble, 0.45, 1.2)
				openPanel("Shop")
				return
			end
			isRolling = true
			local ok, result = pcall(function()
				return Remotes.GachaRoll:InvokeServer(crate.Id)
			end)
			if ok and result and result.Ok then
				playRevealSequence(result)
			else
				isRolling = false
			end
		end,
		Parent = card,
	})
	UIKit.Shine(openBtn.Face, 2.0, 0.48)
end

-- Robux Dragon Crate reveal callback from Monetization.server.lua
Remotes.RaceEvent.OnClientEvent:Connect(function(msg)
	if type(msg) == "table" and msg.Kind == "CrateResult" and msg.Result then
		playRevealSequence(msg.Result)
	end
end)

------------------------------------------------------------------------
-- Sync & ClientBus panel triggers
------------------------------------------------------------------------
local function syncProfile(snap: any)
	if type(snap) ~= "table" then
		return
	end
	profile = snap
	refreshShopState()
	if activePanel == "Inventory" then
		rebuildWardrobeGrid()
	end
end

Remotes.DataUpdate.OnClientEvent:Connect(syncProfile)
task.spawn(function()
	local ok, snap = pcall(function()
		return Remotes.GetProfile:InvokeServer()
	end)
	if ok and snap then
		syncProfile(snap)
	end
end)

ClientBus.On("OpenPanel", function(panelName: string)
	if panelName == "Inventory" then
		rebuildWardrobeGrid()
	elseif panelName == "Shop" then
		refreshShopState()
	end
	openPanel(panelName)
end)
