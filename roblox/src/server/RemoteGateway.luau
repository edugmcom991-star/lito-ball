--!strict
-- Única porta de entrada dos pedidos do cliente: valida tipo, valores e frequência.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TextService = game:GetService("TextService")
local Players = game:GetService("Players")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Catalog = require(Shared:WaitForChild("Catalog"))
local Types = require(Shared:WaitForChild("Types"))
local Remotes = require(Shared:WaitForChild("Remotes"))
local ProfileService = require(script.Parent:WaitForChild("ProfileService"))
local TrainingService = require(script.Parent:WaitForChild("TrainingService"))
local RoomService = require(script.Parent:WaitForChild("RoomService"))

type Result = Types.Result

local RemoteGateway = {}

-- Limite simples por jogador e por remote: no máximo `limit` chamadas a cada `window` segundos
local RATE = { limit = 8, window = 2 }
local hits: { [Player]: { [string]: { number } } } = {}

local function allowed(player: Player, remote: string): boolean
	local byPlayer = hits[player]
	if not byPlayer then
		byPlayer = {}
		hits[player] = byPlayer
	end
	local list = byPlayer[remote]
	if not list then
		list = {}
		byPlayer[remote] = list
	end
	local now = os.clock()
	local i = 1
	while i <= #list do
		if now - list[i] > RATE.window then
			table.remove(list, i)
		else
			i += 1
		end
	end
	if #list >= RATE.limit then
		return false
	end
	table.insert(list, now)
	return true
end

local function isHexColor(s: string): boolean
	return string.match(s, "^#%x%x%x%x%x%x$") ~= nil
end

local function contains(list: { string }, v: string): boolean
	return table.find(list, v) ~= nil
end

-- Nome visível para outros jogadores: precisa passar pelo filtro de texto do Roblox
local function filterName(player: Player, raw: string): string?
	local trimmed = string.sub(string.gsub(raw, "^%s+", ""), 1, 60)
	trimmed = (string.gsub(trimmed, "%s+$", ""))
	if utf8.len(trimmed) == nil then
		return nil
	end
	local len = utf8.len(trimmed) :: number
	if len < 1 then
		return nil
	end
	if len > 14 then
		trimmed = string.sub(trimmed, 1, (utf8.offset(trimmed, 15) :: number) - 1)
	end
	local ok, filtered = pcall(function()
		local result = TextService:FilterStringAsync(trimmed, player.UserId, Enum.TextFilterContext.PublicChat)
		return result:GetNonChatStringForBroadcastAsync()
	end)
	if not ok then
		return nil
	end
	return filtered
end

local function updateProfile(player: Player, patch: any): Result
	if typeof(patch) ~= "table" then
		return { ok = false, message = "Pedido inválido" }
	end
	local profile = ProfileService.get(player)
	if not profile then
		return { ok = false, message = "Perfil não carregado" }
	end

	-- Valida tudo primeiro; só aplica se todos os campos forem válidos
	local nextValues: { [string]: any } = {}
	for key, value in patch do
		if key == "name" then
			if typeof(value) ~= "string" then
				return { ok = false, message = "Nome inválido" }
			end
			local name = filterName(player, value)
			if not name then
				return { ok = false, message = "Nome inválido" }
			end
			nextValues.name = name
		elseif key == "nationality" then
			if typeof(value) ~= "string" or not Catalog.hasNationality(value) then
				return { ok = false, message = "Nacionalidade inválida" }
			end
			nextValues.nationality = value
		elseif key == "position" then
			if typeof(value) ~= "string" or Catalog.find(Catalog.Positions, value) == nil then
				return { ok = false, message = "Posição inválida" }
			end
			nextValues.position = value
		elseif key == "equippedAvatar" then
			if typeof(value) ~= "string" or not contains(profile.ownedAvatars, value) then
				return { ok = false, message = "Foto não adquirida" }
			end
			nextValues.equippedAvatar = value
		elseif key == "color" then
			if typeof(value) ~= "string" or not isHexColor(value) then
				return { ok = false, message = "Cor inválida" }
			end
			nextValues.color = string.lower(value)
		elseif key == "number" then
			if typeof(value) ~= "number" or value ~= value or value % 1 ~= 0 or value < 1 or value > 99 then
				return { ok = false, message = "Número de 1 a 99" }
			end
			nextValues.number = value
		elseif key == "pitchTheme" then
			if typeof(value) ~= "string" or Catalog.find(Catalog.PitchThemes, value) == nil then
				return { ok = false, message = "Estádio inválido" }
			end
			nextValues.pitchTheme = value
		elseif key == "volume" then
			if typeof(value) ~= "number" or value ~= value or value < 0 or value > 100 then
				return { ok = false, message = "Volume inválido" }
			end
			nextValues.volume = math.floor(value)
		elseif key == "muted" or key == "profileConfigured" then
			if typeof(value) ~= "boolean" then
				return { ok = false, message = "Valor inválido" }
			end
			nextValues[key] = value
		else
			return { ok = false, message = "Campo desconhecido" }
		end
	end

	for key, value in nextValues do
		(profile :: any)[key] = value
	end
	ProfileService.replicate(player)
	return { ok = true }
end

local SHOP_CATEGORIES = { shirts = true, powers = true, cards = true, avatars = true }

-- Loja/inventário: o servidor valida o pedido, o preço e a posse do item.
local function shopAction(player: Player, action: any, category: any, itemId: any): Result
	if typeof(action) ~= "string" or typeof(category) ~= "string" or typeof(itemId) ~= "string" then
		return { ok = false, message = "Pedido inválido" }
	end
	if action ~= "buy" and action ~= "equip" and action ~= "unequip" then
		return { ok = false, message = "Ação inválida" }
	end
	if not SHOP_CATEGORIES[category] then
		return { ok = false, message = "Categoria inválida" }
	end
	-- Etapa 3: poderes já podem ser comprados e equipados (o resto da loja vem na etapa 5)
	if category ~= "powers" then
		return { ok = false, message = "Esta parte da loja será ativada em breve" }
	end
	local item = Catalog.find(Catalog.Powers, itemId)
	local profile = ProfileService.get(player)
	if not item or not profile then
		return { ok = false, message = "Item inválido" }
	end
	local owned = contains(profile.ownedPowers, item.id)
	if action == "buy" then
		if owned then
			return { ok = false, message = "Você já tem este poder" }
		end
		if profile.coins < item.price then
			return { ok = false, message = "Moedas insuficientes" }
		end
		profile.coins -= item.price
		table.insert(profile.ownedPowers, item.id)
		profile.equippedPower = item.id
		ProfileService.replicate(player)
		TrainingService.refreshHud(player)
		return { ok = true, message = item.name .. " comprado e equipado!" }
	elseif action == "equip" then
		if not owned then
			return { ok = false, message = "Compre o poder antes de equipar" }
		end
		profile.equippedPower = item.id
	else
		if profile.equippedPower ~= item.id then
			return { ok = false, message = "Este poder não está equipado" }
		end
		profile.equippedPower = nil
	end
	ProfileService.replicate(player)
	TrainingService.refreshHud(player)
	return { ok = true }
end

local function claimMission(player: Player, tab: any, missionId: any): Result
	if typeof(tab) ~= "string" or typeof(missionId) ~= "string" or Catalog.Missions[tab] == nil then
		return { ok = false, message = "Pedido inválido" }
	end
	return { ok = false, message = "Missões serão ativadas em breve" }
end

local function requestPlay(player: Player, mode: any, pitchTheme: any): Result
	if typeof(mode) ~= "string" or Catalog.find(Catalog.Modes, mode) == nil then
		return { ok = false, message = "Modo inválido" }
	end
	if typeof(pitchTheme) ~= "string" or Catalog.find(Catalog.PitchThemes, pitchTheme) == nil then
		return { ok = false, message = "Estádio inválido" }
	end
	local profile = ProfileService.get(player)
	if profile then
		profile.pitchTheme = pitchTheme
		ProfileService.replicate(player)
	end
	if mode ~= "training" then
		return { ok = false, message = "Partidas 1v1 a 5v5 chegam na etapa 4. Teste o Treino Livre!" }
	end
	RoomService.leave(player)
	TrainingService.start(player)
	return { ok = true }
end

local function leaveMatch(player: Player): Result
	TrainingService.stop(player)
	return { ok = true }
end

local function resetTraining(player: Player): Result
	if not TrainingService.reset(player) then
		return { ok = false, message = "Nenhum treino em andamento" }
	end
	return { ok = true }
end

local function guard(name: string, handler: (Player, ...any) -> Result)
	Remotes.fn(name).OnServerInvoke = function(player: Player, ...: any): Result
		if not allowed(player, name) then
			return { ok = false, message = "Muitos pedidos, aguarde" }
		end
		local ok, result = pcall(handler, player, ...)
		if not ok then
			warn("[RemoteGateway]", name, result)
			return { ok = false, message = "Erro no servidor" }
		end
		return result
	end
end

function RemoteGateway.init()
	Remotes.fn("GetProfile").OnServerInvoke = function(player: Player)
		if not allowed(player, "GetProfile") then
			return nil
		end
		local profile = ProfileService.get(player)
		while not profile and player.Parent do
			task.wait(0.1)
			profile = ProfileService.get(player)
		end
		return profile
	end
	guard("UpdateProfile", updateProfile)
	guard("ShopAction", shopAction)
	guard("ClaimMission", claimMission)
	guard("RequestPlay", requestPlay)
	guard("LeaveMatch", leaveMatch)
	guard("ResetTraining", resetTraining)
	guard("ListRooms", function(player: Player)
		return RoomService.list(player)
	end)
	guard("CreateRoom", RoomService.create)
	guard("JoinRoom", RoomService.join)
	guard("LeaveRoom", function(player: Player)
		return RoomService.leave(player)
	end)
	guard("RoomReady", function(player: Player)
		return RoomService.ready(player)
	end)
	guard("AddTestBot", function(player: Player)
		return RoomService.addBot(player)
	end)
	Players.PlayerRemoving:Connect(function(player)
		hits[player] = nil
	end)
end

return RemoteGateway
