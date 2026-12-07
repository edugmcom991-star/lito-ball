--!strict
-- Campo, bola e jogadores (desenho do canvas do original). Só mostra o estado que vem do servidor:
-- guarda os últimos estados e desenha interpolando entre eles para o movimento ficar suave.
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Assets = require(Shared:WaitForChild("Assets"))
local Physics = require(Shared:WaitForChild("Physics"))
local Remotes = require(Shared:WaitForChild("Remotes"))
local UI = script.Parent.Parent
local Kit = require(UI:WaitForChild("Kit"))
local Layer = require(UI:WaitForChild("Layer"))
local Client = UI.Parent
local Router = require(Client:WaitForChild("Router"))
local State = require(Client:WaitForChild("State"))
local Controls = require(Client:WaitForChild("Controls"))
local Effects = require(Client:WaitForChild("Effects"))
local Creatures = require(UI:WaitForChild("Creatures"))

local Arena = {}

-- O canvas de 1000x600 ocupa a altura toda da área 1280x720 (como no CSS: 1200x720, centralizado)
local CANVAS_SCALE = 1.2
local CANVAS_X = (1280 - 1000 * CANVAS_SCALE) / 2

local TICK_RATE = 60
local RENDER_DELAY = 0.06 -- segundos de atraso para sempre ter dois estados para interpolar

type Snap = { tick: number, data: { number } }

local function circle(parent: Instance, d: number, color: string, alpha: number?, z: number?): Frame
	local f = Kit.fill(color, alpha or 1, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(d, d), ZIndex = z or 1, Parent = parent })
	Kit.corner(f, 999)
	return f
end

type PlayerView = { root: Frame, ring: UIStroke, ringFrame: Frame, idle: Frame, disc: Frame, number: TextLabel, aura: Frame, auraStroke: UIStroke, glow: Frame }

-- Cor de cada estado de habilidade (códigos enviados pelo servidor)
local MODE_COLORS = {
	[1] = "#f43f5e", -- Speedster
	[2] = "#f59e0b", -- Despertar do Ego
	[3] = "#f9a8d4", -- Visão de Campo
	[4] = "#38bdf8", -- Salto de Águia
	[5] = "#fb7185", -- Instinto de Artilheiro
	[6] = "#38bdf8", -- Curva armada
	[7] = "#facc15", -- Drible da Abelha
	[8] = "#a855f7", -- Bote da Serpente
	[9] = "#c084fc", -- preso na WEB
	[10] = "#22d3ee", -- Toque e Passa
	[11] = "#fb923c", -- Chute de Pistola armado
	[12] = "#34d399", -- Domínio Perfeito
} :: { [number]: string }

-- rastro deixado no chão por quem está em arrancada
local MODE_TRAIL = { [1] = true, [2] = true, [7] = true, [8] = true, [10] = true } :: { [number]: boolean }

local BALL_COLORS = {
	[1] = "#fde047",
	[2] = "#38bdf8",
	[3] = "#fb7185",
	[4] = "#fb923c",
	[5] = "#facc15",
	[6] = "#ec4899",
} :: { [number]: string }

-- tamanho do rastro da bola por estado (curva e Visão deixam um rastro bem mais longo)
local TRAIL_LEN = { [1] = 8, [2] = 18, [3] = 10, [4] = 10, [5] = 8, [6] = 16 } :: { [number]: number }
local ELEVATION_VISUAL = 2.2 -- o chapéu da Abelha sobe mais na tela para ficar claro que passa por cima

-- Player.draw(): sombra, anel, disco com relevo, borda escura e número
local function playerView(parent: Instance, color: string, number: number): PlayerView
	local R = Physics.C.playerRadius
	local root = Kit.box({ AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(R * 2 + 14, R * 2 + 14), ZIndex = 5, Parent = parent })
	local shadow = circle(root, (R + 1) * 2, "#000000", 0.4, 1)
	shadow.Position = UDim2.new(0.5, 0, 0.5, 3)
	-- aura das habilidades (brilho suave + anel colorido)
	local glow = circle(root, (R + 12) * 2, "#ffffff", 0, 1)
	glow.Visible = false
	local aura = circle(root, (R + 8) * 2, "#ffffff", 0, 2)
	local auraStroke = Kit.stroke(aura, "#ffffff", 3, 0.9) :: UIStroke
	aura.Visible = false
	-- anel discreto (sem chute) e anel de chute com brilho
	local idle = circle(root, (R + 1.5) * 2, "#ffffff", 0, 2)
	Kit.stroke(idle, "#ffffff", 1.5, 0.2)
	local ringFrame = circle(root, (R + 4.5) * 2, "#ffffff", 0, 2)
	local ring = Kit.stroke(ringFrame, "#ffffff", 3.5, 1) :: UIStroke
	ringFrame.Visible = false
	local disc = circle(root, R * 2, color, 1, 3)
	-- relevo 3D: luz no alto à esquerda, sombra embaixo
	local shade = circle(disc, R * 2, "#ffffff", 1, 4)
	Kit.gradient(shade, { { 0, "#ffffff", 0.35 }, { 0.55, "#ffffff", 0 }, { 1, "#000000", 0.35 } }, 150)
	Kit.stroke(disc, "#181b20", 3.2, 1)
	local num = Kit.text({ text = tostring(number), size = math.floor(R * 0.95), weight = 800, color = "#ffffff", x = "Center" }, { Size = UDim2.fromScale(1, 1), ZIndex = 6, Parent = disc })
	Kit.new("UIStroke", { Color = Kit.hex("#0f1419"), Transparency = 0.15, Thickness = 2.4 / 2, Parent = num })
	return { root = root, ring = ring, ringFrame = ringFrame, idle = idle, disc = disc, number = num, aura = aura, auraStroke = auraStroke, glow = glow }
end

type BallView = { root: Frame, trail: { Frame }, body: Frame, shadow: Frame, halo: Frame, haloStroke: UIStroke }

-- Ball.draw(): sombra deslocada, rastro, bola com degradê, contorno e miolo escuro
local function ballView(parent: Instance): BallView
	local R = Physics.C.ballRadius
	local trail = {}
	for i = 1, 18 do
		local t = circle(parent, R * 2, "#ffffff", 0, 6)
		t.Visible = false
		table.insert(trail, t)
	end
	local root = Kit.box({ AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(R * 2 + 8, R * 2 + 8), ZIndex = 7, Parent = parent })
	local shadow = circle(root, R * 2, "#000000", 0.35, 1)
	shadow.Position = UDim2.new(0.5, 2, 0.5, 3)
	-- corpo da bola separado da sombra: no chapéu (Drible da Abelha) ele sobe e a sombra fica no chão
	local body = Kit.box({ AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(R * 2, R * 2), ZIndex = 2, Parent = root })
	local scale = Kit.new("UIScale", { Parent = body })
	scale.Name = "Lift"
	local halo = circle(body, R * 2 + 10, "#ffffff", 0, 1)
	local haloStroke = Kit.stroke(halo, "#ffffff", 3, 0.85) :: UIStroke
	halo.Visible = false
	local ball = circle(body, R * 2, "#f8fafc", 1, 2)
	Kit.gradient(ball, { { 0, "#ffffff" }, { 0.6, "#e2e8f0" }, { 1, "#94a3b8" } }, 135)
	Kit.stroke(ball, "#334155", 1.8, 1)
	circle(ball, R * 2 * 0.32, "#1e293b", 1, 3)
	return { root = root, trail = trail, body = body, shadow = shadow, halo = halo, haloStroke = haloStroke }
end

function Arena.create(): Router.Screen
	local layer = Layer.create("Arena", 18)
	local root, d = layer.root, layer.design

	-- #game-container: fundo escuro com brilho verde no centro
	Kit.fill("#040914", 1, { Size = UDim2.fromScale(1, 1), ZIndex = 0, Parent = root })
	local glow = Kit.fill("#102a20", 0.56, { Size = UDim2.fromScale(1, 1), ZIndex = 1, Parent = root })
	Kit.new("UIGradient", {
		Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.5, 0.3), NumberSequenceKeypoint.new(1, 1) }),
		Parent = glow,
	})

	local canvas = Kit.box({ Name = "Canvas", Position = UDim2.fromOffset(CANVAS_X, 0), Size = UDim2.fromOffset(1000, 600), ZIndex = 2, Parent = d })
	Kit.new("UIScale", { Scale = CANVAS_SCALE, Parent = canvas })
	-- sombra/contorno do canvas (box-shadow do CSS)
	Kit.stroke(canvas, "#38bdf8", 1, 0.18)

	local tiles: { ImageLabel } = {}
	for i = 1, 4 do
		local col, row = (i - 1) % 2, math.floor((i - 1) / 2)
		tiles[i] = Kit.new("ImageLabel", {
			Name = "Campo" .. i,
			BackgroundTransparency = 1,
			Position = UDim2.fromOffset(col * 500, row * 300),
			Size = UDim2.fromOffset(500, 300),
			ZIndex = 1,
			Parent = canvas,
		})
	end

	local entities = Kit.box({ Name = "Entities", Size = UDim2.fromScale(1, 1), ZIndex = 5, Parent = canvas })
	local views: { PlayerView } = {}
	local ball = ballView(entities)

	-- teias WEB: raios + anéis, como uma teia de aranha
	local webLayer = Kit.box({ Name = "Webs", Size = UDim2.fromScale(1, 1), ZIndex = 4, Parent = canvas })
	local webViews: { Creatures.Web } = {}
	local function webView(): Creatures.Web
		return Creatures.web(webLayer, 54)
	end

	-- prévia da Curva Impossível / Visão de Campo: pontinhos ao longo do caminho
	local previewDots: { Frame } = {}
	for i = 1, 16 do
		local dot = circle(entities, 5, "#38bdf8", 0.85, 4)
		dot.Visible = false
		previewDots[i] = dot
	end

	local fxLayer = Kit.box({ Name = "Faiscas", Size = UDim2.fromScale(1, 1), ZIndex = 9, Parent = canvas })
	Effects.attach(fxLayer)

	-- bichos e objetos das habilidades (pantera, abelha, águia, pistola, serpente) e o quebra-cabeça da Visão
	local creatureLayer = Kit.box({ Name = "Criaturas", Size = UDim2.fromScale(1, 1), ZIndex = 8, Parent = canvas })
	local puzzle = Creatures.puzzle(canvas, 1000, 600, 5, 3)
	local bee = Creatures.bee(creatureLayer)
	Kit.new("UIScale", { Scale = 1.5, Parent = bee.root })

	-- artes neon das habilidades (imagens aprovadas pelo eduardo)
	local function sprite(key: string, w: number, z: number, parent: Instance): ImageLabel
		local a = Assets.Skills[key]
		local img = Instance.new("ImageLabel")
		img.Name = key
		img.BackgroundTransparency = 1
		img.Image = a.id
		img.AnchorPoint = Vector2.new(0.5, 0.5)
		img.Size = UDim2.fromOffset(w, w * a.h / a.w)
		img.ZIndex = z
		img.Visible = false
		img.Parent = parent
		return img
	end
	-- espelha a imagem (as artes olham para a direita)
	local function flip(img: ImageLabel, key: string, fx: boolean)
		local a = Assets.Skills[key]
		img.ImageRectOffset = Vector2.new(if fx then a.w else 0, 0)
		img.ImageRectSize = Vector2.new(if fx then -a.w else a.w, a.h)
	end
	local beeImg = sprite("abelha", 54, 13, creatureLayer)
	local beeArc = sprite("abelha_arco", 130, 6, entities)
	beeArc.AnchorPoint = Vector2.new(0.9, 0.29)
	local curveImg = sprite("curva_rastro", 230, 6, entities)
	curveImg.AnchorPoint = Vector2.new(0.93, 0.62)
	local visionTarget = sprite("visao_alvo", 150, 4, canvas)
	local visionEyes = sprite("visao_olhos", 460, 4, canvas)
	visionEyes.Position = UDim2.fromOffset(500, 82)
	visionEyes.ImageTransparency = 0.25
	-- radar da Visão: linha que gira em volta da bola
	local visionSweep = Kit.fill("#f9a8d4", 0.85, { AnchorPoint = Vector2.new(0, 0.5), Size = UDim2.fromOffset(72, 2), ZIndex = 4, Visible = false, Parent = canvas })
	local visionStart = 0
	local prevHumanMode = 0

	-- brilho neon: cópia colorida e maior atrás de cada arte, pulsando
	type Glow = { g: ImageLabel, src: ImageLabel, scale: number }
	local glows: { Glow } = {}
	local function addGlow(src: ImageLabel, color: string, scale: number, alpha: number?)
		local g = src:Clone()
		g.Name = src.Name .. "_brilho"
		g.ImageColor3 = Color3.fromHex(color)
		g.ImageTransparency = 1 - (alpha or 0.45)
		g.ZIndex = math.max(1, src.ZIndex - 1)
		g.Parent = src.Parent
		table.insert(glows, { g = g, src = src, scale = scale })
	end
	local function syncGlows(now: number)
		for i = #glows, 1, -1 do
			local gl = glows[i]
			local g, s = gl.g, gl.src
			if s.Parent == nil then
				g:Destroy()
				table.remove(glows, i)
				continue
			end
			g.Visible = s.Visible
			if s.Visible then
				g.Position = s.Position
				g.Rotation = s.Rotation
				g.AnchorPoint = s.AnchorPoint
				g.ImageRectOffset = s.ImageRectOffset
				g.ImageRectSize = s.ImageRectSize
				local k = gl.scale + 0.05 * math.sin(now * 12)
				g.Size = UDim2.fromOffset(s.Size.X.Offset * k, s.Size.Y.Offset * k)
				g.ImageTransparency = math.max(g.ImageTransparency, s.ImageTransparency)
			end
		end
	end
	addGlow(beeImg, "#facc15", 1.3, 0.5)
	addGlow(curveImg, "#38bdf8", 1.12, 0.45)
	addGlow(visionTarget, "#ec4899", 1.18, 0.4)

	-- tremor da tela e clarão colorido nos momentos fortes
	local shakeT, shakeAmp = 0, 0
	local function shake(amp: number, dur: number)
		shakeAmp = math.max(shakeAmp, amp)
		shakeT = math.max(shakeT, dur)
	end
	local flashFrame = Kit.fill("#ffffff", 1, { Size = UDim2.fromScale(1, 1), ZIndex = 20, Visible = false, Parent = canvas })
	local flashT, flashDur, flashAlpha = 0, 1, 0
	local function flash(color: string, alpha: number, dur: number)
		flashFrame.BackgroundColor3 = Color3.fromHex(color)
		flashAlpha, flashT, flashDur = alpha, dur, dur
	end
	local lastFx = os.clock()
	local function updateScreenFx(now: number)
		local dt = math.min(0.1, now - lastFx)
		lastFx = now
		if shakeT > 0 then
			shakeT -= dt
			local a = shakeAmp * math.clamp(shakeT / 0.15, 0, 1)
			canvas.Position = UDim2.fromOffset(CANVAS_X + (math.random() - 0.5) * 2 * a, (math.random() - 0.5) * 2 * a)
			if shakeT <= 0 then
				shakeAmp = 0
				canvas.Position = UDim2.fromOffset(CANVAS_X, 0)
			end
		end
		if flashT > 0 then
			flashT -= dt
			flashFrame.Visible = flashT > 0
			flashFrame.BackgroundTransparency = 1 - flashAlpha * math.max(0, flashT) / flashDur
		end
	end
	type Extras = { panther: Creatures.Model?, eagle: Creatures.Model?, pistol: Creatures.Pistol?, prevX: number?, prevY: number?, dirX: number, dirY: number, ghosts: { ImageLabel }?, hist: { any }? }
	local extras: { Extras } = {}
	type Anim = { kind: string, model: any, t0: number, dur: number, extra: { Instance }? }
	local anims: { Anim } = {}
	local function spawnAnim(kind: string, x: number, y: number, dx: number, dy: number)
		local model: any
		if kind == "snake" then
			-- serpente neon: enrola tremendo, dá o bote passando do ponto, deixa fantasmas e chamas roxas
			local img = sprite("serpente_bote", 200, 12, creatureLayer)
			local left = dx < 0
			flip(img, "serpente_bote", left)
			local baseRot = math.deg(math.atan2(dy, math.abs(dx))) * (if left then -1 else 1)
			local ghosts: { Instance } = {}
			for g = 1, 3 do
				local gi = img:Clone()
				gi.ImageColor3 = Color3.fromHex("#c084fc")
				gi.ZIndex = 11
				gi.Visible = false
				gi.Parent = creatureLayer
				ghosts[g] = gi
			end
			addGlow(img, "#a855f7", 1.18, 0.5)
			local t0 = os.clock()
			local hit = false
			local angle = math.deg(math.atan2(dy, dx))
			local function place(target: ImageLabel, t: number, alpha: number)
				local coil = math.clamp(t / 0.12, 0, 1)
				local strike = math.clamp((t - 0.12) / 0.18, 0, 1)
				local ease = 1 - (1 - strike) ^ 3
				local over = math.sin(strike * math.pi) * 0.18
				local s = 0.45 + 0.1 * coil + 0.65 * ease + over
				local reach = 10 + 80 * ease
				local jitter = if strike == 0 then math.sin(t * 90) * 3 else 0
				target.Size = UDim2.fromOffset(200 * s, 101 * s)
				target.Position = UDim2.fromOffset(x + dx * reach + jitter, y + dy * reach - 12)
				target.Rotation = baseRot + (if strike == 0 then math.sin(t * 60) * 6 else -8 * (1 - ease))
				target.ImageTransparency = math.max(alpha, math.clamp((t - 0.55) / 0.3, 0, 1))
			end
			model = {
				root = img,
				step = function()
					local t = os.clock() - t0
					place(img, t, 0)
					for g, gi in ghosts do
						local gl = gi :: ImageLabel
						gl.Visible = t > 0.12 and t < 0.6
						place(gl, t - g * 0.035, 0.45 + g * 0.15)
					end
					if t > 0.12 and t < 0.42 then
						for _ = 1, 2 do
							local d = 10 + 80 * math.random()
							Effects.flame(x + dx * d, y + dy * d - 10, -dx * 1.2, -dy * 1.2, if math.random() < 0.5 then "#a855f7" else "#7c3aed", 9)
						end
						Effects.streak(x + dx * 40 + (math.random() - 0.5) * 30, y + dy * 40 + (math.random() - 0.5) * 30, angle, 40, "#e9d5ff", 0.25)
					end
					if not hit and t > 0.3 then
						hit = true
						shake(5, 0.22)
						flash("#a855f7", 0.3, 0.2)
						Effects.ring(x + dx * 95, y + dy * 95, "#c084fc", 20, 120, 0.4)
						Effects.spark(x + dx * 95, y + dy * 95, "#e9d5ff", 16, 1.4)
					end
				end,
			}
			model.root.Visible = true
			model.step()
			table.insert(anims, { kind = kind, model = model, t0 = os.clock(), dur = 0.9, extra = ghosts })
			return
		end
		model = Creatures.pistol(creatureLayer)
		if kind == "pistol" then
			Kit.new("UIScale", { Scale = 1.4, Parent = model.root })
		end
		model.root.Visible = true
		model.root.Position = UDim2.fromOffset(x, y)
		model.root.Rotation = math.deg(math.atan2(dy, dx))
		model.step(0)
		table.insert(anims, { kind = kind, model = model, t0 = os.clock(), dur = if kind == "snake" then 0.8 else 0.6 })
	end
	local function clearExtras()
		for _, a in anims do
			a.model.root:Destroy()
			for _, g in a.extra or {} do
				g:Destroy()
			end
		end
		table.clear(anims)
		for _, ex in extras do
			for _, gi in ex.ghosts or {} do
				gi:Destroy()
			end
			for _, m in { ex.panther, ex.eagle, ex.pistol } do
				if m then
					(m :: any).root:Destroy()
				end
			end
		end
		table.clear(extras)
		puzzle.Visible = false
		bee.root.Visible = false
		for _, img in { beeImg, beeArc, curveImg, visionTarget, visionEyes } do
			img.Visible = false
		end
	end

	local snaps: { Snap } = {}
	local clockOffset: number? = nil -- relógio local - tempo do servidor (em ticks)
	local running = false

	local function setTheme(theme: string)
		local ids = Assets.Pitch[theme] or Assets.Pitch.classic
		for i, t in tiles do
			t.Image = ids[i]
		end
	end

	local function buildPlayers()
		for _, v in views do
			v.root:Destroy()
		end
		table.clear(views)
		local p = State.profile
		views[1] = playerView(entities, p.color, p.number) -- você
		views[2] = playerView(entities, p.color, 7) -- companheiro (parado no treino)
		views[3] = playerView(entities, "#e53935", 10) -- adversário de treino
	end

	local function onState(data: any)
		if not running or typeof(data) ~= "table" or typeof(data[1]) ~= "number" then
			return
		end
		local tick = data[1] :: number
		local now = os.clock() * TICK_RATE
		local offset = now - tick
		if clockOffset == nil or offset < (clockOffset :: number) then
			clockOffset = offset
		else
			clockOffset = (clockOffset :: number) + (offset - (clockOffset :: number)) * 0.02
		end
		if #snaps > 0 and tick <= snaps[#snaps].tick then
			return
		end
		table.insert(snaps, { tick = tick, data = data })
		while #snaps > 12 do
			table.remove(snaps, 1)
		end
	end
	Remotes.unreliable("SimState").OnClientEvent:Connect(onState)
	Remotes.event("SimEvent").OnClientEvent:Connect(function(list: any)
		if not running then
			return
		end
		Effects.handle(list)
		if typeof(list) ~= "table" then
			return
		end
		for _, e in list do
			if typeof(e) == "table" and e.k == "sound" then
				if e.name == "curve" then
					shake(3, 0.18)
					flash("#38bdf8", 0.25, 0.18)
				elseif e.name == "phantom" then
					shake(2, 0.15)
					flash("#facc15", 0.22, 0.18)
				elseif e.name == "cannon" then
					shake(5, 0.22)
					flash("#fb923c", 0.25, 0.12)
				elseif e.name == "goal" then
					shake(6, 0.35)
				end
			end
			if typeof(e) == "table" and e.k == "speedster" then
				shake(3, 0.2)
				flash("#ec4899", 0.25, 0.2)
			end
			if typeof(e) == "table" and typeof(e.x) == "number" and typeof(e.dx) == "number" then
				if e.k == "pistol" then
					spawnAnim("pistol", e.x + e.dx * 30, e.y + e.dy * 30, e.dx, e.dy)
				elseif e.k == "snake" then
					spawnAnim("snake", e.x - e.dx * 8, e.y - e.dy * 8, e.dx, e.dy)
				end
			end
		end
	end)
	Remotes.event("SimNotice").OnClientEvent:Connect(function(msg: any)
		if typeof(msg) == "string" then
			Router.toast(msg)
		end
	end)

	local trailPts: { Vector2 } = {}

	local function render()
		if #snaps == 0 or clockOffset == nil then
			return
		end
		local renderTick = os.clock() * TICK_RATE - (clockOffset :: number) - RENDER_DELAY * TICK_RATE
		local a, b = snaps[1], snaps[1]
		for i = 1, #snaps - 1 do
			if snaps[i].tick <= renderTick and snaps[i + 1].tick >= renderTick then
				a, b = snaps[i], snaps[i + 1]
				break
			end
			if renderTick > snaps[i + 1].tick then
				a, b = snaps[i + 1], snaps[i + 1]
			end
		end
		local span = b.tick - a.tick
		local t = if span > 0 then math.clamp((renderTick - a.tick) / span, 0, 1) else 1
		local A, B = a.data, b.data
		local function lerp(i: number): number
			return A[i] + (B[i] - A[i]) * t
		end

		-- bola (altura do chapéu, rastro colorido pelo estado do chute)
		local bx, by = lerp(2), lerp(3)
		local elevation = lerp(6) * ELEVATION_VISUAL
		local bmode = B[7] or 0
		ball.root.Position = UDim2.fromOffset(bx, by)
		ball.body.Position = UDim2.new(0.5, 0, 0.5, -elevation)
		local lift = ball.body:FindFirstChild("Lift") :: UIScale?
		if lift then
			lift.Scale = 1 + elevation / 90
		end
		ball.shadow.BackgroundTransparency = 1 - 0.35 * (1 - math.min(elevation, 40) / 60)
		local ballColor = BALL_COLORS[bmode]
		if bmode == 2 then
			ballColor = if (os.clock() * 8) % 2 < 1 then "#38bdf8" else "#a855f7"
		elseif bmode == 6 then
			ballColor = if (os.clock() * 6) % 2 < 1 then "#ec4899" else "#f9a8d4"
		end
		ball.halo.Visible = ballColor ~= nil
		if ballColor then
			ball.haloStroke.Color = Color3.fromHex(ballColor)
		end
		local speed = math.sqrt(B[4] * B[4] + B[5] * B[5])
		if speed > 4 or (bmode > 0 and speed > 1.5) then
			table.insert(trailPts, Vector2.new(bx, by - elevation))
			while #trailPts > (TRAIL_LEN[bmode] or 5) do
				table.remove(trailPts, 1)
			end
		elseif #trailPts > 0 then
			table.remove(trailPts, 1)
		end
		local trailSize = if bmode == 6 then 1.45 elseif bmode == 2 then 1.2 else 1
		local trailColor = Color3.fromHex(ballColor or "#ffffff")
		for i, f in ball.trail do
			local pt = trailPts[i]
			if pt then
				local progress = i / #trailPts
				f.Visible = true
				f.Position = UDim2.fromOffset(pt.X, pt.Y)
				local size = Physics.C.ballRadius * 2 * (0.3 + 0.6 * progress) * trailSize
				f.Size = UDim2.fromOffset(size, size)
				f.BackgroundColor3 = if bmode == 2 and i % 2 == 0 then Color3.fromHex("#a855f7") elseif bmode == 6 and i % 2 == 0 then Color3.fromHex("#f9a8d4") else trailColor
				f.BackgroundTransparency = 1 - (if ballColor then 0.4 else 0.14) * progress
			else
				f.Visible = false
			end
		end

		-- abelha: segura a bola por baixo durante o chapéu (e voa em volta dela no corte)
		local vx, vy = B[4], B[5]
		local moving = math.abs(vx) + math.abs(vy) > 0.3
		local heading = if moving then math.deg(math.atan2(vy, vx)) else 0
		if bmode == 5 then
			beeImg.Visible = true
			if elevation > 1 then
				-- chapéu: a abelha carrega a bola por baixo e deixa o arco dourado para trás
				beeImg.Position = UDim2.fromOffset(bx - 4, by - elevation + 16)
				flip(beeImg, "abelha", vx < 0)
				beeImg.Rotation = math.sin(os.clock() * 30) * 6
				-- batida de asas (achata e estica rápido) e mel dourado escorrendo
				beeImg.Size = UDim2.fromOffset(54, 47 * (0.86 + 0.14 * math.abs(math.sin(os.clock() * 40))))
				Effects.flame(bx, by - elevation + 6, -vx * 0.3, -vy * 0.3, if math.random() < 0.5 then "#facc15" else "#fde68a", 8)
				if math.random() < 0.3 then
					Effects.spark(bx, by - elevation, "#fbbf24", 2, 0.8)
				end
				beeArc.Visible = moving
				beeArc.Position = UDim2.fromOffset(bx, by - elevation)
				beeArc.Rotation = heading
			else
				local a = os.clock() * 7
				beeImg.Position = UDim2.fromOffset(bx + math.cos(a) * 26, by + math.sin(a) * 26)
				flip(beeImg, "abelha", math.sin(a) > 0)
				beeImg.Rotation = math.sin(os.clock() * 30) * 6
				beeImg.Size = UDim2.fromOffset(54, 47 * (0.86 + 0.14 * math.abs(math.sin(os.clock() * 40))))
				Effects.flame(bx + math.cos(a) * 26, by + math.sin(a) * 26, 0, 0, "#facc15", 6)
				beeArc.Visible = false
			end
		else
			beeImg.Visible = false
			beeArc.Visible = false
		end
		bee.root.Visible = false
		-- Curva Impossível: rastro neon azul longo arrastando atrás da bola
		curveImg.Visible = bmode == 2 and moving
		if curveImg.Visible then
			curveImg.Position = UDim2.fromOffset(bx, by)
			curveImg.Rotation = heading
			Effects.flame(bx, by, -vx * 0.25, -vy * 0.25, if math.random() < 0.6 then "#38bdf8" else "#a5f3fc", 8)
		end

		-- animações de evento (tiro da pistola, bote da serpente)
		local now = os.clock()
		for k = #anims, 1, -1 do
			local an = anims[k]
			local t = now - an.t0
			if t > an.dur then
				an.model.root:Destroy()
				for _, g in an.extra or {} do
					g:Destroy()
				end
				table.remove(anims, k)
			elseif an.kind == "snake" then
				an.model.step(math.clamp(t / 0.22, 0, 1))
			else
				an.model.step(t)
			end
		end

		-- jogadores (posição, anel de chute e aura da habilidade)
		local pulse = 0.5 + 0.5 * math.sin(os.clock() * 9)
		for i, v in views do
			local base = 8 + (i - 1) * 4
			if B[base] then
				local px, py = lerp(base), lerp(base + 1)
				v.root.Position = UDim2.fromOffset(px, py)
				local kicking = B[base + 2] == 1
				v.ringFrame.Visible = kicking
				v.idle.Visible = not kicking
				local mode = B[base + 3] or 0
				local color = MODE_COLORS[mode]
				v.aura.Visible = color ~= nil
				v.glow.Visible = color ~= nil
				if color then
					local c3 = Color3.fromHex(color)
					v.auraStroke.Color = c3
					v.auraStroke.Transparency = 0.15 + 0.35 * pulse
					v.glow.BackgroundColor3 = c3
					v.glow.BackgroundTransparency = 0.72 + 0.12 * pulse
					if MODE_TRAIL[mode] and math.random() < 0.6 then
						Effects.spark(px, py, color, 1, 0.7)
					end
				end
				-- direção do movimento (para a pantera, a pistola e a águia olharem para o lado certo)
				local ex = extras[i]
				if not ex then
					ex = { dirX = 1, dirY = 0 }
					extras[i] = ex
				end
				if ex.prevX then
					local mx, my = px - (ex.prevX :: number), py - (ex.prevY :: number)
					local m = math.sqrt(mx * mx + my * my)
					if m > 0.25 then
						ex.dirX += (mx / m - ex.dirX) * 0.35
						ex.dirY += (my / m - ex.dirY) * 0.35
					end
				end
				ex.prevX, ex.prevY = px, py
				local dl = math.max(0.001, math.sqrt(ex.dirX * ex.dirX + ex.dirY * ex.dirY))
				local fx, fy = ex.dirX / dl, ex.dirY / dl
				local ang = math.deg(math.atan2(fy, fx))
				-- Speedster: pantera rosa correndo ao lado
				if mode == 1 then
					if not ex.panther then
						local img = sprite("pantera", 140, 11, creatureLayer)
						addGlow(img, "#ff2fb3", 1.15, 0.5)
						local ghosts = {}
						for g = 1, 3 do
							local gi = img:Clone()
							gi.ImageColor3 = Color3.fromHex("#ff7ad9")
							gi.ZIndex = 9
							gi.Parent = creatureLayer
							ghosts[g] = gi
						end
						ex.panther = { root = img :: any, step = function() end, parts = {} }
						ex.ghosts = ghosts
						ex.hist = {}
					end
					local pm = ex.panther :: Creatures.Model
					local img = pm.root :: any
					local left = fx < -0.1
					-- corrida: pulinho, balanço e esticada a cada passada
					local stride = math.sin(now * 32)
					local bob = math.abs(math.sin(now * 16)) * 5
					local cx, cy = px - fy * 34 - fx * 18, py + fx * 34 + fy * 4 - 6 - bob
					-- inclina um pouco quando corre para cima/baixo, sem virar de cabeça para baixo
					local rot = math.clamp(fy * 35, -35, 35) * (if left then -1 else 1) + stride * 3
					flip(img, "pantera", left)
					img.Visible = true
					img.Position = UDim2.fromOffset(cx, cy)
					img.Rotation = rot
					img.Size = UDim2.fromOffset(140 * (1 + 0.06 * stride), 63 * (1 - 0.06 * stride))
					local hist = ex.hist :: { any }
					table.insert(hist, 1, { x = cx, y = cy, r = rot })
					if #hist > 14 then
						table.remove(hist)
					end
					for g, gi in ex.ghosts :: { ImageLabel } do
						local h = hist[g * 4]
						gi.Visible = h ~= nil
						if h then
							flip(gi, "pantera", left)
							gi.Position = UDim2.fromOffset(h.x, h.y)
							gi.Rotation = h.r
							gi.Size = img.Size
							gi.ImageTransparency = 0.45 + g * 0.15
						end
					end
					-- chamas rosa saindo de trás e riscos de velocidade
					for _ = 1, 2 do
						Effects.flame(cx - fx * 55, cy - fy * 20, -fx * 1.5, -fy * 1.5, if math.random() < 0.5 then "#ff2fb3" else "#f9a8d4", 10)
					end
					if math.random() < 0.6 then
						Effects.streak(px - fx * 30 + (math.random() - 0.5) * 40, py - fy * 30 + (math.random() - 0.5) * 40, ang, 45, "#fbcfe8", 0.22)
					end
				elseif ex.panther then
					ex.panther.root.Visible = false
					for _, gi in ex.ghosts or {} do
						gi.Visible = false
					end
					if ex.hist then
						table.clear(ex.hist)
					end
				end
				-- Salto de Águia: águia de asas abertas circulando o jogador
				if mode == 4 then
					if not ex.eagle then
						ex.eagle = Creatures.eagle(creatureLayer)
					end
					local em = ex.eagle :: Creatures.Model
					local a = now * 3
					em.root.Visible = true
					em.root.Position = UDim2.fromOffset(px + math.cos(a) * 36, py + math.sin(a) * 36)
					em.root.Rotation = math.deg(a) + 90
					em.step(now)
				elseif ex.eagle then
					ex.eagle.root.Visible = false
				end
				-- Chute de Pistola armado: a pistola fica na mão, apontada para onde ele corre
				if mode == 11 then
					if not ex.pistol then
						ex.pistol = Creatures.pistol(creatureLayer)
					end
					local gm = ex.pistol :: Creatures.Pistol
					gm.root.Visible = true
					gm.root.Position = UDim2.fromOffset(px + fx * 30 - fy * 10, py + fy * 30 + fx * 10)
					gm.root.Rotation = ang
					gm.step(-1)
				elseif ex.pistol then
					ex.pistol.root.Visible = false
				end
				-- Visão de Campo: só quem usa vê o campo em quebra-cabeça
				if i == 1 then
					local vis = mode == 3
					if vis and prevHumanMode ~= 3 then
						flash("#ec4899", 0.35, 0.4)
						shake(2, 0.15)
						visionStart = now
					end
					prevHumanMode = mode
					puzzle.Visible = vis
					visionEyes.Visible = vis
					visionTarget.Visible = vis
					visionSweep.Visible = vis
					if vis then
						local intro = math.clamp((now - visionStart) / 0.35, 0, 1)
						local es = 0.6 + 0.4 * (1 - (1 - intro) ^ 3)
						visionEyes.Size = UDim2.fromOffset(460 * es, 140 * es)
						visionSweep.Position = UDim2.fromOffset(bx, by)
						visionSweep.Rotation = (now * 240) % 360
						local s = 1 + 0.08 * math.sin(now * 5)
						visionTarget.Position = UDim2.fromOffset(bx, by)
						visionTarget.Size = UDim2.fromOffset(150 * s, 106 * s)
						visionTarget.ImageTransparency = 0.25
						visionEyes.ImageTransparency = 0.2 + 0.15 * math.sin(now * 2)
					end
				end
			end
		end

		-- teias WEB
		local webStart = 8 + #views * 4
		local webCount = B[webStart] or 0
		for i = 1, math.max(webCount, #webViews) do
			local wv = webViews[i]
			if i <= webCount then
				if not wv then
					wv = webView()
					webViews[i] = wv
				end
				local o = webStart + 1 + (i - 1) * 4
				local caught = B[o + 3] == 1
				wv.root.Visible = true
				wv.root.Position = UDim2.fromOffset(B[o], B[o + 1])
				wv.root.Rotation = (os.clock() * 8) % 360
				local color = Color3.fromHex(if caught then "#d8b4fe" else "#f1f5f9")
				for _, l in wv.lines do
					l.BackgroundColor3 = color
				end
				for _, kn in wv.knots do
					kn.BackgroundColor3 = color
				end
			elseif wv then
				wv.root.Visible = false
			end
		end

		-- prévia (1 = arco da curva, 2 = passe teleguiado da Visão)
		local pi = webStart + 1 + webCount * 4
		local kind = B[pi] or 0
		local used = 0
		if kind == 1 then
			local n = 0
			local idx = pi + 1
			while B[idx] and B[idx + 1] and n < #previewDots do
				n += 1
				local dot = previewDots[n]
				dot.Visible = true
				dot.Position = UDim2.fromOffset(B[idx], B[idx + 1])
				dot.BackgroundColor3 = Color3.fromHex(if n % 2 == 0 then "#a855f7" else "#38bdf8")
				idx += 2
			end
			used = n
		elseif kind == 2 and B[pi + 6] then
			local x0, y0, cx, cy, x1, y1 = B[pi + 1], B[pi + 2], B[pi + 3], B[pi + 4], B[pi + 5], B[pi + 6]
			for n = 1, 12 do
				local tt = n / 13
				local u = 1 - tt
				local dot = previewDots[n]
				dot.Visible = true
				dot.Position = UDim2.fromOffset(u * u * x0 + 2 * u * tt * cx + tt * tt * x1, u * u * y0 + 2 * u * tt * cy + tt * tt * y1)
				dot.BackgroundColor3 = Color3.fromHex("#f9a8d4")
			end
			used = 12
		end
		for n = used + 1, #previewDots do
			previewDots[n].Visible = false
		end
		syncGlows(now)
		updateScreenFx(now)
	end

	-- Celular: joystick à esquerda e botões CHUTE / PASSE / PODER à direita (só em telas de toque)
	-- no Studio dá para forçar os botões de toque com o atributo LitoForceTouch (para conferir o layout)
	if UserInputService.TouchEnabled or (RunService:IsStudio() and workspace:GetAttribute("LitoForceTouch") == true) then
		local pad = Kit.box({ Name = "TouchPad", Size = UDim2.fromScale(1, 1), ZIndex = 30, Parent = d })
		local base = Kit.fill("#0f172a", 0.55, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(150, 570), Size = UDim2.fromOffset(170, 170), ZIndex = 30, Parent = pad })
		Kit.corner(base, 999)
		Kit.stroke(base, "#38bdf8", 2, 0.5)
		local knob = Kit.fill("#38bdf8", 0.55, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(70, 70), ZIndex = 31, Parent = base })
		Kit.corner(knob, 999)
		Kit.stroke(knob, "#e0f2fe", 2, 0.8)
		local moveTouch: InputObject? = nil
		local function updateKnob(pos: Vector3)
			local center = base.AbsolutePosition + base.AbsoluteSize / 2
			local radius = base.AbsoluteSize.X / 2
			local delta = Vector2.new(pos.X, pos.Y) - center
			if delta.Magnitude > radius then
				delta = delta.Unit * radius
			end
			local scale = layer.scale.Scale
			knob.Position = UDim2.new(0.5, delta.X / scale, 0.5, delta.Y / scale)
			Controls.setTouchMove(delta / radius)
		end
		base.InputBegan:Connect(function(input)
			if input.UserInputType == Enum.UserInputType.Touch and moveTouch == nil then
				moveTouch = input
				updateKnob(input.Position)
			end
		end)
		UserInputService.TouchMoved:Connect(function(input)
			if input == moveTouch then
				updateKnob(input.Position)
			end
		end)
		UserInputService.TouchEnded:Connect(function(input)
			if input == moveTouch then
				moveTouch = nil
				knob.Position = UDim2.fromScale(0.5, 0.5)
				Controls.setTouchMove(Vector2.zero)
			end
		end)
		local function roundButton(label: string, x: number, y: number, size: number, gold: boolean): Frame
			local b = Kit.fill(if gold then "#f59e0b" else "#0f172a", if gold then 0.3 else 0.6, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(x, y), Size = UDim2.fromOffset(size, size), ZIndex = 30, Parent = pad })
			Kit.corner(b, 999)
			Kit.stroke(b, if gold then "#fbbf24" else "#38bdf8", 2.5, 0.9)
			Kit.text({ text = label, size = 16, weight = 900, color = if gold then "#fef08a" else "#e0f2fe", x = "Center" }, { Size = UDim2.fromScale(1, 1), ZIndex = 31, Parent = b })
			return b
		end
		local kick = roundButton("CHUTE", 1140, 580, 130, true)
		local pass = roundButton("PASSE", 1005, 640, 90, false)
		kick.InputBegan:Connect(function(input)
			if input.UserInputType == Enum.UserInputType.Touch then
				Controls.setTouchKick(true)
			end
		end)
		kick.InputEnded:Connect(function(input)
			if input.UserInputType == Enum.UserInputType.Touch then
				Controls.setTouchKick(false)
			end
		end)
		pass.InputBegan:Connect(function(input)
			if input.UserInputType == Enum.UserInputType.Touch then
				Controls.pass()
			end
		end)
		local power = roundButton("PODER", 1020, 500, 92, false)
		power.BackgroundColor3 = Kit.hex("#4c1d95")
		local powerStroke = power:FindFirstChildOfClass("UIStroke")
		if powerStroke then
			powerStroke.Color = Kit.hex("#c084fc")
		end
		power.InputBegan:Connect(function(input)
			if input.UserInputType == Enum.UserInputType.Touch then
				Controls.power()
			end
		end)
	else
		-- computador: a mira da Curva Impossível segue o mouse sobre o campo
		Controls.setAimProvider(function(): (number?, number?)
			if not running or canvas.AbsoluteSize.X <= 0 then
				return nil, nil
			end
			local m = UserInputService:GetMouseLocation()
			local x = (m.X - canvas.AbsolutePosition.X) / canvas.AbsoluteSize.X * 1000
			local y = (m.Y - canvas.AbsolutePosition.Y) / canvas.AbsoluteSize.Y * 600
			if x < -100 or x > 1100 or y < -100 or y > 700 then
				return nil, nil
			end
			return x, y
		end)
	end

	RunService.RenderStepped:Connect(function()
		if running then
			render()
		end
	end)

	return {
		show = function()
			setTheme(State.profile.pitchTheme)
			buildPlayers()
			table.clear(snaps)
			table.clear(trailPts)
			Effects.clear()
			clearExtras()
			clockOffset = nil
			running = true
			root.Visible = true
		end,
		hide = function()
			running = false
			root.Visible = false
		end,
		visible = function()
			return root.Visible
		end,
	}
end

return Arena
