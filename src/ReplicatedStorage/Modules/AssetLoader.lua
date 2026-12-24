--!strict
--[[
	AssetLoader.lua  (ReplicatedStorage.Modules.AssetLoader)
	서버·클라이언트 공용 3단계 우선순위 3D 에셋 자동 로더.

	1순위: ReplicatedStorage/Assets/<Category> 안의 직접 배치 모델 (Clone)
	       (기존 LegacyFolder 지정 시, IsProceduralFallback이 아닌 사용자 모델도 호환 지원)
	2순위: AssetConfig.<Category>[Key]에 적힌 Asset ID(숫자) → 서버 InsertService:LoadAsset + 캐시 복제
	       ※ Roblox 정책상 InsertService는 서버에서만 호출 가능하므로,
	          서버가 ReplicatedStorage._AssetIdCache에 정제된 원본을 저장하면 클라이언트도 복제해서 사용합니다.
	3순위: 둘 다 없으면 호출 측의 기본 도형(폴백 모델)으로 자동 대체
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local InsertService = game:GetService("InsertService")
local RunService = game:GetService("RunService")

local AssetConfig = require(script.Parent.AssetConfig)

local AssetLoader = {}

local ASSETS_ROOT = "Assets"
local CACHE_ROOT = "_AssetIdCache"
local failedIds: { [number]: boolean } = {}

export type ResolveOptions = {
	LegacyFolder: string?,
	LegacyKeys: { string }?,
	AllowAny: boolean?,
	Rng: Random?,
}

local function isUsableAsset(inst: Instance): boolean
	return inst:IsA("Model") or inst:IsA("BasePart") or inst:IsA("Accessory")
end

local function logSource(category: string, key: string, source: string)
	if AssetConfig.Options and AssetConfig.Options.LogAssetSource then
		print(string.format("[AssetLoader] %s/%s -> %s", category, key, source))
	end
end

local function getOrCreateFolder(parent: Instance, name: string): Folder
	local existing = parent:FindFirstChild(name)
	if existing and existing:IsA("Folder") then
		return existing
	end
	local f = Instance.new("Folder")
	f.Name = name
	f.Parent = parent
	return f
end

function AssetLoader.EnsureFolders(): Folder
	local existing = ReplicatedStorage:FindFirstChild(ASSETS_ROOT)
	local root: Folder
	if existing and existing:IsA("Folder") then
		root = existing
	else
		if RunService:IsServer() then
			root = getOrCreateFolder(ReplicatedStorage, ASSETS_ROOT)
		else
			return Instance.new("Folder")
		end
	end
	if RunService:IsServer() then
		for _, cat in ipairs(AssetConfig.Categories) do
			getOrCreateFolder(root, cat)
		end
	end
	return root
end

local function getCategoryFolder(rootName: string, category: string, createIfServer: boolean): Folder?
	local existingRoot = ReplicatedStorage:FindFirstChild(rootName)
	local root: Folder
	if existingRoot and existingRoot:IsA("Folder") then
		root = existingRoot
	elseif createIfServer and RunService:IsServer() then
		root = getOrCreateFolder(ReplicatedStorage, rootName)
	else
		return nil
	end
	local sub = root:FindFirstChild(category)
	if sub and sub:IsA("Folder") then
		return sub
	end
	if createIfServer and RunService:IsServer() then
		return getOrCreateFolder(root, category)
	end
	return nil
end

-- 외부 Asset ID 모델에서 잠재적 실행 스크립트 자동 제거
local function sanitizeAsset(inst: Instance)
	for _, d in ipairs(inst:GetDescendants()) do
		if d:IsA("Script") or d:IsA("LocalScript") or d:IsA("ModuleScript") then
			d:Destroy()
		end
	end
end

local function extractRoot(loadedModel: Instance, targetName: string): Instance?
	local children = loadedModel:GetChildren()
	if #children == 1 and isUsableAsset(children[1]) then
		local single = children[1]
		single.Name = targetName
		single.Parent = nil
		loadedModel:Destroy()
		return single
	end
	if #children == 0 then
		loadedModel:Destroy()
		return nil
	end
	loadedModel.Name = targetName
	return loadedModel
end

local function loadByAssetId(category: string, key: string, assetId: number): Instance?
	if assetId <= 0 then
		return nil
	end

	-- 서버가 적재한 복제 캐시 확인 (클라이언트도 즉시 복제 가능)
	local cacheFolder = getCategoryFolder(CACHE_ROOT, category, false)
	local cached = cacheFolder and cacheFolder:FindFirstChild(key)
	if cached and isUsableAsset(cached) then
		return cached:Clone()
	end

	if not RunService:IsServer() then
		return nil
	end
	if AssetConfig.Options and AssetConfig.Options.EnableInsertService == false then
		return nil
	end
	if failedIds[assetId] then
		return nil
	end

	local ok, loaded = pcall(function()
		return InsertService:LoadAsset(assetId)
	end)
	if not ok or not loaded then
		failedIds[assetId] = true
		warn(string.format("[AssetLoader] InsertService 로드 실패 (%s/%s, id=%d): %s", category, key, assetId, tostring(loaded)))
		return nil
	end

	sanitizeAsset(loaded)
	local extracted = extractRoot(loaded, key)
	if not extracted then
		failedIds[assetId] = true
		warn(string.format("[AssetLoader] Asset ID(%d) 내부에 사용 가능한 모델이 없습니다 (%s/%s)", assetId, category, key))
		return nil
	end

	local targetCache = getCategoryFolder(CACHE_ROOT, category, true)
	if targetCache then
		local old = targetCache:FindFirstChild(key)
		if old then
			old:Destroy()
		end
		extracted.Parent = targetCache
		return extracted:Clone()
	end
	return extracted
end

local function findLocalInFolder(folder: Instance?, keys: { string }, skipProcedural: boolean): Instance?
	if not folder then
		return nil
	end
	for _, key in ipairs(keys) do
		local found = folder:FindFirstChild(key)
		if found and isUsableAsset(found) then
			if not (skipProcedural and found:GetAttribute("IsProceduralFallback") == true) then
				return found
			end
		end
	end
	return nil
end

local function normalizeKeys(keyOrKeys: string | { string }): { string }
	local out: { string } = {}
	if type(keyOrKeys) == "string" then
		if keyOrKeys ~= "" then
			table.insert(out, keyOrKeys)
		end
	else
		for _, k in ipairs(keyOrKeys) do
			if type(k) == "string" and k ~= "" then
				table.insert(out, k)
			end
		end
	end
	return out
end

function AssetLoader.Resolve(category: string, keyOrKeys: string | { string }, opts: ResolveOptions?): (Instance?, string)
	local keys = normalizeKeys(keyOrKeys)
	local options: ResolveOptions = opts or {}

	-- 1순위: ReplicatedStorage/Assets/<Category> 직접 배치 모델
	local localFolder = getCategoryFolder(ASSETS_ROOT, category, false)
	local localAsset = findLocalInFolder(localFolder, keys, false)
	if localAsset then
		logSource(category, localAsset.Name, "LocalAsset")
		return localAsset:Clone(), "LocalAsset"
	end

	-- 하위 호환: 기존 템플릿 폴더(CoinTemplates / HookTemplates / Cosmetics)의 사용자 커스텀 모델
	if options.LegacyFolder then
		local legacyFolder = ReplicatedStorage:FindFirstChild(options.LegacyFolder)
		local legacyKeys = options.LegacyKeys or keys
		local legacyAsset = findLocalInFolder(legacyFolder, legacyKeys, true)
		if legacyAsset then
			logSource(category, legacyAsset.Name, "LegacyTemplate")
			return legacyAsset:Clone(), "LegacyTemplate"
		end
	end

	-- 이름 일치 모델이 없고 AllowAny가 켜져 있으면 폴더 내 임의 커스텀 모델 선택 (1순위 확장)
	if options.AllowAny and localFolder then
		local pool: { Instance } = {}
		for _, child in ipairs(localFolder:GetChildren()) do
			if isUsableAsset(child) then
				table.insert(pool, child)
			end
		end
		if #pool > 0 then
			local picked = (options.Rng and #pool > 1) and pool[options.Rng:NextInteger(1, #pool)] or pool[1]
			logSource(category, picked.Name, "LocalAsset")
			return picked:Clone(), "LocalAsset"
		end
	end

	-- 2순위: AssetConfig.<Category> 숫자 Asset ID (InsertService + 서버 복제 캐시)
	local cfgTable = (AssetConfig :: any)[category]
	if type(cfgTable) == "table" then
		for _, key in ipairs(keys) do
			local id = cfgTable[key]
			if type(id) == "number" and id > 0 then
				local inserted = loadByAssetId(category, key, id)
				if inserted then
					logSource(category, key, "InsertService")
					return inserted, "InsertService"
				end
			end
		end
	end

	-- 3순위: 없음 (호출 측 폴백 사용)
	return nil, "None"
end

function AssetLoader.LoadOrFallback(
	category: string,
	keyOrKeys: string | { string },
	fallbackFn: () -> Instance,
	opts: ResolveOptions?
): (Instance, string)
	local resolved, source = AssetLoader.Resolve(category, keyOrKeys, opts)
	if resolved then
		return resolved, source
	end
	return fallbackFn(), "Fallback"
end

function AssetLoader.WrapAsModel(inst: Instance, modelName: string): Model
	if inst:IsA("Model") then
		if not inst.PrimaryPart then
			local firstPart = inst:FindFirstChildWhichIsA("BasePart", true)
			if firstPart then
				inst.PrimaryPart = firstPart
			end
		end
		return inst
	end

	local wrapper = Instance.new("Model")
	wrapper.Name = modelName
	inst.Parent = wrapper
	if inst:IsA("BasePart") then
		wrapper.PrimaryPart = inst
	else
		local firstPart = wrapper:FindFirstChildWhichIsA("BasePart", true)
		if firstPart then
			wrapper.PrimaryPart = firstPart
		end
	end
	return wrapper
end

function AssetLoader.PreloadCategory(category: string)
	if not RunService:IsServer() then
		return
	end
	local cfgTable = (AssetConfig :: any)[category]
	if type(cfgTable) ~= "table" then
		return
	end
	local localFolder = getCategoryFolder(ASSETS_ROOT, category, true)
	for key, id in pairs(cfgTable) do
		if type(key) == "string" and type(id) == "number" and id > 0 then
			local hasLocal = localFolder and localFolder:FindFirstChild(key) ~= nil
			if not hasLocal then
				local loaded = loadByAssetId(category, key, id)
				if loaded then
					loaded:Destroy()
				end
			end
		end
	end
end

function AssetLoader.PreloadAll()
	if not RunService:IsServer() then
		return
	end
	AssetLoader.EnsureFolders()
	for _, cat in ipairs(AssetConfig.Categories) do
		AssetLoader.PreloadCategory(cat)
	end
end

return AssetLoader
