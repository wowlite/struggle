--[[
	CosmeticBuilder.lua  (ReplicatedStorage.Modules.CosmeticBuilder)
	Builds every cosmetic effect from pure code (no uploaded assets needed):
	  * BuildTrail(def, rootPart)        -> Trail ribbons + particles   (server)
	  * BuildAura(def, character)        -> layered particles/lights/orbits (server)
	  * BuildOutfit(def, character)      -> hood / mask models welded to head (server)
	  * CreateWire(def, att0, att1)      -> animated Beam wire handle     (client)

	Dynamic pieces (orbiting ribbons, spinning halos, flickering lights) are
	tagged and animated client-side by EffectsController for smooth 60 fps.
]]

local CollectionService = game:GetService("CollectionService")
local AssetLoader = require(script.Parent.AssetLoader)

local CosmeticBuilder = {}

local TEX = {
	Sparkle = "rbxasset://textures/particles/sparkles_main.dds",
	Fire = "rbxasset://textures/particles/fire_main.dds",
	Smoke = "rbxasset://textures/particles/smoke_main.dds",
}
CosmeticBuilder.Textures = TEX

------------------------------------------------------------------------
-- helpers
------------------------------------------------------------------------
local function colorSeq(colors: { Color3 }): ColorSequence
	if #colors == 1 then
		return ColorSequence.new(colors[1])
	end
	local kps = {}
	for i, c in ipairs(colors) do
		table.insert(kps, ColorSequenceKeypoint.new((i - 1) / (#colors - 1), c))
	end
	return ColorSequence.new(kps)
end
CosmeticBuilder.ColorSeq = colorSeq

local function numSeq(points: { { number } }): NumberSequence
	local kps = {}
	for _, p in ipairs(points) do
		table.insert(kps, NumberSequenceKeypoint.new(p[1], p[2], p[3] or 0))
	end
	return NumberSequence.new(kps)
end
CosmeticBuilder.NumSeq = numSeq

local function new(className: string, props: { [string]: any }?, parent: Instance?): any
	local inst = Instance.new(className)
	if props then
		for k, v in pairs(props) do
			(inst :: any)[k] = v
		end
	end
	if parent then
		inst.Parent = parent
	end
	return inst
end
CosmeticBuilder.New = new

local function fxPart(name: string, size: Vector3, parent: Instance): BasePart
	return new("Part", {
		Name = name,
		Size = size,
		Transparency = 1,
		CanCollide = false,
		CanQuery = false,
		CanTouch = false,
		Massless = true,
		Anchored = false,
		CastShadow = false,
	}, parent)
end

local function weldTo(part: BasePart, target: BasePart, offset: CFrame)
	part.CFrame = target.CFrame * offset
	local w = new("Weld", { Part0 = target, Part1 = part, C0 = offset, C1 = CFrame.new() }, part)
	return w
end

local function decoPart(props: { [string]: any }, parent: Instance): BasePart
	local p = new(props.ClassName or "Part", nil, nil)
	props.ClassName = nil
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.Massless = true
	p.Anchored = false
	p.CastShadow = false
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	for k, v in pairs(props) do
		p[k] = v
	end
	p.Parent = parent
	return p
end

------------------------------------------------------------------------
-- Particle presets
------------------------------------------------------------------------
local Presets = {}

Presets.sparkle = function(color: Color3)
	return {
		Texture = TEX.Sparkle,
		Color = ColorSequence.new(color),
		LightEmission = 1,
		Size = numSeq({ { 0, 0.35 }, { 1, 0 } }),
		Transparency = numSeq({ { 0, 0.1 }, { 1, 1 } }),
		Lifetime = NumberRange.new(0.4, 0.9),
		Rate = 18,
		Speed = NumberRange.new(0.5, 2.5),
		SpreadAngle = Vector2.new(180, 180),
		RotSpeed = NumberRange.new(-200, 200),
		Rotation = NumberRange.new(0, 360),
	}
end

Presets.spark = function(color: Color3)
	return {
		Texture = TEX.Sparkle,
		Color = ColorSequence.new(Color3.new(1, 1, 1), color),
		LightEmission = 1,
		Size = numSeq({ { 0, 0.25 }, { 1, 0 } }),
		Squash = numSeq({ { 0, -1.5 }, { 1, -0.5 } }),
		Transparency = numSeq({ { 0, 0 }, { 1, 1 } }),
		Lifetime = NumberRange.new(0.15, 0.35),
		Rate = 30,
		Speed = NumberRange.new(6, 14),
		Drag = 6,
		SpreadAngle = Vector2.new(180, 180),
		Acceleration = Vector3.new(0, -20, 0),
	}
end

Presets.fire = function(color: Color3)
	return {
		Texture = TEX.Fire,
		Color = ColorSequence.new(Color3.fromRGB(255, 240, 160), color),
		LightEmission = 1,
		Size = numSeq({ { 0, 0.5 }, { 0.4, 0.9 }, { 1, 0 } }),
		Transparency = numSeq({ { 0, 0.2 }, { 0.7, 0.5 }, { 1, 1 } }),
		Lifetime = NumberRange.new(0.3, 0.6),
		Rate = 35,
		Speed = NumberRange.new(1, 3),
		SpreadAngle = Vector2.new(40, 40),
		RotSpeed = NumberRange.new(-120, 120),
		Rotation = NumberRange.new(0, 360),
		Acceleration = Vector3.new(0, 6, 0),
	}
end

Presets.petal = function(color: Color3)
	return {
		Texture = TEX.Sparkle,
		Color = ColorSequence.new(color, Color3.fromRGB(255, 240, 245)),
		LightEmission = 0.5,
		Size = numSeq({ { 0, 0.45 }, { 1, 0.25 } }),
		Squash = numSeq({ { 0, 0.6 }, { 0.5, -0.6 }, { 1, 0.6 } }),
		Transparency = numSeq({ { 0, 0 }, { 0.8, 0.2 }, { 1, 1 } }),
		Lifetime = NumberRange.new(1, 1.8),
		Rate = 10,
		Speed = NumberRange.new(1, 3),
		SpreadAngle = Vector2.new(180, 180),
		RotSpeed = NumberRange.new(-180, 180),
		Rotation = NumberRange.new(0, 360),
		Acceleration = Vector3.new(0, -2.5, 0),
		Drag = 1,
	}
end

Presets.star = function(color: Color3)
	return {
		Texture = TEX.Sparkle,
		Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, color),
			ColorSequenceKeypoint.new(0.33, Color3.fromRGB(120, 200, 255)),
			ColorSequenceKeypoint.new(0.66, Color3.fromRGB(255, 120, 230)),
			ColorSequenceKeypoint.new(1, color),
		}),
		LightEmission = 1,
		Size = numSeq({ { 0, 0 }, { 0.2, 0.6 }, { 1, 0 } }),
		Transparency = numSeq({ { 0, 0 }, { 1, 0.6 } }),
		Lifetime = NumberRange.new(0.6, 1.2),
		Rate = 16,
		Speed = NumberRange.new(0.2, 1.5),
		SpreadAngle = Vector2.new(180, 180),
		RotSpeed = NumberRange.new(-90, 90),
		Rotation = NumberRange.new(0, 360),
	}
end

Presets.void = function(color: Color3)
	return {
		Texture = TEX.Smoke,
		Color = ColorSequence.new(color, Color3.fromRGB(20, 0, 40)),
		LightEmission = 0.4,
		LightInfluence = 0,
		Size = numSeq({ { 0, 0.6 }, { 1, 2 } }),
		Transparency = numSeq({ { 0, 0.3 }, { 1, 1 } }),
		Lifetime = NumberRange.new(0.5, 1),
		Rate = 22,
		Speed = NumberRange.new(0.3, 1.2),
		SpreadAngle = Vector2.new(180, 180),
		RotSpeed = NumberRange.new(-60, 60),
		Rotation = NumberRange.new(0, 360),
	}
end

Presets.smoke = function(color: Color3)
	return {
		Texture = TEX.Smoke,
		Color = ColorSequence.new(color, Color3.fromRGB(16, 18, 24)),
		LightEmission = 0,
		LightInfluence = 0.3,
		Size = numSeq({ { 0, 0.65 }, { 1, 2.2 } }),
		Transparency = numSeq({ { 0, 0.55 }, { 0.6, 0.72 }, { 1, 1 } }),
		Lifetime = NumberRange.new(0.55, 1.15),
		Rate = 14,
		Speed = NumberRange.new(0.4, 1.8),
		SpreadAngle = Vector2.new(180, 180),
		RotSpeed = NumberRange.new(-70, 70),
		Rotation = NumberRange.new(0, 360),
	}
end

function CosmeticBuilder.Emitter(preset: string, color: Color3, parent: Instance, overrides: { [string]: any }?): ParticleEmitter
	local builder = Presets[preset] or Presets.sparkle
	local props = builder(color)
	if overrides then
		for k, v in pairs(overrides) do
			props[k] = v
		end
	end
	return new("ParticleEmitter", props, parent)
end

------------------------------------------------------------------------
-- TRAIL
------------------------------------------------------------------------
function CosmeticBuilder.BuildTrail(def: any, root: BasePart): Instance
	local style = def.Style
	local folder = new("Folder", { Name = "CosmeticTrail" }, root)
	local half = style.Width / 2
	local a0 = new("Attachment", { Name = "TrailTop", Position = Vector3.new(0, half, 0.4) }, root)
	local a1 = new("Attachment", { Name = "TrailBottom", Position = Vector3.new(0, -half, 0.4) }, root)
	a0:SetAttribute("CosmeticTrail", true)
	a1:SetAttribute("CosmeticTrail", true)

	new("Trail", {
		Name = "Ribbon",
		Attachment0 = a0,
		Attachment1 = a1,
		Color = colorSeq(def.Colors),
		Transparency = numSeq({ { 0, style.Transparency }, { 0.7, 0.6 }, { 1, 1 } }),
		WidthScale = numSeq({ { 0, 1 }, { 1, 0.15 } }),
		Lifetime = style.Lifetime,
		LightEmission = style.Emission,
		LightInfluence = 1 - style.Emission,
		FaceCamera = true,
		MinLength = 0.05,
	}, folder)

	if style.Double then
		local c0 = new("Attachment", { Name = "CoreTop", Position = Vector3.new(0, half * 0.35, 0.45) }, root)
		local c1 = new("Attachment", { Name = "CoreBottom", Position = Vector3.new(0, -half * 0.35, 0.45) }, root)
		c0:SetAttribute("CosmeticTrail", true)
		c1:SetAttribute("CosmeticTrail", true)
		new("Trail", {
			Name = "Core",
			Attachment0 = c0,
			Attachment1 = c1,
			Color = ColorSequence.new(Color3.new(1, 1, 1)),
			Transparency = numSeq({ { 0, 0 }, { 1, 1 } }),
			Lifetime = style.Lifetime * 0.6,
			LightEmission = 1,
			FaceCamera = true,
		}, folder)
	end

	if style.Particles then
		local pa = new("Attachment", { Name = "TrailParticles", Position = Vector3.new(0, -0.5, 0.6) }, root)
		pa:SetAttribute("CosmeticTrail", true)
		CosmeticBuilder.Emitter(style.Particles, style.ParticleColor or def.Colors[1], pa, {
			Rate = 22,
			EmissionDirection = Enum.NormalId.Back,
		})
	end
	return folder
end

------------------------------------------------------------------------
-- AURA
------------------------------------------------------------------------
local function orbitPair(core: BasePart, folder: Instance, params: { [string]: number }, colors: { Color3 }, width: number)
	local pair = {}
	for i, offset in ipairs({ width / 2, -width / 2 }) do
		local a = new("Attachment", { Name = "Orbit" .. i }, core)
		for k, v in pairs(params) do
			a:SetAttribute(k, v)
		end
		a:SetAttribute("Offset", offset)
		CollectionService:AddTag(a, "AuraOrbit")
		pair[i] = a
	end
	new("Trail", {
		Name = "OrbitRibbon",
		Attachment0 = pair[1],
		Attachment1 = pair[2],
		Color = colorSeq(colors),
		Transparency = numSeq({ { 0, 0 }, { 0.6, 0.4 }, { 1, 1 } }),
		WidthScale = numSeq({ { 0, 1 }, { 1, 0.1 } }),
		Lifetime = 0.55,
		LightEmission = 1,
		LightInfluence = 0,
		FaceCamera = true,
	}, folder)
	return pair
end

local function groundRing(character: Model, root: BasePart, folder: Instance, color: Color3, radius: number)
	local hum = character:FindFirstChildOfClass("Humanoid")
	local hip = (hum and hum.HipHeight or 2) + root.Size.Y / 2
	local ring = fxPart("AuraRing", Vector3.new(radius * 2, 0.2, radius * 2), folder)
	ring.Shape = Enum.PartType.Cylinder
	ring.Size = Vector3.new(0.2, radius * 2, radius * 2)
	weldTo(ring, root, CFrame.new(0, -hip + 0.15, 0) * CFrame.Angles(0, 0, math.rad(90)))
	new("ParticleEmitter", {
		Texture = TEX.Sparkle,
		Shape = Enum.ParticleEmitterShape.Disc,
		ShapeStyle = Enum.ParticleEmitterShapeStyle.Surface,
		ShapeInOut = Enum.ParticleEmitterShapeInOut.Outward,
		EmissionDirection = Enum.NormalId.Right, -- cylinder X axis is world-up after rotation
		Color = ColorSequence.new(color),
		LightEmission = 1,
		Size = numSeq({ { 0, 0.5 }, { 1, 0 } }),
		Transparency = numSeq({ { 0, 0.2 }, { 1, 1 } }),
		Lifetime = NumberRange.new(0.35, 0.6),
		Rate = 40,
		Speed = NumberRange.new(0.5, 1.5),
	}, ring)
	return ring
end

function CosmeticBuilder.BuildAura(def: any, character: Model): Instance?
	local root = character:FindFirstChild("HumanoidRootPart") :: BasePart?
	local head = character:FindFirstChild("Head") :: BasePart?
	if not root or not head then
		return nil
	end
	local kind = def.Style.Kind
	local colors = def.Colors
	local c1, c2 = colors[1], colors[2] or colors[1]

	local folder = new("Folder", { Name = "CosmeticAura" }, character)
	local core = fxPart("AuraCore", Vector3.new(3.6, 5.4, 3.6), folder)
	core.Shape = Enum.PartType.Cylinder
	core.Size = Vector3.new(5.4, 3.6, 3.6) -- cylinder length along X
	weldTo(core, root, CFrame.Angles(0, 0, math.rad(90)))

	local function bodyEmitter(preset: string, color: Color3, overrides: { [string]: any }?)
		local o = overrides or {}
		o.Shape = o.Shape or Enum.ParticleEmitterShape.Cylinder
		o.ShapeStyle = o.ShapeStyle or Enum.ParticleEmitterShapeStyle.Surface
		o.EmissionDirection = o.EmissionDirection or Enum.NormalId.Right -- world up
		return CosmeticBuilder.Emitter(preset, color, core, o)
	end

	local function light(color: Color3, brightness: number, range: number, flicker: boolean?)
		local l = new("PointLight", { Color = color, Brightness = brightness, Range = range, Shadows = false }, root)
		l.Name = "AuraLight"
		l:SetAttribute("BaseBrightness", brightness)
		if flicker then
			CollectionService:AddTag(l, "AuraFlicker")
		end
		folder.Destroying:Connect(function()
			l:Destroy()
		end)
		return l
	end

	if kind == "ShadowSmoke" then
		bodyEmitter("smoke", c1, { Rate = 12, Speed = NumberRange.new(0.4, 1.5), ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume })
		bodyEmitter("smoke", c2, { Rate = 6, Size = numSeq({ { 0, 0.5 }, { 1, 1.8 } }), Transparency = numSeq({ { 0, 0.65 }, { 1, 1 } }) })
		groundRing(character, root, folder, c1, 2.2)
	elseif kind == "SpiritFlame" or kind == "Spark" then
		bodyEmitter("fire", c1, {
			Rate = 36,
			Speed = NumberRange.new(2, 4.5),
			Color = ColorSequence.new(Color3.fromRGB(214, 248, 255), c1, c2),
			Size = numSeq({ { 0, 0.65 }, { 0.4, 1.05 }, { 1, 0 } }),
			ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume,
		})
		bodyEmitter("spark", c1, { Rate = 18, Speed = NumberRange.new(3, 7) })
		orbitPair(core, folder, { Radius = 2.4, Speed = 2.8, Phase = 0, Height = 0.2, Tilt = 18, Bob = 0.9 }, { c1, c2 }, 0.36)
		groundRing(character, root, folder, c1, 2.8)
		light(c1, 2.2, 13, true)
	elseif kind == "CrimsonPetal" or kind == "Sakura" or kind == "Inferno" then
		bodyEmitter("fire", colors[1], {
			Rate = 48,
			Speed = NumberRange.new(2.5, 5.5),
			Color = ColorSequence.new(c2, c1, colors[3] or c1),
			Size = numSeq({ { 0, 0.78 }, { 0.45, 1.2 }, { 1, 0 } }),
			ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume,
		})
		bodyEmitter("petal", c1, { Rate = 22, ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume })
		bodyEmitter("spark", c2, { Rate = 16, Acceleration = Vector3.new(0, 10, 0), Speed = NumberRange.new(2, 6) })
		orbitPair(core, folder, { Radius = 2.8, Speed = 3.2, Phase = 0, Height = 0.2, Tilt = 22, Bob = 1.0 }, { c1, c2 }, 0.45)
		groundRing(character, root, folder, c1, 3.1)
		light(c1, 2.4, 14, true)
	elseif kind == "Sandevistan" or kind == "Thunder" then
		local c3 = colors[3] or c1
		local c4 = colors[4] or c2
		bodyEmitter("spark", c1, { Rate = 24, Speed = NumberRange.new(4, 9), Size = numSeq({ { 0, 0.35 }, { 1, 0 } }) })
		bodyEmitter("spark", c4, { Rate = 18, Speed = NumberRange.new(4, 9), Size = numSeq({ { 0, 0.32 }, { 1, 0 } }) })
		bodyEmitter("sparkle", c3, { Rate = 10, Size = numSeq({ { 0, 0.45 }, { 1, 0 } }) })
		orbitPair(core, folder, { Radius = 2.4, Speed = 5.5, Phase = 0, Height = 0.4, Tilt = 24, Bob = 0.5 }, { c1, c2 }, 0.3)
		orbitPair(core, folder, { Radius = 2.4, Speed = -5.0, Phase = math.pi, Height = -0.4, Tilt = -24, Bob = 0.5 }, { c3, c4 }, 0.3)
		groundRing(character, root, folder, c1, 2.9)
		local l = light(c1, 2.6, 15, true)
		CollectionService:AddTag(l, "AuraRainbow")
	elseif kind == "CyberGlitch" then
		bodyEmitter("spark", c1, {
			Rate = 28,
			Speed = NumberRange.new(5, 11),
			Squash = numSeq({ { 0, -2.0 }, { 1, -0.5 } }),
			Size = numSeq({ { 0, 0.36 }, { 1, 0 } }),
		})
		bodyEmitter("spark", c2, {
			Rate = 24,
			Speed = NumberRange.new(5, 11),
			Squash = numSeq({ { 0, -2.0 }, { 1, -0.5 } }),
			Size = numSeq({ { 0, 0.36 }, { 1, 0 } }),
		})
		orbitPair(core, folder, { Radius = 2.5, Speed = 6.5, Phase = 0, Height = 0.5, Tilt = 32, Bob = 0.7 }, { c1, c2 }, 0.28)
		groundRing(character, root, folder, c2, 2.8)
		light(c2, 2.4, 14, true)
	elseif kind == "SumiInk" then
		bodyEmitter("smoke", c1, {
			Rate = 26,
			Speed = NumberRange.new(0.8, 2.6),
			Color = ColorSequence.new(Color3.fromRGB(16, 16, 20), Color3.fromRGB(58, 60, 70)),
			Size = numSeq({ { 0, 0.8 }, { 1, 2.4 } }),
			Transparency = numSeq({ { 0, 0.35 }, { 0.7, 0.65 }, { 1, 1 } }),
			ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume,
		})
		bodyEmitter("sparkle", colors[3] or Color3.fromRGB(238, 232, 218), { Rate = 12, Size = numSeq({ { 0, 0.28 }, { 1, 0 } }), Speed = NumberRange.new(1, 3) })
		orbitPair(core, folder, { Radius = 2.6, Speed = 2.6, Phase = 0, Height = 0, Tilt = 20, Bob = 1.2 }, { Color3.fromRGB(24, 24, 28), Color3.fromRGB(186, 182, 174) }, 0.52)
		groundRing(character, root, folder, Color3.fromRGB(48, 50, 62), 3.0)
	elseif kind == "CosmicNebula" or kind == "Halo" or kind == "Celestial" then
		local c3 = colors[3] or c1
		orbitPair(core, folder, { Radius = 3.2, Speed = 3, Phase = 0, Height = 0, Tilt = 26, Bob = 1.5 }, { c1, c2 }, 0.62)
		orbitPair(core, folder, { Radius = 3.2, Speed = 3, Phase = math.pi * 2 / 3, Height = 0, Tilt = -26, Bob = 1.5 }, { c2, c3 }, 0.62)
		orbitPair(core, folder, { Radius = 2.8, Speed = -2.4, Phase = math.pi * 4 / 3, Height = 0.2, Tilt = 8, Bob = 1.2 }, { c3, c1 }, 0.42)
		bodyEmitter("star", Color3.new(1, 1, 1), { Rate = 28, ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume })
		bodyEmitter("sparkle", c2, { Rate = 18, Speed = NumberRange.new(2, 4) })
		bodyEmitter("void", c1, {
			Rate = 12,
			LightEmission = 1,
			Color = colorSeq({ c1, c2, c3 }),
			Transparency = numSeq({ { 0, 0.65 }, { 1, 1 } }),
		})
		groundRing(character, root, folder, c1, 3.6)
		local l = light(c1, 2.7, 18, true)
		CollectionService:AddTag(l, "AuraRainbow")
	end

	return folder
end

------------------------------------------------------------------------
-- CHARACTER SKIN (6종 컨셉 시안 — R15/R6 개별 파츠 용접, 능력치 변화 0%)
------------------------------------------------------------------------
local function getLimb(character: Model, r15Name: string, r6Name: string): BasePart?
	local p = character:FindFirstChild(r15Name) or character:FindFirstChild(r6Name)
	if p and p:IsA("BasePart") then
		return p
	end
	return nil
end

function CosmeticBuilder.BuildSkin(def: any, character: Model): Instance?
	local head = character:FindFirstChild("Head") :: BasePart?
	if not head then
		return nil
	end
	local torso = getLimb(character, "UpperTorso", "Torso") or (character:FindFirstChild("HumanoidRootPart") :: BasePart?)
	local lowerTorso = getLimb(character, "LowerTorso", "Torso") or torso
	local leftArm = getLimb(character, "LeftUpperArm", "Left Arm")
	local rightArm = getLimb(character, "RightUpperArm", "Right Arm")
	local leftLeg = getLimb(character, "LeftLowerLeg", "Left Leg")
	local rightLeg = getLimb(character, "RightLowerLeg", "Right Leg")

	local kind = (def.Style and def.Style.Kind) or "NinjaBasic"
	local colors = def.Colors or { Color3.fromRGB(34, 42, 74), Color3.fromRGB(204, 42, 48) }
	local c1 = colors[1]
	local c2 = colors[2] or c1
	local c3 = colors[3] or c2
	local s = math.min(head.Size.Y, head.Size.Z)
	local w = head.Size.X
	local model = new("Model", { Name = "CosmeticSkin" }, character)

	-- 항상 단일 부모 파츠에만 WeldConstraint (Motor6D 관절 충돌 방지!)
	local function addTo(limb: BasePart?, props: { [string]: any }, offset: CFrame): BasePart?
		if not limb then
			return nil
		end
		local p = decoPart(props, model)
		p.CFrame = limb.CFrame * offset
		local weld = new("WeldConstraint", nil, p)
		weld.Part0 = limb
		weld.Part1 = p
		return p
	end

	local function add(props: { [string]: any }, offset: CFrame): BasePart?
		return addTo(head, props, offset)
	end

	local function band(color: Color3, y: number)
		add({
			Name = "Band",
			Shape = Enum.PartType.Cylinder,
			Color = color,
			Material = Enum.Material.Fabric,
			Size = Vector3.new(0.24 * s, s * 1.16, s * 1.16),
		}, CFrame.new(0, y, 0) * CFrame.Angles(0, 0, math.rad(90)))
		for i, side in ipairs({ -1, 1 }) do
			add({
				Name = "Tail" .. i,
				Color = color,
				Material = Enum.Material.Fabric,
				Size = Vector3.new(0.09 * s, 0.18 * s, 0.95 * s),
			}, CFrame.new(side * 0.14 * s, y - 0.12 * s, 0.88 * s) * CFrame.Angles(math.rad(-26), math.rad(side * 14), 0))
		end
	end

	local function hood(color: Color3, material: Enum.Material, accent: Color3?)
		add({ Name = "HoodTop", Color = color, Material = material, Size = Vector3.new(w * 1.16, 0.44 * s, s * 1.18) }, CFrame.new(0, 0.42 * s, 0.02 * s))
		add({ Name = "HoodBack", Color = color, Material = material, Size = Vector3.new(w * 1.16, s * 1.06, 0.32 * s) }, CFrame.new(0, 0.04 * s, 0.5 * s))
		add({ Name = "HoodSideL", Color = color, Material = material, Size = Vector3.new(0.16 * s, s * 0.92, s * 1.02) }, CFrame.new(-w * 0.54, 0.04 * s, 0.05 * s))
		add({ Name = "HoodSideR", Color = color, Material = material, Size = Vector3.new(0.16 * s, s * 0.92, s * 1.02) }, CFrame.new(w * 0.54, 0.04 * s, 0.05 * s))
		if accent then
			add({ Name = "HoodTrim", Color = accent, Material = Enum.Material.Neon, Size = Vector3.new(w * 1.18, 0.08 * s, 0.08 * s) }, CFrame.new(0, 0.46 * s, -0.54 * s))
		end
	end

	local function katana(bladeColor: Color3, guardColor: Color3, hiltColor: Color3, tiltDeg: number, zOff: number)
		if not torso then
			return
		end
		local angle = math.rad(tiltDeg)
		local cf = CFrame.new(0, 0.15, zOff) * CFrame.Angles(0, 0, angle)
		addTo(torso, { Name = "Sheath", Color = hiltColor, Material = Enum.Material.SmoothPlastic, Size = Vector3.new(0.18, 3.0, 0.24) }, cf)
		addTo(torso, { Name = "Tsuba", Color = guardColor, Material = Enum.Material.Metal, Size = Vector3.new(0.55, 0.12, 0.36) }, cf * CFrame.new(0, 1.55, 0))
		addTo(torso, { Name = "Hilt", Color = bladeColor, Material = Enum.Material.Fabric, Size = Vector3.new(0.16, 0.92, 0.2) }, cf * CFrame.new(0, 2.04, 0))
		addTo(torso, { Name = "Pommel", Color = guardColor, Material = Enum.Material.Metal, Size = Vector3.new(0.22, 0.16, 0.24) }, cf * CFrame.new(0, 2.52, 0))
	end

	local function torsoArmor(primary: Color3, secondary: Color3, material: Enum.Material)
		if not torso then
			return
		end
		local ts = torso.Size
		addTo(torso, { Name = "TunicBody", Color = primary, Material = material, Size = Vector3.new(ts.X + 0.14, ts.Y + 0.08, ts.Z + 0.14) }, CFrame.new())
		addTo(torso, { Name = "Sash", Color = secondary, Material = Enum.Material.Fabric, Size = Vector3.new(ts.X + 0.2, 0.34, ts.Z + 0.2) }, CFrame.new(0, -ts.Y * 0.35, 0))
		addTo(torso, { Name = "StrapL", Color = secondary, Material = Enum.Material.Fabric, Size = Vector3.new(0.24, ts.Y + 0.16, ts.Z + 0.18) }, CFrame.new(-ts.X * 0.22, 0, 0) * CFrame.Angles(0, 0, math.rad(-20)))
		addTo(torso, { Name = "StrapR", Color = secondary, Material = Enum.Material.Fabric, Size = Vector3.new(0.24, ts.Y + 0.16, ts.Z + 0.18) }, CFrame.new(ts.X * 0.22, 0, 0) * CFrame.Angles(0, 0, math.rad(20)))
	end

	local function bracers(col: Color3, trim: Color3, mat: Enum.Material)
		for _, arm in ipairs({ leftArm, rightArm }) do
			if arm then
				addTo(arm, { Name = "ArmWrap", Color = col, Material = mat, Size = Vector3.new(arm.Size.X + 0.1, arm.Size.Y * 0.72, arm.Size.Z + 0.1) }, CFrame.new(0, -arm.Size.Y * 0.08, 0))
				addTo(arm, { Name = "ArmBand", Color = trim, Material = Enum.Material.SmoothPlastic, Size = Vector3.new(arm.Size.X + 0.16, 0.16, arm.Size.Z + 0.16) }, CFrame.new(0, -arm.Size.Y * 0.3, 0))
			end
		end
		for _, leg in ipairs({ leftLeg, rightLeg }) do
			if leg then
				addTo(leg, { Name = "LegWrap", Color = col, Material = mat, Size = Vector3.new(leg.Size.X + 0.1, leg.Size.Y * 0.7, leg.Size.Z + 0.1) }, CFrame.new(0, -leg.Size.Y * 0.1, 0))
			end
		end
	end

	-- 1·2순위: ReplicatedStorage/Assets/Skins 또는 AssetConfig.Skins 커스텀 모델/액세서리 자동 적용 (기존 Cosmetics/Back_<Id> 호환)
	local hasExternalBack = false
	local ext = AssetLoader.Resolve("Skins", { def.Id or "", kind, "Default" }, {
		LegacyFolder = "Cosmetics",
		LegacyKeys = def.Id and { "Back_" .. def.Id } or nil,
	})
	if ext then
		if ext:IsA("Accessory") then
			ext:SetAttribute("CosmeticSkinAsset", true)
			local hum = character:FindFirstChildOfClass("Humanoid")
			if hum then
				hum:AddAccessory(ext)
			else
				local handle = ext:FindFirstChild("Handle") :: BasePart?
				if handle then
					handle.Anchored = false
					handle.CanCollide = false
					handle.CanQuery = false
					handle.CanTouch = false
					handle.Massless = true
					handle.CFrame = head.CFrame
					local wld = new("WeldConstraint", nil, handle)
					wld.Part0 = head
					wld.Part1 = handle
				end
				ext.Parent = model
			end
			if ext:GetAttribute("ReplaceFullSkin") == true then
				return model
			end
			hasExternalBack = true
		elseif ext:IsA("Model") or ext:IsA("BasePart") then
			local attachTo = ext:GetAttribute("AttachTo")
			local targetPart: BasePart? = torso
			local attachOffset = CFrame.new(0, 0.1, torso and (torso.Size.Z * 0.55 + 0.35) or 0.5)
			if attachTo == "Head" then
				targetPart = head
				attachOffset = CFrame.new()
			elseif attachTo == "HumanoidRootPart" then
				targetPart = (character:FindFirstChild("HumanoidRootPart") :: BasePart?) or torso
				attachOffset = CFrame.new()
			end
			if targetPart then
				hasExternalBack = true
				ext.Name = "ExternalSkinAsset"
				ext.Parent = model
				if ext:IsA("Model") then
					local wrapped = AssetLoader.WrapAsModel(ext, "ExternalSkinAsset")
					wrapped:PivotTo(targetPart.CFrame * attachOffset)
					for _, d in ipairs(wrapped:GetDescendants()) do
						if d:IsA("BasePart") then
							d.Anchored = false
							d.CanCollide = false
							d.CanQuery = false
							d.CanTouch = false
							d.Massless = true
							local wld = new("WeldConstraint", nil, d)
							wld.Part0 = targetPart
							wld.Part1 = d
						end
					end
				else
					ext.Anchored = false
					ext.CanCollide = false
					ext.CanQuery = false
					ext.CanTouch = false
					ext.Massless = true
					ext.CFrame = targetPart.CFrame * attachOffset
					local wld = new("WeldConstraint", nil, ext)
					wld.Part0 = targetPart
					wld.Part1 = ext
				end
				if ext:GetAttribute("ReplaceFullSkin") == true then
					return model
				end
			else
				ext:Destroy()
			end
		else
			ext:Destroy()
		end
	end

	if kind == "NinjaBasic" or kind == "Headband" or kind == "Ninja" then
		-- 1) 기본 닌자: 남색 닌자복 + 붉은 머리띠·목도리 + 새끼줄 허리띠 쿠나이 2자루 + 등 뒤 장검 1자루
		hood(c1, Enum.Material.Fabric)
		add({ Name = "Mask", Color = c1:Lerp(Color3.new(0, 0, 0), 0.25), Material = Enum.Material.Fabric, Size = Vector3.new(w * 1.1, 0.44 * s, 0.24 * s) }, CFrame.new(0, -0.26 * s, -0.5 * s))
		band(c2, 0.22 * s)
		if torso then
			torsoArmor(c1, c2, Enum.Material.Fabric)
			-- 붉은 목도리 + 날리는 꼬리
			addTo(torso, { Name = "Scarf", Shape = Enum.PartType.Cylinder, Color = c2, Material = Enum.Material.Fabric, Size = Vector3.new(0.46, torso.Size.X + 0.26, torso.Size.Z + 0.58) }, CFrame.new(0, torso.Size.Y * 0.44, 0) * CFrame.Angles(0, 0, math.rad(90)))
			addTo(torso, { Name = "ScarfTail", Color = c2, Material = Enum.Material.Fabric, Size = Vector3.new(0.42, 1.35, 0.14) }, CFrame.new(0.28, torso.Size.Y * 0.05, torso.Size.Z * 0.65 + 0.35) * CFrame.Angles(math.rad(28), math.rad(10), math.rad(-14)))
			if not hasExternalBack then
				katana(c2, Color3.fromRGB(190, 160, 88), Color3.fromRGB(28, 30, 38), 36, torso.Size.Z * 0.5 + 0.24)
			end
		end
		if lowerTorso then
			addTo(lowerTorso, { Name = "RopeBelt", Color = c3, Material = Enum.Material.Fabric, Size = Vector3.new(lowerTorso.Size.X + 0.26, 0.28, lowerTorso.Size.Z + 0.26) }, CFrame.new(0, 0.08, 0))
			for _, side in ipairs({ -1, 1 }) do
				addTo(lowerTorso, { Name = "KunaiBlade", ClassName = "WedgePart", Color = Color3.fromRGB(196, 206, 222), Material = Enum.Material.Metal, Size = Vector3.new(0.1, 0.72, 0.2) }, CFrame.new(side * (lowerTorso.Size.X * 0.56 + 0.1), -0.05, -0.1) * CFrame.Angles(math.rad(155), 0, math.rad(side * -18)))
				addTo(lowerTorso, { Name = "KunaiRing", Color = Color3.fromRGB(120, 128, 142), Material = Enum.Material.Metal, Size = Vector3.new(0.1, 0.2, 0.2) }, CFrame.new(side * (lowerTorso.Size.X * 0.58 + 0.12), 0.35, 0.02))
			end
		end
		bracers(c1, c2, Enum.Material.Fabric)

	elseif kind == "SoulWhite" or kind == "Fox" then
		-- 2) 백령 닌자: 백색·남색 후드 + 시안 눈빛 + 초승달 어깨 갑주 + 쌍검
		hood(c1, Enum.Material.Fabric, c3)
		add({ Name = "WhiteMask", Color = c1, Material = Enum.Material.Fabric, Size = Vector3.new(w * 1.1, 0.45 * s, 0.24 * s) }, CFrame.new(0, -0.25 * s, -0.5 * s))
		for _, side in ipairs({ -1, 1 }) do
			add({ Name = "SoulEye", Color = c3, Material = Enum.Material.Neon, Size = Vector3.new(0.28 * s, 0.08 * s, 0.06 * s) }, CFrame.new(side * 0.22 * s, 0.09 * s, -0.6 * s) * CFrame.Angles(0, 0, math.rad(side * -14)))
		end
		if torso then
			torsoArmor(c1, c2, Enum.Material.Fabric)
			addTo(torso, { Name = "SoulRibbon", Color = c3, Material = Enum.Material.Neon, Size = Vector3.new(0.18, 1.3, 0.1) }, CFrame.new(0, -0.25, torso.Size.Z * 0.58 + 0.22) * CFrame.Angles(math.rad(18), 0, 0))
			if not hasExternalBack then
				katana(c3, Color3.fromRGB(220, 232, 248), c2, 34, torso.Size.Z * 0.5 + 0.22)
				katana(c3, Color3.fromRGB(220, 232, 248), c2, -34, torso.Size.Z * 0.5 + 0.34)
			end
		end
		for _, arm in ipairs({ leftArm, rightArm }) do
			if arm then
				local side = (arm == leftArm) and -1 or 1
				addTo(arm, { Name = "CrescentGuard", ClassName = "WedgePart", Color = c2, Material = Enum.Material.Metal, Size = Vector3.new(0.95, 0.65, 1.25) }, CFrame.new(side * 0.18, arm.Size.Y * 0.42, 0) * CFrame.Angles(0, 0, math.rad(side * -22)))
				addTo(arm, { Name = "CrescentTrim", Color = c3, Material = Enum.Material.Neon, Size = Vector3.new(0.98, 0.12, 1.28) }, CFrame.new(side * 0.2, arm.Size.Y * 0.32, 0) * CFrame.Angles(0, 0, math.rad(side * -22)))
			end
		end
		bracers(c2, c1, Enum.Material.Fabric)

	elseif kind == "GoldShogun" or kind == "Oni" then
		-- 3) 흑금 장군: 흑철 갑옷 + 금투구·황금 복면 + 진홍 허리띠 + 쌍금검
		add({ Name = "KabutoDome", Color = c1, Material = Enum.Material.Metal, Size = Vector3.new(w * 1.24, 0.62 * s, s * 1.24) }, CFrame.new(0, 0.36 * s, 0.04 * s))
		add({ Name = "KabutoBrim", Color = c2, Material = Enum.Material.Metal, Size = Vector3.new(w * 1.38, 0.12 * s, s * 1.36) }, CFrame.new(0, 0.16 * s, 0.08 * s))
		add({ Name = "GoldMask", Color = c2, Material = Enum.Material.Metal, Size = Vector3.new(w * 1.12, 0.46 * s, 0.24 * s) }, CFrame.new(0, -0.25 * s, -0.52 * s))
		for _, side in ipairs({ -1, 1 }) do
			add({ Name = "GoldHorn", ClassName = "WedgePart", Color = c2, Material = Enum.Material.Neon, Size = Vector3.new(0.14 * s, 0.92 * s, 0.28 * s) }, CFrame.new(side * 0.36 * s, 0.88 * s, -0.35 * s) * CFrame.Angles(math.rad(-18), math.rad(side * 16), math.rad(side * -30)))
			add({ Name = "RedEye", Color = c3, Material = Enum.Material.Neon, Size = Vector3.new(0.28 * s, 0.07 * s, 0.06 * s) }, CFrame.new(side * 0.22 * s, 0.08 * s, -0.62 * s) * CFrame.Angles(0, 0, math.rad(side * -14)))
		end
		if torso then
			torsoArmor(c1, c3, Enum.Material.Metal)
			addTo(torso, { Name = "GoldChest", Color = c2, Material = Enum.Material.Metal, Size = Vector3.new(torso.Size.X + 0.18, torso.Size.Y * 0.46, torso.Size.Z + 0.22) }, CFrame.new(0, torso.Size.Y * 0.18, 0))
			if not hasExternalBack then
				katana(c2, c2, c1, 36, torso.Size.Z * 0.5 + 0.24)
				katana(c2, c2, c1, -36, torso.Size.Z * 0.5 + 0.36)
			end
		end
		for _, arm in ipairs({ leftArm, rightArm }) do
			if arm then
				local side = (arm == leftArm) and -1 or 1
				addTo(arm, { Name = "ShogunPauldron", Color = c1, Material = Enum.Material.Metal, Size = Vector3.new(1.2, 0.55, 1.35) }, CFrame.new(side * 0.16, arm.Size.Y * 0.38, 0) * CFrame.Angles(0, 0, math.rad(side * -18)))
				addTo(arm, { Name = "ShogunGoldRim", Color = c2, Material = Enum.Material.Neon, Size = Vector3.new(1.24, 0.1, 1.38) }, CFrame.new(side * 0.18, arm.Size.Y * 0.18, 0) * CFrame.Angles(0, 0, math.rad(side * -18)))
			end
		end
		bracers(c1, c2, Enum.Material.Metal)

	elseif kind == "CyberGlitch" or kind == "Cyber" then
		-- 4) 사이버 글리치: 네온 바이저 + 산데비스탄 금속 척추 코어 등 장식 (image_6.png 왼쪽)
		hood(c1, Enum.Material.SmoothPlastic, c2)
		add({ Name = "CyberMask", Color = Color3.fromRGB(18, 20, 28), Material = Enum.Material.Metal, Size = Vector3.new(w * 1.1, 0.38 * s, 0.22 * s) }, CFrame.new(0, -0.28 * s, -0.5 * s))
		local vL = add({ Name = "VisorL", Color = c2, Material = Enum.Material.Neon, Size = Vector3.new(w * 0.56, 0.19 * s, 0.1 * s) }, CFrame.new(-w * 0.26, 0.08 * s, -0.56 * s))
		add({ Name = "VisorR", Color = c3, Material = Enum.Material.Neon, Size = Vector3.new(w * 0.56, 0.19 * s, 0.1 * s) }, CFrame.new(w * 0.26, 0.08 * s, -0.56 * s))
		if vL then
			new("PointLight", { Color = c2, Brightness = 1.6, Range = 7, Shadows = false }, vL)
		end
		add({ Name = "Antenna", Color = Color3.fromRGB(70, 76, 92), Material = Enum.Material.Metal, Size = Vector3.new(0.06 * s, 0.65 * s, 0.06 * s) }, CFrame.new(w * 0.45, 0.85 * s, 0.18 * s) * CFrame.Angles(0, 0, math.rad(-14)))
		add({ Name = "AntennaTip", Shape = Enum.PartType.Ball, Color = c3, Material = Enum.Material.Neon, Size = Vector3.new(0.14 * s, 0.14 * s, 0.14 * s) }, CFrame.new(w * 0.53, 1.16 * s, 0.18 * s))
		if torso then
			torsoArmor(c1, c2, Enum.Material.SmoothPlastic)
			addTo(torso, { Name = "ChestLine", Color = c3, Material = Enum.Material.Neon, Size = Vector3.new(torso.Size.X + 0.18, 0.1, torso.Size.Z + 0.18) }, CFrame.new(0, 0.18, 0))
			if not hasExternalBack then
				-- 산데비스탄 척추 코어 (금속 마디 + 발광 시안 에너지 튜브)
				local zB = torso.Size.Z * 0.55 + 0.18
				addTo(torso, { Name = "SpinePlate", Color = Color3.fromRGB(48, 54, 68), Material = Enum.Material.Metal, Size = Vector3.new(0.68, torso.Size.Y * 1.02, 0.24) }, CFrame.new(0, 0.05, zB))
				for vi = -2, 2 do
					local vy = vi * 0.36
					local vw = 0.72 - math.abs(vi) * 0.06
					addTo(torso, { Name = "Vertebra_" .. vi, Color = Color3.fromRGB(168, 178, 198), Material = Enum.Material.Metal, Size = Vector3.new(vw, 0.2, 0.32) }, CFrame.new(0, vy, zB + 0.14))
					addTo(torso, { Name = "SpineGlow_" .. vi, Color = (vi % 2 == 0) and c2 or c3, Material = Enum.Material.Neon, Size = Vector3.new(0.32, 0.08, 0.36) }, CFrame.new(0, vy, zB + 0.18))
				end
				for _, sx in ipairs({ -1, 1 }) do
					addTo(torso, { Name = "EnergyTube", Shape = Enum.PartType.Cylinder, Color = c2, Material = Enum.Material.Neon, Size = Vector3.new(torso.Size.Y * 0.92, 0.14, 0.14) }, CFrame.new(sx * 0.34, 0.05, zB + 0.12) * CFrame.Angles(0, 0, math.rad(90)))
				end
			end
		end
		bracers(c1, c3, Enum.Material.Metal)

	elseif kind == "SumiInk" then
		-- 5) 수묵화 검객: 대나무 원뿔 삿갓 + 검은 복면 + 찢어진 수묵 도포 + 쌍검
		add({ Name = "InkMask", Color = c1, Material = Enum.Material.Fabric, Size = Vector3.new(w * 1.12, 0.48 * s, 0.24 * s) }, CFrame.new(0, -0.24 * s, -0.5 * s))
		for _, side in ipairs({ -1, 1 }) do
			add({ Name = "IvoryEye", Color = c2, Material = Enum.Material.Neon, Size = Vector3.new(0.24 * s, 0.06 * s, 0.06 * s) }, CFrame.new(side * 0.21 * s, 0.1 * s, -0.6 * s))
		end
		-- 대나무 삿갓 (다단 원뿔 레이어 + 대나무 테두리)
		for li, cfg in ipairs({
			{ r = 2.15 * s, y = 0.48 * s, h = 0.14 * s, col = c3 },
			{ r = 1.62 * s, y = 0.65 * s, h = 0.22 * s, col = c3:Lerp(c1, 0.18) },
			{ r = 1.05 * s, y = 0.86 * s, h = 0.24 * s, col = c3:Lerp(c1, 0.3) },
			{ r = 0.48 * s, y = 1.07 * s, h = 0.22 * s, col = c1 },
		}) do
			add({
				Name = "SatgatTier_" .. li,
				Shape = Enum.PartType.Cylinder,
				Color = cfg.col,
				Material = Enum.Material.WoodPlanks,
				Size = Vector3.new(cfg.h, cfg.r * 2, cfg.r * 2),
			}, CFrame.new(0, cfg.y, 0) * CFrame.Angles(0, 0, math.rad(90)))
		end
		add({
			Name = "SatgatBand",
			Shape = Enum.PartType.Cylinder,
			Color = c1,
			Material = Enum.Material.Fabric,
			Size = Vector3.new(0.08 * s, 4.38 * s, 4.38 * s),
		}, CFrame.new(0, 0.44 * s, 0) * CFrame.Angles(0, 0, math.rad(90)))
		if torso then
			torsoArmor(c1, c2, Enum.Material.Fabric)
			addTo(torso, { Name = "InkCape", Color = c1, Material = Enum.Material.Fabric, Size = Vector3.new(torso.Size.X * 1.12, torso.Size.Y * 0.95, 0.14) }, CFrame.new(0, -0.15, torso.Size.Z * 0.56 + 0.08) * CFrame.Angles(math.rad(14), 0, 0))
			if not hasExternalBack then
				katana(c2, Color3.fromRGB(48, 48, 56), c1, 34, torso.Size.Z * 0.5 + 0.24)
				katana(c2, Color3.fromRGB(48, 48, 56), c1, -34, torso.Size.Z * 0.5 + 0.36)
			end
		end
		bracers(c1, c2, Enum.Material.Fabric)

	elseif kind == "CosmicNebula" then
		-- 6) 우주 성운: 별자리 남보라 후드 + 회전 차원 고리 & 수정 조각
		hood(c1, Enum.Material.SmoothPlastic, c2)
		add({ Name = "CosmicMask", Color = c1, Material = Enum.Material.SmoothPlastic, Size = Vector3.new(w * 1.1, 0.44 * s, 0.24 * s) }, CFrame.new(0, -0.25 * s, -0.5 * s))
		for _, side in ipairs({ -1, 1 }) do
			add({ Name = "StarEye", Color = c3, Material = Enum.Material.Neon, Size = Vector3.new(0.28 * s, 0.08 * s, 0.06 * s) }, CFrame.new(side * 0.21 * s, 0.09 * s, -0.6 * s))
		end
		for i = 1, 6 do
			local a = (i / 6) * math.pi * 2
			add({ Name = "StarCrown_" .. i, Color = (i % 2 == 0) and c2 or c3, Material = Enum.Material.Neon, Size = Vector3.new(0.14 * s, 0.36 * s, 0.14 * s) }, CFrame.new(0, 0.85 * s, 0) * CFrame.Angles(0, a, 0) * CFrame.new(0.66 * s, 0, 0) * CFrame.Angles(math.rad(18), 0, 0))
		end
		if torso then
			torsoArmor(c1, c2, Enum.Material.SmoothPlastic)
			addTo(torso, { Name = "NebulaCore", Shape = Enum.PartType.Ball, Color = c3, Material = Enum.Material.Neon, Size = Vector3.new(0.62, 0.62, 0.28) }, CFrame.new(0, 0.2, -torso.Size.Z * 0.54))
			if not hasExternalBack then
				local hub = fxPart("CosmicRingHub", Vector3.new(0.2, 0.2, 0.2), model)
				local spinWeld = weldTo(hub, torso, CFrame.new(0, 0.15, torso.Size.Z * 0.5 + 0.55))
				spinWeld:SetAttribute("SpinSpeed", 1.8)
				spinWeld:SetAttribute("BaseC0", CFrame.new(0, 0.15, torso.Size.Z * 0.5 + 0.55))
				spinWeld:SetAttribute("SpinAxis", "Z")
				CollectionService:AddTag(spinWeld, "AuraSpin")
				local segs = 14
				local r = 1.9
				for i = 1, segs do
					local a = (i / segs) * math.pi * 2
					local seg = decoPart({
						Name = "DimRing_" .. i,
						Color = (i % 2 == 0) and c2 or c3,
						Material = Enum.Material.Neon,
						Size = Vector3.new(0.14, 0.14, r * 2 * math.pi / segs * 1.1),
					}, model)
					weldTo(seg, hub, CFrame.Angles(0, 0, a) * CFrame.new(r, 0, 0) * CFrame.Angles(0, math.rad(90), 0))
				end
				for i = 1, 4 do
					local a = (i / 4) * math.pi * 2
					local shard = decoPart({
						Name = "CrystalShard_" .. i,
						ClassName = "WedgePart",
						Color = (i % 2 == 0) and c3 or c2,
						Material = Enum.Material.Neon,
						Size = Vector3.new(0.24, 0.68, 0.24),
					}, model)
					weldTo(shard, hub, CFrame.Angles(0, 0, a) * CFrame.new(r + 0.45, 0, 0))
				end
			end
		end
		bracers(c1, c2, Enum.Material.SmoothPlastic)
	end

	return model
end

CosmeticBuilder.BuildOutfit = CosmeticBuilder.BuildSkin

------------------------------------------------------------------------
-- WIRE (client-side animated beam)
------------------------------------------------------------------------
local function hueShift(colors: { Color3 }, t: number): ColorSequence
	local shifted = {}
	for i, c in ipairs(colors) do
		local h, sat, v = c:ToHSV()
		shifted[i] = Color3.fromHSV((h + t + i * 0.08) % 1, sat, v)
	end
	return colorSeq(shifted)
end

function CosmeticBuilder.CreateWire(def: any, att0: Attachment, att1: Attachment, parent: Instance)
	local style = def.Style
	local folder = new("Folder", { Name = "Wire_" .. def.Id }, parent)
	local silverWhite = Color3.fromRGB(234, 240, 250)
	local baseWidth = math.clamp((style.Width or 0.36) * 0.24, 0.07, 0.14)
	local wireColors: { Color3 } = {}
	if def.Id == "wire_classic_rope" then
		wireColors = { Color3.fromRGB(224, 232, 244), Color3.fromRGB(248, 250, 255) }
	else
		for i, c in ipairs(def.Colors) do
			wireColors[i] = c:Lerp(silverWhite, 0.55)
		end
	end
	local seq = colorSeq(wireColors)
	local beams = {}

	local main = new("Beam", {
		Name = "Main",
		Attachment0 = att0,
		Attachment1 = att1,
		Color = seq,
		Width0 = baseWidth,
		Width1 = baseWidth,
		LightEmission = 0.45,
		LightInfluence = 0.55,
		FaceCamera = true,
		Segments = 4,
		CurveSize0 = 0,
		CurveSize1 = 0,
		Transparency = NumberSequence.new(0.06),
	}, folder)
	table.insert(beams, main)

	local glow = new("Beam", {
		Name = "Glow",
		Attachment0 = att0,
		Attachment1 = att1,
		Color = seq,
		Width0 = baseWidth * 1.9,
		Width1 = baseWidth * 1.9,
		LightEmission = 0.65,
		LightInfluence = 0.35,
		FaceCamera = true,
		Segments = 4,
		CurveSize0 = 0,
		CurveSize1 = 0,
		Transparency = NumberSequence.new(0.86),
		ZOffset = -1,
	}, folder)

	if style.Double or style.Emission >= 1 then
		new("Beam", {
			Name = "Core",
			Attachment0 = att0,
			Attachment1 = att1,
			Color = ColorSequence.new(Color3.new(1, 1, 1)),
			Width0 = baseWidth * 0.42,
			Width1 = baseWidth * 0.42,
			LightEmission = 0.85,
			LightInfluence = 0.15,
			FaceCamera = true,
			Segments = 4,
			CurveSize0 = 0,
			CurveSize1 = 0,
			Transparency = NumberSequence.new(0.25),
			ZOffset = 1,
		}, folder)
	end

	local bolts = {}
	if style.Lightning then
		for i = 1, 3 do
			bolts[i] = new("Beam", {
				Name = "Bolt" .. i,
				Attachment0 = att0,
				Attachment1 = att1,
				Color = seq,
				Width0 = baseWidth * 0.6,
				Width1 = baseWidth * 0.35,
				LightEmission = 0.8,
				LightInfluence = 0.2,
				FaceCamera = true,
				Segments = 10,
				Transparency = NumberSequence.new(0.35),
			}, folder)
		end
	end

	-- particle carriers along the rope
	local carriers = {}
	if style.Particles then
		for i = 1, 4 do
			local a = new("Attachment", { Name = "WireFx" .. i }, workspace.Terrain)
			CosmeticBuilder.Emitter(style.Particles, style.ParticleColor or def.Colors[1], a, {
				Rate = (style.Particles == "fire") and 30 or 16,
				Speed = NumberRange.new(0.5, 2),
			})
			carriers[i] = a
		end
	end

	-- 3D 와이어 갈고리 모델 (외부 .glb HookTemplates 우선 로드, 미등록 시 시안 기반 절차적 3D 모델)
	local hookKind = (style and style.HookKind) or "IronClaw"
	local hookModel, hookAccent = CosmeticBuilder.BuildHookModel(hookKind, def.Colors, folder)
	local hookBaseColors: { [BasePart]: Color3 } = {}
	for _, hp in ipairs(hookAccent) do
		hookBaseColors[hp] = hp.Color
	end

	-- hook flash at the anchor
	local flashAtt = new("Attachment", { Name = "HookFlash" }, workspace.Terrain)
	local flash = CosmeticBuilder.Emitter("sparkle", silverWhite, flashAtt, {
		Rate = 0,
		Size = numSeq({ { 0, 1.0 }, { 1, 0 } }),
		Lifetime = NumberRange.new(0.2, 0.32),
		Speed = NumberRange.new(5, 10),
	})

	local handle = {}
	local t = 0
	local boltTimer = 0
	local flashed = false
	local tensionCharge = 0
	local tensionSweet = false

	function handle.SetTension(charge: number, inSweetSpot: boolean)
		tensionCharge = math.clamp(charge, 0, 1)
		tensionSweet = inSweetSpot
	end

	function handle.Update(dt: number)
		t += dt
		local p0, p1 = att0.WorldPosition, att1.WorldPosition
		if (p1 - p0).Magnitude > 0.2 then
			local aimCF = CFrame.lookAt(p1, p1 + (p1 - p0))
			hookModel:PivotTo(aimCF)
			for _, hp in ipairs(hookAccent) do
				local baseCol = hookBaseColors[hp]
				hp.Color = tensionSweet and Color3.fromRGB(255, 248, 200) or (baseCol or silverWhite)
			end
		end
		local widthMult = 1 + tensionCharge * 0.18 + (tensionSweet and 0.12 or 0)
		main.Width0 = baseWidth * widthMult
		main.Width1 = baseWidth * widthMult
		main.LightEmission = math.clamp(0.42 + tensionCharge * 0.22 + (tensionSweet and 0.18 or 0), 0, 0.85)

		if glow then
			glow.Width0 = baseWidth * (1.8 + tensionCharge * 0.6)
			glow.Width1 = baseWidth * (1.8 + tensionCharge * 0.6)
			glow.Transparency = NumberSequence.new(tensionSweet and 0.72 or 0.86)
		end

		if style.Rainbow then
			local cs = hueShift(wireColors, t * (0.35 + tensionCharge * 0.5))
			main.Color = cs
			if glow then
				glow.Color = cs
			end
		elseif tensionSweet then
			local hot = ColorSequence.new(Color3.fromRGB(255, 252, 230), Color3.new(1, 1, 1))
			main.Color = hot
			if glow then
				glow.Color = hot
			end
		else
			main.Color = seq
			if glow then
				glow.Color = seq
			end
		end
		if #bolts > 0 then
			boltTimer -= dt
			if boltTimer <= 0 then
				boltTimer = 0.045
				local len = (p1 - p0).Magnitude
				for _, b in ipairs(bolts) do
					b.CurveSize0 = (math.random() - 0.5) * len * 0.35
					b.CurveSize1 = (math.random() - 0.5) * len * 0.35
					b.Transparency = NumberSequence.new(math.random() * 0.5)
				end
			end
		end
		for i, a in ipairs(carriers) do
			local alpha = ((i - 1) / #carriers + t * (0.9 + tensionCharge * 1.1)) % 1
			a.WorldPosition = p0:Lerp(p1, alpha)
		end
		if not flashed and att1.Parent then
			flashAtt.WorldPosition = p1
		end
	end

	function handle.Flash()
		flashed = true
		flashAtt.WorldPosition = att1.WorldPosition
		flash:Emit(24)
	end

	function handle.Destroy()
		for _, a in ipairs(carriers) do
			a:Destroy()
		end
		task.delay(0.5, function()
			flashAtt:Destroy()
		end)
		folder:Destroy()
	end

	handle.Folder = folder
	return handle
end

------------------------------------------------------------------------
-- 3D 와이어 갈고리 모델 생성기 (HookTemplates 외부 .glb 교체 지원)
------------------------------------------------------------------------
function CosmeticBuilder.BuildHookModel(hookKind: string, colors: { Color3 }?, parent: Instance): (Model, { BasePart })
	local accents: { BasePart } = {}
	local c1 = (colors and colors[1]) or Color3.fromRGB(198, 154, 98)
	local c2 = (colors and colors[2]) or c1

	-- 1·2순위: ReplicatedStorage/Assets/Hooks 또는 AssetConfig.Hooks (기존 HookTemplates 호환)
	local tpl = AssetLoader.Resolve("Hooks", { hookKind, "Default" }, { LegacyFolder = "HookTemplates" })
	if tpl and (tpl:IsA("Model") or tpl:IsA("BasePart")) then
		local clone = AssetLoader.WrapAsModel(tpl, "Hook_" .. hookKind)
		clone.Name = "Hook_" .. hookKind
		for _, d in ipairs(clone:GetDescendants()) do
			if d:IsA("BasePart") then
				d.Anchored = true
				d.CanCollide = false
				d.CanQuery = false
				d.CanTouch = false
				d.CastShadow = false
			end
		end
		clone.Parent = parent
		return clone, accents
	elseif tpl then
		tpl:Destroy()
	end

	local m = new("Model", { Name = "Hook_" .. hookKind }, parent)
	local function hp(props: { [string]: any }, isAccent: boolean?): BasePart
		local p = new(props.ClassName or "Part", nil, nil)
		props.ClassName = nil
		p.Anchored = true
		p.CanCollide = false
		p.CanQuery = false
		p.CanTouch = false
		p.CastShadow = false
		p.TopSurface = Enum.SurfaceType.Smooth
		p.BottomSurface = Enum.SurfaceType.Smooth
		for k, v in pairs(props) do
			p[k] = v
		end
		p.Parent = m
		if isAccent then
			table.insert(accents, p)
		end
		return p
	end

	local hub = hp({ Name = "HookHub", Size = Vector3.new(0.2, 0.2, 0.2), Transparency = 1, CFrame = CFrame.new() })
	m.PrimaryPart = hub

	if hookKind == "LightningKunai" then
		-- 푸른 뇌전 & 은색 쿠나이 갈고리 (image_2.png 중앙)
		local silver = Color3.fromRGB(218, 228, 244)
		hp({ Name = "RingHandle", Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.18, 0.72, 0.72), CFrame = CFrame.new(0, 0, 1.35) * CFrame.Angles(0, math.rad(90), 0), Color = silver, Material = Enum.Material.Metal })
		hp({ Name = "Grip", Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.85, 0.34, 0.34), CFrame = CFrame.new(0, 0, 0.78) * CFrame.Angles(0, math.rad(90), 0), Color = Color3.fromRGB(38, 48, 72), Material = Enum.Material.Fabric })
		hp({ Name = "BladeMain", ClassName = "WedgePart", Size = Vector3.new(0.2, 0.88, 1.75), CFrame = CFrame.new(0, 0, -0.45), Color = silver, Material = Enum.Material.Metal })
		hp({ Name = "BladeEdge", ClassName = "WedgePart", Size = Vector3.new(0.14, 0.88, 1.75), CFrame = CFrame.new(0, 0, -0.45) * CFrame.Angles(0, 0, math.rad(180)), Color = silver, Material = Enum.Material.Metal })
		hp({ Name = "CyanRune", Size = Vector3.new(0.24, 0.22, 1.1), CFrame = CFrame.new(0, 0, -0.35), Color = c1, Material = Enum.Material.Neon }, true)
		for _, sx in ipairs({ -1, 1 }) do
			hp({ Name = "SideBarb", ClassName = "WedgePart", Size = Vector3.new(0.18, 0.42, 0.88), CFrame = CFrame.new(sx * 0.46, 0, 0.15) * CFrame.Angles(0, math.rad(sx * 36), math.rad(sx * -90)), Color = c1, Material = Enum.Material.Neon }, true)
		end

	elseif hookKind == "DragonHead" then
		-- 붉은 화염 & 황금 용머리 갈고리 (image_2.png 오른쪽)
		local gold = Color3.fromRGB(244, 194, 62)
		local red = Color3.fromRGB(224, 34, 38)
		hp({ Name = "NeckCollar", Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.65, 0.85, 0.85), CFrame = CFrame.new(0, 0, 1.05) * CFrame.Angles(0, math.rad(90), 0), Color = red, Material = Enum.Material.Neon }, true)
		hp({ Name = "Skull", Size = Vector3.new(1.05, 0.85, 1.35), CFrame = CFrame.new(0, 0.08, 0.22), Color = gold, Material = Enum.Material.Metal })
		hp({ Name = "Snout", ClassName = "WedgePart", Size = Vector3.new(0.76, 0.55, 1.15), CFrame = CFrame.new(0, 0.18, -0.78), Color = gold, Material = Enum.Material.Metal })
		hp({ Name = "Jaw", Size = Vector3.new(0.7, 0.26, 1.05), CFrame = CFrame.new(0, -0.28, -0.45) * CFrame.Angles(math.rad(-14), 0, 0), Color = gold, Material = Enum.Material.Metal })
		hp({ Name = "FireMouth", Shape = Enum.PartType.Ball, Size = Vector3.new(0.5, 0.42, 0.8), CFrame = CFrame.new(0, -0.04, -0.58), Color = red, Material = Enum.Material.Neon }, true)
		for _, sx in ipairs({ -1, 1 }) do
			hp({ Name = "DragonEye", Shape = Enum.PartType.Ball, Size = Vector3.new(0.2, 0.2, 0.24), CFrame = CFrame.new(sx * 0.42, 0.26, -0.22), Color = red, Material = Enum.Material.Neon }, true)
			hp({ Name = "Horn", ClassName = "WedgePart", Size = Vector3.new(0.2, 0.92, 0.34), CFrame = CFrame.new(sx * 0.42, 0.68, 0.58) * CFrame.Angles(math.rad(-42), 0, math.rad(sx * -22)), Color = gold, Material = Enum.Material.Metal })
			hp({ Name = "FlameMane", ClassName = "WedgePart", Size = Vector3.new(0.18, 0.62, 0.52), CFrame = CFrame.new(sx * 0.58, 0.18, 0.72) * CFrame.Angles(math.rad(-20), math.rad(sx * 24), 0), Color = red, Material = Enum.Material.Neon }, true)
		end

	elseif hookKind == "CrystalClaw" then
		-- 건메탈·황금 3발 기계식 갈고리 + 무지개 프리즘 수정 촉 (image_6.png 오른쪽)
		local gun = Color3.fromRGB(48, 54, 66)
		local gold = Color3.fromRGB(238, 192, 68)
		hp({ Name = "ReelBody", Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.85, 0.96, 0.96), CFrame = CFrame.new(0, 0, 0.92) * CFrame.Angles(0, math.rad(90), 0), Color = gun, Material = Enum.Material.Metal })
		hp({ Name = "GoldBand", Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.26, 1.12, 1.12), CFrame = CFrame.new(0, 0, 0.48) * CFrame.Angles(0, math.rad(90), 0), Color = gold, Material = Enum.Material.Metal })
		hp({ Name = "PrismCore", ClassName = "WedgePart", Size = Vector3.new(0.46, 0.46, 1.55), CFrame = CFrame.new(0, 0.12, -0.52), Color = c1, Material = Enum.Material.Neon }, true)
		hp({ Name = "PrismBot", ClassName = "WedgePart", Size = Vector3.new(0.42, 0.42, 1.55), CFrame = CFrame.new(0, -0.12, -0.52) * CFrame.Angles(0, 0, math.rad(180)), Color = c2, Material = Enum.Material.Neon }, true)
		for i = 1, 3 do
			local a = (i / 3) * math.pi * 2 + math.rad(30)
			local rot = CFrame.Angles(0, 0, a)
			hp({ Name = "ClawArm_" .. i, Size = Vector3.new(0.18, 0.82, 0.24), CFrame = rot * CFrame.new(0, 0.62, 0.25) * CFrame.Angles(math.rad(-26), 0, 0), Color = gun, Material = Enum.Material.Metal })
			hp({ Name = "ClawTip_" .. i, ClassName = "WedgePart", Size = Vector3.new(0.16, 0.3, 0.82), CFrame = rot * CFrame.new(0, 0.92, -0.35) * CFrame.Angles(math.rad(18), 0, 0), Color = gold, Material = Enum.Material.Metal })
		end

	else
		-- IronClaw: 나무 손잡이 + 4날 어두운 쇠갈고리 (image_2.png 왼쪽)
		local iron = Color3.fromRGB(72, 78, 92)
		hp({ Name = "RopeCollar", Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.42, 0.62, 0.62), CFrame = CFrame.new(0, 0, 1.15) * CFrame.Angles(0, math.rad(90), 0), Color = c1, Material = Enum.Material.Fabric })
		hp({ Name = "WoodShaft", Shape = Enum.PartType.Cylinder, Size = Vector3.new(1.45, 0.36, 0.36), CFrame = CFrame.new(0, 0, 0.42) * CFrame.Angles(0, math.rad(90), 0), Color = Color3.fromRGB(112, 74, 44), Material = Enum.Material.Wood })
		hp({ Name = "IronCrown", Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.32, 0.7, 0.7), CFrame = CFrame.new(0, 0, -0.3) * CFrame.Angles(0, math.rad(90), 0), Color = iron, Material = Enum.Material.Metal })
		hp({ Name = "SpikeCenter", ClassName = "WedgePart", Size = Vector3.new(0.22, 0.22, 0.75), CFrame = CFrame.new(0, 0, -0.82), Color = iron, Material = Enum.Material.Metal })
		for i = 1, 4 do
			local a = (i / 4) * math.pi * 2
			local rot = CFrame.Angles(0, 0, a)
			hp({ Name = "Prong_" .. i, Size = Vector3.new(0.16, 0.68, 0.2), CFrame = rot * CFrame.new(0, 0.56, -0.22) * CFrame.Angles(math.rad(-20), 0, 0), Color = iron, Material = Enum.Material.Metal }, i == 1)
			hp({ Name = "ProngTip_" .. i, ClassName = "WedgePart", Size = Vector3.new(0.15, 0.24, 0.55), CFrame = rot * CFrame.new(0, 0.85, -0.52) * CFrame.Angles(math.rad(16), 0, 0), Color = Color3.fromRGB(118, 126, 142), Material = Enum.Material.Metal })
		end
	end

	return m, accents
end

------------------------------------------------------------------------
-- Apply everything equipped (server)
------------------------------------------------------------------------
function CosmeticBuilder.ClearCharacter(character: Model)
	for _, name in ipairs({ "CosmeticSkin", "CosmeticAura", "CosmeticOutfit" }) do
		local f = character:FindFirstChild(name)
		if f then
			f:Destroy()
		end
	end
	for _, child in ipairs(character:GetChildren()) do
		if child:IsA("Accessory") and child:GetAttribute("CosmeticSkinAsset") == true then
			child:Destroy()
		end
	end
	local root = character:FindFirstChild("HumanoidRootPart")
	if root then
		for _, child in ipairs(root:GetChildren()) do
			if child.Name == "CosmeticTrail" or child:GetAttribute("CosmeticTrail") then
				child:Destroy()
			end
		end
	end
end

return CosmeticBuilder
