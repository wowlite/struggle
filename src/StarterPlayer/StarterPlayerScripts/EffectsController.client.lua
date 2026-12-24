--[[
	EffectsController.client.lua  (StarterPlayerScripts.EffectsController)
	Visual polish & 60fps client effects:
	  - Smooth Lighting / Atmosphere / Bloom / ColorCorrection theme transitions
	  - Camera-parallax 3D giant Full Moon / Synthwave Neon Ring + ambient sakura/sparks
	  - Client-side spinning 3D coins + Coin Magnet homing + pickup bursts
	  - Glowing WireAnchor lock-on reticle
	  - Remote players' custom wire skins via WireAction
	  - 60fps animators for AuraOrbit, AuraSpin, AuraFlicker, AuraRainbow, Floaty,
	    SkyLantern and FlyingCar
	  - Lobby celebration fireworks on Server 2x Boost / VIP announcements
	  - Jump / Land / Release / BoostRing / Stumble particle bursts
	  - Lobby ProximityPrompt -> UI panel bridge
]]

local Players = game:GetService("Players")
local Lighting = game:GetService("Lighting")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local CollectionService = game:GetService("CollectionService")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Debris = game:GetService("Debris")

local Modules = ReplicatedStorage:WaitForChild("Modules")
local Config = require(Modules.Config)
local Themes = require(Modules.Themes)
local CosmeticsData = require(Modules.CosmeticsData)
local CosmeticBuilder = require(Modules.CosmeticBuilder)
local ClientBus = require(Modules.ClientBus)
local UIKit = require(Modules.UIKit)
local Remotes = ReplicatedStorage:WaitForChild("Remotes")

local LocalPlayer = Players.LocalPlayer
local States = Config.States

------------------------------------------------------------------------
-- Lighting & Post-Processing setup
------------------------------------------------------------------------
local function ensureEffect<T>(className: string, name: string): T
	local existing = Lighting:FindFirstChild(name)
	if existing then
		return existing :: any
	end
	local inst = Instance.new(className)
	inst.Name = name
	inst.Parent = Lighting
	return inst :: any
end

local atmosphere: Atmosphere = ensureEffect("Atmosphere", "WireAtmosphere")
local colorCorr: ColorCorrectionEffect = ensureEffect("ColorCorrectionEffect", "WireColorCorrection")
local bloom: BloomEffect = ensureEffect("BloomEffect", "WireBloom")
local sunRays: SunRaysEffect = ensureEffect("SunRaysEffect", "WireSunRays")
local sky: Sky = ensureEffect("Sky", "WireSky")
sky.StarCount = 3000
sky.CelestialBodiesShown = false

-- Local visuals folder
local fxFolder = Instance.new("Folder")
fxFolder.Name = "ClientFX"
fxFolder.Parent = workspace

------------------------------------------------------------------------
-- 3D Parallax Moon / Neon Horizon Ring + Ambient camera particles
------------------------------------------------------------------------
local moonPart = Instance.new("Part")
moonPart.Name = "BackdropMoon"
moonPart.Shape = Enum.PartType.Ball
moonPart.Size = Vector3.new(210, 210, 210)
moonPart.Anchored = true
moonPart.CanCollide = false
moonPart.CanQuery = false
moonPart.CanTouch = false
moonPart.CastShadow = false
moonPart.Material = Enum.Material.Neon
moonPart.Color = Themes.OrientalNight.MoonColor
moonPart.Parent = fxFolder

local moonHalo = Instance.new("Part")
moonHalo.Name = "BackdropMoonHalo"
moonHalo.Shape = Enum.PartType.Cylinder
moonHalo.Size = Vector3.new(4, 300, 300)
moonHalo.Anchored = true
moonHalo.CanCollide = false
moonHalo.CanQuery = false
moonHalo.CanTouch = false
moonHalo.CastShadow = false
moonHalo.Material = Enum.Material.Neon
moonHalo.Transparency = 0.74
moonHalo.Color = Color3.fromRGB(255, 206, 150)
moonHalo.Parent = fxFolder

-- Layered 3D moonlit mist clouds drifting slowly across the sky
local skyClouds: { { Part: BasePart, OffsetX: number, OffsetY: number, Z: number, Speed: number } } = {}
for i, cfg in ipairs({
	{ w = 220, h = 22, ox = 150, oy = 110, z = -720, spd = -5, tr = 0.72 },
	{ w = 290, h = 28, ox = 310, oy = 165, z = -760, spd = -3.2, tr = 0.78 },
	{ w = 180, h = 18, ox = 40, oy = 82, z = -640, spd = -7.5, tr = 0.8 },
}) do
	local cl = Instance.new("Part")
	cl.Name = "MoonCloud_" .. i
	cl.Size = Vector3.new(cfg.w, cfg.h, 14)
	cl.Material = Enum.Material.Neon
	cl.Color = Color3.fromRGB(162, 174, 224)
	cl.Transparency = cfg.tr
	cl.Anchored = true
	cl.CanCollide = false
	cl.CanQuery = false
	cl.CanTouch = false
	cl.CastShadow = false
	cl.Parent = fxFolder
	table.insert(skyClouds, { Part = cl, OffsetX = cfg.ox, OffsetY = cfg.oy, Z = cfg.z, Speed = cfg.spd })
end

local ambientCarrier = Instance.new("Part")
ambientCarrier.Name = "AmbientParticles"
ambientCarrier.Size = Vector3.new(120, 45, 50)
ambientCarrier.Transparency = 1
ambientCarrier.Anchored = true
ambientCarrier.CanCollide = false
ambientCarrier.CanQuery = false
ambientCarrier.CanTouch = false
ambientCarrier.Parent = fxFolder

local ambientEmitter = Instance.new("ParticleEmitter")
ambientEmitter.Texture = CosmeticBuilder.Textures.Sparkle
ambientEmitter.Color = ColorSequence.new(Themes.OrientalNight.ParticleColor, Color3.fromRGB(255, 240, 250))
ambientEmitter.LightEmission = 0.7
ambientEmitter.Size = NumberSequence.new({
	NumberSequenceKeypoint.new(0, 0),
	NumberSequenceKeypoint.new(0.15, 0.5),
	NumberSequenceKeypoint.new(0.85, 0.4),
	NumberSequenceKeypoint.new(1, 0),
})
ambientEmitter.Squash = NumberSequence.new({
	NumberSequenceKeypoint.new(0, 0.5),
	NumberSequenceKeypoint.new(0.5, -0.5),
	NumberSequenceKeypoint.new(1, 0.5),
})
ambientEmitter.Lifetime = NumberRange.new(3.5, 6)
ambientEmitter.Rate = 24
ambientEmitter.Speed = NumberRange.new(2, 5)
ambientEmitter.SpreadAngle = Vector2.new(180, 180)
ambientEmitter.Acceleration = Vector3.new(-3, -2.5, 0)
ambientEmitter.RotSpeed = NumberRange.new(-140, 140)
ambientEmitter.Parent = ambientCarrier

local currentThemeId = ""

local function applyTheme(themeId: string, instant: boolean?)
	if currentThemeId == themeId then
		return
	end
	currentThemeId = themeId
	local theme = Themes.Get(themeId)
	local l = theme.Lighting
	local dur = instant and 0 or 0.9
	local ti = TweenInfo.new(dur, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)

	local function tw(inst: Instance, props: { [string]: any })
		if dur == 0 then
			for k, v in pairs(props) do
				(inst :: any)[k] = v
			end
		else
			TweenService:Create(inst, ti, props):Play()
		end
	end

	tw(Lighting, {
		ClockTime = l.ClockTime,
		Brightness = l.Brightness,
		Ambient = l.Ambient,
		OutdoorAmbient = l.OutdoorAmbient,
		ExposureCompensation = l.ExposureCompensation,
	})
	tw(atmosphere, l.Atmosphere)
	tw(colorCorr, l.ColorCorrection)
	tw(bloom, l.Bloom)
	tw(sunRays, l.SunRays)

	local isCyber = themeId == "CyberNeon"
	moonPart.Color = theme.MoonColor or Color3.fromRGB(255, 236, 196)
	moonHalo.Color = isCyber and Color3.fromRGB(0, 230, 255) or Color3.fromRGB(255, 190, 130)
	moonHalo.Transparency = isCyber and 0.45 or 0.78

	ambientEmitter.Color = ColorSequence.new(theme.ParticleColor or Color3.fromRGB(255, 170, 200), Color3.new(1, 1, 1))
	ambientEmitter.Acceleration = isCyber and Vector3.new(-8, 3, 0) or Vector3.new(-3, -2.5, 0)
	ambientEmitter.LightEmission = isCyber and 1 or 0.65
end

applyTheme("Lobby", true)

------------------------------------------------------------------------
-- Burst particle helper
------------------------------------------------------------------------
local function burstAt(pos: Vector3, preset: string, color: Color3, count: number, overrides: { [string]: any }?)
	local att = Instance.new("Attachment")
	att.WorldPosition = pos
	att.Parent = workspace.Terrain
	local o = overrides or {}
	o.Rate = 0
	local e = CosmeticBuilder.Emitter(preset, color, att, o)
	e:Emit(count)
	Debris:AddItem(att, 1.4)
end

local function getWireColor(): Color3
	local skinId = (LocalPlayer:GetAttribute("WireSkin") :: string?) or "wire_hemp"
	local def = CosmeticsData.ById[skinId]
	if def and def.Colors and def.Colors[1] then
		return def.Colors[1]
	end
	return Color3.fromRGB(110, 235, 255)
end

-- Dynamic sky grapple kunai/energy anchor (shown when grappling mid-air without a static lantern)
local dynamicHook = Instance.new("Part")
dynamicHook.Name = "DynamicSkyHook"
dynamicHook.Shape = Enum.PartType.Ball
dynamicHook.Size = Vector3.new(2.2, 2.2, 2.2)
dynamicHook.Material = Enum.Material.Neon
dynamicHook.Color = Color3.fromRGB(255, 224, 90)
dynamicHook.Transparency = 1
dynamicHook.Anchored = true
dynamicHook.CanCollide = false
dynamicHook.CanQuery = false
dynamicHook.CanTouch = false
dynamicHook.CastShadow = false
dynamicHook.Parent = fxFolder

local dynamicHookLight = Instance.new("PointLight")
dynamicHookLight.Color = Color3.fromRGB(255, 224, 90)
dynamicHookLight.Range = 20
dynamicHookLight.Brightness = 0
dynamicHookLight.Parent = dynamicHook

local function hideDynamicHook()
	dynamicHook.Transparency = 1
	dynamicHookLight.Brightness = 0
end

local function spawnShockwave(pos: Vector3, color: Color3, maxRadius: number)
	local ring = Instance.new("Part")
	ring.Name = "Shockwave"
	ring.Shape = Enum.PartType.Cylinder
	ring.Size = Vector3.new(0.4, 2, 2)
	ring.CFrame = CFrame.new(pos) * CFrame.Angles(0, math.rad(90), 0)
	ring.Color = color
	ring.Material = Enum.Material.Neon
	ring.Transparency = 0.2
	ring.Anchored = true
	ring.CanCollide = false
	ring.CanQuery = false
	ring.CanTouch = false
	ring.CastShadow = false
	ring.Parent = fxFolder

	local tw = TweenService:Create(ring, TweenInfo.new(0.32, Enum.EasingStyle.Quart, Enum.EasingDirection.Out), {
		Size = Vector3.new(0.15, maxRadius * 2, maxRadius * 2),
		Transparency = 1,
	})
	tw:Play()
	Debris:AddItem(ring, 0.36)
end

local function spawnAfterimages(count: number, color: Color3)
	task.spawn(function()
		for i = 1, count do
			local char = LocalPlayer.Character
			if not char or not char.Parent then
				break
			end
			local ghost = Instance.new("Model")
			ghost.Name = "Afterimage"
			ghost.Parent = fxFolder
			for _, p in ipairs(char:GetChildren()) do
				if p:IsA("BasePart") and p.Name ~= "HumanoidRootPart" and p.Transparency < 0.9 then
					local clone = Instance.new("Part")
					clone.Size = p.Size
					clone.CFrame = p.CFrame
					clone.Color = color
					clone.Material = Enum.Material.Neon
					clone.Transparency = 0.45 + (i - 1) * 0.08
					clone.Anchored = true
					clone.CanCollide = false
					clone.CanQuery = false
					clone.CanTouch = false
					clone.CastShadow = false
					clone.Parent = ghost
					TweenService:Create(clone, TweenInfo.new(0.28, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
						Transparency = 1,
						Size = p.Size * 0.85,
					}):Play()
				end
			end
			Debris:AddItem(ghost, 0.32)
			task.wait(0.065)
		end
	end)
end

ClientBus.On("Jumped", function(pos: Vector3)
	burstAt(pos - Vector3.new(0, 2.2, 0), "sparkle", Color3.fromRGB(220, 240, 255), 10, {
		Speed = NumberRange.new(4, 10),
		Size = NumberSequence.new(0.45, 0),
		Lifetime = NumberRange.new(0.25, 0.45),
	})
end)

ClientBus.On("Landed", function(impact: number, pos: Vector3)
	local count = math.clamp(math.floor(impact / 4), 6, 18)
	burstAt(pos - Vector3.new(0, 2.4, 0), "sparkle", Color3.fromRGB(255, 240, 220), count, {
		Speed = NumberRange.new(5, 13),
		Size = NumberSequence.new(0.5, 0),
		Lifetime = NumberRange.new(0.2, 0.4),
	})
end)

ClientBus.On("WireAttached", function(anchorPos: Vector3, isStatic: boolean?)
	local col = isStatic and Color3.fromRGB(255, 224, 90) or getWireColor()
	if not isStatic then
		dynamicHook.Position = anchorPos
		dynamicHook.Color = col
		dynamicHook.Transparency = 0.1
		dynamicHookLight.Color = col
		dynamicHookLight.Brightness = 2.6
	else
		hideDynamicHook()
	end
	spawnShockwave(anchorPos, col, isStatic and 7 or 5)
	burstAt(anchorPos, "spark", col, 16, {
		Speed = NumberRange.new(8, 18),
		Lifetime = NumberRange.new(0.2, 0.4),
	})
end)

ClientBus.On("SweetSpotReady", function(anchorPos: Vector3)
	local gold = Color3.fromRGB(255, 232, 100)
	if dynamicHook.Transparency < 0.9 then
		dynamicHook.Color = gold
		dynamicHookLight.Color = gold
		dynamicHookLight.Brightness = 4
	end
	spawnShockwave(anchorPos, gold, 8.5)
	burstAt(anchorPos, "star", gold, 14, {
		Speed = NumberRange.new(6, 16),
		Size = NumberSequence.new(0.7, 0),
		Lifetime = NumberRange.new(0.25, 0.45),
	})
end)

ClientBus.On("WireReleased", function(pos: Vector3, isPerfect: boolean?, chain: number?)
	hideDynamicHook()
	local col = isPerfect and Color3.fromRGB(255, 224, 90) or getWireColor()
	spawnShockwave(pos, col, isPerfect and 10 or 6)
	if isPerfect then
		spawnShockwave(pos, Color3.fromRGB(90, 245, 255), 14)
	end
	burstAt(pos, isPerfect and "star" or "spark", col, isPerfect and 28 or 16, {
		Speed = NumberRange.new(10, isPerfect and 26 or 18),
		Size = NumberSequence.new(isPerfect and 0.85 or 0.5, 0),
		Lifetime = NumberRange.new(0.25, isPerfect and 0.55 or 0.4),
	})
	spawnAfterimages(isPerfect and math.min(4 + (chain or 1), 6) or 3, isPerfect and Color3.fromRGB(110, 240, 255) or col)
end)

ClientBus.On("BoostRing", function(pos: Vector3)
	spawnShockwave(pos, Color3.fromRGB(255, 224, 90), 13)
	burstAt(pos, "star", Color3.fromRGB(255, 224, 90), 28, {
		Speed = NumberRange.new(10, 24),
		Size = NumberSequence.new(0.9, 0),
		Lifetime = NumberRange.new(0.4, 0.75),
	})
	spawnAfterimages(5, Color3.fromRGB(255, 224, 90))
end)

ClientBus.On("Stumbled", function(pos: Vector3)
	hideDynamicHook()
	burstAt(pos, "spark", Color3.fromRGB(255, 70, 90), 20, {
		Speed = NumberRange.new(10, 20),
		Lifetime = NumberRange.new(0.25, 0.5),
	})
end)

ClientBus.On("FellOff", hideDynamicHook)

------------------------------------------------------------------------
-- WireAnchor Lock-On Reticle
------------------------------------------------------------------------
local reticleGui = Instance.new("BillboardGui")
reticleGui.Name = "WireReticle"
reticleGui.Size = UDim2.fromOffset(74, 74)
reticleGui.AlwaysOnTop = true
reticleGui.Enabled = false
reticleGui.Parent = LocalPlayer:WaitForChild("PlayerGui")

local reticleRing = Instance.new("Frame")
reticleRing.BackgroundTransparency = 1
reticleRing.AnchorPoint = Vector2.new(0.5, 0.5)
reticleRing.Position = UDim2.fromScale(0.5, 0.5)
reticleRing.Size = UDim2.fromScale(0.84, 0.84)
reticleRing.Parent = reticleGui
UIKit.Round(reticleRing)
local reticleStroke = UIKit.Stroke(reticleRing, Color3.fromRGB(255, 224, 90), 4)

local reticleInner = Instance.new("Frame")
reticleInner.BackgroundTransparency = 1
reticleInner.AnchorPoint = Vector2.new(0.5, 0.5)
reticleInner.Position = UDim2.fromScale(0.5, 0.5)
reticleInner.Size = UDim2.fromScale(0.48, 0.48)
reticleInner.Parent = reticleGui
UIKit.Round(reticleInner)
local reticleInnerStroke = UIKit.Stroke(reticleInner, Color3.fromRGB(90, 240, 255), 3)

local reticleLabel = UIKit.Text({
	Text = "HOLD",
	Font = UIKit.Fonts.Title,
	TextColor3 = Color3.fromRGB(255, 236, 130),
	Size = UDim2.fromOffset(64, 20),
	AnchorPoint = Vector2.new(0.5, 0),
	Position = UDim2.new(0.5, 0, 1, -4),
	StrokeThickness = 2,
	Parent = reticleGui,
})

------------------------------------------------------------------------
-- Client-side 3D Coins + Coin Magnet
------------------------------------------------------------------------
local coinsFolder = Instance.new("Folder")
coinsFolder.Name = "ClientCoins"
coinsFolder.Parent = fxFolder

type CoinEntry = {
	Id: number,
	Part: BasePart,
	HomePos: Vector3,
	Collected: boolean,
	Magnetized: boolean,
}

local activeCoins: { CoinEntry } = {}
local localCombo = 0
local localLastCoinTime = 0

local function clearCoins()
	coinsFolder:ClearAllChildren()
	table.clear(activeCoins)
	localCombo = 0
end

local function addYeopjeonFace(coinPart: BasePart, face: Enum.NormalId)
	local sg = Instance.new("SurfaceGui")
	sg.Face = face
	sg.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	sg.PixelsPerStud = 32
	sg.LightInfluence = 0
	sg.Parent = coinPart
	local hole = Instance.new("Frame")
	hole.BackgroundColor3 = Color3.fromRGB(48, 28, 12)
	hole.BorderSizePixel = 0
	hole.AnchorPoint = Vector2.new(0.5, 0.5)
	hole.Position = UDim2.fromScale(0.5, 0.5)
	hole.Size = UDim2.fromScale(0.32, 0.32)
	hole.Parent = sg
	local st = Instance.new("UIStroke")
	st.Color = Color3.fromRGB(186, 114, 16)
	st.Thickness = 3
	st.Parent = hole
end

local function spawnCoins(positions: { Vector3 })
	clearCoins()
	for id, pos in ipairs(positions) do
		local c = Instance.new("Part")
		c.Name = "Coin_" .. tostring(id)
		c.Shape = Enum.PartType.Cylinder
		c.Size = Vector3.new(0.45, 2.8, 2.8)
		c.CFrame = CFrame.new(pos) * CFrame.Angles(0, math.rad(90), 0)
		c.Color = Color3.fromRGB(255, 212, 76)
		c.Material = Enum.Material.Neon
		c.Anchored = true
		c.CanCollide = false
		c.CanQuery = false
		c.CanTouch = false
		c.CastShadow = false
		c.Parent = coinsFolder
		addYeopjeonFace(c, Enum.NormalId.Left)
		addYeopjeonFace(c, Enum.NormalId.Right)

		table.insert(activeCoins, {
			Id = id,
			Part = c,
			HomePos = pos,
			Collected = false,
			Magnetized = false,
		})
	end
end

local function collectCoin(entry: CoinEntry)
	if entry.Collected then
		return
	end
	entry.Collected = true
	local pos = entry.Part.Position
	entry.Part:Destroy()

	local now = os.clock()
	if now - localLastCoinTime <= Config.Rewards.ComboWindow then
		localCombo += 1
	else
		localCombo = 1
	end
	localLastCoinTime = now

	local pitch = math.min(1.0 + (localCombo - 1) * 0.035, 1.85)
	UIKit.PlaySound(Config.Sounds.Coin, 0.42, pitch)
	burstAt(pos, "sparkle", Color3.fromRGB(255, 224, 90), 10, {
		Speed = NumberRange.new(5, 12),
		Size = NumberSequence.new(0.55, 0),
		Lifetime = NumberRange.new(0.25, 0.45),
	})

	Remotes.CoinCollect:FireServer(entry.Id)
	ClientBus.Fire("CoinCollected", localCombo, pos)
end

Remotes.MatchState.OnClientEvent:Connect(function(payload)
	if type(payload) ~= "table" then
		return
	end
	ClientBus.State.Phase = payload.Phase or "Lobby"
	ClientBus.State.Theme = payload.ThemeId or "Lobby"
	ClientBus.State.TrackStartX = payload.StartX or 0
	ClientBus.State.TrackFinishX = payload.FinishX or Config.Track.LengthStuds

	if payload.Phase == "Lobby" then
		applyTheme("Lobby")
		clearCoins()
	else
		applyTheme(payload.ThemeId or "OrientalNight")
		if payload.Coins then
			spawnCoins(payload.Coins)
		end
	end
end)

------------------------------------------------------------------------
-- Other Players' Wire Replication
------------------------------------------------------------------------
type RemoteWire = {
	Handle: any,
	OriginAtt: Attachment,
	TargetAtt: Attachment,
}
local remoteWires: { [Player]: RemoteWire } = {}

local function clearRemoteWire(player: Player)
	local rw = remoteWires[player]
	if not rw then
		return
	end
	rw.Handle.Destroy()
	rw.OriginAtt:Destroy()
	rw.TargetAtt:Destroy()
	remoteWires[player] = nil
end

Remotes.WireAction.OnClientEvent:Connect(function(player: Player, action: string, anchorPos: Vector3?, skinId: string?)
	if player == LocalPlayer then
		return
	end
	if action == "Detach" then
		clearRemoteWire(player)
		return
	end
	if action == "Attach" and typeof(anchorPos) == "Vector3" then
		clearRemoteWire(player)
		local char = player.Character
		local hand = char and ((char:FindFirstChild("RightHand") or char:FindFirstChild("Right Arm") or char:FindFirstChild("HumanoidRootPart")) :: BasePart?)
		if not hand then
			return
		end
		local originAtt = Instance.new("Attachment")
		originAtt.Name = "RemoteWireOrigin"
		originAtt.Parent = hand

		local targetAtt = Instance.new("Attachment")
		targetAtt.Name = "RemoteWireTarget"
		targetAtt.WorldPosition = anchorPos
		targetAtt.Parent = workspace.Terrain

		local def = CosmeticsData.ById[skinId or "wire_hemp"] or CosmeticsData.ById["wire_hemp"]
		local handle = CosmeticBuilder.CreateWire(def, originAtt, targetAtt, fxFolder)
		handle.Flash()
		remoteWires[player] = {
			Handle = handle,
			OriginAtt = originAtt,
			TargetAtt = targetAtt,
		}
	end
end)

Players.PlayerRemoving:Connect(clearRemoteWire)

------------------------------------------------------------------------
-- Lobby Celebration Fireworks
------------------------------------------------------------------------
local FIREWORK_COLORS = {
	Color3.fromRGB(255, 80, 110),
	Color3.fromRGB(255, 220, 70),
	Color3.fromRGB(80, 230, 255),
	Color3.fromRGB(190, 90, 255),
	Color3.fromRGB(110, 255, 160),
}

local function launchFireworks()
	local points = CollectionService:GetTagged("FireworkPoint")
	if #points == 0 then
		return
	end
	task.spawn(function()
		for i = 1, 14 do
			local pt = points[((i - 1) % #points) + 1]
			if pt:IsA("BasePart") and pt.Parent then
				local col = FIREWORK_COLORS[((i - 1) % #FIREWORK_COLORS) + 1]
				local rocket = Instance.new("Part")
				rocket.Shape = Enum.PartType.Ball
				rocket.Size = Vector3.new(1.2, 1.2, 1.2)
				rocket.Color = col
				rocket.Material = Enum.Material.Neon
				rocket.Anchored = true
				rocket.CanCollide = false
				rocket.Position = pt.Position
				rocket.Parent = fxFolder

				local trail = CosmeticBuilder.Emitter("spark", col, rocket, { Rate = 45, Speed = NumberRange.new(1, 3) })
				local peak = pt.Position + Vector3.new(math.random(-14, 14), math.random(44, 68), math.random(-14, 14))
				local tw = TweenService:Create(rocket, TweenInfo.new(0.85, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Position = peak })
				tw:Play()
				tw.Completed:Connect(function()
					trail.Enabled = false
					rocket.Transparency = 1
					burstAt(peak, "star", col, 48, {
						Speed = NumberRange.new(16, 36),
						Size = NumberSequence.new(1.1, 0),
						Lifetime = NumberRange.new(0.8, 1.5),
						Acceleration = Vector3.new(0, -14, 0),
						Drag = 1.5,
					})
					UIKit.PlaySound(Config.Sounds.Go, 0.25, 0.7 + math.random() * 0.5)
					Debris:AddItem(rocket, 1.2)
				end)
			end
			task.wait(0.28)
		end
	end)
end

Remotes.Announce.OnClientEvent:Connect(function(data)
	if type(data) == "table" and data.Fireworks then
		launchFireworks()
	end
end)

------------------------------------------------------------------------
-- ProximityPrompt bridge (Lobby NPCs / Shrine / Mirror -> UI modals)
------------------------------------------------------------------------
ProximityPromptService.PromptTriggered:Connect(function(prompt, player)
	if player ~= LocalPlayer then
		return
	end
	local panel = prompt:GetAttribute("OpenPanel")
	if type(panel) == "string" then
		ClientBus.Fire("OpenPanel", panel)
	end
end)

------------------------------------------------------------------------
-- Main RenderStepped loop (60 fps VFX & coins)
------------------------------------------------------------------------
local elapsed = 0
local floatyHomes: { [BasePart]: Vector3 } = {}

RunService.RenderStepped:Connect(function(dt: number)
	dt = math.min(dt, 0.05)
	elapsed += dt

	local camera = workspace.CurrentCamera
	if camera then
		local camPos = camera.CFrame.Position
		-- Keep parallax moon, mist clouds and ambient petals/sparks anchored relative to camera
		local moonPos = Vector3.new(camPos.X + 260, math.max(camPos.Y * 0.25 + 145, 95), -880)
		moonPart.Position = moonPos
		moonHalo.CFrame = CFrame.new(moonPos + Vector3.new(0, 0, -25)) * CFrame.Angles(0, math.rad(90), 0)
		for _, cl in ipairs(skyClouds) do
			local drift = ((elapsed * cl.Speed) % 480) - 240
			cl.Part.Position = Vector3.new(camPos.X + cl.OffsetX + drift, math.max(camPos.Y * 0.25 + cl.OffsetY, 62), cl.Z)
		end
		ambientCarrier.Position = camPos + Vector3.new(18, 14, -22)
	end

	-- Target anchor / active sky-hook lock-on reticle
	local targetAnchor = ClientBus.State.TargetAnchor
	local myState = LocalPlayer:GetAttribute("State") or States.Lobby
	if not ClientBus.State.Swinging and dynamicHook.Transparency < 1 then
		hideDynamicHook()
	end
	local adornee: BasePart? = nil
	if myState == States.Racing then
		if ClientBus.State.Swinging then
			adornee = (targetAnchor and targetAnchor.Parent) and targetAnchor or dynamicHook
		elseif targetAnchor and targetAnchor.Parent then
			adornee = targetAnchor
		end
	end

	if adornee then
		reticleGui.Adornee = adornee
		reticleGui.Enabled = true
		local inSweet = ClientBus.State.InSweetSpot
		local charge = ClientBus.State.SwingCharge or 0
		local pulse = 1 + math.sin(elapsed * (inSweet and 24 or 12)) * (inSweet and 0.14 or 0.08)
		reticleRing.Size = UDim2.fromScale((0.84 + charge * 0.16) * pulse, (0.84 + charge * 0.16) * pulse)
		reticleInner.Rotation = (elapsed * (inSweet and 320 or 140)) % 360
		if ClientBus.State.Swinging then
			if inSweet then
				reticleStroke.Color = Color3.fromRGB(255, 224, 60)
				reticleInnerStroke.Color = Color3.fromRGB(255, 255, 255)
				reticleLabel.Text = "RELEASE!"
				reticleLabel.TextColor3 = Color3.fromRGB(255, 236, 90)
			else
				reticleStroke.Color = Color3.fromRGB(90, 245, 255)
				reticleInnerStroke.Color = Color3.fromRGB(255, 255, 255)
				reticleLabel.Text = "SWINGING"
				reticleLabel.TextColor3 = Color3.fromRGB(130, 245, 255)
			end
		else
			reticleStroke.Color = Color3.fromRGB(255, 224, 90)
			reticleInnerStroke.Color = Color3.fromRGB(255, 110, 90)
			reticleLabel.Text = "HOOK"
			reticleLabel.TextColor3 = Color3.fromRGB(255, 236, 130)
		end
	else
		reticleGui.Enabled = false
	end

	-- 3D Coins spin, magnet pull & pickup
	if #activeCoins > 0 then
		local char = LocalPlayer.Character
		local root = char and (char:FindFirstChild("HumanoidRootPart") :: BasePart?)
		local racing = myState == States.Racing and root ~= nil
		local hasMagnet = LocalPlayer:GetAttribute("Pass_CoinMagnet") == true
		local pullRadius = hasMagnet and Config.Coin.MagnetRadius or 0
		local pickupR = Config.Coin.PickupRadius
		local spinCF = CFrame.Angles(0, elapsed * Config.Coin.SpinSpeed, 0) * CFrame.Angles(0, math.rad(90), 0)

		for _, entry in ipairs(activeCoins) do
			if not entry.Collected and entry.Part.Parent then
				if racing and root then
					local rootPos = root.Position
					local curPos = entry.Part.Position
					local dist = (rootPos - curPos).Magnitude

					if dist <= pickupR then
						collectCoin(entry)
						continue
					elseif hasMagnet and (entry.Magnetized or dist <= pullRadius) then
						entry.Magnetized = true
						local newPos = curPos:Lerp(rootPos, math.clamp(dt * 14, 0.15, 0.85))
						entry.Part.CFrame = CFrame.new(newPos) * spinCF
						if (rootPos - newPos).Magnitude <= pickupR then
							collectCoin(entry)
						end
						continue
					end

					-- Only animate spin for coins near the player/camera
					if math.abs(entry.HomePos.X - rootPos.X) < 150 then
						local bob = math.sin(elapsed * 4 + entry.Id * 0.4) * 0.35
						entry.Part.CFrame = CFrame.new(entry.HomePos + Vector3.new(0, bob, 0)) * spinCF
					end
				end
			end
		end
	end

	-- Update remote players' animated wires
	for player, rw in pairs(remoteWires) do
		if not player.Parent or not rw.OriginAtt.Parent then
			clearRemoteWire(player)
		else
			rw.Handle.Update(dt)
		end
	end

	-- AuraOrbit attachments (orbiting ribbons around players & statues)
	for _, inst in ipairs(CollectionService:GetTagged("AuraOrbit")) do
		if inst:IsA("Attachment") and inst.Parent then
			local radius = (inst:GetAttribute("Radius") :: number?) or 2.8
			local speed = (inst:GetAttribute("Speed") :: number?) or 2.4
			local phase = (inst:GetAttribute("Phase") :: number?) or 0
			local height = (inst:GetAttribute("Height") :: number?) or 0
			local tilt = math.rad((inst:GetAttribute("Tilt") :: number?) or 0)
			local bob = (inst:GetAttribute("Bob") :: number?) or 0
			local offset = (inst:GetAttribute("Offset") :: number?) or 0

			local a = elapsed * speed + phase
			local x = math.cos(a) * radius
			local z = math.sin(a) * radius
			local y = height + math.sin(a * 2) * bob * 0.5 + math.sin(a) * math.sin(tilt) * radius + offset
			-- AuraCore cylinder has its X axis rotated to world-up (90 deg around Z)
			inst.Position = Vector3.new(y, -x, z)
		end
	end

	-- AuraSpin welds (Golden Halo)
	for _, inst in ipairs(CollectionService:GetTagged("AuraSpin")) do
		if inst:IsA("Weld") and inst.Parent then
			local base = inst:GetAttribute("BaseC0")
			local speed = (inst:GetAttribute("SpinSpeed") :: number?) or 1.4
			if typeof(base) == "CFrame" then
				local bob = math.sin(elapsed * 2.5) * 0.14
				inst.C0 = base * CFrame.new(0, bob, 0) * CFrame.Angles(0, elapsed * speed, 0)
			end
		end
	end

	-- AuraFlicker lights
	for _, inst in ipairs(CollectionService:GetTagged("AuraFlicker")) do
		if inst:IsA("PointLight") and inst.Parent then
			local base = (inst:GetAttribute("BaseBrightness") :: number?) or 2
			inst.Brightness = base * (0.78 + math.sin(elapsed * 23 + inst.Range) * 0.15 + math.cos(elapsed * 37) * 0.12)
		end
	end

	-- AuraRainbow lights (Celestial Dragon)
	for _, inst in ipairs(CollectionService:GetTagged("AuraRainbow")) do
		if inst:IsA("PointLight") and inst.Parent then
			inst.Color = Color3.fromHSV((elapsed * 0.28) % 1, 0.72, 1)
		end
	end

	-- Floaty props (Gacha shrine orb)
	for _, inst in ipairs(CollectionService:GetTagged("Floaty")) do
		if inst:IsA("BasePart") and inst.Parent then
			local home = floatyHomes[inst]
			if not home then
				home = inst.Position
				floatyHomes[inst] = home
			end
			inst.CFrame = CFrame.new(home + Vector3.new(0, math.sin(elapsed * 2.4) * 1.1, 0)) * CFrame.Angles(0, elapsed * 0.9, 0)
		end
	end

	-- Background SkyLanterns & FlyingCars (only animate near camera X)
	local camX = camera and camera.CFrame.Position.X or 0
	for _, inst in ipairs(CollectionService:GetTagged("SkyLantern")) do
		if inst:IsA("BasePart") and inst.Parent and math.abs(inst.Position.X - camX) < 340 then
			local p = (inst:GetAttribute("Phase") :: number?) or 0
			inst.Position += Vector3.new(math.sin(elapsed * 0.7 + p) * dt * 1.2, dt * 1.6, 0)
			if inst.Position.Y > 145 then
				inst.Position = Vector3.new(inst.Position.X, 18, inst.Position.Z)
			end
		end
	end

	for _, inst in ipairs(CollectionService:GetTagged("FlyingCar")) do
		if inst:IsA("BasePart") and inst.Parent and math.abs(inst.Position.X - camX) < 420 then
			local spd = (inst:GetAttribute("Speed") :: number?) or 35
			inst.Position += Vector3.new(spd * dt, 0, 0)
		end
	end
end)
