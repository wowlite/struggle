--!strict
--[[
	CosmeticConfig.lua  (ReplicatedStorage.Modules.CosmeticConfig)
	순수 치장(능력치 변화 0%) 코스메틱 확장 모듈 — 6종 컨셉 시안 완벽 반영.

	- 향후 로벅스 / 인게임 코인 / 뽑기 연동 시 `EnableFreeTestEquip = false`로 전환하면
	  보유 여부 잠금 로직이 즉시 활성화됩니다.
	- 외부 3D 메시(.glb) 교체 지원:
	    * 와이어 갈고리: ReplicatedStorage.HookTemplates.<HookKind>
	    * 등 액세서리(산데비스탄 척추 코어 등): ReplicatedStorage.Cosmetics.Back_<SkinId>
]]

local C3 = Color3.fromRGB

local CosmeticConfig = {}

CosmeticConfig.CosmeticOnly = true -- 능력치 변화 없음 (순수 치장)
CosmeticConfig.EnableFreeTestEquip = true -- 테스트/미리보기 기간 중 미보유 슬롯 즉시 장착 허용

CosmeticConfig.Categories = { "Skin", "Wire", "Aura" }

CosmeticConfig.CategoryInfo = {
	Skin = { Display = "캐릭터 스킨", Icon = "🥷" },
	Wire = { Display = "와이어 스킨", Icon = "🪝" },
	Aura = { Display = "오라 · 잔상", Icon = "✨" },
}

CosmeticConfig.Rarities = {
	Common = { Order = 1, Color = C3(178, 190, 205), Glow = C3(220, 230, 240), Display = "일반" },
	Rare = { Order = 2, Color = C3(60, 172, 255), Glow = C3(128, 220, 255), Display = "희귀" },
	Epic = { Order = 3, Color = C3(178, 86, 255), Glow = C3(224, 152, 255), Display = "영웅" },
	Legendary = { Order = 4, Color = C3(255, 176, 36), Glow = C3(255, 230, 128), Display = "전설" },
	Mythic = { Order = 5, Color = C3(255, 58, 122), Glow = C3(255, 158, 208), Display = "신화" },
}

CosmeticConfig.RarityOrder = { "Common", "Rare", "Epic", "Legendary", "Mythic" }

------------------------------------------------------------------------
-- Items (능력치 변화 없음 / 순수 치장)
------------------------------------------------------------------------
export type CosmeticItem = {
	Id: string,
	Name: string,
	Category: string,
	Rarity: string,
	Default: boolean?,
	Exclusive: string?,
	Acquire: string?,
	PriceCoins: number?,
	PriceRobux: number?,
	Description: string?,
	Colors: { Color3 },
	Style: { [string]: any },
}

local Items: { CosmeticItem } = {
	------------------------- CHARACTER SKINS ----------------------------
	{
		Id = "skin_ninja_basic",
		Name = "기본 닌자",
		Category = "Skin",
		Rarity = "Common",
		Default = true,
		Acquire = "기본 지급",
		Description = "남색 닌자복과 붉은 머리띠·목도리, 허리 쿠나이 2자루와 등 뒤 장검을 갖춘 정통 닌자 복장.",
		Colors = { C3(34, 42, 74), C3(204, 42, 48), C3(148, 118, 82) },
		Style = { Kind = "NinjaBasic" },
	},
	{
		Id = "skin_soul_white",
		Name = "백령 닌자",
		Category = "Skin",
		Rarity = "Rare",
		Acquire = "코인 상점 (예정)",
		PriceCoins = 2500,
		Description = "밤 기와지붕 위에서 선명하게 빛나는 백색·남색 후드 복장과 초승달 어깨 갑주, 쌍검.",
		Colors = { C3(236, 242, 250), C3(44, 64, 122), C3(78, 224, 255) },
		Style = { Kind = "SoulWhite" },
	},
	{
		Id = "skin_gold_shogun",
		Name = "흑금 장군",
		Category = "Skin",
		Rarity = "Legendary",
		Exclusive = "VIP",
		Acquire = "로벅스 / VIP (예정)",
		PriceRobux = 349,
		Description = "흑철 갑옷과 황금 투구·복면, 진홍 허리띠와 쌍금검으로 위엄을 뽐내는 랭커형 스킨.",
		Colors = { C3(24, 24, 30), C3(242, 194, 66), C3(206, 38, 44) },
		Style = { Kind = "GoldShogun" },
	},
	{
		Id = "skin_cyber_glitch",
		Name = "사이버 글리치",
		Category = "Skin",
		Rarity = "Epic",
		Acquire = "로벅스 (예정)",
		PriceRobux = 199,
		Description = "시안·마젠타 네온 바이저와 등 뒤 산데비스탄 척추 코어가 장착된 미래형 어쌔신 복장.",
		Colors = { C3(28, 30, 44), C3(54, 238, 255), C3(255, 62, 186) },
		Style = { Kind = "CyberGlitch" },
	},
	{
		Id = "skin_sumi_ink",
		Name = "수묵화 검객",
		Category = "Skin",
		Rarity = "Epic",
		Acquire = "코인 상점 (예정)",
		PriceCoins = 4200,
		Description = "전통 대나무 삿갓과 검은 복면, 번지는 수묵 도포와 쌍검이 어우러진 한옥 맞춤 스킨.",
		Colors = { C3(26, 26, 30), C3(212, 206, 194), C3(148, 122, 84) },
		Style = { Kind = "SumiInk" },
	},
	{
		Id = "skin_cosmic_nebula",
		Name = "우주 성운",
		Category = "Skin",
		Rarity = "Mythic",
		Acquire = "로벅스 / 랭커 (예정)",
		PriceRobux = 499,
		Description = "별자리가 깃든 심연의 남보라 갑옷과 허리를 감싸는 보라·시안 차원 고리 최상위 스킨.",
		Colors = { C3(26, 18, 62), C3(168, 86, 255), C3(86, 224, 255) },
		Style = { Kind = "CosmicNebula" },
	},

	------------------------------ WIRES ---------------------------------
	{
		Id = "wire_classic_rope",
		Name = "삼베 밧줄 & 쇠갈고리",
		Category = "Wire",
		Rarity = "Common",
		Default = true,
		Acquire = "기본 지급",
		Description = "원작 감성 그대로의 질긴 삼베 밧줄과 4날 강철 갈고리.",
		Colors = { C3(198, 154, 98), C3(138, 96, 56), C3(92, 98, 110) },
		Style = { Width = 0.28, Emission = 0.1, Glow = false, HookKind = "IronClaw" },
	},
	{
		Id = "wire_lightning_kunai",
		Name = "푸른 뇌전 & 쿠나이",
		Category = "Wire",
		Rarity = "Rare",
		Acquire = "코인 상점 (예정)",
		PriceCoins = 1800,
		Description = "푸른 번개 에너지가 흐르는 줄과 시안 룬이 새겨진 은색 쿠나이 갈고리.",
		Colors = { C3(104, 222, 255), C3(38, 126, 255), C3(228, 248, 255) },
		Style = {
			Width = 0.28,
			Emission = 1,
			Glow = true,
			Lightning = true,
			Particles = "spark",
			ParticleColor = C3(130, 224, 255),
			HookKind = "LightningKunai",
		},
	},
	{
		Id = "wire_dragon_flame",
		Name = "붉은 화염 & 황금 용머리",
		Category = "Wire",
		Rarity = "Legendary",
		Exclusive = "VIP",
		Acquire = "로벅스 / VIP (예정)",
		PriceRobux = 349,
		Description = "타오르는 붉은 화염 띠와 붉은 눈빛이 번뜩이는 황금 용머리 갈고리.",
		Colors = { C3(255, 222, 96), C3(255, 92, 28), C3(212, 22, 28) },
		Style = {
			Width = 0.42,
			Emission = 1,
			Glow = true,
			Pulse = true,
			Particles = "fire",
			ParticleColor = C3(255, 130, 36),
			HookKind = "DragonHead",
		},
	},
	{
		Id = "wire_crystal_claw",
		Name = "무지개 기계 갈고리",
		Category = "Wire",
		Rarity = "Mythic",
		Acquire = "로벅스 (예정)",
		PriceRobux = 399,
		Description = "건메탈·황금 3발 기계식 클로와 무지개 프리즘 수정 촉, 오색 빛줄 와이어.",
		Colors = { C3(92, 240, 255), C3(255, 86, 198), C3(255, 232, 96) },
		Style = {
			Width = 0.44,
			Emission = 1,
			Glow = true,
			Rainbow = true,
			Double = true,
			Particles = "star",
			ParticleColor = C3(255, 255, 255),
			HookKind = "CrystalClaw",
		},
	},

	------------------------- AURAS & AFTERIMAGES ------------------------
	{
		Id = "aura_shadow_smoke",
		Name = "흑연 그림자",
		Category = "Aura",
		Rarity = "Common",
		Default = true,
		Acquire = "기본 지급",
		Description = "발밑과 어깨 주변으로 은은하게 흩어지는 검은 닌자 연기.",
		Colors = { C3(54, 58, 72), C3(26, 28, 36) },
		Style = { Kind = "ShadowSmoke" },
	},
	{
		Id = "aura_spirit_flame",
		Name = "청혼 불꽃",
		Category = "Aura",
		Rarity = "Rare",
		Acquire = "코인 상점 (예정)",
		PriceCoins = 1600,
		Description = "어두운 한옥 기와 위에서 선명하게 타오르는 푸른 영혼 불꽃 오라.",
		Colors = { C3(98, 224, 255), C3(34, 108, 242) },
		Style = { Kind = "SpiritFlame" },
	},
	{
		Id = "aura_crimson_petal",
		Name = "적화 꽃잎",
		Category = "Aura",
		Rarity = "Epic",
		Acquire = "코인 상점 (예정)",
		PriceCoins = 3200,
		Description = "진홍빛 화염과 함께 주변에 흩날리는 붉은 꽃잎·금빛 불씨 오라.",
		Colors = { C3(255, 92, 74), C3(255, 206, 122), C3(186, 24, 40) },
		Style = { Kind = "CrimsonPetal" },
	},
	{
		Id = "aura_sandevistan",
		Name = "산데비스탄 잔상",
		Category = "Aura",
		Rarity = "Legendary",
		Acquire = "로벅스 (예정)",
		PriceRobux = 299,
		Description = "시안→라임→노랑→마젠타로 변하는 포즈 복제 네온 잔상을 질주 내내 남깁니다.",
		Colors = { C3(48, 240, 255), C3(148, 255, 68), C3(255, 226, 56), C3(255, 58, 198) },
		Style = { Kind = "Sandevistan", Afterimage = "Sandevistan" },
	},
	{
		Id = "aura_cyber_glitch",
		Name = "사이버 글리치 잔상",
		Category = "Aura",
		Rarity = "Epic",
		Acquire = "로벅스 (예정)",
		PriceRobux = 249,
		Description = "좌우로 어긋나며 깨지는 시안·마젠타 디지털 픽셀 잔상 이펙트.",
		Colors = { C3(54, 240, 255), C3(255, 56, 186) },
		Style = { Kind = "CyberGlitch", Afterimage = "CyberGlitch" },
	},
	{
		Id = "aura_sumi_ink",
		Name = "수묵 먹물 붓터치",
		Category = "Aura",
		Rarity = "Epic",
		Acquire = "코인 상점 (예정)",
		PriceCoins = 3400,
		Description = "달빛 밤하늘에 수묵화 붓터치처럼 번지는 검은 먹물 잔상과 입자.",
		Colors = { C3(22, 22, 26), C3(112, 114, 126), C3(236, 232, 224) },
		Style = { Kind = "SumiInk", Afterimage = "SumiInk" },
	},
	{
		Id = "aura_cosmic_nebula",
		Name = "우주 차원 고리",
		Category = "Aura",
		Rarity = "Mythic",
		Acquire = "로벅스 / 랭커 (예정)",
		PriceRobux = 449,
		Description = "보라·시안 차원 고리가 궤도를 돌며 별가루가 흩어지는 최상위 오라.",
		Colors = { C3(156, 82, 255), C3(82, 228, 255), C3(255, 198, 255) },
		Style = { Kind = "CosmicNebula" },
	},
}

CosmeticConfig.Items = Items
CosmeticConfig.ById = {}
for _, item in ipairs(Items) do
	CosmeticConfig.ById[item.Id] = item
end

-- 기존 저장 데이터(구 ID) 자동 호환 매핑
CosmeticConfig.AliasMap = {
	wire_hemp = "wire_classic_rope",
	wire_crimson = "wire_classic_rope",
	wire_jade = "wire_lightning_kunai",
	wire_neon = "wire_lightning_kunai",
	wire_lightning = "wire_lightning_kunai",
	wire_dragonfire = "wire_dragon_flame",
	wire_emperor = "wire_dragon_flame",
	wire_galaxy = "wire_crystal_claw",
	aura_spark = "aura_spirit_flame",
	aura_sakura = "aura_crimson_petal",
	aura_inferno = "aura_crimson_petal",
	aura_thunder = "aura_sandevistan",
	aura_halo = "aura_cosmic_nebula",
	aura_celestial = "aura_cosmic_nebula",
	outfit_headband = "skin_ninja_basic",
	outfit_ninja = "skin_ninja_basic",
	outfit_fox = "skin_soul_white",
	outfit_cyber = "skin_cyber_glitch",
	outfit_oni = "skin_gold_shogun",
}

function CosmeticConfig.ResolveId(id: string?): string?
	if not id then
		return nil
	end
	if CosmeticConfig.ById[id] then
		return id
	end
	return CosmeticConfig.AliasMap[id]
end

------------------------------------------------------------------------
-- Gacha crates (기존 뽑기 흐름 호환 유지)
------------------------------------------------------------------------
CosmeticConfig.Crates = {
	{
		Id = "lantern",
		Name = "초롱 상자",
		Currency = "Coins",
		Price = 400,
		Colors = { C3(255, 170, 70), C3(210, 54, 42) },
		Icon = "🏮",
		Weights = { Common = 52, Rare = 32, Epic = 12, Legendary = 3.5, Mythic = 0.5 },
	},
	{
		Id = "neon",
		Name = "비취 보물함",
		Currency = "Coins",
		Price = 1500,
		Colors = { C3(76, 222, 182), C3(26, 134, 118) },
		Icon = "💎",
		Weights = { Common = 20, Rare = 40, Epic = 27, Legendary = 11, Mythic = 2 },
	},
	{
		Id = "dragon",
		Name = "청룡 보물함",
		Currency = "Robux",
		ProductKey = "MythicCrate",
		Price = 79,
		Colors = { C3(235, 64, 58), C3(142, 28, 42) },
		Icon = "🐉",
		Weights = { Common = 0, Rare = 25, Epic = 40, Legendary = 27, Mythic = 8 },
	},
}

CosmeticConfig.CrateById = {}
for _, crate in ipairs(CosmeticConfig.Crates) do
	CosmeticConfig.CrateById[crate.Id] = crate
end

CosmeticConfig.DuplicateRefund = { Common = 60, Rare = 150, Epic = 400, Legendary = 1200, Mythic = 4000 }

function CosmeticConfig.GetDefaults(): { [string]: string }
	local defaults = {}
	for _, item in ipairs(Items) do
		if item.Default then
			defaults[item.Category] = item.Id
		end
	end
	return defaults
end

function CosmeticConfig.GetPool(rarity: string): { any }
	local pool = {}
	for _, item in ipairs(Items) do
		if item.Rarity == rarity and not item.Default and not item.Exclusive then
			table.insert(pool, item)
		end
	end
	return pool
end

return CosmeticConfig
