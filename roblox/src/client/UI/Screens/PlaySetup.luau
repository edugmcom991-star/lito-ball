--!strict
-- Janela "Escolha Modo e Estádio" (#play-setup-dialog)
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Catalog = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Catalog"))
local UI = script.Parent.Parent
local Kit = require(UI:WaitForChild("Kit"))
local Widgets = require(UI:WaitForChild("Widgets"))
local Layer = require(UI:WaitForChild("Layer"))
local Theme = require(UI:WaitForChild("Theme"))
local Client = UI.Parent
local Router = require(Client:WaitForChild("Router"))
local State = require(Client:WaitForChild("State"))

local PlaySetup = {}

local MASK = "#0d1529"

function PlaySetup.create(): Router.Screen
	local layer = Layer.create("PlaySetup", 40)
	local root, d = layer.root, layer.design
	local backdrop, win = Widgets.dialog(d, root, 760, 594, 63)

	local selMode = "match"
	local selPitch = "classic"
	local modeCards: { [string]: { frame: Frame, stroke: UIStroke } } = {}
	local pitchCards: { [string]: { stroke: UIStroke, gradient: UIGradient } } = {}

	-- pinta a seleção atual (input:checked do CSS)
	local function paint()
		for id, v in modeCards do
			local on = id == selMode
			v.frame.BackgroundColor3 = Kit.hex(if on then "#0ea5e9" else "#0f172a")
			v.frame.BackgroundTransparency = if on then 0.84 else 0.15
			v.stroke.Color = Kit.hex(if on then "#38bdf8" else "#94a3b8")
			v.stroke.Transparency = if on then 0 else 0.75
			v.stroke.Thickness = if on then 2 else 1
		end
		for id, v in pitchCards do
			local on = id == selPitch
			v.stroke.Transparency = if on then 0 else 0.76
			v.gradient.Color = if on
				then ColorSequence.new(Kit.hex("#143054"), Kit.hex("#09152b"))
				else ColorSequence.new(Kit.hex("#0f1b32"), Kit.hex("#070d1b"))
		end
	end

	Kit.pill("Configuração da Arena", { Position = UDim2.fromOffset(23, 22), Parent = win })
	Kit.text({ text = "Escolha Modo e Estádio", size = 21.6, weight = 700, color = "#f8fafc" }, { Position = UDim2.fromOffset(23, 60), Size = UDim2.fromOffset(500, 28), Parent = win })

	local close, closeHit = Kit.hudButton("", nil, { Position = UDim2.fromOffset(702, 21), Size = UDim2.fromOffset(36, 36), Parent = win })
	Kit.text({ text = "×", size = 20.8, weight = 700, color = "#f8fafc", x = "Center" }, { Size = UDim2.fromScale(1, 1), ZIndex = 2, Parent = close })
	local closeCorner = close:FindFirstChildOfClass("UICorner") :: UICorner
	closeCorner.CornerRadius = UDim.new(0, 10)

	-- Modo de jogo
	local modes = Widgets.fieldset("Modo de Jogo", MASK, { Position = UDim2.fromOffset(23, 116), Size = UDim2.fromOffset(714, 275), Parent = win })
	local cardW = (686 - 20) / 3
	local rowY = { 20, 153 }
	local rowH = { 122, 106 }
	for i, m in Catalog.Modes do
		local col = (i - 1) % 3
		local row = math.floor((i - 1) / 3) + 1
		local c = Widgets.panel({ bg = "#0f172a", alpha = 0.85, radius = 12, stroke = "#94a3b8", strokeAlpha = 0.25 }, {
			Name = "Mode_" .. m.id,
			Position = UDim2.fromOffset(15 + col * (cardW + 10), rowY[row]),
			Size = UDim2.fromOffset(cardW, rowH[row]),
			Parent = modes,
		})
		local tone = Theme.ModeTone[m.tone]
		local badge = Kit.chamfer({ c = 8, fill = tone.bg, fillAlpha = 0.22, stroke = tone.border, strokeAlpha = 0.55 }, { Position = UDim2.fromOffset(12, 11), Size = UDim2.fromOffset(38, 38), Parent = c })
		Kit.icon(m.icon, 20, tone.fg, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), ZIndex = 3, Parent = badge })
		Kit.text({ text = m.chip, size = 15, color = "#e2e8f0" }, { Position = UDim2.fromOffset(54, 26), Size = UDim2.fromOffset(80, 20), Parent = c })
		Kit.text({ text = m.name, size = 15.2, weight = 700, color = "#f8fafc" }, { Position = UDim2.fromOffset(12, 55), Size = UDim2.new(1, -24, 0, 20), Parent = c })
		Kit.text({ text = m.desc, size = 12.16, color = "#94a3b8", wrap = true, y = "Top", lineHeight = 1.1 }, { Position = UDim2.fromOffset(12, 80), Size = UDim2.new(1, -24, 0, 32), Parent = c })
		modeCards[m.id] = { frame = c, stroke = c:FindFirstChildOfClass("UIStroke") :: UIStroke }
		Kit.hit(c).Activated:Connect(function()
			selMode = m.id
			paint()
		end)
	end

	-- Estádio
	local pitches = Widgets.fieldset("Estádio / Tema do Campo", MASK, { Position = UDim2.fromOffset(23, 414), Size = UDim2.fromOffset(714, 89), Parent = win })
	local pw = (686 - 3 * 11) / 4
	for i, t in Catalog.PitchThemes do
		local c = Widgets.panel({ gradient = { { 0, "#0f1b32", 0.88 }, { 1, "#070d1b", 0.94 } }, angle = 160, radius = 11, stroke = "#38bdf8", strokeAlpha = 0.24, strokeWidth = 2 }, {
			Name = "Pitch_" .. t.id,
			Position = UDim2.fromOffset(15 + (i - 1) * (pw + 11), 20),
			Size = UDim2.fromOffset(pw, 54),
			Parent = pitches,
		})
		local prev = Kit.ui("pitch_" .. t.id, { Position = UDim2.fromOffset(11, 11), Size = UDim2.fromOffset(46, 32), Parent = c })
		Kit.corner(prev, 6)
		Kit.text({ text = t.name, size = 12.5, weight = 800, color = "#f8fafc" }, { Position = UDim2.fromOffset(67, 11), Size = UDim2.new(1, -78, 0, 16), TextTruncate = Enum.TextTruncate.AtEnd, Parent = c })
		Kit.text({ text = t.subtitle, size = 10.5, color = "#94a3b8" }, { Position = UDim2.fromOffset(67, 28), Size = UDim2.new(1, -78, 0, 14), TextTruncate = Enum.TextTruncate.AtEnd, Parent = c })
		pitchCards[t.id] = { stroke = c:FindFirstChildOfClass("UIStroke") :: UIStroke, gradient = c:FindFirstChildOfClass("UIGradient") :: UIGradient }
		Kit.hit(c).Activated:Connect(function()
			selPitch = t.id
			paint()
		end)
	end

	-- ações
	local _, cancelHit = Kit.button({ text = "Cancelar", variant = "secondary", width = 352, height = 40 }, { Position = UDim2.fromOffset(23, 527), Parent = win })
	local _, enterHit = Kit.button({ text = "Entrar na Arena", icon = "icon-play", variant = "primary", width = 352, height = 44 }, { Position = UDim2.fromOffset(385, 525), Parent = win })

	local function hide()
		root.Visible = false
	end
	closeHit.Activated:Connect(hide)
	cancelHit.Activated:Connect(hide)
	local backdropBtn = backdrop:FindFirstChildOfClass("TextButton") :: TextButton
	backdropBtn.Activated:Connect(hide)
	enterHit.Activated:Connect(function()
		if selMode == "match" then
			-- 1v1 agora é online: abre a lista de salas
			hide()
			Router.show("rooms")
			return
		end
		local res = State.play(selMode, selPitch)
		if not res.ok then
			Router.toast(res.message or "Não foi possível entrar")
			return
		end
		hide()
		State.ui.mode = selMode
		Router.show("hud", { mode = selMode })
	end)

	return {
		show = function()
			selMode, selPitch = State.ui.mode, State.profile.pitchTheme
			paint()
			root.Visible = true
		end,
		hide = hide,
		visible = function()
			return root.Visible
		end,
	}
end

return PlaySetup
