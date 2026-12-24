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
		Name = "2x Coins",
		Description = "Double every coin you earn. Forever.",
		Icon = "💰",
		Colors = { Color3.fromRGB(255, 214, 64), Color3.fromRGB(255, 140, 26) },
	},
	CoinMagnet = {
		Id = 0,
		Price = 149,
		Name = "Coin Magnet",
		Description = "Coins fly into your pockets from far away.",
		Icon = "🧲",
		Colors = { Color3.fromRGB(255, 82, 120), Color3.fromRGB(140, 60, 255) },
	},
	VIP = {
		Id = 0,
		Price = 349,
		Name = "VIP",
		Description = "Golden VIP title, +35 bonus coins every race and the exclusive Golden Emperor wire.",
		Icon = "👑",
		Colors = { Color3.fromRGB(255, 230, 120), Color3.fromRGB(214, 150, 20) },
	},
}

Config.Products = {
	Revive = {
		Id = 0,
		Price = 25,
		Name = "Instant Revive",
		Description = "Back on the roof instantly. Once per race.",
		Icon = "💖",
		Colors = { Color3.fromRGB(255, 90, 140), Color3.fromRGB(255, 40, 80) },
	},
	ServerBoost = {
		Id = 0,
		Price = 99,
		Name = "Server 2x Coins",
		Description = "Everyone in the server earns 2x coins for 10 minutes. Fireworks included!",
		Icon = "🎆",
		Duration = 600,
		Colors = { Color3.fromRGB(90, 220, 255), Color3.fromRGB(60, 90, 255) },
	},
	CoinsSmall = {
		Id = 0,
		Price = 49,
		Name = "Pouch of Coins",
		Description = "+1,000 coins",
		Icon = "🪙",
		Coins = 1000,
		Colors = { Color3.fromRGB(255, 214, 64), Color3.fromRGB(230, 150, 30) },
	},
	CoinsLarge = {
		Id = 0,
		Price = 199,
		Name = "Chest of Coins",
		Description = "+5,500 coins",
		Icon = "💎",
		Coins = 5500,
		Colors = { Color3.fromRGB(120, 255, 200), Color3.fromRGB(20, 170, 140) },
	},
	MythicCrate = {
		Id = 0,
		Price = 79,
		Name = "Dragon Crate",
		Description = "Premium crate with boosted Legendary & Mythic odds.",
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
