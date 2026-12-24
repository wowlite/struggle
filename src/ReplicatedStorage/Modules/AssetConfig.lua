--!strict
--[[
	AssetConfig.lua  (ReplicatedStorage.Modules.AssetConfig)
	3D 에셋 자동 교체 우선순위 설정 모듈.

	★ 적용 우선순위 (모든 카테고리 공통):
	  1순위: ReplicatedStorage/Assets/<카테고리> 폴더에 직접 넣은 3D 모델 (Model / BasePart / Accessory)
	         예) ReplicatedStorage/Assets/Coins/Normal
	             ReplicatedStorage/Assets/Roofs/Medium
	             ReplicatedStorage/Assets/Hooks/DragonHead
	  2순위: 아래 테이블에 입력한 로블록스 Asset ID(숫자) → 서버에서 InsertService로 자동 로드 및 캐시
	         (0 이면 건너뜁니다. 본인이 업로드했거나 소유한 에셋 ID를 입력하세요.)
	  3순위: 둘 다 비어 있으면 깔끔한 기본 도형(폴백 모델)으로 자동 대체

	★ 스킨(Skins) 추가 안내:
	  - Accessory 또는 Model / BasePart 모두 지원합니다.
	  - Model/BasePart에 `AttachTo` 문자열 속성("Head" / "HumanoidRootPart" / 기본 "Back")을 지정할 수 있습니다.
	  - `ReplaceFullSkin = true` boolean 속성을 켜면 기존 프로시저럴 스킨 파츠를 생략하고 해당 모델만 장착합니다.
]]

local AssetConfig = {}

AssetConfig.Categories = {
	"Roofs",
	"Obstacles",
	"Coins",
	"Skins",
	"Hooks",
}

AssetConfig.Options = {
	EnableInsertService = true, -- 2순위 InsertService 자동 불러오기 사용 여부
	AutoTileRoofs = true,       -- 커스텀 지붕 모델을 길이에 맞게 자동 반복 타일링
	LogAssetSource = false,     -- true로 바꾸면 에셋이 어느 순위(Local/InsertService/Fallback)로 로드됐는지 출력
}

------------------------------------------------------------------------
-- 지붕 & 와이어 처마 앵커 (ReplicatedStorage/Assets/Roofs)
------------------------------------------------------------------------
AssetConfig.Roofs = {
	Default = 0,    -- 모든 길이 공용 기본 지붕 모델
	Short = 0,      -- 짧은 지붕 (<= 32 studs)
	Medium = 0,     -- 중간 지붕 (33 ~ 60 studs)
	Long = 0,       -- 긴 지붕 (> 60 studs)
	WireAnchor = 0, -- 공중/처마 와이어 앵커 구조물
}

------------------------------------------------------------------------
-- 장애물 (ReplicatedStorage/Assets/Obstacles)
------------------------------------------------------------------------
AssetConfig.Obstacles = {
	Default = 0, -- 공용 장애물 모델
	Crate = 0,   -- 목재 궤짝 대체 모델
	Jar = 0,     -- 장독/항아리 대체 모델
}

------------------------------------------------------------------------
-- 코인 3종 (ReplicatedStorage/Assets/Coins)
------------------------------------------------------------------------
AssetConfig.Coins = {
	Normal = 0, -- 일반 황금 엽전
	Bonus = 0,  -- 보너스 용문양 은화
	Boost = 0,  -- 보석 결정 (비취·루비)
}

------------------------------------------------------------------------
-- 와이어 갈고리 (ReplicatedStorage/Assets/Hooks)
------------------------------------------------------------------------
AssetConfig.Hooks = {
	Default = 0,        -- 공용 기본 갈고리
	IronClaw = 0,       -- 기본 4날 쇠갈고리
	LightningKunai = 0, -- 푸른 번개 쿠나이 갈고리
	DragonHead = 0,     -- 붉은 화염 용머리 갈고리
	CrystalClaw = 0,    -- 프리즘 3발 기계식 갈고리
}

------------------------------------------------------------------------
-- 캐릭터 스킨 액세서리/모델 (ReplicatedStorage/Assets/Skins)
------------------------------------------------------------------------
AssetConfig.Skins = {
	Default = 0,
	skin_ninja_basic = 0,
	skin_ninja_soul = 0,
	skin_ninja_shogun = 0,
	skin_cyber_glitch = 0,
	skin_sumi_ink = 0,
	skin_cosmic_nebula = 0,
}

return AssetConfig
