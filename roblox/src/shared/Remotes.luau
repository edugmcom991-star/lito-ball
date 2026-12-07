--!strict
-- Definição única dos remotes. O servidor cria; o cliente espera.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Remotes = {}

Remotes.Functions = {
	"GetProfile", -- () -> Profile
	"UpdateProfile", -- (ProfilePatch) -> Result
	"ShopAction", -- (action: "buy"|"equip"|"unequip", category: string, itemId: string) -> Result
	"ClaimMission", -- (tab: string, missionId: string) -> Result
	"RequestPlay", -- (mode: string, pitchTheme: string) -> Result
	"LeaveMatch", -- () -> Result
	"ResetTraining", -- () -> Result
	"ListRooms", -- () -> { rooms, myRoom }
	"CreateRoom", -- (nome, senha, estádio) -> Result
	"JoinRoom", -- (chave, senha) -> Result
	"LeaveRoom", -- () -> Result
	"RoomReady", -- () -> Result (jogar de novo na mesma sala)
	"AddTestBot", -- () -> Result (só no Studio)
}

Remotes.Events = {
	"ProfileChanged", -- servidor -> cliente: Profile
	"SimInput", -- cliente -> servidor: (moveX, moveY, kick, pass, power, aimX?, aimY?)
	"SimNotice", -- servidor -> cliente: aviso curto (texto)
	"SimEvent", -- servidor -> cliente: lista de efeitos { k = "spark"|"sound"|"pistol"|"speedster", ... }
	"SimHud", -- servidor -> cliente: { power, status, fill, ready, active, copied, copyTime } da barra de poder
	"SimRoster", -- servidor -> cliente: { me, players = { name, color, number, team } }
	"RoomUpdate", -- servidor -> cliente: estado da sala de espera
	"MatchEvent", -- servidor -> cliente: início, placar, contagem, gol e fim da partida online
}

-- Eventos não confiáveis (podem perder pacotes): estado da simulação ~30x/s
Remotes.Unreliable = {
	"SimState", -- servidor -> cliente: { tick, bx, by, bvx, bvy, (x, y, anel) por jogador }
}

local FOLDER_NAME = "Remotes"

local function folder(): Folder
	if RunService:IsServer() then
		local f = ReplicatedStorage:FindFirstChild(FOLDER_NAME)
		if not f then
			local nf = Instance.new("Folder")
			nf.Name = FOLDER_NAME
			for _, name in Remotes.Functions do
				local rf = Instance.new("RemoteFunction")
				rf.Name = name
				rf.Parent = nf
			end
			for _, name in Remotes.Events do
				local re = Instance.new("RemoteEvent")
				re.Name = name
				re.Parent = nf
			end
			for _, name in Remotes.Unreliable do
				local ue = Instance.new("UnreliableRemoteEvent")
				ue.Name = name
				ue.Parent = nf
			end
			nf.Parent = ReplicatedStorage
			f = nf
		end
		return f :: Folder
	end
	return ReplicatedStorage:WaitForChild(FOLDER_NAME) :: Folder
end

function Remotes.fn(name: string): RemoteFunction
	return folder():WaitForChild(name) :: RemoteFunction
end

function Remotes.event(name: string): RemoteEvent
	return folder():WaitForChild(name) :: RemoteEvent
end

function Remotes.unreliable(name: string): UnreliableRemoteEvent
	return folder():WaitForChild(name) :: UnreliableRemoteEvent
end

function Remotes.init()
	folder()
end

return Remotes
