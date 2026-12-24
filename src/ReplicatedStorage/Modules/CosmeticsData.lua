--[[
	CosmeticsData.lua  (ReplicatedStorage.Modules.CosmeticsData)
	CosmeticConfig 모듈로의 호환 브릿지 — 기존 코드가 CosmeticsData를 참조해도
	새 스킨/와이어/오라 구조와 구 ID 매핑(ResolveId)이 그대로 동작하도록 유지합니다.
]]

local CosmeticConfig = require(script.Parent.CosmeticConfig)

return CosmeticConfig
