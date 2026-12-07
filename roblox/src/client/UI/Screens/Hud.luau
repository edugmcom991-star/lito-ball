--!strict
-- HUD da partida: placar, barra de poder, aviso, banner de gol e contagem regressiva
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local GuiService = game:GetService("GuiService")

local Catalog = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Catalog"))
local UI = script.Parent.Parent
local Kit = require(UI:WaitForChild("Kit"))
local Layer = require(UI:WaitForChild("Layer"))
local Client = UI.Parent
local Router = require(Client:WaitForChild("Router"))
local State = require(Client:WaitForChild("State"))
local Controls = require(Client:WaitForChild("Controls"))
local Effects = require(Client:WaitForChild("Effects"))
local Remotes = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Remotes"))

local Hud = {}

function Hud.create(): Router.Screen
	local layer = Layer.create("Hud", 20)
	local root, d = layer.root, layer.design

	------------------------------------------------------------------ barra superior
	local bar = Kit.fill("#070b12", 1, { Name = "TopBar", Size = UDim2.new(1, 0, 0, 56), ZIndex = 2, Parent = root })
	Kit.gradient(bar, { { 0, "#070b12", 0.92 }, { 0.75, "#070b12", 0.65 }, { 1, "#070b12", 0 } }, 180)

	local left = Kit.box({ Position = UDim2.fromOffset(20, 0), Size = UDim2.fromOffset(500, 56), ZIndex = 3, Parent = d })
	-- Os botões do Roblox (menu, chat) ficam no canto superior esquerdo: o bloco da esquerda
	-- começa depois deles para não ficar por baixo.
	local function avoidTopbar()
		local inset = GuiService.TopbarInset
		local designFrame = d.Parent :: Frame
		local scale = layer.scale.Scale
		if scale <= 0 then
			return
		end
		local designLeft = designFrame.AbsolutePosition.X
		local needed = (inset.Min.X - designLeft) / scale + 12
		left.Position = UDim2.fromOffset(math.max(20, needed), 0)
	end
	GuiService:GetPropertyChangedSignal("TopbarInset"):Connect(avoidTopbar)
	layer.scale:GetPropertyChangedSignal("Scale"):Connect(avoidTopbar)
	task.defer(avoidTopbar)
	Kit.list(left, "X", 10, "Left", "Center")
	local badgeP1 = Kit.teamBadge("#2b70f6", 18, { LayoutOrder = 1, Parent = left })
	local nameP1 = Kit.text({ text = "VOCÊ", size = 15, weight = 700, color = "#f8fafc", auto = "X" }, { LayoutOrder = 2, Size = UDim2.fromOffset(0, 56), Parent = left })
	local pill = Kit.fill("#f59e0b", 0.16, { LayoutOrder = 3, Size = UDim2.fromOffset(0, 26), AutomaticSize = Enum.AutomaticSize.X, Parent = left })
	Kit.corner(pill, 999)
	Kit.stroke(pill, "#fbbf24", 1, 0.45)
	Kit.glow(pill, "#f59e0b", 0.18, 8)
	local pillRow = Kit.box({ Size = UDim2.fromOffset(0, 26), AutomaticSize = Enum.AutomaticSize.X, Parent = pill })
	Kit.padding(pillRow, 0, 11, 0, 11)
	Kit.list(pillRow, "X", 6, "Left", "Center")
	Kit.icon("icon-litocoin", 16, nil, { LayoutOrder = 1, Parent = pillRow })
	local hudCoins = Kit.text({ text = "50", size = 13, weight = 800, color = "#fde68a", auto = "X" }, { LayoutOrder = 2, Size = UDim2.fromOffset(0, 26), Parent = pillRow })

	local center = Kit.box({ AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromOffset(640, 0), Size = UDim2.fromOffset(300, 56), ZIndex = 3, Parent = d })
	local score = Kit.text({ text = "0 × 0", size = 26, weight = 900, color = "#ffffff", x = "Center" }, { Position = UDim2.fromOffset(0, 8), Size = UDim2.new(1, 0, 0, 30), Parent = center })
	Kit.new("UIStroke", { Color = Color3.new(0, 0, 0), Transparency = 0.6, Thickness = 1.5, Parent = score })
	local timer = Kit.text({ text = "03:00", size = 12, weight = 700, mono = true, color = "#93c5fd", x = "Center" }, { Position = UDim2.fromOffset(0, 36), Size = UDim2.new(1, 0, 0, 14), Parent = center })
	local trainingLabel = Kit.text({ text = "TREINO LIVRE · ADVERSÁRIO PARADO", size = 15, weight = 700, color = "#93c5fd", x = "Center" }, { Visible = false, Size = UDim2.fromScale(1, 1), Parent = center })
	Kit.new("UIStroke", { Color = Kit.hex("#38bdf8"), Transparency = 0.7, Thickness = 1, Parent = trainingLabel })

	local right = Kit.box({ AnchorPoint = Vector2.new(1, 0), Position = UDim2.fromOffset(1260, 0), Size = UDim2.fromOffset(640, 56), ZIndex = 3, Parent = d })
	Kit.list(right, "X", 10, "Right", "Center")
	local nameP2 = Kit.text({ text = "BOT VERMELHO", size = 15, weight = 700, color = "#f8fafc", auto = "X" }, { LayoutOrder = 1, Size = UDim2.fromOffset(0, 56), Parent = right })
	local badgeP2 = Kit.teamBadge("#e53935", 18, { LayoutOrder = 2, Parent = right })
	local btns = Kit.box({ LayoutOrder = 3, Size = UDim2.fromOffset(0, 28), AutomaticSize = Enum.AutomaticSize.X, Parent = right })
	Kit.list(btns, "X", 7, "Right", "Center")
	local passBtn, passHit = Kit.hudButton("Passe (F)", nil, { LayoutOrder = 1, Parent = btns })
	local _, fsHit = Kit.hudButton("Tela", "icon-fullscreen", { LayoutOrder = 2, Parent = btns })
	local menuBtn, menuHit = Kit.hudButton("Menu", nil, { LayoutOrder = 3, Parent = btns })
	local resetBtn, resetHit = Kit.hudButton("Reset", nil, { LayoutOrder = 4, Parent = btns })
	local menuLabel = menuBtn:FindFirstChild("Label", true) :: TextLabel
	local resetLabel = resetBtn:FindFirstChild("Label", true) :: TextLabel

	------------------------------------------------------------------ aviso (.power-toast)
	local toast = Kit.fill("#0f172a", 0.96, { Name = "Toast", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromOffset(640, 54), Size = UDim2.fromOffset(0, 33), AutomaticSize = Enum.AutomaticSize.X, Visible = false, ZIndex = 45 })
	Kit.corner(toast, 999)
	Kit.stroke(toast, "#fbbf24", 1, 0.55)
	Kit.padding(toast, 0, 16, 0, 16)
	local toastText = Kit.text({ text = "", size = 13, weight = 700, color = "#fef08a", auto = "X" }, { Size = UDim2.fromOffset(0, 33), Parent = toast })
	local toastToken = 0

	------------------------------------------------------------------ barra de poder (.power-hud)
	local powerShadow = Kit.ui("glow", { AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.fromOffset(640, 706 + 28), Size = UDim2.fromOffset(250 + 40, 62 + 40), ImageColor3 = Color3.new(0, 0, 0), ImageTransparency = 0.45, Visible = false, ZIndex = 11, Parent = d })
	local power = Kit.fill("#0b111e", 0.92, { Name = "PowerHud", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.fromOffset(640, 706), Size = UDim2.fromOffset(250, 62), Visible = false, ZIndex = 12, Parent = d })
	Kit.corner(power, 14)
	Kit.stroke(power, "#94a3b8", 1, 0.28)
	power:GetPropertyChangedSignal("Visible"):Connect(function()
		powerShadow.Visible = power.Visible
	end)
	local activate = Kit.fill("#fbbf24", 0.2, { Position = UDim2.fromOffset(14, 9), Size = UDim2.fromOffset(44, 44), Parent = power })
	Kit.corner(activate, 999)
	Kit.stroke(activate, "#fbbf24", 2, 1)
	local powerIcon = Kit.icon("icon-bolt", 22, "#fde68a", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Parent = activate })
	local powerName = Kit.text({ text = "Sem poder", size = 13, weight = 700, color = "#f8fafc" }, { Position = UDim2.fromOffset(70, 9), Size = UDim2.fromOffset(166, 17), Parent = power })
	local meter = Kit.fill("#1e293b", 1, { Position = UDim2.fromOffset(70, 30), Size = UDim2.fromOffset(166, 6), Parent = power })
	Kit.corner(meter, 999)
	local meterFill = Kit.fill("#ffffff", 1, { Size = UDim2.fromScale(1, 1), Parent = meter })
	Kit.corner(meterFill, 999)
	Kit.gradient(meterFill, { { 0, "#f59e0b" }, { 1, "#fde047" } }, 90)
	local powerStatus = Kit.text({ text = "Equipe um poder no inventário", size = 11, color = "#cbd5e1" }, { Position = UDim2.fromOffset(70, 40), Size = UDim2.fromOffset(166, 14), Parent = power })
	local activateHit = Kit.hit(activate)
	activateHit.MouseEnter:Connect(function()
		Kit.tween(activate, { Size = UDim2.fromOffset(47, 47), Position = UDim2.fromOffset(12.5, 7.5) })
	end)
	activateHit.MouseLeave:Connect(function()
		Kit.tween(activate, { Size = UDim2.fromOffset(44, 44), Position = UDim2.fromOffset(14, 9) })
	end)

	------------------------------------------------------------------ banner de gol
	local goal = Kit.text({ text = "GOOOOL!", size = 70, weight = 900, italic = true, color = "#ffe600", x = "Center" }, { Name = "Goal", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(640, 360), Size = UDim2.fromOffset(700, 90), Visible = false, ZIndex = 20, Parent = d })
	local goalScale = Kit.new("UIScale", { Scale = 0.5, Parent = goal }) :: UIScale
	Kit.new("UIStroke", { Color = Kit.hex("#ffe600"), Transparency = 0.55, Thickness = 3, Parent = goal })

	------------------------------------------------------------------ contagem regressiva
	local cd = Kit.fill("#060a13", 0.42, { Name = "Countdown", Size = UDim2.fromScale(1, 1), Visible = false, ZIndex = 25, Parent = root })
	local cdDesign = Kit.box({ Size = UDim2.fromScale(1, 1), Visible = false, ZIndex = 25, Parent = d })
	-- TextSize do Roblox vai até 100: o número usa 56 dentro de um quadro com escala 2,4
	local cdHolder = Kit.box({ AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(640, 343), Size = UDim2.fromOffset(200, 56), Parent = cdDesign })
	Kit.new("UIScale", { Scale = 2.4, Parent = cdHolder })
	local cdValue = Kit.text({ text = "3", size = 56, weight = 900, color = "#fde047", x = "Center" }, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(1, 1), Parent = cdHolder })
	local cdStroke = Kit.new("UIStroke", { Color = Kit.hex("#facc15"), Transparency = 0.6, Thickness = 1.5, Parent = cdValue }) :: UIStroke
	local cdScale = Kit.new("UIScale", { Parent = cdValue }) :: UIScale
	local cdSub = Kit.fill("#0f172a", 0.78, { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromOffset(640, 405), Size = UDim2.fromOffset(0, 31), AutomaticSize = Enum.AutomaticSize.X, Parent = cdDesign })
	Kit.corner(cdSub, 999)
	Kit.stroke(cdSub, "#94a3b8", 1, 0.3)
	Kit.padding(cdSub, 0, 16, 0, 16)
	local cdSubText = Kit.text({ text = "PARTIDA 1V1 · PREPARE-SE!", size = 15, weight = 800, color = "#e2e8f0", auto = "X" }, { Size = UDim2.fromOffset(0, 31), Parent = cdSub })

	------------------------------------------------------------------ lógica visual
	local mode = "match"
	local countdownToken = 0

	Router.toast = function(msg: string)
		toastToken += 1
		local my = toastToken
		toastText.Text = msg
		local gui = root.Parent :: Instance
		-- o aviso vive numa camada própria, acima de tudo
		local host = (gui:FindFirstChild("ToastLayer") :: Frame?)
		if host then
			toast.Parent = (host:FindFirstChild("Frame16x9") :: Frame):FindFirstChild("Design")
		end
		toast.Visible = true
		toast.Position = UDim2.fromOffset(640, 54)
		Kit.tween(toast, { Position = UDim2.fromOffset(640, 64) })
		task.delay(1.5, function()
			if my == toastToken then
				toast.Visible = false
			end
		end)
	end

	local function refreshPower()
		local p = State.profile
		local pw = if p.equippedPower then Catalog.find(Catalog.Powers, p.equippedPower) else nil
		power.Visible = State.ui.matchRunning
		if pw then
			powerName.Text = pw.name
			powerIcon:Destroy()
			powerIcon = Kit.icon(Catalog.SkillIcons[pw.id] or "icon-bolt", 22, "#7dd3fc", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Parent = activate })
			meterFill.Size = UDim2.fromScale(1, 1)
			powerStatus.Text = "Pronto · Tecla " .. string.upper(p.powerKey)
		end
	end

	local function refresh()
		local p = State.profile
		hudCoins.Text = Kit.num(p.coins)
		badgeP1.BackgroundColor3 = Kit.hex(p.color)
		local name = Kit.upper(p.name ~= "" and p.name or "Você")
		local size = if mode == "training" or mode == "match" then 1 else tonumber(string.sub(mode, 1, 1)) or 1
		nameP1.Text = if size == 1 then name elseif size == 2 then name .. " + PARCEIRO" else "TIME AZUL (" .. string.upper(mode) .. ")"
		nameP2.Text = if mode == "training" then "ADVERSÁRIO DE TREINO"
			elseif size == 1 then "BOT VERMELHO"
			elseif size == 2 then "DUPLA VERMELHA"
			else "TIME VERMELHO (" .. string.upper(mode) .. ")"
		badgeP2.BackgroundColor3 = Kit.hex("#e53935")
		local online = State.ui.online :: any
		if mode == "online" and online then
			-- partida online: mandante à esquerda, visitante à direita (com "você" marcado)
			nameP1.Text = Kit.upper(tostring(online.homeName)) .. (if online.you == 1 then " (VOCÊ)" else "")
			nameP2.Text = Kit.upper(tostring(online.awayName)) .. (if online.you == 2 then " (VOCÊ)" else "")
			badgeP1.BackgroundColor3 = Kit.hex(tostring(online.homeColor))
			badgeP2.BackgroundColor3 = Kit.hex(tostring(online.awayColor))
		end
		local training = mode == "training"
		resetBtn.Visible = mode ~= "online"
		score.Visible = not training
		timer.Visible = not training
		trainingLabel.Visible = training
		-- no treino o bloco da direita fica mais largo (botões com texto maior): o rótulo desliza um pouco
		center.Position = UDim2.fromOffset(if training then 575 else 640, 0)
		menuLabel.Text = if training then "Voltar ao menu" else "Menu"
		resetLabel.Text = if training then "Reiniciar treino" else "Reset"
		-- a largura dos botões acompanha o texto novo
		menuBtn.Size = UDim2.fromOffset(math.ceil(Kit.textWidth(menuLabel.Text, 12, 700) + 22), 28)
		resetBtn.Size = UDim2.fromOffset(math.ceil(Kit.textWidth(resetLabel.Text, 12, 700) + 22), 28)
		avoidTopbar()
		passBtn.Visible = State.ui.matchRunning
		refreshPower()
	end
	State.Changed:Connect(refresh)

	local function runCountdown()
		countdownToken += 1
		local my = countdownToken
		if mode == "training" or mode == "online" then
			-- no online a contagem vem do servidor (MatchEvent)
			if mode == "training" then
				cd.Visible, cdDesign.Visible = false, false
			end
			return
		end
		cd.Visible, cdDesign.Visible = true, true
		local sub = if mode == "2v2" then "PARTIDA 2V2 · PREPARE-SE!" else "PARTIDA 1V1 · PREPARE-SE!"
		for n = 3, 1, -1 do
			if my ~= countdownToken then
				return
			end
			cdValue.Text = tostring(n)
			Effects.sound("countdown")
			cdValue.TextColor3 = Kit.hex("#fde047")
			cdStroke.Color = Kit.hex("#facc15")
			cdSubText.Text = sub
			cdScale.Scale = 1.45
			cdValue.TextTransparency = 0.65
			Kit.tween(cdScale, { Scale = 1 }, TweenInfo.new(0.45, Enum.EasingStyle.Quint))
			Kit.tween(cdValue, { TextTransparency = 0 }, TweenInfo.new(0.45, Enum.EasingStyle.Quint))
			task.wait(1)
		end
		if my ~= countdownToken then
			return
		end
		cdValue.Text = "JÁ!"
		Effects.sound("whistle")
		cdValue.TextColor3 = Kit.hex("#4ade80")
		cdStroke.Color = Kit.hex("#4ade80")
		cdSubText.Text = "VALENDO!"
		task.wait(0.8)
		if my == countdownToken then
			cd.Visible, cdDesign.Visible = false, false
		end
	end

	local function showGoal(text: string?)
		goal.Text = text or "GOOOOL!"
		goal.Visible = true
		goalScale.Scale = 0.5
		goal.TextTransparency = 1
		Kit.tween(goalScale, { Scale = 1 }, TweenInfo.new(0.32, Enum.EasingStyle.Back))
		Kit.tween(goal, { TextTransparency = 0 }, TweenInfo.new(0.22))
	end

	passHit.Activated:Connect(function()
		Controls.pass()
	end)
	fsHit.Activated:Connect(function()
		Router.toast("No Roblox, use F11 ou o menu do Roblox para tela cheia")
	end)
	menuHit.Activated:Connect(function()
		if mode == "online" then
			-- sair da partida online conta como desistência (o adversário vence por W.O.)
			State.call("LeaveRoom")
			State.ui.matchRunning = false
		elseif mode == "training" then
			-- leaveTraining(): o treino termina e não fica "partida em andamento"
			State.call("LeaveMatch")
			State.ui.matchRunning = false
		end
		Router.show("menu")
	end)
	resetHit.Activated:Connect(function()
		if mode == "training" then
			local res = State.call("ResetTraining")
			if not res.ok then
				Router.toast(res.message or "")
			end
		else
			task.spawn(runCountdown)
		end
	end)
	activateHit.Activated:Connect(function()
		Controls.power()
	end)

	-- barra de poder com o estado calculado pelo servidor (updatePowerHud do original)
	local lastPower: string? = nil
	Remotes.event("SimHud").OnClientEvent:Connect(function(h: any)
		if typeof(h) ~= "table" or not State.ui.matchRunning then
			return
		end
		local id = if typeof(h.power) == "string" then h.power else nil
		local pw = if id then Catalog.find(Catalog.Powers, id) else nil
		power.Visible = true
		if id ~= lastPower then
			lastPower = id
			powerName.Text = if pw then pw.name else "Sem poder"
			powerIcon:Destroy()
			powerIcon = Kit.icon(if pw then (Catalog.SkillIcons[pw.id] or "icon-bolt") else "icon-bolt", 22, if pw then "#7dd3fc" else "#64748b", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Parent = activate })
		end
		local fill = math.clamp(tonumber(h.fill) or 0, 0, 1)
		meterFill.Size = UDim2.fromScale(fill, 1)
		local status = if typeof(h.status) == "string" then h.status else ""
		if h.ready == true then
			status = "Pronto · Tecla " .. string.upper(State.profile.powerKey)
		end
		powerStatus.Text = status
		local readyColor = if h.active == true then "#38bdf8" elseif h.ready == true then "#fbbf24" else "#475569"
		activate.BackgroundColor3 = Kit.hex(readyColor)
		local st = activate:FindFirstChildOfClass("UIStroke")
		if st then
			st.Color = Kit.hex(readyColor)
		end
	end)

	local screen: any

	------------------------------------------------------------------ Camaleão: o que foi copiado, no cantinho
	local copyCard = Kit.fill("#2e1065", 0.9, { Name = "CopiaCamaleao", Position = UDim2.fromOffset(20, 66), Size = UDim2.fromOffset(250, 66), Visible = false, ZIndex = 12, Parent = d })
	Kit.corner(copyCard, 14)
	Kit.stroke(copyCard, "#c084fc", 1.5, 0.8)
	Kit.gradient(copyCard, { { 0, "#3b0764", 0.05 }, { 1, "#1e1b4b", 0.15 } }, 0)
	local copyIconHolder = Kit.fill("#7c3aed", 0.35, { Position = UDim2.fromOffset(12, 11), Size = UDim2.fromOffset(44, 44), Parent = copyCard })
	Kit.corner(copyIconHolder, 999)
	Kit.stroke(copyIconHolder, "#d8b4fe", 2, 0.9)
	local copyIcon: ImageLabel = Kit.icon("icon-bolt", 22, "#f5d0fe", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Parent = copyIconHolder })
	Kit.text({ text = "CAMALEÃO COPIOU", size = 10.5, weight = 800, color = "#d8b4fe" }, { Position = UDim2.fromOffset(66, 9), Size = UDim2.fromOffset(170, 14), Parent = copyCard })
	local copyName = Kit.text({ text = "", size = 15, weight = 800, color = "#faf5ff" }, { Position = UDim2.fromOffset(66, 23), Size = UDim2.fromOffset(176, 20), TextTruncate = Enum.TextTruncate.AtEnd, Parent = copyCard })
	local copyBarBg = Kit.fill("#1e1b4b", 1, { Position = UDim2.fromOffset(66, 47), Size = UDim2.fromOffset(150, 6), Parent = copyCard })
	Kit.corner(copyBarBg, 999)
	local copyBar = Kit.fill("#c084fc", 1, { Size = UDim2.fromScale(1, 1), Parent = copyBarBg })
	Kit.corner(copyBar, 999)
	local copyTimeText = Kit.text({ text = "", size = 10.5, weight = 700, mono = true, color = "#e9d5ff", x = "Right" }, { Position = UDim2.fromOffset(186, 42), Size = UDim2.fromOffset(56, 14), Parent = copyCard })
	local copyId: string? = nil
	local copyEnds = 0
	Remotes.event("SimHud").OnClientEvent:Connect(function(h: any)
		if typeof(h) ~= "table" then
			return
		end
		local cid = if typeof(h.copied) == "string" then h.copied else nil
		if cid ~= copyId then
			copyId = cid
			if cid then
				local pw = Catalog.find(Catalog.Powers, cid)
				copyName.Text = if pw then pw.name else cid
				copyIcon:Destroy()
				copyIcon = Kit.icon(Catalog.SkillIcons[cid] or "icon-bolt", 22, "#f5d0fe", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Parent = copyIconHolder })
			end
		end
		if cid then
			copyEnds = os.clock() + (tonumber(h.copyTime) or 0)
		end
		copyCard.Visible = cid ~= nil and State.ui.matchRunning
	end)
	game:GetService("RunService").Heartbeat:Connect(function()
		if copyCard.Visible then
			local left = math.max(0, copyEnds - os.clock())
			copyBar.Size = UDim2.fromScale(left / 10, 1)
			copyTimeText.Text = string.format("%.1fs", left)
			copyIconHolder.Rotation = math.sin(os.clock() * 3) * 6
		end
	end)

	------------------------------------------------------------------ partida online (eventos do servidor)
	local function mmss(sec: number): string
		return string.format("%02d:%02d", math.floor(sec / 60), sec % 60)
	end
	Remotes.event("MatchEvent").OnClientEvent:Connect(function(e: any)
		if typeof(e) ~= "table" then
			return
		end
		if e.type == "start" then
			State.ui.online = e
			State.ui.mode = "online"
			State.profile.pitchTheme = tostring(e.theme)
			Router.hide("rooms")
			Router.hide("gameover")
			Router.show("hud", { mode = "online" })
			score.Text = "0 × 0"
			timer.Text = "03:00"
			return
		end
		if mode ~= "online" then
			return
		end
		if e.type == "score" then
			score.Text = string.format("%d × %d", tonumber(e.home) or 0, tonumber(e.away) or 0)
			timer.Text = (if e.overtime then "GOL DE OURO · " else "") .. mmss(tonumber(e.time) or 0)
		elseif e.type == "countdown" then
			screen.setCountdown(if typeof(e.value) == "string" then e.value else nil)
		elseif e.type == "goal" then
			showGoal(if typeof(e.text) == "string" then e.text else nil)
			goal.TextColor3 = Kit.hex(if e.mine then "#ffe600" else "#f87171")
		elseif e.type == "goalEnd" then
			goal.Visible = false
		elseif e.type == "over" then
			goal.Visible = false
			screen.setCountdown(nil)
			task.delay(0.6, function()
				Router.show("gameover", e)
			end)
		end
	end)

	screen = {
		show = function(args: any?)
			if typeof(args) == "table" and args.mode then
				mode = args.mode
			end
			State.ui.matchRunning = true
			refresh()
			root.Visible = true
			local arena = Router.get("arena")
			if arena then
				arena.show()
			end
			Controls.setActive(mode == "training" or mode == "online")
			if not (typeof(args) == "table" and args.resume) then
				task.spawn(runCountdown)
			end
		end,
		hide = function()
			root.Visible = false
			local arena = Router.get("arena")
			if arena then
				arena.hide()
			end
			Controls.setActive(false)
		end,
		visible = function()
			return root.Visible
		end,
	}
	-- usados pelos prints/testes da etapa 1
	screen.showGoal = showGoal
	screen.hideGoal = function()
		goal.Visible = false
	end
	screen.demoPower = function(powerId: string)
		local pw = Catalog.find(Catalog.Powers, powerId)
		if pw then
			power.Visible = true
			powerName.Text = pw.name
			powerIcon:Destroy()
			powerIcon = Kit.icon(Catalog.SkillIcons[pw.id] or "icon-bolt", 22, "#7dd3fc", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Parent = activate })
			powerStatus.Text = "Pronto · Tecla " .. string.upper(State.profile.powerKey)
		end
	end
	screen.setCountdown = function(value: string?)
		countdownToken += 1
		if value then
			cd.Visible, cdDesign.Visible = true, true
			cdValue.Text = value
			cdScale.Scale = 1
			cdValue.TextTransparency = 0
		else
			cd.Visible, cdDesign.Visible = false, false
		end
	end
	return screen
end

return Hud
