--[[
	LeaderboardStatues.server.lua  (ServerScriptService.LeaderboardStatues)
	Populates the Sky Plaza Hall-of-Fame pedestals with real-time avatar statues
	of the #1 Most Wins champion and #1 Top Supporter (Players:CreateHumanoidModelFromUserId),
	plus updates the Hall-of-Fame Top-10 Wins board.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Modules = ReplicatedStorage:WaitForChild("Modules")
local Config = require(Modules.Config)
local CosmeticsData = require(Modules.CosmeticsData)
local CosmeticBuilder = require(Modules.CosmeticBuilder)

local Services = ServerScriptService:WaitForChild("Services")
local DataService = require(Services:WaitForChild("DataService"))

DataService.Start()

local nameCache: { [number]: string } = {}
local currentUserId: { [string]: number? } = {}

local function getUsername(userId: number): string
	if nameCache[userId] then
		return nameCache[userId]
	end
	local live = Players:GetPlayerByUserId(userId)
	if live then
		nameCache[userId] = live.DisplayName
		return live.DisplayName
	end
	local ok, name = pcall(function()
		return Players:GetNameFromUserIdAsync(userId)
	end)
	if ok and name then
		nameCache[userId] = name
		return name
	end
	return "러너 #" .. tostring(userId)
end

-- Merge OrderedDataStore results with live players in this server so fresh/Studio
-- sessions always display real statues immediately.
local function getMergedTop(which: "Wins" | "Robux", count: number)
	local byId: { [number]: number } = {}
	for _, entry in ipairs(DataService.GetTop(which, count)) do
		if entry.UserId and entry.UserId > 0 then
			byId[entry.UserId] = math.max(byId[entry.UserId] or 0, entry.Value)
		end
	end
	for _, player in ipairs(Players:GetPlayers()) do
		local profile = DataService.Get(player)
		if profile and player.UserId > 0 then
			local val = which == "Wins" and profile.Wins or profile.RobuxSpent
			if val > 0 or next(byId) == nil then
				byId[player.UserId] = math.max(byId[player.UserId] or 0, val)
			end
		end
	end
	local list = {}
	for uid, val in pairs(byId) do
		table.insert(list, { UserId = uid, Value = val })
	end
	table.sort(list, function(a, b)
		if a.Value ~= b.Value then
			return a.Value > b.Value
		end
		return a.UserId < b.UserId
	end)
	while #list > count do
		table.remove(list)
	end
	return list
end

local function updatePlaque(pedestal: Instance, name: string, stat: string)
	local gui = pedestal:FindFirstChild("PlaqueGui", true)
	if not gui then
		return
	end
	local n = gui:FindFirstChild("NameText") :: TextLabel?
	local s = gui:FindFirstChild("StatText") :: TextLabel?
	if n then
		n.Text = name
	end
	if s then
		s.Text = stat
	end
end

local function buildStatue(pedestal: Instance, key: string, userId: number, statText: string, auraId: string)
	local point = pedestal:FindFirstChild("StatuePoint_" .. key, true) :: BasePart?
	if not point then
		return
	end
	local displayName = getUsername(userId)
	updatePlaque(pedestal, displayName, statText)

	if currentUserId[key] == userId and pedestal:FindFirstChild("StatueRig") then
		return
	end
	currentUserId[key] = userId

	local old = pedestal:FindFirstChild("StatueRig")
	if old then
		old:Destroy()
	end

	local ok, rig = pcall(function()
		return Players:CreateHumanoidModelFromUserId(userId)
	end)
	if not ok or not rig then
		warn("[LeaderboardStatues] Could not create statue for userId", userId, rig)
		return
	end

	rig.Name = "StatueRig"
	pcall(function()
		rig:ScaleTo(1.28)
	end)

	local hum = rig:FindFirstChildOfClass("Humanoid")
	if hum then
		hum.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
		hum.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff
		hum.EvaluateStateMachine = false
	end

	for _, d in ipairs(rig:GetDescendants()) do
		if d:IsA("BasePart") then
			d.Anchored = true
			d.CanCollide = false
		elseif d:IsA("Script") or d:IsA("LocalScript") then
			d:Destroy()
		end
	end

	rig.Parent = pedestal

	-- Align statue feet onto the pedestal surface, facing the plaza (+Z)
	local root = rig:FindFirstChild("HumanoidRootPart") :: BasePart?
	if root then
		local _, size = rig:GetBoundingBox()
		local targetCF = CFrame.new(point.Position + Vector3.new(0, size.Y * 0.5, 0)) * CFrame.Angles(0, math.pi, 0)
		local currentCF = rig:GetBoundingBox()
		local delta = targetCF * currentCF:Inverse()
		rig:PivotTo(delta * rig:GetPivot())

		local auraDef = CosmeticsData.ById[auraId]
		if auraDef then
			CosmeticBuilder.BuildAura(auraDef, rig)
		end
	end
end

local function formatTimeMs(ms: number): string
	if not ms or ms <= 0 then
		return "--:--.--"
	end
	local totalSec = ms / 1000
	local mins = math.floor(totalSec / 60)
	local secs = math.floor(totalSec % 60)
	local cs = math.floor((totalSec - math.floor(totalSec)) * 100)
	return string.format("%02d:%02d.%02d", mins, secs, cs)
end

local function addBoardRow(gui: Instance, order: number, rank: number, name: string, valText: string, accent: Color3)
	local rankColors = {
		Color3.fromRGB(255, 210, 70),
		Color3.fromRGB(210, 224, 240),
		Color3.fromRGB(235, 155, 95),
	}
	local row = Instance.new("Frame")
	row.BackgroundColor3 = rank <= 3 and Color3.fromRGB(48, 38, 86) or Color3.fromRGB(28, 24, 52)
	row.BackgroundTransparency = 0.15
	row.Size = UDim2.new(1, 0, 0, 32)
	row.LayoutOrder = order
	row.Parent = gui

	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, 8)
	c.Parent = row

	local col = rankColors[rank] or Color3.fromRGB(220, 214, 244)
	if rank <= 3 then
		local st = Instance.new("UIStroke")
		st.Color = col
		st.Thickness = 1.5
		st.Parent = row
	end

	local rankLabel = Instance.new("TextLabel")
	rankLabel.BackgroundTransparency = 1
	rankLabel.Position = UDim2.fromOffset(10, 0)
	rankLabel.Size = UDim2.new(0, 48, 1, 0)
	rankLabel.Font = Enum.Font.GothamBlack
	rankLabel.Text = tostring(rank) .. "위"
	rankLabel.TextScaled = true
	rankLabel.TextColor3 = col
	rankLabel.TextXAlignment = Enum.TextXAlignment.Left
	rankLabel.Parent = row

	local nameLabel = Instance.new("TextLabel")
	nameLabel.BackgroundTransparency = 1
	nameLabel.Position = UDim2.fromOffset(60, 0)
	nameLabel.Size = UDim2.new(1, -172, 1, 0)
	nameLabel.Font = Enum.Font.GothamBold
	nameLabel.Text = name
	nameLabel.TextScaled = true
	nameLabel.TextColor3 = Color3.new(1, 1, 1)
	nameLabel.TextXAlignment = Enum.TextXAlignment.Left
	nameLabel.Parent = row

	local valLabel = Instance.new("TextLabel")
	valLabel.BackgroundTransparency = 1
	valLabel.Position = UDim2.new(1, -108, 0, 0)
	valLabel.Size = UDim2.new(0, 100, 1, 0)
	valLabel.Font = Enum.Font.GothamBlack
	valLabel.Text = valText
	valLabel.TextScaled = true
	valLabel.TextColor3 = accent
	valLabel.TextXAlignment = Enum.TextXAlignment.Right
	valLabel.Parent = row
end

local function updateHallBoard(lobby: Instance, snap: any)
	local gui = lobby:FindFirstChild("BoardGui", true) :: SurfaceGui?
	if not gui then
		return
	end
	gui:ClearAllChildren()

	local pad = Instance.new("UIPadding")
	pad.PaddingLeft = UDim.new(0, 16)
	pad.PaddingRight = UDim.new(0, 16)
	pad.PaddingTop = UDim.new(0, 12)
	pad.PaddingBottom = UDim.new(0, 12)
	pad.Parent = gui

	local list = Instance.new("UIListLayout")
	list.Padding = UDim.new(0, 5)
	list.SortOrder = Enum.SortOrder.LayoutOrder
	list.Parent = gui

	local header = Instance.new("TextLabel")
	header.BackgroundTransparency = 1
	header.Size = UDim2.new(1, 0, 0, 38)
	header.Font = Enum.Font.GothamBlack
	header.Text = "🏆 최단 클리어 / 최고 점수"
	header.TextScaled = true
	header.TextColor3 = Color3.fromRGB(255, 214, 80)
	header.LayoutOrder = 0
	header.Parent = gui

	local order = 1
	local timeSec = Instance.new("TextLabel")
	timeSec.BackgroundTransparency = 1
	timeSec.Size = UDim2.new(1, 0, 0, 26)
	timeSec.Font = Enum.Font.GothamBlack
	timeSec.Text = "⏱ 최단 클리어 TOP 5"
	timeSec.TextScaled = true
	timeSec.TextColor3 = Color3.fromRGB(112, 232, 255)
	timeSec.TextXAlignment = Enum.TextXAlignment.Left
	timeSec.LayoutOrder = order
	timeSec.Parent = gui
	order += 1

	local fast = (snap and snap.FastestTime) or {}
	if #fast == 0 then
		local empty = Instance.new("TextLabel")
		empty.BackgroundTransparency = 1
		empty.Size = UDim2.new(1, 0, 0, 26)
		empty.Font = Enum.Font.GothamBold
		empty.Text = "완주하고 첫 기록을 세워보세요!"
		empty.TextScaled = true
		empty.TextColor3 = Color3.fromRGB(190, 180, 220)
		empty.LayoutOrder = order
		empty.Parent = gui
		order += 1
	else
		for i = 1, math.min(5, #fast) do
			local e = fast[i]
			addBoardRow(gui, order, i, e.Name or getUsername(e.UserId), formatTimeMs(e.Value), Color3.fromRGB(120, 238, 255))
			order += 1
		end
	end

	local scoreSec = Instance.new("TextLabel")
	scoreSec.BackgroundTransparency = 1
	scoreSec.Size = UDim2.new(1, 0, 0, 26)
	scoreSec.Font = Enum.Font.GothamBlack
	scoreSec.Text = "⭐ 최고 점수 TOP 5"
	scoreSec.TextScaled = true
	scoreSec.TextColor3 = Color3.fromRGB(255, 224, 110)
	scoreSec.TextXAlignment = Enum.TextXAlignment.Left
	scoreSec.LayoutOrder = order
	scoreSec.Parent = gui
	order += 1

	local topScore = (snap and snap.TopScore) or {}
	if #topScore == 0 then
		local empty = Instance.new("TextLabel")
		empty.BackgroundTransparency = 1
		empty.Size = UDim2.new(1, 0, 0, 26)
		empty.Font = Enum.Font.GothamBold
		empty.Text = "레이스를 달려 최고 점수에 도전!"
		empty.TextScaled = true
		empty.TextColor3 = Color3.fromRGB(190, 180, 220)
		empty.LayoutOrder = order
		empty.Parent = gui
	else
		for i = 1, math.min(5, #topScore) do
			local e = topScore[i]
			addBoardRow(gui, order, i, e.Name or getUsername(e.UserId), tostring(e.Value) .. "점", Color3.fromRGB(255, 224, 110))
			order += 1
		end
	end
end

local function refresh()
	local lobby = workspace:WaitForChild("Lobby", 30)
	if not lobby then
		return
	end
	local topWins = getMergedTop("Wins", 10)
	local topDonors = getMergedTop("Robux", 3)

	local winsPedestal = lobby:FindFirstChild("Pedestal_Wins")
	if winsPedestal and topWins[1] then
		local w = topWins[1].Value
		buildStatue(winsPedestal, "Wins", topWins[1].UserId, string.format("🏆 %d승", w), "aura_cosmic_nebula")
	end

	local donorPedestal = lobby:FindFirstChild("Pedestal_Donor")
	if donorPedestal and topDonors[1] then
		local r = topDonors[1].Value
		buildStatue(donorPedestal, "Donor", topDonors[1].UserId, string.format("💎 %d R$", r), "aura_sandevistan")
	end

	local snap = DataService.GetLeaderboardSnapshot(nil)
	updateHallBoard(lobby, snap)
end

task.spawn(function()
	task.wait(4)
	while true do
		pcall(refresh)
		task.wait(Config.Statues.RefreshInterval)
	end
end)

DataService.ProfileLoaded:Connect(function()
	task.delay(2, function()
		pcall(refresh)
	end)
end)
