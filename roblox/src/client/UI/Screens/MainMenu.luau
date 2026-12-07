--!strict
-- Menu principal (#menu-overlay / #main-menu-card)
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Assets = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Assets"))
local UI = script.Parent.Parent
local Kit = require(UI:WaitForChild("Kit"))
local Widgets = require(UI:WaitForChild("Widgets"))
local Layer = require(UI:WaitForChild("Layer"))
local Client = UI.Parent
local Router = require(Client:WaitForChild("Router"))
local State = require(Client:WaitForChild("State"))

local MainMenu = {}

local NAV = {
	{ view = "shop", label = "Loja" },
	{ view = "inventory", label = "Inventário" },
	{ view = "career", label = "Carreira" },
	{ view = "missions", label = "Missões" },
	{ view = "options", label = "Opções" },
	{ view = "credits", label = "Créditos" },
}

function MainMenu.create(): Router.Screen
	local layer = Layer.create("MainMenu", 10)
	local root, d = layer.root, layer.design

	-- fundo: mesa tática holográfica (tela cheia)
	Kit.fill("#040914", 1, { Name = "Bg", Size = UDim2.fromScale(1, 1), ZIndex = 0, Parent = root })
	Kit.new("ImageLabel", {
		Name = "Pitch",
		BackgroundTransparency = 1,
		Image = Assets.Id.bgMenu,
		ScaleType = Enum.ScaleType.Crop,
		Size = UDim2.fromScale(1, 1),
		ZIndex = 1,
		Parent = root,
	})

	-- cartão principal (painel HUD com cantos cortados, imagem gerada do CSS)
	local card = Kit.box({ Name = "MainCard", Position = UDim2.fromOffset(93, 118), Size = UDim2.fromOffset(1080, 484), Parent = d })
	-- base opaca sob o painel: imita o backdrop-filter blur do CSS (as linhas do campo não aparecem através)
	Kit.ui("ch24", { Name = "Underlay", Size = UDim2.fromScale(1, 1), ImageColor3 = Kit.hex("#0a1626"), ImageTransparency = 0.08, Parent = card })
	local panel = Kit.atlas(Assets.Id.menu, Assets.Menu.panel, { Name = "Panel", Size = UDim2.fromScale(1, 1), ScaleType = Enum.ScaleType.Slice, SliceCenter = Rect.new(60, 60, 964, 399), SliceScale = 1 / 0.948148, Parent = card })
	local _ = panel

	-- conteúdo (coordenadas relativas ao cartão; padding 32 x 41)
	local content = Kit.box({ Name = "Content", Size = UDim2.fromScale(1, 1), ZIndex = 2, Parent = card })

	Kit.pill("Futebol Arcade 2D", { Icon = "icon-bolt", Position = UDim2.fromOffset(41, 32), Parent = content })
	Kit.ui("title", { Name = "Title", Position = UDim2.fromOffset(29.4, 53.6), Size = UDim2.fromOffset(339.1, 67.8), Parent = content })
	Kit.text({ text = "Botão tático em 60 FPS • Modos 1v1 a 5v5, Treino e Habilidades", size = 14.72, color = "#cbd5e1", auto = "X" }, { Position = UDim2.fromOffset(41, 117), Size = UDim2.fromOffset(0, 20), Parent = content })
	Kit.fill("#38bdf8", 0.24, { Name = "HeaderLine", Position = UDim2.fromOffset(41, 150), Size = UDim2.fromOffset(983, 1), Parent = content })

	-- botão Tela Cheia (.cyber-chip-btn)
	local fs = Kit.chamfer({ c = 10, fill = "#0f172a", fillAlpha = 0.84, stroke = "#38bdf8", strokeAlpha = 0.46 }, { Name = "Fullscreen", Position = UDim2.fromOffset(738, 67), Size = UDim2.fromOffset(118, 36), Parent = content })
	local fsRow = Kit.box({ Size = UDim2.fromScale(1, 1), ZIndex = 3, Parent = fs })
	Kit.list(fsRow, "X", 7, "Center", "Center")
	Kit.icon("icon-fullscreen", 15, "#f8fafc", { LayoutOrder = 1, ZIndex = 3, Parent = fsRow })
	Kit.text({ text = "Tela Cheia", size = 12.5, weight = 700, color = "#f8fafc", auto = "X" }, { LayoutOrder = 2, ZIndex = 3, Size = UDim2.fromOffset(0, 36), Parent = fsRow })
	local fsHit = Kit.hit(fs)
	Kit.hover(fs, fsHit, 1)
	fsHit.Activated:Connect(function()
		Router.toast("No Roblox, use F11 ou o menu do Roblox para tela cheia")
	end)

	-- saldo de Lito Coins
	local coins = Kit.coinBadge(State.profile.coins, { Name = "Coins", AnchorPoint = Vector2.new(1, 0), Position = UDim2.fromOffset(1024, 66), Parent = content })

	-- espaço "Continuar Partida" (aparece quando há partida em andamento)
	local resume = Kit.chamfer({ c = 14, gradient = { { 0, "#d97706", 0.36 }, { 0.5, "#f59e0b", 0.54 }, { 1, "#d97706", 0.36 } }, angle = 90, stroke = "#fbbf24", strokeAlpha = 0.84, strokeWidth = 1.5 }, { Name = "Resume", Visible = false, Position = UDim2.fromOffset(41, 167), Size = UDim2.fromOffset(983, 48), Parent = content })
	Kit.glow(resume, "#f59e0b", 0.25, 12)
	Kit.text({ text = "«", size = 20, weight = 900, color = "#fde047" }, { Position = UDim2.fromOffset(24, 0), Size = UDim2.fromOffset(20, 48), ZIndex = 3, Parent = resume })
	Kit.text({ text = "»", size = 20, weight = 900, color = "#fde047", x = "Right" }, { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -24, 0, 0), Size = UDim2.fromOffset(20, 48), ZIndex = 3, Parent = resume })
	local resumeRow = Kit.box({ Size = UDim2.fromScale(1, 1), ZIndex = 3, Parent = resume })
	Kit.list(resumeRow, "X", 7, "Center", "Center")
	Kit.icon("icon-play", 16, "#fef3c7", { LayoutOrder = 1, ZIndex = 3, Parent = resumeRow })
	Kit.text({ text = "CONTINUAR PARTIDA EM ANDAMENTO", size = 14.5, weight = 900, color = "#fef3c7", auto = "X" }, { LayoutOrder = 2, ZIndex = 3, Size = UDim2.fromOffset(0, 48), Parent = resumeRow })
	Kit.hit(resume).Activated:Connect(function()
		Router.show("hud", { resume = true })
	end)

	-- tudo abaixo do cabeçalho desce 64px quando "Continuar" aparece
	local lower = Kit.box({ Name = "Lower", Size = UDim2.fromScale(1, 1), ZIndex = 2, Parent = content })

	-- botão JOGAR (imagem fiel ao CSS: moldura dupla chanfrada + brilho neon)
	local play = Kit.atlas(Assets.Id.menu, Assets.Menu.play, { Name = "Play", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(532, 201.5), Size = UDim2.fromOffset(428, 123), Parent = lower })
	local playScale = Kit.new("UIScale", { Parent = play }) :: UIScale
	local playHit = Kit.new("TextButton", { BackgroundTransparency = 1, Text = "", AutoButtonColor = false, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(380, 75), Parent = play }) :: TextButton
	playHit.MouseEnter:Connect(function()
		Kit.tween(playScale, { Scale = 1.015 })
		Kit.tween(play, { Position = UDim2.fromOffset(532, 199.5) })
	end)
	playHit.MouseLeave:Connect(function()
		Kit.tween(playScale, { Scale = 1 })
		Kit.tween(play, { Position = UDim2.fromOffset(532, 201.5) })
	end)
	playHit.Activated:Connect(function()
		Router.show("playSetup")
	end)

	-- 6 botões de navegação
	local tileW = (983 - 12 * 5) / 6
	for i, nav in NAV do
		local x = 41 + (i - 1) * (tileW + 12)
		local tile = Kit.atlas(Assets.Id.nav, Assets.Nav[nav.view], { Name = "Nav_" .. nav.view, Position = UDim2.fromOffset(x, 255), Size = UDim2.fromOffset(tileW, 94), Parent = lower })
		local hit = Kit.hit(tile)
		Kit.hover(tile, hit, 2, function()
			local r = Assets.Nav[nav.view .. "_h"]
			tile.ImageRectOffset = Vector2.new(r[1], r[2])
		end, function()
			local r = Assets.Nav[nav.view]
			tile.ImageRectOffset = Vector2.new(r[1], r[2])
		end)
		hit.Activated:Connect(function()
			Router.show("page", nav.view)
		end)
	end

	-- rodapé de controles estilo circuito
	local controls = Widgets.panel({ bg = "#050a14", alpha = 0.78, radius = 10, stroke = "#38bdf8", strokeAlpha = 0.22 }, { Name = "Controls", Position = UDim2.fromOffset(41, 364), Size = UDim2.fromOffset(983, 87), Parent = lower })
	-- divisor com ponto central
	local div = Kit.box({ Position = UDim2.fromOffset(17.7, 12.8), Size = UDim2.new(1, -35.4, 0, 7), Parent = controls })
	local left = Kit.fill("#38bdf8", 0.55, { Position = UDim2.fromOffset(0, 3), Size = UDim2.new(0.5, -11.5, 0, 1), Parent = div })
	Kit.gradient(left, { { 0, "#38bdf8", 0 }, { 1, "#38bdf8", 1 } }, 90)
	local right = Kit.fill("#38bdf8", 0.55, { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, 0, 0, 3), Size = UDim2.new(0.5, -11.5, 0, 1), Parent = div })
	Kit.gradient(right, { { 0, "#38bdf8", 1 }, { 1, "#38bdf8", 0 } }, 90)
	local dot = Kit.fill("#38bdf8", 1, { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 0), Size = UDim2.fromOffset(7, 7), Parent = div })
	Kit.corner(dot, 4)
	Kit.glow(dot, "#38bdf8", 0.6, 8)

	local colW = (983 - 35.4 - 18) / 2
	local keyLabels: { [string]: TextLabel } = {}
	local function hintRow(col: number, row: number, label: string, build: (Frame) -> ())
		local x = 17.7 + (col - 1) * (colW + 18)
		local y = 29 + (row - 1) * 26
		Kit.text({ text = Kit.upper(label), size = 10.5, weight = 800, color = "#7dd3fc" }, { Position = UDim2.fromOffset(x, y), Size = UDim2.fromOffset(160, 20), Parent = controls })
		local keys = Kit.box({ AnchorPoint = Vector2.new(1, 0), Position = UDim2.fromOffset(x + colW, y), Size = UDim2.fromOffset(colW - 160, 20), Parent = controls })
		Kit.list(keys, "X", 3, "Right", "Center")
		build(keys)
	end
	local function small(parent: Frame, text: string, order: number)
		Kit.text({ text = text, size = 10.5, color = "#94a3b8", auto = "X" }, { LayoutOrder = order, Size = UDim2.fromOffset(0, 18), Parent = parent })
	end
	hintRow(1, 1, "Movimentação", function(k)
		for i, key in { "W", "A", "S", "D" } do
			Kit.keyBadge(key, nil, { LayoutOrder = i, Parent = k })
		end
		small(k, " ou ", 5)
		for i, key in { "↑", "←", "↓", "→" } do
			Kit.keyBadge(key, nil, { LayoutOrder = 5 + i, Parent = k })
		end
	end)
	hintRow(2, 1, "Chute", function(k)
		local kick = Kit.keyBadge("ESPAÇO", "accent", { LayoutOrder = 1, Parent = k })
		keyLabels.kick = kick:FindFirstChild("Label") :: TextLabel
		small(k, " ou ", 2)
		Kit.keyBadge("CLIQUE", nil, { LayoutOrder = 3, Parent = k })
	end)
	hintRow(1, 2, "Ativar Poder", function(k)
		local power = Kit.keyBadge("Q", "gold", { LayoutOrder = 1, Parent = k })
		keyLabels.power = power:FindFirstChild("Label") :: TextLabel
		small(k, " ou ", 2)
		Kit.keyBadge("BOTÃO HUD", "gold", { LayoutOrder = 3, Parent = k })
	end)
	hintRow(2, 2, "Passe Especial", function(k)
		Kit.keyBadge("F", nil, { LayoutOrder = 1, Parent = k })
		small(k, " (Visão / Curva / Tabela)", 2)
	end)

	local function refresh()
		local p = State.profile
		coins.label.Text = Kit.num(p.coins)
		keyLabels.kick.Text = if p.kickKey == "Space" then "ESPAÇO" else string.upper(p.kickKey)
		keyLabels.power.Text = string.upper(p.powerKey)
		local running = State.ui.matchRunning
		resume.Visible = running
		local extra = if running then 64 else 0
		card.Position = UDim2.fromOffset(93, 118 - extra / 2)
		card.Size = UDim2.fromOffset(1080, 484 + extra)
		lower.Position = UDim2.fromOffset(0, extra)
	end
	State.Changed:Connect(refresh)

	return {
		show = function()
			refresh()
			root.Visible = true
		end,
		hide = function()
			root.Visible = false
		end,
		visible = function()
			return root.Visible
		end,
	}
end

return MainMenu
