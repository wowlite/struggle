--[[
	MatchManager.server.lua  (ServerScriptService.MatchManager)
	원작 '고군분투' 스타일 수동 시작 / 즉시 결과창 / 빠른 재도전 매치 매니저:
	  - 접속 시 시작 기와지붕 위에 멈춰 대기 (Ready 상태, 자동 출발 없음)
	  - [게임 시작] 버튼(또는 Space/클릭) -> 즉시 출발 (Racing 상태)
	  - 낙사·장애물 충돌 시 즉시 멈춤 + 결과창 (이어달리기 없음)
	  - 결과창 [다시 하기(R)] -> 딜레이 없이 즉시 새 판 시작 / [로비로] -> 시작 대기 지점 복귀
]]

local Players = game:GetService("Players")
local PhysicsService = game:GetService("PhysicsService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Modules = ReplicatedStorage:WaitForChild("Modules")
local Config = require(Modules.Config)
local CoinBuilder = require(Modules.CoinBuilder)
local Remotes = ReplicatedStorage:WaitForChild("Remotes")

local Services = ServerScriptService:WaitForChild("Services")
local DataService = require(Services:WaitForChild("DataService"))
local GhostService = require(Services:WaitForChild("GhostService"))
local LobbyBuilder = require(Services:WaitForChild("LobbyBuilder"))
local TrackService = require(Services:WaitForChild("TrackService"))

local States = Config.States

DataService.Start()
GhostService.Start()
CoinBuilder.EnsureTemplates()
local lobbyModel = LobbyBuilder.Build()

------------------------------------------------------------------------
-- Collision group: racers pass cleanly through each other
------------------------------------------------------------------------
pcall(function()
	PhysicsService:RegisterCollisionGroup(Config.CollisionGroups.Racers)
	PhysicsService:CollisionGroupSetCollidable(Config.CollisionGroups.Racers, Config.CollisionGroups.Racers, false)
end)

local function setCharacterGroup(character: Model, group: string)
	for _, d in ipairs(character:GetDescendants()) do
		if d:IsA("BasePart") then
			d.CollisionGroup = group
		end
	end
	character.DescendantAdded:Connect(function(d)
		if d:IsA("BasePart") then
			d.CollisionGroup = group
		end
	end)
end

local function setLobbyBoardText(text: string, color: Color3?)
	local label = lobbyModel:FindFirstChild("BoardText", true) :: TextLabel?
	if label then
		label.Text = text
		if color then
			label.TextColor3 = color
		end
	end
end

local function teleportCharacter(player: Player, cf: CFrame, anchorRoot: boolean?)
	local char = player.Character
	if not char then
		return
	end
	local root = char:FindFirstChild("HumanoidRootPart") :: BasePart?
	local hum = char:FindFirstChildOfClass("Humanoid")
	if not root or not hum then
		return
	end
	root.Anchored = true
	char:PivotTo(cf)
	root.AssemblyLinearVelocity = Vector3.zero
	root.AssemblyAngularVelocity = Vector3.zero
	root.Anchored = anchorRoot == true
	if hum.Health > 0 then
		hum.Health = hum.MaxHealth
	end
	hum.PlatformStand = false
	hum:ChangeState(Enum.HumanoidStateType.Running)
end

local function ensureCharacter(player: Player)
	if not player.Character or not player.Character:FindFirstChild("HumanoidRootPart") then
		pcall(function()
			player:LoadCharacter()
		end)
	end
end

------------------------------------------------------------------------
-- Persistent track & per-player run state
------------------------------------------------------------------------
type RacerData = {
	Player: Player,
	State: string,
	RunId: number,
	StartedAt: number,
	MaxX: number,
	LastX: number,
	Coins: number,
	Combo: number,
	MaxCombo: number,
	ComboBonus: number,
	LastCoinTime: number,
	ClaimedCoins: { [number]: boolean },
	FinishedAt: number?,
	Rewarded: boolean,
}

local currentTrack: any = nil
local racers: { [Player]: RacerData } = {}
local runCounter: { [Player]: number } = {}
local actionCooldown: { [Player]: number } = {}
local startingNow: { [Player]: boolean } = {}

local function computeScore(meters: number, coins: number, maxCombo: number, finished: boolean, finishTimeSec: number?): number
	local sc = Config.Score
	local score = meters * (sc.PerMeter or 10)
		+ coins * (sc.PerCoin or 50)
		+ maxCombo * (sc.PerMaxCombo or 100)
	if finished then
		score += sc.ClearBonus or 5000
		if finishTimeSec and finishTimeSec > 0 then
			local savedSec = math.max(0, (sc.TimeBonusRefSec or 240) - finishTimeSec)
			score += math.floor(savedSec * (sc.TimeBonusPerSec or 25))
		end
	end
	return math.max(0, math.floor(score))
end

local function waitForTrack()
	while not currentTrack do
		task.wait(0.05)
	end
end

-- 전용 3D 한옥 마당 대기 로비에 캐릭터 스폰 (자유 이동 가능, 다른 유저들과 함께 대기)
local function placeInLobby(player: Player)
	waitForTrack()
	if not player.Parent then
		return
	end
	racers[player] = nil
	player:SetAttribute("State", States.Lobby)

	local char = player.Character
	if char and char:FindFirstChild("HumanoidRootPart") then
		teleportCharacter(player, LobbyBuilder.GetSpawnCFrame(), false)
	end

	Remotes.MatchState:FireClient(player, {
		Phase = "Lobby",
		ServerTime = workspace:GetServerTimeNow(),
		ThemeId = "Lobby",
		ThemeName = "한옥 마당 로비",
		StartX = currentTrack.StartX,
		FinishX = currentTrack.FinishX,
		ServerBoostUntil = DataService.ServerBoostUntil,
	})
end

-- [게임 시작] 또는 [다시 하기] 요청 시 즉시 새 판 출발
local function startRun(player: Player)
	waitForTrack()
	if not player.Parent then
		return
	end
	local now = os.clock()
	if actionCooldown[player] and now - actionCooldown[player] < 0.25 then
		return
	end
	actionCooldown[player] = now
	startingNow[player] = true

	ensureCharacter(player)
	if not player.Parent or not player.Character or not player.Character:FindFirstChild("HumanoidRootPart") then
		startingNow[player] = nil
		return
	end

	local nextRunId = (runCounter[player] or 0) + 1
	runCounter[player] = nextRunId

	racers[player] = {
		Player = player,
		State = States.Racing,
		RunId = nextRunId,
		StartedAt = os.clock(),
		MaxX = currentTrack.StartX,
		LastX = currentTrack.StartX,
		Coins = 0,
		Combo = 0,
		MaxCombo = 0,
		ComboBonus = 0,
		LastCoinTime = 0,
		ClaimedCoins = {},
		FinishedAt = nil,
		Rewarded = false,
	}

	teleportCharacter(player, currentTrack.Spawn, false)
	player:SetAttribute("RunId", nextRunId)
	player:SetAttribute("State", States.Racing)

	Remotes.MatchState:FireClient(player, {
		Phase = "Racing",
		RunId = nextRunId,
		ServerTime = workspace:GetServerTimeNow(),
		ThemeId = currentTrack.ThemeId,
		ThemeName = currentTrack.ThemeName,
		StartX = currentTrack.StartX,
		FinishX = currentTrack.FinishX,
		SpawnCF = currentTrack.Spawn,
		ServerBoostUntil = DataService.ServerBoostUntil,
		Coins = currentTrack.Coins,
	})
	Remotes.RaceEvent:FireClient(player, { Kind = "Go" })
	startingNow[player] = nil
end

-- 낙사·장애물 충돌·완주 시 즉시 정지 + 결과창 송출 (이어달리기 없음)
local function endRun(player: Player, reason: "Fall" | "Obstacle" | "Finish")
	local r = racers[player]
	if not r or r.Rewarded or r.State ~= States.Racing then
		return
	end
	r.Rewarded = true

	local finished = (reason == "Finish")
	r.State = finished and States.Finished or States.Eliminated
	player:SetAttribute("State", r.State)

	-- 캐릭터 즉시 멈춤
	local char = player.Character
	local root = char and (char:FindFirstChild("HumanoidRootPart") :: BasePart?)
	if root then
		root.AssemblyLinearVelocity = Vector3.zero
		root.AssemblyAngularVelocity = Vector3.zero
		root.Anchored = true
	end

	-- 다른 유저에게 보이던 와이어 즉시 해제
	for _, other in ipairs(Players:GetPlayers()) do
		if other ~= player then
			Remotes.WireAction:FireClient(other, player, "Detach")
		end
	end

	local startX = currentTrack and currentTrack.StartX or 0
	local finishX = currentTrack and currentTrack.FinishX or Config.Track.LengthStuds
	local totalSpan = math.max(finishX - startX, 1)
	local meters = math.max(0, math.floor((r.MaxX - startX) / Config.Track.StudsPerMeter))
	local progress = math.clamp((r.MaxX - startX) / totalSpan, 0, 1)

	if finished then
		r.FinishedAt = os.clock() - r.StartedAt
	end

	local placementReward = finished and Config.Rewards.Finish or Config.Rewards.Participation
	local vipBonus = DataService.HasPass(player, "VIP") and Config.Rewards.VIPBonus or 0
	local rawTotal = placementReward + r.Coins + r.ComboBonus + vipBonus
	local mult = DataService.CoinMultiplier(player)
	local finalEarned = DataService.AddCoins(player, rawTotal, true)

	local finalScore = computeScore(meters, r.Coins + r.ComboBonus, r.MaxCombo, finished, r.FinishedAt)
	local rec = DataService.RecordRace(player, meters, finished, r.FinishedAt, finalScore)
	local shouldUploadGhost = GhostService.EvaluateRun(player, r.RunId, meters, finished, r.FinishedAt)

	if finished then
		Remotes.RaceEvent:FireAllClients({
			Kind = "PlayerFinished",
			UserId = player.UserId,
			Name = player.DisplayName,
			Rank = 1,
			Time = r.FinishedAt,
			Score = finalScore,
		})
	end

	Remotes.RaceEvent:FireClient(player, {
		Kind = "Results",
		RunId = r.RunId,
		ShouldUploadGhost = shouldUploadGhost,
		DeathReason = reason,
		MyRank = 1,
		Finished = finished,
		FinishTime = r.FinishedAt,
		Meters = meters,
		Progress = progress,
		MaxCombo = r.MaxCombo,
		FinalScore = finalScore,
		BestTimeMs = rec.BestTimeMs,
		BestScore = rec.BestScore,
		BestDistance = rec.BestDistance,
		IsNewDistanceRecord = rec.IsNewDistanceRecord,
		IsNewTimeRecord = rec.IsNewTimeRecord,
		IsNewScoreRecord = rec.IsNewScoreRecord,
		Breakdown = {
			Placement = placementReward,
			PickedCoins = r.Coins,
			ComboBonus = r.ComboBonus,
			VIPBonus = vipBonus,
			Multiplier = mult,
			Total = finalEarned,
		},
	})
end

------------------------------------------------------------------------
-- Player join / spawn hooks
------------------------------------------------------------------------
local function onCharacterAdded(player: Player, char: Model)
	setCharacterGroup(char, Config.CollisionGroups.Racers)
	task.defer(function()
		waitForTrack()
		if not player.Parent or not char.Parent then
			return
		end
		if not startingNow[player] and player:GetAttribute("State") ~= States.Racing then
			placeInLobby(player)
		end
	end)
end

local function onPlayerAdded(player: Player)
	player:SetAttribute("State", States.Lobby)
	player.CharacterAdded:Connect(function(char)
		onCharacterAdded(player, char)
	end)
	if player.Character then
		onCharacterAdded(player, player.Character)
	else
		task.defer(function()
			waitForTrack()
			if player.Parent then
				placeInLobby(player)
			end
		end)
	end
end

Players.PlayerAdded:Connect(onPlayerAdded)

Players.PlayerRemoving:Connect(function(player)
	local r = racers[player]
	if r and not r.Rewarded then
		local raw = r.Coins + r.ComboBonus
		if raw > 0 then
			DataService.AddCoins(player, raw, true)
		end
		r.Rewarded = true
	end
	racers[player] = nil
	runCounter[player] = nil
	actionCooldown[player] = nil
	startingNow[player] = nil
end)

------------------------------------------------------------------------
-- 3D 한옥 마당 출발 포탈 (StartPortal) 연결
------------------------------------------------------------------------
local portalCooldown: { [Player]: number } = {}
local function hookStartPortal()
	local portal = lobbyModel:FindFirstChild("StartPortal", true)
	if not portal or not portal:IsA("BasePart") then
		return
	end
	portal.Touched:Connect(function(hit)
		local model = hit and hit:FindFirstAncestorOfClass("Model")
		local plr = model and Players:GetPlayerFromCharacter(model)
		if not plr then
			return
		end
		local st = plr:GetAttribute("State") or States.Lobby
		if st ~= States.Lobby and st ~= States.Ready then
			return
		end
		local now = os.clock()
		if portalCooldown[plr] and now - portalCooldown[plr] < 1.0 then
			return
		end
		portalCooldown[plr] = now
		startRun(plr)
	end)
	local pp = portal:FindFirstChildOfClass("ProximityPrompt")
	if pp then
		pp.Triggered:Connect(function(plr)
			local st = plr:GetAttribute("State") or States.Lobby
			if st == States.Lobby or st == States.Ready then
				startRun(plr)
			end
		end)
	end
end
hookStartPortal()
Players.PlayerRemoving:Connect(function(player)
	portalCooldown[player] = nil
end)

------------------------------------------------------------------------
-- Client RunAction (수동 시작 / 즉시 재도전 / 로비 복귀 / 사망 보고)
------------------------------------------------------------------------
Remotes.RunAction.OnServerEvent:Connect(function(player: Player, action: any, detail: any)
	if type(action) ~= "string" then
		return
	end
	if action == "Start" then
		local st = player:GetAttribute("State") or States.Lobby
		if st == States.Lobby or st == States.Ready then
			startRun(player)
		end
	elseif action == "Retry" then
		startRun(player)
	elseif action == "Lobby" then
		placeInLobby(player)
	elseif action == "Sync" then
		waitForTrack()
		if not player.Parent then
			return
		end
		local r = racers[player]
		if not r or r.State ~= States.Racing then
			local char = player.Character
			local root = char and (char:FindFirstChild("HumanoidRootPart") :: BasePart?)
			local spawnCF = LobbyBuilder.GetSpawnCFrame()
			if root and (root.Position.Y < LobbyBuilder.Center.Y - 25 or (root.Position - spawnCF.Position).Magnitude > 140) then
				teleportCharacter(player, spawnCF, false)
			end
			player:SetAttribute("State", States.Lobby)
			Remotes.MatchState:FireClient(player, {
				Phase = "Lobby",
				ServerTime = workspace:GetServerTimeNow(),
				ThemeId = "Lobby",
				ThemeName = "한옥 마당 로비",
				StartX = currentTrack.StartX,
				FinishX = currentTrack.FinishX,
				ServerBoostUntil = DataService.ServerBoostUntil,
			})
		end
	elseif action == "Died" then
		local r = racers[player]
		if r and r.State == States.Racing then
			local reason: "Fall" | "Obstacle" = (detail == "Obstacle") and "Obstacle" or "Fall"
			if reason == "Fall" and (os.clock() - r.StartedAt) < 0.35 then
				return
			end
			endRun(player, reason)
		end
	end
end)

------------------------------------------------------------------------
-- Wire replication (so all players see each other's wire skins)
------------------------------------------------------------------------
Remotes.WireAction.OnServerEvent:Connect(function(player: Player, action: any, anchorPos: any)
	if action ~= "Attach" and action ~= "Detach" then
		return
	end
	if action == "Attach" and typeof(anchorPos) ~= "Vector3" then
		return
	end
	local skinId = player:GetAttribute("WireSkin") or "wire_classic_rope"
	for _, other in ipairs(Players:GetPlayers()) do
		if other ~= player then
			Remotes.WireAction:FireClient(other, player, action, anchorPos, skinId)
		end
	end
end)

------------------------------------------------------------------------
-- Coin pickup validation + combo
------------------------------------------------------------------------
Remotes.CoinCollect.OnServerEvent:Connect(function(player: Player, coinId: any)
	if not currentTrack or type(coinId) ~= "number" then
		return
	end
	local r = racers[player]
	if not r or r.State ~= States.Racing or r.ClaimedCoins[coinId] then
		return
	end
	local coinEntry = currentTrack.Coins[coinId]
	if not coinEntry then
		return
	end
	local coinPos: Vector3 = typeof(coinEntry) == "Vector3" and coinEntry or coinEntry.Pos
	local coinKind: string = typeof(coinEntry) == "table" and (coinEntry.Kind or "Normal") or "Normal"
	if typeof(coinPos) ~= "Vector3" then
		return
	end
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not root then
		return
	end
	local maxRange = (DataService.HasPass(player, "CoinMagnet") and Config.Coin.MagnetRadius or Config.Coin.PickupRadius)
		+ Config.Coin.ServerTolerance
	if (root.Position - coinPos).Magnitude > maxRange then
		return
	end

	r.ClaimedCoins[coinId] = true
	local val = Config.Rewards.CoinValue
	if coinKind == "Bonus" then
		val = Config.Rewards.BonusCoinValue or 5
	elseif coinKind == "Boost" then
		val = Config.Rewards.BoostCoinValue or 3
	end
	r.Coins += val

	local now = os.clock()
	if now - r.LastCoinTime <= Config.Rewards.ComboWindow then
		r.Combo += 1
	else
		r.Combo = 1
	end
	r.LastCoinTime = now
	if r.Combo > r.MaxCombo then
		r.MaxCombo = r.Combo
	end

	local bonus = 0
	if r.Combo % Config.Rewards.ComboStep == 0 then
		bonus = Config.Rewards.ComboBonus
		r.ComboBonus += bonus
	end

	Remotes.CoinCollect:FireClient(player, coinId, r.Coins + r.ComboBonus, r.Combo, bonus, coinKind, val)
end)

------------------------------------------------------------------------
-- Obstacle collision ends run immediately (원작 고군분투 규칙)
------------------------------------------------------------------------
Remotes.Stumble.OnServerEvent:Connect(function(player: Player)
	local r = racers[player]
	if r and r.State == States.Racing then
		endRun(player, "Obstacle")
	end
end)

------------------------------------------------------------------------
-- Live standings builder for active racers
------------------------------------------------------------------------
local function computeStandings(): { { [string]: any } }
	local list = {}
	local startX = currentTrack and currentTrack.StartX or 0
	local finishX = currentTrack and currentTrack.FinishX or Config.Track.LengthStuds
	local totalSpan = math.max(finishX - startX, 1)
	local nowClock = os.clock()

	for _, r in pairs(racers) do
		if r.Player.Parent and r.State == States.Racing then
			local progress = math.clamp((r.MaxX - startX) / totalSpan, 0, 1)
			local meters = math.max(0, math.floor((r.MaxX - startX) / Config.Track.StudsPerMeter))
			local coinsTotal = r.Coins + r.ComboBonus
			local score = computeScore(meters, coinsTotal, r.MaxCombo, false, nil)
			table.insert(list, {
				UserId = r.Player.UserId,
				Name = r.Player.DisplayName,
				Progress = progress,
				Meters = meters,
				State = r.State,
				Coins = coinsTotal,
				Score = score,
				Elapsed = math.max(0, math.floor(nowClock - r.StartedAt)),
			})
		end
	end

	table.sort(list, function(a, b)
		if a.Progress ~= b.Progress then
			return a.Progress > b.Progress
		end
		return a.UserId < b.UserId
	end)

	for i, entry in ipairs(list) do
		entry.Rank = i
	end
	return list
end

------------------------------------------------------------------------
-- Build permanent OrientalNight course & start live monitor loop
------------------------------------------------------------------------
setLobbyBoardText("한옥 지붕 코스 준비 중...", Color3.fromRGB(255, 214, 110))
currentTrack = TrackService.Build("OrientalNight")
setLobbyBoardText("준비 완료! [게임 시작]을 눌러 출발하세요", Color3.fromRGB(120, 240, 255))

for _, p in ipairs(Players:GetPlayers()) do
	onPlayerAdded(p)
end

task.spawn(function()
	local lastHudBroadcast = 0
	while true do
		for p, r in pairs(racers) do
			if not p.Parent then
				racers[p] = nil
				continue
			end
			if r.State == States.Racing then
				local char = p.Character
				local root = char and (char:FindFirstChild("HumanoidRootPart") :: BasePart?)
				local hum = char and char:FindFirstChildOfClass("Humanoid")

				if
					not root
					or not hum
					or hum.Health <= 0
					or ((os.clock() - r.StartedAt) >= 0.4 and root.Position.Y < Config.Track.FallY)
				then
					endRun(p, "Fall")
				else
					r.LastX = root.Position.X
					if root.Position.X > r.MaxX then
						r.MaxX = root.Position.X
					end
					if root.Position.X >= currentTrack.FinishX then
						endRun(p, "Finish")
					end
				end
			end
		end

		local now = os.clock()
		if now - lastHudBroadcast >= Config.Match.HUDBroadcastRate then
			lastHudBroadcast = now
			local standings = computeStandings()
			if #standings > 0 then
				for p, r in pairs(racers) do
					if p.Parent and r.State == States.Racing then
						Remotes.RaceEvent:FireClient(p, {
							Kind = "Standings",
							Standings = standings,
						})
					end
				end
			end
		end

		task.wait(0.08)
	end
end)
