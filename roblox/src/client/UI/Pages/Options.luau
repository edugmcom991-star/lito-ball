--!strict
-- Opções & Controles (renderOptions do menus.js). Aparência, perfil e áudio são salvos no servidor.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Catalog = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Catalog"))
local UI = script.Parent.Parent
local Kit = require(UI:WaitForChild("Kit"))
local Widgets = require(UI:WaitForChild("Widgets"))
local Client = UI.Parent
local Router = require(Client:WaitForChild("Router"))
local State = require(Client:WaitForChild("State"))
local PageShell = require(script.Parent:WaitForChild("PageShell"))

local Options = {}

local function panelCard(parent: Instance, x: number, y: number, w: number, h: number, icon: string, title: string, sub: string): Frame
	local card = Widgets.panel({ bg = "#162134", alpha = 0.88, radius = 14, stroke = "#94a3b8", strokeAlpha = 0.22 }, { Position = UDim2.fromOffset(x, y), Size = UDim2.fromOffset(w, h), Parent = parent })
	local head = Kit.box({ Position = UDim2.fromOffset(18, 16), Size = UDim2.fromOffset(w - 36, 20), Parent = card })
	Kit.list(head, "X", 7, "Left", "Center")
	Kit.icon(icon, 18, "#ffffff", { LayoutOrder = 1, Parent = head })
	Kit.text({ text = title, size = 15, weight = 800, color = "#ffffff", auto = "X" }, { LayoutOrder = 2, Size = UDim2.fromOffset(0, 20), Parent = head })
	Kit.text({ text = sub, size = 12, color = "#94a3b8" }, { Position = UDim2.fromOffset(18, 40), Size = UDim2.fromOffset(w - 36, 16), Parent = card })
	Kit.fill("#94a3b8", 0.15, { Position = UDim2.fromOffset(18, 64), Size = UDim2.fromOffset(w - 36, 1), Parent = card })
	return card
end

local function label(parent: Instance, text: string, x: number, y: number)
	Kit.text({ text = text, size = 13.1, weight = 700, color = "#cbd5e1" }, { Position = UDim2.fromOffset(x, y), Size = UDim2.fromOffset(400, 18), Parent = parent })
end

local function status(msg: string)
	Router.toast(msg)
end

function Options.render(ctx: PageShell.Ctx)
	local inner = ctx.content:FindFirstChild("Inner") :: Frame
	local p = State.profile
	local half = (1133 - 14) / 2
	local wrap = Kit.box({ Size = UDim2.new(1, 0, 0, 876), Parent = inner })

	------------------------------------------------ Personalização do Botão
	local app = panelCard(wrap, 0, 0, half, 214, "icon-palette", "Personalização do Botão", "Escolha a cor base e o número da sua camisa")
	local prev = Kit.fill("#0f172a", 0.9, { Position = UDim2.fromOffset(18, 81), Size = UDim2.fromOffset(112, 112), Parent = app })
	Kit.corner(prev, 14)
	Kit.stroke(prev, "#94a3b8", 1, 0.25)
	Kit.ui("glow", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(0.9, 0.9), ImageColor3 = Kit.hex("#2f7d3d"), ImageTransparency = 0.55, Parent = prev })
	local disc = Widgets.playerDisc(p.color, p.number, 56, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Parent = prev })
	local _ = disc

	Kit.text({ text = "COR DO SEU BOTÃO", size = 11, weight = 800, color = "#bae6fd" }, { Position = UDim2.fromOffset(150, 77), Size = UDim2.fromOffset(300, 14), Parent = app })
	for i, color in Catalog.ColorPresets do
		local active = string.lower(p.color) == color
		local sw = Kit.fill(color, 1, { Position = UDim2.fromOffset(150 + (i - 1) * 39, 98), Size = UDim2.fromOffset(30, 30), Parent = app })
		Kit.corner(sw, 999)
		Kit.stroke(sw, "#ffffff", 2, if active then 1 else 0)
		if active then
			Kit.new("UIScale", { Scale = 1.14, Parent = sw })
			Kit.glow(sw, "#ffffff", 0.4, 8)
		end
		Kit.hit(sw).Activated:Connect(function()
			local res = State.update({ color = color })
			if not res.ok then
				status(res.message or "")
			end
		end)
	end
	-- cor personalizada (círculo tracejado com a cor atual)
	local custom = Kit.fill(p.color, 1, { Position = UDim2.fromOffset(150 + 6 * 39, 98), Size = UDim2.fromOffset(30, 30), Parent = app })
	Kit.corner(custom, 999)
	Kit.stroke(custom, "#64748b", 2, 1)

	Kit.text({ text = "NÚMERO DA CAMISA", size = 11, weight = 800, color = "#bae6fd" }, { Position = UDim2.fromOffset(150, 139), Size = UDim2.fromOffset(300, 14), Parent = app })
	local numBox = Kit.fill("#0b1220", 1, { Position = UDim2.fromOffset(150, 158), Size = UDim2.fromOffset(82, 38), Parent = app })
	Kit.corner(numBox, 8)
	Kit.stroke(numBox, "#94a3b8", 1, 0.35)
	local num = Kit.new("TextBox", { BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Text = tostring(p.number), TextColor3 = Color3.new(1, 1, 1), TextSize = 17, FontFace = Font.new("rbxasset://fonts/families/BuilderSans.json", Enum.FontWeight.ExtraBold), ClearTextOnFocus = false, Parent = numBox }) :: TextBox
	num.FocusLost:Connect(function()
		local v = tonumber(num.Text)
		local clamped = math.clamp(math.floor(v or 1), 1, 99)
		num.Text = tostring(clamped)
		State.update({ number = clamped })
	end)
	Kit.text({ text = "De 1 a 99", size = 12, color = "#94a3b8" }, { Position = UDim2.fromOffset(242, 158), Size = UDim2.fromOffset(100, 38), Parent = app })

	------------------------------------------------ Perfil de Atleta & Cartinha
	local prof = panelCard(wrap, 0, 229, 1133, 308, "icon-user-pfp", "Perfil de Atleta & Cartinha", "Personalize nome, posição em campo, nacionalidade e foto de perfil exibidos na Carreira e nos gols")
	local colW = (1133 - 36 - 14) / 2
	label(prof, "Nome do Jogador", 18, 77)
	local _, nameBox = Widgets.input(p.name, 14, { Position = UDim2.fromOffset(18, 99), Size = UDim2.fromOffset(colW, 38), Parent = prof })
	nameBox.FocusLost:Connect(function()
		local res = State.update({ name = nameBox.Text, profileConfigured = true })
		status(if res.ok then "Nome salvo: " .. State.profile.name else (res.message or ""))
	end)
	local x2 = 18 + colW + 14
	label(prof, "Nacionalidade", x2, 77)
	Widgets.flag(p.nationality, 26, 18, { Position = UDim2.fromOffset(x2, 109), Parent = prof })
	Widgets.select(Widgets.nationalityOptions(), p.nationality, function(v)
		local res = State.update({ nationality = v, profileConfigured = true })
		status(if res.ok then "Nacionalidade salva: " .. v else (res.message or ""))
	end, { Position = UDim2.fromOffset(x2 + 34, 99), Size = UDim2.fromOffset(colW - 34, 38), ZIndex = 20, Parent = prof })

	label(prof, "Posição Tática", 18, 150)
	Widgets.positionPills(p.position, function(v)
		local res = State.update({ position = v, profileConfigured = true })
		status(if res.ok then "Posição definida para " .. v else (res.message or ""))
	end, { Position = UDim2.fromOffset(18, 174), Size = UDim2.fromOffset(colW, 33), Parent = prof })

	label(prof, "Foto de Perfil Equipada (adquiridas na Loja)", x2, 157)
	local _, avShop = Kit.hudButton("Abrir Loja de Fotos", nil, { AnchorPoint = Vector2.new(1, 0), Position = UDim2.fromOffset(1115, 151), Parent = prof })
	avShop.Activated:Connect(function()
		ctx.go("shop", "avatars")
	end)
	Widgets.avatarPicker(p.ownedAvatars, p.equippedAvatar, function(v)
		local res = State.update({ equippedAvatar = v, profileConfigured = true })
		status(if res.ok then "Foto de perfil atualizada!" else (res.message or ""))
	end, { Position = UDim2.fromOffset(x2, 186), Size = UDim2.fromOffset(colW, 83), Parent = prof })

	------------------------------------------------ Áudio e Efeitos
	local audio = panelCard(wrap, 0, 552, half, 168, "icon-audio", "Áudio e Efeitos", "Controle o volume dos sons e apitos da partida")
	Kit.text({ text = "Volume Geral", size = 13, weight = 700, color = "#f8fafc" }, { Position = UDim2.fromOffset(18, 79), Size = UDim2.fromOffset(200, 18), Parent = audio })
	local volLabel = Kit.text({ text = tostring(p.volume) .. "%", size = 13, weight = 800, color = "#f8fafc", x = "Right" }, { AnchorPoint = Vector2.new(1, 0), Position = UDim2.fromOffset(half - 18, 79), Size = UDim2.fromOffset(60, 18), Parent = audio })
	local pending = p.volume
	Widgets.slider(p.volume, function(v)
		volLabel.Text = tostring(v) .. "%"
		pending = v
	end, { Position = UDim2.fromOffset(18, 104), Size = UDim2.fromOffset(half - 36, 16), Parent = audio })
	task.spawn(function()
		-- envia o volume ao servidor com atraso, para não lotar o remote durante o arraste
		local last = p.volume
		while audio.Parent do
			task.wait(0.5)
			if pending ~= last then
				last = pending
				State.update({ volume = last })
			end
		end
	end)
	Widgets.checkbox("Silenciar todo o áudio", p.muted, function(v)
		State.update({ muted = v })
	end, { Position = UDim2.fromOffset(18, 132), Parent = audio })

	------------------------------------------------ Controles
	local ctr = panelCard(wrap, half + 14, 552, half, 324, "icon-gamepad", "Controles", "Clique para remapear as teclas de Chute e Habilidade")
	local rows = {
		{ "Chute", "Também funciona com Clique Esquerdo", { { if p.kickKey == "Space" then "ESPAÇO" else string.upper(p.kickKey), "accent" } }, true },
		{ "Usar Habilidade / Poder", "Ativa o poder equipado no inventário", { { string.upper(p.powerKey), "gold" } }, true },
		{ "Movimentação / Passe Especial", "Controles padrão fixos da arena", { { "WASD / Setas", nil }, { "F", nil } }, false },
	}
	for i, r in rows do
		local y = 80 + (i - 1) * 61
		local row = Kit.fill("#090e1a", 0.72, { Position = UDim2.fromOffset(18, y), Size = UDim2.fromOffset(half - 36, 52), Parent = ctr })
		Kit.corner(row, 10)
		Kit.stroke(row, "#94a3b8", 1, 0.18)
		Kit.text({ text = r[1] :: string, size = 13, weight = 700, color = "#ffffff" }, { Position = UDim2.fromOffset(12, 9), Size = UDim2.fromOffset(260, 17), Parent = row })
		Kit.text({ text = r[2] :: string, size = 11, color = "#94a3b8" }, { Position = UDim2.fromOffset(12, 27), Size = UDim2.fromOffset(260, 15), Parent = row })
		local acts = Kit.box({ AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -12, 0.5, 0), Size = UDim2.fromOffset(260, 32), Parent = row })
		Kit.list(acts, "X", 8, "Right", "Center")
		for j, k in r[3] :: { any } do
			Kit.keyBadge(k[1], k[2], { LayoutOrder = j, Parent = acts })
		end
		if r[4] then
			local _, hit = Kit.button({ text = "Alterar Tecla", variant = "secondary", width = 126, height = 32, textSize = 12, rounded = true }, { LayoutOrder = 9, Parent = acts })
			hit.Activated:Connect(function()
				Router.toast("Remapear teclas chega junto com os controles (etapa 2)")
			end)
		end
	end
	Kit.text({ text = "Pronto para personalizar.", size = 12, weight = 700, color = "#7dd3fc" }, { Position = UDim2.fromOffset(18, 280), Size = UDim2.fromOffset(250, 18), Parent = ctr })
	local _, resetHit = Kit.button({ text = "Restaurar Padrão", variant = "secondary", height = 32, textSize = 11.5, rounded = true }, { AnchorPoint = Vector2.new(1, 0), Position = UDim2.fromOffset(half - 18, 273), Parent = ctr })
	resetHit.Activated:Connect(function()
		Router.toast("Controles restaurados para ESPAÇO e Q.")
	end)
end

return Options
