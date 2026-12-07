--!strict
-- Créditos do Projeto (renderCredits do menus.js)
local UI = script.Parent.Parent
local Kit = require(UI:WaitForChild("Kit"))
local Widgets = require(UI:WaitForChild("Widgets"))
local PageShell = require(script.Parent:WaitForChild("PageShell"))

local Credits = {}

local PEOPLE = {
	{ role = "Criador & Direção", name = "Lito", text = "Idealizador original, designer de gameplay e desenvolvedor principal do projeto Litoball." },
	{ role = "Colaboração", name = "Rony", text = "Apoio direto no desenvolvimento, testes e sugestões de mecânicas e balanceamento." },
	{ role = "Engenharia & Assistência", name = "Codex & Antigravity", text = "Modularização de arquitetura, remodelação de IAs 2v2, rework visual, missões e animações procedurais." },
}

function Credits.render(ctx: PageShell.Ctx)
	local inner = ctx.content:FindFirstChild("Inner") :: Frame
	local wrap = Kit.box({ Size = UDim2.new(1, 0, 0, 290), Parent = inner })

	local hero = Widgets.panel({ gradient = { { 0, "#0e1b34", 0.88 }, { 1, "#070f20", 0.94 } }, angle = 135, radius = 16, stroke = "#38bdf8", strokeAlpha = 0.34 }, { Size = UDim2.fromOffset(1133, 147), Parent = wrap })
	local accent = Kit.fill("#ffffff", 1, { Size = UDim2.new(0, 5, 1, 0), Parent = hero })
	Kit.gradient(accent, { { 0, "#38bdf8" }, { 1, "#fbbf24" } }, 180)
	Kit.text({ text = "LITOBALL • CYBER-ARCADE EDITION", size = 11, weight = 800, color = "#38bdf8" }, { Position = UDim2.fromOffset(30, 24), Size = UDim2.fromOffset(500, 14), Parent = hero })
	Kit.text({ text = "Futebol de Botão Tático em Tempo Real", size = 26, weight = 900, color = "#f8fafc" }, { Position = UDim2.fromOffset(30, 46), Size = UDim2.fromOffset(900, 32), Parent = hero })
	Kit.text({
		text = "Construído com HTML5 Canvas 2D procedural, física dedicada, habilidades autorais e IA estratégica do 1v1 até 5v5 e Treino Livre.",
		size = 14,
		color = "#cbd5e1",
		wrap = true,
		y = "Top",
		lineHeight = 1.3,
	}, { Position = UDim2.fromOffset(30, 86), Size = UDim2.fromOffset(570, 44), Parent = hero })

	local cw = (1133 - 24) / 3
	for i, pr in PEOPLE do
		local c = Widgets.panel({ gradient = { { 0, "#0d182e", 0.92 }, { 1, "#070d1c", 0.96 } }, angle = 160, radius = 14, stroke = "#38bdf8", strokeAlpha = 0.28 }, {
			Position = UDim2.fromOffset((i - 1) * (cw + 12), 163),
			Size = UDim2.fromOffset(cw, 124),
			Parent = wrap,
		})
		local st = c:FindFirstChildOfClass("UIStroke") :: UIStroke
		local hit = Kit.hit(c)
		hit.MouseEnter:Connect(function()
			st.Transparency = 0.35
		end)
		hit.MouseLeave:Connect(function()
			st.Transparency = 0.72
		end)
		Kit.text({ text = Kit.upper(pr.role), size = 11, weight = 800, color = "#38bdf8" }, { Position = UDim2.fromOffset(18, 18), Size = UDim2.fromOffset(cw - 36, 14), Parent = c })
		Kit.text({ text = pr.name, size = 18, weight = 700, color = "#ffffff" }, { Position = UDim2.fromOffset(18, 39), Size = UDim2.fromOffset(cw - 36, 24), Parent = c })
		Kit.text({ text = pr.text, size = 12.5, color = "#cbd5e1", wrap = true, y = "Top", lineHeight = 1.25 }, { Position = UDim2.fromOffset(18, 69), Size = UDim2.fromOffset(cw - 36, 40), Parent = c })
	end
end

return Credits
