--[[
	Monetization.server.lua  (ServerScriptService.Monetization)
	Handles GamePasses (2x Coins, Coin Magnet, VIP) and Developer Products
	(Instant Revive, Server 2x Coins 10 min + lobby fireworks, Coin Packs, Dragon Crate).
	In Studio, items whose Id == 0 are granted directly when Config.TestPurchasesInStudio
	is true so the entire economy & VFX flow can be tested without publishing IDs first.
]]

local Players = game:GetService("Players")
local MarketplaceService = game:GetService("MarketplaceService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local RunService = game:GetService("RunService")

local Modules = ReplicatedStorage:WaitForChild("Modules")
local Config = require(Modules.Config)
local Remotes = ReplicatedStorage:WaitForChild("Remotes")

local Services = ServerScriptService:WaitForChild("Services")
local DataService = require(Services:WaitForChild("DataService"))

DataService.Start()

------------------------------------------------------------------------
-- Lookup maps by numeric ID
------------------------------------------------------------------------
local passKeyById: { [number]: string } = {}
for key, info in pairs(Config.GamePasses) do
	if info.Id and info.Id > 0 then
		passKeyById[info.Id] = key
	end
end

local productKeyById: { [number]: string } = {}
for key, info in pairs(Config.Products) do
	if info.Id and info.Id > 0 then
		productKeyById[info.Id] = key
	end
end

------------------------------------------------------------------------
-- Product & Pass grant handlers
------------------------------------------------------------------------
local function announceServerBoost(player: Player)
	local info = Config.Products.ServerBoost
	local now = workspace:GetServerTimeNow()
	DataService.ServerBoostUntil = math.max(DataService.ServerBoostUntil, now) + (info.Duration or 600)

	-- Sync new timer to everyone
	for _, p in ipairs(Players:GetPlayers()) do
		DataService.Push(p)
	end

	Remotes.Announce:FireAllClients({
		Kind = "ServerBoost",
		Icon = "🎆",
		Title = string.format("%s ACTIVATED 2x SERVER COINS!", string.upper(player.DisplayName)),
		Body = "Everyone earns DOUBLE COINS for 10 minutes!",
		Color = Color3.fromRGB(90, 220, 255),
		Fireworks = true,
		ServerBoostUntil = DataService.ServerBoostUntil,
	})
end

local function grantGamePass(player: Player, key: string)
	local info = Config.GamePasses[key]
	if not info then
		return
	end
	if DataService.HasPass(player, key) then
		return
	end
	DataService.GrantPass(player, key)
	DataService.AddRobuxSpent(player, info.Price or 0)

	if key == "VIP" then
		-- Equip the exclusive Golden Emperor wire automatically if they still have default
		local profile = DataService.Get(player)
		if profile and (profile.Equipped.Wire == "wire_hemp" or not profile.Equipped.Wire) then
			DataService.Equip(player, "Wire", "wire_emperor")
		end
		Remotes.Announce:FireAllClients({
			Kind = "VIP",
			Icon = "👑",
			Title = string.format("%s BECAME A VIP!", string.upper(player.DisplayName)),
			Body = "Unlocked Golden Emperor Wire & +35 bonus coins every race!",
			Color = Color3.fromRGB(255, 214, 70),
			Fireworks = true,
		})
	else
		Remotes.Announce:FireClient(player, {
			Kind = "Purchase",
			Icon = info.Icon or "✨",
			Title = string.upper(info.Name) .. " UNLOCKED!",
			Body = info.Description,
			Color = info.Colors and info.Colors[1] or Color3.fromRGB(255, 214, 70),
		})
	end
end

local function grantProduct(player: Player, key: string): boolean
	local info = Config.Products[key]
	if not info then
		return false
	end

	if key == "Revive" then
		local fn = ServerScriptService:FindFirstChild("RevivePlayer") :: BindableFunction?
		if not fn then
			return false
		end
		local ok = fn:Invoke(player)
		if not ok then
			return false
		end
		DataService.AddRobuxSpent(player, info.Price or 0)
		return true
	elseif key == "ServerBoost" then
		DataService.AddRobuxSpent(player, info.Price or 0)
		announceServerBoost(player)
		return true
	elseif key == "CoinsSmall" or key == "CoinsLarge" then
		DataService.AddRobuxSpent(player, info.Price or 0)
		DataService.AddCoins(player, info.Coins or 0, false)
		Remotes.Announce:FireClient(player, {
			Kind = "Purchase",
			Icon = info.Icon or "🪙",
			Title = string.format("+%d COINS RECEIVED!", info.Coins or 0),
			Body = "Thank you for supporting WIRE RUSH!",
			Color = Color3.fromRGB(255, 214, 70),
		})
		return true
	elseif key == "MythicCrate" then
		local fn = ServerScriptService:FindFirstChild("GrantCrateRoll") :: BindableFunction?
		if not fn then
			return false
		end
		local result = fn:Invoke(player, "dragon")
		if not result or not result.Ok then
			return false
		end
		DataService.AddRobuxSpent(player, info.Price or 0)
		Remotes.RaceEvent:FireClient(player, {
			Kind = "CrateResult",
			Result = result,
		})
		return true
	end

	return false
end

------------------------------------------------------------------------
-- Client purchase trigger
------------------------------------------------------------------------
local purchaseCooldown: { [Player]: number } = {}

Remotes.BuyItem.OnServerEvent:Connect(function(player: Player, kind: any, key: any)
	if type(kind) ~= "string" or type(key) ~= "string" then
		return
	end
	local now = os.clock()
	if purchaseCooldown[player] and now - purchaseCooldown[player] < 0.6 then
		return
	end
	purchaseCooldown[player] = now

	local canTest = RunService:IsStudio() and Config.TestPurchasesInStudio

	if kind == "Pass" then
		local info = Config.GamePasses[key]
		if not info or DataService.HasPass(player, key) then
			return
		end
		if info.Id and info.Id > 0 then
			MarketplaceService:PromptGamePassPurchase(player, info.Id)
		elseif canTest then
			grantGamePass(player, key)
		else
			warn(string.format("[Monetization] GamePass '%s' has Id = 0. Set its real ID in Config.lua.", key))
		end
	elseif kind == "Product" then
		local info = Config.Products[key]
		if not info then
			return
		end
		if info.Id and info.Id > 0 then
			MarketplaceService:PromptProductPurchase(player, info.Id)
		elseif canTest then
			grantProduct(player, key)
		else
			warn(string.format("[Monetization] Product '%s' has Id = 0. Set its real ID in Config.lua.", key))
		end
	end
end)

------------------------------------------------------------------------
-- MarketplaceService callbacks
------------------------------------------------------------------------
MarketplaceService.PromptGamePassPurchaseFinished:Connect(function(player: Player, passId: number, purchased: boolean)
	if not purchased then
		return
	end
	local key = passKeyById[passId]
	if key then
		grantGamePass(player, key)
	end
end)

MarketplaceService.ProcessReceipt = function(receiptInfo)
	local player = Players:GetPlayerByUserId(receiptInfo.PlayerId)
	if not player then
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end
	local profile = DataService.WaitFor(player, 10)
	if not profile then
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end

	if DataService.HasReceipt(player, receiptInfo.PurchaseId) then
		return Enum.ProductPurchaseDecision.PurchaseGranted
	end

	local key = productKeyById[receiptInfo.ProductId]
	if not key then
		warn("[Monetization] Unknown ProductId in ProcessReceipt:", receiptInfo.ProductId)
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end

	local ok, granted = pcall(grantProduct, player, key)
	if not ok or not granted then
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end

	DataService.MarkReceipt(player, receiptInfo.PurchaseId)
	task.spawn(DataService.Save, player)
	return Enum.ProductPurchaseDecision.PurchaseGranted
end

Players.PlayerRemoving:Connect(function(player)
	purchaseCooldown[player] = nil
end)
