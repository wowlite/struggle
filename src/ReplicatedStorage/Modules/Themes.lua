--[[
	Themes.lua  (ReplicatedStorage.Modules.Themes)
	Visual themes for the track + lighting presets. Add a new table here and the
	ChunkLibrary / EffectsController will pick it up automatically.
]]

local Themes = {}

Themes.OrientalNight = {
	Id = "OrientalNight",
	DisplayName = "HANOK MOONLIT ROOFS",
	Weight = 5,

	-- Hanok roofs & high-contrast traditional walls (inspired by Korean Hanok reference)
	RoofColor = Color3.fromRGB(54, 58, 68), -- crisp charcoal Giwa ridge (clear landing silhouette)
	RoofTileColor = Color3.fromRGB(38, 42, 52), -- deep charcoal Giwa tiles
	RoofMaterial = Enum.Material.Slate,
	RidgeColor = Color3.fromRGB(232, 230, 224), -- bright lime-plaster ridge & white Mangwa caps!
	EaveTipColor = Color3.fromRGB(240, 236, 228), -- crisp white/ivory eave ornaments
	TimberColor = Color3.fromRGB(64, 40, 28), -- rich dark walnut Hanok beams
	WallColor = Color3.fromRGB(228, 222, 210), -- warm ivory Hanok plaster wall (strong contrast vs dark roof!)
	WallMaterial = Enum.Material.SmoothPlastic,
	PillarColor = Color3.fromRGB(62, 38, 26), -- dark timber columns
	PagodaRed = Color3.fromRGB(168, 36, 30), -- deep lacquer vermilion for Pagoda towers
	BaseColor = Color3.fromRGB(116, 112, 106), -- weathered carved granite foundation
	WindowColors = { Color3.fromRGB(255, 188, 96), Color3.fromRGB(255, 214, 132), Color3.fromRGB(255, 152, 66) },
	AccentColor = Color3.fromRGB(214, 44, 46), -- Dancheong vermilion
	LanternColor = Color3.fromRGB(255, 136, 56), -- warm lantern amber
	ObstacleColor = Color3.fromRGB(112, 72, 42),
	AnchorStyle = "PagodaEave",
	AnchorColor = Color3.fromRGB(255, 176, 72),

	-- 3D parallax background
	BackgroundStyle = "Pagoda",
	FarColor = Color3.fromRGB(40, 24, 34),
	MidColor = Color3.fromRGB(50, 44, 62),
	MountainColor = Color3.fromRGB(22, 26, 48),
	FarLightColor = Color3.fromRGB(255, 166, 62), -- glowing golden pagoda tiers

	-- ambience
	MoonColor = Color3.fromRGB(255, 242, 210),
	ParticleColor = Color3.fromRGB(255, 184, 212), -- drifting sakura petals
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
		Bloom = { Intensity = 0.85, Size = 28, Threshold = 1.15 },
		SunRays = { Intensity = 0.05, Spread = 0.65 },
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
