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
	BaseSpeed = 38, -- studs/s at GO
	MaxSpeed = 66, -- speed cap reached after ~90 s
	SpeedRampPerSecond = 0.36, -- gradual acceleration
	JumpPower = 58,
	CoyoteTime = 0.11, -- jump allowed shortly after leaving a ledge
	JumpBuffer = 0.14, -- press shortly before landing still jumps
	MomentumDecay = 16, -- studs/s^2 : how fast swing momentum bleeds back to run speed
	StumbleSpeedMult = 0.55,
	StumbleTime = 0.65,
	BoostRingSpeed = 26,
	ZLockTolerance = 0.35,
}

------------------------------------------------------------------------
-- Wire swing (client: WireController)
------------------------------------------------------------------------
Config.Wire = {
	MaxRange = 85,
	MinHeightAbove = 4, -- anchor must be at least this far above the player
	MinForward = -6, -- anchor may be slightly behind
	PreferredAngle = 48, -- degrees above the forward horizon (spec: ~45)
	AnglePenalty = 0.55, -- score weight for angle deviation
	HoldToWireDelay = 0.17, -- holding after a ground jump auto-fires the wire after this
	ShootTime = 0.075, -- visual travel time of the hook
	GravityMult = 1.12,
	PumpAccel = 30, -- forward tangential push while swinging (the "손맛")
	ReelInPerSecond = 0.07, -- rope shortens slightly => tighter, faster arc
	MinRopeLength = 10,
	MaxSwingSpeed = 120,
	ReleaseBoost = Vector3.new(9, 22, 0), -- added on release
	AutoReleaseOverAnchor = 1.5, -- auto-release when the player rises above anchor (+studs)
	CooldownAfterRelease = 0.08,
}

------------------------------------------------------------------------
-- Camera (client: Camera25D)
------------------------------------------------------------------------
Config.Camera = {
	Distance = 44, -- Z offset (spec: +30~40, a bit wider for the 3D backdrop)
	Height = 6,
	LookAhead = 0.28, -- seconds of velocity to lead
	MaxLead = 18,
	FOV = 52,
	FOVBoost = 14, -- extra FOV at max speed
	PositionSmooth = 9,
	ShakeDecay = 4.5,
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
