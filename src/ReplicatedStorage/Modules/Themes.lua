--[[
	Themes.lua  (ReplicatedStorage.Modules.Themes)
	원작 '고군분투' 느낌의 깊은 밤하늘 + 보름달 + 전통 한옥 기와지붕 테마 프리셋.
	(현대 도시·네온 테마를 모두 제거하고 전통 먹색/남색 밤하늘과 따뜻한 초롱불 톤으로 통일)
]]

local Themes = {}

Themes.OrientalNight = {
	Id = "OrientalNight",
	DisplayName = "달빛 한옥 기와",
	Weight = 10,

	-- 전통 한옥 기와지붕(회색/먹색 기와, 나무 서까래, 따뜻한 회벽, 화강암 돌기단)
	RoofColor = Color3.fromRGB(56, 60, 72), -- 밟고 달리는 먹색 기와 상판
	RoofTileColor = Color3.fromRGB(38, 42, 54), -- 깊은 먹회색 기와 경사면
	RoofMaterial = Enum.Material.Slate,
	RidgeColor = Color3.fromRGB(224, 222, 214), -- 처마/용마루 밝은 회백색 구분선 (점프 타이밍 시인성)
	EaveTipColor = Color3.fromRGB(236, 230, 216), -- 처마 끝단 밝은 톤 하이라이트
	TimberColor = Color3.fromRGB(68, 42, 28), -- 짙은 호두나무 서까래 & 대들보
	RafterColor = Color3.fromRGB(98, 62, 38), -- 서까래 끝단 따뜻한 목재 톤
	WallColor = Color3.fromRGB(222, 216, 202), -- 전통 한옥 회벽 (지붕과 뚜렷한 대비)
	WallMaterial = Enum.Material.SmoothPlastic,
	PillarColor = Color3.fromRGB(62, 36, 24),
	PagodaRed = Color3.fromRGB(162, 36, 32), -- 전통 단청 주홍빛 기둥
	BaseColor = Color3.fromRGB(110, 108, 106), -- 화강암 돌기단 석축
	WindowColors = {
		Color3.fromRGB(255, 178, 84),
		Color3.fromRGB(255, 198, 108),
		Color3.fromRGB(246, 146, 58),
	},
	AccentColor = Color3.fromRGB(196, 44, 42), -- 단청 홍색
	LanternColor = Color3.fromRGB(255, 162, 72), -- 따뜻한 주황빛 초롱불
	CheongsaRed = Color3.fromRGB(224, 62, 54), -- 청사초롱 홍색
	CheongsaBlue = Color3.fromRGB(56, 128, 206), -- 청사초롱 청색
	ObstacleColor = Color3.fromRGB(106, 68, 40),
	AnchorStyle = "PagodaEave",
	AnchorColor = Color3.fromRGB(255, 182, 78),

	-- 2.5D 원경 (어두운 산 능선 + 한옥 기와지붕 실루엣 + 따뜻한 주황 창문/초롱불)
	BackgroundStyle = "HanokNight",
	FarColor = Color3.fromRGB(24, 26, 44), -- 멀리 보이는 어두운 한옥 누각 실루엣
	MidColor = Color3.fromRGB(34, 36, 54), -- 중경 한옥 지붕 실루엣
	MountainColor = Color3.fromRGB(16, 20, 38), -- 깊은 밤 어두운 산 능선
	FarLightColor = Color3.fromRGB(255, 166, 68), -- 멀리서 반짝이는 따뜻한 주황 창문/초롱불

	-- 깊은 밤하늘 + 커다란 보름달 + 은은한 구름
	MoonColor = Color3.fromRGB(255, 244, 206), -- 맑고 커다란 보름달
	MoonHaloColor = Color3.fromRGB(218, 224, 255), -- 은은한 달무리
	CloudColor = Color3.fromRGB(82, 94, 136), -- 달빛에 살짝 비치는 밤구름
	ParticleColor = Color3.fromRGB(255, 214, 140), -- 밤하늘에 은은히 흩날리는 금빛 반딧불/꽃잎
	Lighting = {
		ClockTime = 0.2, -- 깊은 밤하늘 (어두운 남색/먹색 톤)
		Brightness = 1.45,
		Ambient = Color3.fromRGB(38, 44, 72),
		OutdoorAmbient = Color3.fromRGB(58, 68, 108),
		ColorShift_Top = Color3.fromRGB(22, 32, 66),
		ColorShift_Bottom = Color3.fromRGB(46, 36, 52),
		ExposureCompensation = 0.22,
		Atmosphere = {
			Density = 0.32,
			Offset = 0.14,
			Color = Color3.fromRGB(56, 70, 118), -- 깊은 남색 밤안개
			Decay = Color3.fromRGB(20, 24, 48), -- 먹색 수평선 깊이감
			Glare = 0.3,
			Haze = 1.85,
		},
		ColorCorrection = {
			Brightness = 0.02,
			Contrast = 0.12,
			Saturation = 0.12,
			TintColor = Color3.fromRGB(244, 246, 255),
		},
		Bloom = { Intensity = 0.46, Size = 22, Threshold = 1.18 }, -- 보름달·초롱불만 은은하게 빛남
		SunRays = { Intensity = 0.04, Spread = 0.65 },
	},
}

-- 달빛 광장 (로비도 동일한 고요한 달밤 한옥 분위기)
Themes.Lobby = {
	Id = "Lobby",
	DisplayName = "달빛 광장",
	Weight = 0,
	MoonColor = Color3.fromRGB(255, 244, 210),
	MoonHaloColor = Color3.fromRGB(220, 226, 255),
	CloudColor = Color3.fromRGB(88, 100, 144),
	ParticleColor = Color3.fromRGB(255, 206, 220),
	Lighting = {
		ClockTime = 0.22,
		Brightness = 1.65,
		Ambient = Color3.fromRGB(50, 56, 86),
		OutdoorAmbient = Color3.fromRGB(76, 86, 128),
		ColorShift_Top = Color3.fromRGB(28, 38, 76),
		ColorShift_Bottom = Color3.fromRGB(54, 42, 60),
		ExposureCompensation = 0.28,
		Atmosphere = {
			Density = 0.28,
			Offset = 0.16,
			Color = Color3.fromRGB(68, 82, 132),
			Decay = Color3.fromRGB(24, 28, 54),
			Glare = 0.3,
			Haze = 1.6,
		},
		ColorCorrection = {
			Brightness = 0.03,
			Contrast = 0.1,
			Saturation = 0.14,
			TintColor = Color3.fromRGB(248, 248, 255),
		},
		Bloom = { Intensity = 0.44, Size = 20, Threshold = 1.2 },
		SunRays = { Intensity = 0.04, Spread = 0.65 },
	},
}

function Themes.Pick(_rng: Random?): any
	return Themes.OrientalNight
end

function Themes.Get(id: string?): any
	if id == "Lobby" then
		return Themes.Lobby
	end
	return Themes.OrientalNight
end

return Themes
