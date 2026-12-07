--!strict
-- Cópia local (somente leitura) do perfil mantido pelo servidor + pedidos ao servidor
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Remotes = require(Shared:WaitForChild("Remotes"))
local Types = require(Shared:WaitForChild("Types"))

local State = {}

State.profile = (nil :: any) :: Types.Profile
local changed = Instance.new("BindableEvent")
State.Changed = changed.Event

-- Estado só de interface (não vai ao servidor)
State.ui = {
	matchRunning = false,
	mode = "match",
	shopCategory = "shirts",
	missionTab = "daily",
}

function State.init()
	State.profile = Remotes.fn("GetProfile"):InvokeServer()
	Remotes.event("ProfileChanged").OnClientEvent:Connect(function(profile: Types.Profile)
		State.profile = profile
		changed:Fire(profile)
	end)
end

function State.update(patch: Types.ProfilePatch): Types.Result
	local ok, res = pcall(function()
		return Remotes.fn("UpdateProfile"):InvokeServer(patch)
	end)
	if not ok or typeof(res) ~= "table" then
		return { ok = false, message = "Sem conexão com o servidor" }
	end
	return res
end

function State.shop(action: string, category: string, itemId: string): Types.Result
	local ok, res = pcall(function()
		return Remotes.fn("ShopAction"):InvokeServer(action, category, itemId)
	end)
	if not ok or typeof(res) ~= "table" then
		return { ok = false, message = "Sem conexão com o servidor" }
	end
	return res
end

function State.claim(tab: string, missionId: string): Types.Result
	local ok, res = pcall(function()
		return Remotes.fn("ClaimMission"):InvokeServer(tab, missionId)
	end)
	if not ok or typeof(res) ~= "table" then
		return { ok = false, message = "Sem conexão com o servidor" }
	end
	return res
end

function State.call(name: string): Types.Result
	local ok, res = pcall(function()
		return Remotes.fn(name):InvokeServer()
	end)
	if not ok or typeof(res) ~= "table" then
		return { ok = false, message = "Sem conexão com o servidor" }
	end
	return res
end

function State.play(mode: string, pitchTheme: string): Types.Result
	local ok, res = pcall(function()
		return Remotes.fn("RequestPlay"):InvokeServer(mode, pitchTheme)
	end)
	if not ok or typeof(res) ~= "table" then
		return { ok = false, message = "Sem conexão com o servidor" }
	end
	return res
end

return State
