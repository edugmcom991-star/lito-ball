--!strict
-- Loja e Inventário (renderItems do menus.js). Só visual nesta etapa: os botões pedem ao servidor,
-- que responde que a loja será ativada depois.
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

local Shop = {}

type Item = {
	id: string,
	name: string,
	price: number,
	description: string,
	colors: { string }?,
	badge: string?,
	theme: string?,
	iconId: string?,
	rarity: string?,
	cooldown: number?,
}

local function itemsOf(cat: string): { Item }
	if cat == "shirts" then
		return Catalog.Shirts :: any
	elseif cat == "powers" then
		return Catalog.Powers :: any
	elseif cat == "cards" then
		return Catalog.Cards :: any
	end
	return Catalog.Avatars :: any
end

local function ownedOf(cat: string): { string }
	local p = State.profile
	if cat == "shirts" then
		return p.ownedShirts
	elseif cat == "powers" then
		return p.ownedPowers
	elseif cat == "cards" then
		return p.ownedCards
	end
	return p.ownedAvatars
end

local function equippedOf(cat: string): string?
	local p = State.profile
	if cat == "shirts" then
		return p.equippedShirt
	elseif cat == "powers" then
		return p.equippedPower
	elseif cat == "cards" then
		return p.equippedCard
	end
	return p.equippedAvatar
end

local function feedback(res: { ok: boolean, message: string? })
	Router.toast(res.message or (if res.ok then "Feito!" else "Indisponível"))
end

-- Ícone de cada tipo de item
local function itemIcon(cat: string, item: Item, parent: Instance): GuiObject
	if cat == "shirts" then
		local colors = item.colors :: { string }
		local f = Kit.fill("#ffffff", 1, { Size = UDim2.fromOffset(42, 42), Parent = parent })
		Kit.corner(f, 999)
		Kit.gradient(f, { { 0, colors[1] }, { 1, colors[2] } }, 90)
		Kit.stroke(f, "#ffffff", 2.5, 1)
		local t = Kit.text({ text = item.badge or "", size = 10, weight = 900, color = "#ffffff", x = "Center" }, { Size = UDim2.fromScale(1, 1), Parent = f })
		Kit.new("UIStroke", { Color = Color3.new(0, 0, 0), Transparency = 0.3, Thickness = 1, Parent = t })
		return f
	elseif cat == "powers" then
		local f = Kit.fill("#ffffff", 1, { Size = UDim2.fromOffset(54, 54), Parent = parent })
		Kit.corner(f, 14)
		Kit.gradient(f, { { 0, "#0b1930" }, { 1, "#172a4b" } }, 145)
		Kit.stroke(f, "#38bdf8", 2, 0.58)
		Kit.glow(f, "#0ea5e9", 0.22, 8)
		local inner = Kit.fill("#0b1324", 1, { Position = UDim2.fromOffset(2, 2), Size = UDim2.new(1, -4, 1, -4), Parent = f })
		Kit.corner(inner, 12)
		Kit.icon(Catalog.SkillIcons[item.id] or "icon-bolt", 22, "#7dd3fc", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Parent = inner })
		return f
	elseif cat == "cards" then
		local colors = item.colors :: { string }
		local f = Kit.fill("#ffffff", 1, { Size = UDim2.fromOffset(42, 42), Parent = parent })
		Kit.corner(f, 10)
		Kit.gradient(f, { { 0, colors[1] }, { 0.5, colors[2] }, { 1, colors[3] } }, 135)
		Kit.stroke(f, "#ffffff", 1.5, 0.45)
		Kit.icon(item.iconId or "icon-card", 20, "#ffffff", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Parent = f })
		return f
	end
	return Widgets.pfpBadge(44, { Parent = parent })
end

local function statusPill(text: string, kind: "owned" | "equipped", parent: Instance): Frame
	local bg, border, fg, a, ba = "#38bdf8", "#38bdf8", "#bae6fd", 0.16, 0.42
	if kind == "equipped" then
		bg, border, fg, a, ba = "#10b981", "#34d399", "#a7f3d0", 0.2, 0.55
	end
	local f = Kit.fill(bg, a, { Size = UDim2.fromOffset(0, 21), AutomaticSize = Enum.AutomaticSize.X, Parent = parent })
	Kit.corner(f, 999)
	Kit.stroke(f, border, 1, ba)
	Kit.padding(f, 0, 9, 0, 9)
	Kit.text({ text = text, size = 10.5, weight = 800, color = fg, auto = "X" }, { Size = UDim2.fromOffset(0, 21), Parent = f })
	return f
end

local function itemCard(ctx: PageShell.Ctx, cat: string, item: Item): Frame
	local inShop = ctx.page == "shop"
	local owned = table.find(ownedOf(cat), item.id) ~= nil
	local equipped = equippedOf(cat) == item.id
	local isCard = cat == "cards"

	local card = Kit.fill(if inShop then "#0b1222" else "#0d1424", if inShop then 0.58 else 0.88, {
		Size = UDim2.fromOffset(200, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		ClipsDescendants = true,
	})
	Kit.corner(card, 14)
	local stroke = Kit.stroke(card, if inShop then "#ffffff" else "#94a3b8", 1, 0.22)
	if isCard and item.theme then
		local tile = Assets.CardTiles[item.id]
		Kit.atlas(Assets.Id.cardTiles, tile.shop, { Size = UDim2.fromScale(1, 1), ScaleType = Enum.ScaleType.Crop, ZIndex = 0, Parent = card })
		stroke.Color = Kit.hex(Catalog.CardBorder[item.theme])
		stroke.Thickness = 1.5
		stroke.Transparency = 0
	end
	if equipped then
		stroke.Color = Kit.hex("#10b981")
		stroke.Transparency = 0.35
	end

	local stack = Kit.box({ Name = "Stack", Position = UDim2.fromOffset(14, 14), Size = UDim2.new(1, -28, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, ZIndex = 2, Parent = card })
	Kit.list(stack, "Y", 8)
	Kit.new("UIPadding", { PaddingBottom = UDim.new(0, 14), Parent = card })

	-- topo: ícone + selo de preço/estado
	local top = Kit.box({ LayoutOrder = 1, Size = UDim2.new(1, 0, 0, if cat == "powers" then 54 else 42), Parent = stack })
	itemIcon(cat, item, top)
	local pillHolder = Kit.box({ AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.fromScale(1, 0.5), Size = UDim2.fromOffset(0, 21), AutomaticSize = Enum.AutomaticSize.X, Parent = top })
	if equipped then
		statusPill("✓ Equipado", "equipped", pillHolder)
	elseif owned then
		statusPill("Adquirido", "owned", pillHolder)
	elseif item.price == 0 then
		statusPill("Gratuito", "owned", pillHolder)
	else
		Kit.pricePill(item.price, { Parent = pillHolder })
	end

	local title = Kit.text({ text = item.name, size = 14.5, weight = 800, color = "#ffffff" }, { LayoutOrder = 2, Size = UDim2.new(1, 0, 0, 19), Parent = stack })
	if isCard then
		Kit.new("UIStroke", { Color = Color3.new(0, 0, 0), Transparency = 0.6, Thickness = 1, Parent = title })
	end
	Kit.text({ text = item.description, size = 12, color = if isCard then "#f1f5f9" else "#b6c5d9", wrap = true, y = "Top", lineHeight = 1.2, auto = "Y" }, { LayoutOrder = 3, Parent = stack })
	local meta = if cat == "powers" then "Recarga base: " .. tostring(item.cooldown or 12) .. "s"
		elseif cat == "cards" then "Raridade: " .. (item.rarity or "Colecionável")
		elseif cat == "avatars" then "Retrato oficial de perfil"
		else "Uniforme oficial de clube"
	Kit.text({ text = meta, size = 11, weight = 600, color = if isCard then "#f1f5f9" else "#7dd3fc" }, { LayoutOrder = 4, Size = UDim2.new(1, 0, 0, 15), Parent = stack })
	-- espaço reservado para o botão fixo embaixo
	Kit.box({ LayoutOrder = 5, Size = UDim2.new(1, 0, 0, 52), Parent = stack })

	-- botão de ação, sempre colado na base (como o subgrid do CSS)
	local actionHolder = Kit.box({ Name = "Action", AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 14, 1, 0), Size = UDim2.new(1, -28, 0, 44), ZIndex = 3, Parent = card })
	if owned then
		local f, hit = Kit.button({ text = if equipped then "✓ Equipado" else "Equipar", variant = "secondary", height = 40 }, { Position = UDim2.fromOffset(0, 4), Size = UDim2.new(1, 0, 0, 40), Parent = actionHolder })
		if equipped then
			f:SetAttribute("Disabled", true)
			for _, g in f:GetDescendants() do
				if g:IsA("TextLabel") then
					g.TextTransparency = 0.1
				end
			end
		else
			hit.Activated:Connect(function()
				feedback(State.shop("equip", cat, item.id))
			end)
		end
	else
		local label = if item.price == 0 then "Resgatar" else "Comprar"
		local f, hit = Kit.button({ text = label, variant = "primary", height = 44 }, { Size = UDim2.new(1, 0, 0, 44), Parent = actionHolder })
		if item.price > 0 then
			local row = f:FindFirstChild("Row") :: Frame
			Kit.icon("icon-litocoin", 14, nil, { LayoutOrder = 3, ZIndex = 3, Parent = row })
			Kit.text({ text = Kit.num(item.price), size = 14, weight = 800, color = "#ffffff", auto = "X" }, { LayoutOrder = 4, ZIndex = 3, Size = UDim2.fromOffset(0, 44), Parent = row })
		end
		hit.Activated:Connect(function()
			feedback(State.shop("buy", cat, item.id))
		end)
	end
	return card
end

-- Barra "equipados" do inventário
local function summary(ctx: PageShell.Ctx, parent: Instance, order: number)
	local p = State.profile
	local shirt = Catalog.find(Catalog.Shirts, p.equippedShirt)
	local power = if p.equippedPower then Catalog.find(Catalog.Powers, p.equippedPower) else nil
	local cardItem = Catalog.find(Catalog.Cards, p.equippedCard) or Catalog.Cards[1]
	local avatar = Catalog.find(Catalog.Avatars, p.equippedAvatar) or Catalog.Avatars[1]

	local bar = Kit.box({ LayoutOrder = order, Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, Parent = parent })
	local grid = Kit.new("UIGridLayout", { CellSize = UDim2.fromOffset((1133 - 20) / 3, 56), CellPadding = UDim2.fromOffset(10, 10), SortOrder = Enum.SortOrder.LayoutOrder, Parent = bar })
	local _ = grid
	local function chip(i: number, icon: (Frame) -> (), label: string, value: string, btnText: string?, onBtn: (() -> ())?)
		local c = Kit.fill("#0f172a", 0.85, { LayoutOrder = i, Parent = bar })
		Kit.corner(c, 12)
		Kit.stroke(c, "#38bdf8", 1, 0.3)
		local ic = Kit.box({ Position = UDim2.fromOffset(14, 14), Size = UDim2.fromOffset(28, 28), Parent = c })
		icon(ic)
		Kit.text({ text = Kit.upper(label), size = 10.5, color = "#94a3b8" }, { Position = UDim2.fromOffset(52, 10), Size = UDim2.fromOffset(240, 14), Parent = c })
		Kit.text({ text = value, size = 13.5, weight = 700, color = "#f8fafc" }, { Position = UDim2.fromOffset(52, 26), Size = UDim2.fromOffset(240, 18), Parent = c })
		if btnText and onBtn then
			local _, hit = Kit.hudButton(btnText, nil, { AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -14, 0.5, 0), Parent = c })
			hit.Activated:Connect(onBtn)
		end
	end
	local function centered(name: string, color: string): (Frame) -> ()
		return function(f: Frame)
			Kit.icon(name, 22, color, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Parent = f })
		end
	end
	chip(1, centered("icon-shirt", "#7dd3fc"), "Camisa Equipada", if shirt then shirt.name else "Clássica (Cor Personalizada)", if shirt then "Usar Clássica" else nil, function()
		feedback(State.shop("unequip", "shirts", p.equippedShirt))
	end)
	chip(2, centered(if power then Catalog.SkillIcons[power.id] else "icon-bolt", "#7dd3fc"), "Habilidade Equipada", if power then power.name else "Nenhuma", if power then "Remover" else nil, function()
		feedback(State.shop("unequip", "powers", p.equippedPower or ""))
	end)
	chip(3, centered(cardItem.iconId, "#7dd3fc"), "Cartinha Equipada", cardItem.name)
	chip(4, function(f)
		Widgets.pfpBadge(28, { Parent = f })
	end, "Foto de Perfil", avatar.name, if avatar.id ~= "pfp_default" then "Padrão" else nil, function()
		feedback(State.shop("unequip", "avatars", p.equippedAvatar))
	end)
end

local function banner(ctx: PageShell.Ctx, cat: string, parent: Instance, order: number)
	local text: string
	local icon: string
	if cat == "cards" then
		icon = "icon-card"
		text = if ctx.page == "inventory"
			then "Escolha o tema visual da sua <b>Cartinha Oficial</b> e clique em <b>Equipar</b> para ativar na Carreira e nos gols."
			else "Desbloqueie e equipe novos visuais colecionáveis para a sua <b>Cartinha Oficial</b>."
	elseif cat == "avatars" then
		icon = "icon-user-pfp"
		text = if ctx.page == "inventory"
			then "Escolha uma <b>Foto de Perfil</b> para exibir na sua Cartinha FUT e na tela de Carreira."
			else "Desbloqueie fotos oficiais de retrato para personalizar a sua <b>Cartinha FUT</b>."
	else
		return
	end
	local f = Kit.fill("#0ea5e9", 0.12, { LayoutOrder = order, Size = UDim2.new(1, 0, 0, 38), Parent = parent })
	Kit.corner(f, 12)
	Kit.stroke(f, "#38bdf8", 1, 0.34)
	Kit.icon(icon, 18, "#38bdf8", { Position = UDim2.fromOffset(14, 9.5), Parent = f })
	Kit.text({ text = text, size = 12.5, color = "#e0f2fe", rich = true }, { Position = UDim2.fromOffset(42, 0), Size = UDim2.new(1, -56, 1, 0), Parent = f })
end

function Shop.render(ctx: PageShell.Ctx)
	local cat = State.ui.shopCategory
	local inner = ctx.content:FindFirstChild("Inner") :: Frame
	Kit.list(inner, "Y", 14)

	if ctx.page == "inventory" then
		summary(ctx, inner, 1)
	end
	banner(ctx, cat, inner, 2)

	local all = itemsOf(cat)
	local owned = ownedOf(cat)
	local list: { Item } = {}
	for _, item in all do
		if ctx.page == "shop" or table.find(owned, item.id) then
			table.insert(list, item)
		end
	end

	if ctx.page == "inventory" and #list == 0 then
		local empty = Kit.fill("#0f172a", 0.78, { LayoutOrder = 3, Size = UDim2.new(1, 0, 0, 138), Parent = inner })
		Kit.corner(empty, 14)
		Kit.stroke(empty, "#94a3b8", 1, 0.32)
		Kit.text({ text = "Você ainda não possui itens nesta categoria.", size = 16, color = "#cbd5e1", x = "Center" }, { Position = UDim2.fromOffset(0, 30), Size = UDim2.new(1, 0, 0, 20), Parent = empty })
		local _, hit = Kit.button({ text = "Visitar a Loja", icon = "icon-shop", variant = "primary", height = 48 }, { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 62), Parent = empty })
		hit.Activated:Connect(function()
			ctx.go("shop")
		end)
		return
	end

	local grid = Kit.box({ LayoutOrder = 3, Size = UDim2.new(1, 0, 0, 200), Parent = inner })
	local cols = math.min(#list, 5)
	local colW = (1133 - 12 * (cols - 1)) / cols
	local cards: { Frame } = {}
	for _, item in list do
		table.insert(cards, itemCard(ctx, cat, item))
	end
	Widgets.flowGrid(grid, cards, cols, colW, 12, 12, true)
end

return Shop
