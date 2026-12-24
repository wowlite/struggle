--[[
	TrackService.lua  (ServerScriptService.Services.TrackService)
	Assembles a race track from ChunkLibrary generators (+ optional designer
	prefabs from ReplicatedStorage.MapChunks.<ThemeId>), the 3D backdrop and the
	per-player coin list. Also answers "where is the last safe roof?" for revives.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Modules = ReplicatedStorage:WaitForChild("Modules")
local Config = require(Modules.Config)
local Themes = require(Modules.Themes)
local ChunkLibrary = require(script.Parent.ChunkLibrary)

local TrackService = {}
TrackService.Current = nil :: any

local function getFolder(name: string): Folder
	local f = workspace:FindFirstChild(name)
	if not f then
		f = Instance.new("Folder")
		f.Name = name
		f.Parent = workspace
	end
	return f :: Folder
end

function TrackService.Clear()
	getFolder("ActiveTrack"):ClearAllChildren()
	getFolder("WireAnchors"):ClearAllChildren()
	TrackService.Current = nil
end

local function weightedPick(rng: Random, exclude: string?, progress: number?): string
	local prog = progress or 0
	local total = 0
	local names = {}
	local weights: { [string]: number } = {}
	for name, chunk in pairs(ChunkLibrary.Chunks) do
		local minProg = chunk.MinProgress or 0
		if name ~= exclude and prog >= minProg then
			table.insert(names, name)
			local w = chunk.Weight
			if chunk.IsTrap and prog >= 0.55 then
				w *= 1.35
			end
			weights[name] = w
		end
	end
	if #names == 0 then
		for name, chunk in pairs(ChunkLibrary.Chunks) do
			if not chunk.MinProgress then
				table.insert(names, name)
				weights[name] = chunk.Weight
			end
		end
	end
	table.sort(names)
	for _, name in ipairs(names) do
		total += weights[name]
	end
	local roll = rng:NextNumber() * total
	for _, name in ipairs(names) do
		roll -= weights[name]
		if roll <= 0 then
			return name
		end
	end
	return names[1]
end

local function getPrefabs(themeId: string): { Model }
	local root = ReplicatedStorage:FindFirstChild("MapChunks")
	local folder = root and root:FindFirstChild(themeId)
	local list = {}
	if folder and folder:GetAttribute("Enabled") ~= false then
		for _, m in ipairs(folder:GetChildren()) do
			if m:IsA("Model") and typeof(m:GetAttribute("Length")) == "number" then
				table.insert(list, m)
			end
		end
	end
	return list
end

local function placePrefab(ctx, prefab: Model, x: number, top: number): (number, number)
	local clone = prefab:Clone()
	clone:PivotTo(CFrame.new(x, top, 0))
	clone.Parent = ctx.Folder
	for _, d in ipairs(clone:GetDescendants()) do
		if d:IsA("BasePart") then
			if d.Name == "CoinSpot" then
				ctx:Coin(d.Position, d:GetAttribute("Kind") :: string?)
				d:Destroy()
			elseif d.Name == "Roof" then
				ctx:Safe(Vector3.new(d.Position.X - d.Size.X / 2 + math.min(8, d.Size.X / 2), d.Position.Y + 4.5, 0))
			end
		end
	end
	return x + (prefab:GetAttribute("Length") :: number), top + ((prefab:GetAttribute("ExitY") :: number?) or 0)
end

function TrackService.Build(themeId: string?, seed: number?)
	TrackService.Clear()
	local rng = Random.new(seed or os.clock() * 1000)
	local theme = themeId and Themes.Get(themeId) or Themes.Pick(rng)
	local folder = getFolder("ActiveTrack")
	local anchors = getFolder("WireAnchors")
	local ctx = ChunkLibrary.NewContext(theme, rng, folder, anchors)

	local top = Config.Track.RoofY
	local x, spawn = ChunkLibrary.BuildStart(ctx, top)
	local target = Config.Track.StartX + Config.Track.LengthStuds
	local intro = { "Hops", "WireGap" }
	local prefabs = getPrefabs(theme.Id)
	local last: string? = nil
	local i = 0
	while x < target - 40 do
		i += 1
		local progress = math.clamp((x - Config.Track.StartX) / Config.Track.LengthStuds, 0, 1)
		if #prefabs > 0 and i > 2 and rng:NextNumber() < 0.25 then
			x, top = placePrefab(ctx, prefabs[rng:NextInteger(1, #prefabs)], x, top)
			last = nil
		else
			local name = intro[i] or weightedPick(rng, last, progress)
			x, top = ChunkLibrary.Chunks[name].Build(ctx, x, top, progress)
			last = name
		end
		if i % 4 == 0 then
			task.wait()
		end
	end
	local finishX, endX = ChunkLibrary.BuildFinish(ctx, x, top)
	if Config.Track.BackgroundEnabled then
		ChunkLibrary.BuildBackground(ctx, Config.Track.StartX - 180, endX + 200)
	end

	local coins = {}
	for id, pos in ipairs(ctx.Coins) do
		coins[id] = pos
	end
	table.sort(ctx.SafeSpots, function(a, b)
		return a.X < b.X
	end)

	TrackService.Current = {
		ThemeId = theme.Id,
		ThemeName = theme.DisplayName,
		StartX = Config.Track.StartX + 16,
		FinishX = finishX,
		EndX = endX,
		Spawn = spawn,
		Coins = coins,
		SafeSpots = ctx.SafeSpots,
	}
	return TrackService.Current
end

-- Last safe roof position at or behind `maxX`.
function TrackService.GetSafeSpot(maxX: number): Vector3
	local track = TrackService.Current
	if not track then
		return Vector3.new(0, 10, 0)
	end
	local best = track.SafeSpots[1] or track.Spawn.Position
	for _, p in ipairs(track.SafeSpots) do
		if p.X <= maxX - 2 then
			best = p
		else
			break
		end
	end
	return best
end

return TrackService
