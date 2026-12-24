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

	-- 전통 한옥 기와지붕(달빛을 받아 또렷한 밝은 청회색~은회색 기와, 나무 서까래, 따뜻한 회벽)
	RoofColor = Color3.fromRGB(136, 154, 182), -- 밟고 달리는 밝은 청회색 기와 상판
	RoofTileColor = Color3.fromRGB(92, 110, 140), -- 달빛 반사되는 은회색/청회색 기와 경사면
	RoofMaterial = Enum.Material.Slate,
	RidgeColor = Color3.fromRGB(218, 230, 246), -- 처마/용마루 밝은 은백색 구분선 (점프 타이밍 시인성)
	EaveTipColor = Color3.fromRGB(228, 236, 248), -- 처마 끝단 밝은 하이라이트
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

	-- 2.5D 원경 (짙은 남색 산 능선 + 한옥 기와지붕 실루엣 + 은은한 주황 창문/초롱불)
	BackgroundStyle = "HanokNight",
	FarColor = Color3.fromRGB(24, 38, 70), -- 멀리 보이는 짙은 남색 한옥 누각 실루엣
	MidColor = Color3.fromRGB(32, 48, 82), -- 중경 남청색 한옥 지붕 실루엣
	MountainColor = Color3.fromRGB(18, 30, 58), -- 푸른 달밤 깊은 산 능선
	FarLightColor = Color3.fromRGB(224, 156, 84), -- 멀리서 은은하게 비치는 주황 창문/초롱불

	-- 선명한 푸른 달밤 하늘 + 깔끔한 보름달 1개 + 은은한 구름
	MoonColor = Color3.fromRGB(248, 242, 218), -- 맑고 은은한 단일 보름달
	MoonHaloColor = Color3.fromRGB(196, 206, 238), -- (호환 유지용)
	CloudColor = Color3.fromRGB(76, 106, 158), -- 푸른 달밤에 녹아드는 은은한 구름
	ParticleColor = Color3.fromRGB(244, 214, 156), -- 밤하늘의 잔잔한 금빛 반딧불
	Lighting = {
		ClockTime = 21.2, -- 완전 암흑이 아닌 선명한 푸른 달밤
		Brightness = 2.35,
		Ambient = Color3.fromRGB(98, 120, 158),
		OutdoorAmbient = Color3.fromRGB(110, 134, 176),
		ColorShift_Top = Color3.fromRGB(154, 192, 246),
		ColorShift_Bottom = Color3.fromRGB(52, 72, 112),
		ExposureCompensation = 0.32,
		Atmosphere = {
			Density = 0.28,
			Offset = 0.18,
			Color = Color3.fromRGB(48, 80, 140), -- 짙은 남색~푸른 달빛 안개
			Decay = Color3.fromRGB(20, 36, 76), -- 푸른 수평선 깊이감
			Glare = 0.08,
			Haze = 1.65,
		},
		ColorCorrection = {
			Brightness = 0.04,
			Contrast = 0.12,
			Saturation = 0.14,
			TintColor = Color3.fromRGB(238, 246, 255),
		},
		Bloom = { Intensity = 0.10, Size = 12, Threshold = 1.45 }, -- 눈부신 네온 번짐 방지
		SunRays = { Intensity = 0, Spread = 0.4 },
	},
}

-- 한옥 마당 로비 (달빛 아래 한옥·기와·석등이 또렷하고 아늑하게 보이는 밤 조명)
Themes.Lobby = {
	Id = "Lobby",
	DisplayName = "한옥 마당 로비",
	Weight = 0,
	MoonColor = Color3.fromRGB(246, 236, 206),
	MoonHaloColor = Color3.fromRGB(200, 210, 240),
	CloudColor = Color3.fromRGB(52, 58, 80),
	ParticleColor = Color3.fromRGB(252, 212, 196),
	Lighting = {
		ClockTime = 0.25,
		Brightness = 1.85,
		Ambient = Color3.fromRGB(64, 70, 96),
		OutdoorAmbient = Color3.fromRGB(68, 72, 88),
		ColorShift_Top = Color3.fromRGB(18, 22, 36),
		ColorShift_Bottom = Color3.fromRGB(58, 48, 62),
		ExposureCompensation = 0.3,
		Atmosphere = {
			Density = 0.18,
			Offset = 0.14,
			Color = Color3.fromRGB(32, 36, 54),
			Decay = Color3.fromRGB(16, 18, 28),
			Glare = 0,
			Haze = 0.5,
		},
		ColorCorrection = {
			Brightness = 0.03,
			Contrast = 0.09,
			Saturation = 0.1,
			TintColor = Color3.fromRGB(250, 248, 255),
		},
		Bloom = { Intensity = 0.08, Size = 10, Threshold = 1.6 },
		SunRays = { Intensity = 0, Spread = 0.4 },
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
