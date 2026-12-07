--!strict
-- Física do LitoBall portada de js/physics.js, js/entities.js e js/skills/powers.js.
-- Unidades iguais às do original: pixels do canvas 1000x600 e velocidades em px por passo de 1/60 s.
-- Código puro (sem instâncias). Efeitos visuais e sons saem por Physics.emit (o servidor repassa ao cliente).

local Physics = {}

Physics.CANVAS_W = 1000
Physics.CANVAS_H = 600
Physics.DT = 1 / 60

Physics.Pitch = {
	left = 120,
	right = 880,
	top = 65,
	bottom = 535,
	centerX = 500,
	centerY = 300,
	width = 760,
	height = 470,
}

Physics.Stadium = { minX = 42, maxX = 958, minY = 22, maxY = 578 }

Physics.Goals = { depth = 65, topY = 235, bottomY = 365, postRadius = 8.5 }

Physics.C = {
	playerAcceleration = 0.3249,
	playerMaxSpeed = 3.705,
	dampingPlayer = 0.92,
	dampingBall = 0.988,
	ballMaxSpeed = 9.747,
	restitutionPlayer = 0.65,
	restitutionBall = 0.82,
	restitutionWall = 0.85,
	kickPower = 7.4005,
	kickReachMargin = 9,
	kickCooldown = 0.28,
	playerRadius = 22,
	ballRadius = 9.5,
}

-- Recarga de cada poder (POWER_COOLDOWNS do config.js)
Physics.Cooldowns = {
	cannon = 8,
	sprint = 12,
	phantom = 12,
	vision = 16,
	curve = 12,
	twoOne = 18,
	snakeTackle = 20,
	control = 10,
	eagle = 11,
	sniper = 14,
	shadow = 15,
	ego = 18,
	copy = 16,
} :: { [string]: number }

export type Body = {
	x: number,
	y: number,
	vx: number,
	vy: number,
	radius: number,
	mass: number,
}

export type Player = Body & {
	id: number,
	isHuman: boolean,
	isHome: boolean,
	facingX: number,
	facingY: number,
	kickCooldownTimer: number,
	kickRingTimer: number,
	ignoreBallCollisionFrames: number,
	tackleStaggerTimer: number,
	-- poderes
	powerCooldown: number,
	powerEffect: string?,
	powerEffectTimer: number,
	nextKickPower: number,
	nextKickReach: number,
	dashTimer: number,
	snakeLungeTimer: number,
	twoOneRunTimer: number,
	ghostCutTimer: number,
	phantomDribbleTimer: number,
	phantomDirectionX: number,
	phantomDirectionY: number,
	controlPulseTimer: number,
	webSnareTimer: number,
	visionPassesLeft: number,
	ghostDodgeUsed: boolean,
	ghostDodgeSuccess: boolean,
	lockTimer: number, -- sem controle (preso no chapéu ou contornando o marcador)
	copiedPower: string?, -- habilidade copiada pelo Camaleão, pronta para usar
	copyTimer: number,
	copyTintTimer: number, -- efeitos em roxo: a habilidade em uso é uma cópia
}

export type Flight = { startX: number, startY: number, cx: number, cy: number, elapsed: number, duration: number, completed: boolean }

export type Ball = Body & {
	dribbleLockTimer: number,
	dribbleLockOwner: Player?,
	passTarget: Player?,
	passSource: Player?,
	passExpiry: number,
	powerShotTimer: number,
	sniperShotTimer: number,
	curveTimer: number,
	curveSide: number,
	curveRate: number,
	elevation: number,
	sombreroTimer: number,
	sombreroDuration: number,
	sombreroDefender: Player?,
	beeAuraTimer: number,
	pistolTrailTimer: number,
	visionFlight: Flight?,
	curveImpact: boolean, -- marcado quando a curva bate em parede/trave
}

export type Post = { x: number, y: number, radius: number }
export type Segment = { x1: number, y1: number, x2: number, y2: number, rest: number }

-- Saída de efeitos: (tipo, dados). Tipos: "spark" {x,y,color,count,scale} e "sound" {name}
Physics.emit = function(_kind: string, _data: { [string]: any }) end

local function spark(x: number, y: number, color: string?, count: number?, scale: number?)
	Physics.emit("spark", { x = x, y = y, color = color or "#ffffff", count = count or 7, scale = scale or 1 })
end
Physics.spark = spark

local function sound(name: string)
	Physics.emit("sound", { name = name })
end
Physics.sound = sound

local C = Physics.C
local P = Physics.Pitch
local G = Physics.Goals
local S = Physics.Stadium

local function hypot(x: number, y: number): number
	return math.sqrt(x * x + y * y)
end
Physics.hypot = hypot

function Physics.newPlayer(id: number, x: number, y: number, isHuman: boolean, isHome: boolean): Player
	return {
		id = id,
		x = x,
		y = y,
		vx = 0,
		vy = 0,
		radius = C.playerRadius,
		mass = 2.5,
		isHuman = isHuman,
		isHome = isHome,
		facingX = if isHome then 1 else -1,
		facingY = 0,
		kickCooldownTimer = 0,
		kickRingTimer = 0,
		ignoreBallCollisionFrames = 0,
		tackleStaggerTimer = 0,
		powerCooldown = 0,
		powerEffect = nil,
		powerEffectTimer = 0,
		nextKickPower = 1,
		nextKickReach = 1,
		dashTimer = 0,
		snakeLungeTimer = 0,
		twoOneRunTimer = 0,
		ghostCutTimer = 0,
		phantomDribbleTimer = 0,
		phantomDirectionX = if isHome then 1 else -1,
		phantomDirectionY = 0,
		controlPulseTimer = 0,
		webSnareTimer = 0,
		visionPassesLeft = 0,
		ghostDodgeUsed = false,
		ghostDodgeSuccess = false,
		lockTimer = 0,
		copiedPower = nil,
		copyTimer = 0,
		copyTintTimer = 0,
	}
end

-- Player.reset()
function Physics.resetPlayer(p: Player, x: number, y: number)
	p.x, p.y, p.vx, p.vy = x, y, 0, 0
	p.kickCooldownTimer = 0
	p.kickRingTimer = 0
	p.ignoreBallCollisionFrames = 0
	p.dashTimer = 0
	p.snakeLungeTimer = 0
	p.twoOneRunTimer = 0
	p.powerEffect = nil
	p.powerEffectTimer = 0
	p.ghostCutTimer = 0
	p.phantomDribbleTimer = 0
	p.tackleStaggerTimer = 0
	p.controlPulseTimer = 0
	p.webSnareTimer = 0
	p.nextKickPower = 1
	p.nextKickReach = 1
	p.ghostDodgeUsed = false
	p.ghostDodgeSuccess = false
	p.lockTimer = 0
	p.copiedPower = nil
	p.copyTimer = 0
	p.copyTintTimer = 0
end

function Physics.newBall(x: number, y: number): Ball
	local b: Ball = {
		x = x,
		y = y,
		vx = 0,
		vy = 0,
		radius = C.ballRadius,
		mass = 1,
		dribbleLockTimer = 0,
		dribbleLockOwner = nil,
		passTarget = nil,
		passSource = nil,
		passExpiry = 0,
		powerShotTimer = 0,
		sniperShotTimer = 0,
		curveTimer = 0,
		curveSide = 1,
		curveRate = 0,
		elevation = 0,
		sombreroTimer = 0,
		sombreroDuration = 0.72,
		sombreroDefender = nil,
		beeAuraTimer = 0,
		pistolTrailTimer = 0,
		visionFlight = nil,
		curveImpact = false,
	}
	return b
end

-- Ball.reset()
function Physics.resetBall(b: Ball, x: number, y: number)
	b.x, b.y, b.vx, b.vy = x, y, 0, 0
	b.dribbleLockTimer = 0
	b.dribbleLockOwner = nil
	b.passTarget = nil
	b.passSource = nil
	b.passExpiry = 0
	b.powerShotTimer = 0
	b.sniperShotTimer = 0
	b.curveTimer = 0
	b.elevation = 0
	b.sombreroTimer = 0
	b.sombreroDefender = nil
	b.beeAuraTimer = 0
	b.pistolTrailTimer = 0
	b.visionFlight = nil
	b.curveImpact = false
end

-- Traves (GoalPost) nas quatro pontas dos gols
Physics.Posts = {
	{ x = P.left, y = G.topY, radius = G.postRadius },
	{ x = P.left, y = G.bottomY, radius = G.postRadius },
	{ x = P.right, y = G.topY, radius = G.postRadius },
	{ x = P.right, y = G.bottomY, radius = G.postRadius },
} :: { Post }

-- rebuildPitchCollisionGeometry()
local r = C.restitutionWall
Physics.WallSegments = {
	{ x1 = P.left, y1 = P.top, x2 = P.right, y2 = P.top, rest = r },
	{ x1 = P.left, y1 = P.bottom, x2 = P.right, y2 = P.bottom, rest = r },
	{ x1 = P.left, y1 = P.top, x2 = P.left, y2 = G.topY, rest = r },
	{ x1 = P.left, y1 = G.bottomY, x2 = P.left, y2 = P.bottom, rest = r },
	{ x1 = P.right, y1 = P.top, x2 = P.right, y2 = G.topY, rest = r },
	{ x1 = P.right, y1 = G.bottomY, x2 = P.right, y2 = P.bottom, rest = r },
	{ x1 = P.left - G.depth, y1 = G.topY, x2 = P.left, y2 = G.topY, rest = 0.35 },
	{ x1 = P.left - G.depth, y1 = G.topY, x2 = P.left - G.depth, y2 = G.bottomY, rest = 0.35 },
	{ x1 = P.left - G.depth, y1 = G.bottomY, x2 = P.left, y2 = G.bottomY, rest = 0.35 },
	{ x1 = P.right, y1 = G.topY, x2 = P.right + G.depth, y2 = G.topY, rest = 0.35 },
	{ x1 = P.right + G.depth, y1 = G.topY, x2 = P.right + G.depth, y2 = G.bottomY, rest = 0.35 },
	{ x1 = P.right, y1 = G.bottomY, x2 = P.right + G.depth, y2 = G.bottomY, rest = 0.35 },
} :: { Segment }

Physics.NetSegments = {
	{ x1 = P.left - G.depth, y1 = G.topY, x2 = P.left, y2 = G.topY, rest = 0.2 },
	{ x1 = P.left - G.depth, y1 = G.topY, x2 = P.left - G.depth, y2 = G.bottomY, rest = 0.2 },
	{ x1 = P.left - G.depth, y1 = G.bottomY, x2 = P.left, y2 = G.bottomY, rest = 0.2 },
	{ x1 = P.right, y1 = G.topY, x2 = P.right + G.depth, y2 = G.topY, rest = 0.2 },
	{ x1 = P.right + G.depth, y1 = G.topY, x2 = P.right + G.depth, y2 = G.bottomY, rest = 0.2 },
	{ x1 = P.right, y1 = G.bottomY, x2 = P.right + G.depth, y2 = G.bottomY, rest = 0.2 },
} :: { Segment }

---------------------------------------------------------------------------
-- Geometria auxiliar
---------------------------------------------------------------------------

function Physics.pointSegmentDistance(px: number, py: number, x1: number, y1: number, x2: number, y2: number): number
	local dx, dy = x2 - x1, y2 - y1
	local lenSq = dx * dx + dy * dy
	local t = if lenSq > 0 then math.clamp(((px - x1) * dx + (py - y1) * dy) / lenSq, 0, 1) else 0
	return hypot(px - (x1 + t * dx), py - (y1 + t * dy))
end

-- isBallControlledBy()
function Physics.isBallControlledBy(p: Player, b: Ball): boolean
	if p.tackleStaggerTimer > 0 then
		return false
	end
	local close = hypot(b.x - p.x, b.y - p.y) <= p.radius + b.radius + 9
	return close and hypot(b.vx - p.vx, b.vy - p.vy) <= 7.5
end

-- isBallReceivedBy()
function Physics.isBallReceivedBy(p: Player, b: Ball): boolean
	return hypot(b.x - p.x, b.y - p.y) <= p.radius + b.radius + 9 and hypot(b.vx - p.vx, b.vy - p.vy) <= 8.5
end

---------------------------------------------------------------------------
-- Colisões
---------------------------------------------------------------------------

function Physics.resolveCircleCollision(c1: Body, c2: Body, restitution: number)
	local dx = c2.x - c1.x
	local dy = c2.y - c1.y
	local dist = hypot(dx, dy)
	local minDist = c1.radius + c2.radius
	if dist < minDist and dist > 0.0001 then
		local nx, ny = dx / dist, dy / dist
		local overlap = minDist - dist
		local inv1, inv2 = 1 / c1.mass, 1 / c2.mass
		local total = inv1 + inv2
		c1.x -= nx * overlap * (inv1 / total)
		c1.y -= ny * overlap * (inv1 / total)
		c2.x += nx * overlap * (inv2 / total)
		c2.y += ny * overlap * (inv2 / total)
		local velAlongNormal = (c2.vx - c1.vx) * nx + (c2.vy - c1.vy) * ny
		if velAlongNormal < 0 then
			local impulse = -(1 + restitution) * velAlongNormal / total
			c1.vx -= nx * impulse * inv1
			c1.vy -= ny * impulse * inv1
			c2.vx += nx * impulse * inv2
			c2.vy += ny * impulse * inv2
		end
	end
end

-- resolveCirclePostCollision(): na bola gera faísca, som da trave e encerra a curva
function Physics.resolveCirclePostCollision(circle: Body, post: Post, restitution: number): boolean
	local dx = circle.x - post.x
	local dy = circle.y - post.y
	local dist = hypot(dx, dy)
	local minDist = circle.radius + post.radius
	if dist < minDist and dist > 0.0001 then
		local nx, ny = dx / dist, dy / dist
		local overlap = minDist - dist
		circle.x += nx * overlap
		circle.y += ny * overlap
		local dot = circle.vx * nx + circle.vy * ny
		if dot < 0 then
			circle.vx -= (1 + restitution) * dot * nx
			circle.vy -= (1 + restitution) * dot * ny
			if circle.mass <= 1.5 then
				spark(post.x + nx * post.radius, post.y + ny * post.radius)
				local b = circle :: any
				if b.curveTimer and b.curveTimer > 0 then
					b.curveTimer = 0
					b.curveImpact = true
				end
				sound("post")
			end
			return true
		end
	end
	return false
end

function Physics.resolveCircleSegment(circle: Body, seg: Segment, restitution: number?)
	local rest = restitution or seg.rest
	local dx = seg.x2 - seg.x1
	local dy = seg.y2 - seg.y1
	local lenSq = dx * dx + dy * dy
	if lenSq == 0 then
		return
	end
	local t = math.clamp(((circle.x - seg.x1) * dx + (circle.y - seg.y1) * dy) / lenSq, 0, 1)
	local diffX = circle.x - (seg.x1 + t * dx)
	local diffY = circle.y - (seg.y1 + t * dy)
	local dist = hypot(diffX, diffY)
	if dist < circle.radius and dist > 0.00001 then
		local nx, ny = diffX / dist, diffY / dist
		local overlap = circle.radius - dist
		circle.x += nx * overlap
		circle.y += ny * overlap
		local dot = circle.vx * nx + circle.vy * ny
		if dot < 0 then
			circle.vx -= (1 + rest) * dot * nx
			circle.vy -= (1 + rest) * dot * ny
		end
	end
end

function Physics.resolveBallBoundaries(b: Ball)
	for _, seg in Physics.WallSegments do
		Physics.resolveCircleSegment(b, seg)
	end
end

---------------------------------------------------------------------------
-- Player.update / resolveStadiumBounds
---------------------------------------------------------------------------

local function dec(v: number, dt: number): number
	return if v > 0 then math.max(0, v - dt) else v
end

function Physics.updatePlayer(p: Player, dt: number)
	p.powerCooldown = dec(p.powerCooldown, dt)
	if p.powerEffectTimer > 0 then
		p.powerEffectTimer = math.max(0, p.powerEffectTimer - dt)
		if p.powerEffectTimer == 0 then
			local e = p.powerEffect
			if e == "vision" then
				p.powerCooldown = Physics.Cooldowns.vision
			elseif e == "eagle" then
				p.nextKickReach = 1
				p.powerCooldown = Physics.Cooldowns.eagle
			elseif e == "sniper" then
				p.powerCooldown = Physics.Cooldowns.sniper
			elseif e == "curve" then
				p.powerCooldown = math.round(Physics.Cooldowns.curve * 0.45)
			end
			p.powerEffect = nil
		end
	end
	p.controlPulseTimer = dec(p.controlPulseTimer, dt)
	p.webSnareTimer = dec(p.webSnareTimer, dt)
	p.dashTimer = dec(p.dashTimer, dt)
	p.snakeLungeTimer = dec(p.snakeLungeTimer, dt)
	p.twoOneRunTimer = dec(p.twoOneRunTimer, dt)
	p.tackleStaggerTimer = dec(p.tackleStaggerTimer, dt)
	p.ghostCutTimer = dec(p.ghostCutTimer, dt)
	p.phantomDribbleTimer = dec(p.phantomDribbleTimer, dt)
	p.lockTimer = dec(p.lockTimer, dt)
	if p.kickCooldownTimer > 0 then
		p.kickCooldownTimer -= dt
	end
	if p.kickRingTimer > 0 then
		p.kickRingTimer -= dt
	end
	if p.ignoreBallCollisionFrames > 0 then
		p.ignoreBallCollisionFrames -= 1
	end

	p.vx *= C.dampingPlayer
	p.vy *= C.dampingPlayer
	-- travado (marcador que levou o chapéu): quase parado
	if p.lockTimer > 0 and p.ghostCutTimer <= 0 then
		p.vx *= 0.3
		p.vy *= 0.3
	end

	local speed = hypot(p.vx, p.vy)
	local e = p.powerEffect
	local maxSpeed = if p.webSnareTimer > 0 then 0.55
		elseif p.snakeLungeTimer > 0 then 9.6
		elseif p.dashTimer > 0 then 8.8
		elseif p.twoOneRunTimer > 0 then 7.15
		elseif p.ghostCutTimer > 0 then 5.3
		else C.playerMaxSpeed * (if e == "sprint" then 1.32 elseif e == "ego" then 1.28 elseif e == "vision" then 1.20 else 1)
	if speed > maxSpeed then
		p.vx = (p.vx / speed) * maxSpeed
		p.vy = (p.vy / speed) * maxSpeed
	end

	p.x += p.vx
	p.y += p.vy

	if p.x - p.radius < S.minX then
		p.x = S.minX + p.radius
		p.vx = -p.vx * 0.4
	end
	if p.x + p.radius > S.maxX then
		p.x = S.maxX - p.radius
		p.vx = -p.vx * 0.4
	end
	if p.y - p.radius < S.minY then
		p.y = S.minY + p.radius
		p.vy = -p.vy * 0.4
	end
	if p.y + p.radius > S.maxY then
		p.y = S.maxY - p.radius
		p.vy = -p.vy * 0.4
	end
end

---------------------------------------------------------------------------
-- Ball.update / enforceHardBounds
---------------------------------------------------------------------------

local function endCurve(b: Ball)
	if b.curveTimer > 0 then
		b.curveTimer = 0
		b.curveImpact = true
	end
end

function Physics.enforceHardBounds(b: Ball)
	if b.y - b.radius < P.top then
		b.y = P.top + b.radius
		b.vy = math.abs(b.vy) * C.restitutionWall
		endCurve(b)
	end
	if b.y + b.radius > P.bottom then
		b.y = P.bottom - b.radius
		b.vy = -math.abs(b.vy) * C.restitutionWall
		endCurve(b)
	end
	local insideGoalY = b.y >= G.topY and b.y <= G.bottomY
	if not insideGoalY then
		if b.x - b.radius < P.left then
			b.x = P.left + b.radius
			b.vx = math.abs(b.vx) * C.restitutionWall
			endCurve(b)
		end
		if b.x + b.radius > P.right then
			b.x = P.right - b.radius
			b.vx = -math.abs(b.vx) * C.restitutionWall
			endCurve(b)
		end
	else
		local leftNetX = P.left - G.depth
		local rightNetX = P.right + G.depth
		if b.x - b.radius < leftNetX then
			b.x = leftNetX + b.radius
			b.vx = math.abs(b.vx) * 0.4
		end
		if b.x + b.radius > rightNetX then
			b.x = rightNetX - b.radius
			b.vx = -math.abs(b.vx) * 0.4
		end
	end
	if b.y < S.minY then
		b.y = S.minY + b.radius
	end
	if b.y > S.maxY then
		b.y = S.maxY - b.radius
	end
end

function Physics.updateBall(b: Ball)
	local dt = Physics.DT
	if b.sombreroTimer > 0 then
		b.sombreroTimer = math.max(0, b.sombreroTimer - dt)
		local t = 1 - (b.sombreroTimer / b.sombreroDuration)
		b.elevation = math.sin(t * math.pi) * 58
		if b.sombreroTimer == 0 then
			b.elevation = 0
			b.sombreroDefender = nil
			spark(b.x, b.y, "#facc15", 9, 0.8)
		end
	else
		b.elevation = 0
	end
	b.beeAuraTimer = dec(b.beeAuraTimer, dt)
	if b.dribbleLockTimer > 0 then
		b.dribbleLockTimer = math.max(0, b.dribbleLockTimer - dt)
		if b.dribbleLockTimer == 0 then
			b.dribbleLockOwner = nil
		end
	end
	if b.curveTimer > 0 then
		b.curveTimer = math.max(0, b.curveTimer - dt)
		local angle = b.curveSide * b.curveRate / 60
		local cos, sin = math.cos(angle), math.sin(angle)
		local ovx, ovy = b.vx, b.vy
		b.vx = ovx * cos - ovy * sin
		b.vy = ovx * sin + ovy * cos
	end
	b.powerShotTimer = dec(b.powerShotTimer, dt)
	b.sniperShotTimer = dec(b.sniperShotTimer, dt)
	b.vx *= C.dampingBall
	b.vy *= C.dampingBall

	local speed = hypot(b.vx, b.vy)
	local maxSpeed = if b.curveTimer > 0 then C.ballMaxSpeed * 1.48 elseif b.powerShotTimer > 0 then C.ballMaxSpeed * 1.4 else C.ballMaxSpeed
	if speed > maxSpeed then
		b.vx = (b.vx / speed) * maxSpeed
		b.vy = (b.vy / speed) * maxSpeed
	end
	if speed < 0.02 then
		b.vx, b.vy = 0, 0
	end
	b.x += b.vx
	b.y += b.vy
	Physics.enforceHardBounds(b)
	if b.pistolTrailTimer > 0 then
		b.pistolTrailTimer = math.max(0, b.pistolTrailTimer - dt)
		if hypot(b.vx, b.vy) > 4.2 and math.random() < 0.72 then
			spark(b.x, b.y, if math.random() < 0.4 then "#fde047" else "#f97316", 1, 0.85)
		end
	end
end

---------------------------------------------------------------------------
-- Player.tryKick (a Curva Impossível é lançada pelo módulo de poderes)
---------------------------------------------------------------------------

export type KickOpts = { isPass: boolean?, target: Player?, curveLauncher: ((Player, boolean, Player?) -> boolean)? }

function Physics.tryKick(p: Player, b: Ball, inputX: number, inputY: number, opts: KickOpts?): boolean
	local o: KickOpts = opts or {}
	local isPass = o.isPass == true
	local target = o.target
	if p.kickCooldownTimer > 0 then
		return false
	end
	local curvedKick = p.powerEffect == "curve"
	local dx = b.x - p.x
	local dy = b.y - p.y
	local dist = hypot(dx, dy)
	if curvedKick and dist <= p.radius + b.radius + 56 and o.curveLauncher then
		return o.curveLauncher(p, isPass, target)
	end
	local hasEagleReach = p.powerEffect == "eagle" or p.nextKickReach > 1.05
	local reach = if hasEagleReach then p.radius + b.radius + 36 else p.radius + b.radius + C.kickReachMargin
	if dist > reach then
		return false
	end

	b.visionFlight = nil
	p.kickRingTimer = 0.15
	p.kickCooldownTimer = C.kickCooldown
	if isPass then
		b.passTarget = target
		b.passSource = p
		b.passExpiry = 2.8
	else
		b.passTarget = nil
		b.passSource = nil
		b.passExpiry = 0
	end
	p.ignoreBallCollisionFrames = 4
	b.dribbleLockTimer = 0.42
	b.dribbleLockOwner = p

	local nx = if dist > 0.0001 then dx / dist else (if p.isHome then 1 else -1)
	local ny = if dist > 0.0001 then dy / dist else 0

	if target then
		local tx, ty = target.x - b.x, target.y - b.y
		local tl = hypot(tx, ty)
		if tl == 0 then
			tl = 1
		end
		nx = nx * 0.12 + (tx / tl) * 0.88
		ny = ny * 0.12 + (ty / tl) * 0.88
		local len = hypot(nx, ny)
		if len == 0 then
			len = 1
		end
		nx /= len
		ny /= len
	elseif hypot(inputX, inputY) > 0.1 then
		local il = hypot(inputX, inputY)
		local inX, inY = inputX / il, inputY / il
		local contactWeight = if curvedKick then 0.30 else 0.70
		nx = nx * contactWeight + inX * (1 - contactWeight)
		ny = ny * contactWeight + inY * (1 - contactWeight)
		local cl = hypot(nx, ny)
		if cl == 0 then
			cl = 1
		end
		nx /= cl
		ny /= cl
	end

	-- 1. separação imediata
	local targetDist = p.radius + b.radius + 2.5
	b.x = p.x + nx * targetDist
	b.y = p.y + ny * targetDist

	-- 2. força do chute (Ego, Instinto de Artilheiro e Chute de Pistola)
	local inOffensiveZone = if p.isHome then p.x > P.centerX - 30 else p.x < P.centerX + 30
	local dangerDist = math.max(195, P.width * 0.25)
	local inDangerZone = if p.isHome then p.x > P.right - dangerDist else p.x < P.left + dangerDist
	local isSniperShot = p.powerEffect == "sniper" and not isPass and inOffensiveZone
	local kickMultiplier = p.nextKickPower
	local power = C.kickPower * kickMultiplier * (if isPass then 0.9 else 1)

	if p.powerEffect == "ego" then
		power *= 1.36
		b.powerShotTimer = math.max(b.powerShotTimer, 0.45)
	end
	if isSniperShot then
		local goalX = if p.isHome then P.right + 12 else P.left - 12
		local cornerOffset = if b.y >= P.centerY then -42 else 42
		local aimX = goalX - b.x
		local aimY = (P.centerY + cornerOffset) - b.y
		local aimLen = hypot(aimX, aimY)
		if aimLen == 0 then
			aimLen = 1
		end
		local gx, gy = aimX / aimLen, aimY / aimLen
		if nx * gx + ny * gy > -0.15 then
			nx = nx * 0.45 + gx * 0.55
			ny = ny * 0.45 + gy * 0.55
			local nl = hypot(nx, ny)
			if nl == 0 then
				nl = 1
			end
			nx /= nl
			ny /= nl
		end
		power *= if inDangerZone then 1.52 else 1.28
		b.powerShotTimer = math.max(b.powerShotTimer, 0.85)
		b.sniperShotTimer = 0.85
	end

	b.vx = nx * power
	b.vy = ny * power
	if kickMultiplier > 1.5 and not isSniperShot and not isPass then
		-- playPistolAnimation(): rastro de projétil e faíscas no cano
		b.pistolTrailTimer = 0.85
		Physics.emit("pistol", { x = p.x, y = p.y, dx = nx, dy = ny })
	end
	if kickMultiplier > 1.5 or isSniperShot then
		b.powerShotTimer = math.max(b.powerShotTimer, 0.9)
		sound("cannon")
	end
	if hasEagleReach and p.powerEffect == "eagle" then
		if dist > p.radius + b.radius + 6 then
			p.vx += nx * 2.4
			p.vy += ny * 2.4
		end
		spark(b.x, b.y, "#38bdf8", 11, 1.15)
		p.powerEffect = nil
		p.powerEffectTimer = 0
		p.powerCooldown = Physics.Cooldowns.eagle
	end
	if p.powerEffect == "sniper" and isSniperShot then
		spark(b.x, b.y, "#fb7185", 14, 1.35)
		p.powerEffect = nil
		p.powerEffectTimer = 0
		p.powerCooldown = Physics.Cooldowns.sniper
	end
	p.nextKickPower = 1
	p.nextKickReach = 1

	p.vx -= nx * 0.5
	p.vy -= ny * 0.5

	spark(b.x, b.y)
	if kickMultiplier <= 1.5 and not isSniperShot then
		sound(if isPass then "pass" else "kick")
	end
	return true
end

---------------------------------------------------------------------------
-- updatePlayerDribbleControl (js/skills/powers.js)
---------------------------------------------------------------------------

function Physics.dribbleControl(p: Player, b: Ball, moveX: number, moveY: number, kickHeld: boolean, blocked: boolean?)
	if blocked or p.tackleStaggerTimer > 0 or p.powerEffect == "phantom" then
		return
	end
	if b.curveTimer > 0 or b.powerShotTimer > 0 then
		return
	end
	if b.dribbleLockTimer > 0 and b.dribbleLockOwner == p then
		return
	end
	if p.isHuman and kickHeld then
		return
	end
	local dx, dy = b.x - p.x, b.y - p.y
	local dist = hypot(dx, dy)
	local contactRange = p.radius + b.radius + 18
	if dist > contactRange or hypot(b.vx - p.vx, b.vy - p.vy) > 8.5 then
		return
	end
	local faceX, faceY = p.facingX, p.facingY
	if p.isHuman then
		-- sem tecla apertada só conduz se ainda estiver correndo de verdade
		-- (antes a própria bola empurrava o jogador e ele andava sozinho)
		if moveX == 0 and moveY == 0 and hypot(p.vx, p.vy) < 1.0 then
			-- parado: amortece a bola no pé em vez de deixá-la rolar para longe
			b.vx += (p.vx - b.vx) * 0.22
			b.vy += (p.vy - b.vy) * 0.22
			return
		end
		if moveX ~= 0 or moveY ~= 0 then
			local l = hypot(moveX, moveY)
			faceX, faceY = moveX / l, moveY / l
		end
	elseif hypot(p.vx, p.vy) < 0.35 then
		return
	end
	local targetDistance = p.radius + b.radius + 4
	-- bola atrás do jogador: contorna pelo lado em vez de atravessar o corpo
	local bdx, bdy = dx / math.max(dist, 0.001), dy / math.max(dist, 0.001)
	local behind = bdx * faceX + bdy * faceY < -0.15
	if behind then
		local side = if faceX * bdy - faceY * bdx >= 0 then 1 else -1
		faceX, faceY = -faceY * side, faceX * side
	end
	local targetX = p.x + faceX * targetDistance
	local targetY = p.y + faceY * targetDistance
	local function correction(v: number): number
		return math.clamp(v * 0.14, -2.2, 2.2)
	end
	local follow = if behind then 0.15 else 0.38
	b.vx += (p.vx - b.vx) * follow + correction(targetX - b.x)
	b.vy += (p.vy - b.vy) * follow + correction(targetY - b.y)
	-- a condução nunca arremessa a bola: velocidade relativa ao jogador fica limitada
	local rvx, rvy = b.vx - p.vx, b.vy - p.vy
	local rs = hypot(rvx, rvy)
	if rs > 3.2 then
		b.vx = p.vx + rvx / rs * 3.2
		b.vy = p.vy + rvy / rs * 3.2
	end
end

-- Movimento do jogador humano a partir das teclas (-1, 0, 1)
function Physics.applyMovement(p: Player, moveX: number, moveY: number): (number, number)
	if p.lockTimer > 0 then
		return 0, 0
	end
	if p.webSnareTimer > 0 then
		p.vx *= 0.25
		p.vy *= 0.25
		return 0, 0
	end
	if moveX ~= 0 and moveY ~= 0 then
		local inv = 1 / math.sqrt(2)
		moveX *= inv
		moveY *= inv
	end
	local len = hypot(moveX, moveY)
	if len > 0.1 then
		p.facingX = moveX / len
		p.facingY = moveY / len
	end
	local accelMult = if p.twoOneRunTimer > 0 then 1.52 elseif p.powerEffect == "ego" then 1.26 else 1.0
	p.vx += moveX * C.playerAcceleration * accelMult
	p.vy += moveY * C.playerAcceleration * accelMult
	return moveX, moveY
end

return Physics
