--[[
	Themes.lua  (ReplicatedStorage.Modules.Themes)
	Visual themes for the track + lighting presets. Add a new table here and the
	ChunkLibrary / EffectsController will pick it up automatically.
]]

local Themes = {}

Themes.OrientalNight = {
	Id = "OrientalNight",
	DisplayName = "MOONLIT ROOFTOPS",
	Weight = 3,

	-- roofs / buildings
	RoofColor = Color3.fromRGB(44, 52, 78),
	RoofTileColor = Color3.fromRGB(30, 36, 58),
	RoofMaterial = Enum.Material.Slate,
	RidgeColor = Color3.fromRGB(22, 26, 40),
	EaveTipColor = Color3.fromRGB(210, 170, 90),
	WallColor = Color3.fromRGB(96, 44, 36),
	WallMaterial = Enum.Material.WoodPlanks,
	PillarColor = Color3.fromRGB(150, 36, 30),
	BaseColor = Color3.fromRGB(46, 40, 44),
	WindowColors = { Color3.fromRGB(255, 176, 92), Color3.fromRGB(255, 206, 128), Color3.fromRGB(255, 140, 70) },
	AccentColor = Color3.fromRGB(220, 40, 46),
	LanternColor = Color3.fromRGB(255, 110, 50),
	ObstacleColor = Color3.fromRGB(120, 80, 50),
	AnchorStyle = "Lantern",
	AnchorColor = Color3.fromRGB(255, 120, 60),

	-- background
	BackgroundStyle = "Pagoda",
	FarColor = Color3.fromRGB(26, 26, 52),
	MidColor = Color3.fromRGB(34, 30, 58),
	MountainColor = Color3.fromRGB(20, 22, 44),
	FarLightColor = Color3.fromRGB(255, 170, 90),

	-- ambience
	MoonColor = Color3.fromRGB(255, 236, 196),
	ParticleColor = Color3.fromRGB(255, 170, 200), -- falling sakura petals
	Lighting = {
		ClockTime = 0.2,
		Brightness = 1.4,
		Ambient = Color3.fromRGB(58, 50, 96),
		OutdoorAmbient = Color3.fromRGB(86, 76, 140),
		ExposureCompensation = 0.25,
		Atmosphere = {
			Density = 0.34,
			Offset = 0.12,
			Color = Color3.fromRGB(120, 92, 170),
			Decay = Color3.fromRGB(70, 40, 90),
			Glare = 0.4,
			Haze = 1.8,
		},
		ColorCorrection = {
			Brightness = 0.02,
			Contrast = 0.12,
			Saturation = 0.18,
			TintColor = Color3.fromRGB(255, 240, 250),
		},
		Bloom = { Intensity = 0.9, Size = 28, Threshold = 1.15 },
		SunRays = { Intensity = 0.04, Spread = 0.6 },
	},
}

Themes.CyberNeon = {
	Id = "CyberNeon",
	DisplayName = "NEON CITY",
	Weight = 2,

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
	ParticleColor = Color3.fromRGB(0, 230, 255), -- drifting data sparks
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
		Bloom = { Intensity = 1.2, Size = 32, Threshold = 1.05 },
		SunRays = { Intensity = 0.02, Spread = 0.5 },
	},
}

-- Lobby (plaza) uses a warmer, brighter version of the oriental night.
Themes.Lobby = {
	Id = "Lobby",
	DisplayName = "SKY PLAZA",
	Weight = 0,
	MoonColor = Color3.fromRGB(255, 236, 196),
	ParticleColor = Color3.fromRGB(255, 180, 210),
	Lighting = {
		ClockTime = 0.4,
		Brightness = 1.8,
		Ambient = Color3.fromRGB(80, 70, 120),
		OutdoorAmbient = Color3.fromRGB(110, 96, 160),
		ExposureCompensation = 0.35,
		Atmosphere = {
			Density = 0.28,
			Offset = 0.2,
			Color = Color3.fromRGB(150, 110, 190),
			Decay = Color3.fromRGB(90, 60, 110),
			Glare = 0.3,
			Haze = 1.4,
		},
		ColorCorrection = {
			Brightness = 0.03,
			Contrast = 0.1,
			Saturation = 0.2,
			TintColor = Color3.fromRGB(255, 244, 250),
		},
		Bloom = { Intensity = 0.8, Size = 26, Threshold = 1.2 },
		SunRays = { Intensity = 0.04, Spread = 0.6 },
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
	return Themes.OrientalNight
end

function Themes.Get(id: string?): any
	local t = id and Themes[id]
	if type(t) == "table" then
		return t
	end
	return Themes.OrientalNight
end

return Themes
