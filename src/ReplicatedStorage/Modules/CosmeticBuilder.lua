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

	if kind == "Spark" then
		bodyEmitter("spark", c1, { Rate = 26, Speed = NumberRange.new(3, 6) })
		bodyEmitter("sparkle", c2, { Rate = 12 })
		groundRing(character, root, folder, c1, 2.6)
		light(c1, 1.4, 10, true)
	elseif kind == "Sakura" then
		bodyEmitter("petal", c1, { Rate = 22, ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume })
		bodyEmitter("sparkle", c2, { Rate = 8 })
		orbitPair(core, folder, { Radius = 2.8, Speed = 2.4, Phase = 0, Height = 0, Tilt = 18, Bob = 1.2 }, { c1, c2 }, 0.5)
		groundRing(character, root, folder, c2, 3)
		light(c2, 1.2, 12)
	elseif kind == "Inferno" then
		bodyEmitter("fire", colors[2] or c1, {
			Rate = 60,
			Speed = NumberRange.new(3, 6),
			Size = numSeq({ { 0, 0.9 }, { 0.5, 1.4 }, { 1, 0 } }),
			ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume,
		})
		bodyEmitter("spark", c1, { Rate = 20, Acceleration = Vector3.new(0, 12, 0), Speed = NumberRange.new(2, 6) })
		bodyEmitter("void", colors[3] or c2, {
			Texture = TEX.Smoke,
			Rate = 8,
			LightEmission = 0,
			Color = ColorSequence.new(Color3.fromRGB(40, 20, 20)),
			Transparency = numSeq({ { 0, 0.6 }, { 1, 1 } }),
		})
		groundRing(character, root, folder, c2, 3)
		light(colors[2] or c1, 2.2, 14, true)
	elseif kind == "Thunder" then
		bodyEmitter("spark", c2, { Rate = 45, Speed = NumberRange.new(8, 16), Size = numSeq({ { 0, 0.4 }, { 1, 0 } }) })
		bodyEmitter("sparkle", c1, {
			Rate = 6,
			Size = numSeq({ { 0, 2.2 }, { 1, 0 } }),
			Squash = numSeq({ { 0, -2.5 }, { 1, -2.5 } }),
			Lifetime = NumberRange.new(0.06, 0.12),
			LightEmission = 1,
		})
		orbitPair(core, folder, { Radius = 2.5, Speed = 6, Phase = 0, Height = 0.5, Tilt = 30, Bob = 0.6 }, { c1, c2 }, 0.35)
		orbitPair(core, folder, { Radius = 2.5, Speed = -5, Phase = math.pi, Height = -0.5, Tilt = -30, Bob = 0.6 }, { c1, colors[3] or c2 }, 0.35)
		groundRing(character, root, folder, c2, 3.2)
		light(c2, 3, 16, true)
	elseif kind == "Halo" then
		local s = head.Size.Y
		local halo = new("Model", { Name = "Halo" }, folder)
		local hub = fxPart("HaloHub", Vector3.new(0.2, 0.2, 0.2), halo)
		local weld = weldTo(hub, head, CFrame.new(0, s * 0.95, 0))
		CollectionService:AddTag(weld, "AuraSpin")
		weld:SetAttribute("SpinSpeed", 1.4)
		weld:SetAttribute("BaseC0", CFrame.new(0, s * 0.95, 0))
		local segments = 18
		local radius = s * 0.62
		for i = 1, segments do
			local a = (i / segments) * math.pi * 2
			local seg = decoPart({
				Name = "Seg",
				Material = Enum.Material.Neon,
				Color = c2,
				Size = Vector3.new(0.12, 0.09, radius * 2 * math.pi / segments * 1.1),
			}, halo)
			local off = CFrame.Angles(0, a, 0) * CFrame.new(radius, 0, 0)
			weldTo(seg, hub, off)
		end
		new("PointLight", { Color = c2, Brightness = 2, Range = 8 }, hub)
		CosmeticBuilder.Emitter("sparkle", c2, hub, {
			Rate = 20,
			Speed = NumberRange.new(0.5, 1),
			EmissionDirection = Enum.NormalId.Bottom,
			Acceleration = Vector3.new(0, -3, 0),
		})
		bodyEmitter("sparkle", c1, { Rate = 16, Speed = NumberRange.new(1, 2) })
		orbitPair(core, folder, { Radius = 2.2, Speed = 1.8, Phase = 0, Height = 1, Tilt = 0, Bob = 1.5 }, { c1, c2 }, 0.25)
		groundRing(character, root, folder, c2, 3)
		light(c2, 1.8, 14)
	elseif kind == "Celestial" then
		local c3 = colors[3] or c1
		orbitPair(core, folder, { Radius = 3.2, Speed = 3, Phase = 0, Height = 0, Tilt = 25, Bob = 1.6 }, { c1, c2 }, 0.6)
		orbitPair(core, folder, { Radius = 3.2, Speed = 3, Phase = math.pi * 2 / 3, Height = 0, Tilt = -25, Bob = 1.6 }, { c2, c3 }, 0.6)
		orbitPair(core, folder, { Radius = 3.2, Speed = 3, Phase = math.pi * 4 / 3, Height = 0, Tilt = 0, Bob = 2 }, { c3, c1 }, 0.6)
		bodyEmitter("star", Color3.new(1, 1, 1), { Rate = 28, ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume })
		bodyEmitter("sparkle", c2, { Rate = 20, Speed = NumberRange.new(2, 4) })
		bodyEmitter("void", c2, {
			Rate = 10,
			LightEmission = 1,
			Color = colorSeq({ c1, c2, c3 }),
			Transparency = numSeq({ { 0, 0.7 }, { 1, 1 } }),
		})
		groundRing(character, root, folder, c1, 3.6)
		local l = light(c2, 2.5, 18, true)
		CollectionService:AddTag(l, "AuraRainbow")
	end

	return folder
end

------------------------------------------------------------------------
-- OUTFIT (hoods / masks)
------------------------------------------------------------------------
function CosmeticBuilder.BuildOutfit(def: any, character: Model): Instance?
	local head = character:FindFirstChild("Head") :: BasePart?
	if not head then
		return nil
	end
	local kind = def.Style.Kind
	local colors = def.Colors
	local c1, c2 = colors[1], colors[2] or colors[1]
	local s = math.min(head.Size.Y, head.Size.Z) * 1.0
	local w = head.Size.X
	local model = new("Model", { Name = "CosmeticOutfit" }, character)

	local function add(props: { [string]: any }, offset: CFrame)
		local p = decoPart(props, model)
		local weld = new("WeldConstraint", nil, p)
		p.CFrame = head.CFrame * offset
		weld.Part0 = head
		weld.Part1 = p
		return p
	end

	local function band(color: Color3, y: number)
		add({
			Name = "Band",
			Shape = Enum.PartType.Cylinder,
			Color = color,
			Material = Enum.Material.Fabric,
			Size = Vector3.new(0.22 * s, s * 1.12, s * 1.12),
		}, CFrame.new(0, y, 0) * CFrame.Angles(0, 0, math.rad(90)))
		for i, side in ipairs({ -1, 1 }) do
			add({
				Name = "Tail" .. i,
				Color = color,
				Material = Enum.Material.Fabric,
				Size = Vector3.new(0.08 * s, 0.18 * s, 0.85 * s),
			}, CFrame.new(side * 0.12 * s, y - 0.1 * s, 0.85 * s) * CFrame.Angles(math.rad(-25), math.rad(side * 12), 0))
		end
	end

	local function hood(color: Color3, material: Enum.Material)
		add({ Name = "HoodTop", Color = color, Material = material, Size = Vector3.new(w * 1.14, 0.42 * s, s * 1.16) }, CFrame.new(0, 0.42 * s, 0.02 * s))
		add({ Name = "HoodBack", Color = color, Material = material, Size = Vector3.new(w * 1.14, s * 1.05, 0.3 * s) }, CFrame.new(0, 0.05 * s, 0.48 * s))
		add({ Name = "HoodSideL", Color = color, Material = material, Size = Vector3.new(0.14 * s, s * 0.9, s * 1.0) }, CFrame.new(-w * 0.53, 0.05 * s, 0.05 * s))
		add({ Name = "HoodSideR", Color = color, Material = material, Size = Vector3.new(0.14 * s, s * 0.9, s * 1.0) }, CFrame.new(w * 0.53, 0.05 * s, 0.05 * s))
		add({ Name = "Cape", Color = color, Material = material, Size = Vector3.new(w * 0.9, s * 0.8, 0.12 * s) }, CFrame.new(0, -0.7 * s, 0.6 * s) * CFrame.Angles(math.rad(12), 0, 0))
	end

	if kind == "Headband" then
		band(c1, 0.2 * s)
	elseif kind == "Ninja" then
		hood(c1, Enum.Material.Fabric)
		add({ Name = "Mask", Color = c1, Material = Enum.Material.Fabric, Size = Vector3.new(w * 1.08, 0.42 * s, 0.22 * s) }, CFrame.new(0, -0.27 * s, -0.5 * s))
		band(c2, 0.22 * s)
	elseif kind == "Fox" then
		add({ Name = "MaskPlate", Color = c1, Material = Enum.Material.SmoothPlastic, Size = Vector3.new(w * 0.98, s * 0.98, 0.12 * s) }, CFrame.new(0, 0, -0.56 * s))
		add({ Name = "Snout", ClassName = "WedgePart", Color = c1, Material = Enum.Material.SmoothPlastic, Size = Vector3.new(w * 0.32, 0.3 * s, 0.32 * s) }, CFrame.new(0, -0.12 * s, -0.72 * s) * CFrame.Angles(0, math.rad(180), 0))
		for _, side in ipairs({ -1, 1 }) do
			add({ Name = "Eye", Color = c2, Material = Enum.Material.Neon, Size = Vector3.new(0.3 * s, 0.07 * s, 0.05 * s) }, CFrame.new(side * 0.22 * s, 0.12 * s, -0.63 * s) * CFrame.Angles(0, 0, math.rad(side * -18)))
			add({ Name = "Cheek", Color = c2, Material = Enum.Material.Neon, Size = Vector3.new(0.05 * s, 0.22 * s, 0.05 * s) }, CFrame.new(side * 0.32 * s, -0.12 * s, -0.63 * s) * CFrame.Angles(0, 0, math.rad(side * 25)))
			add({ Name = "Ear", ClassName = "WedgePart", Color = c1, Material = Enum.Material.SmoothPlastic, Size = Vector3.new(0.12 * s, 0.55 * s, 0.4 * s) }, CFrame.new(side * 0.33 * s, 0.72 * s, 0) * CFrame.Angles(0, 0, math.rad(side * -12)))
			add({ Name = "EarInner", ClassName = "WedgePart", Color = c2, Material = Enum.Material.Neon, Size = Vector3.new(0.13 * s, 0.35 * s, 0.22 * s) }, CFrame.new(side * 0.33 * s, 0.64 * s, -0.05 * s) * CFrame.Angles(0, 0, math.rad(side * -12)))
		end
		add({ Name = "Mark", Color = c2, Material = Enum.Material.Neon, Size = Vector3.new(0.06 * s, 0.2 * s, 0.05 * s) }, CFrame.new(0, 0.33 * s, -0.63 * s))
		local emitPart = add({ Name = "FoxFire", Transparency = 1, Size = Vector3.new(0.2, 0.2, 0.2) }, CFrame.new(0, 0.9 * s, 0))
		CosmeticBuilder.Emitter("fire", Color3.fromRGB(120, 200, 255), emitPart, { Rate = 12, Size = numSeq({ { 0, 0.3 }, { 1, 0 } }) })
	elseif kind == "Cyber" then
		hood(c1, Enum.Material.Fabric)
		local visor = add({ Name = "Visor", Color = c2, Material = Enum.Material.Neon, Size = Vector3.new(w * 1.06, 0.16 * s, 0.08 * s) }, CFrame.new(0, 0.1 * s, -0.56 * s))
		new("PointLight", { Color = c2, Brightness = 2, Range = 7 }, visor)
		add({ Name = "MaskLow", Color = Color3.fromRGB(20, 20, 28), Material = Enum.Material.Metal, Size = Vector3.new(w * 1.04, 0.34 * s, 0.16 * s) }, CFrame.new(0, -0.3 * s, -0.52 * s))
		for _, side in ipairs({ -1, 1 }) do
			add({ Name = "Stripe", Color = colors[3] or c2, Material = Enum.Material.Neon, Size = Vector3.new(0.05 * s, 0.7 * s, 0.05 * s) }, CFrame.new(side * w * 0.61, 0.05 * s, -0.1 * s))
			add({ Name = "Vent", Color = c2, Material = Enum.Material.Neon, Size = Vector3.new(0.18 * s, 0.04 * s, 0.05 * s) }, CFrame.new(side * 0.2 * s, -0.28 * s, -0.61 * s))
		end
		add({ Name = "Antenna", Color = Color3.fromRGB(60, 60, 70), Material = Enum.Material.Metal, Size = Vector3.new(0.05 * s, 0.6 * s, 0.05 * s) }, CFrame.new(w * 0.4, 0.85 * s, 0.2 * s) * CFrame.Angles(0, 0, math.rad(-15)))
		add({ Name = "AntennaTip", Shape = Enum.PartType.Ball, Color = colors[3] or c2, Material = Enum.Material.Neon, Size = Vector3.new(0.12 * s, 0.12 * s, 0.12 * s) }, CFrame.new(w * 0.48, 1.14 * s, 0.2 * s))
	elseif kind == "Oni" then
		local gold = colors[3] or c1
		for _, side in ipairs({ -1, 1 }) do
			add({ Name = "HornBase", Color = c2, Material = Enum.Material.SmoothPlastic, Size = Vector3.new(0.22 * s, 0.3 * s, 0.22 * s) }, CFrame.new(side * 0.32 * s, 0.6 * s, -0.05 * s) * CFrame.Angles(0, 0, math.rad(side * -20)))
			add({ Name = "Horn", ClassName = "WedgePart", Color = c1, Material = Enum.Material.Neon, Size = Vector3.new(0.16 * s, 0.7 * s, 0.22 * s) }, CFrame.new(side * 0.45 * s, 0.98 * s, -0.05 * s) * CFrame.Angles(0, math.rad(90 + side * 90), math.rad(side * -24)))
			add({ Name = "Eye", Color = c1, Material = Enum.Material.Neon, Size = Vector3.new(0.24 * s, 0.06 * s, 0.05 * s) }, CFrame.new(side * 0.2 * s, 0.1 * s, -0.62 * s) * CFrame.Angles(0, 0, math.rad(side * 15)))
		end
		add({ Name = "Jaw", Color = c2, Material = Enum.Material.Metal, Size = Vector3.new(w * 1.06, 0.36 * s, 0.16 * s) }, CFrame.new(0, -0.3 * s, -0.54 * s))
		for i = -2, 2 do
			add({ Name = "Fang", ClassName = "WedgePart", Color = Color3.fromRGB(255, 250, 230), Material = Enum.Material.SmoothPlastic, Size = Vector3.new(0.08 * s, 0.14 * s, 0.06 * s) }, CFrame.new(i * 0.14 * s, -0.2 * s, -0.63 * s) * CFrame.Angles(math.rad(180), 0, 0))
		end
		-- floating golden crown ring
		local crownY = 0.78 * s
		for i = 1, 10 do
			local a = (i / 10) * math.pi * 2
			add({ Name = "Crown", Color = gold, Material = Enum.Material.Neon, Size = Vector3.new(0.08 * s, (i % 2 == 0) and 0.32 * s or 0.18 * s, 0.26 * s) }, CFrame.new(0, crownY, 0) * CFrame.Angles(0, a, 0) * CFrame.new(0.62 * s, 0, 0))
		end
		local core = add({ Name = "OniCore", Transparency = 1, Size = Vector3.new(0.3, 0.3, 0.3) }, CFrame.new(0, 0.9 * s, 0))
		CosmeticBuilder.Emitter("fire", c1, core, { Rate = 24, Size = numSeq({ { 0, 0.4 }, { 1, 0 } }), Speed = NumberRange.new(1, 2) })
		CosmeticBuilder.Emitter("spark", gold, core, { Rate = 10 })
		local l = new("PointLight", { Color = c1, Brightness = 2.2, Range = 10 }, core)
		l:SetAttribute("BaseBrightness", 2.2)
		CollectionService:AddTag(l, "AuraFlicker")
	end

	return model
end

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
	local seq = colorSeq(def.Colors)
	local beams = {}

	local main = new("Beam", {
		Name = "Main",
		Attachment0 = att0,
		Attachment1 = att1,
		Color = seq,
		Width0 = style.Width,
		Width1 = style.Width,
		LightEmission = style.Emission,
		LightInfluence = 1 - style.Emission,
		FaceCamera = true,
		Segments = 16,
		Transparency = NumberSequence.new(0),
	}, folder)
	table.insert(beams, main)

	local glow = new("Beam", {
		Name = "Glow",
		Attachment0 = att0,
		Attachment1 = att1,
		Color = seq,
		Width0 = style.Width * 4,
		Width1 = style.Width * 4,
		LightEmission = 1,
		LightInfluence = 0,
		FaceCamera = true,
		Segments = 16,
		Transparency = NumberSequence.new(style.Glow and 0.78 or 0.94),
		ZOffset = -1,
	}, folder)

	if style.Double or style.Emission >= 1 then
		new("Beam", {
			Name = "Core",
			Attachment0 = att0,
			Attachment1 = att1,
			Color = ColorSequence.new(Color3.new(1, 1, 1)),
			Width0 = style.Width * 0.35,
			Width1 = style.Width * 0.35,
			LightEmission = 1,
			LightInfluence = 0,
			FaceCamera = true,
			Segments = 16,
			Transparency = NumberSequence.new(0.1),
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
				Width0 = style.Width * 0.5,
				Width1 = style.Width * 0.3,
				LightEmission = 1,
				LightInfluence = 0,
				FaceCamera = true,
				Segments = 10,
				Transparency = NumberSequence.new(0.2),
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

	-- Stylized 3D Gogunbuntu grapple/plunger tip flying at the end of the wire!
	local tipCup = new("Part", {
		Name = "GrappleCup",
		Shape = Enum.PartType.Ball,
		Size = Vector3.new(1.5, 1.5, 1.0),
		Color = Color3.fromRGB(224, 52, 48),
		Material = Enum.Material.SmoothPlastic,
		Anchored = true,
		CanCollide = false,
		CanQuery = false,
		CanTouch = false,
		CastShadow = false,
	}, folder)
	local tipCollar = new("Part", {
		Name = "GrappleCollar",
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(1.1, 0.75, 0.75),
		Color = Color3.fromRGB(255, 214, 92),
		Material = Enum.Material.Neon,
		Anchored = true,
		CanCollide = false,
		CanQuery = false,
		CanTouch = false,
		CastShadow = false,
	}, folder)

	-- hook flash at the anchor
	local flashAtt = new("Attachment", { Name = "HookFlash" }, workspace.Terrain)
	local flash = CosmeticBuilder.Emitter("sparkle", def.Colors[1], flashAtt, {
		Rate = 0,
		Size = numSeq({ { 0, 1.4 }, { 1, 0 } }),
		Lifetime = NumberRange.new(0.25, 0.4),
		Speed = NumberRange.new(6, 12),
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
			tipCup.CFrame = aimCF
			tipCollar.CFrame = aimCF * CFrame.new(0, 0, 0.65) * CFrame.Angles(0, math.rad(90), 0)
			tipCollar.Color = tensionSweet and Color3.fromRGB(255, 244, 150) or def.Colors[1]
		end
		local widthMult = 1 + tensionCharge * 0.65 + (tensionSweet and (0.28 + math.sin(t * 28) * 0.18) or 0)
		if style.Pulse then
			widthMult *= 1 + math.sin(t * 14) * 0.22
		end
		main.Width0 = style.Width * widthMult
		main.Width1 = style.Width * widthMult
		main.LightEmission = math.clamp((style.Emission or 0) + tensionCharge * 0.6 + (tensionSweet and 0.4 or 0), 0, 1)

		if glow then
			local baseAlpha = tensionSweet and 0.42 or (0.76 - tensionCharge * 0.22)
			glow.Width0 = style.Width * (4 + tensionCharge * 2.5)
			glow.Width1 = style.Width * (4 + tensionCharge * 2.5)
			glow.Transparency = NumberSequence.new(math.clamp(baseAlpha + math.sin(t * 22) * 0.08, 0.2, 0.88))
		end

		if style.Rainbow then
			local cs = hueShift(def.Colors, t * (0.35 + tensionCharge * 0.5))
			main.Color = cs
			if glow then
				glow.Color = cs
			end
		elseif tensionSweet then
			local hot = ColorSequence.new(Color3.fromRGB(255, 245, 160), def.Colors[1], Color3.fromRGB(130, 245, 255))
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
-- Apply everything equipped (server)
------------------------------------------------------------------------
function CosmeticBuilder.ClearCharacter(character: Model)
	for _, name in ipairs({ "CosmeticAura", "CosmeticOutfit" }) do
		local f = character:FindFirstChild(name)
		if f then
			f:Destroy()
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
