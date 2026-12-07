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
	[6] = "#f9a8d4",
} :: { [number]: string }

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
	for i = 1, 5 do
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

	-- teias WEB desenhadas com quadros (anel externo, anel interno e 4 fios cruzados)
	local webLayer = Kit.box({ Name = "Webs", Size = UDim2.fromScale(1, 1), ZIndex = 4, Parent = canvas })
	type WebView = { root: Frame, strokes: { UIStroke }, lines: { Frame } }
	local webViews: { WebView } = {}
	local function webView(): WebView
		local r = Kit.box({ AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(108, 108), Visible = false, ZIndex = 4, Parent = webLayer })
		local strokes = {}
		local outer = circle(r, 108, "#e0f2fe", 0.08, 4)
		table.insert(strokes, Kit.stroke(outer, "#e0f2fe", 2, 0.85) :: UIStroke)
		local inner = circle(r, 54, "#ffffff", 0, 4)
		table.insert(strokes, Kit.stroke(inner, "#c4b5fd", 1.5, 0.8) :: UIStroke)
		local core = circle(r, 20, "#ffffff", 0, 4)
		table.insert(strokes, Kit.stroke(core, "#e0f2fe", 1.5, 0.8) :: UIStroke)
		local lines = {}
		for i = 0, 3 do
			local l = Kit.fill("#e0f2fe", 0.75, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(108, 1.6), Rotation = i * 45, ZIndex = 4, Parent = r })
			table.insert(lines, l)
		end
		return { root = r, strokes = strokes, lines = lines }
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
		if running then
			Effects.handle(list)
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
		local elevation = lerp(6)
		local bmode = B[7] or 0
		ball.root.Position = UDim2.fromOffset(bx, by)
		ball.body.Position = UDim2.new(0.5, 0, 0.5, -elevation)
		local lift = ball.body:FindFirstChild("Lift") :: UIScale?
		if lift then
			lift.Scale = 1 + elevation / 70
		end
		ball.shadow.BackgroundTransparency = 1 - 0.35 * (1 - math.min(elevation, 40) / 60)
		local ballColor = BALL_COLORS[bmode]
		if bmode == 2 then
			ballColor = if (os.clock() * 8) % 2 < 1 then "#38bdf8" else "#a855f7"
		end
		ball.halo.Visible = ballColor ~= nil
		if ballColor then
			ball.haloStroke.Color = Color3.fromHex(ballColor)
		end
		local speed = math.sqrt(B[4] * B[4] + B[5] * B[5])
		if speed > 4 or (bmode > 0 and speed > 1.5) then
			table.insert(trailPts, Vector2.new(bx, by - elevation))
			if #trailPts > 5 then
				table.remove(trailPts, 1)
			end
		elseif #trailPts > 0 then
			table.remove(trailPts, 1)
		end
		local trailColor = Color3.fromHex(ballColor or "#ffffff")
		for i, f in ball.trail do
			local pt = trailPts[i]
			if pt then
				local progress = i / #trailPts
				f.Visible = true
				f.Position = UDim2.fromOffset(pt.X, pt.Y)
				f.Size = UDim2.fromOffset(Physics.C.ballRadius * 2 * (0.3 + 0.6 * progress), Physics.C.ballRadius * 2 * (0.3 + 0.6 * progress))
				f.BackgroundColor3 = trailColor
				f.BackgroundTransparency = 1 - (if ballColor then 0.4 else 0.14) * progress
			else
				f.Visible = false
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
				local radius, caught = B[o + 2], B[o + 3] == 1
				wv.root.Visible = true
				wv.root.Position = UDim2.fromOffset(B[o], B[o + 1])
				wv.root.Size = UDim2.fromOffset(radius * 2, radius * 2)
				wv.root.Rotation = os.clock() * 25 % 360
				local color = Color3.fromHex(if caught then "#c084fc" else "#e0f2fe")
				for _, st in wv.strokes do
					st.Color = color
				end
				for _, l in wv.lines do
					l.Size = UDim2.fromOffset(radius * 2, 1.6)
					l.BackgroundColor3 = color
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
