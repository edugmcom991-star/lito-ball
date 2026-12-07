--!strict
-- Inicialização do servidor do LitoBall
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")

-- O jogo é 2D na interface: sem personagem 3D (WASD e Espaço ficam livres para o LitoBall)
Players.CharacterAutoLoads = false

local Remotes = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Remotes"))
Remotes.init()

local ProfileService = require(script.Parent:WaitForChild("ProfileService"))
local RemoteGateway = require(script.Parent:WaitForChild("RemoteGateway"))
local TrainingService = require(script.Parent:WaitForChild("TrainingService"))
local MatchService = require(script.Parent:WaitForChild("MatchService"))
local RoomService = require(script.Parent:WaitForChild("RoomService"))

ProfileService.init()
RemoteGateway.init()
TrainingService.init()
MatchService.init()
RoomService.init()
