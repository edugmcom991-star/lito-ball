--!strict
-- Peças básicas de interface (equivalentes às classes do style.css)
local TweenService = game:GetService("TweenService")
local TextService = game:GetService("TextService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Assets = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Assets"))
local Theme = require(script.Parent:WaitForChild("Theme"))

local Kit = {}

export type Props = { [string]: any }

-- Cria uma instância com propriedades e filhos. Chaves numéricas em props = filhos.
function Kit.new(className: string, props: Props?, children: { Instance }?): any
	local inst = Instance.new(className)
	local parent: Instance? = nil
	if props then
		for k, v in props do
			if k == "Parent" then
				parent = v
			elseif typeof(k) == "number" then
				(v :: Instance).Parent = inst
			else
				(inst :: any)[k] = v
			end
		end
	end
	if children then
		for _, c in children do
			c.Parent = inst
		end
	end
	if parent then
		inst.Parent = parent
	end
	return inst
end

local new = Kit.new

function Kit.hex(s: string): Color3
	return Color3.fromHex(s)
end

function Kit.corner(parent: Instance, r: number)
	return new("UICorner", { CornerRadius = UDim.new(0, r), Parent = parent })
end

-- Borda: alpha no estilo CSS (1 = opaca)
function Kit.stroke(parent: Instance, color: string | Color3, thickness: number?, alpha: number?)
	return new("UIStroke", {
		Color = if typeof(color) == "string" then Color3.fromHex(color) else color,
		Thickness = thickness or 1,
		Transparency = 1 - (alpha or 1),
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
		Parent = parent,
	})
end

export type Stop = { number } | any -- {t, "#hex", alpha?}

-- Gradiente linear. `angle` em graus CSS (180 = de cima para baixo).
function Kit.gradient(parent: Instance, stops: { { any } }, angle: number?)
	local colors = {}
	local alphas = {}
	for _, s in stops do
		local t = s[1] :: number
		table.insert(colors, ColorSequenceKeypoint.new(t, Color3.fromHex(s[2] :: string)))
		table.insert(alphas, NumberSequenceKeypoint.new(t, 1 - ((s[3] :: number?) or 1)))
	end
	return new("UIGradient", {
		Color = ColorSequence.new(colors),
		Transparency = NumberSequence.new(alphas),
		Rotation = (angle or 180) - 90,
		Parent = parent,
	})
end

function Kit.padding(parent: Instance, t: number, r: number?, b: number?, l: number?)
	return new("UIPadding", {
		PaddingTop = UDim.new(0, t),
		PaddingRight = UDim.new(0, r or t),
		PaddingBottom = UDim.new(0, b or t),
		PaddingLeft = UDim.new(0, l or r or t),
		Parent = parent,
	})
end

function Kit.list(parent: Instance, dir: "X" | "Y", gap: number, halign: string?, valign: string?)
	return new("UIListLayout", {
		FillDirection = if dir == "X" then Enum.FillDirection.Horizontal else Enum.FillDirection.Vertical,
		Padding = UDim.new(0, gap),
		SortOrder = Enum.SortOrder.LayoutOrder,
		HorizontalAlignment = (Enum.HorizontalAlignment :: any)[halign or "Left"],
		VerticalAlignment = (Enum.VerticalAlignment :: any)[valign or "Top"],
		Parent = parent,
	})
end

-- Frame transparente
function Kit.box(props: Props?): Frame
	local p: Props = props or {}
	if p.BackgroundTransparency == nil then
		p.BackgroundTransparency = 1
	end
	p.BorderSizePixel = 0
	return new("Frame", p)
end

-- Painel com cor sólida (alpha CSS)
function Kit.fill(color: string, alpha: number?, props: Props?): Frame
	local p: Props = props or {}
	p.BackgroundColor3 = Color3.fromHex(color)
	p.BackgroundTransparency = 1 - (alpha or 1)
	p.BorderSizePixel = 0
	return new("Frame", p)
end

export type TextOpts = {
	text: string,
	size: number,
	weight: number?,
	color: string | Color3 | nil,
	alpha: number?,
	mono: boolean?,
	italic: boolean?,
	x: string?, -- Left | Center | Right
	y: string?,
	wrap: boolean?,
	rich: boolean?,
	auto: string?, -- "X" | "Y" | "XY"
	lineHeight: number?,
}

function Kit.text(o: TextOpts, props: Props?): TextLabel
	local p: Props = props or {}
	p.BackgroundTransparency = 1
	p.BorderSizePixel = 0
	p.Text = o.text
	p.TextSize = o.size
	p.FontFace = Theme.font(o.weight, o.mono, o.italic)
	p.TextColor3 = if typeof(o.color) == "string" then Color3.fromHex(o.color) elseif o.color then o.color else Theme.C.text
	p.TextTransparency = 1 - (o.alpha or 1)
	p.TextXAlignment = (Enum.TextXAlignment :: any)[o.x or "Left"]
	p.TextYAlignment = (Enum.TextYAlignment :: any)[o.y or "Center"]
	p.TextWrapped = o.wrap or false
	p.RichText = o.rich or false
	p.LineHeight = o.lineHeight or 1
	if o.auto then
		p.AutomaticSize = (Enum.AutomaticSize :: any)[o.auto]
		if p.Size == nil then
			p.Size = if o.auto == "Y" then UDim2.new(1, 0, 0, 0) else UDim2.fromOffset(0, 0)
		end
	end
	return new("TextLabel", p)
end

-- Ícone vetorial do atlas (branco, tingido por `color`)
function Kit.icon(name: string, size: number, color: string | Color3 | nil, props: Props?): ImageLabel
	local rect = Assets.Icons[name]
	assert(rect, "ícone desconhecido: " .. name)
	local p: Props = props or {}
	p.BackgroundTransparency = 1
	p.BorderSizePixel = 0
	p.Image = Assets.Id.icons
	p.ImageRectOffset = Vector2.new(rect[1], rect[2])
	p.ImageRectSize = Vector2.new(rect[3], rect[4])
	-- o símbolo ocupa 76/80 da célula
	p.Size = p.Size or UDim2.fromOffset(size * 80 / 76, size * 80 / 76)
	if name == "icon-litocoin" or name == "shield-lb" then
		p.ImageColor3 = Color3.new(1, 1, 1)
	else
		p.ImageColor3 = if typeof(color) == "string" then Color3.fromHex(color) elseif color then color else Theme.C.white
	end
	return new("ImageLabel", p)
end

-- Recorte do atlas de UI (9-slice quando houver)
function Kit.ui(name: string, props: Props?): ImageLabel
	local info = Assets.UI[name]
	assert(info, "peça de UI desconhecida: " .. name)
	local p: Props = props or {}
	p.BackgroundTransparency = 1
	p.BorderSizePixel = 0
	p.Image = Assets.Id.ui
	p.ImageRectOffset = Vector2.new(info.rect[1], info.rect[2])
	p.ImageRectSize = Vector2.new(info.rect[3], info.rect[4])
	if info.slice then
		p.ScaleType = Enum.ScaleType.Slice
		local s = info.slice
		p.SliceCenter = Rect.new(s[1], s[2], s[3], s[4])
		p.SliceScale = info.scale
	end
	return new("ImageLabel", p)
end

-- Imagem de atlas qualquer (menu, nav, cartas)
function Kit.atlas(id: string, rect: { number }, props: Props?): ImageLabel
	local p: Props = props or {}
	p.BackgroundTransparency = 1
	p.BorderSizePixel = 0
	p.Image = id
	p.ImageRectOffset = Vector2.new(rect[1], rect[2])
	p.ImageRectSize = Vector2.new(rect[3], rect[4])
	return new("ImageLabel", p)
end

export type ChamferOpts = {
	c: number, -- tamanho do chanfro: 24, 18, 16, 14 (8 cantos) ou 10, 8, 7 (2 cantos)
	fill: string?, -- cor sólida
	fillAlpha: number?,
	gradient: { { any } }?, -- paradas {t, hex, alpha}
	angle: number?,
	stroke: string?,
	strokeAlpha: number?,
	strokeWidth: number?, -- 1 ou 1.5
}

-- Caixa com cantos cortados (clip-path do CSS): imagem de preenchimento + contorno
function Kit.chamfer(o: ChamferOpts, props: Props?): Frame
	local two = o.c == 10 or o.c == 8 or o.c == 7
	local base = (if two then "tw" else "ch") .. tostring(o.c)
	local frame = Kit.box(props)
	local fillImg = Kit.ui(base, {
		Name = "Fill",
		Size = UDim2.fromScale(1, 1),
		ZIndex = 0,
		ImageColor3 = Color3.fromHex(o.fill or "#ffffff"),
		ImageTransparency = 1 - (o.fillAlpha or 1),
		Parent = frame,
	})
	if o.gradient then
		Kit.gradient(fillImg, o.gradient, o.angle)
	end
	if o.stroke then
		local sname = base .. "s"
		if o.strokeWidth == 1.5 and o.c == 14 then
			sname = "ch14s15"
		end
		if Assets.UI[sname] == nil then
			sname = base .. "s"
		end
		if Assets.UI[sname] then
			Kit.ui(sname, {
				Name = "Stroke",
				Size = UDim2.fromScale(1, 1),
				ZIndex = 1,
				ImageColor3 = Color3.fromHex(o.stroke),
				ImageTransparency = 1 - (o.strokeAlpha or 1),
				Parent = frame,
			})
		end
	end
	return frame
end

-- Brilho suave atrás de um elemento (box-shadow/drop-shadow neon)
function Kit.glow(parent: GuiObject, color: string, alpha: number, spread: number, offsetY: number?)
	return Kit.ui("glow", {
		Name = "Glow",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(0.5, 0, 0.5, offsetY or 0),
		Size = UDim2.new(1, spread * 2, 1, spread * 2),
		ImageColor3 = Color3.fromHex(color),
		ImageTransparency = 1 - alpha,
		ZIndex = -1,
		Parent = parent,
	})
end

-- Botão transparente que cobre o pai inteiro
function Kit.hit(parent: GuiObject, name: string?): TextButton
	return new("TextButton", {
		Name = name or "Hit",
		BackgroundTransparency = 1,
		Text = "",
		Size = UDim2.fromScale(1, 1),
		ZIndex = 50,
		AutoButtonColor = false,
		Parent = parent,
	})
end

local TWEEN = TweenInfo.new(0.18, Enum.EasingStyle.Quint, Enum.EasingDirection.Out)
function Kit.tween(inst: Instance, goal: { [string]: any }, info: TweenInfo?)
	local t = TweenService:Create(inst, info or TWEEN, goal)
	t:Play()
	return t
end

-- Efeito de hover: levanta `lift` px e chama callbacks
function Kit.hover(target: GuiObject, button: GuiButton, lift: number, onEnter: (() -> ())?, onLeave: (() -> ())?)
	local basePos = target.Position
	button.MouseEnter:Connect(function()
		Kit.tween(target, { Position = basePos + UDim2.fromOffset(0, -lift) })
		if onEnter then
			onEnter()
		end
	end)
	button.MouseLeave:Connect(function()
		Kit.tween(target, { Position = basePos })
		if onLeave then
			onLeave()
		end
	end)
end

-- Largura do texto renderizado (para botões com largura automática)
local widthCache: { [string]: number } = {}
function Kit.textWidth(text: string, size: number, weight: number?): number
	local key = text .. "|" .. size .. "|" .. tostring(weight)
	local cached = widthCache[key]
	if cached then
		return cached
	end
	local params = Instance.new("GetTextBoundsParams")
	params.Text = text
	params.Font = Theme.font(weight)
	params.Size = size
	params.Width = 100000
	local ok, bounds = pcall(function()
		return TextService:GetTextBoundsAsync(params)
	end)
	local w = if ok then (bounds :: Vector2).X else #text * size * 0.6
	widthCache[key] = w
	return w
end

-- Formata número no padrão pt-BR (500.000)
function Kit.num(n: number): string
	local s = tostring(math.floor(n))
	local out = string.reverse(s):gsub("(%d%d%d)", "%1."):reverse()
	if string.sub(out, 1, 1) == "." then
		out = string.sub(out, 2)
	end
	return out
end

-- Caixa alta com acentos (string.upper só trata ASCII)
local ACCENTS = { ["á"] = "Á", ["à"] = "À", ["â"] = "Â", ["ã"] = "Ã", ["é"] = "É", ["ê"] = "Ê", ["í"] = "Í", ["ó"] = "Ó", ["ô"] = "Ô", ["õ"] = "Õ", ["ú"] = "Ú", ["ç"] = "Ç" }
function Kit.upper(s: string): string
	local out = string.upper(s)
	for lower, upper in ACCENTS do
		out = string.gsub(out, lower, upper)
	end
	return out
end

---------------------------------------------------------------------------
-- Componentes compostos
---------------------------------------------------------------------------

-- .arcade-pill (paralelogramo ciano). Retorna o frame (tamanho automático na largura)
function Kit.pill(text: string, props: Props?): Frame
	local p: Props = props or {}
	local icon = p.Icon
	p.Icon = nil
	p.Size = UDim2.fromOffset(0, 22)
	p.AutomaticSize = Enum.AutomaticSize.X
	local f = Kit.box(p)
	Kit.ui("pill", { Size = UDim2.fromScale(1, 1), ImageColor3 = Kit.hex("#0ea5e9"), ImageTransparency = 1 - 0.16, Parent = f })
	Kit.ui("pills", { Size = UDim2.fromScale(1, 1), ImageColor3 = Theme.C.cyan, ImageTransparency = 0.5, ZIndex = 2, Parent = f })
	Kit.glow(f, "#38bdf8", 0.12, 8)
	local row = Kit.box({ Size = UDim2.fromScale(0, 1), AutomaticSize = Enum.AutomaticSize.X, ZIndex = 3, Parent = f })
	Kit.padding(row, 0, 13, 0, 13)
	Kit.list(row, "X", 7, "Left", "Center")
	if icon then
		Kit.icon(icon, 13, Theme.C.cyanSoft, { LayoutOrder = 0, ZIndex = 3, Parent = row })
	end
	Kit.text({ text = Kit.upper(text), size = 11, weight = 800, color = Theme.C.cyanSoft, auto = "X" }, { Name = "Label", LayoutOrder = 1, ZIndex = 3, Size = UDim2.fromOffset(0, 22), Parent = row })
	return f
end

export type CoinBadge = { frame: Frame, label: TextLabel }

-- .menu-coins-badge
function Kit.coinBadge(value: number, props: Props?, compactIcon: number?): CoinBadge
	local p: Props = props or {}
	p.Size = UDim2.fromOffset(0, 38)
	p.AutomaticSize = Enum.AutomaticSize.X
	p.BackgroundTransparency = 0
	p.BackgroundColor3 = Color3.new(1, 1, 1)
	local f = Kit.box(p)
	Kit.corner(f, 999)
	Kit.gradient(f, { { 0, "#f59e0b", 0.26 }, { 1, "#b45309", 0.16 } }, 135)
	Kit.stroke(f, "#fbbf24", 1, 0.68)
	Kit.glow(f, "#f59e0b", 0.2, 14)
	local row = Kit.box({ Name = "Row", Size = UDim2.fromOffset(0, 38), AutomaticSize = Enum.AutomaticSize.X, Parent = f })
	Kit.padding(row, 0, 16, 0, 16)
	Kit.list(row, "X", 8, "Left", "Center")
	Kit.icon("icon-litocoin", compactIcon or 20, nil, { LayoutOrder = 1, Parent = row })
	local label = Kit.text({ text = Kit.num(value), size = 16, weight = 900, color = "#fef08a", auto = "X" }, { Name = "Count", LayoutOrder = 2, Size = UDim2.fromOffset(0, 38), Parent = row })
	Kit.text({ text = "LITO COINS", size = 11, weight = 700, color = "#fcd34d", auto = "X" }, { LayoutOrder = 3, Size = UDim2.fromOffset(0, 38), Parent = row })
	return { frame = f, label = label }
end

export type ButtonOpts = {
	text: string,
	icon: string?,
	variant: "primary" | "secondary",
	width: number?, -- nil = automático pela largura do texto
	height: number?,
	textSize: number?,
	upper: boolean?,
	rounded: boolean?, -- sem .cyber-btn: cantos arredondados (12px) em vez de cortados
}

-- .primary-btn / .secondary-btn com .cyber-btn (chanfro 14px)
function Kit.button(o: ButtonOpts, props: Props?): (Frame, TextButton)
	local primary = o.variant == "primary"
	local h = o.height or (if primary then 44 else 42)
	local p: Props = props or {}
	local label = if o.upper == false then o.text elseif primary then Kit.upper(o.text) else o.text
	local tsize = o.textSize or (if primary then 14 else 13)
	local tweight = if primary then 800 else 700
	if not o.width and not p.Size then
		local w = Kit.textWidth(label, tsize, tweight) + 36 + (if o.icon then 16 * 80 / 76 + 7 else 0)
		p.Size = UDim2.fromOffset(math.ceil(w), h)
	else
		p.Size = p.Size or UDim2.fromOffset(o.width or 0, h)
	end
	local f: Frame
	if o.rounded then
		f = Kit.box(p)
		local bgf = Kit.fill("#ffffff", if primary then 1 else 0.06, { Name = "Fill", Size = UDim2.fromScale(1, 1), Parent = f })
		Kit.corner(bgf, 12)
		Kit.stroke(bgf, if primary then "#93c5fd" else "#94a3b8", 1, if primary then 0.42 else 0.28)
		if primary then
			Kit.gradient(bgf, { { 0, "#2563eb" }, { 1, "#1d4ed8" } }, 135)
		end
	else
		f = Kit.chamfer(if primary
			then { c = 14, gradient = { { 0, "#2563eb" }, { 1, "#1d4ed8" } }, angle = 135, stroke = "#93c5fd", strokeAlpha = 0.42 }
			else { c = 14, fill = "#ffffff", fillAlpha = 0.06, stroke = "#94a3b8", strokeAlpha = 0.28 }, p)
	end
	if primary then
		Kit.glow(f, "#2563eb", 0.3, 10, 6)
	end
	local row = Kit.box({ Name = "Row", Size = UDim2.fromScale(1, 1), ZIndex = 3, Parent = f })
	Kit.padding(row, 0, 18, 0, 18)
	Kit.list(row, "X", 7, "Center", "Center")
	if o.icon then
		Kit.icon(o.icon, 16, Theme.C.white, { LayoutOrder = 1, ZIndex = 3, Parent = row })
	end
	Kit.text({ text = label, size = tsize, weight = tweight, color = if primary then "#ffffff" else "#e2e8f0", auto = "X" }, { Name = "Label", LayoutOrder = 2, ZIndex = 3, Size = UDim2.fromOffset(0, h), Parent = row })
	local hit = Kit.hit(f)
	local fill = f:FindFirstChild("Fill") :: GuiObject
	local prop = if fill:IsA("ImageLabel") then "ImageTransparency" else "BackgroundTransparency"
	hit.MouseEnter:Connect(function()
		if not primary then
			Kit.tween(fill, { [prop] = 1 - 0.14 })
		end
	end)
	hit.MouseLeave:Connect(function()
		if not primary then
			Kit.tween(fill, { [prop] = 1 - 0.06 })
		end
	end)
	return f, hit
end

-- .hud-btn (botão pequeno arredondado)
function Kit.hudButton(text: string, icon: string?, props: Props?): (Frame, TextButton)
	local p: Props = props or {}
	if not p.Size then
		local w = Kit.textWidth(text, 12, 700) + 22 + (if icon then 14 * 80 / 76 + 7 else 0)
		p.Size = UDim2.fromOffset(math.ceil(w), 28)
	end
	p.BackgroundTransparency = 1 - 0.78
	p.BackgroundColor3 = Kit.hex("#0f172a")
	local f = Kit.box(p)
	Kit.corner(f, 8)
	local st = Kit.stroke(f, "#94a3b8", 1, 0.35)
	local row = Kit.box({ Name = "Row", Size = UDim2.fromScale(1, 1), Parent = f })
	Kit.padding(row, 0, 11, 0, 11)
	Kit.list(row, "X", 7, "Center", "Center")
	if icon then
		Kit.icon(icon, 14, Theme.C.text, { LayoutOrder = 1, Parent = row })
	end
	Kit.text({ text = text, size = 12, weight = 700, color = Theme.C.text, auto = "X" }, { Name = "Label", LayoutOrder = 2, Size = UDim2.new(0, 0, 1, 0), Parent = row })
	local hit = Kit.hit(f)
	hit.MouseEnter:Connect(function()
		Kit.tween(f, { BackgroundColor3 = Kit.hex("#38bdf8"), BackgroundTransparency = 1 - 0.22 })
		Kit.tween(st, { Color = Theme.C.cyan, Transparency = 0 })
	end)
	hit.MouseLeave:Connect(function()
		Kit.tween(f, { BackgroundColor3 = Kit.hex("#0f172a"), BackgroundTransparency = 1 - 0.78 })
		Kit.tween(st, { Color = Kit.hex("#94a3b8"), Transparency = 0.65 })
	end)
	return f, hit
end

-- .key-badge
function Kit.keyBadge(text: string, tone: ("accent" | "gold")?, props: Props?): Frame
	local bg, border, fg, alpha = "#152136", "#94a3b8", "#f8fafc", 1
	local balpha = 0.42
	if tone == "accent" then
		bg, border, fg, alpha, balpha = "#2563eb", "#60a5fa", "#bfdbfe", 0.34, 0.65
	elseif tone == "gold" then
		bg, border, fg, alpha, balpha = "#f59e0b", "#fbbf24", "#fef08a", 0.28, 0.65
	end
	local p: Props = props or {}
	p.Size = UDim2.fromOffset(0, 18)
	p.AutomaticSize = Enum.AutomaticSize.X
	local f = Kit.fill(bg, alpha, p)
	Kit.corner(f, 5)
	Kit.stroke(f, border, 1, balpha)
	-- borda inferior mais grossa (#09101d)
	local bottom = Kit.fill("#09101d", 1, { Size = UDim2.new(1, -4, 0, 2), Position = UDim2.new(0, 2, 1, 0), AnchorPoint = Vector2.new(0, 1), ZIndex = 2, Parent = f })
	Kit.corner(bottom, 2)
	Kit.padding(f, 0, 7, 0, 7)
	Kit.text({ text = text, size = 10, weight = 800, color = fg, auto = "X", x = "Center" }, { Name = "Label", Size = UDim2.fromOffset(0, 18), Parent = f })
	return f
end

-- .team-badge
function Kit.teamBadge(color: string, size: number?, props: Props?): Frame
	local p: Props = props or {}
	p.Size = UDim2.fromOffset(size or 18, size or 18)
	local f = Kit.fill(color, 1, p)
	Kit.corner(f, 999)
	Kit.stroke(f, "#ffffff", 2, 1)
	Kit.glow(f, "#ffffff", 0.18, 6)
	return f
end

-- Moeda + valor (pílulas de preço)
function Kit.pricePill(value: number, props: Props?): Frame
	local p: Props = props or {}
	p.Size = UDim2.fromOffset(0, 21)
	p.AutomaticSize = Enum.AutomaticSize.X
	local f = Kit.fill("#f59e0b", 0.16, p)
	Kit.corner(f, 999)
	Kit.stroke(f, "#fbbf24", 1, 0.45)
	Kit.padding(f, 0, 9, 0, 9)
	Kit.list(f, "X", 4, "Center", "Center")
	Kit.icon("icon-litocoin", 14, nil, { LayoutOrder = 1, Parent = f })
	Kit.text({ text = Kit.num(value), size = 10.5, weight = 800, color = "#fde68a", auto = "X" }, { LayoutOrder = 2, Size = UDim2.fromOffset(0, 21), Parent = f })
	return f
end

return Kit
