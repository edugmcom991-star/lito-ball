--!strict
-- Partida online 1v1 (regras do main.js original): 3 minutos, quem fizer 5 gols vence,
-- empate no tempo vai para o gol de ouro (60 s). Tudo é simulado no servidor; os dois clientes
-- só mandam comandos e recebem o estado, os efeitos e o placar.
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

local MatchService = {}

local P = Physics.Pitch
local G = Physics.Goals
local C = Physics.C
local hypot = Physics.hypot

local MATCH_SECONDS = 180
local GOALS_TO_WIN = 5
local GOLDEN_SECONDS = 60
local COUNTDOWN = 3
local GOAL_PAUSE = 2.5
local SEND_INTERVAL = 1 / 30
local HUD_INTERVAL = 0.1
local MAX_INPUTS_PER_SECOND = 90

export type Member = { player: Player?, name: string, color: string, number: number, bot: boolean }

type Raw = { kick: boolean, pass: boolean, power: boolean, count: number, window: number }

type Match = {
	room: any,
	members: { Member },
	actors: { PPlayer },
	memberOf: { [PPlayer]: Member },
	actorOf: { [Player]: PPlayer },
	ball: PBall,
	world: Powers.World,
	inputs: { [PPlayer]: Powers.Input },
	raw: { [PPlayer]: Raw },
	phase: string,
	phaseTimer: number,
	countdownShown: number,
	time: number,
	overtime: boolean,
	score: { number },
	accumulator: number,
	sendTimer: number,
	hudTimer: number,
	clockTimer: number,
	events: { any },
	tick: number,
	preview: { [PPlayer]: { number } },
	lastHud: { [PPlayer]: string },
	lastTouch: PPlayer?,
	goalsBy: { [PPlayer]: number },
	onOver: ((Match, any) -> ())?,
}

local matches: { Match } = {}
local matchOfPlayer: { [Player]: Match } = {}

local function round1(n: number): number
	return math.floor(n * 10 + 0.5) / 10
end

local function eachPlayer(m: Match, fn: (Player, PPlayer) -> ())
	for _, a in m.actors do
		local mem = m.memberOf[a]
		if mem.player and mem.player.Parent then
			fn(mem.player, a)
		end
	end
end

local function fireAll(m: Match, payload: any)
	eachPlayer(m, function(pl)
		Remotes.event("MatchEvent"):FireClient(pl, payload)
	end)
end

local function notify(m: Match, a: PPlayer, msg: string)
	local mem = m.memberOf[a]
	if mem and mem.player then
		Remotes.event("SimNotice"):FireClient(mem.player, msg)
	end
end

-- posição de saída (resetPositions do original para o 1v1)
local function resetPositions(m: Match)
	Powers.clear(m.world)
	for i, a in m.actors do
		local home = i == 1
		Physics.resetPlayer(a, if home then P.centerX - 200 else P.centerX + 200, P.centerY)
		a.facingX, a.facingY = if home then 1 else -1, 0
		a.powerEffect = nil
		a.powerEffectTimer = 0
	end
	Physics.resetBall(m.ball, P.centerX, P.centerY)
	for _, r in m.raw do
		r.kick, r.pass, r.power = false, false, false
	end
	m.lastTouch = nil
end

local function scorePayload(m: Match)
	return { type = "score", home = m.score[1], away = m.score[2], time = math.max(0, math.ceil(m.time)), overtime = m.overtime }
end

local function startCountdown(m: Match)
	m.phase = "countdown"
	m.phaseTimer = COUNTDOWN
	m.countdownShown = -1
	resetPositions(m)
end

local function equipped(m: Match, a: PPlayer): string?
	local mem = m.memberOf[a]
	if not mem.player then
		return nil
	end
	local profile = ProfileService.get(mem.player)
	local id = profile and profile.equippedPower
	if id and Powers.Names[id] then
		return id
	end
	return nil
end

---------------------------------------------------------------------------
-- Fim de jogo: recompensas como no original (resultado + gols) e aviso aos dois
---------------------------------------------------------------------------
local function finish(m: Match, reason: string, winner: number?)
	if m.phase == "over" then
		return
	end
	m.phase = "over"
	m.phaseTimer = 0
	for i, a in m.actors do
		local mem = m.memberOf[a]
		local pl = mem.player
		if pl and pl.Parent then
			local mine, theirs = m.score[i], m.score[3 - i]
			local won = winner == i
			local draw = winner == nil
			local rewardResult = if won then 120 elseif draw then 50 else 25
			local rewardGoals = (m.goalsBy[a] or 0) * 20
			local profile = ProfileService.get(pl)
			if profile then
				profile.coins += rewardResult + rewardGoals
				profile.career.matches += 1
				profile.career.goals += m.goalsBy[a] or 0
				ProfileService.replicate(pl)
			end
			local other = m.memberOf[m.actors[3 - i]]
			Remotes.event("MatchEvent"):FireClient(pl, {
				type = "over",
				title = if won then "VITÓRIA!" elseif draw then "EMPATE" else "DERROTA",
				reason = reason,
				scoreP1 = mine,
				scoreP2 = theirs,
				nameP1 = mem.name,
				nameP2 = other.name,
				colorP1 = mem.color,
				colorP2 = other.color,
				rewardResult = rewardResult,
				rewardGoals = rewardGoals,
			})
		end
	end
	if m.onOver then
		(m.onOver :: (Match, any) -> ())(m, winner)
	end
end

local function onGoal(m: Match, team: number)
	m.score[team] += 1
	local scorer = m.lastTouch
	local ownGoal = scorer ~= nil and scorer ~= m.actors[team]
	if not scorer or ownGoal then
		scorer = m.actors[team]
	end
	-- gol contra não conta como gol de quem recebeu o ponto
	if not ownGoal then
		m.goalsBy[scorer] = (m.goalsBy[scorer] or 0) + 1
	end
	m.phase = "goal"
	m.phaseTimer = GOAL_PAUSE
	Physics.spark(m.ball.x, m.ball.y, "#ffe600", 24, 1.6)
	Physics.spark(m.ball.x, m.ball.y, "#ffffff", 14, 1.3)
	Physics.sound("goal")
	eachPlayer(m, function(pl, a)
		local mine = (a == m.actors[team])
		Remotes.event("MatchEvent"):FireClient(pl, { type = "goal", text = if mine then "GOOOOL!" else "GOL ADVERSÁRIO!", mine = mine, scorer = m.memberOf[scorer].name })
	end)
	fireAll(m, scorePayload(m))
	if m.overtime then
		task.delay(1.2, function()
			finish(m, "Gol de ouro de " .. m.memberOf[scorer].name .. "!", team)
		end)
	elseif m.score[team] >= GOALS_TO_WIN then
		task.delay(1.5, function()
			finish(m, m.members[team].name .. " fez " .. GOALS_TO_WIN .. " gols primeiro e venceu a partida!", team)
		end)
	end
end

---------------------------------------------------------------------------
-- IA simples (só para testar sozinho no Studio): corre até a bola e chuta para o gol
---------------------------------------------------------------------------
local function botThink(m: Match, a: PPlayer)
	local b = m.ball
	local inp = m.inputs[a]
	local goalX = if a == m.actors[1] then P.right + 20 else P.left - 20
	-- chega por trás da bola, do lado contrário ao gol adversário
	local gx, gy = goalX - b.x, P.centerY - b.y
	local gl = math.max(1, hypot(gx, gy))
	local tx, ty = b.x - gx / gl * 26, b.y - gy / gl * 26
	-- se estiver do lado errado da bola, contorna por cima/baixo em vez de empurrar contra o próprio gol
	local dirGoal = if goalX > b.x then 1 else -1
	if (a.x - b.x) * dirGoal > -8 then
		ty = b.y + (if a.y < b.y then -46 else 46)
	end
	local dx, dy = tx - a.x, ty - a.y
	inp.moveX = if dx > 6 then 1 elseif dx < -6 then -1 else 0
	inp.moveY = if dy > 6 then 1 elseif dy < -6 then -1 else 0
	local near = hypot(b.x - a.x, b.y - a.y) < a.radius + b.radius + 8
	m.raw[a].kick = near and math.random() < 0.25
	inp.kick = m.raw[a].kick
end

---------------------------------------------------------------------------
-- Passo da física (physicsStep do 1v1)
---------------------------------------------------------------------------
local function step(m: Match, dt: number)
	local w, ball = m.world, m.ball
	if m.phase ~= "playing" then
		for _, a in m.actors do
			a.vx, a.vy = 0, 0
		end
		return
	end
	local moves: { [PPlayer]: { number } } = {}
	for _, a in m.actors do
		local mem = m.memberOf[a]
		if mem.bot then
			botThink(m, a)
		end
		local inp = m.inputs[a]
		inp.aimAge += dt
		local mx, my = Physics.applyMovement(a, inp.moveX, inp.moveY)
		moves[a] = { mx, my }
	end
	for _, a in m.actors do
		local r = m.raw[a]
		local mv = moves[a]
		if r.power then
			r.power = false
			local id = equipped(m, a)
			if not id then
				notify(m, a, "Equipe um poder no inventário")
			elseif a.webSnareTimer > 0 then
				notify(m, a, "Preso na teia WEB! Aguarde liberar")
			elseif not Powers.apply(w, id, a) and a.powerCooldown > 0 then
				notify(m, a, string.format("Poder recarregando: %.1fs", a.powerCooldown))
			end
		end
		if r.pass then
			r.pass = false
			if not Powers.twoOneActive(w, a) then
				Powers.pass(w, a, mv[1], mv[2])
			end
		elseif r.kick and not Powers.twoOneActive(w, a) then
			Powers.kick(w, a, mv[1], mv[2])
		end
	end

	Powers.preStep(w, dt)
	for _, a in m.actors do
		Physics.updatePlayer(a, dt)
	end
	for _, a in m.actors do
		local inp = m.inputs[a]
		Physics.dribbleControl(a, ball, inp.moveX, inp.moveY, m.raw[a].kick, Powers.twoOneActive(w, a))
	end
	Powers.afterPlayers(w, false, dt)
	Physics.updateBall(ball)

	local all = m.actors
	for i = 1, #all do
		for j = i + 1, #all do
			Physics.resolveCircleCollision(all[i], all[j], C.restitutionPlayer)
		end
	end
	local airborne = ball.sombreroTimer > 0 and ball.elevation > 8
	for _, a in all do
		local holders = {}
		for _, h in all do
			if h ~= a and h.powerEffect == "phantom" then
				table.insert(holders, h)
			end
		end
		if a.ignoreBallCollisionFrames <= 0 and not Powers.skipTwoOneCollision(w, a) and not (airborne and ball.dribbleLockOwner == a) and Powers.shouldBallContact(w, a, holders) then
			Physics.resolveCircleCollision(a, ball, C.restitutionBall)
		end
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

	for _, a in all do
		if Physics.isBallControlledBy(a, ball) or hypot(ball.x - a.x, ball.y - a.y) <= a.radius + ball.radius + 2 then
			m.lastTouch = a
		end
	end

	-- checkGoal()
	local inMouth = ball.y >= G.topY and ball.y <= G.bottomY
	if inMouth and ball.x + ball.radius < P.left - 4 then
		onGoal(m, 2)
	elseif inMouth and ball.x - ball.radius > P.right + 4 then
		onGoal(m, 1)
	end

	-- prévia da curva para cada humano
	if m.tick % 3 == 0 then
		for _, a in all do
			local pv = m.preview[a]
			table.clear(pv)
			local near = hypot(ball.x - a.x, ball.y - a.y) <= a.radius + ball.radius + 54
			if a.powerEffect == "curve" and near and m.memberOf[a].player then
				local plan = Powers.curveSolution(w, a, false, nil)
				local pts = plan.points
				local stepN = math.max(1, math.floor(#pts / 12))
				table.insert(pv, 1)
				for k = 1, #pts, stepN do
					table.insert(pv, round1(pts[k].X))
					table.insert(pv, round1(pts[k].Y))
				end
			end
		end
	end
end

-- relógio, contagem regressiva, pausa de gol e gol de ouro
local function updateFlow(m: Match, dt: number)
	if m.phase == "countdown" then
		m.phaseTimer -= dt
		local n = math.ceil(m.phaseTimer)
		if n ~= m.countdownShown and n >= 0 then
			m.countdownShown = n
			fireAll(m, { type = "countdown", value = if n > 0 then tostring(n) else "JÁ!" })
		end
		if m.phaseTimer <= 0 then
			m.phase = "playing"
			task.delay(0.6, function()
				fireAll(m, { type = "countdown", value = nil })
			end)
		end
	elseif m.phase == "goal" then
		m.phaseTimer -= dt
		if m.phaseTimer <= 0 then
			fireAll(m, { type = "goalEnd" })
			startCountdown(m)
		end
	elseif m.phase == "playing" then
		m.time -= dt
		m.clockTimer += dt
		if m.clockTimer >= 1 then
			m.clockTimer = 0
			fireAll(m, scorePayload(m))
		end
		if m.time <= 0 then
			if m.overtime then
				finish(m, "Fim do gol de ouro sem gols: empate!", nil)
			elseif m.score[1] == m.score[2] then
				m.overtime = true
				m.time = GOLDEN_SECONDS
				fireAll(m, { type = "goal", text = "GOL DE OURO", mine = false })
				task.delay(1.2, function()
					fireAll(m, { type = "goalEnd" })
				end)
				fireAll(m, scorePayload(m))
				startCountdown(m)
			else
				local winner = if m.score[1] > m.score[2] then 1 else 2
				finish(m, "Fim do tempo: " .. m.members[winner].name .. " venceu!", winner)
			end
		end
	end
end

---------------------------------------------------------------------------
-- Estado enviado (mesmo formato do treino, para a Arena desenhar igual)
---------------------------------------------------------------------------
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

local function snapshot(m: Match, me: PPlayer): { number }
	local b = m.ball
	local tint = false
	for _, a in m.actors do
		if a.copyTintTimer > 0 then
			tint = true
		end
	end
	local bm = ballMode(b)
	local out = { m.tick, round1(b.x), round1(b.y), round1(b.vx), round1(b.vy), round1(b.elevation), bm + (if tint and bm > 0 then 100 else 0) }
	for _, a in m.actors do
		table.insert(out, round1(a.x))
		table.insert(out, round1(a.y))
		table.insert(out, if a.kickRingTimer > 0 then 1 else 0)
		table.insert(out, playerMode(a) + (if a.copyTintTimer > 0 then 100 else 0))
	end
	table.insert(out, #m.world.webTraps)
	for _, t in m.world.webTraps do
		table.insert(out, round1(t.x))
		table.insert(out, round1(t.y))
		table.insert(out, t.radius)
		table.insert(out, if t.triggered then 1 else 0)
	end
	local pv = m.preview[me]
	if pv and #pv > 0 then
		for _, v in pv do
			table.insert(out, v)
		end
	else
		table.insert(out, 0)
	end
	return out
end

local function sendHud(m: Match, a: PPlayer, force: boolean)
	local mem = m.memberOf[a]
	if not mem.player then
		return
	end
	local id = equipped(m, a)
	local status, fill, ready, active = Powers.hudState(m.world, a, id)
	local key = string.format("%s|%s|%.2f|%s|%s|%s", id or "", status, fill, tostring(ready), tostring(active), tostring(a.copiedPower))
	if force or key ~= m.lastHud[a] then
		m.lastHud[a] = key
		Remotes.event("SimHud"):FireClient(mem.player, {
			power = id,
			status = status,
			fill = fill,
			ready = ready,
			active = active,
			copied = a.copiedPower,
			copyTime = a.copyTimer,
		})
	end
end

---------------------------------------------------------------------------
-- API usada pelo RoomService
---------------------------------------------------------------------------
function MatchService.start(room: any, members: { Member }, theme: string, onOver: (any, any) -> ())
	local actors: { PPlayer } = {}
	local memberOf: { [PPlayer]: Member } = {}
	local actorOf: { [Player]: PPlayer } = {}
	local inputs: { [PPlayer]: Powers.Input } = {}
	local raw: { [PPlayer]: Raw } = {}
	local preview: { [PPlayer]: { number } } = {}
	for i, mem in members do
		local a = Physics.newPlayer(i, 0, 0, mem.player ~= nil, i == 1)
		actors[i] = a
		memberOf[a] = mem
		if mem.player then
			actorOf[mem.player] = a
		end
		inputs[a] = { moveX = 0, moveY = 0, aimX = nil, aimY = nil, aimAge = 999, kick = false }
		raw[a] = { kick = false, pass = false, power = false, count = 0, window = 0 }
		preview[a] = {}
	end
	local ball = Physics.newBall(P.centerX, P.centerY)
	local m: Match
	local world = Powers.newWorld({ actors[1] }, { actors[2] }, actors[1], ball, false, function(actor: PPlayer, message: string)
		notify(m, actor, message)
	end)
	world.inputs = inputs
	m = {
		room = room,
		members = members,
		actors = actors,
		memberOf = memberOf,
		actorOf = actorOf,
		ball = ball,
		world = world,
		inputs = inputs,
		raw = raw,
		phase = "countdown",
		phaseTimer = COUNTDOWN,
		countdownShown = -1,
		time = MATCH_SECONDS,
		overtime = false,
		score = { 0, 0 },
		accumulator = 0,
		sendTimer = 0,
		hudTimer = 0,
		clockTimer = 0,
		events = {},
		tick = 0,
		preview = preview,
		lastHud = {},
		lastTouch = nil,
		goalsBy = {},
		onOver = onOver,
	}
	table.insert(matches, m)
	for pl in actorOf do
		matchOfPlayer[pl] = m
	end
	startCountdown(m)
	-- aviso de início, elenco para a Arena e placar zerado
	eachPlayer(m, function(pl, a)
		local meIndex = table.find(actors, a) :: number
		local roster = {}
		for i, mem in members do
			roster[i] = { name = mem.name, color = mem.color, number = mem.number, team = if i == 1 then "home" else "away" }
		end
		Remotes.event("SimRoster"):FireClient(pl, { me = meIndex, players = roster })
		Remotes.event("MatchEvent"):FireClient(pl, {
			type = "start",
			theme = theme,
			you = meIndex,
			homeName = members[1].name,
			awayName = members[2].name,
			homeColor = members[1].color,
			awayColor = members[2].color,
		})
		sendHud(m, a, true)
	end)
	fireAll(m, scorePayload(m))
	return m
end

-- jogador saiu no meio da partida: o outro vence por W.O.
function MatchService.leave(player: Player)
	local m = matchOfPlayer[player]
	if not m then
		return
	end
	matchOfPlayer[player] = nil
	local a = m.actorOf[player]
	if a and m.phase ~= "over" then
		local idx = table.find(m.actors, a) :: number
		m.memberOf[a].player = nil
		finish(m, m.members[idx].name .. " saiu da partida. Vitória por W.O.!", 3 - idx)
	end
end

function MatchService.isPlaying(player: Player): boolean
	local m = matchOfPlayer[player]
	return m ~= nil and m.phase ~= "over"
end

function MatchService.stop(m: any)
	local idx = table.find(matches, m)
	if idx then
		table.remove(matches, idx)
	end
	for pl, mm in matchOfPlayer do
		if mm == m then
			matchOfPlayer[pl] = nil
		end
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

local function onInput(player: Player, moveX: any, moveY: any, kick: any, pass: any, power: any, aimX: any, aimY: any)
	local m = matchOfPlayer[player]
	if not m then
		return
	end
	local a = m.actorOf[player]
	if not a then
		return
	end
	local r = m.raw[a]
	local now = os.clock()
	if now - r.window > 1 then
		r.window = now
		r.count = 0
	end
	r.count += 1
	if r.count > MAX_INPUTS_PER_SECOND then
		return
	end
	local mx, my = axis(moveX), axis(moveY)
	if mx == nil or my == nil or typeof(kick) ~= "boolean" or typeof(pass) ~= "boolean" or (power ~= nil and typeof(power) ~= "boolean") then
		return
	end
	local inp = m.inputs[a]
	inp.moveX, inp.moveY, inp.kick = mx, my, kick
	r.kick = kick
	if pass and m.phase == "playing" then
		r.pass = true
	end
	if power == true and m.phase == "playing" then
		r.power = true
	end
	local ax, ay = finiteIn(aimX, -100, 1100), finiteIn(aimY, -100, 700)
	if ax and ay then
		inp.aimX, inp.aimY, inp.aimAge = ax, ay, 0
	end
end

function MatchService.init()
	Remotes.event("SimInput").OnServerEvent:Connect(onInput)
	Players.PlayerRemoving:Connect(MatchService.leave)
	RunService.Heartbeat:Connect(function(dt: number)
		local frame = math.min(dt, 0.1)
		for _, m in table.clone(matches) do
			Physics.emit = function(kind: string, data: { [string]: any })
				if #m.events < 60 then
					local copy = table.clone(data)
					if typeof(copy.x) == "number" then
						copy.x = round1(copy.x)
						copy.y = round1(copy.y)
					end
					copy.k = kind
					table.insert(m.events, copy)
				end
			end
			updateFlow(m, frame)
			m.accumulator += frame
			while m.accumulator >= Physics.DT do
				step(m, Physics.DT)
				m.tick += 1
				m.accumulator -= Physics.DT
			end
			Physics.emit = function() end
			m.sendTimer += frame
			if m.sendTimer >= SEND_INTERVAL then
				m.sendTimer = 0
				local events = m.events
				m.events = {}
				eachPlayer(m, function(pl, a)
					Remotes.unreliable("SimState"):FireClient(pl, snapshot(m, a))
					if #events > 0 then
						Remotes.event("SimEvent"):FireClient(pl, events)
					end
				end)
			end
			m.hudTimer += frame
			if m.hudTimer >= HUD_INTERVAL then
				m.hudTimer = 0
				for _, a in m.actors do
					sendHud(m, a, false)
				end
			end
		end
	end)
end

return MatchService
