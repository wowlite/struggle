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
	-- [고군분투 속도 패턴] 기본 대비 약 1.35배 상향된 템포 + 거리에 따른 완만한 상승
	BaseSpeed = 40.5,            -- 초반 달리기 속도 (studs/s, 기존 30 × 1.35)
	SpeedRampPer100m = 0.90,     -- 100m당 속도 증가량
	MaxSpeed = 65,               -- 최대 달리기 속도 상한선 (studs/s, 기존 48 × 1.354)

	-- [점프 & 중력] 둥둥 뜨는 느낌 제거 + 답답하지 않은 점프 높이 보정 (~10.8 studs)
	JumpPower = 75,              -- 일반 점프 높이 힘 (75^2 / (2*260) ≈ 10.82 studs)
	WorldGravity = 260,          -- 지붕 점프 중력 (기존 168 대비 상향, 기본 196.2 대비 ~1.33배)
	CoyoteTime = 0.12,           -- 지붕 끝에서 발이 떨어진 직후 점프 허용 시간 (초)
	JumpBuffer = 0.12,           -- 착지 직전 미리 누른 점프 선입력 유지 시간 (초)

	-- [와이어 자동 해제 수치] 손맛을 보고 여기만 바로 조절하세요!
	WireMaxRange = 68,           -- 최대 사거리 (이 거리를 초과하면 강제 해제)
	WirePassDistance = 12,       -- 앵커 X좌표를 앞으로 이 거리 이상 통과 시 자동 해제
	WireMaxForwardDeg = 52,      -- 스윙 최고점 전방 각도 한계(도) — 도달 시 자동 해제

	-- [와이어 당김 물리 & 해제 추진력] 처마 끝/앵커를 낚아채 앞·위로 당겨 올리고 시원하게 도약
	WirePullAccel = 60,          -- 높은 지붕 처마 끝(RoofEdge) 당겨 올리는 가속 힘
	WireSpeedMultiplier = 1.24,  -- 현재 달리기 속도 대비 와이어 최고 속도 배율
	WireReleaseBoostImpulse = 20, -- 일반/자동 해제 시 전방 가속 부스트 (Impulse)
	WirePerfectBoostImpulse = 28, -- 최적 타이밍 해제 시 전방 가속 부스트 (Impulse)
	WireBoostMaxMomentum = 30,   -- 해제 후 유지되는 추가 전방 관성 상한
	WireAutoReleaseBoostX = 20,  -- 자동/수동 해제 시 전방 관성 추진력
	WireAutoReleaseBoostY = 38,  -- 자동/수동 해제 시 상단 도약 추진력
	WirePerfectBoostX = 28,      -- 최적 타이밍 해제 시 추가 전방 추진력
	WirePerfectBoostY = 46,      -- 최적 타이밍 해제 시 경쾌한 상단 도약 추진력
	WireReleaseMinVy = 46,       -- 중력 260 기준 도약 최소 수직 속도
	WireReleaseMaxVy = 70,       -- 중력 260 기준 도약 최대 수직 속도
	WireGravity = 138,           -- 스윙 중 진자 중력
	WireSwingAccel = 26,         -- 스윙 중 전방 가속 힘
	WireMaxSpeed = 88,           -- 와이어 절대 최대 속도 상한선 (studs/s)

	-- [카메라 FOV & 스피드라인]
	CameraDistance = 38,         -- FOV 70에서도 기존 2.5D 프레이밍·좌측 30% 비율 유지
	BaseFOV = 70,                -- 기본 카메라 FOV
	MaxFOV = 82,                 -- 고속/와이어 부스트 최대 FOV
	WireBoostFOV = 6.5,          -- 와이어 해제 부스트 순간 FOV 확장 폭
	SpeedLinesEnabled = true,    -- 화면 가장자리 바람 선(스피드라인) 활성화
	SpeedLinesMaxOpacity = 0.42, -- 스피드라인 최대 불투명도
	SpeedLinesStartRatio = 0.22, -- 스피드라인이 나타나기 시작하는 속도 비율
}

local T = Config.Tuning

------------------------------------------------------------------------
-- Movement (client: WireController)
------------------------------------------------------------------------
Config.Movement = {
	BaseSpeed = T.BaseSpeed,
	MaxSpeed = T.MaxSpeed,
	SpeedRampPerMeter = T.SpeedRampPer100m / 100, -- 거리(m)당 완만한 속도 증가량
	SpeedRampPerSecond = 0, -- 시간 기반 급가속 제거
	JumpPower = T.JumpPower,
	WorldGravity = T.WorldGravity,
	CoyoteTime = T.CoyoteTime, -- 지붕 끝을 막 벗어난 직후에도 점프 허용
	JumpBuffer = T.JumpBuffer, -- 착지 직전 미리 누른 점프 입력 예약
	MomentumDecay = 16.0, -- 지상 감속률 (착지 후 자연스럽게 기본 속도로 복귀)
	AirMomentumDecay = 8.5, -- 공중 감속률 (와이어 부스트가 공중에서 시원하게 이어짐)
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
	RoofEdgeMaxRange = T.WireMaxRange, -- 한옥 지붕 처마 끝(RoofEdge) 사거리
	PassDistance = T.WirePassDistance, -- 앵커 통과 자동 해제 거리
	MaxForwardDeg = T.WireMaxForwardDeg, -- 전방 각도 한계 자동 해제 각도
	PullAccel = T.WirePullAccel, -- 처마 끝 앞·위 당김 가속
	SpeedMultiplier = T.WireSpeedMultiplier, -- baseRun 대비 와이어 속도 상한 배율
	ReleaseBoostImpulse = T.WireReleaseBoostImpulse, -- 일반/자동 해제 전방 가속 부스트
	PerfectBoostImpulse = T.WirePerfectBoostImpulse, -- 최적 해제 전방 가속 부스트
	BoostMaxMomentum = T.WireBoostMaxMomentum, -- 해제 후 유지 추가 전방 관성 상한
	ReleaseMinVy = T.WireReleaseMinVy, -- 해제 도약 최소 수직 속도
	ReleaseMaxVy = T.WireReleaseMaxVy, -- 해제 도약 최대 수직 속도
	MinHeightAbove = 2.0, -- 앵커가 캐릭터보다 최소 이 높이만큼 위에 있어야 함
	RoofEdgeMinHeight = -2.0, -- 비슷하거나 높은 지붕 처마 끝을 넓게 포착
	MinForward = 0, -- 뒤쪽 앵커 재체결 방지
	PreferredAngle = 38, -- 전방 상단 조준 각도
	AnglePenalty = 0.42, -- 각도 편차 가중치

	-- ★ 허공 와이어 절대 금지 (실제 RoofEdge / WireAnchor 구조물만 체결 가능)
	DynamicEnabled = false,
	MissRange = 20, -- 허공 발사 시 짧게 뻗었다 돌아오는 빗나감 거리
	MissDuration = 0.22, -- 빗나감 연출 지속 시간 (초)
	MissCooldown = 0.28, -- 연속 허공 발사 쿨다운

	HoldToWireDelay = 0.11, -- 점프 후 홀드 시 와이어 시도 지연
	ShootTime = 0.055, -- 갈고리 발사 비행 시간
	Gravity = T.WireGravity,
	PumpAccel = T.WireSwingAccel,
	ReelInPerSecond = 0.28, -- 일반 앵커 줄 감기 비율
	RoofEdgeReelIn = 0.45, -- 높은 지붕 처마 끝 빠른 당겨 올리기 비율
	MinRopeLength = 8,
	MaxSwingSpeed = T.WireMaxSpeed,
	SweetSpotMinDeg = 8, -- 최적 해제 구간 시작 각도
	SweetSpotMaxDeg = 50, -- 최적 해제 구간 종료 각도 (MaxForwardDeg 직전)
	PerfectMinHold = 0.14, -- 최소 스윙 유지 시간
	HitStopDuration = 0, -- 해제 시 0km/h 급정지 현상 제거
	ReleaseBoost = Vector3.new(T.WireReleaseBoostImpulse, T.WireAutoReleaseBoostY, 0),
	PerfectBoost = Vector3.new(T.WirePerfectBoostImpulse, T.WirePerfectBoostY, 0),
	AnchorBonusSpeed = 2, -- 앵커 스냅 시 소폭 추진력
	AutoReleaseOverAnchor = 2.0, -- 앵커 위로 일정 높이 올라가면 자동 해제
	CooldownAfterRelease = 0.14,
}

------------------------------------------------------------------------
-- Camera (client: Camera25D)
------------------------------------------------------------------------
Config.Camera = {
	Distance = T.CameraDistance, -- 2.5D 측면 시야 거리
	Height = 6.5,
	LeftOffsetRatio = 0.30, -- 캐릭터를 화면 좌측 약 30~35% 지점에 배치하는 가로 오프셋 비율
	LookAhead = 0.08, -- 속도에 따른 미세한 추가 전방 리드
	MaxLead = 8,
	FOV = T.BaseFOV,
	MaxFOV = T.MaxFOV,
	FOVBoost = T.MaxFOV - T.BaseFOV, -- 최대 속도/부스트 시 FOV 확장 폭
	WireBoostFOV = T.WireBoostFOV, -- 와이어 해제 부스트 FOV 스파이크
	PositionSmooth = 8.5,
	ShakeDecay = 5.2,
}

------------------------------------------------------------------------
-- Speed lines (client: EffectsController)
------------------------------------------------------------------------
Config.SpeedLines = {
	Enabled = T.SpeedLinesEnabled,
	MaxOpacity = T.SpeedLinesMaxOpacity,
	StartRatio = T.SpeedLinesStartRatio,
	LineCount = 26,
	BoostPulseDecay = 2.6,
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
	WireClink = "rbxasset://sounds/collide.wav",
	WireLatch = "rbxasset://sounds/clickfast.wav",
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
-- Wire 3-stage sounds (SoundId / Volume / PlaybackSpeed 쉽게 교체 가능)
------------------------------------------------------------------------
Config.WireSounds = {
	-- 1) 걸림(Attach): 짧고 경쾌한 금속 갈고리 걸림음 (피치 랜덤 변동)
	Attach = {
		SoundId = "rbxasset://sounds/collide.wav",
		SecondarySoundId = "rbxasset://sounds/clickfast.wav",
		Volume = 0.46,
		SecondaryVolume = 0.34,
		PlaybackSpeed = 2.25,
		SecondaryPlaybackSpeed = 1.92,
		PitchRandomMin = -0.14,
		PitchRandomMax = 0.14,
	},
	-- 2) 스윙 중(Swing): 매달린 동안만 재생되는 바람 가르는 소리 (속도 비례 볼륨/피치 상승, 해제 시 즉시 페이드아웃)
	Swing = {
		SoundId = "rbxasset://sounds/action_falling.mp3",
		Volume = 0.18,
		MaxVolume = 0.54,
		PlaybackSpeed = 0.90,
		MaxPlaybackSpeed = 1.55,
		FadeInTime = 0.08,
		FadeOutTime = 0.14,
	},
	-- 3) 해제(Release): 와이어가 풀리며 도약할 때 나는 가벼운 '슉' 소리
	Release = {
		SoundId = "rbxasset://sounds/swoosh.wav",
		Volume = 0.56,
		PerfectVolume = 0.68,
		PlaybackSpeed = 1.18,
		PerfectPlaybackSpeed = 1.34,
		PitchRandomMin = -0.05,
		PitchRandomMax = 0.06,
	},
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
