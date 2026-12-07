--!strict
-- Desenho vetorial "modo imediato" em cima de Frames, para portar o desenho do canvas do LitoBall original:
-- a cada quadro chama begin(), desenha linhas/arcos/círculos e chama finish(). Os quadros vêm de um
-- reservatório e são reaproveitados, então desenhar centenas de traços por quadro continua leve.

local Draw = {}
Draw.__index = Draw

export type Pt = { x: number, y: number }

local colorCache: { [string]: Color3 } = {}
local function col(c: string): Color3
	local v = colorCache[c]
	if not v then
		local ok, res = pcall(Color3.fromHex, c)
		v = if ok then res else Color3.new(1, 1, 1)
		colorCache[c] = v
	end
	return v :: Color3
end
Draw.color = col

-- tom roxo transparente (habilidade copiada pelo Camaleão): troca a cor pela de mesmo brilho em roxo
local tintCache: { [string]: string } = {}
local function tinted(c: string): string
	local v = tintCache[c]
	if v then
		return v
	end
	local k = col(c)
	local l = 0.299 * k.R + 0.587 * k.G + 0.114 * k.B
	v = if l > 0.78 then "#f3e8ff" elseif l > 0.6 then "#d8b4fe" elseif l > 0.42 then "#c084fc" elseif l > 0.25 then "#a855f7" else "#6b21a8"
	tintCache[c] = v
	return v :: string
end
Draw.tinted = tinted

export type Canvas = typeof(setmetatable(
	{} :: {
		layer: Frame,
		segs: { Frame },
		segUsed: number,
		discs: { Frame },
		discUsed: number,
		rings: { Frame },
		ringUsed: number,
	},
	Draw
))

function Draw.new(parent: Instance, name: string, z: number): Canvas
	local layer = Instance.new("Frame")
	layer.Name = name
	layer.BackgroundTransparency = 1
	layer.Size = UDim2.fromScale(1, 1)
	layer.ZIndex = z
	layer.Parent = parent
	local self = setmetatable({ layer = layer, segs = {}, segUsed = 0, discs = {}, discUsed = 0, rings = {}, ringUsed = 0 }, Draw)
	return self
end

function Draw.begin(self: Canvas)
	self.segUsed, self.discUsed, self.ringUsed = 0, 0, 0
end

function Draw.finish(self: Canvas)
	for i = self.segUsed + 1, #self.segs do
		local f = self.segs[i]
		if f.Visible then
			f.Visible = false
		end
	end
	for i = self.discUsed + 1, #self.discs do
		local f = self.discs[i]
		if f.Visible then
			f.Visible = false
		end
	end
	for i = self.ringUsed + 1, #self.rings do
		local f = self.rings[i]
		if f.Visible then
			f.Visible = false
		end
	end
end

local function newFrame(parent: Instance, round: boolean): Frame
	local f = Instance.new("Frame")
	f.AnchorPoint = Vector2.new(0.5, 0.5)
	f.BorderSizePixel = 0
	f.ZIndex = 1
	if round then
		local c = Instance.new("UICorner")
		c.CornerRadius = UDim.new(1, 0)
		c.Parent = f
	end
	f.Parent = parent
	return f
end

-- traço reto com pontas arredondadas (lineCap = round)
function Draw.line(self: Canvas, x1: number, y1: number, x2: number, y2: number, w: number, color: string, alpha: number?)
	local a = alpha or 1
	if a <= 0.01 or w <= 0 then
		return
	end
	self.segUsed += 1
	local f = self.segs[self.segUsed]
	if not f then
		f = newFrame(self.layer, true)
		self.segs[self.segUsed] = f
	end
	local dx, dy = x2 - x1, y2 - y1
	local len = math.sqrt(dx * dx + dy * dy)
	f.Visible = true
	f.Position = UDim2.fromOffset((x1 + x2) * 0.5, (y1 + y2) * 0.5)
	f.Size = UDim2.fromOffset(len + w, w)
	f.Rotation = math.deg(math.atan2(dy, dx))
	local tint = (self :: any).tint == true
	f.BackgroundColor3 = col(if tint then tinted(color) else color)
	f.BackgroundTransparency = 1 - (if tint then a * 0.6 else a)
end

-- linha passando por vários pontos
function Draw.poly(self: Canvas, pts: { Pt }, w: number, color: string, alpha: number?, closed: boolean?)
	for i = 2, #pts do
		self:line(pts[i - 1].x, pts[i - 1].y, pts[i].x, pts[i].y, w, color, alpha)
	end
	if closed and #pts > 2 then
		self:line(pts[#pts].x, pts[#pts].y, pts[1].x, pts[1].y, w, color, alpha)
	end
end

-- linha neon: brilho largo e fraco + traço + miolo claro (imita o shadowBlur do canvas)
function Draw.neon(self: Canvas, pts: { Pt }, w: number, color: string, core: string?, alpha: number?, closed: boolean?)
	local a = alpha or 1
	self:poly(pts, w * 2.6, color, a * 0.22, closed)
	self:poly(pts, w, color, a * 0.9, closed)
	if core then
		self:poly(pts, math.max(1, w * 0.38), core, a, closed)
	end
end

-- linha tracejada com deslocamento animado (setLineDash + lineDashOffset)
function Draw.dashed(self: Canvas, pts: { Pt }, w: number, colorAt: (t: number) -> string, dash: number, gap: number, offset: number, alpha: number?)
	local total = 0
	local lengths = {}
	for i = 2, #pts do
		local l = math.sqrt((pts[i].x - pts[i - 1].x) ^ 2 + (pts[i].y - pts[i - 1].y) ^ 2)
		lengths[i] = l
		total += l
	end
	if total <= 0 then
		return
	end
	local period = dash + gap
	local walked = 0
	for i = 2, #pts do
		local l = lengths[i]
		local ax, ay = pts[i - 1].x, pts[i - 1].y
		local ux, uy = (pts[i].x - ax) / math.max(l, 0.001), (pts[i].y - ay) / math.max(l, 0.001)
		local s = 0
		while s < l do
			local phase = (walked + s + offset) % period
			if phase < dash then
				local e = math.min(l, s + (dash - phase))
				self:line(ax + ux * s, ay + uy * s, ax + ux * e, ay + uy * e, w, colorAt((walked + s) / total), alpha)
				s = e
			else
				s += period - phase
			end
		end
		walked += l
	end
end

-- arco (parte de um círculo), em graus de radianos a0..a1
function Draw.arc(self: Canvas, x: number, y: number, r: number, a0: number, a1: number, w: number, color: string, alpha: number?, glow: boolean?)
	local n = math.max(4, math.floor(math.abs(a1 - a0) * r / 6))
	local pts = table.create(n + 1)
	for i = 0, n do
		local a = a0 + (a1 - a0) * i / n
		pts[i + 1] = { x = x + math.cos(a) * r, y = y + math.sin(a) * r }
	end
	if glow then
		self:neon(pts, w, color, nil, alpha)
	else
		self:poly(pts, w, color, alpha)
	end
end

-- elipse (contorno) com rotação
function Draw.ellipseLine(self: Canvas, x: number, y: number, rx: number, ry: number, rot: number, w: number, color: string, alpha: number?)
	local n = 20
	local pts = table.create(n)
	local c, s = math.cos(rot), math.sin(rot)
	for i = 0, n - 1 do
		local a = i / n * math.pi * 2
		local ex, ey = math.cos(a) * rx, math.sin(a) * ry
		pts[i + 1] = { x = x + ex * c - ey * s, y = y + ex * s + ey * c }
	end
	self:poly(pts, w, color, alpha, true)
end

-- círculo cheio (ou elipse cheia girada)
function Draw.disc(self: Canvas, x: number, y: number, rx: number, color: string, alpha: number?, ry: number?, rot: number?)
	local a = alpha or 1
	if a <= 0.01 then
		return
	end
	self.discUsed += 1
	local f = self.discs[self.discUsed]
	if not f then
		f = newFrame(self.layer, true)
		self.discs[self.discUsed] = f
	end
	f.Visible = true
	f.Position = UDim2.fromOffset(x, y)
	f.Size = UDim2.fromOffset(rx * 2, (ry or rx) * 2)
	f.Rotation = if rot then math.deg(rot) else 0
	local tint = (self :: any).tint == true
	f.BackgroundColor3 = col(if tint then tinted(color) else color)
	f.BackgroundTransparency = 1 - (if tint then a * 0.6 else a)
end

-- anel (contorno de círculo) usando UIStroke: bom para ondas de impacto
function Draw.ring(self: Canvas, x: number, y: number, r: number, w: number, color: string, alpha: number?)
	local a = alpha or 1
	if a <= 0.01 then
		return
	end
	self.ringUsed += 1
	local f = self.rings[self.ringUsed]
	if not f then
		f = newFrame(self.layer, true)
		f.BackgroundTransparency = 1
		local s = Instance.new("UIStroke")
		s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
		s.Parent = f
		self.rings[self.ringUsed] = f
	end
	local s = f:FindFirstChildOfClass("UIStroke") :: UIStroke
	f.Visible = true
	f.Position = UDim2.fromOffset(x, y)
	f.Size = UDim2.fromOffset(r * 2, r * 2)
	s.Thickness = w
	local tint = (self :: any).tint == true
	s.Color = col(if tint then tinted(color) else color)
	s.Transparency = 1 - (if tint then a * 0.6 else a)
end

-- anel neon (brilho + traço)
function Draw.neonRing(self: Canvas, x: number, y: number, r: number, w: number, color: string, alpha: number?)
	local a = alpha or 1
	self:ring(x, y, r, w * 3, color, a * 0.2)
	self:ring(x, y, r, w, color, a)
end

-- curva quadrática como lista de pontos
function Draw.quad(x0: number, y0: number, cx: number, cy: number, x1: number, y1: number, n: number): { Pt }
	local pts = table.create(n + 1)
	for i = 0, n do
		local t = i / n
		local u = 1 - t
		pts[i + 1] = { x = u * u * x0 + 2 * u * t * cx + t * t * x1, y = u * u * y0 + 2 * u * t * cy + t * t * y1 }
	end
	return pts
end

-- curva cúbica (bezierCurveTo) como lista de pontos
function Draw.cubic(x0: number, y0: number, c1x: number, c1y: number, c2x: number, c2y: number, x1: number, y1: number, n: number): { Pt }
	local pts = table.create(n + 1)
	for i = 0, n do
		local t = i / n
		local u = 1 - t
		local a, b, c, d = u * u * u, 3 * u * u * t, 3 * u * t * t, t * t * t
		pts[i + 1] = { x = a * x0 + b * c1x + c * c2x + d * x1, y = a * y0 + b * c1y + c * c2y + d * y1 }
	end
	return pts
end

-- transforma pontos locais (x para frente) em pontos do campo: translate + rotate + scale
function Draw.xf(pts: { Pt }, ox: number, oy: number, angle: number, scale: number?): { Pt }
	local c, s, k = math.cos(angle), math.sin(angle), scale or 1
	local out = table.create(#pts)
	for i, p in pts do
		out[i] = { x = ox + (p.x * c - p.y * s) * k, y = oy + (p.x * s + p.y * c) * k }
	end
	return out
end

return Draw
