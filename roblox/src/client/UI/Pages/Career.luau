--!strict
-- Modo Carreira & Cartinha Oficial (renderCareer do menus.js)
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Catalog = require(Shared:WaitForChild("Catalog"))
local Assets = require(Shared:WaitForChild("Assets"))
local UI = script.Parent.Parent
local Kit = require(UI:WaitForChild("Kit"))
local Widgets = require(UI:WaitForChild("Widgets"))
local Client = UI.Parent
local Router = require(Client:WaitForChild("Router"))
local State = require(Client:WaitForChild("State"))
local PageShell = require(script.Parent:WaitForChild("PageShell"))

local Career = {}

local function overall(c: { goals: number, matches: number, assists: number, tackles: number, saves: number }): number
	local points = c.goals * 1.5 + c.saves * 2 + c.tackles * 1.2 + c.assists * 1.4 + c.matches * 0.5
	return math.min(99, math.max(76, math.floor(76 + math.min(23, points))))
end

local function careerCard(parent: Instance)
	local p = State.profile
	local cardData = Catalog.find(Catalog.Cards, p.equippedCard) or Catalog.Cards[1]
	local c = p.career

	local showcase = Kit.box({ Position = UDim2.fromOffset(11, 0), Size = UDim2.fromOffset(254, 372), Parent = parent })
	Kit.glow(showcase, "#000000", 0.6, 26, 16)
	local themeGlow = { gold = "#f59e0b", dino = "#22c55e", waifu = "#f43f5e", isagi = "#4ade80", chigiri = "#f43f5e", kurumi = "#e11d48" }
	Kit.glow(showcase, themeGlow[cardData.theme] or "#f59e0b", 0.32, 22)
	Kit.atlas(Assets.CareerCard[cardData.theme], Assets.CareerCardRect, { Position = UDim2.fromOffset(-2, -2), Size = UDim2.fromOffset(258, 376), ZIndex = 1, Parent = showcase })

	-- topo: nota geral, posição, nacionalidade
	local block = Kit.fill("#050914", 0.45, { Position = UDim2.fromOffset(15, 15), Size = UDim2.fromOffset(60, 72), ZIndex = 3, Parent = showcase })
	Kit.corner(block, 8)
	Kit.stroke(block, "#ffffff", 1, 0.18)
	local rating = Kit.text({ text = tostring(overall(c)), size = 38, weight = 900, color = "#ffffff", x = "Center" }, { Position = UDim2.fromOffset(0, 2), Size = UDim2.new(1, 0, 0, 37), ZIndex = 3, Parent = block })
	Kit.new("UIStroke", { Color = Color3.new(0, 0, 0), Transparency = 0.55, Thickness = 1.5, Parent = rating })
	Kit.text({ text = p.position, size = 11, weight = 800, color = "#ffffff", alpha = 0.94, x = "Center" }, { Position = UDim2.fromOffset(0, 39), Size = UDim2.new(1, 0, 0, 13), ZIndex = 3, Parent = block })
	local nat = Kit.box({ Position = UDim2.fromOffset(0, 53), Size = UDim2.new(1, 0, 0, 15), ZIndex = 3, Parent = block })
	Kit.list(nat, "X", 4, "Center", "Center")
	Widgets.flag(p.nationality, 20, 14, { LayoutOrder = 1, ZIndex = 3, Parent = nat })
	Kit.text({ text = p.nationality, size = 11.2, weight = 800, color = "#f8fafc", auto = "X" }, { LayoutOrder = 2, ZIndex = 3, Size = UDim2.fromOffset(0, 15), Parent = nat })

	-- insígnia do tema
	local badgeColors = { gold = "#fde047", dino = "#86efac", waifu = "#fbcfe8", isagi = "#4ade80", chigiri = "#fda4af", kurumi = "#fde68a" }
	local badge = Kit.fill("#050914", 0.56, { AnchorPoint = Vector2.new(1, 0), Position = UDim2.fromOffset(239, 15), Size = UDim2.fromOffset(32, 32), ZIndex = 3, Parent = showcase })
	Kit.corner(badge, 8)
	Kit.stroke(badge, badgeColors[cardData.theme] or "#ffffff", 1, 0.55)
	Kit.icon(cardData.iconId, 22, badgeColors[cardData.theme] or "#ffffff", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), ZIndex = 3, Parent = badge })
	local rar = Kit.fill("#050914", 0.58, { AnchorPoint = Vector2.new(1, 0), Position = UDim2.fromOffset(239, 51), Size = UDim2.fromOffset(0, 16), AutomaticSize = Enum.AutomaticSize.X, ZIndex = 3, Parent = showcase })
	Kit.corner(rar, 999)
	Kit.stroke(rar, "#ffffff", 1, 0.22)
	Kit.padding(rar, 0, 6, 0, 6)
	Kit.text({ text = Kit.upper(cardData.rarity), size = 8.5, weight = 800, color = "#f8fafc", auto = "X" }, { Size = UDim2.fromOffset(0, 16), ZIndex = 3, Parent = rar })

	-- disco do jogador no centro
	Widgets.playerDisc(p.color, p.number, 84, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(127, 163), ZIndex = 3, Parent = showcase })

	-- nome, divisor, estatísticas e selo
	local name = Kit.text({ text = Kit.upper(p.name ~= "" and p.name or "LITO"), size = 20, weight = 900, color = "#ffffff", x = "Center" }, { Position = UDim2.fromOffset(15, 243), Size = UDim2.fromOffset(224, 24), ZIndex = 3, Parent = showcase })
	Kit.new("UIStroke", { Color = Color3.new(0, 0, 0), Transparency = 0.5, Thickness = 1.5, Parent = name })
	local div = Kit.fill("#ffffff", 1, { Position = UDim2.fromOffset(27, 273), Size = UDim2.fromOffset(200, 2), ZIndex = 3, Parent = showcase })
	Kit.gradient(div, { { 0, "#ffffff", 0 }, { 0.5, "#ffffff", 0.82 }, { 1, "#ffffff", 0 } }, 90)
	local stats = Kit.fill("#050914", 0.46, { Position = UDim2.fromOffset(17, 281), Size = UDim2.fromOffset(220, 40), ZIndex = 3, Parent = showcase })
	Kit.corner(stats, 8)
	Kit.stroke(stats, "#ffffff", 1, 0.14)
	local cells = { { c.goals, "GOL" }, { c.matches, "PJ" }, { c.assists, "AST" }, { c.tackles, "DES" }, { c.saves, "SAV" } }
	for i, cell in cells do
		local x = (i - 1) * 44
		local num = Kit.text({ text = tostring(cell[1]), size = 16, weight = 900, color = "#ffffff", x = "Center" }, { Position = UDim2.fromOffset(x, 4), Size = UDim2.fromOffset(44, 18), ZIndex = 3, Parent = stats })
		Kit.new("UIStroke", { Color = Color3.new(0, 0, 0), Transparency = 0.6, Thickness = 1, Parent = num })
		Kit.text({ text = cell[2] :: string, size = 8.5, weight = 800, color = "#ffffff", alpha = 0.84, x = "Center" }, { Position = UDim2.fromOffset(x, 23), Size = UDim2.fromOffset(44, 12), ZIndex = 3, Parent = stats })
	end
	local seal = Kit.fill("#ffffff", 0.14, { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromOffset(127, 334), Size = UDim2.fromOffset(0, 17), AutomaticSize = Enum.AutomaticSize.X, ZIndex = 3, Parent = showcase })
	Kit.corner(seal, 999)
	Kit.stroke(seal, "#ffffff", 1, 0.25)
	Kit.padding(seal, 0, 10, 0, 10)
	Kit.text({ text = Kit.upper(cardData.name), size = 8.5, weight = 900, color = "#ffffff", auto = "X" }, { Size = UDim2.fromOffset(0, 17), ZIndex = 3, Parent = seal })
end

function Career.render(ctx: PageShell.Ctx)
	local inner = ctx.content:FindFirstChild("Inner") :: Frame
	local p = State.profile
	local wrap = Kit.box({ Size = UDim2.new(1, 0, 0, 550), Parent = inner })
	careerCard(wrap)

	local rx, rw = 302, 1133 - 302
	-- estatísticas
	local metrics = Widgets.panel({ bg = "#0f172a", alpha = 0.78, radius = 14, stroke = "#38bdf8", strokeAlpha = 0.24 }, { Position = UDim2.fromOffset(rx, 0), Size = UDim2.fromOffset(rw, 191), Parent = wrap })
	local head = Kit.box({ Position = UDim2.fromOffset(20, 20), Size = UDim2.fromOffset(600, 24), Parent = metrics })
	Kit.list(head, "X", 7, "Left", "Center")
	Kit.icon("icon-career", 22, "#f8fafc", { LayoutOrder = 1, Parent = head })
	Kit.text({ text = "Estatísticas Vitais da Carreira", size = 18.7, weight = 700, color = "#f8fafc", auto = "X" }, { LayoutOrder = 2, Size = UDim2.fromOffset(0, 24), Parent = head })
	Kit.text({ text = "Seus feitos são registrados em tempo real no estádio e exibidos na sua Cartinha Oficial.", size = 13, color = "#94a3b8" }, { Position = UDim2.fromOffset(20, 51), Size = UDim2.fromOffset(780, 16), Parent = metrics })
	local tiles = {
		{ "icon-stat-ball", "Gols Totais", p.career.goals },
		{ "icon-stat-stadium", "Partidas Jogadas", p.career.matches },
		{ "icon-training", "Assistências", p.career.assists },
		{ "icon-skill-shadow", "Desarmes Certos", p.career.tackles },
		{ "icon-stat-gloves", "Defesas Milagrosas (Saves)", p.career.saves },
	}
	local tw = (rw - 40 - 40) / 5
	for i, t in tiles do
		local save = i == 5
		local tile = Kit.fill(if save then "#0ea5e9" else "#1e293b", if save then 0.14 else 0.72, { Position = UDim2.fromOffset(20 + (i - 1) * (tw + 10), 81), Size = UDim2.fromOffset(tw, 90), Parent = metrics })
		Kit.corner(tile, 10)
		Kit.stroke(tile, if save then "#38bdf8" else "#ffffff", 1, if save then 0.42 else 0.09)
		local ic = Kit.fill(if save then "#38bdf8" else "#0ea5e9", if save then 0.24 else 0.16, { AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 12, 0.5, 0), Size = UDim2.fromOffset(38, 38), Parent = tile })
		Kit.corner(ic, 10)
		Kit.stroke(ic, "#38bdf8", 1, 0.32)
		Kit.icon(t[1] :: string, 22, if save then "#e0f2fe" else "#7dd3fc", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Parent = ic })
		local info = Kit.box({ AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 60, 0.5, 0), Size = UDim2.new(1, -66, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, Parent = tile })
		Kit.list(info, "Y", 2)
		Kit.text({ text = t[2] :: string, size = 11, weight = 600, color = "#94a3b8", wrap = true, auto = "Y", y = "Top", lineHeight = 1.05 }, { LayoutOrder = 1, Parent = info })
		Kit.text({ text = tostring(t[3]), size = 20, weight = 800, color = "#f8fafc" }, { LayoutOrder = 2, Size = UDim2.new(1, 0, 0, 24), Parent = info })
	end

	-- coleção de cartinhas
	local deck = Widgets.panel({ bg = "#0f172a", alpha = 0.78, radius = 14, stroke = "#38bdf8", strokeAlpha = 0.24 }, { Position = UDim2.fromOffset(rx, 212), Size = UDim2.fromOffset(rw, 337), Parent = wrap })
	Kit.text({ text = "Coleção de Cartinhas Oficiais", size = 15, weight = 800, color = "#e2e8f0" }, { Position = UDim2.fromOffset(20, 18), Size = UDim2.fromOffset(400, 22), Parent = deck })
	local _, shopHit = Kit.hudButton("Loja de Cartinhas", "icon-shop", { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -20, 0, 16), Parent = deck })
	shopHit.Activated:Connect(function()
		ctx.go("shop", "cards")
	end)
	local dw = (rw - 40 - 36) / 4
	for i, cd in Catalog.Cards do
		local col = (i - 1) % 4
		local row = math.floor((i - 1) / 4)
		local owned = table.find(p.ownedCards, cd.id) ~= nil
		local equipped = cd.id == p.equippedCard
		local item = Kit.box({ Position = UDim2.fromOffset(20 + col * (dw + 12), 56 + row * 138), Size = UDim2.fromOffset(dw, 122), Parent = deck })
		local img = Kit.atlas(Assets.Id.cardTiles, Assets.CardTiles[cd.id].deck, { Size = UDim2.fromScale(1, 1), ScaleType = Enum.ScaleType.Crop, ImageTransparency = if owned then 0 else 0.14, Parent = item })
		Kit.corner(img, 12)
		Kit.stroke(img, Catalog.CardBorder[cd.theme], 1.5, 1)
		if equipped then
			local ring = Kit.box({ Position = UDim2.fromOffset(-4, -4), Size = UDim2.new(1, 8, 1, 8), Parent = item })
			Kit.corner(ring, 15)
			Kit.stroke(ring, "#38bdf8", 2, 1)
		end
		Kit.icon(cd.iconId, 18, "#ffffff", { Position = UDim2.fromOffset(12, 12), ZIndex = 2, Parent = item })
		local rarity = Kit.text({ text = Kit.upper(cd.rarity), size = 9, weight = 800, color = "#ffffff", alpha = 0.94, x = "Right" }, { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -12, 0, 14), Size = UDim2.fromOffset(140, 14), ZIndex = 2, Parent = item })
		Kit.new("UIStroke", { Color = Color3.new(0, 0, 0), Transparency = 0.5, Thickness = 1, Parent = rarity })
		local nm = Kit.text({ text = cd.name, size = 13, weight = 800, color = "#ffffff" }, { Position = UDim2.fromOffset(12, 44), Size = UDim2.new(1, -24, 0, 17), ZIndex = 2, Parent = item })
		Kit.new("UIStroke", { Color = Color3.new(0, 0, 0), Transparency = 0.45, Thickness = 1, Parent = nm })
		if equipped then
			local pill = Kit.fill("#22c55e", 1, { AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -12, 1, -12), Size = UDim2.fromOffset(0, 18), AutomaticSize = Enum.AutomaticSize.X, ZIndex = 2, Parent = item })
			Kit.corner(pill, 12)
			Kit.padding(pill, 0, 9, 0, 9)
			Kit.text({ text = "✓ Equipada", size = 10, weight = 800, color = "#ffffff", auto = "X" }, { Size = UDim2.fromOffset(0, 18), ZIndex = 2, Parent = pill })
		elseif owned then
			local _, hit = Kit.button({ text = "Equipar", variant = "secondary", height = 30, textSize = 11 }, { AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -12, 1, -12), ZIndex = 2, Parent = item })
			hit.Activated:Connect(function()
				Router.toast((State.shop("equip", "cards", cd.id)).message or "")
			end)
		else
			local _, hit = Kit.button({ text = "Loja (" .. cd.price .. " LC)", variant = "primary", height = 40, textSize = 11 }, { Position = UDim2.new(0, 12, 1, -52), Size = UDim2.new(1, -24, 0, 40), ZIndex = 2, Parent = item })
			hit.Activated:Connect(function()
				ctx.go("shop", "cards")
			end)
		end
	end
end

return Career
