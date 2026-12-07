--!strict
-- Modo Treino Livre (beginTraining/resetTraining/physicsStep do main.js), simulado no servidor.
-- Cada jogador tem a própria sessão de treino. O cliente só envia comandos; o servidor calcula tudo
-- (física e as 12 habilidades) e devolve o estado ~30 vezes por segundo, mais efeitos e sons.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Physics = require(Shared:WaitForChild("Physics"))
local Powers = require(Shared:WaitForChild("Powers"))
local Remotes = require(Shared:WaitForChild("Remotes"))
local ProfileService = require(script.Parent:WaitForChild("ProfileService"))

type PPlayer = Physics.Player
type PBall = Physics.Ball

local TrainingService = {}

local P = Physics.Pitch
local G = Physics.Goals
local C = Physics.C
local hypot = Physics.hypot

local SEND_INTERVAL = 1 / 30
local HUD_INTERVAL = 0.1
local MAX_INPUTS_PER_SECOND = 90
local MAX_EVENTS_PER_BATCH = 60

type Input = { moveX: number, moveY: number, kick: boolean, pass: boolean, power: boolean }

type Session = {
	owner: Player,
	human: PPlayer, -- player1
	mate: PPlayer, -- homeMate (parado no treino)
	dummy: PPlayer, -- player2 (adversário de treino, fixo)
	ball: PBall,
	input: Input,
	world: Powers.World,
	accumulator: number,
	sendTimer: number,
	hudTimer: number,
	lastHud: string,
	events: { any },
	preview: { number },
	tick: number,
	inputCount: number,
	inputWindow: number,
	goalCooldown: number,
}

local sessions: { [Player]: Session } = {}

local function notify(owner: Player, message: string)
	Remotes.event("SimNotice"):FireClient(owner, message)
end

local function pinDummy(s: Session)
	local d = s.dummy
	d.x = P.centerX - 70
	d.y = P.centerY
	d.vx, d.vy = 0, 0
	d.facingX, d.facingY = -1, 0
end

local function round1(n: number): number
	return math.floor(n * 10 + 0.5) / 10
end

-- resetTraining()
local function resetPositions(s: Session)
	Powers.clear(s.world)
	s.world.dummyHasBall = true
	Physics.resetPlayer(s.human, P.centerX - 200, P.centerY)
	s.human.facingX, s.human.facingY = 1, 0
	Physics.resetPlayer(s.mate, P.centerX - 285, P.centerY + 105)
	Physics.resetPlayer(s.dummy, P.centerX - 70, P.centerY)
	pinDummy(s)
	Physics.resetBall(s.ball, P.centerX, P.centerY)
	s.input.kick = false
	s.input.pass = false
	s.input.power = false
end

-- updateTrainingDummyBall()
local function updateDummyBall(s: Session)
	local b, d, w = s.ball, s.dummy, s.world
	local distance = hypot(b.x - d.x, b.y - d.y)
	local speed = hypot(b.vx, b.vy)
	local holdDistance = d.radius + b.radius + 4
	if b.dribbleLockOwner == s.human or speed > 4.5 or distance > holdDistance + 65 or b.sombreroTimer > 0 or b.beeAuraTimer > 0 then
		w.dummyHasBall = false
	elseif not w.dummyHasBall and b.dribbleLockOwner == nil and speed < 0.8 and distance < 100 and d.tackleStaggerTimer <= 0 and b.visionFlight == nil and b.beeAuraTimer <= 0 and hypot(b.x - s.human.x, b.y - s.human.y) > 70 then
		w.dummyHasBall = true
	end
	if not w.dummyHasBall then
		return
	end
	b.x = d.x - d.radius - b.radius - 4
	b.y = d.y
	b.vx, b.vy = 0, 0
	b.dribbleLockTimer = 1 / 60
	b.dribbleLockOwner = d
end

local function equippedPower(s: Session): string?
	local profile = ProfileService.get(s.owner)
	local id = profile and profile.equippedPower
	if id and Powers.Names[id] then
		return id
	end
	return nil
end

-- physicsStep(dt) do modo treino
local function step(s: Session, dt: number)
	local human, mate, dummy, ball, w = s.human, s.mate, s.dummy, s.ball, s.world
	w.input.moveX, w.input.moveY = s.input.moveX, s.input.moveY
	w.input.aimAge += dt
	local moveX, moveY = Physics.applyMovement(human, s.input.moveX, s.input.moveY)

	if s.input.power then
		s.input.power = false
		local id = equippedPower(s)
		if not id then
			notify(s.owner, "Equipe um poder no inventário")
		elseif human.webSnareTimer > 0 then
			notify(s.owner, "Preso na teia WEB! Aguarde liberar")
		elseif not Powers.apply(w, id, human) and human.powerCooldown > 0 then
			notify(s.owner, string.format("Poder recarregando: %.1fs", human.powerCooldown))
		end
	end

	if s.input.pass then
		s.input.pass = false
		if not Powers.twoOneActive(w, human) then
			Powers.pass(w, human, moveX, moveY)
		end
	elseif s.input.kick and not Powers.twoOneActive(w, human) then
		if Powers.kick(w, human, moveX, moveY) and w.dummyHasBall and ball.dribbleLockOwner ~= dummy then
			w.dummyHasBall = false
		end
	end

	Powers.preStep(w, dt)

	local home = { human, mate }
	local all = { human, mate, dummy }
	Powers.mateBehavior(w)
	for _, a in all do
		Physics.updatePlayer(a, dt)
	end
	pinDummy(s)

	Physics.dribbleControl(human, ball, s.input.moveX, s.input.moveY, s.input.kick, Powers.twoOneActive(w, human))
	Physics.dribbleControl(mate, ball, 0, 0, false, w.twoOne ~= nil)
	Powers.afterPlayers(w, s.input.kick, dt)

	Physics.updateBall(ball)

	for i = 1, #all do
		for j = i + 1, #all do
			Physics.resolveCircleCollision(all[i], all[j], C.restitutionPlayer)
		end
	end

	pinDummy(s)
	updateDummyBall(s)

	local ghostHolders = {}
	for _, h in home do
		if h.powerEffect == "phantom" then
			table.insert(ghostHolders, h)
		end
	end
	local airborne = ball.sombreroTimer > 0 and ball.elevation > 8
	for _, h in home do
		if h.ignoreBallCollisionFrames <= 0 and not Powers.skipTwoOneCollision(w, h) and not (airborne and ball.dribbleLockOwner == h) then
			Physics.resolveCircleCollision(h, ball, C.restitutionBall)
		end
	end
	if dummy.ignoreBallCollisionFrames <= 0 and not w.dummyHasBall and Powers.shouldBallContact(w, dummy, ghostHolders) then
		Physics.resolveCircleCollision(dummy, ball, C.restitutionBall)
	end

	for _, post in Physics.Posts do
		Physics.resolveCirclePostCollision(ball, post, C.restitutionWall)
		for _, a in all do
			Physics.resolveCirclePostCollision(a, post, 0.35)
		end
	end
	for _, seg in Physics.NetSegments do
		for _, a in all do
			Physics.resolveCircleSegment(a, seg, 0.2)
		end
	end
	Physics.resolveBallBoundaries(ball)

	Powers.afterCollisions(w, dt)

	-- gol no treino: festa curta (faíscas + som) e a bola volta ao centro
	if s.goalCooldown > 0 then
		s.goalCooldown -= dt
	end
	local inMouth = ball.y > G.topY and ball.y < G.bottomY
	if inMouth and (ball.x < P.left - ball.radius or ball.x > P.right + ball.radius) and s.goalCooldown <= 0 then
		s.goalCooldown = 1
		Physics.spark(ball.x, ball.y, "#ffe600", 24, 1.6)
		Physics.spark(ball.x, ball.y, "#ffffff", 14, 1.3)
		Physics.sound("goal")
		notify(s.owner, "GOOOOL! Belo chute no treino")
		Powers.clear(w)
		Physics.resetBall(ball, P.centerX, P.centerY)
		w.dummyHasBall = true
	end

	-- bola sai do campo ou fica parada longe de todos: volta ao centro
	local speed = hypot(ball.vx, ball.vy)
	local tooFar = true
	for _, a in all do
		if hypot(ball.x - a.x, ball.y - a.y) <= 340 then
			tooFar = false
		end
	end
	if (ball.x < P.left - 70 or ball.x > P.right + 70 or ball.y < P.top or ball.y > P.bottom) or (speed < 0.18 and tooFar) then
		w.twoOne = nil
		Physics.resetBall(ball, P.centerX, P.centerY)
	end

	-- prévia da Curva Impossível (arco) e da Visão (passe longo) para o dono ver
	if s.tick % 3 == 0 then
		table.clear(s.preview)
		local near = hypot(ball.x - human.x, ball.y - human.y) <= human.radius + ball.radius + 54
		if human.powerEffect == "curve" and near then
			local plan = Powers.curveSolution(w, human, false, nil)
			local pts = plan.points
			local stepN = math.max(1, math.floor(#pts / 12))
			table.insert(s.preview, 1)
			for i = 1, #pts, stepN do
				table.insert(s.preview, round1(pts[i].X))
				table.insert(s.preview, round1(pts[i].Y))
			end
		elseif human.powerEffect == "vision" and human.visionPassesLeft > 0 and Physics.isBallControlledBy(human, ball) then
			local cx, cy = Powers.visionControl(w, ball.x, ball.y, mate.x, mate.y, human)
			table.insert(s.preview, 2)
			for _, v in { ball.x, ball.y, cx, cy, mate.x, mate.y } do
				table.insert(s.preview, round1(v))
			end
		end
	end
	s.tick += 1
end

-- Código visual de cada jogador (auras e rastros no cliente)
local function playerMode(a: PPlayer): number
	local e = a.powerEffect
	if a.webSnareTimer > 0 then
		return 9
	elseif a.copiedPower then
		return 13
	elseif a.snakeLungeTimer > 0 then
		return 8
	elseif a.dashTimer > 0 then
		return 1
	elseif a.twoOneRunTimer > 0 then
		return 10
	elseif e == "phantom" then
		return 7
	elseif e == "ego" then
		return 2
	elseif e == "vision" then
		return 3
	elseif e == "eagle" then
		return 4
	elseif e == "sniper" then
		return 5
	elseif e == "curve" then
		return 6
	elseif a.nextKickPower > 1 then
		return 11
	elseif a.controlPulseTimer > 0 then
		return 12
	end
	return 0
end

local function ballMode(b: PBall): number
	if b.visionFlight and not (b.visionFlight :: Physics.Flight).completed then
		return 6
	elseif b.curveTimer > 0 then
		return 2
	elseif b.sniperShotTimer > 0 then
		return 3
	elseif b.pistolTrailTimer > 0 then
		return 4
	elseif b.sombreroTimer > 0 or b.beeAuraTimer > 0 then
		return 5
	elseif b.powerShotTimer > 0 then
		return 1
	end
	return 0
end

-- Estado enviado ao dono:
-- { tick, bx, by, bvx, bvy, altura, modoBola, (x, y, anel, modo) x3, nTeias, (x, y, raio, presa) x n, prévia... }
local function snapshot(s: Session): { number }
	local b = s.ball
	local out = { s.tick, round1(b.x), round1(b.y), round1(b.vx), round1(b.vy), round1(b.elevation), ballMode(b) + (if s.human.copyTintTimer > 0 and ballMode(b) > 0 then 100 else 0) }
	for _, a in { s.human, s.mate, s.dummy } do
		table.insert(out, round1(a.x))
		table.insert(out, round1(a.y))
		table.insert(out, if a.kickRingTimer > 0 then 1 else 0)
		table.insert(out, playerMode(a) + (if a.copyTintTimer > 0 then 100 else 0))
	end
	table.insert(out, #s.world.webTraps)
	for _, t in s.world.webTraps do
		table.insert(out, round1(t.x))
		table.insert(out, round1(t.y))
		table.insert(out, t.radius)
		table.insert(out, if t.triggered then 1 else 0)
	end
	if #s.preview > 0 then
		for _, v in s.preview do
			table.insert(out, v)
		end
	else
		table.insert(out, 0)
	end
	return out
end

local function sendHud(s: Session, force: boolean)
	local id = equippedPower(s)
	local status, fill, ready, active = Powers.hudState(s.world, s.human, id)
	local key = string.format("%s|%s|%.2f|%s|%s|%s", id or "", status, fill, tostring(ready), tostring(active), tostring(s.human.copiedPower))
	if force or key ~= s.lastHud then
		s.lastHud = key
		Remotes.event("SimHud"):FireClient(s.owner, { power = id, status = status, fill = fill, ready = ready, active = active, copied = s.human.copiedPower, copyTime = s.human.copyTimer })
	end
end

function TrainingService.start(player: Player)
	local human = Physics.newPlayer(1, 0, 0, true, true)
	local mate = Physics.newPlayer(2, 0, 0, false, true)
	local dummy = Physics.newPlayer(3, 0, 0, false, false)
	local ball = Physics.newBall(P.centerX, P.centerY)
	local s: Session = {
		owner = player,
		human = human,
		mate = mate,
		dummy = dummy,
		ball = ball,
		input = { moveX = 0, moveY = 0, kick = false, pass = false, power = false },
		world = Powers.newWorld({ human, mate }, { dummy }, human, ball, true, function(actor: PPlayer, message: string)
			if actor == human then
				notify(player, message)
			end
		end),
		accumulator = 0,
		sendTimer = 0,
		hudTimer = 0,
		lastHud = "",
		events = {},
		preview = {},
		tick = 0,
		inputCount = 0,
		inputWindow = 0,
		goalCooldown = 0,
	}
	resetPositions(s)
	sessions[player] = s
	-- elenco para a Arena: você, o companheiro parado e o adversário de treino
	local prof = ProfileService.get(player)
	local color = if prof then prof.color else "#2b70f6"
	Remotes.event("SimRoster"):FireClient(player, {
		me = 1,
		players = {
			{ name = if prof then prof.name else "Você", color = color, number = if prof then prof.number else 10, team = "home" },
			{ name = "Companheiro", color = color, number = 7, team = "home" },
			{ name = "Adversário de treino", color = "#e53935", number = 10, team = "away" },
		},
	})
	Remotes.unreliable("SimState"):FireClient(player, snapshot(s))
	sendHud(s, true)
end

function TrainingService.stop(player: Player)
	sessions[player] = nil
end

function TrainingService.reset(player: Player): boolean
	local s = sessions[player]
	if not s then
		return false
	end
	resetPositions(s)
	-- reiniciar o treino também zera as recargas (como o resetTraining do original)
	s.human.powerCooldown = 0
	return true
end

function TrainingService.isActive(player: Player): boolean
	return sessions[player] ~= nil
end

function TrainingService.refreshHud(player: Player)
	local s = sessions[player]
	if s then
		sendHud(s, true)
	end
end

local function axis(v: any): number?
	if v == -1 or v == 0 or v == 1 then
		return v
	end
	return nil
end

local function finiteIn(v: any, lo: number, hi: number): number?
	if typeof(v) ~= "number" or v ~= v or v < lo or v > hi then
		return nil
	end
	return v
end

-- Pedido de comando do cliente: só aceita valores válidos e em frequência razoável.
-- (moveX, moveY, chute, passe, poder, mira X?, mira Y?) — a mira é a posição do mouse no campo.
local function onInput(player: Player, moveX: any, moveY: any, kick: any, pass: any, power: any, aimX: any, aimY: any)
	local s = sessions[player]
	if not s then
		return
	end
	local now = os.clock()
	if now - s.inputWindow > 1 then
		s.inputWindow = now
		s.inputCount = 0
	end
	s.inputCount += 1
	if s.inputCount > MAX_INPUTS_PER_SECOND then
		return
	end
	local mx, my = axis(moveX), axis(moveY)
	if mx == nil or my == nil or typeof(kick) ~= "boolean" or typeof(pass) ~= "boolean" or (power ~= nil and typeof(power) ~= "boolean") then
		return
	end
	s.input.moveX = mx
	s.input.moveY = my
	s.input.kick = kick
	if pass then
		s.input.pass = true
	end
	if power == true then
		s.input.power = true
	end
	local ax, ay = finiteIn(aimX, -100, 1100), finiteIn(aimY, -100, 700)
	if ax and ay then
		s.world.input.aimX = ax
		s.world.input.aimY = ay
		s.world.input.aimAge = 0
	end
end

-- Só no Studio: ponte de testes para posicionar jogador/bola e conferir cada habilidade
local function debugHook()
	local bf = Instance.new("BindableFunction")
	bf.Name = "TrainingDebug"
	bf.OnInvoke = function(player: Player, cmd: string, a: any, b: any, c: any, d: any): string
		local s = sessions[player]
		if not s then
			return "sem treino"
		end
		local h, ball = s.human, s.ball
		if cmd == "place" and a and b then
			h.x, h.y, h.vx, h.vy = a, b, 0, 0
			if c and d then
				ball.x, ball.y, ball.vx, ball.vy = c, d, 0, 0
				ball.dribbleLockTimer, ball.dribbleLockOwner = 0, nil
				s.world.dummyHasBall = false
			end
		elseif cmd == "face" and a and b then
			h.facingX, h.facingY = a, b
		elseif cmd == "cool" then
			h.powerCooldown = 0
		elseif cmd == "reset" then
			resetPositions(s)
			h.powerCooldown = 0
		elseif cmd == "equip" and typeof(a) == "string" then
			local profile = ProfileService.get(player)
			if profile then
				profile.equippedPower = a
				ProfileService.replicate(player)
			end
		elseif cmd == "input" then
			-- (moveX, moveY, chute 0/1, extra: 1 = passe, 2 = poder)
			s.input.moveX, s.input.moveY, s.input.kick = a or 0, b or 0, c == 1
			if d == 1 then
				s.input.pass = true
			elseif d == 2 then
				s.input.power = true
			end
		end
		return string.format("j=(%.0f,%.0f) bola=(%.0f,%.0f v=%.1f) efeito=%s recarga=%.1f teias=%d", h.x, h.y, ball.x, ball.y, hypot(ball.vx, ball.vy), tostring(h.powerEffect), h.powerCooldown, #s.world.webTraps)
	end
	bf.Parent = game:GetService("ServerStorage")
end

function TrainingService.init()
	if RunService:IsStudio() then
		debugHook()
	end
	Remotes.event("SimInput").OnServerEvent:Connect(onInput)
	Players.PlayerRemoving:Connect(TrainingService.stop)

	RunService.Heartbeat:Connect(function(dt: number)
		local frame = math.min(dt, 0.1)
		for player, s in sessions do
			-- efeitos e sons desta sessão vão para a fila do dono
			Physics.emit = function(kind: string, data: { [string]: any })
				if #s.events < MAX_EVENTS_PER_BATCH then
					local copy = table.clone(data)
					if typeof(copy.x) == "number" then
						copy.x = round1(copy.x)
						copy.y = round1(copy.y)
					end
					copy.k = kind
					if s.human.copyTintTimer > 0 then
						-- habilidade copiada pelo Camaleão: efeitos em roxo
						copy.tint = true
						if kind == "spark" then
							copy.color = if math.random() < 0.5 then "#c084fc" else "#e9d5ff"
						end
					end
					table.insert(s.events, copy)
				end
			end
			s.accumulator += frame
			while s.accumulator >= Physics.DT do
				step(s, Physics.DT)
				s.accumulator -= Physics.DT
			end
			Physics.emit = function() end
			s.sendTimer += frame
			if s.sendTimer >= SEND_INTERVAL then
				s.sendTimer = 0
				Remotes.unreliable("SimState"):FireClient(player, snapshot(s))
				if #s.events > 0 then
					Remotes.event("SimEvent"):FireClient(player, s.events)
					s.events = {}
				end
			end
			s.hudTimer += frame
			if s.hudTimer >= HUD_INTERVAL then
				s.hudTimer = 0
				sendHud(s, false)
			end
		end
	end)
end

return TrainingService
