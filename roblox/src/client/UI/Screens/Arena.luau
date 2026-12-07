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

type PlayerView = { root: Frame, ring: UIStroke, ringFrame: Frame, idle: Frame, disc: Frame, number: TextLabel }

-- Player.draw(): sombra, anel, disco com relevo, borda escura e número
local function playerView(parent: Instance, color: string, number: number): PlayerView
	local R = Physics.C.playerRadius
	local root = Kit.box({ AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(R * 2 + 14, R * 2 + 14), ZIndex = 5, Parent = parent })
	local shadow = circle(root, (R + 1) * 2, "#000000", 0.4, 1)
	shadow.Position = UDim2.new(0.5, 0, 0.5, 3)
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
	return { root = root, ring = ring, ringFrame = ringFrame, idle = idle, disc = disc, number = num }
end

type BallView = { root: Frame, trail: { Frame } }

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
	local ball = circle(root, R * 2, "#f8fafc", 1, 2)
	Kit.gradient(ball, { { 0, "#ffffff" }, { 0.6, "#e2e8f0" }, { 1, "#94a3b8" } }, 135)
	Kit.stroke(ball, "#334155", 1.8, 1)
	circle(ball, R * 2 * 0.32, "#1e293b", 1, 3)
	return { root = root, trail = trail }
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

		-- bola
		local bx, by = lerp(2), lerp(3)
		ball.root.Position = UDim2.fromOffset(bx, by)
		local speed = math.sqrt(B[4] * B[4] + B[5] * B[5])
		if speed > 4 then
			table.insert(trailPts, Vector2.new(bx, by))
			if #trailPts > 5 then
				table.remove(trailPts, 1)
			end
		elseif #trailPts > 0 then
			table.remove(trailPts, 1)
		end
		for i, f in ball.trail do
			local pt = trailPts[i]
			if pt then
				local progress = i / #trailPts
				f.Visible = true
				f.Position = UDim2.fromOffset(pt.X, pt.Y)
				f.Size = UDim2.fromOffset(Physics.C.ballRadius * 2 * (0.3 + 0.6 * progress), Physics.C.ballRadius * 2 * (0.3 + 0.6 * progress))
				f.BackgroundTransparency = 1 - 0.14 * progress
			else
				f.Visible = false
			end
		end

		-- jogadores
		for i, v in views do
			local base = 6 + (i - 1) * 3
			if B[base] then
				v.root.Position = UDim2.fromOffset(lerp(base), lerp(base + 1))
				local kicking = B[base + 2] == 1
				v.ringFrame.Visible = kicking
				v.idle.Visible = not kicking
			end
		end
	end

	-- Celular: joystick à esquerda e botões CHUTE / PASSE à direita (só em telas de toque)
	if UserInputService.TouchEnabled then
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
