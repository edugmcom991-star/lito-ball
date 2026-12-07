--!strict
-- As 12 habilidades do LitoBall (js/skills/*.js), sem desenho: só a lógica de jogo.
-- Roda no servidor. O desenho (auras, rastros, teia, cobra) é feito no cliente a partir do estado enviado.
local Physics = require(script.Parent:WaitForChild("Physics"))

type PPlayer = Physics.Player
type PBall = Physics.Ball

local Powers = {}

local P = Physics.Pitch
local G = Physics.Goals
local C = Physics.C
local S = Physics.Stadium
local CD = Physics.Cooldowns
local hypot = Physics.hypot
local spark = Physics.spark
local sound = Physics.sound
local psd = Physics.pointSegmentDistance

Powers.Names = {
	cannon = "Chute de Pistola",
	sprint = "Speedster",
	phantom = "Drible da Abelha",
	vision = "Visão de Campo",
	curve = "Curva Impossível",
	twoOne = "Toque e Passa",
	snakeTackle = "Bote da Serpente",
	control = "Domínio Perfeito",
	eagle = "Salto de Águia",
	sniper = "Instinto de Artilheiro",
	shadow = "WEB",
	ego = "Despertar do Ego",
	copy = "Camaleão",
} :: { [string]: string }

export type Snake = {
	owner: PPlayer,
	target: PPlayer?,
	phase: string,
	timer: number,
	phaseDuration: number,
	dirX: number,
	dirY: number,
	disarmed: boolean,
}
export type CurveShot = { owner: PPlayer, phase: string, timer: number }
export type WebTrap = {
	owner: PPlayer,
	isHome: boolean,
	x: number,
	y: number,
	radius: number,
	timer: number,
	openElapsed: number,
	triggered: boolean,
	snareTarget: PPlayer?,
	snareTimer: number,
	rotation: number,
}
export type TwoOne = {
	mode: string,
	wallSide: string?,
	phase: string,
	owner: PPlayer,
	target: PPlayer?,
	relayX: number,
	relayY: number,
	pivotX: number,
	pivotY: number,
	timer: number,
	outboundTimer: number,
	returnAssistTimer: number,
}

export type Input = { moveX: number, moveY: number, aimX: number?, aimY: number?, aimAge: number, kick: boolean? }

export type World = {
	home: { PPlayer },
	away: { PPlayer },
	human: PPlayer,
	ball: PBall,
	training: boolean,
	input: Input,
	inputs: { [PPlayer]: Input }?, -- partida online: comandos de cada jogador humano
	dummyHasBall: boolean,
	snakes: { Snake },
	curveShots: { CurveShot },
	webTraps: { WebTrap },
	twoOne: TwoOne?,
	sombrero: any?, -- chapéu em andamento: dono, saída, pouso e lado da volta
	lastUsed: { [PPlayer]: { id: string, t: number } }, -- última habilidade de cada jogador (para o Camaleão)
	time: number,
	notify: (actor: PPlayer, message: string) -> (),
}

local WEB_TRAP_DURATION = 4.5
local WEB_TRAP_RADIUS = 54
local WEB_SNARE_DURATION = 1.28
local SNAKE_MIN_RANGE = 28
local SNAKE_MAX_RANGE = 235

function Powers.newWorld(home: { PPlayer }, away: { PPlayer }, human: PPlayer, ball: PBall, training: boolean, notify: (PPlayer, string) -> ()): World
	return {
		home = home,
		away = away,
		human = human,
		ball = ball,
		training = training,
		input = { moveX = 0, moveY = 0, aimX = nil, aimY = nil, aimAge = 999 },
		dummyHasBall = training,
		snakes = {},
		curveShots = {},
		webTraps = {},
		twoOne = nil,
		sombrero = nil,
		lastUsed = {},
		time = 0,
		notify = notify,
	}
end

function Powers.clear(w: World)
	table.clear(w.snakes)
	table.clear(w.curveShots)
	table.clear(w.webTraps)
	w.twoOne = nil
	w.sombrero = nil
	for _, p in w.home do
		p.webSnareTimer = 0
	end
	for _, p in w.away do
		p.webSnareTimer = 0
	end
end

local function isHome(w: World, a: PPlayer): boolean
	return table.find(w.home, a) ~= nil
end

local function opponentsOf(w: World, a: PPlayer): { PPlayer }
	return if isHome(w, a) then w.away else w.home
end

local function teammatesOf(w: World, a: PPlayer): { PPlayer }
	local list = if isHome(w, a) then w.home else w.away
	local out = {}
	for _, m in list do
		if m ~= a then
			table.insert(out, m)
		end
	end
	return out
end

local function say(w: World, a: PPlayer, msg: string)
	if a.isHuman then
		w.notify(a, msg)
	end
end

-- comandos do jogador (treino: só o humano; partida: cada jogador tem os seus)
local function inputOf(w: World, a: PPlayer): Input?
	if w.inputs then
		return (w.inputs :: { [PPlayer]: Input })[a]
	end
	return if a == w.human then w.input else nil
end
Powers.inputOf = inputOf

local function controlled(w: World, list: { PPlayer }): PPlayer?
	for _, a in list do
		if Physics.isBallControlledBy(a, w.ball) then
			return a
		end
	end
	return nil
end

local function clampPitch(x: number, y: number, radius: number): (number, number)
	return math.clamp(x, P.left + radius + 4, P.right - radius - 4), math.clamp(y, P.top + radius + 4, P.bottom - radius - 4)
end

---------------------------------------------------------------------------
-- Drible da Abelha (phantom)
---------------------------------------------------------------------------

local function phantomStats(_a: PPlayer)
	-- nível 1 (a melhoria de nível vem com a loja funcionando)
	return { duration = 0.55, dodgeChance = 0.38, cutForce = 4.0, cooldown = 12 }
end

local function choosePhantomCut(w: World, a: PPlayer): (number, number)
	local sideX, sideY = -a.facingY, a.facingX
	local opps = opponentsOf(w, a)
	local bot = opps[1]
	for _, o in opps do
		if hypot(o.x - a.x, o.y - a.y) < hypot(bot.x - a.x, bot.y - a.y) then
			bot = o
		end
	end
	local function score(sign: number): number
		local x = a.x + sideX * sign * 64
		local y = a.y + sideY * sign * 64
		local clearance = math.min(x - S.minX, S.maxX - x, y - S.minY, S.maxY - y)
		return (if bot then hypot(x - bot.x, y - bot.y) else 0) + math.min(clearance, 64) * 0.35
	end
	local sign = if score(1) >= score(-1) then 1 else -1
	return sideX * sign, sideY * sign
end

local function phantomEvadesBote(w: World, holder: PPlayer, defender: PPlayer): boolean
	if holder.powerEffect ~= "phantom" or holder.powerEffectTimer <= 0 then
		return false
	end
	local b = w.ball
	if b.sombreroTimer > 0 and b.elevation > 8 and defender == b.sombreroDefender then
		return true
	end
	local inRange = hypot(defender.x - b.x, defender.y - b.y) <= defender.radius + b.radius + 8
	if inRange and not holder.ghostDodgeUsed then
		holder.ghostDodgeUsed = true
		holder.ghostDodgeSuccess = math.random() < phantomStats(holder).dodgeChance
		if holder.ghostDodgeSuccess then
			say(w, holder, "O Monstro driblou o marcador!")
		end
	end
	return holder.ghostDodgeSuccess
end

-- shouldBallContact()
function Powers.shouldBallContact(w: World, colliding: PPlayer, ghostHolders: { PPlayer }): boolean
	local b = w.ball
	if b.sombreroTimer > 0 and b.elevation > 8 and colliding == b.sombreroDefender then
		return false
	end
	for _, h in ghostHolders do
		if phantomEvadesBote(w, h, colliding) then
			return false
		end
	end
	return true
end

-- updatePhantomBallCarry()
function Powers.phantomCarry(w: World, a: PPlayer, kickHeld: boolean)
	local b = w.ball
	if a.powerEffect ~= "phantom" or a.phantomDribbleTimer <= 0 or (b.dribbleLockTimer > 0 and b.dribbleLockOwner == a) or kickHeld then
		return
	end
	if b.sombreroTimer > 0 then
		return
	end
	local pin = inputOf(w, a)
	local ix = if pin then pin.moveX else 0
	local iy = if pin then pin.moveY else 0
	if ix ~= 0 or iy ~= 0 then
		local l = hypot(ix, iy)
		a.phantomDirectionX, a.phantomDirectionY = ix / l, iy / l
	elseif hypot(a.vx, a.vy) > 0.8 then
		local l = hypot(a.vx, a.vy)
		a.phantomDirectionX, a.phantomDirectionY = a.vx / l, a.vy / l
	end
	local tx = a.x + a.phantomDirectionX * (a.radius + b.radius + 4)
	local ty = a.y + a.phantomDirectionY * (a.radius + b.radius + 4)
	local function corr(v: number): number
		return math.clamp(v * 0.12, -2.1, 2.1)
	end
	b.vx += (a.vx - b.vx) * 0.08 + corr(tx - b.x)
	b.vy += (a.vy - b.vy) * 0.08 + corr(ty - b.y)
end

---------------------------------------------------------------------------
-- Curva Impossível (curveShot.js)
---------------------------------------------------------------------------

local function simulateArc(sx: number, sy: number, angle: number, speed: number, spin: number, steps: number): { Vector2 }
	local pts = { Vector2.new(sx, sy) }
	local x, y = sx, sy
	local vx, vy = math.cos(angle) * speed, math.sin(angle) * speed
	local maxSpeed = C.ballMaxSpeed * 1.48
	local dTheta = spin / 60
	local cos, sin = math.cos(dTheta), math.sin(dTheta)
	for _ = 1, steps do
		local nvx = vx * cos - vy * sin
		local nvy = vx * sin + vy * cos
		vx, vy = nvx * C.dampingBall, nvy * C.dampingBall
		local spd = hypot(vx, vy)
		if spd > maxSpeed then
			vx, vy = vx / spd * maxSpeed, vy / spd * maxSpeed
		end
		x += vx
		y += vy
		table.insert(pts, Vector2.new(x, y))
		if x < P.left - 24 or x > P.right + 24 then
			break
		end
		if y < P.top + C.ballRadius or y > P.bottom - C.ballRadius then
			break
		end
	end
	return pts
end

local function arcScore(pts: { Vector2 }, tx: number, ty: number, opps: { PPlayer }): number
	local minOpp, minPost, wall, minT = math.huge, math.huge, 0, math.huge
	for i = 2, #pts do
		local pt = pts[i]
		if pt.Y < P.top + 16 or pt.Y > P.bottom - 16 then
			wall += 120
		end
		for _, o in opps do
			minOpp = math.min(minOpp, hypot(pt.X - o.x, pt.Y - o.y) - o.radius - C.ballRadius)
		end
		for _, post in Physics.Posts do
			minPost = math.min(minPost, hypot(pt.X - post.x, pt.Y - post.y) - post.radius - C.ballRadius)
		end
		minT = math.min(minT, hypot(pt.X - tx, pt.Y - ty))
	end
	local last = pts[#pts]
	local clear = math.min(math.max(minOpp, -40), 95) * 1.6
	local postClear = math.min(math.max(minPost, -20), 40) * 1.2
	local acc = -minT * 1.15 - hypot(last.X - tx, last.Y - ty) * 0.25
	return clear + postClear + acc - wall
end

export type CurvePlan = { launchAngle: number, launchSpeed: number, spinRate: number, side: number, flight: number, points: { Vector2 } }

-- computeCurveSolution()
function Powers.curveSolution(w: World, a: PPlayer, isPass: boolean, passTarget: PPlayer?): CurvePlan
	local b = w.ball
	local opps = opponentsOf(w, a)
	local sx, sy = b.x, b.y
	local tx, ty: number, number
	local home = isHome(w, a)
	if isPass and passTarget then
		tx, ty = passTarget.x + passTarget.vx * 12, passTarget.y + passTarget.vy * 12
	elseif a.isHuman then
		local goalX = P.right + 14
		local upperY, lowerY = G.topY + 26, G.bottomY - 26
		local inp = inputOf(w, a) or w.input
		local hasKeys = inp.moveX ~= 0 or inp.moveY ~= 0
		local mouse = inp.aimX ~= nil and inp.aimAge < 6.5
		if mouse and not hasKeys then
			local mx, my = inp.aimX :: number, inp.aimY :: number
			if mx > sx + 35 then
				local clampedGoalY = math.clamp(my, G.topY + 18, G.bottomY - 18)
				local dxm, dym = mx - sx, my - sy
				local projY = sy + (if dxm > 20 then (dym / dxm) * (goalX - sx) else 0)
				if mx > P.centerX + 40 and projY >= G.topY - 55 and projY <= G.bottomY + 55 then
					tx = goalX
					ty = math.clamp(projY * 0.65 + clampedGoalY * 0.35, G.topY + 18, G.bottomY - 18)
				else
					tx = math.clamp(mx, P.left + 20, goalX)
					ty = math.clamp(my, P.top + 24, P.bottom - 24)
				end
			else
				tx = math.clamp(mx, P.left + 20, P.right + 14)
				ty = math.clamp(my, P.top + 24, P.bottom - 24)
			end
		elseif hasKeys then
			local kx, ky = inp.moveX, inp.moveY
			if kx >= 0 then
				tx = goalX
				ty = if ky < 0 then upperY elseif ky > 0 then lowerY elseif sy < P.centerY then lowerY else upperY
			else
				local l = hypot(kx, ky)
				tx = math.max(P.left + 28, sx + (kx / l) * 280)
				ty = math.clamp(sy + (ky / l) * 280, P.top + 28, P.bottom - 28)
			end
		else
			local function space(cy: number): number
				local m = 180
				for _, o in opps do
					m = math.min(m, psd(o.x, o.y, sx, sy, goalX, cy))
				end
				return m
			end
			tx = goalX
			ty = if space(upperY) >= space(lowerY) then upperY else lowerY
		end
	else
		local goalX = if home then P.right + 14 else P.left - 14
		tx, ty = goalX, G.topY + 26
	end

	local dx, dy = tx - sx, ty - sy
	local dist = hypot(dx, dy)
	if dist == 0 then
		dist = 1
	end
	local base = math.atan2(dy, dx)
	local speed = if isPass then C.kickPower * 1.18 else C.kickPower * (if dist > 380 then 1.46 else 1.36)
	local flight = math.clamp(dist / (speed * 42), 0.42, 0.95)
	local frames = math.round(flight * 60)
	local alpha0 = math.clamp(dist / 740, 0.24, 0.46)
	local best: CurvePlan? = nil
	local bestScore = -math.huge
	for _, side in { -1, 1 } do
		local launch = base - side * alpha0
		local spin = side * ((2.08 * alpha0) / flight)
		local pts = simulateArc(sx, sy, launch, speed, spin, frames)
		local sc = arcScore(pts, tx, ty, opps)
		if best == nil or sc > bestScore then
			bestScore = sc
			best = { launchAngle = launch, launchSpeed = speed, spinRate = spin, side = side, flight = flight, points = pts }
		end
	end
	return best :: CurvePlan
end

-- launchCurveShot()
function Powers.launchCurveShot(w: World, a: PPlayer, isPass: boolean, target: PPlayer?): boolean
	local b = w.ball
	local plan = Powers.curveSolution(w, a, isPass, target)
	local dirX, dirY = math.cos(plan.launchAngle), math.sin(plan.launchAngle)
	a.facingX, a.facingY = dirX, dirY
	a.kickRingTimer = 0.18
	a.kickCooldownTimer = C.kickCooldown
	a.ignoreBallCollisionFrames = 5
	b.passTarget = if isPass then target else nil
	b.passSource = if isPass then a else nil
	b.passExpiry = if isPass then 2.8 else 0
	local place = a.radius + b.radius + 3
	b.x = math.clamp(a.x + dirX * place, P.left + b.radius + 2, P.right - b.radius - 2)
	b.y = math.clamp(a.y + dirY * place, P.top + b.radius + 2, P.bottom - b.radius - 2)
	b.vx, b.vy = dirX * plan.launchSpeed, dirY * plan.launchSpeed
	b.dribbleLockTimer = 0.48
	b.dribbleLockOwner = a
	b.powerShotTimer = math.max(b.powerShotTimer, plan.flight + 0.12)
	b.curveTimer = plan.flight + 0.12
	b.curveSide = plan.side
	b.curveRate = math.abs(plan.spinRate)
	a.powerEffect = nil
	a.powerEffectTimer = 0
	a.powerCooldown = CD.curve
	a.nextKickPower, a.nextKickReach = 1, 1
	a.vx -= dirX * 0.6
	a.vy -= dirY * 0.6
	if w.training and a == w.human then
		w.dummyHasBall = false
	end
	table.insert(w.curveShots, { owner = a, phase = "flight", timer = plan.flight + 0.14 })
	spark(b.x, b.y, "#38bdf8", 14, 1.35)
	sound("curve")
	say(w, a, "Curva Impossível disparada!")
	return true
end

local function updateCurveShots(w: World, dt: number)
	local b = w.ball
	if b.curveImpact then
		b.curveImpact = false
		spark(b.x, b.y, "#a855f7", 12, 1.25)
	end
	for i = #w.curveShots, 1, -1 do
		local shot = w.curveShots[i]
		shot.timer = math.max(0, shot.timer - dt)
		if shot.phase == "flight" then
			if math.random() < 0.85 then
				spark(b.x, b.y, if math.random() < 0.5 then "#38bdf8" else "#a855f7", 1, 0.5)
			end
			if shot.timer <= 0 or b.curveTimer <= 0 then
				shot.phase = "fade"
				shot.timer = 0.28
			end
		elseif shot.timer <= 0 then
			table.remove(w.curveShots, i)
		end
	end
end

---------------------------------------------------------------------------
-- Bote da Serpente (snakeTackle.js)
---------------------------------------------------------------------------

local function snakeTarget(w: World, a: PPlayer)
	local b = w.ball
	local opps = opponentsOf(w, a)
	local carrier = controlled(w, opps)
	if not carrier and w.training and a == w.human then
		local dummy = w.away[1]
		if dummy and (w.dummyHasBall or hypot(b.x - dummy.x, b.y - dummy.y) <= dummy.radius + b.radius + 32) then
			carrier = dummy
		end
	end
	if not carrier then
		local best, bestD = nil, math.huge
		for _, o in opps do
			local d = hypot(o.x - b.x, o.y - b.y)
			if d < bestD then
				best, bestD = o, d
			end
		end
		if best and bestD <= best.radius + b.radius + 42 then
			carrier = best
		end
	end
	local tx = if carrier then b.x * 0.65 + carrier.x * 0.35 else b.x
	local ty = if carrier then b.y * 0.65 + carrier.y * 0.35 else b.y
	local dist = math.min(hypot(tx - a.x, ty - a.y), hypot(b.x - a.x, b.y - a.y), if carrier then hypot(carrier.x - a.x, carrier.y - a.y) else math.huge)
	return carrier, tx, ty, dist
end

local function startSnake(w: World, a: PPlayer): boolean
	local b = w.ball
	local home = isHome(w, a)
	local inOwnHalf = if home then a.x <= P.centerX else a.x >= P.centerX
	if not inOwnHalf then
		say(w, a, "Bote da Serpente só pode ser usado no seu campo de defesa!")
		return false
	end
	local opps = opponentsOf(w, a)
	local anyNear = w.training and w.dummyHasBall
	for _, o in opps do
		if hypot(o.x - b.x, o.y - b.y) <= o.radius + b.radius + 54 then
			anyNear = true
		end
	end
	local carrier, tx, ty, dist = snakeTarget(w, a)
	if not carrier and not anyNear and dist > 140 then
		say(w, a, "Aproxime-se do adversário com a bola para dar o bote")
		return false
	end
	if dist < SNAKE_MIN_RANGE then
		say(w, a, "Perto demais! Dê um passo atrás para encaixar o bote")
		return false
	end
	if dist > SNAKE_MAX_RANGE then
		say(w, a, "Fora de alcance! Aproxime-se do rival ou da bola")
		return false
	end
	local dx, dy = tx - a.x, ty - a.y
	local raw = hypot(dx, dy)
	if raw == 0 then
		raw = 1
	end
	local dirX, dirY = dx / raw, dy / raw
	a.facingX, a.facingY = dirX, dirY
	a.powerCooldown = CD.snakeTackle
	a.snakeLungeTimer = 0.19
	a.vx, a.vy = dirX * 9.5, dirY * 9.5
	table.insert(w.snakes, { owner = a, target = carrier, phase = "lunge", timer = 0.16, phaseDuration = 0.16, dirX = dirX, dirY = dirY, disarmed = false })
	spark(a.x, a.y, "#a855f7", 12, 1.2)
	Physics.emit("snake", { x = a.x, y = a.y, dx = dirX, dy = dirY })
	sound("snake")
	return true
end

local function resolveDisarm(w: World, t: Snake)
	if t.disarmed then
		return
	end
	t.disarmed = true
	local a, b = t.owner, w.ball
	local opps = opponentsOf(w, a)
	local target = t.target
	if not (target and table.find(opps, target)) then
		target = controlled(w, opps)
		if not target then
			for _, o in opps do
				if hypot(o.x - b.x, o.y - b.y) < 70 then
					target = o
				end
			end
		end
	end
	local within = hypot(b.x - a.x, b.y - a.y) <= a.radius + b.radius + 95
		or (target ~= nil and hypot(target.x - a.x, target.y - a.y) <= a.radius + target.radius + 88)
	if not within then
		say(w, a, "O rival escapou para fora da área do bote")
		return
	end
	if target then
		target.tackleStaggerTimer = 0.72
		target.vx = -t.dirX * 1.9 + (if target.x > a.x then 0.9 else -0.9)
		target.vy = -t.dirY * 1.9 + (math.random() - 0.5) * 0.6
	end
	if w.training then
		w.dummyHasBall = false
	end
	b.passTarget, b.passSource, b.passExpiry = nil, nil, 0
	b.curveTimer = 0
	b.powerShotTimer = 0
	b.dribbleLockOwner = a
	b.dribbleLockTimer = 0.45
	local bx, by = clampPitch(a.x + t.dirX * (a.radius + b.radius + 5), a.y + t.dirY * (a.radius + b.radius + 5), b.radius)
	b.x, b.y = bx, by
	-- a bola fica no pé de quem deu o bote (antes ela seguia para o pé do adversário)
	b.vx, b.vy = t.dirX * 0.6, t.dirY * 0.6
	a.ignoreBallCollisionFrames = 3
	a.vx, a.vy = t.dirX * 1.2, t.dirY * 1.2
	spark(b.x, b.y, "#e9d5ff", 14, 1.35)
	spark(b.x, b.y, "#a855f7", 10, 1.4)
	say(w, a, "Bote da Serpente! Bola desarmada!")
end

local function updateSnakes(w: World, dt: number)
	local b = w.ball
	for i = #w.snakes, 1, -1 do
		local t = w.snakes[i]
		local a = t.owner
		t.timer = math.max(0, t.timer - dt)
		if t.phase == "lunge" then
			local progress = 1 - t.timer / t.phaseDuration
			if t.timer > 0 and not t.disarmed then
				a.vx = t.dirX * (9.4 - progress * 3.8)
				a.vy = t.dirY * (9.4 - progress * 3.8)
			end
			if math.random() < 0.7 then
				spark(a.x - t.dirX * 12, a.y - t.dirY * 12, "#a855f7", 1, 0.6)
			end
			local near = hypot(b.x - a.x, b.y - a.y) <= a.radius + b.radius + 36
			if not t.disarmed and (near or progress >= 0.55) then
				resolveDisarm(w, t)
			end
			if t.timer <= 0 then
				if not t.disarmed then
					resolveDisarm(w, t)
				end
				t.phase = "strike"
				t.timer = 0.16
				t.phaseDuration = 0.16
			end
		elseif t.phase == "strike" then
			if t.timer <= 0 then
				t.phase = "fade"
				t.timer = 0.24
				t.phaseDuration = 0.24
			end
		elseif t.timer <= 0 then
			table.remove(w.snakes, i)
		end
	end
end

---------------------------------------------------------------------------
-- WEB (webTrap.js)
---------------------------------------------------------------------------

local function interruptForWeb(w: World, target: PPlayer): boolean
	local interrupted = false
	for _, k in { "dashTimer", "snakeLungeTimer", "twoOneRunTimer", "ghostCutTimer", "phantomDribbleTimer" } do
		if (target :: any)[k] > 0 then
			(target :: any)[k] = 0
			interrupted = true
		end
	end
	if target.nextKickPower > 1 or target.nextKickReach > 1 then
		target.nextKickPower, target.nextKickReach = 1, 1
		interrupted = true
	end
	if target.powerEffect then
		local id = target.powerEffect :: string
		if id == "curve" or id == "eagle" or id == "sniper" or id == "vision" then
			target.powerCooldown = math.max(target.powerCooldown, CD[id] or 12)
		end
		target.powerEffect = nil
		target.powerEffectTimer = 0
		interrupted = true
	end
	for i = #w.snakes, 1, -1 do
		if w.snakes[i].owner == target then
			table.remove(w.snakes, i)
			interrupted = true
		end
	end
	local two = w.twoOne
	if two and two.owner == target then
		w.twoOne = nil
		interrupted = true
	end
	if w.ball.dribbleLockOwner == target then
		w.ball.dribbleLockTimer = 0
		w.ball.dribbleLockOwner = nil
	end
	target.vx, target.vy = 0, 0
	return interrupted
end

local function spawnWeb(w: World, a: PPlayer)
	local home = isHome(w, a)
	local len = hypot(a.facingX, a.facingY)
	if len == 0 then
		len = 1
	end
	local fx, fy = a.facingX / len, a.facingY / len
	local margin = WEB_TRAP_RADIUS * 0.65
	local half = math.max(12, margin * 0.55)
	local minX = if home then P.left + margin else P.centerX + half
	local maxX = if home then P.centerX - half else P.right - margin
	local x = math.clamp(a.x + fx * 18, minX, maxX)
	local y = math.clamp(a.y + fy * 18, P.top + margin, P.bottom - margin)
	for i = #w.webTraps, 1, -1 do
		if w.webTraps[i].owner == a and not w.webTraps[i].triggered then
			table.remove(w.webTraps, i)
		end
	end
	table.insert(w.webTraps, {
		owner = a,
		isHome = home,
		x = x,
		y = y,
		radius = WEB_TRAP_RADIUS,
		timer = WEB_TRAP_DURATION,
		openElapsed = 0,
		triggered = false,
		snareTarget = nil,
		snareTimer = 0,
		rotation = math.atan2(fy, fx),
	})
	spark(x, y, "#e0f2fe", 7, 0.95)
	spark(x, y, "#a855f7", 7, 0.95)
	sound("web")
end

local function updateWebs(w: World, dt: number)
	for i = #w.webTraps, 1, -1 do
		local trap = w.webTraps[i]
		trap.openElapsed += dt
		if not trap.triggered then
			trap.timer -= dt
			if trap.timer <= 0 then
				table.remove(w.webTraps, i)
				continue
			end
			if trap.openElapsed >= 0.06 then
				for _, opp in opponentsOf(w, trap.owner) do
					if hypot(opp.x - trap.x, opp.y - trap.y) <= trap.radius + opp.radius * 0.42 then
						trap.triggered = true
						trap.snareTarget = opp
						trap.snareTimer = WEB_SNARE_DURATION
						opp.webSnareTimer = WEB_SNARE_DURATION
						local interrupted = interruptForWeb(w, opp)
						opp.x = trap.x * 0.25 + opp.x * 0.75
						opp.y = trap.y * 0.25 + opp.y * 0.75
						spark(opp.x, opp.y, "#ffffff", 7, 1.15)
						spark(opp.x, opp.y, "#38bdf8", 7, 1.15)
						spark(opp.x, opp.y, "#c084fc", 6, 1.15)
						sound("web")
						w.notify(trap.owner, if interrupted then "WEB! Habilidade adversária interrompida!" else "WEB! Adversário preso na teia!")
						break
					end
				end
			end
		else
			trap.snareTimer -= dt
			local t = trap.snareTarget
			if t then
				t.vx *= 0.2
				t.vy *= 0.2
				trap.x, trap.y = t.x, t.y
			end
			if trap.snareTimer <= 0 then
				table.remove(w.webTraps, i)
			end
		end
	end
end

---------------------------------------------------------------------------
-- Toque e Passa (twoOne.js)
---------------------------------------------------------------------------

local function moveVector(w: World, a: PPlayer): (number, number)
	local dx, dy = 0, 0
	local inp = inputOf(w, a)
	if inp then
		dx, dy = inp.moveX, inp.moveY
	end
	if dx == 0 and dy == 0 then
		local s = hypot(a.vx, a.vy)
		if s > 0.45 then
			dx, dy = a.vx / s, a.vy / s
		elseif math.abs(a.facingX) > 0.05 or math.abs(a.facingY) > 0.05 then
			dx, dy = a.facingX, a.facingY
		else
			dx, dy = 1, 0
		end
	end
	local l = hypot(dx, dy)
	if l == 0 then
		l = 1
	end
	return dx / l, dy / l
end

local function passPathBlocked(w: World, from: PPlayer, toX: number, toY: number): boolean
	local b = w.ball
	for _, o in opponentsOf(w, from) do
		if psd(o.x, o.y, from.x, from.y, toX, toY) < o.radius + b.radius + 8 then
			return true
		end
	end
	for _, post in Physics.Posts do
		if psd(post.x, post.y, from.x, from.y, toX, toY) < post.radius + b.radius + 4 then
			return true
		end
	end
	return false
end

local function wallAnchor(w: World, a: PPlayer)
	local b = w.ball
	local attackDir = if isHome(w, a) then 1 else -1
	local mvx, mvy = moveVector(w, a)
	local margin = b.radius + 1.5
	local maxWallDist = 170
	local forward = math.clamp(82 + math.abs(mvx) * 44, 76, 130)
	local cands = {}
	local bankX = math.clamp(a.x + attackDir * forward, P.left + 44, P.right - 44)
	table.insert(cands, { side = "top", x = bankX, y = P.top + margin, wallDist = math.max(0, a.y - P.top) })
	table.insert(cands, { side = "bottom", x = bankX, y = P.bottom - margin, wallDist = math.max(0, P.bottom - a.y) })
	local topEndMaxY = G.topY - b.radius - 12
	local bottomEndMinY = G.bottomY + b.radius + 12
	local shiftY = if math.abs(mvy) > 0.2 then math.sign(mvy) * 58 else 0
	if topEndMaxY > P.top + 32 then
		local ey = math.clamp(a.y + shiftY, P.top + 30, topEndMaxY)
		table.insert(cands, { side = "right", x = P.right - margin, y = ey, wallDist = if a.y <= topEndMaxY then math.max(0, P.right - a.x) else hypot(P.right - a.x, ey - a.y) })
		table.insert(cands, { side = "left", x = P.left + margin, y = ey, wallDist = if a.y <= topEndMaxY then math.max(0, a.x - P.left) else hypot(a.x - P.left, ey - a.y) })
	end
	if bottomEndMinY < P.bottom - 32 then
		local ey = math.clamp(a.y + shiftY, bottomEndMinY, P.bottom - 30)
		table.insert(cands, { side = "right", x = P.right - margin, y = ey, wallDist = if a.y >= bottomEndMinY then math.max(0, P.right - a.x) else hypot(P.right - a.x, ey - a.y) })
		table.insert(cands, { side = "left", x = P.left + margin, y = ey, wallDist = if a.y >= bottomEndMinY then math.max(0, a.x - P.left) else hypot(a.x - P.left, ey - a.y) })
	end
	local best, bestScore = nil, math.huge
	for _, c in cands do
		if c.wallDist <= maxWallDist then
			local travel = hypot(c.x - a.x, c.y - a.y)
			if travel >= a.radius + b.radius + 26 and travel <= maxWallDist + 135 and not passPathBlocked(w, a, c.x, c.y) then
				local dx, dy = (c.x - a.x) / travel, (c.y - a.y) / travel
				local align = dx * mvx + dy * mvy
				local score = c.wallDist - align * 45 - (c.x - a.x) * attackDir * 0.25
				if score < bestScore then
					best, bestScore = c, score
				end
			end
		end
	end
	return best
end

local function leadPoint(w: World, a: PPlayer, passSpeed: number): (number, number)
	local b = w.ball
	local mvx, mvy = moveVector(w, a)
	local actorSpeed = math.max(4.6, hypot(a.vx, a.vy), C.playerMaxSpeed * 1.18)
	local dist = hypot(a.x - b.x, a.y - b.y)
	local frames = math.clamp(dist / math.max(4.8, passSpeed), 4, 24)
	local lead = math.min(142, actorSpeed * frames * 0.64 + 20)
	return math.clamp(a.x + mvx * lead, P.left + a.radius + 14, P.right - a.radius - 14), math.clamp(a.y + mvy * lead, P.top + a.radius + 14, P.bottom - a.radius - 14)
end

local function bestTwoOneMate(w: World, a: PPlayer): PPlayer?
	local best, bestScore = nil, math.huge
	for _, m in teammatesOf(w, a) do
		local d = hypot(m.x - a.x, m.y - a.y)
		if d >= 52 and d <= 420 and not passPathBlocked(w, a, m.x, m.y) then
			local fwd = if (m.x - a.x) * (if isHome(w, a) then 1 else -1) > 0 then -25 else 0
			if d + fwd < bestScore then
				best, bestScore = m, d + fwd
			end
		end
	end
	return best
end

function Powers.skipTwoOneCollision(w: World, a: PPlayer): boolean
	local t = w.twoOne
	if not t then
		return false
	end
	if t.phase == "outbound" and t.mode == "teammate" and a == t.target then
		return true
	end
	if t.phase == "return" and a == t.owner then
		return hypot(w.ball.x - a.x, w.ball.y - a.y) <= a.radius + w.ball.radius + 18
	end
	return false
end

local function startTwoOne(w: World, a: PPlayer): boolean
	local b = w.ball
	if inputOf(w, a) == nil then
		return false
	end
	if not Physics.isBallControlledBy(a, b) then
		say(w, a, "Domine a bola no pé para usar Toque e Passa")
		return false
	end
	local mvx, mvy = moveVector(w, a)
	local mate = bestTwoOneMate(w, a)
	local mode, side, relayX, relayY = "wall", nil :: string?, a.x, a.y
	if mate then
		mode, relayX, relayY = "teammate", mate.x, mate.y
	else
		local anchor = wallAnchor(w, a)
		if not anchor then
			say(w, a, "Aproxime-se da parede (ou de um aliado) para tabelar")
			return false
		end
		side, relayX, relayY = anchor.side, anchor.x, anchor.y
	end
	b.vx, b.vy = 0, 0
	b.curveTimer = 0
	b.powerShotTimer = 0
	b.sniperShotTimer = 0
	b.dribbleLockTimer = 0
	b.dribbleLockOwner = nil
	if w.training then
		w.dummyHasBall = false
	end
	local aimDx, aimDy = relayX - a.x, relayY - a.y
	local aimD = hypot(aimDx, aimDy)
	if aimD == 0 then
		aimD = 1
	end
	if hypot(b.x - a.x, b.y - a.y) > a.radius + b.radius + 4 then
		local off = a.radius + b.radius + 2.5
		b.x = math.clamp(a.x + aimDx / aimD * off, P.left + b.radius + 2, P.right - b.radius - 2)
		b.y = math.clamp(a.y + aimDy / aimD * off, P.top + b.radius + 2, P.bottom - b.radius - 2)
	end
	local dx, dy = relayX - b.x, relayY - b.y
	local pd = hypot(dx, dy)
	if pd == 0 then
		pd = 1
	end
	local speed = if mode == "teammate" then math.clamp(8.8 + pd * 0.014, 10.2, 12.6) else math.clamp(9.6 + pd * 0.014, 10.8, 12.8)
	b.vx, b.vy = dx / pd * speed, dy / pd * speed
	b.passSource = a
	b.passTarget = mate
	b.passExpiry = 2.0
	a.facingX, a.facingY = mvx, mvy
	a.vx = a.vx * 0.3 + mvx * 5.8
	a.vy = a.vy * 0.3 + mvy * 5.8
	a.ignoreBallCollisionFrames = 10
	a.kickCooldownTimer = 0.14
	a.powerCooldown = CD.twoOne
	a.powerEffect = "twoOne"
	a.powerEffectTimer = 0.95
	a.twoOneRunTimer = 0.95
	w.twoOne = {
		mode = mode,
		wallSide = side,
		phase = "outbound",
		owner = a,
		target = mate,
		relayX = relayX,
		relayY = relayY,
		pivotX = relayX,
		pivotY = relayY,
		timer = 2.35,
		outboundTimer = 0,
		returnAssistTimer = 0,
	}
	sound("pass")
	spark(b.x, b.y, "#38bdf8", 12, 1.0)
	say(w, a, if mode == "teammate" then "Toque e Passa! Corra para receber de primeira!" else "Tabela na Parede! Corra para receber!")
	return true
end

local function finishTwoOne(w: World, success: boolean, message: string?)
	local t = w.twoOne
	if not t then
		return
	end
	w.twoOne = nil
	local a = t.owner
	if a.powerEffect == "twoOne" then
		a.powerEffect = nil
		a.powerEffectTimer = 0
	end
	if not success then
		a.twoOneRunTimer = math.min(a.twoOneRunTimer, 0.2)
	end
	if message then
		say(w, a, message)
	end
end

local function returnPass(w: World, t: TwoOne)
	local b, a = w.ball, t.owner
	local ox = if t.mode == "teammate" and t.target then t.target.x else t.relayX
	local oy = if t.mode == "teammate" and t.target then t.target.y else t.relayY
	local tx, ty = leadPoint(w, a, 10.8)
	local dx, dy = tx - ox, ty - oy
	local d = hypot(dx, dy)
	if d == 0 then
		d = 1
	end
	local ux, uy = dx / d, dy / d
	if t.mode == "wall" then
		b.x = math.clamp(ox, P.left + b.radius + 2, P.right - b.radius - 2)
		b.y = math.clamp(oy, P.top + b.radius + 2, P.bottom - b.radius - 2)
	elseif t.target then
		local off = t.target.radius + b.radius + 2
		b.x = math.clamp(ox + ux * off, P.left + b.radius + 2, P.right - b.radius - 2)
		b.y = math.clamp(oy + uy * off, P.top + b.radius + 2, P.bottom - b.radius - 2)
	end
	b.vx, b.vy = ux * 10.8, uy * 10.8
	b.passSource = t.target or a
	b.passTarget = a
	b.passExpiry = 1.6
	b.dribbleLockTimer = 0
	b.dribbleLockOwner = nil
	if t.target then
		t.target.facingX, t.target.facingY = ux, uy
		t.target.ignoreBallCollisionFrames = 10
		t.target.kickRingTimer = 0.16
	end
	t.phase = "return"
	t.relayX, t.relayY = ox, oy
	t.returnAssistTimer = 1.25
	t.timer = math.max(t.timer, 1.45)
	sound("pass")
	spark(ox, oy, "#67e8f9", 14, 1.15)
end

-- updateTwoOneTeammateBehavior(): o companheiro vai ao ponto da tabela
function Powers.mateBehavior(w: World): PPlayer?
	local t = w.twoOne
	if not t or t.mode ~= "teammate" or not t.target then
		return nil
	end
	local m, b = t.target :: PPlayer, w.ball
	if t.phase == "outbound" then
		local dx, dy = t.pivotX - m.x, t.pivotY - m.y
		local d = hypot(dx, dy)
		if d > 6 then
			m.vx = m.vx * 0.72 + dx / d * 0.55
			m.vy = m.vy * 0.72 + dy / d * 0.55
		else
			m.vx *= 0.65
			m.vy *= 0.65
		end
		local fx, fy = b.x - m.x, b.y - m.y
		local fl = hypot(fx, fy)
		if fl == 0 then
			fl = 1
		end
		m.facingX, m.facingY = fx / fl, fy / fl
	else
		m.vx *= 0.85
		m.vy *= 0.85
	end
	return m
end

local function updateTwoOne(w: World, dt: number)
	local t = w.twoOne
	if not t then
		return
	end
	local a, b = t.owner, w.ball
	t.timer -= dt
	if not w.training then
		for _, o in opponentsOf(w, a) do
			if hypot(b.x - o.x, b.y - o.y) <= o.radius + b.radius + 4 and a.ignoreBallCollisionFrames <= 0 then
				finishTwoOne(w, false, "Adversário interceptou a tabela!")
				return
			end
		end
	end
	if t.phase == "outbound" then
		t.outboundTimer += dt
		if t.mode == "teammate" and t.target then
			local m = t.target :: PPlayer
			t.relayX, t.relayY = m.x, m.y
			local dx, dy = m.x - b.x, m.y - b.y
			local d = hypot(dx, dy)
			if d <= m.radius + b.radius + 16 then
				returnPass(w, t)
				return
			end
			if d > 1 then
				local speed = math.max(9.0, hypot(b.vx, b.vy))
				b.vx = b.vx * 0.85 + dx / d * speed * 0.15
				b.vy = b.vy * 0.85 + dy / d * speed * 0.15
			end
		else
			local dx, dy = t.relayX - b.x, t.relayY - b.y
			local d = hypot(dx, dy)
			local wm = b.radius + 3.5
			local touched = (t.wallSide == "top" and b.y <= P.top + wm)
				or (t.wallSide == "bottom" and b.y >= P.bottom - wm)
				or (t.wallSide == "right" and b.x >= P.right - wm)
				or (t.wallSide == "left" and b.x <= P.left + wm)
			if d <= 20 or (t.outboundTimer > 0.04 and touched) then
				returnPass(w, t)
				return
			end
			if t.outboundTimer >= 1.05 then
				finishTwoOne(w, false)
				return
			end
			if d > 1 then
				local speed = math.max(9.8, hypot(b.vx, b.vy))
				b.vx, b.vy = dx / d * speed, dy / d * speed
			end
		end
	elseif t.phase == "return" then
		if t.returnAssistTimer > 0 then
			t.returnAssistTimer = math.max(0, t.returnAssistTimer - dt)
			local speed = hypot(b.vx, b.vy)
			if speed > 2.0 then
				local tx, ty = leadPoint(w, a, speed)
				local dx, dy = tx - b.x, ty - b.y
				local angle = math.atan2(b.vx * dy - b.vy * dx, b.vx * dx + b.vy * dy)
				local turn = math.sign(angle) * math.min(math.abs(angle), 0.065)
				local cos, sin = math.cos(turn), math.sin(turn)
				local vx, vy = b.vx, b.vy
				b.vx, b.vy = vx * cos - vy * sin, vx * sin + vy * cos
			end
		end
		if hypot(b.x - a.x, b.y - a.y) <= a.radius + b.radius + 14 and a.ignoreBallCollisionFrames <= 0 then
			local mvx, mvy = moveVector(w, a)
			local settle = a.radius + b.radius + 3.5
			b.x = math.clamp(a.x + mvx * settle, P.left + b.radius + 2, P.right - b.radius - 2)
			b.y = math.clamp(a.y + mvy * settle, P.top + b.radius + 2, P.bottom - b.radius - 2)
			b.vx = a.vx * 0.78 + mvx * 1.35
			b.vy = a.vy * 0.78 + mvy * 1.35
			b.dribbleLockTimer = 0.24
			b.dribbleLockOwner = a
			a.twoOneRunTimer = math.max(a.twoOneRunTimer, 0.26)
			spark(b.x, b.y, "#22d3ee", 15, 1.1)
			finishTwoOne(w, true, "Tabela concluída no pé!")
			return
		end
	end
	if t.timer <= 0 then
		finishTwoOne(w, false)
	end
end

function Powers.twoOneActive(w: World, a: PPlayer): boolean
	return w.twoOne ~= nil and (w.twoOne :: TwoOne).owner == a
end

---------------------------------------------------------------------------
-- Visão de Campo (passe longo curvo e teleguiado)
---------------------------------------------------------------------------

-- getVisionPassControlPoint()
function Powers.visionControl(w: World, fx: number, fy: number, tx: number, ty: number, a: PPlayer): (number, number)
	local dx, dy = tx - fx, ty - fy
	local length = hypot(dx, dy)
	if length == 0 then
		length = 1
	end
	local bend = math.clamp(length * 0.17, 42, 128)
	local midX, midY = (fx + tx) * 0.5, (fy + ty) * 0.5
	local nx, ny = -dy / length, dx / length
	local opps = opponentsOf(w, a)
	local function point(side: number): (number, number)
		return math.clamp(midX + nx * bend * side, P.left + 32, P.right - 32), math.clamp(midY + ny * bend * side, P.top + 32, P.bottom - 32)
	end
	local function score(side: number): number
		local cx, cy = point(side)
		local clearance = math.huge
		for i = 1, 9 do
			local t = i / 10
			local u = 1 - t
			local x = u * u * fx + 2 * u * t * cx + t * t * tx
			local y = u * u * fy + 2 * u * t * cy + t * t * ty
			for _, o in opps do
				clearance = math.min(clearance, hypot(x - o.x, y - o.y) - o.radius)
			end
			for _, post in Physics.Posts do
				clearance = math.min(clearance, hypot(x - post.x, y - post.y) - post.radius - 8)
			end
		end
		return clearance
	end
	return point(if score(1) >= score(-1) then 1 else -1)
end

local function launchVisionLongPass(w: World, a: PPlayer, target: PPlayer): boolean
	local b = w.ball
	if a.visionPassesLeft <= 0 then
		say(w, a, "Passes teleguiados esgotados nesta ativação!")
		return false
	end
	if not Physics.tryKick(a, b, 0, 0, { isPass = true, target = target }) then
		return false
	end
	a.visionPassesLeft -= 1
	if a.visionPassesLeft == 1 then
		say(w, a, "1 passe teleguiado restante")
	elseif a.visionPassesLeft == 0 then
		say(w, a, "Passes teleguiados esgotados!")
	end
	local cx, cy = Powers.visionControl(w, b.x, b.y, target.x, target.y, a)
	-- comprimento aproximado da curva para calcular a duração do voo
	local length, px, py = 0, b.x, b.y
	for i = 1, 32 do
		local t = i / 32
		local u = 1 - t
		local x = u * u * b.x + 2 * u * t * cx + t * t * target.x
		local y = u * u * b.y + 2 * u * t * cy + t * t * target.y
		length += hypot(x - px, y - py)
		px, py = x, y
	end
	local duration = math.clamp(length / (7.2 * 60), 0.45, 3.0)
	b.visionFlight = { startX = b.x, startY = b.y, cx = cx, cy = cy, elapsed = 0, duration = duration, completed = false }
	b.passExpiry = duration + 0.8
	return true
end

local function updateVisionFlight(w: World, dt: number)
	local b = w.ball
	local f, target = b.visionFlight, b.passTarget
	if not f or f.completed or not target then
		return
	end
	local nextElapsed = math.min(f.duration, f.elapsed + dt)
	local t = nextElapsed / f.duration
	local u = 1 - t
	local nx = u * u * f.startX + 2 * u * t * f.cx + t * t * target.x
	local ny = u * u * f.startY + 2 * u * t * f.cy + t * t * target.y
	local settle = math.clamp((t - 0.86) / 0.14, 0, 1)
	b.vx = ((nx - b.x) * (1 - settle) + target.vx * settle) / C.dampingBall
	b.vy = ((ny - b.y) * (1 - settle) + target.vy * settle) / C.dampingBall
	f.elapsed = nextElapsed
	if f.elapsed >= f.duration then
		f.completed = true
	end
end

-- updateTwoVtwoPassProgress() no treino: encerra o voo teleguiado ao chegar
local function updatePassProgress(w: World, dt: number)
	local b = w.ball
	if b.passExpiry > 0 then
		b.passExpiry = math.max(0, b.passExpiry - dt)
	end
	if b.visionFlight then
		local target = b.passTarget
		local intercepted = controlled(w, if b.passSource then opponentsOf(w, b.passSource :: PPlayer) else w.away) ~= nil
		if (target and Physics.isBallReceivedBy(target, b)) or intercepted or b.passExpiry <= 0 then
			b.visionFlight = nil
			b.passTarget = nil
			b.passSource = nil
			b.passExpiry = 0
		end
	end
end

local function stopFlightOnInterception(w: World)
	local b = w.ball
	local f = b.visionFlight
	if not f or f.completed then
		return
	end
	for _, o in (if b.passSource then opponentsOf(w, b.passSource :: PPlayer) else w.away) do
		if hypot(b.x - o.x, b.y - o.y) <= o.radius + b.radius + 1 then
			f.completed = true
		end
	end
end

-- Passe (F): com a Visão ativa vira o passe longo teleguiado
function Powers.pass(w: World, a: PPlayer, moveX: number, moveY: number)
	local b = w.ball
	if a.powerEffect == "vision" and a.powerEffectTimer > 0 then
		local mates = teammatesOf(w, a)
		local target = mates[1]
		if not target then
			say(w, a, "Nenhum aliado disponível para o passe da Visão")
		elseif not Physics.isBallControlledBy(a, b) then
			say(w, a, "Domine a bola para preparar o passe da Visão")
		elseif not launchVisionLongPass(w, a, target) then
			say(w, a, if a.kickCooldownTimer > 0 then "Aguarde para passar" else "Não foi possível alcançar a bola")
		end
		return
	end
	local mates = teammatesOf(w, a)
	local mate, md = nil, math.huge
	for _, m in mates do
		local d = hypot(m.x - a.x, m.y - a.y)
		if d < md then
			mate, md = m, d
		end
	end
	if not mate or md > 360 then
		say(w, a, "Nenhum aliado próximo para receber o passe")
		return
	end
	for _, post in Physics.Posts do
		if psd(post.x, post.y, b.x, b.y, mate.x, mate.y) < post.radius + b.radius + 5 then
			say(w, a, "Linha de passe bloqueada")
			return
		end
	end
	if not Physics.tryKick(a, b, moveX, moveY, { isPass = true, target = mate, curveLauncher = function(p, isPass, t)
		return Powers.launchCurveShot(w, p, isPass, t)
	end }) then
		say(w, a, if a.kickCooldownTimer > 0 then "Aguarde para passar" else "Chegue perto da bola para passar")
	end
end

function Powers.kick(w: World, a: PPlayer, moveX: number, moveY: number): boolean
	return Physics.tryKick(a, w.ball, moveX, moveY, { curveLauncher = function(p, isPass, t)
		return Powers.launchCurveShot(w, p, isPass, t)
	end })
end

---------------------------------------------------------------------------
-- applyPower()
---------------------------------------------------------------------------

local FEEDBACK = {
	cannon = "Chute de Pistola armado · finalize!",
	sprint = "Speedster · Arranque feral!",
	curve = "Curva Impossível! Mire e aperte Chute (ou Clique)",
	control = "Domínio Perfeito! Bola dominada no pé",
	eagle = "Salto de Águia armado (6s)",
	sniper = "Instinto de Artilheiro armado (6s)",
	shadow = "WEB armada no campo! (4,5s)",
	ego = "Despertar do Ego ativo (5s)",
} :: { [string]: string }

local applyInner: (World, string, PPlayer) -> boolean

---------------------------------------------------------------------------
-- Camaleão: copia a última habilidade usada por um adversário e deixa usar uma vez
---------------------------------------------------------------------------
local COPYABLE = { "cannon", "sprint", "phantom", "vision", "curve", "twoOne", "snakeTackle", "control", "eagle", "sniper", "shadow", "ego" }
local COPY_WINDOW = 25 -- segundos em que a habilidade do adversário ainda pode ser copiada
local COPY_HOLD = 10 -- segundos para usar a cópia

local function applyCopy(w: World, a: PPlayer): boolean
	if a.copiedPower and a.copyTimer > 0 then
		local cid = a.copiedPower :: string
		if applyInner(w, cid, a) then
			w.lastUsed[a] = { id = cid, t = w.time }
			a.copiedPower = nil
			a.copyTimer = 0
			a.powerCooldown = math.max(a.powerCooldown, CD.copy)
			a.copyTintTimer = 1.2
			return true
		end
		return false
	end
	if a.powerCooldown > 0 or a.powerEffectTimer > 0 or a.powerEffect ~= nil or a.nextKickPower ~= 1 or a.nextKickReach ~= 1 then
		return false
	end
	local best: string? = nil
	local bestT = -math.huge
	local src: PPlayer? = nil
	for _, o in opponentsOf(w, a) do
		local u = w.lastUsed[o]
		if u and w.time - u.t <= COPY_WINDOW and u.t > bestT then
			best, bestT, src = u.id, u.t, o
		end
	end
	if not best and w.training then
		-- no treino o adversário não usa poderes: o Camaleão copia um de demonstração
		best = COPYABLE[math.random(#COPYABLE)]
		src = w.away[1]
	end
	if not best or not src then
		say(w, a, "Nenhuma habilidade do adversário para copiar ainda")
		return false
	end
	a.copiedPower = best
	a.copyTimer = COPY_HOLD
	Physics.emit("chameleon", { x = a.x, y = a.y, tx = (src :: PPlayer).x, ty = (src :: PPlayer).y })
	sound("copy")
	spark(a.x, a.y, "#a855f7", 14, 1.2)
	say(w, a, "Camaleão copiou " .. Powers.Names[best :: string] .. "! Aperte de novo para usar (10s)")
	return true
end

function Powers.apply(w: World, id: string, a: PPlayer): boolean
	if id == "copy" then
		if a.webSnareTimer > 0 then
			say(w, a, "Preso na teia WEB! Aguarde liberar")
			return false
		end
		return applyCopy(w, a)
	end
	local ok = applyInner(w, id, a)
	if ok then
		w.lastUsed[a] = { id = id, t = w.time }
	end
	return ok
end

applyInner = function(w: World, id: string, a: PPlayer): boolean
	local b = w.ball
	if a.webSnareTimer > 0 then
		say(w, a, "Preso na teia WEB! Aguarde liberar")
		return false
	end
	if Powers.Names[id] == nil or a.powerCooldown > 0 or a.powerEffectTimer > 0 or a.powerEffect ~= nil or a.nextKickPower ~= 1 or a.nextKickReach ~= 1 then
		return false
	end
	if w.twoOne then
		return false
	end
	for _, t in w.snakes do
		if t.owner == a then
			return false
		end
	end

	if id == "snakeTackle" then
		return startSnake(w, a)
	end
	if id == "twoOne" then
		return startTwoOne(w, a)
	end
	local d = hypot(b.x - a.x, b.y - a.y)
	local nearBallControl = d <= a.radius + b.radius + 62
	local nearBallCurve = d <= a.radius + b.radius + 54
	local controls = Physics.isBallControlledBy(a, b)

	if id == "curve" and not controls and not nearBallCurve then
		say(w, a, "Chegue perto ou domine a bola para mirar a Curva Impossível")
		return false
	end
	if id == "control" and not nearBallControl then
		say(w, a, "Aproxime-se da bola para amortecer e dominar")
		return false
	end
	if id == "phantom" and not controls then
		say(w, a, "Domine a bola para acionar o Drible da Abelha")
		return false
	end
	if id == "shadow" then
		if controls or b.dribbleLockOwner == a then
			say(w, a, "WEB é uma skill defensiva: só pode ser usada sem a bola!")
			return false
		end
		local inOwnHalf = if isHome(w, a) then a.x <= P.centerX else a.x >= P.centerX
		if not inOwnHalf then
			say(w, a, "WEB só pode ser ativada no seu campo de defesa!")
			return false
		end
	end

	if id == "cannon" then
		a.nextKickPower = 1.65
	elseif id == "curve" then
		a.powerEffect = "curve"
		a.powerEffectTimer = 6.0
		b.vx *= 0.25
		b.vy *= 0.25
		b.dribbleLockTimer = 0
		b.dribbleLockOwner = nil
		if w.training and a == w.human then
			w.dummyHasBall = false
		end
		spark(b.x, b.y, "#38bdf8", 12, 0.9)
	elseif id == "control" then
		local moving = math.abs(a.vx) > 0.25 or math.abs(a.vy) > 0.25
		local dirX = if moving then a.vx else (if b.x - a.x ~= 0 then b.x - a.x else a.facingX)
		local dirY = if moving then a.vy else (if b.y - a.y ~= 0 then b.y - a.y else a.facingY)
		local l = hypot(dirX, dirY)
		if l == 0 then
			l = 1
		end
		local snap = a.radius + b.radius + 2.2
		b.x = math.clamp(a.x + dirX / l * snap, P.left + b.radius + 2, P.right - b.radius - 2)
		b.y = math.clamp(a.y + dirY / l * snap, P.top + b.radius + 2, P.bottom - b.radius - 2)
		b.vx, b.vy = a.vx * 0.45, a.vy * 0.45
		b.curveTimer = 0
		b.powerShotTimer = 0
		b.sniperShotTimer = 0
		b.dribbleLockTimer = 0
		b.dribbleLockOwner = nil
		a.ignoreBallCollisionFrames = 0
		if w.training and a == w.human then
			w.dummyHasBall = false
		end
		a.controlPulseTimer = 0.45
		spark(b.x, b.y, "#34d399", 12, 0.9)
	elseif id == "eagle" then
		a.nextKickReach = 2.6
		a.powerEffect = "eagle"
		a.powerEffectTimer = 6
		spark(a.x, a.y, "#38bdf8", 10, 1.0)
	elseif id == "phantom" then
		local stats = phantomStats(a)
		local opps = opponentsOf(w, a)
		local defender, dd = nil, math.huge
		for _, o in opps do
			local dist = hypot(o.x - a.x, o.y - a.y)
			if dist < dd then
				defender, dd = o, dist
			end
		end
		a.powerEffect = "phantom"
		a.powerEffectTimer = stats.duration
		a.phantomDribbleTimer = stats.duration
		a.ghostDodgeUsed = false
		a.ghostDodgeSuccess = true
		b.beeAuraTimer = 1.35
		if defender and dd < 135 then
			local ddx, ddy = defender.x - a.x, defender.y - a.y
			local dl = hypot(ddx, ddy)
			if dl == 0 then
				dl = 1
			end
			local dnx, dny = ddx / dl, ddy / dl
			-- a bola cai bem atrás do marcador, longe do alcance dele
			local land = defender.radius + b.radius + 46
			local landX = math.clamp(defender.x + dnx * land, P.left + 22, P.right - 22)
			local landY = math.clamp(defender.y + dny * land, P.top + 22, P.bottom - 22)
			b.elevation = 0
			b.sombreroTimer = 0.72
			b.sombreroDuration = 0.72
			b.sombreroDefender = defender
			b.dribbleLockTimer = 0.72
			b.dribbleLockOwner = a
			b.vx = (landX - b.x) / (0.72 * 60) * 1.06
			b.vy = (landY - b.y) / (0.72 * 60) * 1.06
			if w.training then
				w.dummyHasBall = false
			end
			local sideX, sideY = -dny, dnx
			local sideSign = if a.y < defender.y then -1 else 1
			a.vx = dnx * 6.2 + sideX * sideSign * 4.6
			a.vy = dny * 6.2 + sideY * sideSign * 4.6
			-- o jogador contorna o marcador pelo lado e chega aonde a bola cai (chapéu de verdade)
			w.sombrero = { owner = a, sx = a.x, sy = a.y, landX = landX, landY = landY, sideX = sideX * sideSign, sideY = sideY * sideSign }
			a.ghostCutTimer = 0.9
			a.powerEffectTimer = 0.95
			a.phantomDribbleTimer = 0.95
			-- balanceamento: ninguém escapa do roteiro do chapéu
			a.lockTimer = 0.8 -- quem dá o chapéu segue o arco sem controle
			defender.lockTimer = 0.85 -- o marcador fica parado e não antecipa
			defender.tackleStaggerTimer = math.max(defender.tackleStaggerTimer, 0.85)
			defender.vx, defender.vy = 0, 0
			spark(b.x, b.y, "#facc15", 18, 1.25)
			say(w, a, "Drible da Abelha · Chapeuzinho acrobático!")
		else
			local cx, cy = choosePhantomCut(w, a)
			a.phantomDirectionX, a.phantomDirectionY = cx, cy
			a.vx += cx * stats.cutForce * 1.15
			a.vy += cy * stats.cutForce * 1.15
			b.vx += cx * stats.cutForce * 0.85
			b.vy += cy * stats.cutForce * 0.85
			spark(b.x, b.y, "#fde047", 12, 1.0)
			say(w, a, "Drible da Abelha · Dança do Monstro!")
		end
	elseif id == "sprint" then
		local dx, dy = a.facingX, a.facingY
		local l = hypot(dx, dy)
		if l == 0 then
			l = 1
		end
		a.vx, a.vy = dx / l * 9.6, dy / l * 9.6
		a.dashTimer = 0.82
		spark(a.x, a.y, "#f43f5e", 16, 1.35)
		Physics.emit("speedster", { x = a.x, y = a.y, dx = dx / l, dy = dy / l })
	elseif id == "ego" then
		a.powerEffect = "ego"
		a.powerEffectTimer = 5
		spark(a.x, a.y, "#f59e0b", 16, 1.25)
	elseif id == "vision" then
		a.powerEffect = "vision"
		a.powerEffectTimer = 20
		a.visionPassesLeft = 2
		spark(a.x, a.y, "#f9a8d4", 10, 0.9)
	elseif id == "shadow" then
		spawnWeb(w, a)
	elseif id == "sniper" then
		a.powerEffect = "sniper"
		a.powerEffectTimer = 6
		spark(a.x, a.y, "#fb7185", 10, 1.0)
	end

	a.powerCooldown = if id == "vision" or id == "curve" or id == "eagle" or id == "sniper" then 0 elseif id == "phantom" then phantomStats(a).cooldown else (CD[id] or 15)
	if a.isHuman and id ~= "phantom" then
		w.notify(a, FEEDBACK[id] or (Powers.Names[id] .. " ativado"))
	end
	if id == "sprint" then
		sound("lightning")
	elseif id == "phantom" then
		sound("phantom")
	elseif id == "control" then
		sound("kick")
	end
	return true
end

---------------------------------------------------------------------------
-- Ordem do physicsStep()
---------------------------------------------------------------------------

-- antes do movimento (updateSnakeTackles, updateCurveEffects, updateWebTraps)
-- chapéu: guia o jogador em arco por fora do marcador até o ponto de pouso da bola
local function updateSombrero(w: World)
	local sb = w.sombrero
	if not sb then
		return
	end
	local a, b = sb.owner :: PPlayer, w.ball
	if b.sombreroTimer <= 0 then
		w.sombrero = nil
		-- bola pousou: assenta no pé do jogador, que segue com ela
		b.dribbleLockTimer, b.dribbleLockOwner = 0, nil
		b.vx, b.vy = a.vx * 0.55, a.vy * 0.55
		a.vx *= 0.6
		a.vy *= 0.6
		a.ignoreBallCollisionFrames = 4
		return
	end
	local prog = math.clamp(1 - (b.sombreroTimer - 1 / 60) / b.sombreroDuration, 0, 1)
	local ease = prog * prog * (3 - 2 * prog)
	local arc = math.sin(prog * math.pi) * 58
	local tx = sb.sx + (sb.landX - sb.sx) * ease + sb.sideX * arc
	local ty = sb.sy + (sb.landY - sb.sy) * ease + sb.sideY * arc
	local dx, dy = tx - a.x, ty - a.y
	local d = hypot(dx, dy)
	local sp = math.min(d, 5.2)
	if d > 0.01 then
		a.vx, a.vy = dx / d * sp / C.dampingPlayer, dy / d * sp / C.dampingPlayer
		a.facingX, a.facingY = dx / d, dy / d
	end
end

function Powers.preStep(w: World, dt: number)
	w.time += dt
	-- cópia do Camaleão que não foi usada a tempo
	for _, list in { w.home, w.away } do
		for _, p in list do
			if p.copyTimer > 0 then
				p.copyTimer = math.max(0, p.copyTimer - dt)
				if p.copyTimer == 0 then
					p.copiedPower = nil
					p.powerCooldown = math.max(p.powerCooldown, CD.copy * 0.5)
					say(w, p, "A cópia do Camaleão expirou")
				end
			end
		end
	end
	-- tom roxo da cópia: dura enquanto a habilidade copiada estiver em uso e um pouco depois
	for _, list in { w.home, w.away } do
		for _, p in list do
			if p.copyTintTimer > 0 then
				local busy = p.powerEffect ~= nil or p.nextKickPower ~= 1 or p.nextKickReach ~= 1 or p.dashTimer > 0 or p.snakeLungeTimer > 0 or p.twoOneRunTimer > 0
				if w.twoOne and (w.twoOne :: TwoOne).owner == p then
					busy = true
				end
				for _, t in w.snakes do
					if t.owner == p then
						busy = true
					end
				end
				for _, t in w.webTraps do
					if t.owner == p then
						busy = true
					end
				end
				if not busy then
					p.copyTintTimer = math.max(0, p.copyTintTimer - dt)
				end
			end
		end
	end
	updateSombrero(w)
	updateSnakes(w, dt)
	updateCurveShots(w, dt)
	updateWebs(w, dt)
end

-- depois de mover os jogadores (condução do Drible da Abelha e voo da Visão)
function Powers.afterPlayers(w: World, kickHeld: boolean, dt: number)
	for _, list in { w.home, w.away } do
		for _, h in list do
			local pin = inputOf(w, h)
			Powers.phantomCarry(w, h, if w.inputs then (pin ~= nil and pin.kick == true) else kickHeld)
		end
	end
	updateVisionFlight(w, dt)
end

-- depois das colisões
function Powers.afterCollisions(w: World, dt: number)
	stopFlightOnInterception(w)
	updateTwoOne(w, dt)
	updatePassProgress(w, dt)
end

-- Estado da barra de poder do jogador (updatePowerHud): status, preenchimento 0..1, pronto, ativo
function Powers.hudState(w: World, a: PPlayer, id: string?): (string, number, boolean, boolean)
	if not id then
		return "Equipe um poder no inventário", 0, false, false
	end
	local b = w.ball
	if id == "copy" and a.copiedPower and a.copyTimer > 0 then
		return string.format("Copiado: %s · aperte para usar (%.1fs)", Powers.Names[a.copiedPower :: string] or "?", a.copyTimer), a.copyTimer / 10, true, true
	end
	local cdDuration = CD[id] or 12
	local shotBuff = a.nextKickPower > 1 or a.nextKickReach > 1 or a.powerEffect == "curve" or a.powerEffect == "sniper" or a.powerEffect == "eagle"
	local vision = id == "vision" and a.powerEffect == "vision" and a.powerEffectTimer > 0
	local curveArmed = id == "curve" and a.powerEffect == "curve"
	local eagleArmed = id == "eagle" and (a.powerEffect == "eagle" or a.nextKickReach > 1)
	local sniperArmed = id == "sniper" and a.powerEffect == "sniper"
	local webActive = false
	for _, t in w.webTraps do
		if t.owner == a and not t.triggered then
			webActive = true
		end
	end
	local webbed = a.webSnareTimer > 0
	local ego = id == "ego" and a.powerEffect == "ego" and a.powerEffectTimer > 0
	local two = w.twoOne ~= nil
	local snake: Snake? = nil
	for _, t in w.snakes do
		if t.owner == a then
			snake = t
		end
	end
	local effectActive = a.powerEffectTimer > 0 or snake ~= nil
	local ready = a.powerCooldown <= 0 and not shotBuff and not effectActive and not two and not webbed
	local active = vision or eagleArmed or sniperArmed or webActive or ego or two or snake ~= nil
	local fill = if vision then math.max(0, a.powerEffectTimer / 20) elseif a.powerCooldown <= 0 then 1 else math.max(0, 1 - a.powerCooldown / cdDuration)
	local status: string
	if webbed then
		status = string.format("Preso na WEB: %.1fs", a.webSnareTimer)
	elseif snake then
		status = if snake.phase == "lunge" then "Bote da Serpente em avanço!" elseif snake.phase == "strike" then "Impacto da Serpente!" else "Dissipando..."
	elseif two then
		local t = w.twoOne :: TwoOne
		status = if t.mode == "wall" then (if t.phase == "outbound" then "Tabela na Parede: avance para receber" else "Parede retornando · receba!")
			else (if t.phase == "outbound" then "Toque e Passa: corra para receber" else "Devolução de primeira!")
	elseif vision then
		status = string.format("Visão ativa: %.1fs", a.powerEffectTimer)
	elseif eagleArmed then
		status = string.format("Alcance estendido: %.1fs", a.powerEffectTimer)
	elseif sniperArmed then
		status = string.format("Mira armada: %.1fs", a.powerEffectTimer)
	elseif webActive then
		status = "WEB armada no campo!"
	elseif ego then
		status = string.format("Despertar do Ego: %.1fs", a.powerEffectTimer)
	elseif curveArmed then
		status = "Curva armada · mire (mouse/WASD) e chute!"
	elseif shotBuff then
		status = "Próximo chute fortalecido"
	elseif a.dashTimer > 0 then
		status = string.format("Speedster: %.1fs", a.dashTimer)
	elseif a.powerEffectTimer > 0 then
		status = string.format("Efeito: %.1fs", a.powerEffectTimer)
	elseif ready then
		status = "Pronto"
	else
		status = string.format("Recarga: %.1fs", a.powerCooldown)
	end
	local _ = b
	return status, fill, ready, active
end

return Powers
