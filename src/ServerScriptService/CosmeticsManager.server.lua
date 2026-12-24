--[[
	CosmeticsManager.server.lua  (ServerScriptService.CosmeticsManager)
	Applies equipped cosmetics (Trail, Aura, Outfit) + VIP overhead title onto
	each player's character whenever they spawn or change loadout.
	Handles EquipItem & GachaRoll RemoteFunctions, and exposes RollCrate() so
	Monetization can grant paid Dragon Crates through the exact same logic.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Modules = ReplicatedStorage:WaitForChild("Modules")
local CosmeticsData = require(Modules.CosmeticsData)
local CosmeticBuilder = require(Modules.CosmeticBuilder)
local Remotes = ReplicatedStorage:WaitForChild("Remotes")

local Services = ServerScriptService:WaitForChild("Services")
local DataService = require(Services:WaitForChild("DataService"))

DataService.Start()

local rng = Random.new()
local rollCooldown: { [Player]: number } = {}

------------------------------------------------------------------------
-- VIP / Wins overhead badge (Lobby flex)
------------------------------------------------------------------------
local function applyNameplate(player: Player, character: Model)
	local head = character:FindFirstChild("Head") :: BasePart?
	if not head then
		return
	end
	local old = head:FindFirstChild("RunnerTag")
	if old then
		old:Destroy()
	end

	local isVIP = DataService.HasPass(player, "VIP")
	local profile = DataService.Get(player)
	local wins = profile and profile.Wins or 0
	if not isVIP and wins <= 0 then
		return
	end

	local bb = Instance.new("BillboardGui")
	bb.Name = "RunnerTag"
	bb.Adornee = head
	bb.Size = UDim2.fromOffset(210, 56)
	bb.StudsOffset = Vector3.new(0, 3.2, 0)
	bb.MaxDistance = 75
	bb.AlwaysOnTop = false
	bb.Parent = head

	local layout = Instance.new("UIListLayout")
	layout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	layout.VerticalAlignment = Enum.VerticalAlignment.Bottom
	layout.Padding = UDim.new(0, 2)
	layout.Parent = bb

	if isVIP then
		local vip = Instance.new("TextLabel")
		vip.Name = "VIPBadge"
		vip.BackgroundColor3 = Color3.fromRGB(30, 20, 48)
		vip.BackgroundTransparency = 0.2
		vip.Size = UDim2.fromOffset(110, 24)
		vip.Font = Enum.Font.GothamBlack
		vip.Text = "👑 VIP"
		vip.TextScaled = true
		vip.TextColor3 = Color3.fromRGB(255, 224, 90)
		vip.LayoutOrder = 1
		vip.Parent = bb
		local c = Instance.new("UICorner")
		c.CornerRadius = UDim.new(1, 0)
		c.Parent = vip
		local s = Instance.new("UIStroke")
		s.Color = Color3.fromRGB(255, 190, 40)
		s.Thickness = 2
		s.Parent = vip
		local ts = Instance.new("UIStroke")
		ts.ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual
		ts.Color = Color3.fromRGB(20, 12, 0)
		ts.Thickness = 2
		ts.Parent = vip
	end

	if wins > 0 then
		local w = Instance.new("TextLabel")
		w.Name = "WinsBadge"
		w.BackgroundTransparency = 1
		w.Size = UDim2.fromOffset(180, 22)
		w.Font = Enum.Font.GothamBold
		w.Text = string.format("🏆 %d승", wins)
		w.TextScaled = true
		w.TextColor3 = Color3.fromRGB(255, 244, 210)
		w.LayoutOrder = 2
		w.Parent = bb
		local ts = Instance.new("UIStroke")
		ts.ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual
		ts.Color = Color3.fromRGB(16, 12, 28)
		ts.Thickness = 2
		ts.Parent = w
	end
end

------------------------------------------------------------------------
-- Apply equipped cosmetics to character
------------------------------------------------------------------------
local function applyCharacterCosmetics(player: Player, character: Model)
	if not character or not character.Parent then
		return
	end
	local profile = DataService.Get(player)
	if not profile then
		return
	end

	local root = character:WaitForChild("HumanoidRootPart", 5) :: BasePart?
	local head = character:WaitForChild("Head", 5) :: BasePart?
	if not root or not head or not character.Parent then
		return
	end

	CosmeticBuilder.ClearCharacter(character)

	local equipped = profile.Equipped or {}
	local skinId = CosmeticsData.ResolveId(equipped.Skin) or "skin_ninja_basic"
	local wireId = CosmeticsData.ResolveId(equipped.Wire) or "wire_classic_rope"
	local auraId = equipped.Aura and CosmeticsData.ResolveId(equipped.Aura) or nil

	player:SetAttribute("SkinId", skinId)
	player:SetAttribute("WireSkin", wireId)
	player:SetAttribute("AuraId", auraId or "")

	local skinDef = CosmeticsData.ById[skinId] or CosmeticsData.ById["skin_ninja_basic"]
	if skinDef then
		CosmeticBuilder.BuildSkin(skinDef, character)
	end

	local auraDef = auraId and CosmeticsData.ById[auraId]
	if auraDef then
		CosmeticBuilder.BuildAura(auraDef, character)
	end

	applyNameplate(player, character)
end

local function hookPlayer(player: Player)
	player.CharacterAdded:Connect(function(char)
		task.defer(function()
			DataService.WaitFor(player, 10)
			applyCharacterCosmetics(player, char)
		end)
	end)
	if player.Character then
		task.defer(function()
			DataService.WaitFor(player, 10)
			if player.Character then
				applyCharacterCosmetics(player, player.Character)
			end
		end)
	end
end

Players.PlayerAdded:Connect(hookPlayer)
for _, p in ipairs(Players:GetPlayers()) do
	hookPlayer(p)
end

DataService.EquipChanged:Connect(function(player)
	if player.Character then
		applyCharacterCosmetics(player, player.Character)
	end
end)

DataService.ProfileLoaded:Connect(function(player)
	if player.Character then
		applyCharacterCosmetics(player, player.Character)
	end
end)

------------------------------------------------------------------------
-- Equip RemoteFunction
------------------------------------------------------------------------
Remotes.EquipItem.OnServerInvoke = function(player: Player, category: any, itemId: any)
	if type(category) ~= "string" then
		return { Ok = false, Error = "Invalid category" }
	end
	if itemId ~= nil and type(itemId) ~= "string" then
		return { Ok = false, Error = "Invalid item" }
	end
	local ok = DataService.Equip(player, category, itemId)
	return { Ok = ok }
end

------------------------------------------------------------------------
-- Gacha Roll logic (shared via BindableFunction for Monetization)
------------------------------------------------------------------------
local function pickRarity(weights: { [string]: number }): string
	local total = 0
	for _, r in ipairs(CosmeticsData.RarityOrder) do
		total += weights[r] or 0
	end
	local roll = rng:NextNumber() * total
	for _, r in ipairs(CosmeticsData.RarityOrder) do
		roll -= weights[r] or 0
		if roll <= 0 then
			return r
		end
	end
	return "Common"
end

local function grantCrateRoll(player: Player, crateId: string)
	local crate = CosmeticsData.CrateById[crateId]
	if not crate then
		return { Ok = false, Error = "Unknown crate" }
	end

	local rarity = pickRarity(crate.Weights)
	local pool = CosmeticsData.GetPool(rarity)
	if #pool == 0 then
		pool = CosmeticsData.GetPool("Rare")
	end
	local item = pool[rng:NextInteger(1, #pool)]
	local isNew = DataService.Grant(player, item.Id)
	local refund = 0
	if not isNew then
		refund = CosmeticsData.DuplicateRefund[item.Rarity] or 50
		DataService.AddCoins(player, refund, false)
	end

	-- Server-wide flex announcement for Legendary+ pulls!
	if item.Rarity == "Legendary" or item.Rarity == "Mythic" then
		local rarityInfo = CosmeticsData.Rarities[item.Rarity]
		local catInfo = CosmeticsData.CategoryInfo[item.Category]
		local catDisplay = catInfo and catInfo.Display or item.Category
		local icon = item.Rarity == "Mythic" and "🐉" or "🌟"
		Remotes.Announce:FireAllClients({
			Kind = "Gacha",
			Icon = icon,
			Title = string.format("%s님이 [%s] 등급 획득!", player.DisplayName, rarityInfo.Display),
			Body = string.format("%s (%s)", item.Name, catDisplay),
			Color = rarityInfo.Color,
		})
	end

	return {
		Ok = true,
		ItemId = item.Id,
		IsNew = isNew,
		Refund = refund,
		CrateId = crateId,
	}
end

-- Expose for Monetization.server.lua (paid Dragon Crate)
local rollBindable = Instance.new("BindableFunction")
rollBindable.Name = "GrantCrateRoll"
rollBindable.OnInvoke = grantCrateRoll
rollBindable.Parent = ServerScriptService

Remotes.GachaRoll.OnServerInvoke = function(player: Player, crateId: any)
	if type(crateId) ~= "string" then
		return { Ok = false, Error = "잘못된 상자입니다." }
	end
	local now = os.clock()
	if rollCooldown[player] and now - rollCooldown[player] < 0.7 then
		return { Ok = false, Error = "잠시 후 다시 시도하세요!" }
	end
	rollCooldown[player] = now

	local crate = CosmeticsData.CrateById[crateId]
	if not crate then
		return { Ok = false, Error = "알 수 없는 상자입니다." }
	end
	if crate.Currency ~= "Coins" then
		return { Ok = false, Error = "로벅스 상점에서 구매해 주세요." }
	end
	if not DataService.SpendCoins(player, crate.Price) then
		return { Ok = false, Error = "엽전이 부족합니다!" }
	end
	return grantCrateRoll(player, crateId)
end

Players.PlayerRemoving:Connect(function(player)
	rollCooldown[player] = nil
end)
