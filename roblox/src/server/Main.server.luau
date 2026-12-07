--!strict
-- Inicialização do servidor do LitoBall
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Remotes = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Remotes"))
Remotes.init()

local ProfileService = require(script.Parent:WaitForChild("ProfileService"))
local RemoteGateway = require(script.Parent:WaitForChild("RemoteGateway"))

ProfileService.init()
RemoteGateway.init()
