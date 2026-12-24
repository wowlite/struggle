--[[
	HUDController.client.lua  (StarterPlayerScripts.HUDController)
	High-craft oriental-arcade HUD:
	  - Lobby HUD: match timer pill, active Server 2x Boost banner, animated coin
	    & wins counters, left 3D-lipped dock (Gacha / Shop / Wardrobe / 2x Boost)
	  - Race HUD: live 2.5D progress bar with racer pins, Top 3 strip, rank medal
	    with overtake punch, distance & timer, combo gauge, speed meter, speed-line
	    edge vignette, floating world-space score popups, glowing one-button ring
	  - Dramatic 3-2-1-GO! impact countdown
	  - Instant Revive modal with live countdown bar
	  - Spectate switcher bar
	  - Sunburst Race Results podium & animated coin breakdown
	  - Global server announcement banner
]]

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local StarterGui = game:GetService("StarterGui")
local UserInputService = game:GetService("UserInputService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Modules = ReplicatedStorage:WaitForChild("Modules")
local Config = require(Modules.Config)
local ClientBus = require(Modules.ClientBus)
local UIKit = require(Modules.UIKit)
local Remotes = ReplicatedStorage:WaitForChild("Remotes")

local LocalPlayer = Players.LocalPlayer
local PlayerGui = LocalPlayer:WaitForChild("PlayerGui")
local States = Config.States
local P = UIKit.Palette
local C3 = Color3.fromRGB

-- 인게임 HUD 전용 동양풍 팔레트 (먹색 반투명 + 얇은 고금색/한지색 테두리)
local H = {
	InkBg = C3(18, 17, 20),       -- 순수 먹색 반투명 배경 (보라/파랑 기운 제거)
	InkTrack = C3(12, 11, 14),    -- 진행률 트랙용 깊은 먹색
	BgAlpha = 0.34,               -- 반투명 0.3~0.4 범위
	SoftAlpha = 0.36,
	GoldBorder = C3(212, 176, 102),  -- 얇은 고금색 테두리
	HanjiBorder = C3(236, 228, 210), -- 얇은 한지(아이보리) 테두리
	Hanji = C3(246, 240, 226),       -- 한지색 본문 텍스트
	HanjiDim = C3(204, 194, 176),    -- 보조 한지색 텍스트
	Gold = C3(244, 206, 118),        -- 금빛 수치 텍스트
	GoldBright = C3(255, 228, 148),  -- 강조 금빛
	Vermilion = C3(218, 86, 72),     -- 절제된 단청 주홍
	Amber = C3(236, 162, 92),        -- 심화 구간용 따뜻한 호박색
	FontNum = Enum.Font.GothamBold,
	FontHero = Enum.Font.GothamBlack,
	FontBody = Enum.Font.GothamMedium,
}

local function createHudPanel(props: { [string]: any }): (Frame, UIStroke)
	local radius = props.Radius or 5
	local borderColor = props.BorderColor or H.GoldBorder
	local borderThickness = props.BorderThickness or 1.2
	local borderTransparency = props.BorderTransparency or 0.25
	local frame = UIKit.Create("Frame", {
		Name = props.Name or "HudPanel",
		BackgroundColor3 = props.BackgroundColor3 or H.InkBg,
		BackgroundTransparency = props.BackgroundTransparency or H.BgAlpha,
		BorderSizePixel = 0,
		AnchorPoint = props.AnchorPoint or Vector2.new(0, 0),
		Position = props.Position or UDim2.new(),
		Size = props.Size or UDim2.fromOffset(120, 36),
		LayoutOrder = props.LayoutOrder or 0,
		Visible = if props.Visible ~= nil then props.Visible else true,
		ZIndex = props.ZIndex or 10,
		Parent = props.Parent,
	})
	UIKit.Corner(frame, radius)
	local stroke = UIKit.Stroke(frame, borderColor, borderThickness, borderTransparency)
	return frame, stroke
end

local function setPlayerListVisible(visible: boolean)
	pcall(function()
		StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.PlayerList, visible)
	end)
end

local screen = UIKit.ScreenGui("WireRushHUD", 5, PlayerGui)
local root = UIKit.ScaledRoot(screen, 920)

------------------------------------------------------------------------
-- Local profile & match mirrors
------------------------------------------------------------------------
local profileCoins = 0
local profileWins = 0
local profileBestDistance = 0
local serverBoostUntil = 0
local phase = "Ready"
local themeName = "달빛 한옥 기와"
local latestStandings: { any } = {}
local lastRank = 0
local comboResetAt = 0
local currentCombo = 0
local comboPunchTween: any = nil
local runStartClock = 0
local standbyReadyAt = 0
local lastRunActionAt = 0

------------------------------------------------------------------------
-- 1. Speed-Lines Screen Edge Glow (during fast sprints / wire slings)
------------------------------------------------------------------------
local speedVignette = UIKit.Create("Frame", {
	Name = "SpeedVignette",
	BackgroundTransparency = 1,
	Size = UDim2.fromScale(1, 1),
	ZIndex = 0,
	Parent = root,
})
local edgeBars = {}
for sideIdx, side in ipairs({ -1, 1 }) do
	local edge = UIKit.Create("Frame", {
		BackgroundColor3 = C3(236, 224, 194),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		AnchorPoint = Vector2.new(side < 0 and 0 or 1, 0),
		Position = UDim2.fromScale(side < 0 and 0 or 1, 0),
		Size = UDim2.new(0.12, 0, 1, 0),
		Parent = speedVignette,
	})
	UIKit.Gradient(edge, { C3(236, 224, 194), H.GoldBorder }, side < 0 and 0 or 180, NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.35),
		NumberSequenceKeypoint.new(1, 1),
	}))
	edgeBars[sideIdx] = edge
end

------------------------------------------------------------------------
-- 2. Global Server Announcement Banner (Top)
------------------------------------------------------------------------
local announceQueue: { any } = {}
local announceBusy = false

local announceBanner = createHudPanel({
	Name = "AnnounceBanner",
	AnchorPoint = Vector2.new(0.5, 0),
	Position = UDim2.new(0.5, 0, 0, -64),
	Size = UDim2.fromOffset(400, 40),
	BackgroundTransparency = 0.32,
	BorderColor = H.GoldBorder,
	BorderThickness = 1.2,
	Radius = 5,
	ZIndex = 40,
	Visible = false,
	Parent = root,
})

local announceIcon = UIKit.Text({
	Text = "★",
	Position = UDim2.fromOffset(10, 0),
	Size = UDim2.new(0, 26, 1, 0),
	TextColor3 = H.Gold,
	MaxTextSize = 16,
	StrokeColor = false,
	ZIndex = 42,
	Parent = announceBanner,
})
local announceTitle = UIKit.Text({
	Text = "알림",
	Font = H.FontNum,
	TextColor3 = H.Gold,
	TextXAlignment = Enum.TextXAlignment.Left,
	Position = UDim2.fromOffset(38, 2),
	Size = UDim2.new(1, -50, 0, 19),
	MaxTextSize = 14,
	StrokeColor = H.InkTrack,
	StrokeThickness = 1.2,
	ZIndex = 42,
	Parent = announceBanner,
})
local announceBody = UIKit.Text({
	Text = "",
	Font = H.FontBody,
	TextColor3 = H.Hanji,
	TextXAlignment = Enum.TextXAlignment.Left,
	Position = UDim2.fromOffset(38, 20),
	Size = UDim2.new(1, -50, 0, 17),
	MaxTextSize = 12,
	StrokeColor = H.InkTrack,
	StrokeThickness = 1,
	ZIndex = 42,
	Parent = announceBanner,
})

local function pumpAnnouncements()
	if announceBusy or #announceQueue == 0 then
		return
	end
	announceBusy = true
	local item = table.remove(announceQueue, 1)
	announceIcon.Text = "★"
	announceTitle.Text = item.Title or "공지"
	announceTitle.TextColor3 = item.Color or H.Gold
	announceBody.Text = item.Body or ""
	local stroke = announceBanner:FindFirstChildOfClass("UIStroke")
	if stroke then
		stroke.Color = item.Color or H.GoldBorder
	end
	announceBanner.Visible = true
	announceBanner.Position = UDim2.new(0.5, 0, 0, -64)
	UIKit.PlaySound(Config.Sounds.Go, 0.35, 1.18)
	UIKit.Tween(announceBanner, 0.28, { Position = UDim2.new(0.5, 0, 0, 62) }, Enum.EasingStyle.Back)
	task.delay(2.0, function()
		local out = UIKit.Tween(announceBanner, 0.24, { Position = UDim2.new(0.5, 0, 0, -64) }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
		out.Completed:Wait()
		announceBanner.Visible = false
		announceBusy = false
		pumpAnnouncements()
	end)
end

Remotes.Announce.OnClientEvent:Connect(function(data)
	if type(data) ~= "table" then
		return
	end
	if type(data.ServerBoostUntil) == "number" then
		serverBoostUntil = data.ServerBoostUntil
	end
	table.insert(announceQueue, data)
	pumpAnnouncements()
end)

------------------------------------------------------------------------
-- 3. Top-Right Currencies (always visible in Lobby, compact during Race)
------------------------------------------------------------------------
local currencyBar = UIKit.Create("Frame", {
	Name = "CurrencyBar",
	BackgroundTransparency = 1,
	AnchorPoint = Vector2.new(1, 0),
	Position = UDim2.new(1, -22, 0, 18),
	Size = UDim2.fromOffset(390, 56),
	ZIndex = 10,
	Parent = root,
})
UIKit.List(currencyBar, false, 12, Enum.HorizontalAlignment.Right, Enum.VerticalAlignment.Center)

local winsPill = UIKit.Panel({
	Name = "WinsPill",
	Size = UDim2.fromOffset(146, 52),
	Colors = { P.PanelLight, P.Panel },
	StrokeColor = P.Line,
	Radius = 26,
	LayoutOrder = 1,
	ZIndex = 10,
	Parent = currencyBar,
})
UIKit.Text({
	Text = "★",
	Position = UDim2.fromOffset(12, 0),
	Size = UDim2.new(0, 34, 1, 0),
	TextColor3 = P.Gold,
	StrokeColor = false,
	ZIndex = 12,
	Parent = winsPill,
})
local winsLabel = UIKit.Text({
	Text = "0",
	Font = UIKit.Fonts.Title,
	TextColor3 = P.Gold,
	TextXAlignment = Enum.TextXAlignment.Right,
	Position = UDim2.fromOffset(44, 0),
	Size = UDim2.new(1, -58, 1, 0),
	MaxTextSize = 26,
	ZIndex = 12,
	Parent = winsPill,
})

local coinPill = UIKit.Panel({
	Name = "CoinPill",
	Size = UDim2.fromOffset(214, 52),
	Colors = { P.PanelLight, P.Panel },
	StrokeColor = P.Gold,
	Radius = 26,
	LayoutOrder = 2,
	ZIndex = 10,
	Parent = currencyBar,
})
local coinIcon = UIKit.CoinIcon(coinPill, 34, UDim2.new(0, 10, 0.5, 0), Vector2.new(0, 0.5))
coinIcon.ZIndex = 12
local coinLabel = UIKit.Text({
	Text = "0",
	Font = UIKit.Fonts.Title,
	TextColor3 = P.Gold,
	TextXAlignment = Enum.TextXAlignment.Right,
	Position = UDim2.fromOffset(48, 0),
	Size = UDim2.new(1, -94, 1, 0),
	MaxTextSize = 26,
	ZIndex = 12,
	Parent = coinPill,
})
UIKit.Button({
	Name = "AddCoins",
	Text = "+",
	Font = UIKit.Fonts.Black,
	Size = UDim2.fromOffset(36, 38),
	Position = UDim2.new(1, -8, 0.5, 0),
	AnchorPoint = Vector2.new(1, 0.5),
	Colors = { P.Green, P.GreenDeep },
	Radius = 19,
	LipDepth = 4,
	TextSize = 24,
	ZIndex = 13,
	OnClick = function()
		ClientBus.Fire("OpenPanel", "Shop")
	end,
	Parent = coinPill,
})

------------------------------------------------------------------------
-- 4. Lobby HUD (Top Status + Bottom-Left Dock avoiding chat overlap)
------------------------------------------------------------------------
local lobbyGroup = UIKit.Create("Frame", {
	Name = "LobbyHUD",
	BackgroundTransparency = 1,
	Size = UDim2.fromScale(1, 1),
	ZIndex = 6,
	Parent = root,
})

local resultsOverlayRef: Frame? = nil

local function requestStart()
	local now = os.clock()
	if now - lastRunActionAt < 0.3 then
		return
	end
	lastRunActionAt = now
	UIKit.PlaySound(Config.Sounds.Click, 0.5, 1.15)
	Remotes.RunAction:FireServer("Start")
end

local function requestRetry()
	local now = os.clock()
	if now - lastRunActionAt < 0.3 then
		return
	end
	lastRunActionAt = now
	if resultsOverlayRef then
		resultsOverlayRef.Visible = false
	end
	UIKit.PlaySound(Config.Sounds.Click, 0.5, 1.2)
	Remotes.RunAction:FireServer("Retry")
end

local function requestLobby()
	local now = os.clock()
	if now - lastRunActionAt < 0.3 then
		return
	end
	lastRunActionAt = now
	if resultsOverlayRef then
		resultsOverlayRef.Visible = false
	end
	standbyReadyAt = now + 0.35
	UIKit.PlaySound(Config.Sounds.Click, 0.45, 0.95)
	Remotes.RunAction:FireServer("Lobby")
end

local lobbyBanner = UIKit.Panel({
	Name = "LobbyStatus",
	AnchorPoint = Vector2.new(0.5, 0),
	Position = UDim2.new(0.5, 0, 0, 14),
	Size = UDim2.fromOffset(420, 60),
	Colors = { P.PanelLight, P.Panel },
	StrokeColor = P.Gold,
	Radius = 16,
	Ornaments = false,
	ZIndex = 8,
	Parent = lobbyGroup,
})
UIKit.Text({
	Text = "고군분투 와이어",
	Font = UIKit.Fonts.Title,
	TextColor3 = P.White,
	Position = UDim2.fromOffset(16, 6),
	Size = UDim2.new(1, -32, 0, 28),
	MaxTextSize = 23,
	ZIndex = 10,
	Parent = lobbyBanner,
})
local lobbySubText = UIKit.Text({
	Text = "한옥 마당 로비 • 최고 기록: 0m",
	Font = UIKit.Fonts.Body,
	TextColor3 = P.Gold,
	Position = UDim2.fromOffset(16, 34),
	Size = UDim2.new(1, -32, 0, 20),
	MaxTextSize = 14,
	StrokeThickness = 1.5,
	ZIndex = 10,
	Parent = lobbyBanner,
})

-- Active Server 2x Boost badge (로비에서만 표시해 인게임 상단 바 겹침 방지)
local boostPill = UIKit.Panel({
	Name = "BoostPill",
	AnchorPoint = Vector2.new(0.5, 0),
	Position = UDim2.new(0.5, 0, 0, 82),
	Size = UDim2.fromOffset(290, 32),
	Colors = { P.Red, P.RedDeep },
	StrokeColor = P.Gold,
	Radius = 16,
	Visible = false,
	ZIndex = 8,
	Parent = root,
})
local boostPillText = UIKit.Text({
	Text = "★ 서버 엽전 2배 • 09:59",
	Font = UIKit.Fonts.Title,
	TextColor3 = P.Gold,
	MaxTextSize = 15,
	ZIndex = 10,
	Parent = boostPill,
})

-- Bottom-Left Menu Dock (채팅창 겹침 완전 회피 + 깨지지 않는 기호 사용)
local dock = UIKit.Create("Frame", {
	Name = "LeftDock",
	BackgroundTransparency = 1,
	AnchorPoint = Vector2.new(0, 1),
	Position = UDim2.new(0, 18, 1, -20),
	Size = UDim2.fromOffset(156, 266),
	ZIndex = 10,
	Parent = lobbyGroup,
})
UIKit.List(dock, true, 8, Enum.HorizontalAlignment.Left, Enum.VerticalAlignment.Bottom)

local dockDefs = {
	{ Name = "Gacha", Icon = "★", Text = "뽑기", Colors = { P.Red, P.RedDeep }, Shine = false, Click = function() ClientBus.Fire("OpenPanel", "Gacha") end },
	{ Name = "Shop", Icon = "◆", Text = "상점", Colors = { P.Gold, P.GoldDeep }, Shine = false, Click = function() ClientBus.Fire("OpenPanel", "Shop") end },
	{ Name = "Wardrobe", Icon = "●", Text = "스킨", Colors = { P.Cyan, P.CyanDeep }, Shine = false, Click = function() ClientBus.Fire("OpenPanel", "Inventory") end },
	{ Name = "Ranking", Icon = "▲", Text = "랭킹", Colors = { C3(255, 194, 56), C3(186, 118, 22) }, Shine = false, Click = function() ClientBus.Fire("OpenPanel", "Leaderboard") end },
	{ Name = "Boost", Icon = "⚡", Text = "서버 2배", Colors = { P.Purple, P.PurpleDeep }, Shine = false, Click = function() Remotes.BuyItem:FireServer("Product", "ServerBoost") end },
}
for i, d in ipairs(dockDefs) do
	UIKit.Button({
		Name = d.Name,
		Icon = d.Icon,
		Text = d.Text,
		Size = UDim2.fromOffset(150, 46),
		Colors = d.Colors,
		TextSize = 18,
		IconSize = 20,
		LipDepth = 4,
		Radius = 14,
		LayoutOrder = i,
		ZIndex = 10,
		OnClick = d.Click,
		Parent = dock,
	})
end

-- 수동 시작 [▶ 게임 시작] 메인 버튼 + 하단 안내
local startBtn = UIKit.Button({
	Name = "StartGameBtn",
	Icon = "▶",
	Text = "게임 시작",
	AnchorPoint = Vector2.new(0.5, 1),
	Position = UDim2.new(0.5, 0, 1, -66),
	Size = UDim2.fromOffset(290, 62),
	Colors = { P.Green, P.GreenDeep },
	TextSize = 26,
	IconSize = 24,
	Radius = 20,
	ZIndex = 12,
	OnClick = requestStart,
	Parent = lobbyGroup,
})
UIKit.Shine(startBtn.Face, 1.8, 0.45)

local lobbyTip = UIKit.Panel({
	Name = "ControlsTip",
	AnchorPoint = Vector2.new(0.5, 1),
	Position = UDim2.new(0.5, 0, 1, -16),
	Size = UDim2.fromOffset(600, 38),
	Colors = { P.PanelLight, P.Panel },
	StrokeColor = P.Line,
	Radius = 16,
	ZIndex = 8,
	Parent = lobbyGroup,
})
UIKit.Text({
	Text = "한옥 마당 로비 • 출발 포탈을 밟거나 [게임 시작]을 눌러 달리세요!",
	Font = UIKit.Fonts.Body,
	TextColor3 = P.Text,
	MaxTextSize = 14,
	StrokeThickness = 1.5,
	ZIndex = 10,
	Parent = lobbyTip,
})

-- [1등 고스트 표시 켜기/끄기] 로비 토글 버튼
local ghostEnabled = ClientBus.State.ShowGhost ~= false
local ghostToggleBtn = UIKit.Button({
	Name = "GhostToggleBtn",
	Icon = ghostEnabled and "◉" or "○",
	Text = ghostEnabled and "1등 고스트: 켜짐" or "1등 고스트: 꺼짐",
	AnchorPoint = Vector2.new(1, 1),
	Position = UDim2.new(1, -20, 1, -20),
	Size = UDim2.fromOffset(196, 46),
	Colors = ghostEnabled and { P.Cyan, P.CyanDeep } or { C3(82, 88, 106), C3(48, 52, 66) },
	TextSize = 16,
	IconSize = 18,
	LipDepth = 4,
	Radius = 14,
	ZIndex = 10,
	Parent = lobbyGroup,
})

local function setGhostEnabled(enabled: boolean, notifyServer: boolean?)
	ghostEnabled = enabled == true
	ClientBus.State.ShowGhost = ghostEnabled
	ghostToggleBtn.SetText(ghostEnabled and "1등 고스트: 켜짐" or "1등 고스트: 꺼짐")
	if ghostToggleBtn.Icon then
		ghostToggleBtn.Icon.Text = ghostEnabled and "◉" or "○"
	end
	ghostToggleBtn.SetColors(ghostEnabled and { P.Cyan, P.CyanDeep } or { C3(82, 88, 106), C3(48, 52, 66) })
	ClientBus.Fire("GhostToggleChanged", ghostEnabled)
	if notifyServer then
		Remotes.GhostEvent:FireServer("SetEnabled", ghostEnabled)
	end
end

ghostToggleBtn.Instance.Activated:Connect(function()
	setGhostEnabled(not ghostEnabled, true)
end)

------------------------------------------------------------------------
-- 5. Race HUD (Plaque Progress Bar, Rank Medal, Top 3, Combo, Speed, Action Ring)
------------------------------------------------------------------------
local raceGroup = UIKit.Create("Frame", {
	Name = "RaceHUD",
	BackgroundTransparency = 1,
	Size = UDim2.fromScale(1, 1),
	Visible = false,
	ZIndex = 8,
	Parent = root,
})

-- Top Center Slim Race Bar (먹색 반투명 + 얇은 금색 테두리 + 직선 진행률 바)
local topRacePanel = createHudPanel({
	Name = "RaceBar",
	AnchorPoint = Vector2.new(0.5, 0),
	Position = UDim2.new(0.5, 0, 0, 12),
	Size = UDim2.fromOffset(510, 46),
	BackgroundTransparency = H.BgAlpha,
	BorderColor = H.GoldBorder,
	BorderThickness = 1.2,
	Radius = 5,
	ZIndex = 10,
	Parent = raceGroup,
})

-- 순위 배지는 상단 시야 정리 차 숨김 처리 (참조 유지)
local rankBadge = UIKit.Panel({
	Name = "RankBadge",
	AnchorPoint = Vector2.new(0, 0.5),
	Position = UDim2.new(0, 12, 0.5, 0),
	Size = UDim2.fromOffset(64, 30),
	Colors = UIKit.RankColor(1),
	StrokeColor = P.Ink,
	Radius = 10,
	Visible = false,
	ZIndex = 12,
	Parent = topRacePanel,
})
local rankGrad = rankBadge:FindFirstChildOfClass("UIGradient")
local rankLabel = UIKit.Text({
	Text = "1위",
	Font = H.FontNum,
	TextColor3 = H.Hanji,
	MaxTextSize = 18,
	ZIndex = 14,
	Parent = rankBadge,
})

-- Left: 거리 / 점수
local leftStatsBox = UIKit.Create("Frame", {
	BackgroundTransparency = 1,
	AnchorPoint = Vector2.new(0, 0.5),
	Position = UDim2.new(0, 14, 0.5, 0),
	Size = UDim2.fromOffset(116, 36),
	ZIndex = 12,
	Parent = topRacePanel,
})
local distLabel = UIKit.Text({
	Text = "0m",
	Font = H.FontNum,
	TextColor3 = H.Gold,
	TextXAlignment = Enum.TextXAlignment.Left,
	Position = UDim2.fromOffset(0, 0),
	Size = UDim2.new(1, 0, 0, 19),
	MaxTextSize = 17,
	StrokeColor = H.InkTrack,
	StrokeThickness = 1.2,
	ZIndex = 14,
	Parent = leftStatsBox,
})
local scoreLabel = UIKit.Text({
	Text = "점수 0",
	Font = H.FontBody,
	TextColor3 = H.HanjiDim,
	TextXAlignment = Enum.TextXAlignment.Left,
	Position = UDim2.fromOffset(0, 19),
	Size = UDim2.new(1, 0, 0, 16),
	MaxTextSize = 12,
	StrokeColor = H.InkTrack,
	StrokeThickness = 1,
	ZIndex = 14,
	Parent = leftStatsBox,
})

-- Right: 경과 시간 스톱워치
local timerBox = UIKit.Create("Frame", {
	BackgroundTransparency = 1,
	AnchorPoint = Vector2.new(1, 0.5),
	Position = UDim2.new(1, -14, 0.5, 0),
	Size = UDim2.fromOffset(74, 30),
	ZIndex = 12,
	Parent = topRacePanel,
})
local timerLabel = UIKit.Text({
	Text = "00:00",
	Font = H.FontNum,
	TextColor3 = H.Hanji,
	TextXAlignment = Enum.TextXAlignment.Right,
	Position = UDim2.fromOffset(0, 0),
	Size = UDim2.fromScale(1, 1),
	MaxTextSize = 16,
	StrokeColor = H.InkTrack,
	StrokeThickness = 1.2,
	ZIndex = 14,
	Parent = timerBox,
})

-- Center: 직선형 얇은 진행률 바 (6px) + 30% 눈금 + % 표시
local railHolder = UIKit.Create("Frame", {
	Name = "TrackRail",
	BackgroundColor3 = H.InkTrack,
	BackgroundTransparency = 0.25,
	BorderSizePixel = 0,
	AnchorPoint = Vector2.new(0, 0.5),
	Position = UDim2.new(0, 138, 0.5, 7),
	Size = UDim2.new(1, -236, 0, 6),
	ZIndex = 12,
	Parent = topRacePanel,
})
UIKit.Corner(railHolder, 1)
UIKit.Stroke(railHolder, H.HanjiBorder, 1, 0.55)

local railFill = UIKit.Create("Frame", {
	BackgroundColor3 = Color3.new(1, 1, 1),
	BorderSizePixel = 0,
	Size = UDim2.fromScale(0, 1),
	ZIndex = 13,
	Parent = railHolder,
})
UIKit.Corner(railFill, 1)
UIKit.Gradient(railFill, { C3(198, 152, 72), H.GoldBright }, 0)

UIKit.Create("Frame", {
	Name = "PhaseTick",
	BackgroundColor3 = H.HanjiBorder,
	BackgroundTransparency = 0.15,
	BorderSizePixel = 0,
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.fromScale(Config.Track.GuidePhaseEnd or 0.30, 0.5),
	Size = UDim2.fromOffset(2, 10),
	ZIndex = 15,
	Parent = railHolder,
})

local themeTag = UIKit.Text({
	Text = "달빛 한옥 기와",
	Font = H.FontBody,
	TextColor3 = H.HanjiDim,
	TextXAlignment = Enum.TextXAlignment.Left,
	Position = UDim2.fromOffset(138, 4),
	Size = UDim2.fromOffset(110, 16),
	MaxTextSize = 11,
	StrokeColor = H.InkTrack,
	StrokeThickness = 1,
	Visible = false,
	ZIndex = 13,
	Parent = topRacePanel,
})
local phaseTag = UIKit.Text({
	Text = "가이드 구간",
	Font = H.FontBody,
	TextColor3 = H.HanjiDim,
	TextXAlignment = Enum.TextXAlignment.Left,
	Position = UDim2.fromOffset(138, 5),
	Size = UDim2.fromOffset(140, 16),
	MaxTextSize = 11,
	StrokeColor = H.InkTrack,
	StrokeThickness = 1,
	ZIndex = 13,
	Parent = topRacePanel,
})
local progressPctLabel = UIKit.Text({
	Text = "0%",
	Font = H.FontNum,
	TextColor3 = H.Gold,
	TextXAlignment = Enum.TextXAlignment.Right,
	AnchorPoint = Vector2.new(1, 0),
	Position = UDim2.new(1, -98, 0, 5),
	Size = UDim2.fromOffset(54, 16),
	MaxTextSize = 12,
	StrokeColor = H.InkTrack,
	StrokeThickness = 1,
	ZIndex = 14,
	Parent = topRacePanel,
})

local pinsFolder = UIKit.Create("Frame", {
	Name = "Pins",
	BackgroundTransparency = 1,
	Size = UDim2.fromScale(1, 1),
	ZIndex = 16,
	Parent = railHolder,
})
local racerPins: { [number]: Frame } = {}

-- Top 3 Strip 숨김 처리 (인게임 상단 시야 방해 제거)
local top3Bar = UIKit.Create("Frame", {
	Name = "Top3Bar",
	BackgroundTransparency = 1,
	AnchorPoint = Vector2.new(0.5, 0),
	Position = UDim2.new(0.5, 0, 0, 62),
	Size = UDim2.fromOffset(640, 30),
	Visible = false,
	ZIndex = 10,
	Parent = raceGroup,
})
UIKit.List(top3Bar, false, 10)
local top3Slots = {}
local MEDALS = { "1위", "2위", "3위" }
for i = 1, 3 do
	local slot = createHudPanel({
		Name = "Slot" .. i,
		Size = UDim2.fromOffset(200, 26),
		BackgroundColor3 = H.InkBg,
		BackgroundTransparency = H.BgAlpha,
		BorderColor = H.GoldBorder,
		BorderThickness = 1,
		Radius = 4,
		LayoutOrder = i,
		Visible = false,
		ZIndex = 10,
		Parent = top3Bar,
	})
	local txt = UIKit.Text({
		Text = "",
		Font = H.FontBody,
		TextColor3 = H.Hanji,
		MaxTextSize = 13,
		StrokeColor = H.InkTrack,
		StrokeThickness = 1,
		ZIndex = 12,
		Parent = slot,
	})
	top3Slots[i] = { Frame = slot, Label = txt }
end

-- Race Coins (우측 상단 먹색 반투명 + 얇은 금테)
local raceCoinBox = createHudPanel({
	Name = "RaceCoins",
	AnchorPoint = Vector2.new(1, 0),
	Position = UDim2.new(1, -18, 0, 12),
	Size = UDim2.fromOffset(114, 34),
	BackgroundTransparency = H.BgAlpha,
	BorderColor = H.GoldBorder,
	BorderThickness = 1.2,
	Radius = 5,
	ZIndex = 12,
	Parent = raceGroup,
})
local rcIcon = UIKit.CoinIcon(raceCoinBox, 20, UDim2.new(0, 8, 0.5, 0), Vector2.new(0, 0.5))
rcIcon.ZIndex = 14
local raceCoinLabel = UIKit.Text({
	Text = "+0",
	Font = H.FontNum,
	TextColor3 = H.Gold,
	TextXAlignment = Enum.TextXAlignment.Right,
	Position = UDim2.fromOffset(32, 0),
	Size = UDim2.new(1, -42, 1, 0),
	MaxTextSize = 18,
	StrokeColor = H.InkTrack,
	StrokeThickness = 1.2,
	ZIndex = 14,
	Parent = raceCoinBox,
})

-- Right-Top Minimal Combo Counter (숫자만 크고 시원하게 강조, 장식/게이지 바 제거)
local comboBox = UIKit.Create("Frame", {
	Name = "ComboBox",
	BackgroundTransparency = 1,
	AnchorPoint = Vector2.new(1, 0),
	Position = UDim2.new(1, -22, 0, 56),
	Size = UDim2.fromOffset(220, 74),
	Visible = false,
	ZIndex = 14,
	Parent = raceGroup,
})
local comboNumber = UIKit.Text({
	Text = "x10",
	Font = H.FontHero,
	TextColor3 = H.Gold,
	TextXAlignment = Enum.TextXAlignment.Right,
	TextYAlignment = Enum.TextYAlignment.Center,
	Position = UDim2.fromOffset(0, 0),
	Size = UDim2.fromScale(1, 1),
	MaxTextSize = 64,
	StrokeColor = C3(14, 12, 16),
	StrokeThickness = 3.5,
	ZIndex = 15,
	Parent = comboBox,
})

-- Bottom-Left Compact Air-Chain Tag + Minimal Speedometer
local chainPill = createHudPanel({
	Name = "ChainPill",
	AnchorPoint = Vector2.new(0, 1),
	Position = UDim2.new(0, 18, 1, -52),
	Size = UDim2.fromOffset(96, 22),
	BackgroundTransparency = H.SoftAlpha,
	BorderColor = H.GoldBorder,
	BorderThickness = 1.2,
	Radius = 4,
	Visible = false,
	ZIndex = 13,
	Parent = raceGroup,
})
local chainPillText = UIKit.Text({
	Text = "연쇄 x2",
	Font = H.FontNum,
	TextColor3 = H.Gold,
	MaxTextSize = 12,
	StrokeColor = H.InkTrack,
	StrokeThickness = 1,
	ZIndex = 15,
	Parent = chainPill,
})

local speedBox = createHudPanel({
	Name = "SpeedBox",
	AnchorPoint = Vector2.new(0, 1),
	Position = UDim2.new(0, 18, 1, -16),
	Size = UDim2.fromOffset(102, 30),
	BackgroundTransparency = H.SoftAlpha,
	BorderColor = H.HanjiBorder,
	BorderThickness = 1.2,
	BorderTransparency = 0.35,
	Radius = 4,
	ZIndex = 12,
	Parent = raceGroup,
})
local speedText = UIKit.Text({
	Text = "44 km/h",
	Font = H.FontNum,
	TextColor3 = H.Hanji,
	TextXAlignment = Enum.TextXAlignment.Center,
	Position = UDim2.fromOffset(6, 0),
	Size = UDim2.new(1, -12, 1, 0),
	MaxTextSize = 14,
	StrokeColor = H.InkTrack,
	StrokeThickness = 1,
	ZIndex = 14,
	Parent = speedBox,
})

-- PC 전용 반투명 조작 안내 (속도계 우측, 출발 5초 후 자동 페이드 아웃)
local HINT_BG_ALPHA = H.SoftAlpha
local HINT_STROKE_ALPHA = 0.35
local HINT_TEXT_ALPHA = 0.08
local HINT_TEXT_STROKE_ALPHA = 0.35
local HINT_VISIBLE_DURATION = 5.0
local HINT_FADE_DURATION = 1.0
local hintFadeStartClock = 0
local hintHiddenForRun = false

local pcControlsHint, pcControlsHintStroke = createHudPanel({
	Name = "PCControlsHint",
	AnchorPoint = Vector2.new(0, 1),
	Position = UDim2.new(0, 128, 1, -16),
	Size = UDim2.fromOffset(332, 30),
	BackgroundTransparency = HINT_BG_ALPHA,
	BorderColor = H.HanjiBorder,
	BorderThickness = 1.2,
	BorderTransparency = HINT_STROKE_ALPHA,
	Radius = 4,
	ZIndex = 13,
	Parent = raceGroup,
})
local pcControlsHintText = UIKit.Text({
	Text = "[Space] 점프  [좌클릭/Shift] 와이어  [R] 재시작",
	Font = H.FontBody,
	TextColor3 = H.Hanji,
	TextTransparency = HINT_TEXT_ALPHA,
	Position = UDim2.fromOffset(10, 0),
	Size = UDim2.new(1, -20, 1, 0),
	MaxTextSize = 13,
	StrokeColor = H.InkTrack,
	StrokeThickness = 1,
	ZIndex = 14,
	Parent = pcControlsHint,
})
local pcControlsHintTextStroke = pcControlsHintText:FindFirstChildOfClass("UIStroke")
if pcControlsHintTextStroke then
	pcControlsHintTextStroke.Transparency = HINT_TEXT_STROKE_ALPHA
end

local function isMobileTouchDevice(): boolean
	return UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled
end

local function resetControlsHintForRun(startTimerNow: boolean)
	hintHiddenForRun = false
	hintFadeStartClock = startTimerNow and os.clock() or 0
	pcControlsHint.BackgroundTransparency = HINT_BG_ALPHA
	pcControlsHintStroke.Transparency = HINT_STROKE_ALPHA
	pcControlsHintText.TextTransparency = HINT_TEXT_ALPHA
	if pcControlsHintTextStroke then
		pcControlsHintTextStroke.Transparency = HINT_TEXT_STROKE_ALPHA
	end
	pcControlsHint.Visible = not isMobileTouchDevice()
end

-- Bottom-Right One-Button Medallion (모바일/태블릿 터치 전용 — PC에서는 숨김)
local actionBtn = UIKit.Create("TextButton", {
	Name = "ActionRing",
	Text = "",
	AutoButtonColor = false,
	BackgroundColor3 = Color3.new(1, 1, 1),
	AnchorPoint = Vector2.new(1, 1),
	Position = UDim2.new(1, -30, 1, -28),
	Size = UDim2.fromOffset(128, 128),
	Visible = isMobileTouchDevice(),
	Active = isMobileTouchDevice(),
	ZIndex = 15,
	Parent = raceGroup,
})
UIKit.Round(actionBtn)
local actionGrad = UIKit.Gradient(actionBtn, { H.Gold, C3(154, 110, 38) }, 90)
local actionStroke = UIKit.Stroke(actionBtn, H.InkTrack, 3.5)

-- Rotating ornate diamond ring framing the action medallion
local actionHalo = UIKit.Create("Frame", {
	Name = "ActionHalo",
	BackgroundTransparency = 1,
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.fromScale(0.5, 0.5),
	Size = UDim2.fromScale(1.12, 1.12),
	ZIndex = 14,
	Parent = actionBtn,
})
for i = 1, 4 do
	local pip = UIKit.Create("Frame", {
		BackgroundColor3 = H.Gold,
		BorderSizePixel = 0,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(
			0.5 + math.cos((i - 1) * math.pi / 2) * 0.5,
			0.5 + math.sin((i - 1) * math.pi / 2) * 0.5
		),
		Size = UDim2.fromOffset(10, 10),
		Rotation = 45,
		ZIndex = 14,
		Parent = actionHalo,
	})
	UIKit.Stroke(pip, H.InkTrack, 2)
end

local actionInnerRing = UIKit.Create("Frame", {
	BackgroundTransparency = 1,
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.fromScale(0.5, 0.5),
	Size = UDim2.fromScale(0.84, 0.84),
	ZIndex = 16,
	Parent = actionBtn,
})
UIKit.Round(actionInnerRing)
UIKit.Stroke(actionInnerRing, H.Hanji, 2, 0.35)

local actionIcon = UIKit.Text({
	Text = "▲",
	Position = UDim2.fromOffset(0, 14),
	Size = UDim2.new(1, 0, 0, 44),
	StrokeColor = false,
	ZIndex = 17,
	Parent = actionBtn,
})
local actionLabel = UIKit.Text({
	Text = "점프",
	Font = H.FontHero,
	TextColor3 = H.Hanji,
	Position = UDim2.fromOffset(8, 62),
	Size = UDim2.new(1, -16, 0, 30),
	MaxTextSize = 20,
	StrokeColor = H.InkTrack,
	ZIndex = 17,
	Parent = actionBtn,
})
local actionHint = UIKit.Text({
	Text = "Space / 좌클릭",
	Font = H.FontBody,
	TextColor3 = H.Hanji,
	Position = UDim2.fromOffset(8, 94),
	Size = UDim2.new(1, -16, 0, 18),
	MaxTextSize = 12,
	StrokeColor = H.InkTrack,
	StrokeThickness = 1.5,
	ZIndex = 17,
	Parent = actionBtn,
})

actionBtn.MouseButton1Down:Connect(function()
	UIKit.Tween(UIKit.GetScale(actionBtn), 0.06, { Scale = 0.9 })
	ClientBus.Fire("TouchAction", true)
end)
actionBtn.MouseButton1Up:Connect(function()
	UIKit.Tween(UIKit.GetScale(actionBtn), 0.14, { Scale = 1 }, Enum.EasingStyle.Back)
	ClientBus.Fire("TouchAction", false)
end)
actionBtn.MouseLeave:Connect(function()
	UIKit.Tween(UIKit.GetScale(actionBtn), 0.14, { Scale = 1 })
end)

local function updateDeviceTouchUI()
	local showTouch = isMobileTouchDevice()
	actionBtn.Visible = showTouch
	actionBtn.Active = showTouch
	pcControlsHint.Visible = (not showTouch) and (not hintHiddenForRun)
end
updateDeviceTouchUI()
pcall(function()
	UserInputService:GetPropertyChangedSignal("TouchEnabled"):Connect(updateDeviceTouchUI)
	UserInputService:GetPropertyChangedSignal("KeyboardEnabled"):Connect(updateDeviceTouchUI)
end)
UserInputService.LastInputTypeChanged:Connect(updateDeviceTouchUI)

------------------------------------------------------------------------
-- 6. Floating World-Space Popups (+1 Coin, COMBO +5!, BOOST!)
------------------------------------------------------------------------
local popupsFolder = UIKit.Create("Frame", {
	Name = "Popups",
	BackgroundTransparency = 1,
	Size = UDim2.fromScale(1, 1),
	ZIndex = 22,
	Parent = root,
})

local function spawnWorldPopup(worldPos: Vector3, text: string, color: Color3, size: number?)
	local camera = workspace.CurrentCamera
	if not camera then
		return
	end
	local screenPt, onScreen = camera:WorldToViewportPoint(worldPos)
	if not onScreen then
		return
	end
	local vp = camera.ViewportSize
	local normX = screenPt.X / math.max(vp.X, 1)
	local normY = screenPt.Y / math.max(vp.Y, 1)

	local jitterX = (math.random() - 0.5) * 0.024
	local pop = UIKit.Text({
		Text = text,
		Font = UIKit.Fonts.Title,
		TextColor3 = color,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(normX + jitterX, normY),
		Rotation = math.random(-6, 6),
		Size = UDim2.fromOffset(220, size or 42),
		MaxTextSize = size or 34,
		StrokeThickness = 3,
		ZIndex = 24,
		Parent = popupsFolder,
	})
	UIKit.Pop(pop, 0.32, 1.18, 0.18)
	task.delay(0.18, function()
		if pop.Parent then
			UIKit.Tween(UIKit.GetScale(pop), 0.14, { Scale = 1 }, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
		end
	end)
	local tw = UIKit.Tween(pop, 0.72, {
		Position = UDim2.fromScale(normX + jitterX * 1.4, normY - 0.095),
		TextTransparency = 1,
	}, Enum.EasingStyle.Quart, Enum.EasingDirection.Out)
	local st = pop:FindFirstChildOfClass("UIStroke")
	if st then
		UIKit.Tween(st, 0.72, { Transparency = 1 })
	end
	tw.Completed:Connect(function()
		pop:Destroy()
	end)
end

ClientBus.On("CloseCall", function(worldPos: Vector3)
	spawnWorldPopup(worldPos + Vector3.new(0, 4.2, 0), "아슬아슬!!", H.GoldBright, 44)
	UIKit.PlaySound(Config.Sounds.Coin, 0.42, 1.44)
end)

ClientBus.On("CoinCollected", function(combo: number, worldPos: Vector3, kind: string?)
	currentCombo = combo
	comboResetAt = os.clock() + Config.Rewards.ComboWindow
	comboBox.Visible = combo >= 2
	comboNumber.Text = "x" .. tostring(combo)
	if combo >= 25 then
		comboNumber.TextColor3 = C3(244, 122, 92)
	elseif combo >= 10 then
		comboNumber.TextColor3 = H.GoldBright
	else
		comboNumber.TextColor3 = H.Hanji
	end
	if combo >= 2 then
		local s = UIKit.GetScale(comboBox)
		if comboPunchTween then
			comboPunchTween:Cancel()
		end
		s.Scale = (combo % 10 == 0) and 1.34 or 1.24
		comboPunchTween = UIKit.Tween(s, 0.22, { Scale = 1 }, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
	end
	if kind == "Bonus" then
		spawnWorldPopup(worldPos + Vector3.new(0, 2.5, 0), "은화 +5", C3(232, 236, 240), 38)
	elseif kind == "Boost" then
		spawnWorldPopup(worldPos + Vector3.new(0, 2.7, 0), "보석 +3", C3(244, 152, 128), 40)
	else
		spawnWorldPopup(worldPos + Vector3.new(0, 2, 0), "+1 엽전", H.Gold, 28)
	end
end)

ClientBus.On("WireMissed", function(_originAtt: any, missPos: Vector3)
	spawnWorldPopup(missPos + Vector3.new(0, 1.5, 0), "✗ 허공!", H.HanjiDim, 24)
end)

ClientBus.On("BoostRing", function(worldPos: Vector3)
	spawnWorldPopup(worldPos + Vector3.new(0, 3, 0), "바람 가속!", H.GoldBright, 44)
end)

ClientBus.On("SweetSpotReady", function()
	if actionBtn.Visible then
		UIKit.Punch(actionBtn, 0.16)
	end
end)

ClientBus.On("WireReleased", function(worldPos: Vector3, isPerfect: boolean?, chain: number?)
	local c = chain or 1
	if isPerfect then
		local text = c >= 3 and string.format("하늘 연쇄 x%d!!", c)
			or (c == 2 and "연속 도약!!" or "완벽한 도약!")
		spawnWorldPopup(worldPos + Vector3.new(0, 4.5, 0), text, c >= 2 and H.GoldBright or H.Hanji, c >= 2 and 46 or 40)
	elseif c >= 2 then
		spawnWorldPopup(worldPos + Vector3.new(0, 4, 0), string.format("공중 연쇄 x%d!", c), H.Gold, 34)
	end
end)

ClientBus.On("Stumbled", function(worldPos: Vector3)
	currentCombo = 0
	comboBox.Visible = false
	spawnWorldPopup(worldPos + Vector3.new(0, 4, 0), "충돌!", H.Vermilion, 42)
end)

Remotes.CoinCollect.OnClientEvent:Connect(function(_, totalRaceCoins: number, combo: number, bonus: number)
	raceCoinLabel.Text = "+" .. UIKit.Format(totalRaceCoins)
	UIKit.Punch(raceCoinBox, 0.14)
	if bonus and bonus > 0 then
		local char = LocalPlayer.Character
		local rootP = char and (char:FindFirstChild("HumanoidRootPart") :: BasePart?)
		if rootP then
			spawnWorldPopup(rootP.Position + Vector3.new(0, 5, 0), string.format("%d 콤보 +%d!", combo, bonus), H.GoldBright, 40)
		end
	end
end)

------------------------------------------------------------------------
-- 7. Dramatic 3-2-1-GO! Countdown Overlay
------------------------------------------------------------------------
local countdownLabel = UIKit.Text({
	Name = "CountdownText",
	Text = "",
	Font = UIKit.Fonts.Title,
	TextColor3 = P.Gold,
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.fromScale(0.5, 0.44),
	Size = UDim2.fromOffset(480, 170),
	MaxTextSize = 140,
	StrokeThickness = 6,
	Visible = false,
	ZIndex = 35,
	Parent = root,
})

local function flashCountdown(text: string, color: Color3, pitch: number)
	countdownLabel.Text = text
	countdownLabel.TextColor3 = color
	countdownLabel.TextTransparency = 0
	countdownLabel.Visible = true
	local st = countdownLabel:FindFirstChildOfClass("UIStroke")
	if st then
		st.Transparency = 0
	end
	local s = UIKit.GetScale(countdownLabel)
	s.Scale = 2.1
	UIKit.Tween(s, 0.35, { Scale = 1 }, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
	UIKit.PlaySound((text == "출발!!" or text == "완주 성공!!") and Config.Sounds.Go or Config.Sounds.Countdown, 0.65, pitch)
	task.delay(0.75, function()
		if countdownLabel.Text == text then
			UIKit.Tween(countdownLabel, 0.2, { TextTransparency = 1 })
			if st then
				UIKit.Tween(st, 0.2, { Transparency = 1 })
			end
			task.delay(0.22, function()
				if countdownLabel.Text == text then
					countdownLabel.Visible = false
				end
			end)
		end
	end)
end

------------------------------------------------------------------------
-- 8. Instant Revive Modal
------------------------------------------------------------------------
local reviveOverlay = UIKit.Create("Frame", {
	Name = "ReviveOverlay",
	BackgroundColor3 = C3(30, 6, 18),
	BackgroundTransparency = 0.45,
	Size = UDim2.fromScale(1, 1),
	Visible = false,
	ZIndex = 30,
	Parent = root,
})
local reviveCard = UIKit.Panel({
	Name = "ReviveCard",
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.fromScale(0.5, 0.5),
	Size = UDim2.fromOffset(470, 344),
	Colors = { C3(76, 26, 56), C3(32, 14, 34) },
	StrokeColor = P.Red,
	Radius = 26,
	ZIndex = 32,
	Parent = reviveOverlay,
})
UIKit.Text({
	Text = "💖",
	Position = UDim2.fromOffset(0, 18),
	Size = UDim2.new(1, 0, 0, 62),
	StrokeColor = false,
	ZIndex = 34,
	Parent = reviveCard,
})
UIKit.Text({
	Text = "지붕에서 추락했습니다!",
	Font = UIKit.Fonts.Title,
	TextColor3 = P.White,
	Position = UDim2.fromOffset(20, 82),
	Size = UDim2.new(1, -40, 0, 44),
	MaxTextSize = 34,
	ZIndex = 34,
	Parent = reviveCard,
})
UIKit.Text({
	Text = "7.0초 안에 기와지붕 위로 즉시 복귀!",
	Font = UIKit.Fonts.Body,
	TextColor3 = P.Gold,
	Position = UDim2.fromOffset(20, 128),
	Size = UDim2.new(1, -40, 0, 28),
	MaxTextSize = 19,
	ZIndex = 34,
	Parent = reviveCard,
})
local reviveBarBg = UIKit.Create("Frame", {
	BackgroundColor3 = C3(18, 10, 26),
	Position = UDim2.fromOffset(40, 166),
	Size = UDim2.new(1, -80, 0, 16),
	ZIndex = 34,
	Parent = reviveCard,
})
UIKit.Round(reviveBarBg)
UIKit.Stroke(reviveBarBg, P.Ink, 2)
local reviveBarFill = UIKit.Create("Frame", {
	BackgroundColor3 = Color3.new(1, 1, 1),
	Size = UDim2.fromScale(1, 1),
	ZIndex = 35,
	Parent = reviveBarBg,
})
UIKit.Round(reviveBarFill)
UIKit.Gradient(reviveBarFill, { P.Red, P.Gold }, 0)

local reviveBtn = UIKit.Button({
	Name = "ReviveNow",
	Icon = "💖",
	Text = "즉시 부활 • 25 R$",
	AnchorPoint = Vector2.new(0.5, 0),
	Position = UDim2.new(0.5, 0, 0, 200),
	Size = UDim2.fromOffset(340, 66),
	Colors = { P.Gold, P.GoldDeep },
	TextSize = 26,
	Radius = 20,
	ZIndex = 35,
	OnClick = function()
		Remotes.BuyItem:FireServer("Product", "Revive")
	end,
	Parent = reviveCard,
})
UIKit.Shine(reviveBtn.Face, 1.2, 0.55)

UIKit.Button({
	Name = "SkipRevive",
	Text = "건너뛰고 관전하기",
	Font = UIKit.Fonts.Body,
	AnchorPoint = Vector2.new(0.5, 0),
	Position = UDim2.new(0.5, 0, 0, 280),
	Size = UDim2.fromOffset(220, 42),
	Colors = { C3(76, 62, 114), C3(46, 36, 76) },
	TextSize = 17,
	LipDepth = 4,
	Radius = 14,
	ZIndex = 35,
	OnClick = function()
		reviveOverlay.Visible = false
		Remotes.RevivePrompt:FireServer("Skip")
	end,
	Parent = reviveCard,
})

-- 이어달리기 제거됨 (항상 비활성화)
reviveOverlay.Visible = false

------------------------------------------------------------------------
-- 9. Spectate Bar (when Eliminated / Finished while race continues)
------------------------------------------------------------------------
local spectateBar = createHudPanel({
	Name = "SpectateBar",
	AnchorPoint = Vector2.new(0.5, 1),
	Position = UDim2.new(0.5, 0, 1, -24),
	Size = UDim2.fromOffset(400, 52),
	BackgroundTransparency = H.BgAlpha,
	BorderColor = H.GoldBorder,
	BorderThickness = 1.2,
	Radius = 6,
	Visible = false,
	ZIndex = 18,
	Parent = root,
})
local spectateLabel = UIKit.Text({
	Text = "관전 중",
	Font = H.FontNum,
	TextColor3 = H.Hanji,
	Position = UDim2.fromOffset(60, 0),
	Size = UDim2.new(1, -120, 1, 0),
	MaxTextSize = 18,
	StrokeColor = H.InkTrack,
	StrokeThickness = 1.2,
	ZIndex = 20,
	Parent = spectateBar,
})
local spectateIdx = 1

local function getActiveRacers(): { Player }
	local list = {}
	for _, p in ipairs(Players:GetPlayers()) do
		if p ~= LocalPlayer and p:GetAttribute("State") == States.Racing then
			table.insert(list, p)
		end
	end
	return list
end

local function stepSpectate(delta: number)
	local active = getActiveRacers()
	if #active == 0 then
		ClientBus.State.SpectateTarget = nil
		spectateLabel.Text = "결승 대기 중..."
		return
	end
	spectateIdx = ((spectateIdx - 1 + delta) % #active) + 1
	local target = active[spectateIdx]
	ClientBus.State.SpectateTarget = target
	spectateLabel.Text = target.DisplayName
end

UIKit.Button({
	Text = "◀",
	Size = UDim2.fromOffset(40, 40),
	Position = UDim2.new(0, 8, 0.5, 0),
	AnchorPoint = Vector2.new(0, 0.5),
	Colors = { C3(212, 166, 76), C3(154, 110, 38) },
	LipDepth = 3,
	Radius = 6,
	TextSize = 20,
	ZIndex = 20,
	OnClick = function() stepSpectate(-1) end,
	Parent = spectateBar,
})
UIKit.Button({
	Text = "▶",
	Size = UDim2.fromOffset(40, 40),
	Position = UDim2.new(1, -8, 0.5, 0),
	AnchorPoint = Vector2.new(1, 0.5),
	Colors = { C3(212, 166, 76), C3(154, 110, 38) },
	LipDepth = 3,
	Radius = 6,
	TextSize = 20,
	ZIndex = 20,
	OnClick = function() stepSpectate(1) end,
	Parent = spectateBar,
})

------------------------------------------------------------------------
-- 10. Results / Podium Overlay
------------------------------------------------------------------------
local resultsOverlay = UIKit.Create("Frame", {
	Name = "ResultsOverlay",
	BackgroundColor3 = C3(10, 10, 12),
	BackgroundTransparency = 0.40,
	Size = UDim2.fromScale(1, 1),
	Visible = false,
	ZIndex = 28,
	Parent = root,
})
resultsOverlayRef = resultsOverlay
local resultsRays = UIKit.Rays(resultsOverlay, H.GoldBorder, 14, 780, 28)
UIKit.Spin(resultsRays, 14)

local resultsCard = createHudPanel({
	Name = "ResultsCard",
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.fromScale(0.5, 0.5),
	Size = UDim2.fromOffset(600, 540),
	BackgroundTransparency = 0.24,
	BorderColor = H.GoldBorder,
	BorderThickness = 1.5,
	BorderTransparency = 0.18,
	Radius = 8,
	ZIndex = 30,
	Parent = resultsOverlay,
})
UIKit.EaveCrest(resultsCard, C3(38, 40, 48), H.GoldBorder, 35)
local resultsRankTitle = UIKit.Text({
	Text = "🌙 지붕에서 추락!",
	Font = H.FontHero,
	TextColor3 = H.Gold,
	Position = UDim2.fromOffset(20, 18),
	Size = UDim2.new(1, -40, 0, 54),
	MaxTextSize = 42,
	StrokeColor = H.InkTrack,
	StrokeThickness = 3.5,
	ZIndex = 32,
	Parent = resultsCard,
})
local resultsSub = UIKit.Text({
	Text = "도달 거리 0m (0%) • 최고 기록 0m • 최대 콤보 x0",
	Font = H.FontBody,
	TextColor3 = H.HanjiDim,
	Position = UDim2.fromOffset(20, 74),
	Size = UDim2.new(1, -40, 0, 26),
	MaxTextSize = 16,
	StrokeColor = H.InkTrack,
	StrokeThickness = 1.5,
	ZIndex = 32,
	Parent = resultsCard,
})

local breakdownFrame = UIKit.Create("Frame", {
	Name = "Breakdown",
	BackgroundColor3 = H.InkTrack,
	BackgroundTransparency = 0.34,
	BorderSizePixel = 0,
	ClipsDescendants = true,
	Position = UDim2.fromOffset(32, 110),
	Size = UDim2.new(1, -64, 0, 250),
	ZIndex = 32,
	Parent = resultsCard,
})
UIKit.Corner(breakdownFrame, 6)
UIKit.Stroke(breakdownFrame, H.HanjiBorder, 1, 0.55)
UIKit.Padding(breakdownFrame, 16, 8)
UIKit.List(breakdownFrame, true, 4, Enum.HorizontalAlignment.Center, Enum.VerticalAlignment.Top)

local totalBox = createHudPanel({
	Name = "TotalBox",
	AnchorPoint = Vector2.new(0.5, 1),
	Position = UDim2.new(0.5, 0, 1, -88),
	Size = UDim2.new(1, -64, 0, 72),
	BackgroundTransparency = 0.28,
	BorderColor = H.GoldBorder,
	BorderThickness = 1.4,
	BorderTransparency = 0.20,
	Radius = 6,
	ZIndex = 32,
	Parent = resultsCard,
})
UIKit.Text({
	Text = "총 획득 엽전",
	Font = H.FontBody,
	TextColor3 = H.HanjiDim,
	StrokeColor = H.InkTrack,
	StrokeThickness = 1.2,
	TextXAlignment = Enum.TextXAlignment.Left,
	Position = UDim2.fromOffset(22, 0),
	Size = UDim2.new(0.45, 0, 1, 0),
	MaxTextSize = 22,
	ZIndex = 34,
	Parent = totalBox,
})
local totalCoinsLabel = UIKit.Text({
	Text = "+0",
	Font = H.FontHero,
	TextColor3 = H.GoldBright,
	TextXAlignment = Enum.TextXAlignment.Right,
	Position = UDim2.new(0.45, 0, 0, 0),
	Size = UDim2.new(0.55, -24, 1, 0),
	MaxTextSize = 40,
	StrokeColor = H.InkTrack,
	StrokeThickness = 3,
	ZIndex = 34,
	Parent = totalBox,
})

-- 결과창 버튼 2개: [다시 하기 (R)] / [로비로]
local resultsBtnRow = UIKit.Create("Frame", {
	Name = "ResultsButtons",
	BackgroundTransparency = 1,
	AnchorPoint = Vector2.new(0.5, 1),
	Position = UDim2.new(0.5, 0, 1, -18),
	Size = UDim2.new(1, -64, 0, 54),
	ZIndex = 34,
	Parent = resultsCard,
})
UIKit.List(resultsBtnRow, false, 16, Enum.HorizontalAlignment.Center, Enum.VerticalAlignment.Center)

local retryBtn = UIKit.Button({
	Name = "RetryBtn",
	Icon = "↻",
	Text = "다시 하기 (R)",
	Size = UDim2.fromOffset(260, 52),
	Colors = { C3(212, 166, 76), C3(154, 110, 38) },
	TextSize = 22,
	LipDepth = 4,
	Radius = 8,
	LayoutOrder = 1,
	ZIndex = 35,
	OnClick = requestRetry,
	Parent = resultsBtnRow,
})
UIKit.Shine(retryBtn.Face, 1.8, 0.45)

UIKit.Button({
	Name = "ToLobbyBtn",
	Icon = "◆",
	Text = "로비로",
	Size = UDim2.fromOffset(260, 52),
	Colors = { C3(54, 52, 58), C3(32, 30, 36) },
	TextSize = 22,
	LipDepth = 4,
	Radius = 8,
	LayoutOrder = 2,
	ZIndex = 35,
	OnClick = requestLobby,
	Parent = resultsBtnRow,
})

local function formatTimeSec(sec: number?): string
	if not sec or sec <= 0 then
		return "미완주"
	end
	local mins = math.floor(sec / 60)
	local s = math.floor(sec % 60)
	local cs = math.floor((sec - math.floor(sec)) * 100)
	return string.format("%02d:%02d.%02d", mins, s, cs)
end

local function addBreakdownRow(order: number, label: string, value: string, color: Color3?)
	local row = UIKit.Create("Frame", {
		BackgroundTransparency = 1,
		Size = UDim2.new(1, 0, 0, 26),
		LayoutOrder = order,
		ZIndex = 34,
		Parent = breakdownFrame,
	})
	UIKit.Text({
		Text = label,
		Font = H.FontBody,
		TextColor3 = H.HanjiDim,
		TextXAlignment = Enum.TextXAlignment.Left,
		Size = UDim2.fromScale(0.5, 1),
		MaxTextSize = 16,
		StrokeColor = H.InkTrack,
		StrokeThickness = 1.2,
		ZIndex = 34,
		Parent = row,
	})
	UIKit.Text({
		Text = value,
		Font = H.FontNum,
		TextColor3 = color or H.Gold,
		TextXAlignment = Enum.TextXAlignment.Right,
		Position = UDim2.fromScale(0.5, 0),
		Size = UDim2.fromScale(0.5, 1),
		MaxTextSize = 17,
		StrokeColor = H.InkTrack,
		StrokeThickness = 1.5,
		ZIndex = 34,
		Parent = row,
	})
end

local function showResults(msg: any)
	runStartClock = 0
	setPlayerListVisible(false)
	raceGroup.Visible = false
	reviveOverlay.Visible = false
	spectateBar.Visible = false
	resultsOverlay.Visible = true
	UIKit.Pop(resultsCard, 0.72, 1, 0.34)

	if msg.Finished then
		resultsRankTitle.Text = "👑 코스 완주 성공!"
		resultsRankTitle.TextColor3 = H.GoldBright
	elseif msg.DeathReason == "Obstacle" then
		resultsRankTitle.Text = "💥 장애물 충돌!"
		resultsRankTitle.TextColor3 = H.Vermilion
	else
		resultsRankTitle.Text = "🌙 지붕에서 추락!"
		resultsRankTitle.TextColor3 = H.Hanji
	end

	local meters = msg.Meters or 0
	local progPct = math.floor(math.clamp(msg.Progress or 0, 0, 1) * 100 + 0.5)
	local bestMeters = math.max(profileBestDistance, msg.BestDistance or meters)
	resultsSub.Text = string.format("도달 거리 %sm (%d%%)  •  최고 기록 %sm  •  최대 콤보 x%d", UIKit.Format(meters), progPct, UIKit.Format(bestMeters), msg.MaxCombo or 0)

	for _, c in ipairs(breakdownFrame:GetChildren()) do
		if c:IsA("Frame") then
			c:Destroy()
		end
	end
	local bd = msg.Breakdown or {}
	local order = 1
	local distBadge = msg.IsNewDistanceRecord and "  신기록!" or ""
	addBreakdownRow(order, "도달 거리", string.format("%sm (%d%%)", UIKit.Format(meters), progPct), H.Hanji)
	order += 1
	addBreakdownRow(order, "최고 기록", UIKit.Format(bestMeters) .. "m" .. distBadge, msg.IsNewDistanceRecord and H.GoldBright or H.Gold)
	order += 1
	addBreakdownRow(order, "획득 엽전", "+" .. UIKit.Format(bd.PickedCoins or 0), H.Gold)
	order += 1
	if msg.Finished then
		local timeBadge = msg.IsNewTimeRecord and "  신기록!" or ""
		addBreakdownRow(order, "클리어 타임", formatTimeSec(msg.FinishTime) .. timeBadge, msg.IsNewTimeRecord and H.GoldBright or H.Hanji)
		order += 1
	end
	local scoreBadge = msg.IsNewScoreRecord and "  신기록!" or ""
	addBreakdownRow(order, "최종 점수", UIKit.Format(msg.FinalScore or 0) .. "점" .. scoreBadge, msg.IsNewScoreRecord and H.GoldBright or H.Gold)
	order += 1
	if (bd.ComboBonus or 0) > 0 then
		addBreakdownRow(order, "콤보 보너스", "+" .. UIKit.Format(bd.ComboBonus), H.Amber)
		order += 1
	end
	if (bd.VIPBonus or 0) > 0 then
		addBreakdownRow(order, "VIP 보너스", "+" .. UIKit.Format(bd.VIPBonus), H.GoldBright)
		order += 1
	end
	if (bd.Multiplier or 1) > 1 then
		addBreakdownRow(order, "엽전 배율", string.format("x%d 적용", bd.Multiplier), H.Amber)
	end

	UIKit.PlaySound(msg.Finished and Config.Sounds.Go or Config.Sounds.Fall, 0.65, msg.Finished and 1.3 or 0.95)
	UIKit.CountUp(totalCoinsLabel, 0, bd.Total or 0, 0.9, function(v)
		return "+" .. UIKit.Format(v) .. " 엽전"
	end)
end

------------------------------------------------------------------------
-- Standings update (progress pins, rank badge, top 3 strip)
------------------------------------------------------------------------
local function formatStopwatch(sec: number): string
	local clamped = math.max(0, math.floor(sec))
	local mins = math.floor(clamped / 60)
	local s = clamped % 60
	return string.format("%02d:%02d", mins, s)
end

local function updateStandingsUI(standings: { any })
	latestStandings = standings or {}

	local seen: { [number]: boolean } = {}
	for i, entry in ipairs(latestStandings) do
		local uid = entry.UserId
		seen[uid] = true

		-- Update or create progress pin on rail
		local pin = racerPins[uid]
		if not pin then
			local isMe = uid == LocalPlayer.UserId
			pin = UIKit.Create("Frame", {
				Name = "Pin_" .. uid,
				BackgroundColor3 = isMe and H.GoldBright or H.HanjiDim,
				AnchorPoint = Vector2.new(0.5, 0.5),
				Rotation = 45,
				Size = isMe and UDim2.fromOffset(9, 9) or UDim2.fromOffset(6, 6),
				BorderSizePixel = 0,
				ZIndex = isMe and 19 or 17,
				Parent = pinsFolder,
			})
			UIKit.Stroke(pin, H.InkTrack, isMe and 1.2 or 1, 0.25)
			racerPins[uid] = pin
		end

		local prog = math.clamp(entry.Progress or 0, 0, 1)
		UIKit.Tween(pin, 0.22, { Position = UDim2.fromScale(prog, 0.5) }, Enum.EasingStyle.Linear)

		if uid == LocalPlayer.UserId then
			railFill.Size = UDim2.fromScale(prog, 1)
			distLabel.Text = string.format("%dm", entry.Meters or 0)
			scoreLabel.Text = string.format("점수 %s", UIKit.Format(entry.Score or 0))
			progressPctLabel.Text = string.format("%d%%", math.floor(prog * 100 + 0.5))
			if type(entry.Elapsed) == "number" then
				timerLabel.Text = formatStopwatch(entry.Elapsed)
				timerLabel.TextColor3 = H.Hanji
			end
			local guideEnd = Config.Track.GuidePhaseEnd or 0.30
			if prog < guideEnd then
				phaseTag.Text = "가이드 구간"
				phaseTag.TextColor3 = H.HanjiDim
			else
				phaseTag.Text = "심화 · 낚시 구간"
				phaseTag.TextColor3 = H.Amber
			end
			rankLabel.Text = UIKit.Ordinal(entry.Rank or i)
			if rankGrad then
				local cols = UIKit.RankColor(entry.Rank or i)
				rankGrad.Color = ColorSequence.new({
					ColorSequenceKeypoint.new(0, cols[1]),
					ColorSequenceKeypoint.new(0.5, cols[2]),
					ColorSequenceKeypoint.new(1, cols[3] or cols[2]),
				})
			end
			if lastRank > 0 and (entry.Rank or i) < lastRank then
				UIKit.Punch(rankBadge, 0.26)
			end
			lastRank = entry.Rank or i
		end

		-- Top 3 strip (hidden in slim HUD, data kept synced)
		if i <= 3 then
			local slot = top3Slots[i]
			slot.Frame.Visible = true
			slot.Label.Text = string.format("%s %s • %dm", MEDALS[i], entry.Name, entry.Meters or 0)
		end
	end

	for i = #latestStandings + 1, 3 do
		top3Slots[i].Frame.Visible = false
	end
	for uid, pin in pairs(racerPins) do
		if not seen[uid] then
			pin:Destroy()
			racerPins[uid] = nil
		end
	end
end

------------------------------------------------------------------------
-- Network sync
------------------------------------------------------------------------
local function applyProfile(snap: any)
	if type(snap) ~= "table" then
		return
	end
	if type(snap.ServerBoostUntil) == "number" then
		serverBoostUntil = snap.ServerBoostUntil
	end
	local newCoins = snap.Coins or 0
	if newCoins ~= profileCoins then
		UIKit.CountUp(coinLabel, profileCoins, newCoins, 0.45)
		UIKit.Punch(coinPill, 0.12)
		profileCoins = newCoins
	end
	local newWins = snap.Wins or 0
	if newWins ~= profileWins then
		winsLabel.Text = UIKit.Format(newWins)
		UIKit.Punch(winsPill, 0.15)
		profileWins = newWins
	end
	if type(snap.BestDistance) == "number" then
		profileBestDistance = snap.BestDistance
		lobbySubText.Text = string.format("한옥 마당 로비 • 최고 기록: %dm", profileBestDistance)
	end
	if type(snap.ShowGhost) == "boolean" then
		setGhostEnabled(snap.ShowGhost, false)
	end
end

Remotes.DataUpdate.OnClientEvent:Connect(applyProfile)
task.spawn(function()
	local ok, snap = pcall(function()
		return Remotes.GetProfile:InvokeServer()
	end)
	if ok and snap then
		applyProfile(snap)
	end
end)

Remotes.MatchState.OnClientEvent:Connect(function(payload)
	if type(payload) ~= "table" then
		return
	end
	phase = payload.Phase or "Lobby"
	themeName = payload.ThemeName or "한옥 마당 로비"
	if type(payload.ServerBoostUntil) == "number" then
		serverBoostUntil = payload.ServerBoostUntil
	end

	themeTag.Text = themeName
	local isStandby = (phase == "Ready" or phase == "Lobby")
	lobbyGroup.Visible = isStandby
	currencyBar.Visible = isStandby
	raceGroup.Visible = (phase == "Countdown" or phase == "Racing")

	if isStandby then
		setPlayerListVisible(true)
		standbyReadyAt = math.max(standbyReadyAt, os.clock() + 0.3)
		runStartClock = 0
		hintFadeStartClock = 0
		hintHiddenForRun = false
		resultsOverlay.Visible = false
		reviveOverlay.Visible = false
		spectateBar.Visible = false
		ClientBus.State.SpectateTarget = nil
		lastRank = 0
		currentCombo = 0
		comboBox.Visible = false
		for uid, pin in pairs(racerPins) do
			pin:Destroy()
			racerPins[uid] = nil
		end
	elseif phase == "Racing" or phase == "Countdown" then
		setPlayerListVisible(false)
		resetControlsHintForRun(phase == "Racing")
		resultsOverlay.Visible = false
		reviveOverlay.Visible = false
		spectateBar.Visible = false
		boostPill.Visible = false
		ClientBus.State.SpectateTarget = nil
		runStartClock = os.clock()
		lastRank = 0
		currentCombo = 0
		raceCoinLabel.Text = "+0"
		comboBox.Visible = false
		distLabel.Text = "0m"
		scoreLabel.Text = "점수 0"
		progressPctLabel.Text = "0%"
		phaseTag.Text = "가이드 구간"
		phaseTag.TextColor3 = H.HanjiDim
		timerLabel.Text = "00:00"
		timerLabel.TextColor3 = H.Hanji
		railFill.Size = UDim2.fromScale(0, 1)
	end
end)
Remotes.RunAction:FireServer("Sync")

Remotes.RaceEvent.OnClientEvent:Connect(function(msg)
	if type(msg) ~= "table" then
		return
	end
	if msg.Kind == "Countdown" then
		local n = msg.Count or 3
		local cols = { [3] = H.Vermilion, [2] = H.Gold, [1] = H.Hanji }
		flashCountdown(tostring(n), cols[n] or H.Gold, 0.9 + (3 - n) * 0.15)
	elseif msg.Kind == "Go" then
		runStartClock = os.clock()
		resetControlsHintForRun(true)
		flashCountdown("출발!!", H.GoldBright, 1.35)
	elseif msg.Kind == "Standings" then
		updateStandingsUI(msg.Standings)
	elseif msg.Kind == "Results" then
		showResults(msg)
	elseif msg.Kind == "PlayerFinished" then
		if msg.UserId == LocalPlayer.UserId then
			flashCountdown("완주 성공!!", H.GoldBright, 1.4)
		end
	end
end)

LocalPlayer:GetAttributeChangedSignal("State"):Connect(function()
	-- 이어달리기/관전 없음: 사망 또는 완주 즉시 결과창 표시
	spectateBar.Visible = false
	ClientBus.State.SpectateTarget = nil
end)

------------------------------------------------------------------------
-- Instant Retry (R) Shortcut (3D 로비에서는 자유 이동/점프 보호를 위해 버튼·포탈로 출발)
------------------------------------------------------------------------
UserInputService.InputBegan:Connect(function(input: InputObject, gameProcessed: boolean)
	if gameProcessed then
		return
	end
	-- 플레이 중(Racing/Countdown)이든 사망/완주 결과창이든 R 키로 딜레이 없이 즉시 처음부터 재시작
	if input.KeyCode == Enum.KeyCode.R and ClientBus.State.ActivePanel == nil then
		if resultsOverlay.Visible or phase == "Racing" or phase == "Countdown" then
			requestRetry()
		end
	end
end)

------------------------------------------------------------------------
-- Per-frame live HUD polish
------------------------------------------------------------------------
RunService.RenderStepped:Connect(function(dt: number)
	local nowServer = workspace:GetServerTimeNow()
	local nowClock = os.clock()

	-- Active Server 2x Coins timer (로비에서만 표시해 인게임 상단 진행률 바와 겹침 방지)
	local boostRem = serverBoostUntil - nowServer
	local inLobby = (phase == "Lobby" or phase == "Ready")
	if boostRem > 0 and inLobby then
		boostPill.Visible = true
		local mins = math.floor(boostRem / 60)
		local secs = math.floor(boostRem % 60)
		boostPillText.Text = string.format("★ 서버 엽전 2배 • %02d:%02d", mins, secs)
	else
		boostPill.Visible = false
	end

	-- Active Race HUD updates
	if raceGroup.Visible then
		if phase == "Racing" and runStartClock > 0 then
			timerLabel.Text = formatStopwatch(nowClock - runStartClock)
		end

		local speed = ClientBus.State.Speed or 0
		local ratio = math.clamp(ClientBus.State.SpeedRatio or 0, 0, 1.4)
		speedText.Text = string.format("%d km/h", math.floor(speed * 1.45))
		speedText.TextColor3 = ratio > 0.85 and H.Gold or H.Hanji

		-- Live Air-Chain tag above compact speedometer
		local chain = ClientBus.State.SwingChain or 0
		if chain >= 2 then
			if not chainPill.Visible then
				chainPill.Visible = true
				UIKit.Punch(chainPill, 0.18)
			end
			chainPillText.Text = string.format("연쇄 x%d", chain)
		else
			chainPill.Visible = false
		end

		-- PC controls hint auto fade-out (5 seconds after race start)
		if (not isMobileTouchDevice()) and (not hintHiddenForRun) and phase == "Racing" and hintFadeStartClock > 0 then
			local elapsedHint = nowClock - hintFadeStartClock
			if elapsedHint >= HINT_VISIBLE_DURATION then
				local t = math.clamp((elapsedHint - HINT_VISIBLE_DURATION) / HINT_FADE_DURATION, 0, 1)
				local eased = t * (2 - t)
				pcControlsHint.BackgroundTransparency = HINT_BG_ALPHA + (1 - HINT_BG_ALPHA) * eased
				pcControlsHintStroke.Transparency = HINT_STROKE_ALPHA + (1 - HINT_STROKE_ALPHA) * eased
				pcControlsHintText.TextTransparency = HINT_TEXT_ALPHA + (1 - HINT_TEXT_ALPHA) * eased
				if pcControlsHintTextStroke then
					pcControlsHintTextStroke.Transparency = HINT_TEXT_STROKE_ALPHA + (1 - HINT_TEXT_STROKE_ALPHA) * eased
				end
				if t >= 1 then
					hintHiddenForRun = true
					pcControlsHint.Visible = false
				end
			end
		end

		-- Subtle hanji/gold speed edge glow
		local vigAlpha = math.clamp((ratio - 0.35) / 0.85, 0, 1)
		for _, edge in ipairs(edgeBars) do
			edge.BackgroundTransparency = 1 - vigAlpha * 0.20
		end

		-- Combo expiry timer (no gauge bar)
		if currentCombo >= 2 then
			local left = comboResetAt - nowClock
			if left <= 0 then
				currentCombo = 0
				comboBox.Visible = false
			end
		end

		-- Mobile touch-only button update (hidden on PC)
		if actionBtn.Visible then
			local haloSpeed = ClientBus.State.InSweetSpot and 240 or (ClientBus.State.Swinging and 120 or 26)
			actionHalo.Rotation = (actionHalo.Rotation + haloSpeed * dt) % 360

			if ClientBus.State.Swinging then
				if ClientBus.State.InSweetSpot then
					actionGrad.Color = ColorSequence.new(H.GoldBright, H.Vermilion)
					actionStroke.Color = H.Hanji
					actionIcon.Text = "★"
					actionLabel.Text = "지금 떼기!"
					actionHint.Text = "관성 도약!"
				else
					actionGrad.Color = ColorSequence.new(C3(58, 54, 52), H.InkBg)
					actionStroke.Color = H.GoldBorder
					actionIcon.Text = "◆"
					actionLabel.Text = "당기는 중..."
					actionHint.Text = "떼면 도약!"
				end
			elseif ClientBus.State.TargetAnchor ~= nil then
				actionGrad.Color = ColorSequence.new(H.Vermilion, C3(132, 38, 34))
				actionStroke.Color = H.GoldBorder
				actionIcon.Text = "◆"
				actionLabel.Text = "와이어 홀드"
				actionHint.Text = "좌클릭 / Shift"
			else
				actionGrad.Color = ColorSequence.new(H.Gold, C3(154, 110, 38))
				actionStroke.Color = H.InkTrack
				actionIcon.Text = "▲"
				actionLabel.Text = "점프"
				actionHint.Text = "Space / 좌클릭"
			end
		end
	else
		chainPill.Visible = false
		for _, edge in ipairs(edgeBars) do
			edge.BackgroundTransparency = 1
		end
	end
end)
