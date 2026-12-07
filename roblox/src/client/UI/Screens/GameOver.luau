--!strict
-- Tela de Fim de Partida (#game-over-overlay)
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Assets = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Assets"))
local UI = script.Parent.Parent
local Kit = require(UI:WaitForChild("Kit"))
local Widgets = require(UI:WaitForChild("Widgets"))
local Layer = require(UI:WaitForChild("Layer"))
local Client = UI.Parent
local Router = require(Client:WaitForChild("Router"))
local State = require(Client:WaitForChild("State"))

local GameOver = {}

export type Result = {
	title: string?,
	reason: string?,
	scoreP1: number?,
	scoreP2: number?,
	rewardResult: number?,
	rewardGoals: number?,
}

function GameOver.create(): Router.Screen
	local layer = Layer.create("GameOver", 30)
	local root, d = layer.root, layer.design

	-- fundo radial escuro (.modal-overlay)
	Kit.atlas(Assets.Id.bgPages, Assets.Pages.overlay, { Size = UDim2.fromScale(1, 1), ScaleType = Enum.ScaleType.Stretch, ImageTransparency = 0.04, Parent = root })
	Kit.new("TextButton", { BackgroundTransparency = 1, Text = "", Size = UDim2.fromScale(1, 1), AutoButtonColor = false, Parent = root })

	-- sombra atrás do cartão (irmão anterior, para ficar por baixo)
	Kit.ui("glow", { Position = UDim2.fromOffset(353 - 55, 69 - 31), Size = UDim2.fromOffset(560 + 110, 582 + 110), ImageColor3 = Color3.new(0, 0, 0), ImageTransparency = 0.25, Parent = d })
	local card = Widgets.panel({
		gradient = { { 0, "#101a2e", 0.94 }, { 1, "#080e1c", 0.96 } },
		angle = 160,
		radius = 18,
		stroke = "#94a3b8",
		strokeAlpha = 0.26,
	}, { Name = "Card", Position = UDim2.fromOffset(353, 69), Size = UDim2.fromOffset(560, 582), Parent = d })

	local inner = Kit.box({ Position = UDim2.fromOffset(35, 0), Size = UDim2.fromOffset(474, 582), ZIndex = 2, Parent = card })

	local pill = Kit.pill("Resultado Oficial", { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromOffset(237, 28), Parent = inner })
	local _ = pill
	local title = Kit.text({ text = "FIM DE PARTIDA", size = 30, weight = 900, color = "#f8fafc", x = "Center" }, { Position = UDim2.fromOffset(0, 62), Size = UDim2.new(1, 0, 0, 36), Parent = inner })
	local reason = Kit.text({ text = "Resultado Final", size = 13.5, color = "#cbd5e1", x = "Center" }, { Position = UDim2.fromOffset(0, 104), Size = UDim2.new(1, 0, 0, 18), Parent = inner })

	-- placar final
	local scoreBox = Widgets.panel({ bg = "#070b14", alpha = 0.58, radius = 14, stroke = "#94a3b8", strokeAlpha = 0.16 }, { Position = UDim2.fromOffset(0, 139), Size = UDim2.fromOffset(474, 131), Parent = inner })
	local function teamCol(x: number, color: string, name: string): (Frame, TextLabel, TextLabel)
		local col = Kit.box({ Position = UDim2.fromOffset(x, 14), Size = UDim2.fromOffset(105, 103), Parent = scoreBox })
		local badge = Kit.teamBadge(color, 24, { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromOffset(52.5, 2), Parent = col })
		local label = Kit.text({ text = name, size = 12.5, weight = 700, color = "#f8fafc", x = "Center" }, { Position = UDim2.fromOffset(0, 31), Size = UDim2.new(1, 0, 0, 16), TextTruncate = Enum.TextTruncate.AtEnd, Parent = col })
		local num = Kit.text({ text = "0", size = 38, weight = 900, color = "#ffffff", x = "Center" }, { Position = UDim2.fromOffset(0, 52), Size = UDim2.new(1, 0, 0, 46), Parent = col })
		return badge, num, label
	end
	local badgeP1, scoreP1, labelP1 = teamCol(237 - 20 - 13 - 105, "#2b70f6", "Você")
	local badgeP2, scoreP2, labelP2 = teamCol(237 + 13 + 20, "#e53935", "Bot")
	Kit.text({ text = "×", size = 26, weight = 900, color = "#64748b", x = "Center" }, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(237, 65), Size = UDim2.fromOffset(26, 40), Parent = scoreBox })

	-- recompensas
	local rewards = Widgets.panel({ bg = "#090e18", alpha = 0.72, radius = 12, stroke = "#fbbf24", strokeAlpha = 0.35 }, { Position = UDim2.fromOffset(0, 287), Size = UDim2.fromOffset(474, 159), Parent = inner })
	Kit.text({ text = "RECOMPENSAS DA PARTIDA", size = 11, weight = 800, color = "#fbbf24" }, { Position = UDim2.fromOffset(16, 14), Size = UDim2.fromOffset(300, 18), Parent = rewards })
	Kit.icon("icon-litocoin", 18, nil, { AnchorPoint = Vector2.new(1, 0), Position = UDim2.fromOffset(458, 13), Parent = rewards })
	local function row(y: number, label: string): TextLabel
		Kit.text({ text = label, size = 13, color = "#e2e8f0" }, { Position = UDim2.fromOffset(16, y), Size = UDim2.fromOffset(250, 18), Parent = rewards })
		return Kit.text({ text = "+0 LC", size = 13, weight = 700, mono = true, color = "#fbbf24", x = "Right" }, { AnchorPoint = Vector2.new(1, 0), Position = UDim2.fromOffset(458, y), Size = UDim2.fromOffset(150, 18), Parent = rewards })
	end
	local rResult = row(41, "Resultado:")
	local rGoals = row(63, "Gols Marcados:")
	Kit.fill("#ffffff", 0.12, { Position = UDim2.fromOffset(16, 91), Size = UDim2.fromOffset(442, 1), Parent = rewards })
	Kit.text({ text = "Total Ganho:", size = 15, weight = 800, color = "#fef08a" }, { Position = UDim2.fromOffset(16, 99), Size = UDim2.fromOffset(250, 24), Parent = rewards })
	local rTotal = Kit.text({ text = "+0 LC", size = 18, weight = 800, mono = true, color = "#4ade80", x = "Right" }, { AnchorPoint = Vector2.new(1, 0), Position = UDim2.fromOffset(458, 99), Size = UDim2.fromOffset(150, 24), Parent = rewards })
	local bal = Kit.box({ AnchorPoint = Vector2.new(1, 0), Position = UDim2.fromOffset(458, 127), Size = UDim2.fromOffset(300, 18), Parent = rewards })
	Kit.list(bal, "X", 7, "Right", "Center")
	Kit.text({ text = "Saldo Atualizado:", size = 11.5, color = "#94a3b8", auto = "X" }, { LayoutOrder = 1, Size = UDim2.fromOffset(0, 18), Parent = bal })
	Kit.icon("icon-litocoin", 14, nil, { LayoutOrder = 2, Parent = bal })
	local balance = Kit.text({ text = "50 LC", size = 11.5, weight = 700, color = "#fbbf24", auto = "X" }, { LayoutOrder = 3, Size = UDim2.fromOffset(0, 18), Parent = bal })

	-- ações
	local _, againHit = Kit.button({ text = "Jogar Novamente", variant = "primary", width = 474, height = 44 }, { Position = UDim2.fromOffset(0, 462), Parent = inner })
	local _, menuHit = Kit.button({ text = "Menu Principal", variant = "secondary", width = 474, height = 40 }, { Position = UDim2.fromOffset(0, 514), Parent = inner })

	local function hide()
		root.Visible = false
	end
	againHit.Activated:Connect(function()
		hide()
		if State.ui.mode == "online" then
			-- revanche na mesma sala: começa quando os dois clicarem
			State.ui.matchRunning = false
			Router.show("menu")
			local res = State.call("RoomReady")
			Router.show("rooms", { view = "waiting" })
			Router.toast(if res.ok then "Pronto! Esperando o adversário aceitar a revanche" else (res.message or "A sala não existe mais"))
			return
		end
		Router.show("hud", { mode = State.ui.mode })
	end)
	menuHit.Activated:Connect(function()
		hide()
		if State.ui.mode == "online" then
			State.call("LeaveRoom")
		end
		State.ui.matchRunning = false
		Router.show("menu")
	end)

	return {
		show = function(args: any?)
			local r: Result = if typeof(args) == "table" then args else {}
			local p = State.profile
			title.Text = r.title or "FIM DE PARTIDA"
			reason.Text = r.reason or "Resultado Final"
			scoreP1.Text = tostring(r.scoreP1 or 0)
			scoreP2.Text = tostring(r.scoreP2 or 0)
			badgeP1.BackgroundColor3 = Kit.hex(p.color)
			local rr = r :: any
			labelP1.Text = if rr.nameP1 then tostring(rr.nameP1) else "Você"
			labelP2.Text = if rr.nameP2 then tostring(rr.nameP2) else "Bot"
			if rr.colorP1 then
				badgeP1.BackgroundColor3 = Kit.hex(tostring(rr.colorP1))
			end
			badgeP2.BackgroundColor3 = Kit.hex(if rr.colorP2 then tostring(rr.colorP2) else "#e53935")
			local a, b = r.rewardResult or 0, r.rewardGoals or 0
			rResult.Text = "+" .. a .. " LC"
			rGoals.Text = "+" .. b .. " LC"
			rTotal.Text = "+" .. (a + b) .. " LC"
			balance.Text = Kit.num(p.coins) .. " LC"
			root.Visible = true
		end,
		hide = hide,
		visible = function()
			return root.Visible
		end,
	}
end

return GameOver
