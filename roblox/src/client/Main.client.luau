--!strict
-- Inicialização do cliente: só interface. Todo estado vem do servidor.
local Players = game:GetService("Players")
local StarterGui = game:GetService("StarterGui")

local Client = script.Parent
local UI = Client:WaitForChild("UI")
local State = require(Client:WaitForChild("State"))
local Router = require(Client:WaitForChild("Router"))
local Controls = require(Client:WaitForChild("Controls"))
local Effects = require(Client:WaitForChild("Effects"))
local Layer = require(UI:WaitForChild("Layer"))
local Screens = UI:WaitForChild("Screens")
local Pages = UI:WaitForChild("Pages")

pcall(function()
	StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.All, false)
end)

State.init()
Controls.init()
Effects.init()

local player = Players.LocalPlayer
local gui = Instance.new("ScreenGui")
gui.Name = "LitoBallUI"
gui.IgnoreGuiInset = true
gui.ResetOnSpawn = false
gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
gui.ScreenInsets = Enum.ScreenInsets.None
gui.Parent = player:WaitForChild("PlayerGui")
Layer.setGui(gui)

-- camada do aviso flutuante, sempre por cima
local toastLayer = Layer.create("ToastLayer", 100)
toastLayer.root.Visible = true

local PageShell = require(Pages:WaitForChild("PageShell"))
local Shop = require(Pages:WaitForChild("Shop"))

Router.register("menu", require(Screens:WaitForChild("MainMenu")).create())
Router.register("page", PageShell.create({
	shop = Shop,
	inventory = Shop,
	career = require(Pages:WaitForChild("Career")),
	missions = require(Pages:WaitForChild("Missions")),
	options = require(Pages:WaitForChild("Options")),
	credits = require(Pages:WaitForChild("Credits")),
}))
Router.register("arena", require(Screens:WaitForChild("Arena")).create())
Router.register("hud", require(Screens:WaitForChild("Hud")).create())
Router.register("gameover", require(Screens:WaitForChild("GameOver")).create())
Router.register("playSetup", require(Screens:WaitForChild("PlaySetup")).create())
Router.register("onboarding", require(Screens:WaitForChild("Onboarding")).create())
Router.register("rooms", require(Screens:WaitForChild("Rooms")).create())

Router.show("menu")
if not State.profile.profileConfigured then
	Router.show("onboarding")
end

-- Ponte de testes (Studio): permite abrir qualquer tela para conferência e prints
local bridge = Instance.new("BindableFunction")
bridge.Name = "LitoUIBridge"
bridge.OnInvoke = function(action: string, name: string?, arg: any?)
	if action == "show" and name then
		Router.show(name, arg)
	elseif action == "hide" and name then
		Router.hide(name)
	elseif action == "ui" and name then
		(State.ui :: any)[name] = arg
	elseif action == "call" and name then
		local hud = Router.get("hud") :: any
		if hud and hud[name] then
			hud[name](arg)
		end
	end
	return true
end
bridge.Parent = gui
