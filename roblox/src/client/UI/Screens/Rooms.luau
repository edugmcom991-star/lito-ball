--!strict
-- Salas online 1v1 no estilo "lista de servidores": lista de salas abertas, criar a própria sala
-- (nome, senha opcional, estádio) e a sala de espera até o adversário entrar.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Catalog = require(Shared:WaitForChild("Catalog"))
local Remotes = require(Shared:WaitForChild("Remotes"))
local UI = script.Parent.Parent
local Kit = require(UI:WaitForChild("Kit"))
local Widgets = require(UI:WaitForChild("Widgets"))
local Layer = require(UI:WaitForChild("Layer"))
local Client = UI.Parent
local Router = require(Client:WaitForChild("Router"))
local State = require(Client:WaitForChild("State"))

local Rooms = {}

local W, H = 900, 600
local MASK = "#0d1529"

local function themeName(id: string): string
	local t = Catalog.find(Catalog.PitchThemes, id)
	return if t then t.name else id
end

local function invoke(name: string, ...: any): any
	local args = table.pack(...)
	local ok, res = pcall(function()
		return Remotes.fn(name):InvokeServer(table.unpack(args, 1, args.n))
	end)
	if not ok or typeof(res) ~= "table" then
		return { ok = false, message = "Sem conexão com o servidor" }
	end
	return res
end

function Rooms.create(): Router.Screen
	local layer = Layer.create("Rooms", 42)
	local root, d = layer.root, layer.design
	local backdrop, win = Widgets.dialog(d, root, W, H, 60)

	Kit.pill("Partidas Online", { Position = UDim2.fromOffset(24, 22), Parent = win })
	local title = Kit.text({ text = "Salas 1v1", size = 22, weight = 800, color = "#f8fafc" }, { Position = UDim2.fromOffset(24, 60), Size = UDim2.fromOffset(500, 28), Parent = win })
	local subtitle = Kit.text({ text = "Escolha uma sala aberta ou crie a sua com senha", size = 13, color = "#94a3b8" }, { Position = UDim2.fromOffset(24, 90), Size = UDim2.fromOffset(600, 18), Parent = win })

	local close, closeHit = Kit.hudButton("", nil, { Position = UDim2.fromOffset(W - 58, 21), Size = UDim2.fromOffset(36, 36), Parent = win })
	Kit.text({ text = "×", size = 20.8, weight = 700, color = "#f8fafc", x = "Center" }, { Size = UDim2.fromScale(1, 1), ZIndex = 2, Parent = close })

	------------------------------------------------------------------ lista
	local listView = Kit.box({ Name = "Lista", Position = UDim2.fromOffset(24, 124), Size = UDim2.fromOffset(W - 48, H - 148), Parent = win })
	local header = Widgets.fieldset("Salas abertas", MASK, { Position = UDim2.fromOffset(0, 8), Size = UDim2.fromOffset(W - 48, 360), Parent = listView })
	-- títulos das colunas
	local cols = { { "SALA", 16 }, { "MODO", 360 }, { "ESTÁDIO", 430 }, { "JOGADORES", 560 }, { "SITUAÇÃO", 660 } }
	for _, c in cols do
		Kit.text({ text = c[1], size = 11, weight = 800, color = "#64748b" }, { Position = UDim2.fromOffset(c[2], 16), Size = UDim2.fromOffset(120, 14), Parent = header })
	end
	local scroll = Kit.new("ScrollingFrame", {
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Position = UDim2.fromOffset(8, 36),
		Size = UDim2.new(1, -16, 1, -44),
		CanvasSize = UDim2.new(),
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		ScrollBarThickness = 5,
		ScrollBarImageColor3 = Kit.hex("#38bdf8"),
		Parent = header,
	}) :: ScrollingFrame
	Kit.list(scroll, "Y", 6, "Left", "Top")
	Kit.padding(scroll, 2, 6, 2, 2)
	local empty = Kit.text({ text = "Nenhuma sala aberta agora. Crie a sua!", size = 14, color = "#94a3b8", x = "Center" }, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.55), Size = UDim2.fromOffset(500, 20), Visible = false, Parent = header })

	local _, refreshHit = Kit.button({ text = "Atualizar", variant = "secondary", width = 200, height = 40 }, { Position = UDim2.fromOffset(0, 388), Parent = listView })
	local _, createOpenHit = Kit.button({ text = "Criar minha sala", icon = "icon-play", variant = "primary", width = 300, height = 44 }, { Position = UDim2.fromOffset(W - 48 - 300, 386), Parent = listView })

	-- senha para entrar em sala trancada
	local pwBox = Widgets.panel({ bg = "#0b1222", alpha = 0.98, radius = 14, stroke = "#38bdf8", strokeAlpha = 0.5 }, { Position = UDim2.fromOffset(W / 2 - 200 - 24, 110), Size = UDim2.fromOffset(400, 170), ZIndex = 20, Visible = false, Parent = listView })
	local pwTitle = Kit.text({ text = "Sala com senha", size = 16, weight = 800, color = "#f8fafc" }, { Position = UDim2.fromOffset(18, 16), Size = UDim2.fromOffset(360, 20), ZIndex = 21, Parent = pwBox })
	local pwField, pwInput = Widgets.input("", 16, { Position = UDim2.fromOffset(18, 50), Size = UDim2.fromOffset(364, 44), ZIndex = 21, Parent = pwBox })
	pwInput.PlaceholderText = "Digite a senha"
	pwInput.ZIndex = 22
	local _ = pwField
	local _, pwCancelHit = Kit.button({ text = "Cancelar", variant = "secondary", width = 170, height = 40 }, { Position = UDim2.fromOffset(18, 112), ZIndex = 21, Parent = pwBox })
	local _, pwGoHit = Kit.button({ text = "Entrar", variant = "primary", width = 180, height = 40 }, { Position = UDim2.fromOffset(202, 112), ZIndex = 21, Parent = pwBox })
	local pendingKey: string? = nil

	------------------------------------------------------------------ criar sala
	local createView = Kit.box({ Name = "Criar", Position = UDim2.fromOffset(24, 124), Size = UDim2.fromOffset(W - 48, H - 148), Visible = false, Parent = win })
	local nameSet = Widgets.fieldset("Nome da sala", MASK, { Position = UDim2.fromOffset(0, 8), Size = UDim2.fromOffset(W - 48, 74), Parent = createView })
	local _, nameInput = Widgets.input("", 24, { Position = UDim2.fromOffset(14, 18), Size = UDim2.new(1, -28, 0, 42), Parent = nameSet })
	nameInput.PlaceholderText = "Ex.: Racha do Lito"
	local pwSet = Widgets.fieldset("Senha (opcional, sala privada)", MASK, { Position = UDim2.fromOffset(0, 100), Size = UDim2.fromOffset(W - 48, 74), Parent = createView })
	local _, newPwInput = Widgets.input("", 16, { Position = UDim2.fromOffset(14, 18), Size = UDim2.new(1, -28, 0, 42), Parent = pwSet })
	newPwInput.PlaceholderText = "Deixe vazio para sala aberta a todos"
	local themeSet = Widgets.fieldset("Estádio", MASK, { Position = UDim2.fromOffset(0, 192), Size = UDim2.fromOffset(W - 48, 92), Parent = createView })
	local selTheme = "classic"
	local themeCards: { [string]: UIStroke } = {}
	local tw = (W - 48 - 28 - 3 * 11) / 4
	for i, t in Catalog.PitchThemes do
		local c = Widgets.panel({ gradient = { { 0, "#0f1b32", 0.88 }, { 1, "#070d1b", 0.94 } }, angle = 160, radius = 11, stroke = "#38bdf8", strokeAlpha = 0.24, strokeWidth = 2 }, {
			Position = UDim2.fromOffset(14 + (i - 1) * (tw + 11), 20),
			Size = UDim2.fromOffset(tw, 56),
			Parent = themeSet,
		})
		local prev = Kit.ui("pitch_" .. t.id, { Position = UDim2.fromOffset(10, 12), Size = UDim2.fromOffset(46, 32), Parent = c })
		Kit.corner(prev, 6)
		Kit.text({ text = t.name, size = 12.5, weight = 800, color = "#f8fafc" }, { Position = UDim2.fromOffset(66, 12), Size = UDim2.new(1, -76, 0, 16), TextTruncate = Enum.TextTruncate.AtEnd, Parent = c })
		Kit.text({ text = t.subtitle, size = 10.5, color = "#94a3b8" }, { Position = UDim2.fromOffset(66, 29), Size = UDim2.new(1, -76, 0, 14), TextTruncate = Enum.TextTruncate.AtEnd, Parent = c })
		themeCards[t.id] = c:FindFirstChildOfClass("UIStroke") :: UIStroke
		Kit.hit(c).Activated:Connect(function()
			selTheme = t.id
			for id, st in themeCards do
				st.Transparency = if id == selTheme then 0 else 0.76
			end
		end)
	end
	local _, backHit = Kit.button({ text = "Voltar", variant = "secondary", width = 250, height = 40 }, { Position = UDim2.fromOffset(0, 388), Parent = createView })
	local _, createHit = Kit.button({ text = "Criar sala", icon = "icon-play", variant = "primary", width = 300, height = 44 }, { Position = UDim2.fromOffset(W - 48 - 300, 386), Parent = createView })

	------------------------------------------------------------------ sala de espera
	local waitView = Kit.box({ Name = "Espera", Position = UDim2.fromOffset(24, 124), Size = UDim2.fromOffset(W - 48, H - 148), Visible = false, Parent = win })
	local info = Widgets.fieldset("Sala", MASK, { Position = UDim2.fromOffset(0, 8), Size = UDim2.fromOffset(W - 48, 92), Parent = waitView })
	local roomName = Kit.text({ text = "", size = 20, weight = 800, color = "#f8fafc" }, { Position = UDim2.fromOffset(16, 18), Size = UDim2.fromOffset(600, 26), Parent = info })
	local roomMeta = Kit.text({ text = "", size = 13, color = "#94a3b8" }, { Position = UDim2.fromOffset(16, 50), Size = UDim2.fromOffset(700, 18), Parent = info })
	local slotsSet = Widgets.fieldset("Jogadores", MASK, { Position = UDim2.fromOffset(0, 118), Size = UDim2.fromOffset(W - 48, 220), Parent = waitView })
	type Slot = { panel: Frame, disc: Frame, name: TextLabel, tag: TextLabel }
	local slots: { Slot } = {}
	for i = 1, 2 do
		local x = if i == 1 then 16 else (W - 48) / 2 + 8
		local panel = Widgets.panel({ bg = "#0b1222", alpha = 0.7, radius = 12, stroke = if i == 1 then "#38bdf8" else "#f87171", strokeAlpha = 0.35 }, { Position = UDim2.fromOffset(x, 22), Size = UDim2.fromOffset((W - 48) / 2 - 24, 180), Parent = slotsSet })
		local disc = Kit.fill("#2b70f6", 1, { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 22), Size = UDim2.fromOffset(64, 64), Parent = panel })
		Kit.corner(disc, 999)
		Kit.stroke(disc, "#181b20", 3, 1)
		local nm = Kit.text({ text = "", size = 17, weight = 800, color = "#f8fafc", x = "Center" }, { Position = UDim2.fromOffset(0, 100), Size = UDim2.new(1, 0, 0, 22), Parent = panel })
		local tag = Kit.text({ text = if i == 1 then "MANDANTE" else "VISITANTE", size = 11, weight = 800, color = if i == 1 then "#7dd3fc" else "#fca5a5", x = "Center" }, { Position = UDim2.fromOffset(0, 130), Size = UDim2.new(1, 0, 0, 16), Parent = panel })
		slots[i] = { panel = panel, disc = disc, name = nm, tag = tag }
	end
	Kit.text({ text = "VS", size = 26, weight = 900, color = "#fbbf24", x = "Center" }, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0, 112), Size = UDim2.fromOffset(60, 34), Parent = slotsSet })
	local waitHint = Kit.text({ text = "", size = 13, color = "#cbd5e1", x = "Center" }, { Position = UDim2.fromOffset(0, 348), Size = UDim2.new(1, 0, 0, 18), Parent = waitView })
	local _, leaveHit = Kit.button({ text = "Sair da sala", variant = "secondary", width = 250, height = 40 }, { Position = UDim2.fromOffset(0, 388), Parent = waitView })
	local botBtn, botHit = Kit.button({ text = "Adicionar robô (teste no Studio)", variant = "secondary", width = 330, height = 40 }, { Position = UDim2.fromOffset(W - 48 - 330, 388), Parent = waitView })
	-- só aparece no Studio, para testar sozinho; no jogo publicado o adversário é outro jogador
	botBtn.Visible = RunService:IsStudio()

	------------------------------------------------------------------ lógica
	local view = "list"
	local myRoom: any = nil

	local function setView(v: string)
		view = v
		listView.Visible = v == "list"
		createView.Visible = v == "create"
		waitView.Visible = v == "waiting"
		pwBox.Visible = false
		title.Text = if v == "create" then "Criar sala" elseif v == "waiting" then "Sala de espera" else "Salas 1v1"
		subtitle.Text = if v == "create" then "Escolha o nome, a senha (se quiser) e o estádio"
			elseif v == "waiting" then "A partida começa sozinha quando o adversário entrar"
			else "Escolha uma sala aberta ou crie a sua com senha"
	end

	local function paintWaiting(room: any)
		myRoom = room
		roomName.Text = tostring(room.name)
		roomMeta.Text = string.format("Modo 1v1  ·  Estádio: %s  ·  %s", themeName(room.theme), if room.locked then "Sala privada (com senha)" else "Sala aberta")
		for i, s in slots do
			local p = room.players and room.players[i]
			if p then
				s.disc.BackgroundColor3 = Kit.hex(p.color)
				s.disc.BackgroundTransparency = 0
				s.name.Text = p.name .. (if p.host then "  ★" else "")
				s.name.TextColor3 = Kit.hex("#f8fafc")
			else
				s.disc.BackgroundColor3 = Kit.hex("#334155")
				s.disc.BackgroundTransparency = 0.4
				s.name.Text = "Aguardando adversário..."
				s.name.TextColor3 = Kit.hex("#94a3b8")
			end
		end
		waitHint.Text = if room.state == "playing" then "Partida em andamento..."
			elseif (room.count or 0) >= (room.max or 2) then "Os dois estão aqui! Preparando a partida..."
			else "Compartilhe o nome da sala" .. (if room.locked then " e a senha" else "") .. " com seu adversário"
	end

	local function clearRows()
		for _, c in scroll:GetChildren() do
			if c:IsA("Frame") then
				c:Destroy()
			end
		end
	end

	local function tryJoin(key: string, password: string?)
		local res = invoke("JoinRoom", key, password or "")
		if not res.ok then
			Router.toast(res.message or "Não foi possível entrar")
			return
		end
		if res.room then
			setView("waiting")
			paintWaiting(res.room)
		elseif res.message then
			Router.toast(res.message)
		end
	end

	local function refresh()
		local res = invoke("ListRooms")
		clearRows()
		if not res.ok then
			Router.toast(res.message or "Não foi possível carregar as salas")
			return
		end
		local list = res.rooms or {}
		empty.Visible = #list == 0
		for i, r in list do
			local row = Widgets.panel({ bg = "#0b1222", alpha = 0.75, radius = 10, stroke = "#94a3b8", strokeAlpha = 0.18 }, { LayoutOrder = i, Size = UDim2.new(1, -8, 0, 52), Parent = scroll })
			Kit.text({ text = tostring(r.name), size = 15, weight = 700, color = "#f8fafc" }, { Position = UDim2.fromOffset(12, 8), Size = UDim2.fromOffset(330, 20), TextTruncate = Enum.TextTruncate.AtEnd, Parent = row })
			Kit.text({ text = (if r.locked then "PRIVADA · com senha" else "ABERTA") .. (if r.here then "" else "  ·  outro servidor"), size = 11, weight = 700, color = if r.locked then "#fbbf24" else "#4ade80" }, { Position = UDim2.fromOffset(12, 29), Size = UDim2.fromOffset(330, 14), Parent = row })
			Kit.text({ text = "1v1", size = 14, weight = 700, color = "#e2e8f0" }, { Position = UDim2.fromOffset(352, 16), Size = UDim2.fromOffset(60, 20), Parent = row })
			Kit.text({ text = themeName(r.theme), size = 13, color = "#cbd5e1" }, { Position = UDim2.fromOffset(422, 16), Size = UDim2.fromOffset(130, 20), TextTruncate = Enum.TextTruncate.AtEnd, Parent = row })
			Kit.text({ text = string.format("%d/%d", r.count, r.max), size = 14, weight = 800, mono = true, color = "#e2e8f0" }, { Position = UDim2.fromOffset(552, 16), Size = UDim2.fromOffset(90, 20), Parent = row })
			local playing = r.state == "playing"
			local full = r.count >= r.max
			Kit.text({ text = if playing then "Em jogo" elseif full then "Cheia" else "Aguardando", size = 13, weight = 700, color = if playing or full then "#f87171" else "#7dd3fc" }, { Position = UDim2.fromOffset(652, 16), Size = UDim2.fromOffset(90, 20), Parent = row })
			if not playing and not full then
				local _, joinHit = Kit.button({ text = "Entrar", variant = "primary", width = 92, height = 34 }, { AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -10, 0.5, 0), Parent = row })
				joinHit.Activated:Connect(function()
					if r.locked then
						pendingKey = r.key
						pwTitle.Text = "Senha da sala \"" .. tostring(r.name) .. "\""
						pwInput.Text = ""
						pwBox.Visible = true
					else
						tryJoin(r.key, "")
					end
				end)
			end
		end
		if res.myRoom then
			setView("waiting")
			paintWaiting(res.myRoom)
		end
	end

	refreshHit.Activated:Connect(refresh)
	createOpenHit.Activated:Connect(function()
		nameInput.Text = (State.profile.name ~= "" and State.profile.name or "Lito") .. " · sala"
		newPwInput.Text = ""
		selTheme = State.profile.pitchTheme
		for id, st in themeCards do
			st.Transparency = if id == selTheme then 0 else 0.76
		end
		setView("create")
	end)
	backHit.Activated:Connect(function()
		setView("list")
		refresh()
	end)
	createHit.Activated:Connect(function()
		local res = invoke("CreateRoom", nameInput.Text, newPwInput.Text, selTheme)
		if not res.ok then
			Router.toast(res.message or "Não foi possível criar a sala")
			return
		end
		setView("waiting")
		paintWaiting(res.room)
	end)
	pwCancelHit.Activated:Connect(function()
		pwBox.Visible = false
	end)
	pwGoHit.Activated:Connect(function()
		if pendingKey then
			pwBox.Visible = false
			tryJoin(pendingKey, pwInput.Text)
		end
	end)
	leaveHit.Activated:Connect(function()
		invoke("LeaveRoom")
		myRoom = nil
		setView("list")
		refresh()
	end)
	botHit.Activated:Connect(function()
		local res = invoke("AddTestBot")
		if not res.ok then
			Router.toast(res.message or "Não foi possível adicionar o robô")
		end
	end)

	local function hide()
		root.Visible = false
	end
	closeHit.Activated:Connect(function()
		-- fechar a janela também tira o jogador da sala de espera
		if view == "waiting" then
			invoke("LeaveRoom")
		end
		hide()
	end)
	local backdropBtn = backdrop:FindFirstChildOfClass("TextButton") :: TextButton
	local _ = backdropBtn

	Remotes.event("RoomUpdate").OnClientEvent:Connect(function(room: any)
		if typeof(room) == "table" and root.Visible and view == "waiting" then
			paintWaiting(room)
		end
	end)

	return {
		show = function(args: any?)
			root.Visible = true
			if typeof(args) == "table" and args.view == "waiting" and myRoom then
				setView("waiting")
				paintWaiting(myRoom)
			else
				setView("list")
			end
			refresh()
		end,
		hide = hide,
		visible = function()
			return root.Visible
		end,
	}
end

return Rooms
