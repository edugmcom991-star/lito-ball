--!strict
-- Estado autoritativo dos perfis (memória). DataStore entra na etapa 5.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Catalog = require(Shared:WaitForChild("Catalog"))
local Types = require(Shared:WaitForChild("Types"))
local Remotes = require(Shared:WaitForChild("Remotes"))

type Profile = Types.Profile

local ProfileService = {}

local profiles: { [Player]: Profile } = {}

local function emptyBucket(): Types.MissionBucket
	return { progress = {}, claimed = {} }
end

local function defaultProfile(player: Player): Profile
	return {
		coins = Catalog.WELCOME_BONUS,
		name = "Lito",
		nationality = "BR",
		position = "ATA",
		color = "#2b70f6",
		number = 10,
		pitchTheme = "classic",
		profileConfigured = false,
		volume = 70,
		muted = false,
		kickKey = "Space",
		powerKey = "Q",
		ownedShirts = {},
		ownedPowers = {},
		ownedCards = { "card_gold" },
		ownedAvatars = { "pfp_default" },
		equippedShirt = "classic",
		equippedPower = nil,
		equippedCard = "card_gold",
		equippedAvatar = "pfp_default",
		career = { goals = 0, matches = 0, assists = 0, tackles = 0, saves = 0 },
		missions = { daily = emptyBucket(), weekly = emptyBucket(), lifetime = emptyBucket() },
	}
end

function ProfileService.get(player: Player): Profile?
	return profiles[player]
end

-- Envia uma cópia do perfil ao dono (cliente só exibe)
function ProfileService.replicate(player: Player)
	local profile = profiles[player]
	if profile then
		Remotes.event("ProfileChanged"):FireClient(player, profile)
	end
end

function ProfileService.load(player: Player): Profile
	local profile = defaultProfile(player)
	profiles[player] = profile
	return profile
end

function ProfileService.release(player: Player)
	profiles[player] = nil
end

function ProfileService.init()
	Players.PlayerAdded:Connect(function(player)
		ProfileService.load(player)
	end)
	for _, player in Players:GetPlayers() do
		if not profiles[player] then
			ProfileService.load(player)
		end
	end
	Players.PlayerRemoving:Connect(ProfileService.release)
end

return ProfileService
