--!strict
-- Efeitos das habilidades desenhados à mão, portados do canvas do LitoBall original
-- (js/skills/speedster.js, snakeTackle.js, curveShot.js, powers.js e entities.js), com o brilho
-- neon das referências do eduardo. Nada aqui usa imagem: são só traços, arcos, discos e partículas.

local Draw = require(script.Parent:WaitForChild("Draw"))
local Effects = require(script.Parent.Parent:WaitForChild("Effects"))

type Pt = Draw.Pt
type Canvas = Draw.Canvas

local SkillFx = {}

export type PlayerInfo = { x: number, y: number, mode: number, dirX: number, dirY: number, tint: boolean? }
export type FrameData = {
	now: number,
	dt: number,
	bx: number,
	by: number,
	bvx: number,
	bvy: number,
	bmode: number,
	elev: number, -- altura do chapéu já em pixels de tela
	players: { PlayerInfo },
	previewKind: number,
	ballTint: boolean?, -- efeito da bola veio de uma habilidade copiada (roxo)
	preview: { number }, -- pontos da curva (x, y, ...) ou (x0, y0, cx, cy, x1, y1) da Visão
}

local R = 22 -- raio do jogador
local BR = 9.5 -- raio da bola
local P = { left = 120, right = 880, top = 65, bottom = 535 }

local under: Canvas -- no gramado, abaixo dos jogadores
local over: Canvas -- por cima dos jogadores
local canvasFrame: Frame
local canvasX = 0
local puzzleLayer: Frame
local targetLabel: TextLabel
local flashFrame: Frame

-- listas de efeitos com vida própria
type Claw = { x: number, y: number, angle: number, scale: number, life: number, maxLife: number, tint: boolean? }
type After = { x: number, y: number, angle: number, life: number, maxLife: number, color: string, tint: boolean? }
type Ribbon = { pts: { Pt }, gold: boolean, life: number, maxLife: number, tint: boolean? }
type Burst = { x: number, y: number, angle: number, life: number, maxLife: number, tint: boolean? }
type Snake = { sx: number, sy: number, dx: number, dy: number, t: number, trail: { Pt }, hit: boolean, tint: boolean? }
type Impact = { x: number, y: number, life: number, maxLife: number, color: string, glow: string }

local claws: { Claw } = {}
local afters: { After } = {}
local ribbons: { Ribbon } = {}
local bursts: { Burst } = {}
local snakes: { Snake } = {}
local impacts: { Impact } = {}
type Tongue = { sx: number, sy: number, tx: number, ty: number, t: number }
local tongues: { Tongue } = {}
-- liga/desliga o tom roxo da cópia nas duas camadas
local function T(on: boolean)
	(under :: any).tint = on;
	(over :: any).tint = on
end
local curveTrail: { Pt } = {}
local visionTrail: { Pt } = {}
local beeTrail: { Pt } = {}
local afterCooldown: { number } = {}
local phantomCooldown = 0
local lastBallMode = 0
local lastHumanMode = 0
local lastPuzzleTint = false
local lastBx, lastBy = 0, 0

-- tremor de tela e clarão
local shakeT, shakeAmp = 0, 0
local flashT, flashDur, flashAlpha = 0, 1, 0

function SkillFx.shake(amp: number, dur: number)
	shakeAmp = math.max(shakeAmp, amp)
	shakeT = math.max(shakeT, dur)
end

function SkillFx.flash(color: string, alpha: number, dur: number)
	flashFrame.BackgroundColor3 = Draw.color(color)
	flashAlpha, flashT, flashDur = alpha, dur, dur
end

---------------------------------------------------------------------------
-- Quebra-cabeça da Visão (drawVisionPuzzleOverlay): peças de 54 px com encaixes, desenhadas uma vez
---------------------------------------------------------------------------
local function buildPuzzle(parent: Instance)
	puzzleLayer = Instance.new("Frame")
	puzzleLayer.Name = "VisaoQuebraCabeca"
	puzzleLayer.BackgroundColor3 = Draw.color("#ec4899")
	puzzleLayer.BackgroundTransparency = 0.95
	puzzleLayer.BorderSizePixel = 0
	puzzleLayer.Position = UDim2.fromOffset(P.left, P.top)
	puzzleLayer.Size = UDim2.fromOffset(P.right - P.left, P.bottom - P.top)
	puzzleLayer.ZIndex = 3
	puzzleLayer.Visible = false
	puzzleLayer.Parent = parent
	local d = Draw.new(puzzleLayer, "Pecas", 3)
	d:begin()
	local size = 54
	local knob = size * 0.16
	local W, H = P.right - P.left, P.bottom - P.top
	local color, a, w = "#f9a8d4", 0.34, 1.4
	-- encaixe: lombada em curva no meio da aresta (bezierCurveTo do original)
	local function edgeH(x0: number, x1: number, y: number, bump: number)
		local len = x1 - x0
		if bump == 0 or len < size * 0.8 then
			d:line(x0, y, x1, y, w, color, a)
			return
		end
		d:line(x0, y, x0 + len * 0.36, y, w, color, a)
		d:poly(Draw.cubic(x0 + len * 0.36, y, x0 + len * 0.3, y + bump * knob * 1.6, x0 + len * 0.7, y + bump * knob * 1.6, x0 + len * 0.64, y, 8), w, color, a)
		d:line(x0 + len * 0.64, y, x1, y, w, color, a)
	end
	local function edgeV(y0: number, y1: number, x: number, bump: number)
		local len = y1 - y0
		if bump == 0 or len < size * 0.8 then
			d:line(x, y0, x, y1, w, color, a)
			return
		end
		d:line(x, y0, x, y0 + len * 0.36, w, color, a)
		d:poly(Draw.cubic(x, y0 + len * 0.36, x + bump * knob * 1.6, y0 + len * 0.3, x + bump * knob * 1.6, y0 + len * 0.7, x, y0 + len * 0.64, 8), w, color, a)
		d:line(x, y0 + len * 0.64, x, y1, w, color, a)
	end
	local row = 0
	local y = 0
	while y < H do
		local col = 0
		local x = 0
		local bottom = math.min(y + size, H)
		while x < W do
			local right = math.min(x + size, W)
			-- cada peça desenha a aresta de cima e a da esquerda (as outras vêm das vizinhas)
			local bumpTop = if row > 0 then (if (row + col) % 2 == 0 then -1 else 1) else 0
			local bumpLeft = if col > 0 then (if (row + col) % 3 == 0 then 1 else -1) else 0
			edgeH(x, right, y, bumpTop)
			edgeV(y, bottom, x, bumpLeft)
			x += size
			col += 1
		end
		y += size
		row += 1
	end
	d:finish()
end

function SkillFx.attach(canvas: Frame, cx: number)
	canvasFrame = canvas
	canvasX = cx
	buildPuzzle(canvas)
	under = Draw.new(canvas, "HabilidadesChao", 4)
	over = Draw.new(canvas, "HabilidadesTopo", 8)
	targetLabel = Instance.new("TextLabel")
	targetLabel.BackgroundTransparency = 1
	targetLabel.AnchorPoint = Vector2.new(0.5, 1)
	targetLabel.Size = UDim2.fromOffset(120, 14)
	targetLabel.Font = Enum.Font.GothamBold
	targetLabel.TextSize = 11
	targetLabel.TextColor3 = Draw.color("#fce7f3")
	targetLabel.Text = "ALVO DO PASSE"
	targetLabel.ZIndex = 9
	targetLabel.Visible = false
	targetLabel.Parent = canvas
	flashFrame = Instance.new("Frame")
	flashFrame.BorderSizePixel = 0
	flashFrame.Size = UDim2.fromScale(1, 1)
	flashFrame.ZIndex = 20
	flashFrame.Visible = false
	flashFrame.Parent = canvas
end

function SkillFx.clear()
	table.clear(claws)
	table.clear(afters)
	table.clear(ribbons)
	table.clear(bursts)
	table.clear(snakes)
	table.clear(impacts)
	table.clear(tongues)
	table.clear(curveTrail)
	table.clear(visionTrail)
	table.clear(beeTrail)
	shakeT, flashT = 0, 0
	if under then
		under:begin()
		under:finish()
		over:begin()
		over:finish()
		puzzleLayer.Visible = false
		targetLabel.Visible = false
		flashFrame.Visible = false
		canvasFrame.Position = UDim2.fromOffset(canvasX, 0)
	end
end

-- eventos que chegam do servidor (já tratados por Effects para faíscas e sons)
function SkillFx.event(e: any)
	if typeof(e) ~= "table" then
		return
	end
	if e.k == "speedster" and typeof(e.x) == "number" then
		table.insert(bursts, { x = e.x, y = e.y, angle = math.atan2(e.dy, e.dx), life = 0.42, maxLife = 0.42, tint = e.tint == true })
		SkillFx.shake(3, 0.2)
		SkillFx.flash("#ec4899", 0.22, 0.2)
	elseif e.k == "chameleon" and typeof(e.x) == "number" and typeof(e.tx) == "number" then
		table.insert(tongues, { sx = e.x, sy = e.y, tx = e.tx, ty = e.ty, t = 0 })
		SkillFx.shake(2, 0.15)
		SkillFx.flash("#a855f7", 0.22, 0.25)
	elseif e.k == "snake" and typeof(e.x) == "number" then
		table.insert(snakes, { sx = e.x, sy = e.y, dx = e.dx, dy = e.dy, t = 0, trail = {}, hit = false, tint = e.tint == true })
	elseif e.k == "sound" then
		if e.name == "curve" then
			SkillFx.shake(3, 0.16)
			SkillFx.flash("#38bdf8", 0.2, 0.16)
		elseif e.name == "phantom" then
			SkillFx.shake(2, 0.14)
			SkillFx.flash("#facc15", 0.18, 0.16)
		elseif e.name == "cannon" then
			SkillFx.shake(5, 0.22)
			SkillFx.flash("#fb923c", 0.22, 0.12)
		elseif e.name == "goal" then
			SkillFx.shake(6, 0.35)
		end
	end
end

---------------------------------------------------------------------------
-- Speedster (speedster.js): marcas de garra, onda sônica, imagens residuais, fitas e a pantera
---------------------------------------------------------------------------
local PINK, PINK_HOT, PINK_DEEP, PINK_LIGHT = "#f472b6", "#ec4899", "#9d174d", "#fbcfe8"

local function recordSpeedster(i: number, p: PlayerInfo, dt: number)
	local angle = math.atan2(p.dirY, p.dirX)
	local bx, by = -p.dirX, -p.dirY
	local sx, sy = -p.dirY, p.dirX
	afterCooldown[i] = (afterCooldown[i] or 0) - dt
	if afterCooldown[i] <= 0 then
		afterCooldown[i] = 0.045
		table.insert(afters, { x = p.x, y = p.y, angle = angle, life = 0.3, maxLife = 0.3, color = PINK_HOT, tint = p.tint })
	end
	-- fitas de energia onduladas atrás do corredor
	for k = -1, 1, 2 do
		local pts = {}
		local phase = math.random() * math.pi * 2
		for s = 0, 5 do
			local along = s * 9
			local wave = math.sin(phase + s * 1.1) * 4
			pts[s + 1] = { x = p.x + bx * (R * 0.7 + along) + sx * (k * R * 0.55 + wave), y = p.y + by * (R * 0.7 + along) + sy * (k * R * 0.55 + wave) }
		end
		table.insert(ribbons, { pts = pts, gold = math.random() < 0.22, life = 0.24, maxLife = 0.24, tint = p.tint })
	end
	if math.random() < 0.34 then
		local side = (if math.random() < 0.5 then -1 else 1) * R * 0.55
		table.insert(claws, { x = p.x + bx * (R + 10) + sx * side, y = p.y + by * (R + 10) + sy * side, angle = angle + (math.random() - 0.5) * 0.14, scale = 0.95 + math.random() * 0.25, life = 0.52, maxLife = 0.52, tint = p.tint })
	end
	for _ = 1, 2 do
		Effects.flame(p.x + bx * R * 0.9, p.y + by * R * 0.9, bx * 2.4, by * 2.4, if math.random() < 0.2 then "#fde047" elseif math.random() < 0.6 then PINK_HOT else PINK_LIGHT, 7)
	end
end

local function drawPanther(p: PlayerInfo, now: number, life: number)
	local angle = math.atan2(p.dirY, p.dirX)
	local pulse = 1 + math.sin(now * 28) * 0.06
	local ox, oy = p.x, p.y
	local k = pulse
	-- aura rosa em volta (gradiente radial imitado com discos)
	over:disc(ox, oy, R * 2.2 * k, PINK_HOT, 0.12 * life)
	over:disc(ox, oy, R * 1.6 * k, PINK, 0.16 * life)
	-- cone aerodinâmico do corpo (contorno neon)
	local cone: { Pt } = {}
	for _, seg in { Draw.quad(R * 1.85, 0, R * 0.85, -R * 1.48, -R * 1.75, -R * 0.82, 8), Draw.quad(-R * 1.75, -R * 0.82, -R * 1.05, 0, -R * 1.75, R * 0.82, 6), Draw.quad(-R * 1.75, R * 0.82, R * 0.85, R * 1.48, R * 1.85, 0, 8) } do
		for _, pt in seg do
			table.insert(cone, pt)
		end
	end
	over:neon(Draw.xf(cone, ox, oy, angle, k), 2.4, PINK_HOT, "#ffe4e6", 0.8 * life, true)
	-- cabeça da pantera: focinho, orelhas pontudas para trás e crina veloz
	local head: { Pt } = {
		{ x = R * 2.02, y = 0 },
		{ x = R * 1.32, y = -R * 0.36 },
		{ x = R * 0.65, y = -R * 0.72 },
		{ x = -R * 0.38, y = -R * 1.32 },
		{ x = R * 0.04, y = -R * 0.56 },
		{ x = -R * 1.25, y = -R * 0.62 },
		{ x = -R * 0.65, y = -R * 0.18 },
		{ x = -R * 1.52, y = 0 },
		{ x = -R * 0.65, y = R * 0.18 },
		{ x = -R * 1.25, y = R * 0.62 },
		{ x = R * 0.04, y = R * 0.56 },
		{ x = -R * 0.38, y = R * 1.32 },
		{ x = R * 0.65, y = R * 0.72 },
		{ x = R * 1.32, y = R * 0.36 },
	}
	-- "preenchimento" escuro da cabeça (elipse por baixo do contorno)
	local hc = Draw.xf({ { x = R * 0.55, y = 0 } }, ox, oy, angle, k)[1]
	over:disc(hc.x, hc.y, R * 1.2 * k, PINK_DEEP, 0.45 * life, R * 0.75 * k, angle)
	over:neon(Draw.xf(head, ox, oy, angle, k), 2.1, "#fda4af", "#fff1f2", 0.95 * life, true)
	-- olhos felinos dourados
	for _, sgn in { -1, 1 } do
		local e = Draw.xf({ { x = R * 0.92, y = sgn * R * 0.34 } }, ox, oy, angle, k)[1]
		over:disc(e.x, e.y, 7, "#f59e0b", 0.35 * life, 4, angle - sgn * 0.35)
		over:disc(e.x, e.y, 5, "#fef08a", life, 2.4, angle - sgn * 0.35)
	end
	-- presas brilhando na linha do focinho
	local fang = Draw.xf(Draw.quad(R * 1.48, -R * 0.58, R * 2.15, -R * 0.28, R * 2.38, 0, 6), ox, oy, angle, k)
	local fang2 = Draw.xf(Draw.quad(R * 2.38, 0, R * 2.15, R * 0.28, R * 1.48, R * 0.58, 6), ox, oy, angle, k)
	over:poly(fang, 1.6, "#fef08a", 0.85 * life)
	over:poly(fang2, 1.6, "#fef08a", 0.85 * life)
end

local function drawSpeedsterLists(dt: number)
	for i = #claws, 1, -1 do
		local c = claws[i]
		T(c.tint == true)
		c.life -= dt
		if c.life <= 0 then
			table.remove(claws, i)
			continue
		end
		local a = c.life / c.maxLife * 0.9
		for k = -1, 1 do
			local yOff = k * 6.5
			local reach = if k == 0 then 15 else 12
			local pts = Draw.xf(Draw.quad(-reach, yOff - k * 1.2, 0, yOff + k * 1.4, reach, yOff, 5), c.x, c.y, c.angle, c.scale)
			under:poly(pts, 3.2, "#be185d", a)
			under:poly(pts, 1.4, if k == 0 then "#fef08a" else "#fecdd3", a)
		end
	end
	for i = #bursts, 1, -1 do
		local b = bursts[i]
		T(b.tint == true)
		b.life -= dt
		if b.life <= 0 then
			table.remove(bursts, i)
			continue
		end
		local p = 1 - b.life / b.maxLife
		local alpha = (1 - p) ^ 1.3
		local ringR = R + p * 56
		local c, s = math.cos(b.angle), math.sin(b.angle)
		local cx, cy = b.x - c * p * 12, b.y - s * p * 12
		over:ellipseLine(cx, cy, ringR * 0.72, ringR * 1.05, b.angle, 4 * (1 - p) + 1.2, "#fb7185", alpha * 0.85)
		local cone = Draw.xf(Draw.quad(R * 0.6 - p * 18, -ringR * 0.85, R * 1.35, 0, R * 0.6 - p * 18, ringR * 0.85, 8), b.x, b.y, b.angle)
		over:poly(cone, 2.4, "#fef08a", alpha * 0.68)
	end
	for i = #afters, 1, -1 do
		local a = afters[i]
		T(a.tint == true)
		a.life -= dt
		if a.life <= 0 then
			table.remove(afters, i)
			continue
		end
		local alpha = a.life / a.maxLife * 0.42
		under:disc(a.x, a.y, R + 1, a.color, alpha)
		local spike = Draw.xf({ { x = -R * 0.5, y = -R * 0.78 }, { x = -R * 1.75, y = 0 }, { x = -R * 0.5, y = R * 0.78 } }, a.x, a.y, a.angle)
		under:poly(spike, 2, "#fda4af", alpha * 1.4, true)
	end
	for i = #ribbons, 1, -1 do
		local r = ribbons[i]
		T(r.tint == true)
		r.life -= dt
		if r.life <= 0 then
			table.remove(ribbons, i)
			continue
		end
		local alpha = r.life / r.maxLife * 0.88
		under:neon(r.pts, 4.5, if r.gold then "#f59e0b" else PINK_HOT, if r.gold then "#fef9c3" else "#ffe4e6", alpha)
	end
end

---------------------------------------------------------------------------
-- Bote da Serpente (snakeTackle.js): corpo em S com brilho, cabeça com presas e onda de impacto
---------------------------------------------------------------------------
local function drawSerpent(ox: number, oy: number, angle: number, length: number, height: number, alpha: number, jaw: number, now: number)
	local body = Draw.cubic(0, 0, length * 0.28, -height * 0.42, length * 0.58, height * 0.42, length * 0.88, -height * 0.06, 18)
	-- ondulação viva no corpo
	for i, pt in body do
		pt.y += math.sin(now * 18 - i * 0.6) * 2.2 * (1 - i / #body)
	end
	local world = Draw.xf(body, ox, oy, angle)
	over:poly(world, height * 0.5, "#a855f7", alpha * 0.18)
	over:poly(world, height * 0.34, "#c4b5fd", alpha * 0.85)
	over:poly(world, height * 0.24, "#1f162b", alpha)
	-- escamas roxas brilhando ao longo das costas
	for i = 2, #world - 1, 2 do
		over:disc(world[i].x, world[i].y, height * 0.06, "#a855f7", alpha * 0.8)
	end
	-- cabeça triangular com mandíbula aberta
	local hx, hy = length * 0.9, -height * 0.06
	local top: { Pt } = { { x = hx - 10, y = hy - height * 0.14 }, { x = hx + 22, y = hy - jaw * 6 }, { x = hx - 2, y = hy } }
	local bottom: { Pt } = { { x = hx - 2, y = hy }, { x = hx + 20, y = hy + jaw * 8 }, { x = hx - 8, y = hy + height * 0.16 } }
	local hcw = Draw.xf({ { x = hx + 2, y = hy } }, ox, oy, angle)[1]
	over:disc(hcw.x, hcw.y, 15, "#2e1065", alpha, 9, angle)
	over:neon(Draw.xf(top, ox, oy, angle), 2.5, "#c084fc", "#f5f3ff", alpha, true)
	over:neon(Draw.xf(bottom, ox, oy, angle), 2.5, "#c084fc", "#f5f3ff", alpha, true)
	if jaw > 0.2 then
		-- presas
		local f1 = Draw.xf({ { x = hx + 14, y = hy - jaw * 4 }, { x = hx + 15, y = hy + 2 } }, ox, oy, angle)
		local f2 = Draw.xf({ { x = hx + 10, y = hy - jaw * 3 }, { x = hx + 11, y = hy + 3 } }, ox, oy, angle)
		over:poly(f1, 1.6, "#ffffff", alpha)
		over:poly(f2, 1.6, "#ffffff", alpha)
	end
	local eye = Draw.xf({ { x = hx + 6, y = hy - 4 } }, ox, oy, angle)[1]
	over:disc(eye.x, eye.y, 4.5, "#f0abfc", alpha * 0.4)
	over:disc(eye.x, eye.y, 3, "#fdf4ff", alpha)
end

local function drawSnakes(dt: number, now: number, owner: PlayerInfo?)
	for i = #snakes, 1, -1 do
		local s = snakes[i]
		T(s.tint == true)
		s.t += dt
		local t = s.t
		if t > 0.62 then
			table.remove(snakes, i)
			continue
		end
		local angle = math.atan2(s.dy, s.dx)
		local range = 130
		local ax, ay = if owner then owner.x else s.sx, if owner then owner.y else s.sy
		if t < 0.25 then
			table.insert(s.trail, { x = ax, y = ay })
		end
		-- rastro roxo no gramado
		for j = 2, #s.trail do
			local f = j / #s.trail
			local a = s.trail[j - 1]
			local b = s.trail[j]
			under:line(a.x, a.y, b.x, b.y, 6 + f * 14, "#a855f7", f * 0.55 * math.clamp(1 - (t - 0.3) / 0.32, 0, 1))
		end
		local phase, prog
		if t < 0.16 then
			phase, prog = "lunge", t / 0.16
		elseif t < 0.32 then
			phase, prog = "strike", (t - 0.16) / 0.16
		else
			phase, prog = "fade", (t - 0.32) / 0.3
		end
		local ox = if phase == "lunge" then s.sx - s.dx * 10 else ax - s.dx * 26
		local oy = if phase == "lunge" then s.sy - s.dy * 10 else ay - s.dy * 26
		local length, height, alpha, jaw = range, 74, 0.94, 0
		if phase == "lunge" then
			length = 72 + prog * (range - 30)
			height = 50 + prog * 34
			alpha = 0.96
			jaw = prog
		elseif phase == "strike" then
			length = range + 22 - math.sin(prog * math.pi) * 8
			height = 84
			alpha = 0.98
			jaw = 1 - prog * 0.7
		else
			length = range * 0.92
			height = 86
			alpha = math.max(0, 1 - prog)
			jaw = 0.3
		end
		drawSerpent(ox, oy, angle, length, height, alpha, jaw, now)
		if phase ~= "fade" and math.random() < 0.8 then
			local d = math.random() * length * 0.9
			Effects.flame(ox + s.dx * d, oy + s.dy * d, -s.dx * 1.4, -s.dy * 1.4, if math.random() < 0.5 then "#a855f7" else "#7c3aed", 9)
		end
		-- onda de impacto da mordida
		if phase ~= "lunge" then
			local wp = if phase == "strike" then prog * 0.6 else 0.6 + prog * 0.4
			local rx, ry = ax + s.dx * (R + 18), ay + s.dy * (R + 18)
			over:neonRing(rx, ry, 18 + wp * 44, 3.5, "#d8b4fe", math.max(0, 1 - wp) * 0.85)
		end
		if not s.hit and t >= 0.16 then
			s.hit = true
			SkillFx.shake(5, 0.22)
			SkillFx.flash("#a855f7", 0.24, 0.18)
		end
	end
end

---------------------------------------------------------------------------
-- Curva Impossível (curveShot.js): espiral de energia, prévia tracejada e fita de vórtice no voo
---------------------------------------------------------------------------
local function gradCurve(t: number): string
	return if t < 0.45 then "#38bdf8" elseif t < 0.8 then "#a855f7" else "#facc15"
end

local function drawCurveCharge(p: PlayerInfo, d: FrameData)
	local now = d.now
	local spin = now * 1000 / 180
	for k = 0, 1 do
		local a0 = spin + k * math.pi
		over:arc(d.bx, d.by, BR + 9, a0, a0 + math.pi * 0.72, 2.6, if k == 0 then "#38bdf8" else "#c084fc", 1, true)
	end
	over:arc(p.x, p.y, R + 7, -spin, -spin + math.pi * 1.15, 2.2, "#38bdf8", 0.72)
	if d.previewKind == 1 and #d.preview >= 4 then
		local pts: { Pt } = {}
		for i = 1, #d.preview - 1, 2 do
			table.insert(pts, { x = d.preview[i], y = d.preview[i + 1] })
		end
		under:poly(pts, 7, "#38bdf8", 0.12)
		under:dashed(pts, 3.2, gradCurve, 8, 7, -(now * 1000 / 26) % 30, 0.92)
		-- pontos percorrendo a curva
		local phase = (now * 1000 / 420) % 1
		for j = 0, 2 do
			local f = ((j / 3 + phase) % 1) * (#pts - 1)
			local idx = math.floor(f) + 1
			local pt = pts[idx]
			if pt then
				under:disc(pt.x, pt.y, 4, "#e0f2fe", 1)
			end
		end
		local last = pts[#pts]
		local pulse = 10 + math.sin(now * 1000 / 110) * 2.5
		over:neonRing(last.x, last.y, pulse, 2.2, "#fde047", 1)
		over:disc(last.x, last.y, 3.2, "#fef08a", 1)
	end
end

local function drawRibbonTrail(trail: { Pt }, c1: string, c2: string, core: string, wMax: number, fade: number)
	for i = 2, #trail do
		local a = trail[i - 1]
		local b = trail[i]
		local t = i / #trail
		if math.abs(b.x - a.x) + math.abs(b.y - a.y) > 60 then
			continue -- salto da bola (lançamento ou reposição): não liga os pontos
		end
		under:line(a.x, a.y, b.x, b.y, (4 + t * wMax) * 1.8, c1, t * 0.18 * fade)
		under:line(a.x, a.y, b.x, b.y, 4 + t * wMax, if i % 2 == 0 then c1 else c2, t * 0.72 * fade)
		under:line(a.x, a.y, b.x, b.y, 1.5 + t * wMax * 0.32, core, t * 0.62 * fade)
	end
end

---------------------------------------------------------------------------
-- Drible da Abelha (drawBeeHoneycombAura): asas vibrando e favos girando em volta da bola
---------------------------------------------------------------------------
local function drawBee(x: number, y: number, elev: number, now: number)
	local ms = now * 1000
	local pulse = 0.55 + math.sin(ms / 70) * 0.25
	local hexSize = 14 + (elev / 92) * 5
	local wing = math.sin(ms / 22) * 0.45
	-- asas translúcidas batendo (elipses cheias + contorno)
	for _, sgn in { -1, 1 } do
		local rot = sgn * (0.55 - wing)
		local lx, ly = sgn * 14, -12
		local cx = x + lx * math.cos(rot) - ly * math.sin(rot)
		local cy = y + lx * math.sin(rot) + ly * math.cos(rot)
		over:disc(cx, cy, 16, "#fef08a", 0.5 * pulse + 0.15, 7, sgn * 0.3 + rot)
		over:ellipseLine(cx, cy, 16, 7, sgn * 0.3 + rot, 1.4, "#facc15", 0.9)
	end
	-- favos de mel hexagonais
	local offs = {
		{ 0, 0 },
		{ -1.5, -0.86 },
		{ 1.5, -0.86 },
		{ -1.5, 0.86 },
		{ 1.5, 0.86 },
		{ 0, -1.73 },
		{ 0, 1.73 },
	}
	for _, o in offs do
		local hx, hy = x + o[1] * hexSize * 0.85, y + o[2] * hexSize * 0.85
		local pts = table.create(6)
		for s = 0, 5 do
			local ang = math.pi / 3 * s + ms / 1800
			pts[s + 1] = { x = hx + math.cos(ang) * hexSize * 0.72, y = hy + math.sin(ang) * hexSize * 0.72 }
		end
		over:poly(pts, 1.6, "#facc15", 0.72, true)
		over:poly(pts, 4, "#eab308", 0.12, true)
	end
end

---------------------------------------------------------------------------
-- Auras de Pistola, Domínio, Águia, Artilheiro e Ego (drawSkillAuras)
---------------------------------------------------------------------------
local function drawAuras(p: PlayerInfo, now: number)
	local ms = now * 1000
	local m = p.mode
	if m == 11 then
		local pulse = 0.6 + math.sin(ms / 90) * 0.25
		for k = 0, 11 do
			local a0 = k / 12 * math.pi * 2 + ms / 900
			over:arc(p.x, p.y, R + 7, a0, a0 + math.pi * 2 / 12 * 0.6, 2.6, "#fb923c", pulse, true)
		end
	elseif m == 12 then
		local prog = (ms / 450) % 1
		over:neonRing(p.x, p.y, R + 10 + prog * 34, 3, "#34d399", (1 - prog) * 0.85)
	elseif m == 4 then
		local reach = R + BR + 36
		local pulse = 0.55 + math.sin(ms / 120) * 0.18
		for k = 0, 17 do
			local a0 = k / 18 * math.pi * 2
			over:arc(p.x, p.y, reach, a0, a0 + math.pi * 2 / 18 * 0.55, 2, "#38bdf8", pulse)
		end
	elseif m == 5 then
		local rot = ms / 520
		local r = R + 13
		over:arc(p.x, p.y, r, 0, math.pi * 2, 2.2, "#fb7185", 1, true)
		for k = 0, 3 do
			local a = rot + math.pi / 2 * k
			over:line(p.x + math.cos(a) * (r - 5), p.y + math.sin(a) * (r - 5), p.x + math.cos(a) * (r + 5), p.y + math.sin(a) * (r + 5), 2.2, "#fb7185", 1)
		end
	elseif m == 2 then
		local pulse = math.sin(ms / 85) * 2.8
		over:disc(p.x, p.y, R + 13 + pulse, "#f59e0b", 0.24)
		over:neonRing(p.x, p.y, R + 8 + pulse, 3, "#fbbf24", 1)
	end
end

---------------------------------------------------------------------------
-- Camaleão (copiar habilidade): camaleão roxo que muda de tom, agarrado ao lado do jogador,
-- e a língua que vai até o adversário para "pegar" a habilidade dele
---------------------------------------------------------------------------
local CHAMELEON_TONES = { "#a855f7", "#c084fc", "#7c3aed", "#d946ef", "#8b5cf6" }

local function tone(now: number, offset: number): string
	local i = math.floor(now * 6 + offset) % #CHAMELEON_TONES + 1
	return CHAMELEON_TONES[i]
end

local function drawChameleon(cx: number, cy: number, angle: number, scale: number, now: number, alpha: number, mouthOpen: number)
	local function X(pts: { Pt }): { Pt }
		return Draw.xf(pts, cx, cy, angle, scale)
	end
	local function P1(x: number, y: number): Pt
		return X({ { x = x, y = y } })[1]
	end
	-- rabo enrolado em espiral (marca registrada do camaleão)
	local spiral: { Pt } = {}
	for i = 0, 22 do
		local t = i / 22
		local a = t * math.pi * 3.2 + 0.4
		local r = 13 * (1 - t) + 2.5
		spiral[i + 1] = { x = -22 - math.cos(a) * r, y = 6 + math.sin(a) * r * 0.9 }
	end
	table.insert(spiral, 1, { x = -14, y = 2 })
	over:poly(X(spiral), 7 * scale, "#4c1d95", alpha * 0.5)
	over:poly(X(spiral), 4.5 * scale, tone(now, 2), alpha)
	-- patas agarradas (passinhos alternados)
	local step = math.sin(now * 10) * 2.5
	for k, leg in { { 10, 1 }, { 10, -1 }, { -8, 1 }, { -8, -1 } } do
		local lx = leg[1] + (if k % 2 == 0 then step else -step)
		local a0 = P1(lx, leg[2] * 6)
		local a1 = P1(lx + 4, leg[2] * 14)
		over:line(a0.x, a0.y, a1.x, a1.y, 3.4 * scale, "#6d28d9", alpha)
		over:disc(a1.x, a1.y, 2.6 * scale, "#c4b5fd", alpha)
	end
	-- corpo com faixas que trocam de cor (camuflagem)
	local body = P1(0, 0)
	over:disc(body.x, body.y, 20 * scale, "#3b0764", alpha * 0.55, 12.5 * scale, angle)
	over:disc(body.x, body.y, 18 * scale, tone(now, 0), alpha, 11 * scale, angle)
	for s = -1, 1 do
		local sp = P1(s * 7, -1)
		over:disc(sp.x, sp.y, 2.4 * scale, tone(now, s + 3), alpha * 0.9, 7 * scale, angle + math.pi / 2)
	end
	-- crista nas costas
	local crest = X({ { x = -12, y = -9 }, { x = -6, y = -14 }, { x = 0, y = -10 }, { x = 6, y = -14 }, { x = 12, y = -9 } })
	over:poly(crest, 2.2 * scale, "#e9d5ff", alpha)
	-- cabeça com capacete pontudo
	local head = P1(20, -2)
	over:disc(head.x, head.y, 11 * scale, tone(now, 1), alpha, 9 * scale, angle)
	local casque = X({ { x = 13, y = -8 }, { x = 18, y = -17 }, { x = 26, y = -7 } })
	over:neon(casque, 2 * scale, "#c084fc", "#f5f3ff", alpha, true)
	-- boca (abre quando a língua sai)
	local m0 = P1(24, 2 - mouthOpen * 2)
	local m1 = P1(31, 1)
	over:line(m0.x, m0.y, m1.x, m1.y, 1.6 * scale, "#2e1065", alpha)
	-- olho grande girando para todos os lados
	local eye = P1(23, -4)
	over:disc(eye.x, eye.y, 5.5 * scale, "#f5f3ff", alpha)
	over:ring(eye.x, eye.y, 5.5 * scale, 1.5 * scale, "#6d28d9", alpha)
	local look = now * 3.4
	local pupil = P1(23 + math.cos(look) * 2.2, -4 + math.sin(look * 1.3) * 2.2)
	over:disc(pupil.x, pupil.y, 2.3 * scale, "#1e1b4b", alpha)
end

local function drawTongues(dt: number, now: number)
	for i = #tongues, 1, -1 do
		local tg = tongues[i]
		tg.t += dt
		local t = tg.t
		if t > 0.75 then
			table.remove(tongues, i)
			continue
		end
		-- vai em 0,22 s, segura um instante e volta
		local reach = if t < 0.22 then t / 0.22 elseif t < 0.36 then 1 else math.max(0, 1 - (t - 0.36) / 0.3)
		local dx, dy = tg.tx - tg.sx, tg.ty - tg.sy
		local ex, ey = tg.sx + dx * reach, tg.sy + dy * reach
		local wave = math.sin(now * 40) * 3 * (1 - reach)
		local nx, ny = -dy, dx
		local nl = math.max(0.001, math.sqrt(nx * nx + ny * ny))
		nx, ny = nx / nl, ny / nl
		local pts: { Pt } = {}
		for k = 0, 8 do
			local f = k / 8
			local w = math.sin(f * math.pi) * wave
			pts[k + 1] = { x = tg.sx + (ex - tg.sx) * f + nx * w, y = tg.sy + (ey - tg.sy) * f + ny * w }
		end
		over:neon(pts, 4, "#e879f9", "#fdf4ff", 1)
		over:disc(ex, ey, 7, "#f0abfc", 1)
		over:disc(ex, ey, 4, "#fdf4ff", 1)
		if t >= 0.22 and t < 0.25 then
			Effects.spark(tg.tx, tg.ty, "#c084fc", 14, 1.2)
			Effects.ring(tg.tx, tg.ty, "#a855f7", 16, 80, 0.4)
		end
		-- camaleão aparece grande no momento da cópia
		drawChameleon(tg.sx - dx * 0.0, tg.sy - 34, math.atan2(dy, dx), 1.25, now, math.clamp(1 - (t - 0.5) / 0.25, 0, 1), reach)
	end
end

---------------------------------------------------------------------------
-- Quadro a quadro
---------------------------------------------------------------------------
function SkillFx.frame(d: FrameData)
	local now, dt = d.now, math.min(d.dt, 0.05)
	under:begin()
	over:begin()

	local human = d.players[1]
	local humanMode = if human then human.mode else 0

	-- Visão de Campo: quebra-cabeça só para quem usa, anel na bola e prévia do passe
	local vision = humanMode == 3
	puzzleLayer.Visible = vision
	local puzzleTint = human ~= nil and human.tint == true
	if puzzleTint ~= lastPuzzleTint then
		-- quebra-cabeça copiado pelo Camaleão fica roxo
		lastPuzzleTint = puzzleTint
		puzzleLayer.BackgroundColor3 = Draw.color(if puzzleTint then "#a855f7" else "#ec4899")
		for _, f in puzzleLayer:GetDescendants() do
			if f:IsA("Frame") then
				f.BackgroundColor3 = Draw.color(if puzzleTint then "#c084fc" else "#f9a8d4")
			end
		end
	end
	if vision and lastHumanMode ~= 3 then
		SkillFx.flash("#ec4899", 0.3, 0.35)
		SkillFx.shake(2, 0.14)
	end
	targetLabel.Visible = false
	if vision then
		T(human ~= nil and human.tint == true)
		under:ring(d.bx, d.by, BR + 12, 1.4, "#f9a8d4", 0.35)
		if d.previewKind == 2 and #d.preview >= 6 then
			local pv = d.preview
			local pts = Draw.quad(pv[1], pv[2], pv[3], pv[4], pv[5], pv[6], 18)
			under:poly(pts, 9, "#f472b6", 0.48)
			under:dashed(pts, 2.2, function()
				return "#fbcfe8"
			end, 4, 7, -(now * 40) % 11, 0.86)
			under:ring(pv[5], pv[6], R + 13, 2.5, "#f9a8d4", 0.9)
			targetLabel.Visible = true
			targetLabel.Position = UDim2.fromOffset(pv[5], pv[6] - R - 17)
		end
	end
	lastHumanMode = humanMode

	-- jogadores: Speedster, curva armada, auras
	for i, p in d.players do
		T(p.tint == true)
		if p.mode == 1 then
			recordSpeedster(i, p, dt)
		end
		if p.mode == 6 then
			drawCurveCharge(p, d)
		end
		drawAuras(p, now)
		-- Drible da Abelha: sombras douradas de quem dribla
		if p.mode == 7 then
			phantomCooldown -= dt
			if phantomCooldown <= 0 then
				phantomCooldown = 0.05
				table.insert(afters, { x = p.x, y = p.y, angle = math.atan2(p.dirY, p.dirX), life = 0.32, maxLife = 0.32, color = "#fde047", tint = p.tint })
			end
		end
	end
	drawSpeedsterLists(dt)
	for _, p in d.players do
		T(p.tint == true)
		if p.mode == 1 then
			drawPanther(p, now, 1)
		elseif p.mode == 13 then
			-- cópia guardada: aura roxa e o camaleão agarrado ao lado do jogador
			over:disc(p.x, p.y, R + 12, "#7c3aed", 0.16)
			over:neonRing(p.x, p.y, R + 7 + math.sin(now * 8) * 2, 2.6, tone(now, 0), 0.9)
			local ang = math.atan2(p.dirY, p.dirX)
			drawChameleon(p.x - p.dirY * 30, p.y + p.dirX * 30 - 6, ang, 0.8, now, 1, 0)
		end
	end
	T(false)
	drawTongues(dt, now)

	T(d.ballTint == true)
	-- bola: rastros de vórtice (curva), passe da Visão e chapéu da abelha
	local bmode = d.bmode
	local by = d.by - d.elev
	if bmode == 2 then
		table.insert(curveTrail, { x = d.bx, y = d.by })
		while #curveTrail > 26 do
			table.remove(curveTrail, 1)
		end
	elseif #curveTrail > 0 then
		if lastBallMode == 2 then
			table.insert(impacts, { x = lastBx, y = lastBy, life = 0.3, maxLife = 0.3, color = "#7dd3fc", glow = "#a855f7" })
		end
		table.remove(curveTrail, 1)
		if #curveTrail > 0 then
			table.remove(curveTrail, 1)
		end
	end
	drawRibbonTrail(curveTrail, "#38bdf8", "#a855f7", "#f0f9ff", 14, 1)
	if bmode == 2 then
		local rot = now * 1000 / 95
		over:arc(d.bx, d.by, BR + 7, rot, rot + math.pi * 0.85, 2.6, "#7dd3fc", 1, true)
		over:arc(d.bx, d.by, BR + 11, rot + math.pi, rot + math.pi * 1.85, 2.6, "#c084fc", 1, true)
	end
	if bmode == 6 then
		table.insert(visionTrail, { x = d.bx, y = d.by })
		while #visionTrail > 22 do
			table.remove(visionTrail, 1)
		end
	elseif #visionTrail > 0 then
		table.remove(visionTrail, 1)
	end
	drawRibbonTrail(visionTrail, "#ec4899", "#f9a8d4", "#fff1f7", 16, 1)
	if bmode == 5 then
		table.insert(beeTrail, { x = d.bx, y = by })
		while #beeTrail > 16 do
			table.remove(beeTrail, 1)
		end
		drawBee(d.bx, by, d.elev, now)
		if math.random() < 0.6 then
			Effects.flame(d.bx, by + 4, -d.bvx * 0.3, -d.bvy * 0.3, if math.random() < 0.5 then "#facc15" else "#fde68a", 6)
		end
	elseif #beeTrail > 0 then
		table.remove(beeTrail, 1)
	end
	drawRibbonTrail(beeTrail, "#facc15", "#f59e0b", "#fffbeb", 10, 1)

	for i = #impacts, 1, -1 do
		local im = impacts[i]
		im.life -= dt
		if im.life <= 0 then
			table.remove(impacts, i)
			continue
		end
		local p = 1 - im.life / im.maxLife
		over:neonRing(im.x, im.y, 12 + p * 44, 3.2, im.color, (1 - p) * 0.85)
	end

	drawSnakes(dt, now, human)

	T(false)
	lastBallMode = bmode
	lastBx, lastBy = d.bx, d.by
	under:finish()
	over:finish()

	-- tremor e clarão
	if shakeT > 0 then
		shakeT -= dt
		local a = shakeAmp * math.clamp(shakeT / 0.15, 0, 1)
		canvasFrame.Position = UDim2.fromOffset(canvasX + (math.random() - 0.5) * 2 * a, (math.random() - 0.5) * 2 * a)
		if shakeT <= 0 then
			shakeAmp = 0
			canvasFrame.Position = UDim2.fromOffset(canvasX, 0)
		end
	end
	if flashT > 0 then
		flashT -= dt
		flashFrame.Visible = flashT > 0
		flashFrame.BackgroundTransparency = 1 - flashAlpha * math.max(0, flashT) / flashDur
	end
end

return SkillFx
