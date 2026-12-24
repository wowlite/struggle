--[[
	DataService.lua  (ServerScriptService.Services.DataService)
	Player profiles on DataStoreService: coins, wins, owned/equipped cosmetics,
	robux spent (for the donor statue) and purchase-receipt history.
	Also owns coin multipliers (2x pass, server boost) and leaderstats.
]]

local Players = game:GetService("Players")
local DataStoreService = game:GetService("DataStoreService")
local MarketplaceService = game:GetService("MarketplaceService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Modules = ReplicatedStorage:WaitForChild("Modules")
local Config = require(Modules.Config)
local CosmeticsData = require(Modules.CosmeticsData)
local Remotes = ReplicatedStorage:WaitForChild("Remotes")

local DataService = {}
DataService.Profiles = {} :: { [Player]: any }
DataService.Passes = {} :: { [Player]: { [string]: boolean } }
DataService.ServerBoostUntil = 0

local equipChanged = Instance.new("BindableEvent")
DataService.EquipChanged = equipChanged.Event
local profileLoaded = Instance.new("BindableEvent")
DataService.ProfileLoaded = profileLoaded.Event

local started = false
local loadFailed: { [Player]: boolean } = {}

local profileStore, winsStore, donationStore, bestTimeStore, bestScoreStore, bestDistStore
do
	local ok, err = pcall(function()
		profileStore = DataStoreService:GetDataStore(Config.Data.ProfileStore)
		winsStore = DataStoreService:GetOrderedDataStore(Config.Data.WinsStore)
		donationStore = DataStoreService:GetOrderedDataStore(Config.Data.DonationStore)
		bestTimeStore = DataStoreService:GetOrderedDataStore(Config.Data.BestTimeStore)
		bestScoreStore = DataStoreService:GetOrderedDataStore(Config.Data.BestScoreStore)
		bestDistStore = DataStoreService:GetOrderedDataStore(Config.Data.BestDistanceStore)
	end)
	if not ok then
		warn("[DataService] DataStores unavailable (enable API access in Studio):", err)
	end
end

local function deepCopy(t: any): any
	if type(t) ~= "table" then
		return t
	end
	local c = {}
	for k, v in pairs(t) do
		c[k] = deepCopy(v)
	end
	return c
end

local function defaultProfile()
	local owned = {}
	local defaults = CosmeticsData.GetDefaults()
	for _, id in pairs(defaults) do
		owned[id] = true
	end
	return {
		Version = 2,
		Coins = 300,
		Wins = 0,
		Races = 0,
		BestDistance = 0,
		BestTimeMs = 0,
		BestScore = 0,
		TotalCoins = 0,
		RobuxSpent = 0,
		Owned = owned,
		Equipped = {
			Skin = defaults.Skin or "skin_ninja_basic",
			Wire = defaults.Wire or "wire_classic_rope",
			Aura = defaults.Aura or "aura_shadow_smoke",
		},
		Receipts = {},
		ReceiptOrder = {},
		ShowGhost = true,
	}
end

local function reconcile(data: any)
	local template = defaultProfile()
	for k, v in pairs(template) do
		if data[k] == nil then
			data[k] = deepCopy(v)
		end
	end
	-- 구 코스메틱 ID -> 새 CosmeticConfig ID 자동 호환 마이그레이션
	local migratedOwned = {}
	if type(data.Owned) == "table" then
		for id, owned in pairs(data.Owned) do
			if owned then
				local resolved = CosmeticsData.ResolveId(id)
				if resolved then
					migratedOwned[resolved] = true
				end
			end
		end
	end
	for id in pairs(template.Owned) do
		migratedOwned[id] = true
	end
	data.Owned = migratedOwned

	local eq = type(data.Equipped) == "table" and data.Equipped or {}
	local skinRaw = eq.Skin or eq.Outfit
	local wireRaw = eq.Wire
	local auraRaw = eq.Aura
	data.Equipped = {
		Skin = CosmeticsData.ResolveId(skinRaw) or template.Equipped.Skin,
		Wire = CosmeticsData.ResolveId(wireRaw) or template.Equipped.Wire,
		Aura = (auraRaw ~= nil) and (CosmeticsData.ResolveId(auraRaw) or template.Equipped.Aura) or nil,
	}
	if data.Equipped.Aura == nil and auraRaw == nil and data.Version == 1 then
		data.Equipped.Aura = template.Equipped.Aura
	end
	data.Version = 2
	return data
end

local function retry<T>(fn: () -> T, attempts: number?): (boolean, T?)
	local tries = attempts or 3
	local lastErr
	for i = 1, tries do
		local ok, result = pcall(fn)
		if ok then
			return true, result
		end
		lastErr = result
		task.wait(1.5 * i)
	end
	warn("[DataService] DataStore call failed:", lastErr)
	return false, nil
end

------------------------------------------------------------------------
-- leaderstats / attributes
------------------------------------------------------------------------
local function syncCosmeticAttrs(player: Player, profile: any)
	local eq = profile.Equipped or {}
	player:SetAttribute("SkinId", CosmeticsData.ResolveId(eq.Skin) or "skin_ninja_basic")
	player:SetAttribute("WireSkin", CosmeticsData.ResolveId(eq.Wire) or "wire_classic_rope")
	player:SetAttribute("AuraId", eq.Aura and CosmeticsData.ResolveId(eq.Aura) or "")
end

local function setupLeaderstats(player: Player, profile: any)
	local ls = Instance.new("Folder")
	ls.Name = "leaderstats"
	local wins = Instance.new("IntValue")
	wins.Name = "🏆 우승"
	wins.Value = profile.Wins
	wins.Parent = ls
	local coins = Instance.new("IntValue")
	coins.Name = "🪙 엽전"
	coins.Value = profile.Coins
	coins.Parent = ls
	ls.Parent = player
end

local function refreshLeaderstats(player: Player)
	local profile = DataService.Profiles[player]
	local ls = player:FindFirstChild("leaderstats")
	if not profile or not ls then
		return
	end
	local w = ls:FindFirstChild("🏆 우승") :: IntValue?
	local c = ls:FindFirstChild("🪙 엽전") :: IntValue?
	if w then
		w.Value = profile.Wins
	end
	if c then
		c.Value = profile.Coins
	end
end

------------------------------------------------------------------------
-- passes
------------------------------------------------------------------------
function DataService.HasPass(player: Player, key: string): boolean
	local passes = DataService.Passes[player]
	return passes ~= nil and passes[key] == true
end

function DataService.GrantPass(player: Player, key: string)
	DataService.Passes[player] = DataService.Passes[player] or {}
	DataService.Passes[player][key] = true
	player:SetAttribute("Pass_" .. key, true)
	if key == "VIP" then
		local profile = DataService.Profiles[player]
		if profile then
			profile.Owned["wire_dragon_flame"] = true
			profile.Owned["skin_gold_shogun"] = true
		end
	end
	DataService.Push(player)
end

local function loadPasses(player: Player)
	DataService.Passes[player] = DataService.Passes[player] or {}
	for key, info in pairs(Config.GamePasses) do
		if info.Id and info.Id ~= 0 then
			local ok, owns = pcall(function()
				return MarketplaceService:UserOwnsGamePassAsync(player.UserId, info.Id)
			end)
			if ok and owns then
				DataService.GrantPass(player, key)
			end
		end
	end
end

------------------------------------------------------------------------
-- public API
------------------------------------------------------------------------
function DataService.Get(player: Player): any
	return DataService.Profiles[player]
end

function DataService.WaitFor(player: Player, timeout: number?): any
	local t0 = os.clock()
	while player.Parent and not DataService.Profiles[player] and os.clock() - t0 < (timeout or 15) do
		task.wait(0.1)
	end
	return DataService.Profiles[player]
end

function DataService.Snapshot(player: Player)
	local p = DataService.Profiles[player]
	if not p then
		return nil
	end
	return {
		Coins = p.Coins,
		Wins = p.Wins,
		Races = p.Races,
		BestDistance = p.BestDistance,
		BestTimeMs = p.BestTimeMs or 0,
		BestScore = p.BestScore or 0,
		Owned = p.Owned,
		Equipped = p.Equipped,
		Passes = DataService.Passes[player] or {},
		ServerBoostUntil = DataService.ServerBoostUntil,
		ShowGhost = p.ShowGhost ~= false,
	}
end

function DataService.Push(player: Player)
	local snap = DataService.Snapshot(player)
	if snap then
		Remotes.DataUpdate:FireClient(player, snap)
		refreshLeaderstats(player)
	end
end

function DataService.SetShowGhost(player: Player, enabled: boolean)
	local profile = DataService.Profiles[player]
	if not profile then
		return
	end
	profile.ShowGhost = enabled == true
	DataService.Push(player)
end

function DataService.CoinMultiplier(player: Player): number
	local m = 1
	if DataService.HasPass(player, "DoubleCoins") then
		m *= 2
	end
	if workspace:GetServerTimeNow() < DataService.ServerBoostUntil then
		m *= 2
	end
	return m
end

-- Adds coins. `boosted` applies the 2x pass / server boost multipliers.
function DataService.AddCoins(player: Player, amount: number, boosted: boolean?): number
	local profile = DataService.Profiles[player]
	if not profile or amount <= 0 then
		return 0
	end
	local final = math.floor(amount * (boosted and DataService.CoinMultiplier(player) or 1))
	profile.Coins += final
	profile.TotalCoins += final
	DataService.Push(player)
	return final
end

function DataService.SpendCoins(player: Player, amount: number): boolean
	local profile = DataService.Profiles[player]
	if not profile or profile.Coins < amount then
		return false
	end
	profile.Coins -= amount
	DataService.Push(player)
	return true
end

function DataService.Grant(player: Player, itemId: string): boolean
	local profile = DataService.Profiles[player]
	local resolved = CosmeticsData.ResolveId(itemId)
	if not profile or not resolved or not CosmeticsData.ById[resolved] then
		return false
	end
	local isNew = not profile.Owned[resolved]
	profile.Owned[resolved] = true
	DataService.Push(player)
	return isNew
end

function DataService.Equip(player: Player, category: string, itemId: string?): boolean
	local profile = DataService.Profiles[player]
	if not profile then
		return false
	end
	local resolved: string? = nil
	if itemId ~= nil then
		resolved = CosmeticsData.ResolveId(itemId)
		local item = resolved and CosmeticsData.ById[resolved]
		if not item or item.Category ~= category then
			return false
		end
		if not profile.Owned[resolved :: string] and not CosmeticsData.EnableFreeTestEquip then
			return false
		end
	elseif category == "Wire" or category == "Skin" then
		return false
	end
	profile.Equipped[category] = resolved
	syncCosmeticAttrs(player, profile)
	equipChanged:Fire(player)
	DataService.Push(player)
	return true
end

function DataService.RecordRace(player: Player, distanceMeters: number, won: boolean, finishTimeSec: number?, finalScore: number?)
	local profile = DataService.Profiles[player]
	if not profile then
		return {
			IsNewDistanceRecord = false,
			IsNewTimeRecord = false,
			IsNewScoreRecord = false,
			BestTimeMs = 0,
			BestScore = 0,
			BestDistance = 0,
		}
	end
	local distInt = math.max(0, math.floor(distanceMeters))
	local scoreInt = math.max(0, math.floor(finalScore or 0))
	local isNewDist = distInt > (profile.BestDistance or 0)
	local isNewTime = false
	local isNewScore = false

	profile.Races += 1
	if isNewDist then
		profile.BestDistance = distInt
	end
	if won then
		profile.Wins += 1
		player:SetAttribute("Wins", profile.Wins)
	end
	if finishTimeSec and finishTimeSec > 0 then
		local timeMs = math.max(100, math.floor(finishTimeSec * 1000 + 0.5))
		if (profile.BestTimeMs or 0) == 0 or timeMs < profile.BestTimeMs then
			profile.BestTimeMs = timeMs
			isNewTime = true
		end
	end
	if scoreInt > (profile.BestScore or 0) then
		profile.BestScore = scoreInt
		isNewScore = true
	end

	-- OrderedDataStore 즉시 반영 (양수 정수만 저장)
	if player.UserId > 0 then
		local key = tostring(player.UserId)
		if isNewTime and bestTimeStore and (profile.BestTimeMs or 0) > 0 then
			task.spawn(function()
				pcall(function()
					bestTimeStore:SetAsync(key, profile.BestTimeMs)
				end)
			end)
		end
		if isNewScore and bestScoreStore and (profile.BestScore or 0) > 0 then
			task.spawn(function()
				pcall(function()
					bestScoreStore:SetAsync(key, profile.BestScore)
				end)
			end)
		end
		if isNewDist and bestDistStore and (profile.BestDistance or 0) > 0 then
			task.spawn(function()
				pcall(function()
					bestDistStore:SetAsync(key, profile.BestDistance)
				end)
			end)
		end
	end

	DataService.Push(player)
	return {
		IsNewDistanceRecord = isNewDist,
		IsNewTimeRecord = isNewTime,
		IsNewScoreRecord = isNewScore,
		BestTimeMs = profile.BestTimeMs or 0,
		BestScore = profile.BestScore or 0,
		BestDistance = profile.BestDistance or 0,
	}
end

function DataService.AddRobuxSpent(player: Player, amount: number)
	local profile = DataService.Profiles[player]
	if profile then
		profile.RobuxSpent += amount
	end
end

-- Receipt dedupe (ProcessReceipt can fire multiple times).
function DataService.HasReceipt(player: Player, purchaseId: string): boolean
	local profile = DataService.Profiles[player]
	return profile ~= nil and profile.Receipts[purchaseId] == true
end

function DataService.MarkReceipt(player: Player, purchaseId: string)
	local profile = DataService.Profiles[player]
	if not profile then
		return
	end
	profile.Receipts[purchaseId] = true
	table.insert(profile.ReceiptOrder, purchaseId)
	while #profile.ReceiptOrder > 60 do
		local old = table.remove(profile.ReceiptOrder, 1)
		profile.Receipts[old] = nil
	end
end

------------------------------------------------------------------------
-- load / save
------------------------------------------------------------------------
function DataService.Save(player: Player): boolean
	local profile = DataService.Profiles[player]
	if not profile or loadFailed[player] or not profileStore then
		return false
	end
	local key = "u_" .. player.UserId
	local data = deepCopy(profile)
	local ok = retry(function()
		profileStore:UpdateAsync(key, function()
			return data
		end)
		return true
	end)
	if player.UserId > 0 then
		local uk = tostring(player.UserId)
		if winsStore and (profile.Wins or 0) > 0 then
			pcall(function()
				winsStore:SetAsync(uk, profile.Wins)
			end)
		end
		if donationStore and (profile.RobuxSpent or 0) > 0 then
			pcall(function()
				donationStore:SetAsync(uk, profile.RobuxSpent)
			end)
		end
		if bestTimeStore and (profile.BestTimeMs or 0) > 0 then
			pcall(function()
				bestTimeStore:SetAsync(uk, profile.BestTimeMs)
			end)
		end
		if bestScoreStore and (profile.BestScore or 0) > 0 then
			pcall(function()
				bestScoreStore:SetAsync(uk, profile.BestScore)
			end)
		end
		if bestDistStore and (profile.BestDistance or 0) > 0 then
			pcall(function()
				bestDistStore:SetAsync(uk, profile.BestDistance)
			end)
		end
	end
	return ok
end

local function onPlayerAdded(player: Player)
	local data
	if profileStore then
		local ok, result = retry(function()
			return profileStore:GetAsync("u_" .. player.UserId)
		end)
		if ok then
			data = result
		elseif not RunService:IsStudio() then
			loadFailed[player] = true
			warn("[DataService] Could not load data for", player.Name, "- session will not be saved.")
		end
	end
	if not player.Parent then
		return
	end
	local profile = reconcile(type(data) == "table" and data or defaultProfile())
	DataService.Profiles[player] = profile
	syncCosmeticAttrs(player, profile)
	player:SetAttribute("Wins", profile.Wins)
	setupLeaderstats(player, profile)
	loadPasses(player)
	profileLoaded:Fire(player, profile)
	DataService.Push(player)
	equipChanged:Fire(player)
end

local function onPlayerRemoving(player: Player)
	DataService.Save(player)
	DataService.Profiles[player] = nil
	DataService.Passes[player] = nil
	loadFailed[player] = nil
end

------------------------------------------------------------------------
-- Leaderboards (OrderedDataStore + in-server live merge)
------------------------------------------------------------------------
local nameCache: { [number]: string } = {}
local function resolveUserName(userId: number?): string
	if not userId or userId <= 0 then
		return "게스트"
	end
	local live = Players:GetPlayerByUserId(userId)
	if live then
		nameCache[userId] = live.DisplayName
		return live.DisplayName
	end
	if nameCache[userId] then
		return nameCache[userId]
	end
	local ok, nm = pcall(function()
		return Players:GetNameFromUserIdAsync(userId)
	end)
	if ok and nm then
		nameCache[userId] = nm
		return nm
	end
	return "유저 " .. tostring(userId)
end

-- Top N from an ordered store: { {UserId, Value} }
function DataService.GetTop(which: "Wins" | "Robux" | "BestTime" | "BestScore" | "BestDistance", count: number)
	local store = winsStore
	local ascending = false
	if which == "Robux" then
		store = donationStore
	elseif which == "BestTime" then
		store = bestTimeStore
		ascending = true
	elseif which == "BestScore" then
		store = bestScoreStore
	elseif which == "BestDistance" then
		store = bestDistStore
	end
	if not store then
		return {}
	end
	local ok, pages = pcall(function()
		return store:GetSortedAsync(ascending, count)
	end)
	if not ok or not pages then
		return {}
	end
	local results = {}
	for _, entry in ipairs(pages:GetCurrentPage()) do
		local val = tonumber(entry.value) or 0
		if which ~= "BestTime" or val > 0 then
			table.insert(results, { UserId = tonumber(entry.key), Value = val })
		end
	end
	return results
end

local function mergeLeaderboard(which: "BestTime" | "BestScore" | "BestDistance", ascending: boolean, count: number)
	local byId: { [number]: { UserId: number, Name: string, Value: number } } = {}
	for _, entry in ipairs(DataService.GetTop(which, count)) do
		local uid = entry.UserId
		local val = tonumber(entry.Value) or 0
		if uid and (not ascending or val > 0) then
			byId[uid] = { UserId = uid, Name = resolveUserName(uid), Value = val }
		end
	end
	for plr, prof in pairs(DataService.Profiles) do
		local val = 0
		if which == "BestTime" then
			val = prof.BestTimeMs or 0
		elseif which == "BestScore" then
			val = prof.BestScore or 0
		else
			val = prof.BestDistance or 0
		end
		if val > 0 then
			local existing = byId[plr.UserId]
			if not existing or (ascending and val < existing.Value) or (not ascending and val > existing.Value) then
				byId[plr.UserId] = { UserId = plr.UserId, Name = plr.DisplayName, Value = val }
			end
		end
	end
	local list = {}
	for _, row in pairs(byId) do
		table.insert(list, row)
	end
	table.sort(list, function(a, b)
		if ascending then
			return a.Value < b.Value
		end
		return a.Value > b.Value
	end)
	while #list > count do
		table.remove(list)
	end
	return list
end

function DataService.GetLeaderboardSnapshot(player: Player?)
	local p = player and DataService.Profiles[player] or nil
	return {
		FastestTime = mergeLeaderboard("BestTime", true, 10),
		TopScore = mergeLeaderboard("BestScore", false, 10),
		TopDistance = mergeLeaderboard("BestDistance", false, 10),
		Self = player and {
			UserId = player.UserId,
			Name = player.DisplayName,
			BestTimeMs = p and (p.BestTimeMs or 0) or 0,
			BestScore = p and (p.BestScore or 0) or 0,
			BestDistance = p and (p.BestDistance or 0) or 0,
			Wins = p and (p.Wins or 0) or 0,
		} or nil,
	}
end

function DataService.Start()
	if started then
		return
	end
	started = true
	Players.PlayerAdded:Connect(onPlayerAdded)
	Players.PlayerRemoving:Connect(onPlayerRemoving)
	for _, p in ipairs(Players:GetPlayers()) do
		task.spawn(onPlayerAdded, p)
	end

	Remotes.GetProfile.OnServerInvoke = function(player)
		DataService.WaitFor(player, 10)
		return DataService.Snapshot(player)
	end

	Remotes.GetLeaderboard.OnServerInvoke = function(player)
		DataService.WaitFor(player, 5)
		return DataService.GetLeaderboardSnapshot(player)
	end

	task.spawn(function()
		while true do
			task.wait(Config.Data.AutoSaveInterval)
			for _, p in ipairs(Players:GetPlayers()) do
				task.spawn(DataService.Save, p)
			end
		end
	end)

	game:BindToClose(function()
		local pending = 0
		for _, p in ipairs(Players:GetPlayers()) do
			pending += 1
			task.spawn(function()
				DataService.Save(p)
				pending -= 1
			end)
		end
		local t0 = os.clock()
		while pending > 0 and os.clock() - t0 < 25 do
			task.wait(0.2)
		end
	end)
end

return DataService
