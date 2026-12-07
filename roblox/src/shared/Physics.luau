--!strict
-- Física do LitoBall portada de js/physics.js, js/entities.js e js/skills/powers.js.
-- Unidades iguais às do original: pixels do canvas 1000x600 e velocidades em px por passo de 1/60 s.
-- Código puro (sem instâncias): roda no servidor e pode ser usado no cliente para previsão.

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
}

export type Ball = Body & {
	dribbleLockTimer: number,
	dribbleLockOwner: Player?,
	passTarget: Player?,
	passExpiry: number,
}

export type Post = { x: number, y: number, radius: number }
export type Segment = { x1: number, y1: number, x2: number, y2: number, rest: number }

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
	}
end

function Physics.resetPlayer(p: Player, x: number, y: number)
	p.x, p.y, p.vx, p.vy = x, y, 0, 0
	p.kickCooldownTimer = 0
	p.kickRingTimer = 0
	p.ignoreBallCollisionFrames = 0
	p.tackleStaggerTimer = 0
end

function Physics.newBall(x: number, y: number): Ball
	return {
		x = x,
		y = y,
		vx = 0,
		vy = 0,
		radius = C.ballRadius,
		mass = 1,
		dribbleLockTimer = 0,
		dribbleLockOwner = nil,
		passTarget = nil,
		passExpiry = 0,
	}
end

function Physics.resetBall(b: Ball, x: number, y: number)
	b.x, b.y, b.vx, b.vy = x, y, 0, 0
	b.dribbleLockTimer = 0
	b.dribbleLockOwner = nil
	b.passTarget = nil
	b.passExpiry = 0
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

-- Retorna true quando houve choque (o servidor usa para som/faísca)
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

function Physics.updatePlayer(p: Player, dt: number)
	if p.tackleStaggerTimer > 0 then
		p.tackleStaggerTimer = math.max(0, p.tackleStaggerTimer - dt)
	end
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

	local speed = hypot(p.vx, p.vy)
	local maxSpeed = C.playerMaxSpeed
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

function Physics.enforceHardBounds(b: Ball)
	if b.y - b.radius < P.top then
		b.y = P.top + b.radius
		b.vy = math.abs(b.vy) * C.restitutionWall
	end
	if b.y + b.radius > P.bottom then
		b.y = P.bottom - b.radius
		b.vy = -math.abs(b.vy) * C.restitutionWall
	end
	local insideGoalY = b.y >= G.topY and b.y <= G.bottomY
	if not insideGoalY then
		if b.x - b.radius < P.left then
			b.x = P.left + b.radius
			b.vx = math.abs(b.vx) * C.restitutionWall
		end
		if b.x + b.radius > P.right then
			b.x = P.right - b.radius
			b.vx = -math.abs(b.vx) * C.restitutionWall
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
	if b.dribbleLockTimer > 0 then
		b.dribbleLockTimer = math.max(0, b.dribbleLockTimer - Physics.DT)
		if b.dribbleLockTimer == 0 then
			b.dribbleLockOwner = nil
		end
	end
	if b.passExpiry > 0 then
		b.passExpiry = math.max(0, b.passExpiry - Physics.DT)
		if b.passExpiry == 0 then
			b.passTarget = nil
		end
	end
	b.vx *= C.dampingBall
	b.vy *= C.dampingBall
	local speed = hypot(b.vx, b.vy)
	if speed > C.ballMaxSpeed then
		b.vx = (b.vx / speed) * C.ballMaxSpeed
		b.vy = (b.vy / speed) * C.ballMaxSpeed
	end
	if speed < 0.02 then
		b.vx, b.vy = 0, 0
	end
	b.x += b.vx
	b.y += b.vy
	Physics.enforceHardBounds(b)
end

---------------------------------------------------------------------------
-- Player.tryKick (sem poderes nesta etapa)
---------------------------------------------------------------------------

function Physics.tryKick(p: Player, b: Ball, inputX: number, inputY: number, isPass: boolean, target: Player?): boolean
	if p.kickCooldownTimer > 0 then
		return false
	end
	local dx = b.x - p.x
	local dy = b.y - p.y
	local dist = hypot(dx, dy)
	local reach = p.radius + b.radius + C.kickReachMargin
	if dist > reach then
		return false
	end

	p.kickRingTimer = 0.15
	p.kickCooldownTimer = C.kickCooldown
	if isPass then
		b.passTarget = target
		b.passExpiry = 2.8
	else
		b.passTarget = nil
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
		local contactWeight = 0.70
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

	-- 2. velocidade resultante
	local power = C.kickPower * (if isPass then 0.9 else 1)
	b.vx = nx * power
	b.vy = ny * power

	p.vx -= nx * 0.5
	p.vy -= ny * 0.5
	return true
end

---------------------------------------------------------------------------
-- updatePlayerDribbleControl (js/skills/powers.js)
---------------------------------------------------------------------------

function Physics.dribbleControl(p: Player, b: Ball, moveX: number, moveY: number, kickHeld: boolean)
	if p.tackleStaggerTimer > 0 then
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
		if moveX == 0 and moveY == 0 and hypot(p.vx, p.vy) < 0.35 then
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
	local targetX = p.x + faceX * targetDistance
	local targetY = p.y + faceY * targetDistance
	local function correction(v: number): number
		return math.clamp(v * 0.14, -2.2, 2.2)
	end
	b.vx += (p.vx - b.vx) * 0.38 + correction(targetX - b.x)
	b.vy += (p.vy - b.vy) * 0.38 + correction(targetY - b.y)
end

-- Movimento do jogador humano a partir das teclas (-1, 0, 1)
function Physics.applyMovement(p: Player, moveX: number, moveY: number): (number, number)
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
	p.vx += moveX * C.playerAcceleration
	p.vy += moveY * C.playerAcceleration
	return moveX, moveY
end

return Physics
