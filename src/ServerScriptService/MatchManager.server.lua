--[[
	MatchManager.server.lua  (ServerScriptService.MatchManager)
	Core multiplayer game loop:
	  Intermission (Lobby) -> Countdown (3-2-1-GO) -> Racing -> Results -> Lobby
	Also manages racer collision groups, coin collection validation & combos,
	obstacle stumbles, fall/revive flow, wire replication and live race HUD data.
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
local LobbyBuilder = require(Services:WaitForChild("LobbyBuilder"))
local TrackService = require(Services:WaitForChild("TrackService"))

local States = Config.States

DataService.Start()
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

------------------------------------------------------------------------
-- Lobby helpers
------------------------------------------------------------------------
local function getLobbySpawnCFrame(): CFrame
	local sp = lobbyModel:FindFirstChild("LobbySpawn", true) :: BasePart?
	if sp then
		return sp.CFrame + Vector3.new(math.random(-5, 5), 4, math.random(-5, 5))
	end
	return CFrame.new(LobbyBuilder.Center + Vector3.new(0, 6, 55))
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
	root.AssemblyLinearVelocity = Vector3.zero
	root.AssemblyAngularVelocity = Vector3.zero
	root.Anchored = anchorRoot == true
	char:PivotTo(cf)
	hum.PlatformStand = false
	hum:ChangeState(Enum.HumanoidStateType.Running)
end

local function sendToLobby(player: Player)
	player:SetAttribute("State", States.Lobby)
	local char = player.Character
	if char then
		local root = char:FindFirstChild("HumanoidRootPart") :: BasePart?
		local hum = char:FindFirstChildOfClass("Humanoid")
		if root then
			root.Anchored = false
			root.AssemblyLinearVelocity = Vector3.zero
			root.AssemblyAngularVelocity = Vector3.zero
		end
		if hum then
			hum.WalkSpeed = 20
			hum.JumpPower = 54
		end
		teleportCharacter(player, getLobbySpawnCFrame(), false)
	end
end

------------------------------------------------------------------------
-- Race state
------------------------------------------------------------------------
type RacerData = {
	Player: Player,
	State: string,
	MaxX: number,
	LastX: number,
	Coins: number,
	Combo: number,
	MaxCombo: number,
	ComboBonus: number,
	LastCoinTime: number,
	ClaimedCoins: { [number]: boolean },
	FinishedAt: number?,
	FinishRank: number?,
	Revived: boolean,
	ReviveDeadline: number?,
	Rewarded: boolean,
}

local phase = "Lobby"
local phaseEndsAt = 0
local currentTrack: any = nil
local racers: { [Player]: RacerData } = {}
local finishOrder: { Player } = {}
local raceStartTime = 0

local function broadcastState(extra: { [string]: any }?)
	local payload: { [string]: any } = {
		Phase = phase,
		EndsAt = phaseEndsAt,
		ServerTime = workspace:GetServerTimeNow(),
		ThemeId = currentTrack and currentTrack.ThemeId or "Lobby",
		ThemeName = currentTrack and currentTrack.ThemeName or "달빛 광장",
		StartX = currentTrack and currentTrack.StartX or 0,
		FinishX = currentTrack and currentTrack.FinishX or Config.Track.LengthStuds,
		ServerBoostUntil = DataService.ServerBoostUntil,
	}
	if extra then
		for k, v in pairs(extra) do
			payload[k] = v
		end
	end
	Remotes.MatchState:FireAllClients(payload)
end

local function sendStateTo(player: Player)
	Remotes.MatchState:FireClient(player, {
		Phase = phase,
		EndsAt = phaseEndsAt,
		ServerTime = workspace:GetServerTimeNow(),
		ThemeId = currentTrack and currentTrack.ThemeId or "Lobby",
		ThemeName = currentTrack and currentTrack.ThemeName or "달빛 광장",
		StartX = currentTrack and currentTrack.StartX or 0,
		FinishX = currentTrack and currentTrack.FinishX or Config.Track.LengthStuds,
		ServerBoostUntil = DataService.ServerBoostUntil,
		Coins = (phase == "Racing" or phase == "Countdown") and currentTrack and currentTrack.Coins or nil,
	})
end

------------------------------------------------------------------------
-- Player join / spawn / lobby safety net
------------------------------------------------------------------------
local function onCharacterAdded(player: Player, char: Model)
	setCharacterGroup(char, Config.CollisionGroups.Racers)
	task.defer(function()
		if not char.Parent then
			return
		end
		if player:GetAttribute("State") ~= States.Racing and player:GetAttribute("State") ~= States.Countdown then
			teleportCharacter(player, getLobbySpawnCFrame(), false)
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
	end
	task.defer(function()
		if player.Parent then
			sendStateTo(player)
		end
	end)
end

Players.PlayerAdded:Connect(onPlayerAdded)
for _, p in ipairs(Players:GetPlayers()) do
	onPlayerAdded(p)
end

Players.PlayerRemoving:Connect(function(player)
	local r = racers[player]
	if r and not r.Rewarded then
		-- Don't let mid-race leavers lose the coins they already picked up
		local raw = r.Coins + r.ComboBonus
		if raw > 0 then
			DataService.AddCoins(player, raw, true)
		end
		r.Rewarded = true
	end
	racers[player] = nil
end)

------------------------------------------------------------------------
-- Revive flow (called by Monetization via BindableFunction)
------------------------------------------------------------------------
local function reviveRacer(player: Player): boolean
	local r = racers[player]
	if not r or phase ~= "Racing" then
		return false
	end
	if r.State ~= States.Fallen or r.Revived then
		return false
	end
	r.Revived = true
	r.ReviveDeadline = nil
	r.State = States.Racing
	player:SetAttribute("State", States.Racing)

	local safePos = TrackService.GetSafeSpot(r.MaxX)
	local cf = CFrame.new(safePos + Vector3.new(0, 4, 0)) * CFrame.Angles(0, -math.pi / 2, 0)
	teleportCharacter(player, cf, false)

	Remotes.RevivePrompt:FireClient(player, {
		Action = "Revived",
		Invuln = Config.Revive.InvulnerableTime,
	})
	Remotes.RaceEvent:FireAllClients({
		Kind = "Revived",
		UserId = player.UserId,
		Name = player.DisplayName,
	})
	return true
end

local reviveBindable = Instance.new("BindableFunction")
reviveBindable.Name = "RevivePlayer"
reviveBindable.OnInvoke = reviveRacer
reviveBindable.Parent = ServerScriptService

Remotes.RevivePrompt.OnServerEvent:Connect(function(player: Player, action: any)
	local r = racers[player]
	if not r or r.State ~= States.Fallen then
		return
	end
	if action == "Skip" then
		r.ReviveDeadline = nil
		r.State = States.Eliminated
		player:SetAttribute("State", States.Eliminated)
		Remotes.RevivePrompt:FireClient(player, { Action = "Eliminated" })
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
	if phase ~= "Racing" or not currentTrack or type(coinId) ~= "number" then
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
-- Stumble relay (for visual FX on other clients if desired)
------------------------------------------------------------------------
Remotes.Stumble.OnServerEvent:Connect(function(player: Player)
	local r = racers[player]
	if r and r.State == States.Racing then
		r.Combo = 0
	end
end)

------------------------------------------------------------------------
-- Leaderboard ranking helper
------------------------------------------------------------------------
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

local function computeStandings(): { { [string]: any } }
	local list = {}
	local startX = currentTrack and currentTrack.StartX or 0
	local finishX = currentTrack and currentTrack.FinishX or Config.Track.LengthStuds
	local totalSpan = math.max(finishX - startX, 1)

	for _, r in pairs(racers) do
		if r.Player.Parent then
			local progress = math.clamp((r.MaxX - startX) / totalSpan, 0, 1)
			local meters = math.max(0, math.floor((r.MaxX - startX) / Config.Track.StudsPerMeter))
			local coinsTotal = r.Coins + r.ComboBonus
			local finished = r.FinishRank ~= nil
			local score = computeScore(meters, coinsTotal, r.MaxCombo, finished, r.FinishedAt)
			table.insert(list, {
				UserId = r.Player.UserId,
				Name = r.Player.DisplayName,
				Progress = progress,
				Meters = meters,
				State = r.State,
				FinishRank = r.FinishRank,
				FinishedAt = r.FinishedAt,
				Coins = coinsTotal,
				Score = score,
			})
		end
	end

	table.sort(list, function(a, b)
		if a.FinishRank and b.FinishRank then
			return a.FinishRank < b.FinishRank
		elseif a.FinishRank then
			return true
		elseif b.FinishRank then
			return false
		end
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
-- Main loop
------------------------------------------------------------------------
local function ensureCharacter(player: Player)
	if not player.Character or not player.Character:FindFirstChild("HumanoidRootPart") then
		pcall(function()
			player:LoadCharacter()
		end)
	end
end

local function lobbySafetyTick()
	for _, p in ipairs(Players:GetPlayers()) do
		if p:GetAttribute("State") == States.Lobby then
			local char = p.Character
			local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
			if root and root.Position.Y < LobbyBuilder.Center.Y - 40 then
				teleportCharacter(p, getLobbySpawnCFrame(), false)
			end
		end
	end
end

local function runIntermission()
	phase = "Lobby"
	currentTrack = nil
	racers = {}
	finishOrder = {}

	for _, p in ipairs(Players:GetPlayers()) do
		sendToLobby(p)
	end

	-- Wait for minimum players
	while #Players:GetPlayers() < Config.Match.MinPlayers do
		setLobbyBoardText("러너 대기 중...", Color3.fromRGB(255, 220, 120))
		phaseEndsAt = 0
		broadcastState()
		task.wait(1)
		lobbySafetyTick()
	end

	phaseEndsAt = workspace:GetServerTimeNow() + Config.Match.Intermission
	broadcastState()

	while workspace:GetServerTimeNow() < phaseEndsAt do
		local rem = math.max(0, math.ceil(phaseEndsAt - workspace:GetServerTimeNow()))
		setLobbyBoardText(string.format("다음 레이스까지 %d초", rem), Color3.fromRGB(120, 240, 255))
		lobbySafetyTick()
		if #Players:GetPlayers() < Config.Match.MinPlayers then
			return false
		end
		task.wait(0.25)
	end
	return true
end

local raceNumber = 0

local function runRace()
	raceNumber += 1
	-- Build track (전통 한옥 기와지붕 + 보름달 밤하늘)
	setLobbyBoardText("한옥 지붕 맵 생성 중...", Color3.fromRGB(255, 214, 110))
	currentTrack = TrackService.Build("OrientalNight")
	racers = {}
	finishOrder = {}

	-- Gather participants
	local participants = Players:GetPlayers()
	if #participants == 0 then
		return
	end

	phase = "Countdown"
	phaseEndsAt = workspace:GetServerTimeNow() + Config.Match.Countdown

	for _, p in ipairs(participants) do
		ensureCharacter(p)
		if p.Character and p.Character:FindFirstChild("HumanoidRootPart") then
			p:SetAttribute("State", States.Countdown)
			teleportCharacter(p, currentTrack.Spawn, true)
			racers[p] = {
				Player = p,
				State = States.Countdown,
				MaxX = currentTrack.StartX,
				LastX = currentTrack.StartX,
				Coins = 0,
				Combo = 0,
				MaxCombo = 0,
				ComboBonus = 0,
				LastCoinTime = 0,
				ClaimedCoins = {},
				FinishedAt = nil,
				FinishRank = nil,
				Revived = false,
				ReviveDeadline = nil,
				Rewarded = false,
			}
		end
	end

	-- Broadcast track + coin table to everyone
	broadcastState({ Coins = currentTrack.Coins })

	for n = Config.Match.Countdown, 1, -1 do
		setLobbyBoardText(string.format("%d초 후 출발...", n), Color3.fromRGB(255, 210, 70))
		Remotes.RaceEvent:FireAllClients({ Kind = "Countdown", Count = n })
		task.wait(1)
	end

	-- GO!
	phase = "Racing"
	raceStartTime = os.clock()
	phaseEndsAt = workspace:GetServerTimeNow() + Config.Match.RaceMaxTime
	for p, r in pairs(racers) do
		if p.Parent and p.Character then
			r.State = States.Racing
			p:SetAttribute("State", States.Racing)
			local root = p.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
			if root then
				root.Anchored = false
			end
		end
	end

	broadcastState()
	Remotes.RaceEvent:FireAllClients({ Kind = "Go" })

	local lastHudBroadcast = 0
	local firstFinished = false

	while true do
		local nowServer = workspace:GetServerTimeNow()
		if nowServer >= phaseEndsAt then
			break
		end

		local activeCount = 0
		local fallenCount = 0

		for p, r in pairs(racers) do
			if not p.Parent then
				racers[p] = nil
				continue
			end

			if r.State == States.Racing then
				local char = p.Character
				local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
				local hum = char and char:FindFirstChildOfClass("Humanoid")

				if not root or not hum or hum.Health <= 0 or root.Position.Y < Config.Track.FallY then
					-- Fell off the roofs!
					if not r.Revived then
						r.State = States.Fallen
						r.ReviveDeadline = os.clock() + Config.Revive.Window
						p:SetAttribute("State", States.Fallen)
						if root then
							root.Anchored = true
						end
						Remotes.RevivePrompt:FireClient(p, {
							Action = "Offer",
							Window = Config.Revive.Window,
							Price = Config.Products.Revive.Price,
						})
						fallenCount += 1
					else
						r.State = States.Eliminated
						p:SetAttribute("State", States.Eliminated)
						if root then
							root.Anchored = true
						end
						Remotes.RevivePrompt:FireClient(p, { Action = "Eliminated" })
					end
				else
					r.LastX = root.Position.X
					if root.Position.X > r.MaxX then
						r.MaxX = root.Position.X
					end

					if root.Position.X >= currentTrack.FinishX then
						r.State = States.Finished
						r.FinishedAt = os.clock() - raceStartTime
						table.insert(finishOrder, p)
						r.FinishRank = #finishOrder
						p:SetAttribute("State", States.Finished)
						local finishMeters = math.max(0, math.floor((r.MaxX - currentTrack.StartX) / Config.Track.StudsPerMeter))
						local finishScore = computeScore(finishMeters, r.Coins + r.ComboBonus, r.MaxCombo, true, r.FinishedAt)

						Remotes.RaceEvent:FireAllClients({
							Kind = "PlayerFinished",
							UserId = p.UserId,
							Name = p.DisplayName,
							Rank = r.FinishRank,
							Time = r.FinishedAt,
							Score = finishScore,
						})

						if not firstFinished then
							firstFinished = true
							local newEnd = workspace:GetServerTimeNow() + Config.Match.AfterFirstFinish
							if newEnd < phaseEndsAt then
								phaseEndsAt = newEnd
								broadcastState()
							end
						end
					else
						activeCount += 1
					end
				end
			elseif r.State == States.Fallen then
				if r.ReviveDeadline and os.clock() >= r.ReviveDeadline then
					r.ReviveDeadline = nil
					r.State = States.Eliminated
					p:SetAttribute("State", States.Eliminated)
					Remotes.RevivePrompt:FireClient(p, { Action = "Eliminated" })
				else
					fallenCount += 1
				end
			end
		end

		-- Broadcast live standings
		if os.clock() - lastHudBroadcast >= Config.Match.HUDBroadcastRate then
			lastHudBroadcast = os.clock()
			local standings = computeStandings()
			local rem = math.max(0, math.ceil(phaseEndsAt - nowServer))
			setLobbyBoardText(string.format("레이스 진행 중 • %d초 남음", rem), Color3.fromRGB(255, 110, 120))
			Remotes.RaceEvent:FireAllClients({
				Kind = "Standings",
				Standings = standings,
				TimeLeft = rem,
				FirstFinished = firstFinished,
			})
		end

		if activeCount == 0 and fallenCount == 0 then
			break
		end

		lobbySafetyTick()
		task.wait(0.1)
	end

	------------------------------------------------------------------------
	-- Results & payouts
	------------------------------------------------------------------------
	phase = "Results"
	phaseEndsAt = workspace:GetServerTimeNow() + Config.Match.ResultsTime
	setLobbyBoardText("레이스 종료!", Color3.fromRGB(255, 220, 80))

	local standings = computeStandings()
	local totalRacers = #standings

	for _, entry in ipairs(standings) do
		local p = Players:GetPlayerByUserId(entry.UserId)
		local r = p and racers[p]
		if p and r and not r.Rewarded then
			r.Rewarded = true
			local finished = r.FinishRank ~= nil
			local placementReward = 0
			if finished and r.FinishRank then
				placementReward = Config.Rewards.Placement[r.FinishRank] or Config.Rewards.Finish
			else
				placementReward = Config.Rewards.Participation
			end
			local vipBonus = DataService.HasPass(p, "VIP") and Config.Rewards.VIPBonus or 0
			local rawTotal = placementReward + r.Coins + r.ComboBonus + vipBonus
			local mult = DataService.CoinMultiplier(p)
			local finalEarned = DataService.AddCoins(p, rawTotal, true)

			local finalScore = entry.Score or computeScore(entry.Meters, r.Coins + r.ComboBonus, r.MaxCombo, finished, r.FinishedAt)
			local won = (r.FinishRank == 1) and (totalRacers >= Config.Match.MinPlayersForWin)
			local rec = DataService.RecordRace(p, entry.Meters, won, r.FinishedAt, finalScore)

			Remotes.RaceEvent:FireClient(p, {
				Kind = "Results",
				Standings = standings,
				MyRank = entry.Rank,
				Finished = finished,
				FinishTime = r.FinishedAt,
				Meters = entry.Meters,
				Progress = entry.Progress,
				MaxCombo = r.MaxCombo,
				FinalScore = finalScore,
				BestTimeMs = rec.BestTimeMs,
				BestScore = rec.BestScore,
				BestDistance = rec.BestDistance,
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
	end

	broadcastState({ Standings = standings })

	-- Anchor everyone neatly and wait out results screen
	for p in pairs(racers) do
		if p.Parent and p.Character then
			local root = p.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
			if root then
				root.Anchored = true
			end
		end
	end

	task.wait(Config.Match.ResultsTime)

	-- Return everyone to Sky Plaza and clean up track
	for _, p in ipairs(Players:GetPlayers()) do
		sendToLobby(p)
	end
	TrackService.Clear()
end

------------------------------------------------------------------------
-- Start game loop
------------------------------------------------------------------------
task.spawn(function()
	task.wait(2)
	while true do
		local ok, err = pcall(function()
			if runIntermission() then
				runRace()
			end
		end)
		if not ok then
			warn("[MatchManager] Loop error:", err)
			TrackService.Clear()
			for _, p in ipairs(Players:GetPlayers()) do
				sendToLobby(p)
			end
			task.wait(3)
		end
	end
end)
