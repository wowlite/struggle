--!strict
--[[
	Config.lua  (ReplicatedStorage.Modules.Config)
	Every tuning number of WIRE RUSH lives here: movement feel, wire physics,
	camera, track, match loop, rewards and monetization IDs/prices.

	>>> Before publishing: replace every `Id = 0` in GamePasses / Products with
	    your real IDs from the Creator Dashboard. While an Id is 0 and you are in
	    Studio (TestPurchasesInStudio = true) purchases are granted for free so
	    the full flow can be tested.
]]

local Config = {}

Config.GameName = "WIRE RUSH"
Config.Version = "1.0.0"

------------------------------------------------------------------------
-- Movement (client: WireController)
------------------------------------------------------------------------
Config.Movement = {
	BaseSpeed = 44, -- brisk Gogunbuntu roof-running tempo
	MaxSpeed = 78, -- top speed cap
	SpeedRampPerSecond = 0.42, -- gradual acceleration
	JumpPower = 62,
	CoyoteTime = 0.12, -- jump allowed shortly after leaving a ledge
	JumpBuffer = 0.16, -- press shortly before landing still jumps
	MomentumDecay = 9.5, -- studs/s^2 on ground (keeps release momentum alive!)
	AirMomentumDecay = 2.4, -- studs/s^2 in air (soar across rooftops!)
	StumbleSpeedMult = 0.55,
	StumbleTime = 0.55,
	BoostRingSpeed = 30,
	ZLockTolerance = 0.35,
}

------------------------------------------------------------------------
-- Wire swing (client: WireController)
------------------------------------------------------------------------
Config.Wire = {
	MaxRange = 88,
	MinHeightAbove = 3, -- anchor must be at least this far above the player
	MinForward = -6, -- anchor may be slightly behind
	PreferredAngle = 46, -- degrees above the forward horizon (~45 deg)
	AnglePenalty = 0.5, -- score weight for angle deviation
	-- Dynamic sky/eave grapple when no static WireAnchor is nearby (Gogunbuntu feel!)
	DynamicEnabled = true,
	DynamicRange = 34, -- rope length for mid-air dynamic grapple
	DynamicAngle = 48, -- launch angle forward-up (degrees)
	HoldToWireDelay = 0.095, -- snappy jump->hold auto-grapple
	ShootTime = 0.045, -- razor-fast hook zip
	Gravity = 165, -- tuned pendulum gravity (no double-gravity drag!)
	PumpAccel = 56, -- strong tangential swing whip while holding
	ReelInPerSecond = 0.14, -- rope tightens to whip you upward faster
	MinRopeLength = 12,
	MaxSwingSpeed = 138,
	SweetSpotMinDeg = 6, -- angle past straight-down where upward sling feels best
	SweetSpotMaxDeg = 72,
	PerfectMinHold = 0.16, -- minimum swing hold before sweet-spot release counts as Perfect
	HitStopDuration = 0.032, -- micro impact freeze-frame on Perfect release!
	ReleaseBoost = Vector3.new(14, 24, 0), -- normal release pop
	PerfectBoost = Vector3.new(26, 32, 0), -- explosive sweet-spot slingshot!
	AnchorBonusSpeed = 8, -- extra speed when snapping onto a glowing WireAnchor
	AutoReleaseOverAnchor = 3.5, -- auto-release when whipped high above anchor
	CooldownAfterRelease = 0.05,
}

------------------------------------------------------------------------
-- Camera (client: Camera25D)
------------------------------------------------------------------------
Config.Camera = {
	Distance = 46, -- Z offset for sweeping 2.5D depth
	Height = 6.5,
	LookAhead = 0.3, -- seconds of velocity to lead
	MaxLead = 22,
	FOV = 54,
	FOVBoost = 16, -- extra FOV at max speed
	PositionSmooth = 10,
	ShakeDecay = 5.2,
}

------------------------------------------------------------------------
-- Track
------------------------------------------------------------------------
Config.Track = {
	LengthStuds = 3000, -- ~1,500 m
	StudsPerMeter = 2,
	StartX = 0,
	RoofY = 0,
	FallY = -30, -- spec: below -30 => fall
	Depth = 26, -- roof depth on Z
	SafeZ = 0,
	BackgroundEnabled = true,
}

------------------------------------------------------------------------
-- Match loop (server: MatchManager)
------------------------------------------------------------------------
Config.Match = {
	MinPlayers = 1,
	Intermission = 15,
	Countdown = 3,
	RaceMaxTime = 90,
	AfterFirstFinish = 15,
	ResultsTime = 8,
	MinPlayersForWin = 2, -- solo races do not count as wins (anti-farm)
	HUDBroadcastRate = 0.25,
}

------------------------------------------------------------------------
-- Rewards / coins
------------------------------------------------------------------------
Config.Rewards = {
	Placement = { 150, 90, 60 }, -- 1st/2nd/3rd
	Finish = 30,
	Participation = 8,
	VIPBonus = 35,
	CoinValue = 1,
	BonusCoinValue = 5, -- 고득점 보너스 코인 (공중 와이어 구간)
	BoostCoinValue = 3, -- 부스트 코인 (짧은 가속 + 3코인)
	BoostCoinSpeed = 16, -- 부스트 코인 획득 시 짧은 가속량
	ComboWindow = 1.35, -- seconds between coins to keep a combo
	ComboStep = 10, -- every N combo...
	ComboBonus = 5, -- ...grants this bonus
}

Config.Coin = {
	PickupRadius = 5.5,
	MagnetRadius = 24,
	ServerTolerance = 16, -- extra leeway for latency
	SpinSpeed = 3.2,
}

------------------------------------------------------------------------
-- Revive
------------------------------------------------------------------------
Config.Revive = {
	Window = 7, -- seconds the "Instant Revive" popup stays open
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
		Name = "코인 2배",
		Description = "획득하는 모든 코인이 영구적으로 2배가 됩니다.",
		Icon = "💰",
		Colors = { Color3.fromRGB(255, 214, 64), Color3.fromRGB(255, 140, 26) },
	},
	CoinMagnet = {
		Id = 0,
		Price = 149,
		Name = "코인 자석",
		Description = "주변의 코인을 멀리서도 자동으로 끌어당겨 획득합니다.",
		Icon = "🧲",
		Colors = { Color3.fromRGB(255, 82, 120), Color3.fromRGB(140, 60, 255) },
	},
	VIP = {
		Id = 0,
		Price = 349,
		Name = "VIP 패스",
		Description = "황금 VIP 칭호, 매 레이스 +35 보너스 코인, 전용 '황금 황제' 와이어 스킨 지급!",
		Icon = "👑",
		Colors = { Color3.fromRGB(255, 230, 120), Color3.fromRGB(214, 150, 20) },
	},
}

Config.Products = {
	Revive = {
		Id = 0,
		Price = 25,
		Name = "즉시 부활",
		Description = "추락 시 옥상 위로 즉시 복귀합니다. (레이스당 1회)",
		Icon = "💖",
		Colors = { Color3.fromRGB(255, 90, 140), Color3.fromRGB(255, 40, 80) },
	},
	ServerBoost = {
		Id = 0,
		Price = 99,
		Name = "서버 코인 2배",
		Description = "10분간 서버의 모든 유저 코인 2배 적용 + 광장 폭죽쇼!",
		Icon = "🎆",
		Duration = 600,
		Colors = { Color3.fromRGB(90, 220, 255), Color3.fromRGB(60, 90, 255) },
	},
	CoinsSmall = {
		Id = 0,
		Price = 49,
		Name = "코인 주머니",
		Description = "+1,000 코인 즉시 지급",
		Icon = "🪙",
		Coins = 1000,
		Colors = { Color3.fromRGB(255, 214, 64), Color3.fromRGB(230, 150, 30) },
	},
	CoinsLarge = {
		Id = 0,
		Price = 199,
		Name = "코인 보물상자",
		Description = "+5,500 코인 즉시 지급",
		Icon = "💎",
		Coins = 5500,
		Colors = { Color3.fromRGB(120, 255, 200), Color3.fromRGB(20, 170, 140) },
	},
	MythicCrate = {
		Id = 0,
		Price = 79,
		Name = "드래곤 상자",
		Description = "전설·신화 등급 확률이 대폭 상승한 프리미엄 뽑기 상자!",
		Icon = "🐉",
		Colors = { Color3.fromRGB(255, 70, 70), Color3.fromRGB(150, 20, 220) },
	},
}

------------------------------------------------------------------------
-- Data
------------------------------------------------------------------------
Config.Data = {
	ProfileStore = "WireRush_Profile_v1",
	WinsStore = "WireRush_Wins_v1",
	DonationStore = "WireRush_Robux_v1",
	AutoSaveInterval = 120,
}

Config.Statues = {
	RefreshInterval = 90,
}

------------------------------------------------------------------------
-- Built-in sounds (rbxasset:// ships with every client; swap for your own asset ids)
------------------------------------------------------------------------
Config.Sounds = {
	Coin = "rbxasset://sounds/electronicpingshort.wav",
	Wire = "rbxasset://sounds/swordlunge.wav",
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
	Countdown = "Countdown",
	Racing = "Racing",
	Fallen = "Fallen",
	Finished = "Finished",
	Eliminated = "Eliminated",
}

return Config
