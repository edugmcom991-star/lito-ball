--!strict
-- Modo Treino Livre (beginTraining/resetTraining/physicsStep do main.js), simulado no servidor.
-- Cada jogador tem a própria sessão de treino. O cliente só envia teclas; o servidor calcula tudo
-- e devolve a posição dos corpos ~30 vezes por segundo.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Physics = require(Shared:WaitForChild("Physics"))
local Remotes = require(Shared:WaitForChild("Remotes"))

type PPlayer = Physics.Player
type PBall = Physics.Ball

local TrainingService = {}

local P = Physics.Pitch
local C = Physics.C
local hypot = Physics.hypot

local SEND_INTERVAL = 1 / 30
local MAX_INPUTS_PER_SECOND = 90

type Input = { moveX: number, moveY: number, kick: boolean, pass: boolean }

type Session = {
	owner: Player,
	human: PPlayer, -- player1
	mate: PPlayer, -- homeMate (parado no treino)
	dummy: PPlayer, -- player2 (adversário de treino, fixo)
	ball: PBall,
	input: Input,
	dummyHasBall: boolean,
	accumulator: number,
	sendTimer: number,
	tick: number,
	inputCount: number,
	inputWindow: number,
}

local sessions: { [Player]: Session } = {}

local function notify(session: Session, message: string)
	Remotes.event("SimNotice"):FireClient(session.owner, message)
end

local function pinDummy(s: Session)
	local d = s.dummy
	d.x = P.centerX - 70
	d.y = P.centerY
	d.vx, d.vy = 0, 0
	d.facingX, d.facingY = -1, 0
end

-- resetTraining()
local function resetPositions(s: Session)
	s.dummyHasBall = true
	Physics.resetPlayer(s.human, P.centerX - 200, P.centerY)
	s.human.facingX, s.human.facingY = 1, 0
	Physics.resetPlayer(s.mate, P.centerX - 285, P.centerY + 105)
	Physics.resetPlayer(s.dummy, P.centerX - 70, P.centerY)
	pinDummy(s)
	Physics.resetBall(s.ball, P.centerX, P.centerY)
	s.input.kick = false
	s.input.pass = false
end

-- updateTrainingDummyBall()
local function updateDummyBall(s: Session)
	local b, d = s.ball, s.dummy
	local distance = hypot(b.x - d.x, b.y - d.y)
	local speed = hypot(b.vx, b.vy)
	local holdDistance = d.radius + b.radius + 4
	if b.dribbleLockOwner == s.human or speed > 4.5 or distance > holdDistance + 65 then
		s.dummyHasBall = false
	elseif not s.dummyHasBall and b.dribbleLockOwner == nil and speed < 0.8 and distance < 100 and d.tackleStaggerTimer <= 0 then
		s.dummyHasBall = true
	end
	if not s.dummyHasBall then
		return
	end
	b.x = d.x - d.radius - b.radius - 4
	b.y = d.y
	b.vx, b.vy = 0, 0
	b.dribbleLockTimer = 1 / 60
	b.dribbleLockOwner = d
end

-- isVisionPassLaneBlocked() no treino: só as traves bloqueiam
local function passLaneBlocked(s: Session, target: PPlayer): boolean
	local b = s.ball
	for _, post in Physics.Posts do
		local dx, dy = target.x - b.x, target.y - b.y
		local lenSq = dx * dx + dy * dy
		local t = if lenSq > 0 then math.clamp(((post.x - b.x) * dx + (post.y - b.y) * dy) / lenSq, 0, 1) else 0
		if hypot(post.x - (b.x + t * dx), post.y - (b.y + t * dy)) < post.radius + b.radius + 5 then
			return true
		end
	end
	return false
end

-- physicsStep(dt) do modo treino
local function step(s: Session, dt: number)
	local human, mate, dummy, ball = s.human, s.mate, s.dummy, s.ball
	local moveX, moveY = Physics.applyMovement(human, s.input.moveX, s.input.moveY)

	if s.input.pass then
		s.input.pass = false
		local d = hypot(mate.x - human.x, mate.y - human.y)
		if d > 360 then
			notify(s, "Nenhum aliado próximo para receber o passe")
		elseif passLaneBlocked(s, mate) then
			notify(s, "Linha de passe bloqueada")
		elseif not Physics.tryKick(human, ball, moveX, moveY, true, mate) then
			notify(s, if human.kickCooldownTimer > 0 then "Aguarde para passar" else "Chegue perto da bola para passar")
		end
	elseif s.input.kick then
		Physics.tryKick(human, ball, moveX, moveY, false, nil)
	end

	local home = { human, mate }
	local all = { human, mate, dummy }
	for _, a in all do
		Physics.updatePlayer(a, dt)
	end
	pinDummy(s)

	Physics.dribbleControl(human, ball, s.input.moveX, s.input.moveY, s.input.kick)
	Physics.dribbleControl(mate, ball, 0, 0, false)

	Physics.updateBall(ball)

	for i = 1, #all do
		for j = i + 1, #all do
			Physics.resolveCircleCollision(all[i], all[j], C.restitutionPlayer)
		end
	end

	pinDummy(s)
	updateDummyBall(s)

	for _, h in home do
		if h.ignoreBallCollisionFrames <= 0 then
			Physics.resolveCircleCollision(h, ball, C.restitutionBall)
		end
	end
	if dummy.ignoreBallCollisionFrames <= 0 then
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

	-- bola sai do campo ou fica parada longe de todos: volta ao centro
	local speed = hypot(ball.vx, ball.vy)
	local tooFar = true
	for _, a in all do
		if hypot(ball.x - a.x, ball.y - a.y) <= 340 then
			tooFar = false
		end
	end
	if ball.x < P.left or ball.x > P.right or ball.y < P.top or ball.y > P.bottom or (speed < 0.18 and tooFar) then
		Physics.resetBall(ball, P.centerX, P.centerY)
	end
	s.tick += 1
end

local function round1(n: number): number
	return math.floor(n * 10 + 0.5) / 10
end

-- Estado enviado ao dono: { tick, bola {x,y}, jogadores {x,y,anel} }
local function snapshot(s: Session): { number }
	local b = s.ball
	local out = { s.tick, round1(b.x), round1(b.y), round1(b.vx), round1(b.vy) }
	for _, a in { s.human, s.mate, s.dummy } do
		table.insert(out, round1(a.x))
		table.insert(out, round1(a.y))
		table.insert(out, if a.kickRingTimer > 0 then 1 else 0)
	end
	return out
end

function TrainingService.start(player: Player)
	local s: Session = {
		owner = player,
		human = Physics.newPlayer(1, 0, 0, true, true),
		mate = Physics.newPlayer(2, 0, 0, false, true),
		dummy = Physics.newPlayer(3, 0, 0, false, false),
		ball = Physics.newBall(P.centerX, P.centerY),
		input = { moveX = 0, moveY = 0, kick = false, pass = false },
		dummyHasBall = true,
		accumulator = 0,
		sendTimer = 0,
		tick = 0,
		inputCount = 0,
		inputWindow = 0,
	}
	resetPositions(s)
	sessions[player] = s
	Remotes.unreliable("SimState"):FireClient(player, snapshot(s))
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
	return true
end

function TrainingService.isActive(player: Player): boolean
	return sessions[player] ~= nil
end

local function axis(v: any): number?
	if v == -1 or v == 0 or v == 1 then
		return v
	end
	return nil
end

-- Pedido de comando do cliente: só aceita valores válidos e em frequência razoável
local function onInput(player: Player, moveX: any, moveY: any, kick: any, pass: any)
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
	if mx == nil or my == nil or typeof(kick) ~= "boolean" or typeof(pass) ~= "boolean" then
		return
	end
	s.input.moveX = mx
	s.input.moveY = my
	s.input.kick = kick
	if pass then
		s.input.pass = true
	end
end

function TrainingService.init()
	Remotes.event("SimInput").OnServerEvent:Connect(onInput)
	Players.PlayerRemoving:Connect(TrainingService.stop)

	RunService.Heartbeat:Connect(function(dt: number)
		local frame = math.min(dt, 0.1)
		for player, s in sessions do
			s.accumulator += frame
			while s.accumulator >= Physics.DT do
				step(s, Physics.DT)
				s.accumulator -= Physics.DT
			end
			s.sendTimer += frame
			if s.sendTimer >= SEND_INTERVAL then
				s.sendTimer = 0
				Remotes.unreliable("SimState"):FireClient(player, snapshot(s))
			end
		end
	end)
end

return TrainingService
