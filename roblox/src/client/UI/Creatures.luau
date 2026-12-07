--!strict
-- Bichos e objetos das habilidades desenhados só com formas (Frames): pantera, abelha, serpente,
-- águia, pistola, teia e o quebra-cabeça da Visão. Nada aqui usa imagem enviada ao Roblox.
-- Todos são vistos de cima e olham para +X; quem usa gira o "root" para a direção certa.

local Creatures = {}

export type Model = { root: Frame, step: (t: number) -> (), parts: { [string]: GuiObject } }

local function hex(c: string): Color3
	return Color3.fromHex(c)
end

-- quadro centrado em (x, y) relativo ao centro do pai
local function part(parent: Instance, color: string, w: number, h: number, x: number, y: number, rot: number?, round: boolean?, z: number?, alpha: number?): Frame
	local f = Instance.new("Frame")
	f.AnchorPoint = Vector2.new(0.5, 0.5)
	f.BorderSizePixel = 0
	f.BackgroundColor3 = hex(color)
	f.BackgroundTransparency = 1 - (alpha or 1)
	f.Size = UDim2.fromOffset(w, h)
	f.Position = UDim2.fromOffset(x, y)
	f.Rotation = rot or 0
	f.ZIndex = z or 10
	if round ~= false then
		local c = Instance.new("UICorner")
		c.CornerRadius = UDim.new(1, 0)
		c.Parent = f
	end
	f.Parent = parent
	return f
end

local function stroke(f: GuiObject, color: string, thickness: number, alpha: number?): UIStroke
	local s = Instance.new("UIStroke")
	s.Color = hex(color)
	s.Thickness = thickness
	s.Transparency = 1 - (alpha or 1)
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	s.Parent = f
	return s
end

-- pivô de tamanho zero: os filhos ficam em volta do ponto e giram junto
local function pivot(parent: Instance, z: number?): Frame
	local f = Instance.new("Frame")
	f.AnchorPoint = Vector2.new(0.5, 0.5)
	f.BackgroundTransparency = 1
	f.BorderSizePixel = 0
	f.Size = UDim2.fromOffset(0, 0)
	f.ZIndex = z or 10
	f.Visible = false
	f.Parent = parent
	return f
end
Creatures.pivot = pivot
Creatures.part = part

---------------------------------------------------------------------------
-- Pantera rosa (Speedster): corre ao lado do jogador
---------------------------------------------------------------------------
function Creatures.panther(parent: Instance): Model
	local root = pivot(parent, 11)
	local z = 11
	local pink, dark, light = "#f472b6", "#db2777", "#fbcfe8"
	-- cauda (bolinhas que ondulam)
	local tail = {}
	for i = 1, 6 do
		tail[i] = part(root, if i == 6 then dark else pink, 9 - i * 0.6, 9 - i * 0.6, -22 - i * 6, 0, 0, true, z)
	end
	-- patas
	local legs = {
		part(root, dark, 13, 7, 14, -12, 0, true, z),
		part(root, dark, 13, 7, 14, 12, 0, true, z),
		part(root, dark, 13, 7, -13, -12, 0, true, z),
		part(root, dark, 13, 7, -13, 12, 0, true, z),
	}
	local body = part(root, pink, 50, 24, 0, 0, 0, true, z)
	stroke(body, "#9d174d", 1.5, 0.8)
	-- manchas
	part(body, dark, 7, 5, 18, 7, 20, true, z, 0.55)
	part(body, dark, 8, 5, 30, 15, -15, true, z, 0.55)
	part(body, dark, 6, 4, 12, 16, 10, true, z, 0.55)
	local head = part(root, pink, 22, 21, 29, 0, 0, true, z + 1)
	stroke(head, "#9d174d", 1.5, 0.8)
	part(root, dark, 8, 8, 27, -10, 45, false, z) -- orelhas
	part(root, dark, 8, 8, 27, 10, 45, false, z)
	part(head, light, 10, 9, 18, 10.5, 0, true, z + 1) -- focinho
	part(head, "#fde047", 4, 4, 14, 6, 0, true, z + 2) -- olhos
	part(head, "#fde047", 4, 4, 14, 15, 0, true, z + 2)
	part(head, "#831843", 3, 3, 22, 10.5, 0, true, z + 2) -- nariz
	local function step(t: number)
		local run = t * 22
		for i, leg in legs do
			local phase = if i == 1 or i == 4 then 0 else math.pi
			local base = if i <= 2 then 14 else -13
			leg.Position = UDim2.fromOffset(base + math.sin(run + phase) * 7, if i % 2 == 1 then -12 else 12)
		end
		for i, seg in tail do
			seg.Position = UDim2.fromOffset(-22 - i * 6, math.sin(run * 0.5 - i * 0.7) * (1.5 + i))
		end
		body.Size = UDim2.fromOffset(50 + math.sin(run * 2) * 2, 24)
	end
	return { root = root, step = step, parts = { body = body } }
end

---------------------------------------------------------------------------
-- Abelha (Drible da Abelha): segura a bola por baixo e sobe no chapéu
---------------------------------------------------------------------------
function Creatures.bee(parent: Instance): Model
	local root = pivot(parent, 12)
	local z = 12
	local wingL = part(root, "#e0f2fe", 16, 10, -2, -10, -20, true, z, 0.6)
	local wingR = part(root, "#e0f2fe", 16, 10, -2, 10, 20, true, z, 0.6)
	stroke(wingL, "#ffffff", 1, 0.8)
	stroke(wingR, "#ffffff", 1, 0.8)
	local body = part(root, "#facc15", 24, 16, 0, 0, 0, true, z + 1)
	stroke(body, "#713f12", 1.2, 0.9)
	part(body, "#1c1917", 4, 13, 9, 8, 0, false, z + 2)
	part(body, "#1c1917", 4, 13, 15, 8, 0, false, z + 2)
	part(root, "#1c1917", 5, 4, -13, 0, 0, true, z) -- ferrão
	local head = part(root, "#1c1917", 11, 11, 14, 0, 0, true, z + 2)
	part(head, "#ffffff", 3, 3, 7, 3, 0, true, z + 3)
	part(head, "#ffffff", 3, 3, 7, 8, 0, true, z + 3)
	part(root, "#1c1917", 1.5, 7, 19, -5, -35, false, z + 1) -- antenas
	part(root, "#1c1917", 1.5, 7, 19, 5, 35, false, z + 1)
	local function step(t: number)
		local flap = math.abs(math.sin(t * 60))
		wingL.Size = UDim2.fromOffset(16, 4 + flap * 8)
		wingR.Size = UDim2.fromOffset(16, 4 + flap * 8)
	end
	return { root = root, step = step, parts = { body = body } }
end

---------------------------------------------------------------------------
-- Serpente (Bote da Serpente): corpo em gomos que avança e dá o bote
---------------------------------------------------------------------------
export type Snake = Model & { segments: { Frame }, head: Frame, tongue: Frame }

function Creatures.snake(parent: Instance): Snake
	local root = pivot(parent, 11)
	local z = 11
	local segments = {}
	for i = 1, 14 do
		local size = 15 - i * 0.6
		local seg = part(root, if i % 2 == 0 then "#7e22ce" else "#a855f7", size, size, 0, 0, 0, true, z)
		stroke(seg, "#3b0764", 1, 0.6)
		segments[i] = seg
	end
	local tongue = part(root, "#ef4444", 12, 2, 0, 0, 0, false, z)
	part(tongue, "#ef4444", 6, 2, 13, -1, -30, false, z)
	part(tongue, "#ef4444", 6, 2, 13, 3, 30, false, z)
	local head = part(root, "#9333ea", 22, 17, 0, 0, 0, true, z + 1)
	stroke(head, "#3b0764", 1.5, 0.8)
	part(head, "#fde047", 5, 5, 15, 3, 0, true, z + 2)
	part(head, "#fde047", 5, 5, 15, 14, 0, true, z + 2)
	part(head, "#1c1917", 2, 4, 16, 3, 0, true, z + 3)
	part(head, "#1c1917", 2, 4, 16, 14, 0, true, z + 3)
	local model: Snake = {
		root = root,
		step = function() end,
		parts = {},
		segments = segments,
		head = head,
		tongue = tongue,
	}
	-- reach: 0..1 do comprimento do bote; wave: ondulação
	model.step = function(t: number)
		local reach = t
		local length = 40 + reach * 120
		local n = #segments
		for i, seg in segments do
			local d = length * (1 - i / (n + 1))
			local wave = math.sin(i * 0.9 - reach * 6) * (6 + (1 - reach) * 6) * (i / n)
			seg.Position = UDim2.fromOffset(d - 40, wave)
		end
		head.Position = UDim2.fromOffset(length - 30, 0)
		tongue.Position = UDim2.fromOffset(length - 12, 0)
		tongue.Visible = reach > 0.7
	end
	return model
end

---------------------------------------------------------------------------
-- Águia (Salto de Águia): asas abertas circulando o jogador
---------------------------------------------------------------------------
function Creatures.eagle(parent: Instance): Model
	local root = pivot(parent, 13)
	local z = 13
	local wingL = part(root, "#78350f", 38, 11, -2, -17, -12, true, z)
	local wingR = part(root, "#78350f", 38, 11, -2, 17, 12, true, z)
	stroke(wingL, "#451a03", 1, 0.7)
	stroke(wingR, "#451a03", 1, 0.7)
	-- pontas das penas em azul (cor da habilidade)
	part(wingL, "#38bdf8", 10, 9, 4, 5.5, 0, true, z + 1, 0.8)
	part(wingR, "#38bdf8", 10, 9, 4, 5.5, 0, true, z + 1, 0.8)
	part(root, "#92400e", 12, 14, -14, 0, 45, false, z) -- cauda
	local body = part(root, "#92400e", 22, 12, 0, 0, 0, true, z + 1)
	local head = part(root, "#f8fafc", 11, 10, 12, 0, 0, true, z + 2)
	part(head, "#f59e0b", 6, 5, 12, 5, 45, false, z + 3) -- bico
	part(head, "#1c1917", 2.5, 2.5, 7, 2.5, 0, true, z + 3)
	part(head, "#1c1917", 2.5, 2.5, 7, 7.5, 0, true, z + 3)
	local function step(t: number)
		local flap = math.sin(t * 9)
		wingL.Rotation = -12 + flap * 14
		wingR.Rotation = 12 - flap * 14
		wingL.Size = UDim2.fromOffset(36 + flap * 4, 11)
		wingR.Size = UDim2.fromOffset(36 + flap * 4, 11)
	end
	return { root = root, step = step, parts = { body = body } }
end

---------------------------------------------------------------------------
-- Pistola (Chute de Pistola): aparece na mão e dá o tiro com clarão e fumaça
---------------------------------------------------------------------------
export type Pistol = Model & { flash: Frame, smoke: { Frame } }

function Creatures.pistol(parent: Instance): Pistol
	local root = pivot(parent, 12)
	local z = 12
	local gun = pivot(root, z)
	gun.Visible = true
	local grip = part(gun, "#1f2937", 9, 16, -6, 8, -15, false, z)
	Instance.new("UICorner", grip).CornerRadius = UDim.new(0, 2)
	local guard = part(gun, "#1f2937", 9, 9, 1, 6, 0, true, z)
	guard.BackgroundTransparency = 1
	stroke(guard, "#1f2937", 2)
	local barrel = part(gun, "#374151", 28, 7, 8, 0, 0, false, z + 1)
	Instance.new("UICorner", barrel).CornerRadius = UDim.new(0, 2)
	local slide = part(gun, "#4b5563", 24, 9, 5, -1, 0, false, z + 2)
	Instance.new("UICorner", slide).CornerRadius = UDim.new(0, 2)
	part(slide, "#fb923c", 18, 2, 12, 2, 0, false, z + 3) -- faixa laranja
	part(gun, "#111827", 3, 5, 22, 0, 0, false, z + 3) -- cano
	local flash = pivot(root, z + 4)
	part(flash, "#fde047", 18, 18, 0, 0, 45, false, z + 4)
	part(flash, "#fb923c", 14, 14, 0, 0, 0, false, z + 4)
	part(flash, "#ffffff", 8, 8, 0, 0, 0, true, z + 5)
	flash.Position = UDim2.fromOffset(30, 0)
	local smoke = {}
	for i = 1, 3 do
		smoke[i] = part(root, "#e5e7eb", 8, 8, 30, 0, 0, true, z, 0.5)
		smoke[i].Visible = false
	end
	local model: Pistol = { root = root, step = function() end, parts = { gun = gun }, flash = flash, smoke = smoke }
	-- t: segundos desde o tiro (negativo = só armada, sem atirar)
	model.step = function(t: number)
		if t < 0 then
			gun.Position = UDim2.fromOffset(0, 0)
			gun.Rotation = math.sin(os.clock() * 4) * 4
			flash.Visible = false
			for _, s in smoke do
				s.Visible = false
			end
			return
		end
		local recoil = math.max(0, 1 - t / 0.18)
		gun.Position = UDim2.fromOffset(-recoil * 8, 0)
		gun.Rotation = -recoil * 22
		flash.Visible = t < 0.1
		flash.Rotation = t * 900
		for i, s in smoke do
			local st = t - 0.05 * i
			s.Visible = st > 0 and st < 0.5
			if s.Visible then
				s.Position = UDim2.fromOffset(32 + st * 60, -st * 30 * i * 0.6)
				s.Size = UDim2.fromOffset(8 + st * 30, 8 + st * 30)
				s.BackgroundTransparency = 0.4 + st * 1.2
			end
		end
	end
	return model
end

---------------------------------------------------------------------------
-- Teia (WEB): raios + anéis em octógono, como uma teia de aranha de verdade
---------------------------------------------------------------------------
export type Web = { root: Frame, lines: { Frame }, knots: { Frame } }

function Creatures.web(parent: Instance, radius: number): Web
	local root = pivot(parent, 4)
	local lines, knots = {}, {}
	local z = 4
	-- 8 raios (4 linhas atravessando o centro)
	for i = 0, 3 do
		table.insert(lines, part(root, "#f1f5f9", radius * 2, 1.6, 0, 0, i * 45, false, z, 0.85))
	end
	-- anéis em octógono, com leve "barriga" para dentro
	for _, k in { 0.32, 0.58, 0.82, 1.0 } do
		local r = radius * k
		local segLen = 2 * r * math.sin(math.pi / 8)
		for s = 0, 7 do
			local a = math.rad(s * 45 + 22.5)
			local dist = r * math.cos(math.pi / 8) * 0.96
			table.insert(lines, part(root, "#f1f5f9", segLen + 1, 1.3, math.cos(a) * dist, math.sin(a) * dist, math.deg(a) + 90, false, z, 0.75))
		end
	end
	-- nós onde os fios se cruzam no anel externo
	for s = 0, 7 do
		local a = math.rad(s * 45)
		table.insert(knots, part(root, "#ffffff", 4, 4, math.cos(a) * radius, math.sin(a) * radius, 0, true, z, 0.9))
	end
	table.insert(knots, part(root, "#ffffff", 7, 7, 0, 0, 0, true, z, 0.9))
	return { root = root, lines = lines, knots = knots }
end

---------------------------------------------------------------------------
-- Quebra-cabeça da Visão de Campo: grade de peças por cima do campo (só para quem usa)
---------------------------------------------------------------------------
function Creatures.puzzle(parent: Instance, w: number, h: number, cols: number, rows: number): Frame
	local root = Instance.new("Frame")
	root.Name = "VisaoQuebraCabeca"
	root.BackgroundColor3 = hex("#f9a8d4")
	root.BackgroundTransparency = 0.93
	root.BorderSizePixel = 0
	root.Size = UDim2.fromOffset(w, h)
	root.ZIndex = 3
	root.Visible = false
	root.Parent = parent
	local cw, ch = w / cols, h / rows
	local z = 3
	local function line(x: number, y: number, lw: number, lh: number)
		local f = Instance.new("Frame")
		f.BorderSizePixel = 0
		f.BackgroundColor3 = hex("#f9a8d4")
		f.BackgroundTransparency = 0.45
		f.Position = UDim2.fromOffset(x, y)
		f.Size = UDim2.fromOffset(lw, lh)
		f.ZIndex = z
		f.Parent = root
	end
	local function knob(x: number, y: number)
		local k = part(root, "#f9a8d4", 26, 26, x, y, 0, true, z, 0.16)
		k.AnchorPoint = Vector2.new(0.5, 0.5)
		stroke(k, "#f9a8d4", 2, 0.6)
	end
	for c = 1, cols - 1 do
		line(c * cw - 1, 0, 2, h)
		for r = 0, rows - 1 do
			knob(c * cw + (if (c + r) % 2 == 0 then 9 else -9), r * ch + ch / 2)
		end
	end
	for r = 1, rows - 1 do
		line(0, r * ch - 1, w, 2)
		for c = 0, cols - 1 do
			knob(c * cw + cw / 2, r * ch + (if (c + r) % 2 == 0 then -9 else 9))
		end
	end
	local edge = Instance.new("UIStroke")
	edge.Color = hex("#ec4899")
	edge.Thickness = 3
	edge.Transparency = 0.3
	edge.Parent = root
	return root
end

return Creatures
