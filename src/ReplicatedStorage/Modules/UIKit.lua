--[[
	UIKit.lua  (ReplicatedStorage.Modules.UIKit)
	Tiny declarative UI toolkit used by every client UI script.
	Glossy "mobile-game" look: gradients, thick strokes, 3D lipped buttons,
	pop / shine / sunburst animations, number count-ups and auto scaling.
]]

local TweenService = game:GetService("TweenService")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local Debris = game:GetService("Debris")

local UIKit = {}

local C3 = Color3.fromRGB
UIKit.Palette = {
	Ink = C3(14, 11, 18), -- deep sumi ink / black lacquer
	Night = C3(24, 19, 30), -- dark lacquered wood
	Panel = C3(30, 23, 36), -- lacquer panel base
	PanelLight = C3(54, 41, 60), -- warm illuminated lacquer top
	Line = C3(186, 146, 78), -- antique brass trim
	Gold = C3(255, 214, 92), -- royal gold leaf
	GoldDeep = C3(204, 134, 24), -- burnished brass
	Red = C3(228, 56, 52), -- Dancheong vermilion
	RedDeep = C3(142, 22, 26), -- deep cinnabar lacquer
	Cyan = C3(76, 226, 196), -- celadon jade glow
	CyanDeep = C3(24, 138, 128), -- deep jade
	Purple = C3(188, 112, 255), -- royal twilight amethyst
	PurpleDeep = C3(104, 46, 178),
	Green = C3(106, 238, 152),
	GreenDeep = C3(26, 156, 92),
	White = C3(255, 252, 244), -- warm Hanji white
	Text = C3(255, 248, 234),
	TextDim = C3(212, 198, 182), -- warm parchment muted text
	Silver = C3(218, 224, 232),
	Bronze = C3(226, 146, 86),
}
local P = UIKit.Palette

UIKit.Fonts = {
	Title = Enum.Font.LuckiestGuy,
	Bold = Enum.Font.FredokaOne,
	Body = Enum.Font.GothamBold,
	Black = Enum.Font.GothamBlack,
}

------------------------------------------------------------------------
-- core creation
------------------------------------------------------------------------
function UIKit.Create(className: string, props: { [string]: any }?, children: { Instance }?): any
	local inst = Instance.new(className)
	local parent = nil
	if props then
		for k, v in pairs(props) do
			if k == "Parent" then
				parent = v
			else
				(inst :: any)[k] = v
			end
		end
	end
	if children then
		for _, c in ipairs(children) do
			c.Parent = inst
		end
	end
	if parent then
		inst.Parent = parent
	end
	return inst
end
local Create = UIKit.Create

function UIKit.Corner(parent: Instance, radius: number?)
	return Create("UICorner", { CornerRadius = UDim.new(0, radius or 14), Parent = parent })
end

function UIKit.Round(parent: Instance)
	return Create("UICorner", { CornerRadius = UDim.new(1, 0), Parent = parent })
end

function UIKit.Stroke(parent: Instance, color: Color3?, thickness: number?, transparency: number?, contextual: boolean?)
	return Create("UIStroke", {
		Color = color or P.Ink,
		Thickness = thickness or 3,
		Transparency = transparency or 0,
		ApplyStrokeMode = contextual and Enum.ApplyStrokeMode.Contextual or Enum.ApplyStrokeMode.Border,
		LineJoinMode = Enum.LineJoinMode.Round,
		Parent = parent,
	})
end

function UIKit.Gradient(parent: Instance, colors: { Color3 }, rotation: number?, transparency: NumberSequence?)
	local kps = {}
	if #colors == 1 then
		colors = { colors[1], colors[1] }
	end
	for i, c in ipairs(colors) do
		table.insert(kps, ColorSequenceKeypoint.new((i - 1) / (#colors - 1), c))
	end
	return Create("UIGradient", {
		Color = ColorSequence.new(kps),
		Rotation = rotation or 90,
		Transparency = transparency or NumberSequence.new(0),
		Parent = parent,
	})
end

function UIKit.Padding(parent: Instance, px: number, py: number?)
	return Create("UIPadding", {
		PaddingLeft = UDim.new(0, px),
		PaddingRight = UDim.new(0, px),
		PaddingTop = UDim.new(0, py or px),
		PaddingBottom = UDim.new(0, py or px),
		Parent = parent,
	})
end

function UIKit.List(parent: Instance, vertical: boolean, padding: number?, hAlign: Enum.HorizontalAlignment?, vAlign: Enum.VerticalAlignment?)
	return Create("UIListLayout", {
		FillDirection = vertical and Enum.FillDirection.Vertical or Enum.FillDirection.Horizontal,
		Padding = UDim.new(0, padding or 8),
		HorizontalAlignment = hAlign or Enum.HorizontalAlignment.Center,
		VerticalAlignment = vAlign or Enum.VerticalAlignment.Center,
		SortOrder = Enum.SortOrder.LayoutOrder,
		Parent = parent,
	})
end

------------------------------------------------------------------------
-- text
------------------------------------------------------------------------
function UIKit.Text(props: { [string]: any }): TextLabel
	local stroke = props.StrokeColor
	local strokeThickness = props.StrokeThickness
	local maxSize = props.MaxTextSize
	props.StrokeColor = nil
	props.StrokeThickness = nil
	props.MaxTextSize = nil
	local label = Create("TextLabel", {
		BackgroundTransparency = 1,
		Font = UIKit.Fonts.Bold,
		TextColor3 = P.Text,
		TextScaled = true,
		Text = "",
		Size = UDim2.fromScale(1, 1),
	})
	for k, v in pairs(props) do
		if k ~= "Parent" then
			label[k] = v
		end
	end
	if stroke ~= false then
		Create("UIStroke", {
			Color = stroke or P.Ink,
			Thickness = strokeThickness or 2.5,
			ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual,
			LineJoinMode = Enum.LineJoinMode.Round,
			Parent = label,
		})
	end
	if maxSize then
		Create("UITextSizeConstraint", { MaxTextSize = maxSize, Parent = label })
	end
	label.Parent = props.Parent
	return label
end

------------------------------------------------------------------------
-- panels
------------------------------------------------------------------------
function UIKit.Shadow(target: GuiObject, offset: number?, transparency: number?, radius: number?)
	local o = offset or 6
	local shadow = Create("Frame", {
		Name = "Shadow",
		BackgroundColor3 = Color3.new(0, 0, 0),
		BackgroundTransparency = transparency or 0.55,
		Size = target.Size,
		Position = target.Position + UDim2.fromOffset(0, o),
		AnchorPoint = target.AnchorPoint,
		ZIndex = math.max(target.ZIndex - 1, 0),
		LayoutOrder = target.LayoutOrder,
		Parent = target.Parent,
	})
	UIKit.Corner(shadow, radius or 18)
	target:GetPropertyChangedSignal("Position"):Connect(function()
		shadow.Position = target.Position + UDim2.fromOffset(0, o)
	end)
	target:GetPropertyChangedSignal("Size"):Connect(function()
		shadow.Size = target.Size
	end)
	target:GetPropertyChangedSignal("Visible"):Connect(function()
		shadow.Visible = target.Visible
	end)
	return shadow
end

-- Lacquered glossy panel: warm gradient fill, fine inlaid inner rim, dark outer stroke.
function UIKit.Panel(props: { [string]: any }): Frame
	local colors = props.Colors or { P.PanelLight, P.Panel }
	local radius = props.Radius or 18
	local strokeColor = props.StrokeColor or P.Ink
	local ornaments = props.Ornaments
	props.Colors = nil
	props.Radius = nil
	props.StrokeColor = nil
	props.Ornaments = nil
	local frame = Create("Frame", {
		BackgroundColor3 = Color3.new(1, 1, 1),
		BorderSizePixel = 0,
	})
	for k, v in pairs(props) do
		if k ~= "Parent" then
			frame[k] = v
		end
	end
	UIKit.Corner(frame, radius)
	UIKit.Gradient(frame, colors, 90)
	UIKit.Stroke(frame, strokeColor, 3.5)

	-- Subtle inlaid gold-leaf inner hairline frame
	local innerRim = Create("Frame", {
		Name = "InnerRim",
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(4, 4),
		Size = UDim2.new(1, -8, 1, -8),
		ZIndex = frame.ZIndex,
		Parent = frame,
	})
	UIKit.Corner(innerRim, math.max(radius - 4, 4))
	UIKit.Stroke(innerRim, P.Gold, 1.4, 0.65)

	-- Soft top lacquer gloss sheen
	local gloss = Create("Frame", {
		Name = "Gloss",
		BackgroundColor3 = Color3.fromRGB(255, 248, 230),
		BackgroundTransparency = 0.88,
		Size = UDim2.new(1, -12, 0.38, 0),
		Position = UDim2.fromOffset(6, 5),
		ZIndex = frame.ZIndex,
		Parent = frame,
	})
	UIKit.Corner(gloss, math.max(radius - 5, 4))
	UIKit.Gradient(gloss, { Color3.new(1, 1, 1), Color3.new(1, 1, 1) }, 90, NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.15),
		NumberSequenceKeypoint.new(1, 1),
	}))

	if ornaments then
		UIKit.OrnamentCorners(frame, type(ornaments) == "userdata" and ornaments or P.Gold, 14, frame.ZIndex + 2)
	end

	frame.Parent = props.Parent
	return frame
end

-- Traditional Korean inlaid golden L-bracket corner ornaments (단청 문살 코너)
function UIKit.OrnamentCorners(parent: Instance, color: Color3?, length: number?, zIndex: number?)
	local col = color or P.Gold
	local len = length or 14
	local thick = 2.5
	local pad = 7
	local z = zIndex or 2
	local corners = {
		{ ax = 0, ay = 0, px = pad, py = pad },
		{ ax = 1, ay = 0, px = -pad, py = pad },
		{ ax = 0, ay = 1, px = pad, py = -pad },
		{ ax = 1, ay = 1, px = -pad, py = -pad },
	}
	for _, c in ipairs(corners) do
		local h = Create("Frame", {
			BackgroundColor3 = col,
			BackgroundTransparency = 0.18,
			BorderSizePixel = 0,
			AnchorPoint = Vector2.new(c.ax, c.ay),
			Position = UDim2.new(c.ax, c.px, c.ay, c.py),
			Size = UDim2.fromOffset(len, thick),
			ZIndex = z,
			Parent = parent,
		})
		UIKit.Round(h)
		local v = Create("Frame", {
			BackgroundColor3 = col,
			BackgroundTransparency = 0.18,
			BorderSizePixel = 0,
			AnchorPoint = Vector2.new(c.ax, c.ay),
			Position = UDim2.new(c.ax, c.px, c.ay, c.py),
			Size = UDim2.fromOffset(thick, len),
			ZIndex = z,
			Parent = parent,
		})
		UIKit.Round(v)
	end
end

-- Stylized Hanok upturned Giwa roof-eave crest crowning plaques & headers (처마 장식)
function UIKit.EaveCrest(parent: Instance, roofColor: Color3?, accentColor: Color3?, zIndex: number?)
	local rCol = roofColor or C3(42, 46, 58)
	local gCol = accentColor or P.Gold
	local z = zIndex or 4

	-- Central ridge bar
	local ridge = Create("Frame", {
		Name = "HanokRidge",
		BackgroundColor3 = rCol,
		BorderSizePixel = 0,
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 0, 2),
		Size = UDim2.new(0.86, 0, 0, 8),
		ZIndex = z,
		Parent = parent,
	})
	UIKit.Corner(ridge, 4)
	UIKit.Stroke(ridge, P.Ink, 2)

	-- Bright white-gold Mangwa highlight along top of ridge
	local highlight = Create("Frame", {
		BackgroundColor3 = gCol,
		BorderSizePixel = 0,
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 1),
		Size = UDim2.new(0.92, 0, 0, 2),
		ZIndex = z + 1,
		Parent = ridge,
	})
	UIKit.Round(highlight)

	-- Left & right upturned Hanok eave wings!
	for _, side in ipairs({ -1, 1 }) do
		local wing = Create("Frame", {
			Name = side < 0 and "EaveL" or "EaveR",
			BackgroundColor3 = rCol,
			BorderSizePixel = 0,
			AnchorPoint = Vector2.new(side < 0 and 1 or 0, 0.5),
			Position = UDim2.new(side < 0 and 0.08 or 0.92, 0, 0, -2),
			Size = UDim2.fromOffset(28, 7),
			Rotation = side * -22,
			ZIndex = z,
			Parent = parent,
		})
		UIKit.Corner(wing, 3)
		UIKit.Stroke(wing, P.Ink, 2)
		-- Upturned gold Mangwa tip jewel
		local tip = Create("Frame", {
			BackgroundColor3 = gCol,
			BorderSizePixel = 0,
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(side < 0 and 0.08 or 0.92, 0.5),
			Size = UDim2.fromOffset(7, 7),
			Rotation = 45,
			ZIndex = z + 1,
			Parent = wing,
		})
		UIKit.Stroke(tip, P.Ink, 1.5)
	end

	return ridge
end

------------------------------------------------------------------------
-- animation helpers
------------------------------------------------------------------------
function UIKit.Tween(inst: Instance, time: number, goal: { [string]: any }, style: Enum.EasingStyle?, direction: Enum.EasingDirection?, repeatCount: number?, reverses: boolean?, delayTime: number?)
	local tween = TweenService:Create(
		inst,
		TweenInfo.new(time, style or Enum.EasingStyle.Quad, direction or Enum.EasingDirection.Out, repeatCount or 0, reverses or false, delayTime or 0),
		goal
	)
	tween:Play()
	return tween
end

function UIKit.GetScale(gui: Instance): UIScale
	local s = gui:FindFirstChild("PopScale")
	if not s then
		s = Create("UIScale", { Name = "PopScale", Parent = gui })
	end
	return s :: UIScale
end

function UIKit.Pop(gui: Instance, from: number?, to: number?, time: number?)
	local s = UIKit.GetScale(gui)
	s.Scale = from or 0.6
	return UIKit.Tween(s, time or 0.35, { Scale = to or 1 }, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
end

function UIKit.Punch(gui: Instance, amount: number?)
	local s = UIKit.GetScale(gui)
	s.Scale = 1 + (amount or 0.18)
	return UIKit.Tween(s, 0.25, { Scale = 1 }, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
end

-- Diagonal shine sweeping across a GuiObject forever.
function UIKit.Shine(gui: GuiObject, period: number?, intensity: number?)
	local holder = Create("Frame", {
		Name = "Shine",
		BackgroundTransparency = 1,
		Size = UDim2.fromScale(1, 1),
		ClipsDescendants = true,
		ZIndex = gui.ZIndex + 2,
		Parent = gui,
	})
	local corner = gui:FindFirstChildOfClass("UICorner")
	if corner then
		corner:Clone().Parent = holder
	end
	local sheet = Create("Frame", {
		BackgroundColor3 = Color3.new(1, 1, 1),
		BackgroundTransparency = 0,
		Size = UDim2.fromScale(1, 1),
		ZIndex = gui.ZIndex + 2,
		Parent = holder,
	})
	if corner then
		corner:Clone().Parent = sheet
	end
	local a = 1 - (intensity or 0.55)
	local grad = Create("UIGradient", {
		Rotation = 25,
		Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1),
			NumberSequenceKeypoint.new(0.42, 1),
			NumberSequenceKeypoint.new(0.5, a),
			NumberSequenceKeypoint.new(0.58, 1),
			NumberSequenceKeypoint.new(1, 1),
		}),
		Offset = Vector2.new(-1, 0),
		Parent = sheet,
	})
	task.spawn(function()
		while holder.Parent do
			grad.Offset = Vector2.new(-1, 0)
			local tw = UIKit.Tween(grad, 0.8, { Offset = Vector2.new(1, 0) }, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut)
			tw.Completed:Wait()
			task.wait(period or 2.2)
		end
	end)
	return holder
end

-- Rotates a GuiObject continuously (for sunbursts / spinners).
function UIKit.Spin(gui: GuiObject, degPerSecond: number)
	local conn
	conn = RunService.RenderStepped:Connect(function(dt)
		if not gui.Parent then
			conn:Disconnect()
			return
		end
		gui.Rotation = (gui.Rotation + degPerSecond * dt) % 360
	end)
	return conn
end

-- Sunburst rays (used behind rewards / gacha reveals).
function UIKit.Rays(parent: Instance, color: Color3, count: number?, size: number?, zIndex: number?)
	local n = count or 12
	local holder = Create("Frame", {
		Name = "Rays",
		BackgroundTransparency = 1,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(size or 600, size or 600),
		ZIndex = zIndex or 1,
		Parent = parent,
	})
	for i = 1, n do
		local ray = Create("Frame", {
			BackgroundColor3 = color,
			BorderSizePixel = 0,
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.new(0.09, 0, 1, 0),
			Rotation = (i / n) * 180,
			ZIndex = zIndex or 1,
			Parent = holder,
		})
		Create("UIGradient", {
			Rotation = 90,
			Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 1),
				NumberSequenceKeypoint.new(0.35, 0.55),
				NumberSequenceKeypoint.new(0.5, 0.25),
				NumberSequenceKeypoint.new(0.65, 0.55),
				NumberSequenceKeypoint.new(1, 1),
			}),
			Parent = ray,
		})
	end
	return holder
end

------------------------------------------------------------------------
-- widgets
------------------------------------------------------------------------
-- Authentic Korean Yeopjeon (엽전 — golden coin with square center hole)
function UIKit.CoinIcon(parent: Instance, size: number, position: UDim2?, anchor: Vector2?)
	local coin = Create("Frame", {
		Name = "CoinIcon",
		BackgroundColor3 = Color3.new(1, 1, 1),
		Size = UDim2.fromOffset(size, size),
		Position = position or UDim2.new(),
		AnchorPoint = anchor or Vector2.new(0, 0),
		Parent = parent,
	})
	UIKit.Round(coin)
	UIKit.Gradient(coin, { C3(255, 244, 160), P.Gold, P.GoldDeep }, 65)
	UIKit.Stroke(coin, C3(110, 56, 8), math.max(2, size / 14))
	local inner = Create("Frame", {
		BackgroundTransparency = 1,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromScale(0.76, 0.76),
		Parent = coin,
	})
	UIKit.Round(inner)
	UIKit.Stroke(inner, C3(186, 106, 16), math.max(1.5, size / 18), 0.15)
	-- Iconic square hole in the center of the Yeopjeon coin
	local hole = Create("Frame", {
		Name = "SquareHole",
		BackgroundColor3 = P.Ink,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromScale(0.32, 0.32),
		Parent = coin,
	})
	UIKit.Corner(hole, 2)
	UIKit.Stroke(hole, C3(154, 82, 12), math.max(1.5, size / 20))
	return coin
end

local function playClick()
	UIKit.PlaySound("rbxasset://sounds/button.wav", 0.4, 1 + (math.random() - 0.5) * 0.1)
end

--[[ 3D lipped button.
	props: Text, Size, Position, AnchorPoint, Colors {top, bottom}, LipColor,
	       Icon (emoji), TextSize, OnClick, Parent, LayoutOrder, Font ]]
function UIKit.Button(props: { [string]: any })
	local colors = props.Colors or { P.Gold, P.GoldDeep }
	local lipDepth = props.LipDepth or 6
	local container = Create("TextButton", {
		Name = props.Name or "Button",
		Text = "",
		AutoButtonColor = false,
		BackgroundTransparency = 1,
		Size = props.Size or UDim2.fromOffset(200, 64),
		Position = props.Position or UDim2.new(),
		AnchorPoint = props.AnchorPoint or Vector2.new(0, 0),
		LayoutOrder = props.LayoutOrder or 0,
		ZIndex = props.ZIndex or 1,
		Parent = props.Parent,
	})
	local scale = UIKit.GetScale(container)
	local z = container.ZIndex
	local lip = Create("Frame", {
		Name = "Lip",
		BackgroundColor3 = props.LipColor or colors[#colors]:Lerp(Color3.new(0, 0, 0), 0.45),
		Size = UDim2.new(1, 0, 1, -lipDepth),
		Position = UDim2.fromOffset(0, lipDepth),
		ZIndex = z,
		Parent = container,
	})
	UIKit.Corner(lip, props.Radius or 16)
	UIKit.Stroke(lip, P.Ink, 3)
	local face = Create("Frame", {
		Name = "Face",
		BackgroundColor3 = Color3.new(1, 1, 1),
		Size = UDim2.new(1, 0, 1, -lipDepth),
		Position = UDim2.fromOffset(0, 0),
		ZIndex = z + 1,
		Parent = container,
	})
	UIKit.Corner(face, props.Radius or 16)
	local grad = UIKit.Gradient(face, colors, 90)
	UIKit.Stroke(face, P.Ink, 3)
	local gloss = Create("Frame", {
		BackgroundColor3 = Color3.new(1, 1, 1),
		BackgroundTransparency = 0.7,
		Size = UDim2.new(1, -10, 0.4, 0),
		Position = UDim2.fromOffset(5, 4),
		ZIndex = z + 2,
		Parent = face,
	})
	UIKit.Corner(gloss, math.max((props.Radius or 16) - 4, 4))
	UIKit.Gradient(gloss, { Color3.new(1, 1, 1) }, 90, NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.1),
		NumberSequenceKeypoint.new(1, 1),
	}))

	local content = Create("Frame", {
		Name = "Content",
		BackgroundTransparency = 1,
		Size = UDim2.fromScale(1, 1),
		ZIndex = z + 3,
		Parent = face,
	})
	UIKit.Padding(content, 10, 4)
	UIKit.List(content, false, 6)
	local icon
	if props.Icon then
		icon = UIKit.Text({
			Name = "Icon",
			Text = props.Icon,
			Size = UDim2.new(0, props.IconSize or 34, 1, 0),
			StrokeColor = false,
			ZIndex = z + 3,
			LayoutOrder = 1,
			Parent = content,
		})
	end
	local label = UIKit.Text({
		Name = "Label",
		Text = props.Text or "",
		Font = props.Font or UIKit.Fonts.Title,
		Size = UDim2.new(icon and 0.7 or 1, 0, 1, 0),
		AutomaticSize = props.AutoWidth and Enum.AutomaticSize.X or Enum.AutomaticSize.None,
		TextColor3 = props.TextColor or P.White,
		MaxTextSize = props.TextSize or 30,
		StrokeThickness = 2.5,
		ZIndex = z + 3,
		LayoutOrder = 2,
		Parent = content,
	})

	local pressed = false
	local hovering = false
	local function setPressed(v: boolean)
		pressed = v
		UIKit.Tween(face, 0.08, { Position = UDim2.fromOffset(0, v and lipDepth - 1 or 0) })
	end
	container.MouseEnter:Connect(function()
		hovering = true
		UIKit.Tween(scale, 0.15, { Scale = 1.05 }, Enum.EasingStyle.Back)
	end)
	container.MouseLeave:Connect(function()
		hovering = false
		UIKit.Tween(scale, 0.15, { Scale = 1 })
		if pressed then
			setPressed(false)
		end
	end)
	container.MouseButton1Down:Connect(function()
		setPressed(true)
	end)
	container.MouseButton1Up:Connect(function()
		setPressed(false)
	end)
	container.Activated:Connect(function()
		playClick()
		UIKit.Tween(scale, 0.06, { Scale = 0.94 }).Completed:Connect(function()
			UIKit.Tween(scale, 0.22, { Scale = hovering and 1.05 or 1 }, Enum.EasingStyle.Back)
		end)
		if props.OnClick then
			task.spawn(props.OnClick)
		end
	end)

	local api = {
		Instance = container,
		Face = face,
		Label = label,
		Icon = icon,
		Gradient = grad,
	}
	function api.SetText(text: string)
		label.Text = text
	end
	function api.SetColors(newColors: { Color3 })
		local kps = {}
		for i, c in ipairs(newColors) do
			table.insert(kps, ColorSequenceKeypoint.new((i - 1) / math.max(#newColors - 1, 1), c))
		end
		if #kps == 1 then
			kps[2] = ColorSequenceKeypoint.new(1, newColors[1])
		end
		grad.Color = ColorSequence.new(kps)
		lip.BackgroundColor3 = newColors[#newColors]:Lerp(Color3.new(0, 0, 0), 0.45)
	end
	return api
end

-- Round close "X" button.
function UIKit.CloseButton(parent: Instance, onClick: () -> ())
	local b = UIKit.Button({
		Name = "Close",
		Text = "✕",
		Font = UIKit.Fonts.Black,
		Size = UDim2.fromOffset(58, 62),
		Position = UDim2.new(1, 14, 0, -18),
		AnchorPoint = Vector2.new(1, 0),
		Colors = { P.Red, P.RedDeep },
		Radius = 29,
		TextSize = 30,
		ZIndex = 20,
		OnClick = onClick,
		Parent = parent,
	})
	return b
end

------------------------------------------------------------------------
-- misc
------------------------------------------------------------------------
function UIKit.Format(n: number): string
	n = math.floor(n)
	if n >= 1e9 then
		return string.format("%.1fB", n / 1e9)
	elseif n >= 1e6 then
		return string.format("%.1fM", n / 1e6)
	elseif n >= 1e5 then
		return string.format("%.0fK", n / 1e3)
	end
	local s = tostring(n)
	local formatted = s:reverse():gsub("(%d%d%d)", "%1,"):reverse()
	if formatted:sub(1, 1) == "," then
		formatted = formatted:sub(2)
	end
	return formatted
end

function UIKit.Ordinal(n: number): string
	local suffix = "th"
	local m100 = n % 100
	if m100 < 11 or m100 > 13 then
		local m = n % 10
		if m == 1 then
			suffix = "st"
		elseif m == 2 then
			suffix = "nd"
		elseif m == 3 then
			suffix = "rd"
		end
	end
	return tostring(n) .. suffix
end

function UIKit.RankColor(rank: number): { Color3 }
	if rank == 1 then
		return { C3(255, 240, 140), P.Gold, P.GoldDeep }
	elseif rank == 2 then
		return { C3(255, 255, 255), P.Silver, C3(140, 155, 180) }
	elseif rank == 3 then
		return { C3(255, 210, 170), P.Bronze, C3(160, 80, 40) }
	end
	return { C3(220, 210, 255), P.Purple, P.PurpleDeep }
end

function UIKit.CountUp(label: TextLabel, from: number, to: number, duration: number, format: ((number) -> string)?)
	local fmt = format or UIKit.Format
	local value = Instance.new("NumberValue")
	value.Value = from
	label.Text = fmt(from)
	local conn = value:GetPropertyChangedSignal("Value"):Connect(function()
		label.Text = fmt(value.Value)
	end)
	local tw = UIKit.Tween(value, duration, { Value = to }, Enum.EasingStyle.Quart, Enum.EasingDirection.Out)
	tw.Completed:Connect(function()
		conn:Disconnect()
		value:Destroy()
		label.Text = fmt(to)
	end)
	return tw
end

function UIKit.PlaySound(id: string, volume: number?, pitch: number?)
	local s = Instance.new("Sound")
	s.SoundId = id
	s.Volume = volume or 0.5
	s.PlaybackSpeed = pitch or 1
	s.Parent = SoundService
	s:Play()
	Debris:AddItem(s, 4)
	return s
end

-- Full-screen root that scales all offset-based UI to the viewport (PC & mobile).
function UIKit.ScaledRoot(screenGui: ScreenGui, designHeight: number?)
	local root = Create("Frame", {
		Name = "Root",
		BackgroundTransparency = 1,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromScale(1, 1),
		Parent = screenGui,
	})
	local scale = Create("UIScale", { Name = "AutoScale", Parent = root })
	local camera = workspace.CurrentCamera
	local function update()
		local vp = camera.ViewportSize
		local s = math.clamp(vp.Y / (designHeight or 920), 0.5, 1.35)
		scale.Scale = s
		root.Size = UDim2.fromScale(1 / s, 1 / s)
	end
	update()
	camera:GetPropertyChangedSignal("ViewportSize"):Connect(update)
	return root, scale
end

function UIKit.ScreenGui(name: string, displayOrder: number?, parent: Instance): ScreenGui
	return Create("ScreenGui", {
		Name = name,
		ResetOnSpawn = false,
		IgnoreGuiInset = true,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		DisplayOrder = displayOrder or 0,
		Parent = parent,
	})
end

return UIKit
