--!strict
-- Salas online no estilo "lista de servidores": cada jogador pode criar a própria sala
-- (nome, senha opcional, estádio) e os outros entram por uma lista. A sala vive no servidor
-- de quem criou; salas de outros servidores aparecem pela MemoryStore e a entrada é por teleporte.
local Players = game:GetService("Players")
local HttpService = game:GetService("HttpService")
local MemoryStoreService = game:GetService("MemoryStoreService")
local TeleportService = game:GetService("TeleportService")
local TextService = game:GetService("TextService")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Catalog = require(Shared:WaitForChild("Catalog"))
local Remotes = require(Shared:WaitForChild("Remotes"))
local Types = require(Shared:WaitForChild("Types"))
local ProfileService = require(script.Parent:WaitForChild("ProfileService"))
local MatchService = require(script.Parent:WaitForChild("MatchService"))
local TrainingService = require(script.Parent:WaitForChild("TrainingService"))

type Result = Types.Result

local RoomService = {}

local MAX_PLAYERS = 2 -- 1v1
local PUBLISH_EVERY = 10
local LISTING_TTL = 40

export type Room = {
	id: string,
	name: string,
	password: string,
	theme: string,
	mode: string,
	host: Player?,
	members: { MatchService.Member },
	ready: { [Player]: boolean },
	match: any?,
	state: string, -- "waiting" | "playing"
	created: number,
}

local rooms: { [string]: Room } = {}
local roomOf: { [Player]: Room } = {}

local listing: MemoryStoreSortedMap? = nil
pcall(function()
	listing = MemoryStoreService:GetSortedMap("LitoBallSalas")
end)

local function isLiveServer(): boolean
	return game.JobId ~= "" and not RunService:IsStudio()
end

local function memberOfPlayer(room: Room, player: Player): (MatchService.Member?, number?)
	for i, m in room.members do
		if m.player == player then
			return m, i
		end
	end
	return nil, nil
end

local function publicInfo(room: Room)
	local players = {}
	for _, m in room.members do
		table.insert(players, { name = m.name, color = m.color, host = m.player ~= nil and m.player == room.host, bot = m.bot })
	end
	return {
		id = room.id,
		name = room.name,
		theme = room.theme,
		mode = room.mode,
		locked = room.password ~= "",
		count = #room.members,
		max = MAX_PLAYERS,
		state = room.state,
		players = players,
	}
end

-- avisa os jogadores da sala (tela de espera)
local function broadcast(room: Room)
	local info = publicInfo(room)
	for _, m in room.members do
		if m.player and m.player.Parent then
			Remotes.event("RoomUpdate"):FireClient(m.player, info)
		end
	end
end

local function publish(room: Room)
	if not listing or not isLiveServer() then
		return
	end
	local info = publicInfo(room)
	local value = {
		name = info.name,
		theme = info.theme,
		mode = info.mode,
		locked = info.locked,
		count = info.count,
		max = info.max,
		state = info.state,
		jobId = game.JobId,
		placeId = game.PlaceId,
		id = room.id,
	}
	task.spawn(function()
		pcall(function()
			(listing :: MemoryStoreSortedMap):SetAsync(game.JobId .. ":" .. room.id, value, LISTING_TTL)
		end)
	end)
end

local function unpublish(room: Room)
	if not listing or not isLiveServer() then
		return
	end
	task.spawn(function()
		pcall(function()
			(listing :: MemoryStoreSortedMap):RemoveAsync(game.JobId .. ":" .. room.id)
		end)
	end)
end

local function filterName(player: Player, raw: string): string?
	local ok, res = pcall(function()
		local f = TextService:FilterStringAsync(raw, player.UserId)
		return f:GetNonChatStringForBroadcastAsync()
	end)
	if not ok then
		return nil
	end
	return res
end

local function newMember(player: Player): MatchService.Member
	local p = ProfileService.get(player)
	return {
		player = player,
		name = if p and p.name ~= "" then p.name else player.DisplayName,
		color = if p then p.color else "#2b70f6",
		number = if p then p.number else 10,
		bot = false,
	}
end

local function closeRoom(room: Room)
	if room.match then
		MatchService.stop(room.match)
		room.match = nil
	end
	rooms[room.id] = nil
	unpublish(room)
end

local onMatchOver: (any, any) -> ()

local function startMatch(room: Room)
	if room.state == "playing" or #room.members < MAX_PLAYERS then
		return
	end
	room.state = "playing"
	table.clear(room.ready)
	-- a camisa do visitante não pode ter a mesma cor do mandante
	local home, away = room.members[1], room.members[2]
	local members = { table.clone(home), table.clone(away) }
	if members[1].color == members[2].color then
		members[2].color = "#e53935"
	end
	room.match = MatchService.start(room, members, room.theme, onMatchOver)
	broadcast(room)
	publish(room)
end

onMatchOver = function(m: any, _winner: any)
	local room = m.room :: Room
	task.delay(0.2, function()
		MatchService.stop(m)
		if rooms[room.id] then
			room.match = nil
			room.state = "waiting"
			-- quem saiu durante a partida deixa a sala
			for i = #room.members, 1, -1 do
				local mem = room.members[i]
				if not mem.bot and (not mem.player or not mem.player.Parent or roomOf[mem.player :: Player] ~= room) then
					table.remove(room.members, i)
				end
			end
			if #room.members == 0 then
				closeRoom(room)
				return
			end
			broadcast(room)
			publish(room)
		end
	end)
end

local function addToRoom(room: Room, player: Player)
	TrainingService.stop(player)
	table.insert(room.members, newMember(player))
	roomOf[player] = room
	broadcast(room)
	publish(room)
	if #room.members >= MAX_PLAYERS then
		task.delay(1.2, function()
			if rooms[room.id] and #room.members >= MAX_PLAYERS then
				startMatch(room)
			end
		end)
	end
end

function RoomService.leave(player: Player): Result
	local room = roomOf[player]
	if not room then
		return { ok = true }
	end
	roomOf[player] = nil
	MatchService.leave(player)
	local _, idx = memberOfPlayer(room, player)
	if idx and room.state ~= "playing" then
		table.remove(room.members, idx)
	end
	if room.host == player then
		room.host = nil
		for _, m in room.members do
			if m.player and m.player.Parent then
				room.host = m.player
				break
			end
		end
	end
	local humans = 0
	for _, m in room.members do
		if m.player and m.player.Parent and roomOf[m.player :: Player] == room then
			humans += 1
		end
	end
	if humans == 0 then
		closeRoom(room)
	else
		broadcast(room)
		publish(room)
	end
	return { ok = true }
end

---------------------------------------------------------------------------
-- Pedidos do cliente (passam pelo RemoteGateway, que limita a frequência)
---------------------------------------------------------------------------
function RoomService.create(player: Player, name: any, password: any, theme: any): Result
	if typeof(name) ~= "string" or typeof(password) ~= "string" or typeof(theme) ~= "string" then
		return { ok = false, message = "Pedido inválido" }
	end
	name = string.gsub(name, "^%s+", "")
	name = string.gsub(name, "%s+$", "")
	if #name < 3 or utf8.len(name) == nil or (utf8.len(name) :: number) > 24 then
		return { ok = false, message = "O nome da sala precisa ter de 3 a 24 letras" }
	end
	if #password > 16 or utf8.len(password) == nil then
		return { ok = false, message = "A senha pode ter no máximo 16 caracteres" }
	end
	if Catalog.find(Catalog.PitchThemes, theme) == nil then
		return { ok = false, message = "Estádio inválido" }
	end
	if roomOf[player] then
		RoomService.leave(player)
	end
	local filtered = filterName(player, name)
	if not filtered then
		return { ok = false, message = "Não foi possível conferir o nome agora. Tente de novo." }
	end
	local room: Room = {
		id = string.sub(HttpService:GenerateGUID(false), 1, 8),
		name = filtered,
		password = password,
		theme = theme,
		mode = "1v1",
		host = player,
		members = {},
		ready = {},
		match = nil,
		state = "waiting",
		created = os.time(),
	}
	rooms[room.id] = room
	addToRoom(room, player)
	return { ok = true, room = publicInfo(room) } :: any
end

function RoomService.join(player: Player, key: any, password: any): Result
	if typeof(key) ~= "string" or #key > 80 then
		return { ok = false, message = "Sala inválida" }
	end
	if password ~= nil and (typeof(password) ~= "string" or #password > 16) then
		return { ok = false, message = "Senha inválida" }
	end
	local pw = (password or "") :: string
	local jobId, id = string.match(key, "^(.*):([%w%-]+)$")
	if jobId and jobId ~= "" and jobId ~= game.JobId then
		-- sala de outro servidor: teleporta e entra na chegada (a senha é conferida lá)
		local ok, err = pcall(function()
			local options = Instance.new("TeleportOptions")
			options.ServerInstanceId = jobId
			options:SetTeleportData({ litoRoom = id, litoPassword = pw })
			TeleportService:TeleportAsync(game.PlaceId, { player }, options)
		end)
		if not ok then
			warn("[RoomService] teleporte falhou:", err)
			return { ok = false, message = "Não foi possível ir para o servidor dessa sala" }
		end
		return { ok = true, message = "Indo para o servidor da sala..." }
	end
	local room = rooms[id or key]
	if not room then
		return { ok = false, message = "Essa sala não existe mais" }
	end
	if roomOf[player] == room then
		return { ok = true, room = publicInfo(room) } :: any
	end
	if room.password ~= "" and room.password ~= pw then
		return { ok = false, message = "Senha incorreta" }
	end
	if #room.members >= MAX_PLAYERS or room.state == "playing" then
		return { ok = false, message = "A sala está cheia" }
	end
	if roomOf[player] then
		RoomService.leave(player)
	end
	addToRoom(room, player)
	return { ok = true, room = publicInfo(room) } :: any
end

-- lista: salas deste servidor + salas de outros servidores (MemoryStore)
function RoomService.list(player: Player): Result
	local out = {}
	for _, room in rooms do
		local info = publicInfo(room)
		table.insert(out, {
			key = room.id,
			name = info.name,
			theme = info.theme,
			mode = info.mode,
			locked = info.locked,
			count = info.count,
			max = info.max,
			state = info.state,
			here = true,
		})
	end
	if listing and isLiveServer() then
		local ok, items = pcall(function()
			return (listing :: MemoryStoreSortedMap):GetRangeAsync(Enum.SortDirection.Descending, 100)
		end)
		if ok and typeof(items) == "table" then
			for _, item in items :: { any } do
				local v = item.value
				if typeof(v) == "table" and v.jobId ~= game.JobId then
					table.insert(out, {
						key = item.key,
						name = tostring(v.name),
						theme = tostring(v.theme),
						mode = tostring(v.mode),
						locked = v.locked == true,
						count = tonumber(v.count) or 0,
						max = tonumber(v.max) or MAX_PLAYERS,
						state = tostring(v.state),
						here = false,
					})
				end
			end
		end
	end
	table.sort(out, function(a, b)
		if a.state ~= b.state then
			return a.state == "waiting"
		end
		return a.name < b.name
	end)
	local mine = roomOf[player]
	return { ok = true, rooms = out, myRoom = if mine then publicInfo(mine) else nil } :: any
end

function RoomService.ready(player: Player): Result
	local room = roomOf[player]
	if not room then
		return { ok = false, message = "Você não está em uma sala" }
	end
	if room.state == "playing" then
		return { ok = false, message = "A partida já está em andamento" }
	end
	room.ready[player] = true
	broadcast(room)
	local all = #room.members >= MAX_PLAYERS
	for _, m in room.members do
		if m.player and not room.ready[m.player :: Player] then
			all = false
		end
	end
	if all then
		startMatch(room)
	end
	return { ok = true, room = publicInfo(room) } :: any
end

function RoomService.roomOf(player: Player): Room?
	return roomOf[player]
end

-- Só no Studio: coloca um adversário controlado pelo computador na sala (para testar sozinho)
function RoomService.addBot(player: Player): Result
	if not RunService:IsStudio() then
		return { ok = false, message = "Disponível só no Studio" }
	end
	local room = roomOf[player]
	if not room then
		return { ok = false, message = "Você não está em uma sala" }
	end
	if #room.members >= MAX_PLAYERS or room.state == "playing" then
		return { ok = false, message = "A sala já está cheia" }
	end
	table.insert(room.members, { player = nil, name = "Robô de Teste", color = "#e53935", number = 9, bot = true })
	broadcast(room)
	task.delay(1.2, function()
		if rooms[room.id] then
			startMatch(room)
		end
	end)
	return { ok = true, room = publicInfo(room) } :: any
end

function RoomService.init()
	Players.PlayerRemoving:Connect(function(player)
		RoomService.leave(player)
	end)
	-- chegada por teleporte: entra direto na sala escolhida na lista
	local function onArrive(player: Player)
		local data = player:GetJoinData()
		local td = data and data.TeleportData
		if typeof(td) == "table" and typeof(td.litoRoom) == "string" then
			task.delay(2, function()
				if not player.Parent then
					return
				end
				local res = RoomService.join(player, td.litoRoom, td.litoPassword)
				Remotes.event("SimNotice"):FireClient(player, if res.ok then "Você entrou na sala!" else (res.message or "Não foi possível entrar na sala"))
			end)
		end
	end
	Players.PlayerAdded:Connect(onArrive)
	for _, p in Players:GetPlayers() do
		onArrive(p)
	end
	-- mantém a lista global viva
	task.spawn(function()
		while true do
			task.wait(PUBLISH_EVERY)
			for _, room in rooms do
				publish(room)
			end
		end
	end)
end

return RoomService
