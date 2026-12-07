--!strict
-- Efeitos do cliente: faíscas (createSparks do original), ondas/rajadas das habilidades e sons.
-- Os sons são áudios gratuitos da Creator Store do Roblox (nenhum arquivo foi enviado por nós).
local SoundService = game:GetService("SoundService")
local RunService = game:GetService("RunService")

local State = require(script.Parent:WaitForChild("State"))

local Effects = {}

local SOUND_IDS = {
	kick = 9119327493,
	pass = 9119322058,
	curve = 9126228631,
	post = 9116653976,
	goal = 9120975307,
	whistle = 9117261163,
	countdown = 136924498052589,
	cannon = 9114362114,
	lightning = 115842676995967,
	panther = 9126229255,
	phantom = 9113414107,
	web = 9117834916,
	snake = 9125807267,
	copy = 9117834916,
} :: { [string]: number }

local SOUND_VOLUME = {
	kick = 0.55,
	pass = 0.45,
	post = 0.6,
	goal = 0.7,
	countdown = 0.5,
} :: { [string]: number }

local sounds: { [string]: Sound } = {}
local lastPlayed: { [string]: number } = {}

local function folder(): Folder
	local f = SoundService:FindFirstChild("LitoBallSFX") :: Folder?
	if not f then
		local nf = Instance.new("Folder")
		nf.Name = "LitoBallSFX"
		nf.Parent = SoundService
		f = nf
	end
	return f :: Folder
end

function Effects.init()
	local f = folder()
	for name, id in SOUND_IDS do
		local s = Instance.new("Sound")
		s.Name = name
		s.SoundId = "rbxassetid://" .. id
		s.Volume = SOUND_VOLUME[name] or 0.6
		s.Parent = f
		sounds[name] = s
	end
end

-- Toca um som respeitando o volume e o "mudo" das opções
function Effects.sound(name: string)
	local s = sounds[name]
	local p = State.profile
	if not s or (p and p.muted) then
		return
	end
	local now = os.clock()
	if lastPlayed[name] and now - lastPlayed[name] < 0.06 then
		return -- evita o mesmo som empilhado no mesmo instante
	end
	lastPlayed[name] = now
	local volume = (SOUND_VOLUME[name] or 0.6) * ((p and p.volume or 70) / 100)
	local c = s:Clone()
	c.Volume = volume
	c.Parent = s.Parent
	c:Play()
	c.Ended:Once(function()
		c:Destroy()
	end)
	task.delay(6, function()
		if c.Parent then
			c:Destroy()
		end
	end)
end

---------------------------------------------------------------------------
-- Partículas 2D desenhadas em Frames (pool para não criar/destruir sem parar)
---------------------------------------------------------------------------

type Particle = {
	frame: Frame,
	x: number,
	y: number,
	vx: number,
	vy: number,
	life: number,
	maxLife: number,
	size: number,
	grow: number,
	ring: boolean,
	alpha: number,
	len: number?, -- risco de velocidade: comprimento (o "size" vira a espessura)
	rot: number?,
	drag: number?,
}

local layer: Frame? = nil
local pool: { Frame } = {}
local ringPool: { Frame } = {}
local live: { Particle } = {}
local MAX_LIVE = 260

local function hex(c: string): Color3
	local ok, color = pcall(Color3.fromHex, c)
	return if ok then color else Color3.new(1, 1, 1)
end

local function take(ring: boolean): Frame
	local list = if ring then ringPool else pool
	local f = table.remove(list)
	if f then
		f.Visible = true
		f.Rotation = 0
		return f
	end
	local nf = Instance.new("Frame")
	nf.AnchorPoint = Vector2.new(0.5, 0.5)
	nf.BorderSizePixel = 0
	nf.ZIndex = 9
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(1, 0)
	corner.Parent = nf
	if ring then
		nf.BackgroundTransparency = 1
		local stroke = Instance.new("UIStroke")
		stroke.Thickness = 2.5
		stroke.Parent = nf
	end
	nf.Parent = layer
	return nf
end

local function give(p: Particle)
	p.frame.Visible = false
	table.insert(if p.ring then ringPool else pool, p.frame)
end

function Effects.attach(parent: Frame)
	layer = parent
end

function Effects.clear()
	for _, p in live do
		give(p)
	end
	table.clear(live)
end

-- createSparks(x, y, color, count, scale): pontinhos que espirram e somem
function Effects.spark(x: number, y: number, color: string, count: number, scale: number)
	if not layer then
		return
	end
	local c = hex(color)
	for _ = 1, math.min(count, 24) do
		if #live >= MAX_LIVE then
			return
		end
		local angle = math.random() * math.pi * 2
		local speed = (1.2 + math.random() * 3.2) * scale
		local life = 0.28 + math.random() * 0.32
		local f = take(false)
		f.BackgroundColor3 = c
		local p: Particle = {
			frame = f,
			x = x,
			y = y,
			vx = math.cos(angle) * speed,
			vy = math.sin(angle) * speed,
			life = life,
			maxLife = life,
			size = (2.2 + math.random() * 2.6) * scale,
			grow = -0.5,
			ring = false,
			alpha = 0,
		}
		table.insert(live, p)
	end
end

-- Onda circular que cresce e some (impactos e ativações)
function Effects.ring(x: number, y: number, color: string, startSize: number, endSize: number, duration: number)
	if not layer or #live >= MAX_LIVE then
		return
	end
	local f = take(true)
	local stroke = f:FindFirstChildOfClass("UIStroke") :: UIStroke
	stroke.Color = hex(color)
	table.insert(live, {
		frame = f,
		x = x,
		y = y,
		vx = 0,
		vy = 0,
		life = duration,
		maxLife = duration,
		size = startSize,
		grow = (endSize - startSize) / duration,
		ring = true,
		alpha = 0,
	})
end

-- Rajada em linha (Chute de Pistola / arranque do Speedster)
function Effects.burst(x: number, y: number, dx: number, dy: number, color: string, count: number)
	if not layer then
		return
	end
	local c = hex(color)
	for i = 1, count do
		if #live >= MAX_LIVE then
			return
		end
		local spread = (math.random() - 0.5) * 0.7
		local cos, sin = math.cos(spread), math.sin(spread)
		local ddx, ddy = dx * cos - dy * sin, dx * sin + dy * cos
		local speed = 3 + math.random() * 5
		local life = 0.25 + math.random() * 0.25
		local f = take(false)
		f.BackgroundColor3 = c
		table.insert(live, {
			frame = f,
			x = x + dx * i * 1.5,
			y = y + dy * i * 1.5,
			vx = ddx * speed,
			vy = ddy * speed,
			life = life,
			maxLife = life,
			size = 3 + math.random() * 3,
			grow = -4,
			ring = false,
			alpha = 0,
		})
	end
end

RunService.RenderStepped:Connect(function(dt: number)
	if #live == 0 then
		return
	end
	local k = dt * 60
	for i = #live, 1, -1 do
		local p = live[i]
		p.life -= dt
		if p.life <= 0 then
			give(p)
			table.remove(live, i)
			continue
		end
		local t = p.life / p.maxLife
		if p.ring then
			p.size += p.grow * dt
			local stroke = p.frame:FindFirstChildOfClass("UIStroke") :: UIStroke
			stroke.Transparency = 1 - t * 0.9
		else
			p.x += p.vx * k
			p.y += p.vy * k
			local drag = p.drag or 0.9
			p.vx *= drag ^ k
			p.vy *= drag ^ k
			p.size = math.max(0.5, p.size + p.grow * dt)
			p.frame.BackgroundTransparency = 1 - t
		end
		p.frame.Position = UDim2.fromOffset(p.x, p.y)
		if p.len then
			p.frame.Size = UDim2.fromOffset(2 + (p.len :: number) * t, p.size)
			p.frame.Rotation = p.rot or 0
		else
			p.frame.Size = UDim2.fromOffset(p.size, p.size)
		end
	end
end)

-- Risco de velocidade (linhas que ficam para trás no arranque e no bote)
function Effects.streak(x: number, y: number, angle: number, len: number, color: string, life: number?)
	if not layer or #live >= MAX_LIVE then
		return
	end
	local f = take(false)
	f.BackgroundColor3 = hex(color)
	local l = life or 0.3
	local r = math.rad(angle)
	table.insert(live, {
		frame = f,
		x = x,
		y = y,
		vx = -math.cos(r) * 1.5,
		vy = -math.sin(r) * 1.5,
		life = l,
		maxLife = l,
		size = 2.4,
		grow = 0,
		ring = false,
		alpha = 0,
		len = len,
		rot = angle,
		drag = 0.95,
	})
end

-- Chama neon: bolha que cresce, deriva e some (rastro de fogo das habilidades)
function Effects.flame(x: number, y: number, vx: number, vy: number, color: string, size: number)
	if not layer or #live >= MAX_LIVE then
		return
	end
	local f = take(false)
	f.BackgroundColor3 = hex(color)
	local l = 0.3 + math.random() * 0.25
	table.insert(live, {
		frame = f,
		x = x + (math.random() - 0.5) * size,
		y = y + (math.random() - 0.5) * size,
		vx = vx + (math.random() - 0.5) * 0.8,
		vy = vy + (math.random() - 0.5) * 0.8,
		life = l,
		maxLife = l,
		size = size * (0.5 + math.random() * 0.5),
		grow = size * 1.6,
		ring = false,
		alpha = 0,
		drag = 0.93,
	})
end

-- Recebe a lista de efeitos que o servidor manda junto com a simulação
function Effects.handle(list: any)
	if typeof(list) ~= "table" then
		return
	end
	for _, e in list do
		if typeof(e) ~= "table" then
			continue
		end
		local k = e.k
		if k == "sound" and typeof(e.name) == "string" then
			Effects.sound(e.name)
		elseif k == "spark" and typeof(e.x) == "number" and typeof(e.y) == "number" then
			Effects.spark(e.x, e.y, if typeof(e.color) == "string" then e.color else "#ffffff", tonumber(e.count) or 7, tonumber(e.scale) or 1)
			if (tonumber(e.count) or 0) >= 12 then
				Effects.ring(e.x, e.y, if typeof(e.color) == "string" then e.color else "#ffffff", 14, 70 * (tonumber(e.scale) or 1), 0.35)
			end
		elseif (k == "pistol" or k == "speedster") and typeof(e.x) == "number" and typeof(e.dx) == "number" then
			local color = if e.tint then "#c084fc" elseif k == "pistol" then "#fb923c" else "#f43f5e"
			Effects.burst(e.x, e.y, e.dx, e.dy, color, 14)
			Effects.ring(e.x, e.y, if e.tint then "#e9d5ff" elseif k == "pistol" then "#fde047" else "#fb7185", 20, 110, 0.4)
			if k == "speedster" then
				Effects.sound("panther")
			end
		end
	end
end

return Effects
