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
		Color3.fromRGB(224, 156, 84),
		Color3.fromRGB(208, 142, 74),
		Color3.fromRGB(236, 174, 102),
	},
	AccentColor = Color3.fromRGB(172, 46, 40), -- 차분한 전통 단청 홍색
	LanternColor = Color3.fromRGB(242, 168, 86), -- 은은한 주황빛 초롱불
	CheongsaRed = Color3.fromRGB(186, 62, 54), -- 차분한 초롱 홍색
	CheongsaBlue = Color3.fromRGB(64, 114, 168), -- 차분한 초롱 청색
	ObstacleColor = Color3.fromRGB(106, 68, 40),
	AnchorStyle = "PagodaEave",
	AnchorColor = Color3.fromRGB(224, 176, 92),

	-- 2.5D 원경 (어두운 산 능선 + 한옥 기와지붕 실루엣 + 은은한 주황 창문/초롱불)
	BackgroundStyle = "HanokNight",
	FarColor = Color3.fromRGB(28, 32, 50), -- 멀리 보이는 어두운 한옥 누각 실루엣
	MidColor = Color3.fromRGB(40, 44, 64), -- 중경 한옥 지붕 실루엣
	MountainColor = Color3.fromRGB(20, 24, 42), -- 깊은 밤 어두운 산 능선
	FarLightColor = Color3.fromRGB(224, 156, 84), -- 멀리서 은은하게 비치는 주황 창문/초롱불

	-- 깊은 밤하늘 + 커다란 보름달 + 은은한 구름
	MoonColor = Color3.fromRGB(252, 242, 212), -- 맑고 차분한 보름달
	MoonHaloColor = Color3.fromRGB(196, 206, 238), -- 은은한 달무리
	CloudColor = Color3.fromRGB(68, 80, 118), -- 달빛에 살짝 비치는 밤구름
	ParticleColor = Color3.fromRGB(244, 214, 156), -- 밤하늘의 잔잔한 금빛 반딧불
	Lighting = {
		ClockTime = 0.25, -- 깊은 밤하늘 (기와·나무 처마 실루엣이 잘 보이도록 보정)
		Brightness = 1.75,
		Ambient = Color3.fromRGB(54, 60, 88),
		OutdoorAmbient = Color3.fromRGB(84, 94, 128),
		ColorShift_Top = Color3.fromRGB(28, 38, 74),
		ColorShift_Bottom = Color3.fromRGB(52, 44, 58),
		ExposureCompensation = 0.28,
		Atmosphere = {
			Density = 0.26,
			Offset = 0.14,
			Color = Color3.fromRGB(64, 76, 118), -- 깊은 남색 밤안개
			Decay = Color3.fromRGB(24, 28, 52), -- 먹색 수평선 깊이감
			Glare = 0.12,
			Haze = 1.4,
		},
		ColorCorrection = {
			Brightness = 0.03,
			Contrast = 0.1,
			Saturation = 0.08,
			TintColor = Color3.fromRGB(246, 246, 255),
		},
		Bloom = { Intensity = 0.14, Size = 14, Threshold = 1.45 }, -- 눈부신 네온 번짐 대폭 제거
		SunRays = { Intensity = 0.02, Spread = 0.55 },
	},
}

-- 한옥 마당 로비 (달빛 아래 한옥·기와·석등이 또렷하고 아늑하게 보이는 밤 조명)
Themes.Lobby = {
	Id = "Lobby",
	DisplayName = "한옥 마당 로비",
	Weight = 0,
	MoonColor = Color3.fromRGB(252, 242, 214),
	MoonHaloColor = Color3.fromRGB(200, 210, 240),
	CloudColor = Color3.fromRGB(72, 84, 122),
	ParticleColor = Color3.fromRGB(252, 212, 196),
	Lighting = {
		ClockTime = 0.25,
		Brightness = 1.85,
		Ambient = Color3.fromRGB(64, 70, 96),
		OutdoorAmbient = Color3.fromRGB(96, 106, 138),
		ColorShift_Top = Color3.fromRGB(34, 44, 80),
		ColorShift_Bottom = Color3.fromRGB(58, 48, 62),
		ExposureCompensation = 0.3,
		Atmosphere = {
			Density = 0.24,
			Offset = 0.16,
			Color = Color3.fromRGB(70, 84, 128),
			Decay = Color3.fromRGB(28, 32, 56),
			Glare = 0.12,
			Haze = 1.35,
		},
		ColorCorrection = {
			Brightness = 0.03,
			Contrast = 0.09,
			Saturation = 0.1,
			TintColor = Color3.fromRGB(250, 248, 255),
		},
		Bloom = { Intensity = 0.14, Size = 14, Threshold = 1.45 },
		SunRays = { Intensity = 0.02, Spread = 0.55 },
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
