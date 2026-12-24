--[[
	Themes.lua  (ReplicatedStorage.Modules.Themes)
	Visual themes for the track + lighting presets. Add a new table here and the
	ChunkLibrary / EffectsController will pick it up automatically.
]]

local Themes = {}

Themes.SunsetCity = {
	Id = "SunsetCity",
	DisplayName = "노을 네온 옥상",
	Weight = 8,

	-- Concrete rooftops, high-contrast safety ledges & cyan/magenta neon trims
	RoofColor = Color3.fromRGB(122, 122, 132), -- weathered grey concrete roof top
	RoofTileColor = Color3.fromRGB(88, 86, 98), -- parapet rim concrete
	RoofMaterial = Enum.Material.Concrete,
	RidgeColor = Color3.fromRGB(0, 236, 255), -- cyan neon trim
	EaveTipColor = Color3.fromRGB(255, 62, 212), -- magenta neon trim
	HazardYellow = Color3.fromRGB(255, 208, 42), -- yellow ledge safety stripe
	WallColor = Color3.fromRGB(86, 78, 96), -- dusk concrete building facade
	WallMaterial = Enum.Material.Concrete,
	PillarColor = Color3.fromRGB(62, 58, 74),
	BaseColor = Color3.fromRGB(54, 46, 68),
	CraneColor = Color3.fromRGB(186, 114, 62), -- sunset-lit tower crane steel
	WindowColors = { Color3.fromRGB(255, 198, 116), Color3.fromRGB(255, 174, 88), Color3.fromRGB(178, 224, 255) },
	NeonColors = { Color3.fromRGB(0, 236, 255), Color3.fromRGB(255, 62, 212) },
	AccentColor = Color3.fromRGB(255, 62, 212),
	LanternColor = Color3.fromRGB(0, 236, 255),
	ObstacleColor = Color3.fromRGB(84, 86, 98),
	AnchorStyle = "TowerCrane",
	AnchorColor = Color3.fromRGB(0, 236, 255),

	-- 2.5D sunset cityscape backdrop
	BackgroundStyle = "SunsetCity",
	FarColor = Color3.fromRGB(54, 38, 66), -- dark dusk skyscraper silhouette
	MidColor = Color3.fromRGB(76, 56, 86), -- midground city apartments
	MountainColor = Color3.fromRGB(40, 28, 56), -- far skyline silhouettes
	FarLightColor = Color3.fromRGB(255, 204, 128), -- warm lit office windows

	-- ambience
	MoonColor = Color3.fromRGB(255, 166, 96), -- glowing sunset sun near horizon
	MoonHaloColor = Color3.fromRGB(255, 112, 168),
	CloudColor = Color3.fromRGB(234, 146, 168),
	ParticleColor = Color3.fromRGB(255, 176, 224), -- soft twilight embers/sparks
	Lighting = {
		ClockTime = 18.08, -- purple & orange sunset/dusk
		Brightness = 1.85,
		Ambient = Color3.fromRGB(92, 68, 108),
		OutdoorAmbient = Color3.fromRGB(142, 98, 128),
		ColorShift_Top = Color3.fromRGB(148, 92, 186),
		ColorShift_Bottom = Color3.fromRGB(255, 144, 92),
		ExposureCompensation = 0.25,
		Atmosphere = {
			Density = 0.34,
			Offset = 0.14,
			Color = Color3.fromRGB(224, 134, 152), -- warm orange-pink dusk sky haze
			Decay = Color3.fromRGB(92, 52, 122), -- deep purple twilight mist
			Glare = 0.55,
			Haze = 2.0,
		},
		ColorCorrection = {
			Brightness = 0.02,
			Contrast = 0.12,
			Saturation = 0.2,
			TintColor = Color3.fromRGB(255, 240, 246),
		},
		Bloom = { Intensity = 0.52, Size = 24, Threshold = 1.18 }, -- soft subtle neon bloom
		SunRays = { Intensity = 0.08, Spread = 0.72 },
	},
}

Themes.OrientalNight = {
	Id = "OrientalNight",
	DisplayName = "달빛 한옥 지붕",
	Weight = 0, -- kept for modular theme extensibility

	RoofColor = Color3.fromRGB(54, 58, 68),
	RoofTileColor = Color3.fromRGB(38, 42, 52),
	RoofMaterial = Enum.Material.Slate,
	RidgeColor = Color3.fromRGB(232, 230, 224),
	EaveTipColor = Color3.fromRGB(240, 236, 228),
	TimberColor = Color3.fromRGB(64, 40, 28),
	WallColor = Color3.fromRGB(228, 222, 210),
	WallMaterial = Enum.Material.SmoothPlastic,
	PillarColor = Color3.fromRGB(62, 38, 26),
	PagodaRed = Color3.fromRGB(168, 36, 30),
	BaseColor = Color3.fromRGB(116, 112, 106),
	WindowColors = { Color3.fromRGB(255, 188, 96), Color3.fromRGB(255, 214, 132), Color3.fromRGB(255, 152, 66) },
	AccentColor = Color3.fromRGB(214, 44, 46),
	LanternColor = Color3.fromRGB(255, 136, 56),
	ObstacleColor = Color3.fromRGB(112, 72, 42),
	AnchorStyle = "PagodaEave",
	AnchorColor = Color3.fromRGB(255, 176, 72),

	BackgroundStyle = "Pagoda",
	FarColor = Color3.fromRGB(40, 24, 34),
	MidColor = Color3.fromRGB(50, 44, 62),
	MountainColor = Color3.fromRGB(22, 26, 48),
	FarLightColor = Color3.fromRGB(255, 166, 62),

	MoonColor = Color3.fromRGB(255, 242, 210),
	ParticleColor = Color3.fromRGB(255, 184, 212),
	Lighting = {
		ClockTime = 0.25,
		Brightness = 2.0,
		Ambient = Color3.fromRGB(72, 76, 114),
		OutdoorAmbient = Color3.fromRGB(108, 118, 166),
		ExposureCompensation = 0.35,
		Atmosphere = {
			Density = 0.28,
			Offset = 0.16,
			Color = Color3.fromRGB(122, 132, 186),
			Decay = Color3.fromRGB(58, 48, 86),
			Glare = 0.45,
			Haze = 1.6,
		},
		ColorCorrection = {
			Brightness = 0.03,
			Contrast = 0.14,
			Saturation = 0.16,
			TintColor = Color3.fromRGB(255, 248, 242),
		},
		Bloom = { Intensity = 0.65, Size = 24, Threshold = 1.18 },
		SunRays = { Intensity = 0.05, Spread = 0.65 },
	},
}

Themes.CyberNeon = {
	Id = "CyberNeon",
	DisplayName = "심야 네온 시티",
	Weight = 0, -- kept for modular theme extensibility

	RoofColor = Color3.fromRGB(28, 30, 40),
	RoofTileColor = Color3.fromRGB(40, 44, 58),
	RoofMaterial = Enum.Material.DiamondPlate,
	RidgeColor = Color3.fromRGB(0, 230, 255),
	EaveTipColor = Color3.fromRGB(255, 50, 200),
	WallColor = Color3.fromRGB(24, 26, 36),
	WallMaterial = Enum.Material.Metal,
	PillarColor = Color3.fromRGB(50, 54, 70),
	BaseColor = Color3.fromRGB(18, 18, 26),
	WindowColors = { Color3.fromRGB(0, 230, 255), Color3.fromRGB(255, 50, 200), Color3.fromRGB(150, 90, 255) },
	AccentColor = Color3.fromRGB(255, 40, 180),
	LanternColor = Color3.fromRGB(0, 220, 255),
	ObstacleColor = Color3.fromRGB(70, 74, 90),
	AnchorStyle = "Drone",
	AnchorColor = Color3.fromRGB(0, 240, 255),

	BackgroundStyle = "Skyscraper",
	FarColor = Color3.fromRGB(16, 14, 34),
	MidColor = Color3.fromRGB(22, 20, 44),
	MountainColor = Color3.fromRGB(12, 10, 26),
	FarLightColor = Color3.fromRGB(0, 220, 255),

	MoonColor = Color3.fromRGB(255, 120, 230),
	ParticleColor = Color3.fromRGB(0, 230, 255),
	Lighting = {
		ClockTime = 0,
		Brightness = 1,
		Ambient = Color3.fromRGB(40, 30, 80),
		OutdoorAmbient = Color3.fromRGB(70, 50, 130),
		ExposureCompensation = 0.2,
		Atmosphere = {
			Density = 0.38,
			Offset = 0.1,
			Color = Color3.fromRGB(120, 40, 170),
			Decay = Color3.fromRGB(20, 60, 120),
			Glare = 0.6,
			Haze = 2.2,
		},
		ColorCorrection = {
			Brightness = 0.02,
			Contrast = 0.18,
			Saturation = 0.3,
			TintColor = Color3.fromRGB(240, 235, 255),
		},
		Bloom = { Intensity = 0.65, Size = 26, Threshold = 1.15 },
		SunRays = { Intensity = 0.02, Spread = 0.5 },
	},
}

-- Lobby (Sky Plaza) glows in the same purple-orange sunset dusk
Themes.Lobby = {
	Id = "Lobby",
	DisplayName = "스카이 플라자",
	Weight = 0,
	MoonColor = Color3.fromRGB(255, 178, 108),
	MoonHaloColor = Color3.fromRGB(255, 126, 176),
	CloudColor = Color3.fromRGB(236, 156, 176),
	ParticleColor = Color3.fromRGB(255, 186, 220),
	Lighting = {
		ClockTime = 18.02,
		Brightness = 2.0,
		Ambient = Color3.fromRGB(102, 78, 120),
		OutdoorAmbient = Color3.fromRGB(154, 112, 140),
		ColorShift_Top = Color3.fromRGB(154, 104, 194),
		ColorShift_Bottom = Color3.fromRGB(255, 152, 102),
		ExposureCompensation = 0.3,
		Atmosphere = {
			Density = 0.28,
			Offset = 0.18,
			Color = Color3.fromRGB(228, 142, 160),
			Decay = Color3.fromRGB(100, 60, 126),
			Glare = 0.45,
			Haze = 1.6,
		},
		ColorCorrection = {
			Brightness = 0.03,
			Contrast = 0.1,
			Saturation = 0.18,
			TintColor = Color3.fromRGB(255, 244, 248),
		},
		Bloom = { Intensity = 0.5, Size = 22, Threshold = 1.2 },
		SunRays = { Intensity = 0.07, Spread = 0.7 },
	},
}

function Themes.Pick(rng: Random?): any
	local r = rng or Random.new()
	local pool = {}
	local total = 0
	for _, theme in pairs(Themes) do
		if type(theme) == "table" and (theme.Weight or 0) > 0 then
			table.insert(pool, theme)
			total += theme.Weight
		end
	end
	table.sort(pool, function(a, b)
		return a.Id < b.Id
	end)
	local roll = r:NextNumber() * total
	for _, theme in ipairs(pool) do
		roll -= theme.Weight
		if roll <= 0 then
			return theme
		end
	end
	return Themes.SunsetCity
end

function Themes.Get(id: string?): any
	local t = id and Themes[id]
	if type(t) == "table" then
		return t
	end
	return Themes.SunsetCity
end

return Themes
