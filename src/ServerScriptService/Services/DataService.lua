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

local profileStore, winsStore, donationStore
do
	local ok, err = pcall(function()
		profileStore = DataStoreService:GetDataStore(Config.Data.ProfileStore)
		winsStore = DataStoreService:GetOrderedDataStore(Config.Data.WinsStore)
		donationStore = DataStoreService:GetOrderedDataStore(Config.Data.DonationStore)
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
		Version = 1,
		Coins = 300,
		Wins = 0,
		Races = 0,
		BestDistance = 0,
		TotalCoins = 0,
		RobuxSpent = 0,
		Owned = owned,
		Equipped = {
			Wire = defaults.Wire,
			Trail = defaults.Trail,
		},
		Receipts = {},
		ReceiptOrder = {},
	}
end

local function reconcile(data: any)
	local template = defaultProfile()
	for k, v in pairs(template) do
		if data[k] == nil then
			data[k] = deepCopy(v)
		end
	end
	for id in pairs(template.Owned) do
		data.Owned[id] = true
	end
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
local function setupLeaderstats(player: Player, profile: any)
	local ls = Instance.new("Folder")
	ls.Name = "leaderstats"
	local wins = Instance.new("IntValue")
	wins.Name = "🏆 Wins"
	wins.Value = profile.Wins
	wins.Parent = ls
	local coins = Instance.new("IntValue")
	coins.Name = "🪙 Coins"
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
	local w = ls:FindFirstChild("🏆 Wins") :: IntValue?
	local c = ls:FindFirstChild("🪙 Coins") :: IntValue?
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
			profile.Owned["wire_emperor"] = true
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
		Owned = p.Owned,
		Equipped = p.Equipped,
		Passes = DataService.Passes[player] or {},
		ServerBoostUntil = DataService.ServerBoostUntil,
	}
end

function DataService.Push(player: Player)
	local snap = DataService.Snapshot(player)
	if snap then
		Remotes.DataUpdate:FireClient(player, snap)
		refreshLeaderstats(player)
	end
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
	if not profile or not CosmeticsData.ById[itemId] then
		return false
	end
	local isNew = not profile.Owned[itemId]
	profile.Owned[itemId] = true
	DataService.Push(player)
	return isNew
end

function DataService.Equip(player: Player, category: string, itemId: string?): boolean
	local profile = DataService.Profiles[player]
	if not profile then
		return false
	end
	if itemId ~= nil then
		local item = CosmeticsData.ById[itemId]
		if not item or item.Category ~= category or not profile.Owned[itemId] then
			return false
		end
	elseif category == "Wire" or category == "Trail" then
		return false -- wires & trails always need something equipped
	end
	profile.Equipped[category] = itemId
	player:SetAttribute("WireSkin", profile.Equipped.Wire)
	equipChanged:Fire(player)
	DataService.Push(player)
	return true
end

function DataService.RecordRace(player: Player, distanceMeters: number, won: boolean)
	local profile = DataService.Profiles[player]
	if not profile then
		return
	end
	profile.Races += 1
	profile.BestDistance = math.max(profile.BestDistance, math.floor(distanceMeters))
	if won then
		profile.Wins += 1
	end
	DataService.Push(player)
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
		if winsStore and profile.Wins > 0 then
			pcall(function()
				winsStore:SetAsync(tostring(player.UserId), profile.Wins)
			end)
		end
		if donationStore and profile.RobuxSpent > 0 then
			pcall(function()
				donationStore:SetAsync(tostring(player.UserId), profile.RobuxSpent)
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
	player:SetAttribute("WireSkin", profile.Equipped.Wire)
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

-- Top N from an ordered store: { {UserId, Value} }
function DataService.GetTop(which: "Wins" | "Robux", count: number)
	local store = which == "Wins" and winsStore or donationStore
	if not store then
		return {}
	end
	local ok, pages = pcall(function()
		return store:GetSortedAsync(false, count)
	end)
	if not ok or not pages then
		return {}
	end
	local results = {}
	for _, entry in ipairs(pages:GetCurrentPage()) do
		table.insert(results, { UserId = tonumber(entry.key), Value = entry.value })
	end
	return results
end

return DataService
