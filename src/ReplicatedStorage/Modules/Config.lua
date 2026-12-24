--!strict
--[[
	Config.lua  (ReplicatedStorage.Modules.Config)
	고군분투 스타일 2.5D 한옥 와이어 러너 — 핵심 밸런스 & 튜닝 설정 모듈.

	★ 손맛 조절 방법:
	  아래 최상단 `Config.Tuning` 테이블의 숫자만 수정하면
	  달리기 속도, 가속률, 점프력, 중력, 와이어 스윙 속도/부스트가 즉시 반영됩니다.

	>>> 퍼블리싱 전 안내:
	    GamePasses / Products의 `Id = 0` 항목을 Creator Dashboard의 실제 ID로 교체하세요.
	    Studio에서 `TestPurchasesInStudio = true`인 동안에는 무료로 전체 구매 흐름을 테스트할 수 있습니다.
]]

local Config = {}

Config.GameName = "고군분투 와이어"
Config.Version = "2.0.0"

------------------------------------------------------------------------
-- ★ 최상단 핵심 손맛 튜닝 (원하는 감각에 맞게 여기만 조절하세요!)
------------------------------------------------------------------------
Config.Tuning = {
	-- [원작 스타일 속도 패턴] 급가속 없음 — 초반 여유로운 속도에서 거리 비례 완만·꾸준한 가속 후 상한선 유지
	BaseSpeed = 28,              -- 기본 달리기 속도 (studs/s, 초반 여유롭게 시작)
	SpeedRampPer100m = 0.9,      -- 100m 전진할 때마다 증가하는 속도 (가속률, 약 2,500m 지점에서 최대 속도 도달)
	MaxSpeed = 50,               -- 조작 가능한 최대 속도 상한선 (studs/s)

	-- [점프 & 중력]
	JumpPower = 58,              -- 일반 점프 높이 힘
	WorldGravity = 168,          -- 지붕 점프 중력 (기본 로블록스 196.2보다 살짝 여유로운 체공)

	-- [와이어 스윙 속도 & 물리] 허공 와이어 금지, 실제 한옥 처마/누각 앵커 전용
	WireGravity = 112,           -- 스윙 중 진자 중력
	WireSwingAccel = 36,         -- 스윙 중 전방 가속 힘 (기존 56 -> 36)
	WireMaxSpeed = 88,           -- 스윙 최대 속도 상한 (기존 138 -> 88)
	WireMaxRange = 80,           -- 와이어 사거리 (studs)
	WireReleaseBoostX = 9,       -- 일반 해제 시 전방 추진력
	WireReleaseBoostY = 19,      -- 일반 해제 시 상단 추진력
	WirePerfectBoostX = 16,      -- 스윗스팟(최적 타이밍) 해제 시 전방 추진력
	WirePerfectBoostY = 25,      -- 스윗스팟 해제 시 상단 추진력
}

local T = Config.Tuning

------------------------------------------------------------------------
-- Movement (client: WireController)
------------------------------------------------------------------------
Config.Movement = {
	BaseSpeed = T.BaseSpeed,
	MaxSpeed = T.MaxSpeed,
	SpeedRampPerMeter = T.SpeedRampPer100m / 100, -- 거리(m)당 속도 증가량
	SpeedRampPerSecond = 0, -- 시간 기반 급가속 제거 (거리 기반 완만한 가속 사용)
	JumpPower = T.JumpPower,
	WorldGravity = T.WorldGravity,
	CoyoteTime = 0.13, -- 지붕 끝을 막 벗어난 직후에도 점프 허용
	JumpBuffer = 0.16, -- 착지 직전 미리 누른 점프 입력 예약
	MomentumDecay = 8.5, -- 지상 감속률 (studs/s^2)
	AirMomentumDecay = 2.2, -- 공중 감속률 (studs/s^2)
	StumbleSpeedMult = 0.58,
	StumbleTime = 0.55,
	BoostRingSpeed = 0, -- 급가속 아이템 제거
	ZLockTolerance = 0.35,
}

------------------------------------------------------------------------
-- Wire swing (client: WireController) — 허공 와이어 절대 금지!
------------------------------------------------------------------------
Config.Wire = {
	MaxRange = T.WireMaxRange,
	RoofEdgeMaxRange = math.floor(T.WireMaxRange * 0.78), -- 한옥 지붕 처마 끝(RoofEdge) 사거리
	MinHeightAbove = 2.0, -- 앵커가 캐릭터보다 최소 이 높이만큼 위에 있어야 함
	RoofEdgeMinHeight = 1.5, -- 지붕 처마 끝은 캐릭터보다 위에 있을 때만 걸림
	MinForward = -4, -- 살짝 뒤쪽 처마까지 허용
	PreferredAngle = 45, -- 전방 상단 45도 우선 조준
	AnglePenalty = 0.45, -- 각도 편차 가중치

	-- ★ 허공 와이어 절대 금지 (실제 WireAnchor / RoofEdge 구조물만 체결 가능)
	DynamicEnabled = false,
	MissRange = 22, -- 허공 발사 시 짧게 뻗었다 돌아오는 빗나감 거리
	MissDuration = 0.22, -- 빗나감 연출 지속 시간 (초)
	MissCooldown = 0.28, -- 연속 허공 발사 쿨다운

	HoldToWireDelay = 0.11, -- 점프 후 홀드 시 와이어 시도 지연
	ShootTime = 0.055, -- 갈고리 발사 비행 시간
	Gravity = T.WireGravity,
	PumpAccel = T.WireSwingAccel,
	ReelInPerSecond = 0.11, -- 줄이 서서히 당겨지며 호를 그리며 상승
	MinRopeLength = 12,
	MaxSwingSpeed = T.WireMaxSpeed,
	SweetSpotMinDeg = 6, -- 최적 해제 구간 시작 각도
	SweetSpotMaxDeg = 72, -- 최적 해제 구간 종료 각도
	PerfectMinHold = 0.18, -- 최소 스윙 유지 시간
	HitStopDuration = 0.028, -- 퍼펙트 해제 시 짧은 타격감 정지
	ReleaseBoost = Vector3.new(T.WireReleaseBoostX, T.WireReleaseBoostY, 0),
	PerfectBoost = Vector3.new(T.WirePerfectBoostX, T.WirePerfectBoostY, 0),
	AnchorBonusSpeed = 5, -- 누각 앵커 스냅 시 소폭 추진력
	AutoReleaseOverAnchor = 3.5, -- 앵커 위로 높이 올라가면 자동 해제
	CooldownAfterRelease = 0.06,
}

------------------------------------------------------------------------
-- Camera (client: Camera25D)
------------------------------------------------------------------------
Config.Camera = {
	Distance = 46, -- 2.5D 측면 시야 거리
	Height = 6.5,
	LookAhead = 0.32, -- 전방 시야 확보를 위한 속도 리드
	MaxLead = 18,
	FOV = 54,
	FOVBoost = 12, -- 최대 속도 시 은은한 FOV 확장
	PositionSmooth = 9,
	ShakeDecay = 5.2,
}

------------------------------------------------------------------------
-- Track
------------------------------------------------------------------------
Config.Track = {
	LengthStuds = 7200, -- ~3,600 m (완주까지 약 2.5~3분 소요되는 긴 코스)
	StudsPerMeter = 2,
	StartX = 0,
	RoofY = 0,
	FallY = -30, -- Y -30 이하 추락 판정
	Depth = 26,
	SafeZ = 0,
	GuidePhaseEnd = 0.30, -- 0~30% 가이드 구간 / 30~100% 낚시·함정 구간
	BackgroundEnabled = true,
}

------------------------------------------------------------------------
-- Score (순위표 및 완주 점수 계산 — 코인 보상 밸런스 무변경)
------------------------------------------------------------------------
Config.Score = {
	PerMeter = 10,
	PerCoin = 50,
	PerMaxCombo = 100,
	ClearBonus = 5000,
	TimeBonusRefSec = 240,
	TimeBonusPerSec = 25,
}

------------------------------------------------------------------------
-- Match loop (server: MatchManager)
------------------------------------------------------------------------
Config.Match = {
	MinPlayers = 1,
	Intermission = 15,
	Countdown = 3,
	RaceMaxTime = 260, -- 긴 코스 완주까지 넉넉한 제한 시간 (4분 20초)
	AfterFirstFinish = 22,
	ResultsTime = 10,
	MinPlayersForWin = 2, -- 1인 연습 주행 시 우승 횟수 악용 방지
	HUDBroadcastRate = 0.25,
}

------------------------------------------------------------------------
-- Rewards / coins (엽전 · 금괴 · 보석)
------------------------------------------------------------------------
Config.Rewards = {
	Placement = { 150, 90, 60 }, -- 1위 / 2위 / 3위 순위 보상
	Finish = 30,
	Participation = 8,
	VIPBonus = 35,
	CoinValue = 1, -- 일반 엽전 (기본 점수)
	BonusCoinValue = 5, -- 은전 / 금괴 (점프 정점·와이어 구간 고득점)
	BoostCoinValue = 3, -- 비취/루비 보석 결정 (고득점 보너스, 급가속 없음)
	BoostCoinSpeed = 0, -- 급가속 제거
	ComboWindow = 1.65, -- 여유로운 템포에 맞춰 콤보 유지 시간 확대
	ComboStep = 10,
	ComboBonus = 5,
}

Config.Coin = {
	PickupRadius = 5.5,
	MagnetRadius = 24,
	ServerTolerance = 16,
	SpinSpeed = 2.4, -- 천천히 우아하게 회전
}

------------------------------------------------------------------------
-- Revive
------------------------------------------------------------------------
Config.Revive = {
	Window = 7,
	InvulnerableTime = 1.5,
}

------------------------------------------------------------------------
-- Monetization
------------------------------------------------------------------------
Config.TestPurchasesInStudio = true

Config.GamePasses = {
	DoubleCoins = {
		Id = 0,
		Price = 199,
		Name = "엽전 2배",
		Description = "획득하는 모든 엽전 보상이 영구적으로 2배가 됩니다.",
		Icon = "💰",
		Colors = { Color3.fromRGB(255, 214, 64), Color3.fromRGB(255, 140, 26) },
	},
	CoinMagnet = {
		Id = 0,
		Price = 149,
		Name = "엽전 자석",
		Description = "주변의 엽전과 보석을 멀리서도 자동으로 끌어당깁니다.",
		Icon = "🧲",
		Colors = { Color3.fromRGB(230, 76, 86), Color3.fromRGB(142, 34, 46) },
	},
	VIP = {
		Id = 0,
		Price = 349,
		Name = "VIP 패스",
		Description = "황금 VIP 칭호, 매 레이스 +35 보너스 엽전, 전용 '흑금 장군' 스킨 & '붉은 화염 & 황금 용머리' 와이어 지급!",
		Icon = "👑",
		Colors = { Color3.fromRGB(255, 230, 120), Color3.fromRGB(214, 150, 20) },
	},
}

Config.Products = {
	Revive = {
		Id = 0,
		Price = 25,
		Name = "즉시 부활",
		Description = "추락 시 기와지붕 위로 즉시 복귀합니다. (판당 1회)",
		Icon = "💖",
		Colors = { Color3.fromRGB(235, 76, 98), Color3.fromRGB(164, 28, 46) },
	},
	ServerBoost = {
		Id = 0,
		Price = 99,
		Name = "서버 엽전 2배",
		Description = "10분간 서버 모든 유저 엽전 2배 적용 + 달빛 광장 불꽃놀이!",
		Icon = "🎆",
		Duration = 600,
		Colors = { Color3.fromRGB(94, 214, 186), Color3.fromRGB(28, 128, 118) },
	},
	CoinsSmall = {
		Id = 0,
		Price = 49,
		Name = "엽전 꾸러미",
		Description = "+1,000 엽전 즉시 지급",
		Icon = "🪙",
		Coins = 1000,
		Colors = { Color3.fromRGB(255, 214, 64), Color3.fromRGB(210, 134, 24) },
	},
	CoinsLarge = {
		Id = 0,
		Price = 199,
		Name = "황금 보물함",
		Description = "+5,500 엽전 즉시 지급",
		Icon = "💎",
		Coins = 5500,
		Colors = { Color3.fromRGB(108, 230, 184), Color3.fromRGB(24, 146, 114) },
	},
	MythicCrate = {
		Id = 0,
		Price = 79,
		Name = "청룡 보물함",
		Description = "전설·신화 등급 확률이 대폭 상승한 프리미엄 뽑기 상자!",
		Icon = "🐉",
		Colors = { Color3.fromRGB(228, 62, 58), Color3.fromRGB(132, 24, 38) },
	},
}

------------------------------------------------------------------------
-- Data
------------------------------------------------------------------------
Config.Data = {
	ProfileStore = "WireRush_Profile_v1",
	WinsStore = "WireRush_Wins_v1",
	DonationStore = "WireRush_Robux_v1",
	BestTimeStore = "WireRush_BestTime_v1",
	BestScoreStore = "WireRush_BestScore_v1",
	BestDistanceStore = "WireRush_BestDist_v1",
	AutoSaveInterval = 120,
}

Config.Statues = {
	RefreshInterval = 90,
}

------------------------------------------------------------------------
-- Built-in sounds
------------------------------------------------------------------------
Config.Sounds = {
	Coin = "rbxasset://sounds/electronicpingshort.wav",
	Wire = "rbxasset://sounds/swordlunge.wav",
	WireMiss = "rbxasset://sounds/swoosh.wav",
	Release = "rbxasset://sounds/swoosh.wav",
	Jump = "rbxasset://sounds/action_jump.mp3",
	Land = "rbxasset://sounds/action_jump_land.mp3",
	Click = "rbxasset://sounds/button.wav",
	Fall = "rbxasset://sounds/action_falling.mp3",
	Countdown = "rbxasset://sounds/clickfast.wav",
	Go = "rbxasset://sounds/electronicpingshort.wav",
	Stumble = "rbxasset://sounds/collide.wav",
}

------------------------------------------------------------------------
-- Collision groups
------------------------------------------------------------------------
Config.CollisionGroups = {
	Racers = "Racers",
}

-- Player "State" attribute values
Config.States = {
	Lobby = "Lobby",
	Ready = "Ready",
	Countdown = "Countdown",
	Racing = "Racing",
	Fallen = "Fallen",
	Finished = "Finished",
	Eliminated = "Eliminated",
}

return Config
