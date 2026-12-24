--[[
	CosmeticsData.lua  (ReplicatedStorage.Modules.CosmeticsData)
	Catalog of every cosmetic: wire skins (Beam), trails, lobby auras and outfits
	(hoods / masks), plus rarity tiers and gacha crates.

	Each item: Id, Name, Category, Rarity, Colors (for gradients / UI swatches),
	Style (consumed by CosmeticBuilder) and optional flags (Exclusive, Default).
]]

local C3 = Color3.fromRGB

local CosmeticsData = {}

CosmeticsData.Categories = { "Wire", "Trail", "Aura", "Outfit" }

CosmeticsData.CategoryInfo = {
	Wire = { Display = "와이어", Icon = "🪝" },
	Trail = { Display = "잔상", Icon = "💨" },
	Aura = { Display = "오라", Icon = "✨" },
	Outfit = { Display = "후드", Icon = "🥷" },
}

CosmeticsData.Rarities = {
	Common = { Order = 1, Color = C3(178, 190, 205), Glow = C3(220, 230, 240), Display = "일반" },
	Rare = { Order = 2, Color = C3(60, 160, 255), Glow = C3(120, 210, 255), Display = "희귀" },
	Epic = { Order = 3, Color = C3(176, 76, 255), Glow = C3(220, 140, 255), Display = "영웅" },
	Legendary = { Order = 4, Color = C3(255, 176, 30), Glow = C3(255, 230, 120), Display = "전설" },
	Mythic = { Order = 5, Color = C3(255, 50, 110), Glow = C3(255, 150, 200), Display = "신화" },
}

CosmeticsData.RarityOrder = { "Common", "Rare", "Epic", "Legendary", "Mythic" }

------------------------------------------------------------------------
-- Items
------------------------------------------------------------------------
local Items = {
	------------------------------ WIRES --------------------------------
	{
		Id = "wire_hemp",
		Name = "삼베 로프",
		Category = "Wire",
		Rarity = "Common",
		Default = true,
		Colors = { C3(196, 150, 96), C3(150, 104, 60) },
		Style = { Width = 0.28, Emission = 0, Glow = false },
	},
	{
		Id = "wire_crimson",
		Name = "진홍 비단줄",
		Category = "Wire",
		Rarity = "Common",
		Colors = { C3(255, 70, 80), C3(170, 20, 40) },
		Style = { Width = 0.3, Emission = 0.6, Glow = true },
	},
	{
		Id = "wire_jade",
		Name = "청옥 정령줄",
		Category = "Wire",
		Rarity = "Rare",
		Colors = { C3(120, 255, 180), C3(20, 170, 120), C3(200, 255, 230) },
		Style = { Width = 0.34, Emission = 1, Glow = true, Particles = "sparkle", ParticleColor = C3(140, 255, 200) },
	},
	{
		Id = "wire_neon",
		Name = "네온 펄스",
		Category = "Wire",
		Rarity = "Rare",
		Colors = { C3(0, 240, 255), C3(255, 40, 210) },
		Style = { Width = 0.32, Emission = 1, Glow = true, Pulse = true, Double = true },
	},
	{
		Id = "wire_lightning",
		Name = "뇌전 체인",
		Category = "Wire",
		Rarity = "Epic",
		Colors = { C3(200, 240, 255), C3(80, 160, 255), C3(255, 255, 255) },
		Style = { Width = 0.26, Emission = 1, Glow = true, Lightning = true, Particles = "spark", ParticleColor = C3(150, 210, 255) },
	},
	{
		Id = "wire_dragonfire",
		Name = "화룡의 불꽃",
		Category = "Wire",
		Rarity = "Legendary",
		Colors = { C3(255, 230, 120), C3(255, 110, 20), C3(220, 20, 20) },
		Style = { Width = 0.42, Emission = 1, Glow = true, Particles = "fire", ParticleColor = C3(255, 140, 40), Pulse = true },
	},
	{
		Id = "wire_galaxy",
		Name = "은하수 스트랜드",
		Category = "Wire",
		Rarity = "Mythic",
		Colors = { C3(120, 80, 255), C3(255, 80, 220), C3(80, 220, 255) },
		Style = { Width = 0.45, Emission = 1, Glow = true, Rainbow = true, Particles = "star", ParticleColor = C3(255, 255, 255), Double = true },
	},
	{
		Id = "wire_emperor",
		Name = "황금 황제",
		Category = "Wire",
		Rarity = "Legendary",
		Exclusive = "VIP",
		Colors = { C3(255, 246, 180), C3(255, 196, 40), C3(200, 130, 10) },
		Style = { Width = 0.4, Emission = 1, Glow = true, Particles = "sparkle", ParticleColor = C3(255, 220, 90), Pulse = true },
	},

	------------------------------ TRAILS -------------------------------
	{
		Id = "trail_wind",
		Name = "바람 결",
		Category = "Trail",
		Rarity = "Common",
		Default = true,
		Colors = { C3(255, 255, 255), C3(180, 220, 255) },
		Style = { Lifetime = 0.35, Width = 2.2, Emission = 0.4, Transparency = 0.35 },
	},
	{
		Id = "trail_ember",
		Name = "불씨 잔상",
		Category = "Trail",
		Rarity = "Rare",
		Colors = { C3(255, 220, 90), C3(255, 90, 20), C3(120, 10, 10) },
		Style = { Lifetime = 0.5, Width = 2.6, Emission = 1, Transparency = 0.1, Particles = "fire", ParticleColor = C3(255, 120, 30) },
	},
	{
		Id = "trail_sakura",
		Name = "벚꽃 흩날림",
		Category = "Trail",
		Rarity = "Rare",
		Colors = { C3(255, 210, 230), C3(255, 120, 180) },
		Style = { Lifetime = 0.6, Width = 2.4, Emission = 0.7, Transparency = 0.15, Particles = "petal", ParticleColor = C3(255, 170, 210) },
	},
	{
		Id = "trail_neon",
		Name = "네온 섬광",
		Category = "Trail",
		Rarity = "Epic",
		Colors = { C3(0, 255, 240), C3(120, 80, 255), C3(255, 40, 200) },
		Style = { Lifetime = 0.55, Width = 2.8, Emission = 1, Transparency = 0, Particles = "spark", ParticleColor = C3(0, 240, 255) },
	},
	{
		Id = "trail_rainbow",
		Name = "프리즘 질주",
		Category = "Trail",
		Rarity = "Legendary",
		Colors = { C3(255, 60, 60), C3(255, 200, 40), C3(60, 255, 120), C3(60, 160, 255), C3(200, 80, 255) },
		Style = { Lifetime = 0.8, Width = 3.2, Emission = 1, Transparency = 0, Particles = "star", ParticleColor = C3(255, 255, 255) },
	},
	{
		Id = "trail_void",
		Name = "공허의 균열",
		Category = "Trail",
		Rarity = "Mythic",
		Colors = { C3(255, 255, 255), C3(170, 60, 255), C3(30, 0, 60) },
		Style = { Lifetime = 0.9, Width = 3.6, Emission = 1, Transparency = 0, Particles = "void", ParticleColor = C3(190, 90, 255), Double = true },
	},

	------------------------------ AURAS --------------------------------
	{
		Id = "aura_spark",
		Name = "정전기 스파크",
		Category = "Aura",
		Rarity = "Rare",
		Colors = { C3(140, 220, 255), C3(40, 120, 255) },
		Style = { Kind = "Spark" },
	},
	{
		Id = "aura_sakura",
		Name = "벚꽃 폭풍",
		Category = "Aura",
		Rarity = "Epic",
		Colors = { C3(255, 200, 225), C3(255, 110, 170) },
		Style = { Kind = "Sakura" },
	},
	{
		Id = "aura_inferno",
		Name = "인페르노",
		Category = "Aura",
		Rarity = "Epic",
		Colors = { C3(255, 220, 80), C3(255, 80, 10), C3(150, 0, 0) },
		Style = { Kind = "Inferno" },
	},
	{
		Id = "aura_thunder",
		Name = "번개 신",
		Category = "Aura",
		Rarity = "Legendary",
		Colors = { C3(255, 255, 255), C3(100, 180, 255), C3(40, 60, 255) },
		Style = { Kind = "Thunder" },
	},
	{
		Id = "aura_halo",
		Name = "황금 후광",
		Category = "Aura",
		Rarity = "Legendary",
		Colors = { C3(255, 250, 200), C3(255, 200, 60) },
		Style = { Kind = "Halo" },
	},
	{
		Id = "aura_celestial",
		Name = "천상의 청룡",
		Category = "Aura",
		Rarity = "Mythic",
		Colors = { C3(120, 255, 240), C3(140, 90, 255), C3(255, 90, 200) },
		Style = { Kind = "Celestial" },
	},

	------------------------------ OUTFITS ------------------------------
	{
		Id = "outfit_headband",
		Name = "러너 머리띠",
		Category = "Outfit",
		Rarity = "Common",
		Colors = { C3(230, 40, 50), C3(150, 20, 30) },
		Style = { Kind = "Headband" },
	},
	{
		Id = "outfit_ninja",
		Name = "그림자 닌자 후드",
		Category = "Outfit",
		Rarity = "Rare",
		Colors = { C3(40, 40, 52), C3(200, 30, 40) },
		Style = { Kind = "Ninja" },
	},
	{
		Id = "outfit_fox",
		Name = "여우 가면",
		Category = "Outfit",
		Rarity = "Epic",
		Colors = { C3(255, 255, 255), C3(230, 40, 60) },
		Style = { Kind = "Fox" },
	},
	{
		Id = "outfit_cyber",
		Name = "사이버펑크 후드",
		Category = "Outfit",
		Rarity = "Legendary",
		Colors = { C3(30, 30, 44), C3(0, 240, 255), C3(255, 40, 200) },
		Style = { Kind = "Cyber" },
	},
	{
		Id = "outfit_oni",
		Name = "도깨비 군주 왕관",
		Category = "Outfit",
		Rarity = "Mythic",
		Colors = { C3(255, 60, 60), C3(60, 0, 10), C3(255, 200, 80) },
		Style = { Kind = "Oni" },
	},
}

CosmeticsData.Items = Items
CosmeticsData.ById = {}
for _, item in ipairs(Items) do
	CosmeticsData.ById[item.Id] = item
end

------------------------------------------------------------------------
-- Gacha crates
------------------------------------------------------------------------
CosmeticsData.Crates = {
	{
		Id = "lantern",
		Name = "랜턴 상자",
		Currency = "Coins",
		Price = 400,
		Colors = { C3(255, 170, 70), C3(220, 60, 40) },
		Icon = "🏮",
		Weights = { Common = 52, Rare = 32, Epic = 12, Legendary = 3.5, Mythic = 0.5 },
	},
	{
		Id = "neon",
		Name = "네온 상자",
		Currency = "Coins",
		Price = 1500,
		Colors = { C3(0, 230, 255), C3(170, 60, 255) },
		Icon = "🌃",
		Weights = { Common = 20, Rare = 40, Epic = 27, Legendary = 11, Mythic = 2 },
	},
	{
		Id = "dragon",
		Name = "드래곤 상자",
		Currency = "Robux",
		ProductKey = "MythicCrate",
		Price = 79,
		Colors = { C3(255, 70, 70), C3(150, 20, 220) },
		Icon = "🐉",
		Weights = { Common = 0, Rare = 25, Epic = 40, Legendary = 27, Mythic = 8 },
	},
}

CosmeticsData.CrateById = {}
for _, crate in ipairs(CosmeticsData.Crates) do
	CosmeticsData.CrateById[crate.Id] = crate
end

-- Coins refunded when a duplicate is rolled.
CosmeticsData.DuplicateRefund = { Common = 60, Rare = 150, Epic = 400, Legendary = 1200, Mythic = 4000 }

function CosmeticsData.GetDefaults(): { [string]: string }
	local defaults = {}
	for _, item in ipairs(Items) do
		if item.Default then
			defaults[item.Category] = item.Id
		end
	end
	return defaults
end

function CosmeticsData.GetPool(rarity: string): { any }
	local pool = {}
	for _, item in ipairs(Items) do
		if item.Rarity == rarity and not item.Default and not item.Exclusive then
			table.insert(pool, item)
		end
	end
	return pool
end

return CosmeticsData
