--!strict
-- Moldura comum das subpáginas (#menu-page): fundo, cabeçalho, saldo, abas, conteúdo rolável e rodapé
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Assets = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Assets"))
local UI = script.Parent.Parent
local Kit = require(UI:WaitForChild("Kit"))
local Widgets = require(UI:WaitForChild("Widgets"))
local Layer = require(UI:WaitForChild("Layer"))
local Client = UI.Parent
local Router = require(Client:WaitForChild("Router"))
local State = require(Client:WaitForChild("State"))

local PageShell = {}

PageShell.X = 59
PageShell.W = 1133

PageShell.META = {
	shop = { title = "Loja Oficial Lito Coins", subtitle = "Desbloqueie camisas, habilidades e cartinhas colecionáveis para dominar a arena", panel = true },
	inventory = { title = "Seu Inventário", subtitle = "Gerencie e equipe camisas, habilidades e cartinhas adquiridas" },
	career = { title = "Modo Carreira & Cartinha Oficial", subtitle = "Sua trajetória no Litoball eternizada na sua cartinha colecionável" },
	missions = { title = "Central de Missões", subtitle = "Cumpra objetivos diários, semanais e de carreira para ganhar Lito Coins", bg = "missions" },
	options = { title = "Opções & Controles", subtitle = "Personalize seu botão, ajuste o áudio e remapeie suas teclas" },
	credits = { title = "Créditos do Projeto", subtitle = "Conheça quem construiu e evoluiu o Litoball", panel = true, bg = "credits" },
}

local CATS = {
	{ id = "shirts", label = "Camisas", icon = "icon-shirt" },
	{ id = "powers", label = "Habilidades", icon = "icon-bolt" },
	{ id = "cards", label = "Cartinhas FUT", icon = "icon-card" },
	{ id = "avatars", label = "Fotos de Perfil", icon = "icon-user-pfp" },
}

export type Ctx = {
	page: string,
	content: ScrollingFrame, -- largura 1133
	rerender: () -> (),
	go: (page: string, category: string?) -> (),
}

export type PageModule = { render: (ctx: Ctx) -> () }

function PageShell.create(pages: { [string]: PageModule }): Router.Screen
	local layer = Layer.create("Page", 15)
	local root, d = layer.root, layer.design

	Kit.fill("#040914", 1, { Size = UDim2.fromScale(1, 1), ZIndex = 0, Parent = root })
	Kit.new("ImageLabel", { BackgroundTransparency = 1, Image = Assets.Id.bgMenu, ScaleType = Enum.ScaleType.Crop, Size = UDim2.fromScale(1, 1), ZIndex = 1, Parent = root })
	local bg = Kit.atlas(Assets.Id.bgPages, Assets.Pages.default, { Size = UDim2.fromScale(1, 1), ScaleType = Enum.ScaleType.Stretch, ImageTransparency = 0.04, ZIndex = 2, Parent = root })

	local holder = Kit.box({ Name = "Holder", Size = UDim2.fromScale(1, 1), ZIndex = 3, Parent = d })
	local current = "shop"

	local function render()
		holder:ClearAllChildren()
		local meta = PageShell.META[current]
		local rect = Assets.Pages[meta.bg or "default"]
		bg.ImageRectOffset = Vector2.new(rect[1], rect[2])
		bg.ImageTransparency = if meta.bg then 0 else 0.04

		-- cabeçalho
		local headerTop = 19
		local textX = 0
		local header = Kit.box({ Name = "Header", Position = UDim2.fromOffset(PageShell.X, headerTop), Size = UDim2.fromOffset(PageShell.W, if meta.panel then 77 else 63), Parent = holder })
		if meta.panel then
			Widgets.panel({ bg = "#090e1c", alpha = 0.62, radius = 14, stroke = "#ffffff", strokeAlpha = 0.16 }, { Size = UDim2.fromScale(1, 1), Parent = header })
			textX = 17
		end
		local titleY = if meta.panel then 13 else 0
		local title = Kit.text({ text = meta.title, size = 24, weight = 900, color = if current == "shop" then "#fef08a" else "#ffffff", auto = "X" }, { Position = UDim2.fromOffset(textX, titleY), Size = UDim2.fromOffset(0, 30), ZIndex = 2, Parent = header })
		if current == "shop" then
			Kit.new("UIStroke", { Color = Kit.hex("#f59e0b"), Transparency = 0.75, Thickness = 2, Parent = title })
		end
		Kit.text({ text = meta.subtitle, size = 12.5, color = "#cbd5e1", auto = "X" }, { Position = UDim2.fromOffset(textX, titleY + 32), Size = UDim2.fromOffset(0, 16), ZIndex = 2, Parent = header })
		Kit.coinBadge(State.profile.coins, { AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, if meta.panel then -17 else 0, 0.5, 0), ZIndex = 2, Parent = header }, 18)
		local y = headerTop + (if meta.panel then 77 else 63)
		if not meta.panel then
			Kit.fill("#94a3b8", 0.2, { Position = UDim2.fromOffset(PageShell.X, 82), Size = UDim2.fromOffset(PageShell.W, 1), Parent = holder })
			y = 83
		end
		y += 14

		-- abas de categoria (Loja e Inventário)
		if current == "shop" or current == "inventory" then
			local tabW = (PageShell.W - 30) / 4
			for i, cat in CATS do
				local active = State.ui.shopCategory == cat.id
				local tab = Widgets.panel(if active
					then { gradient = { { 0, "#2563eb" }, { 1, "#1d4ed8" } }, angle = 135, radius = 12, stroke = "#93c5fd", strokeAlpha = 0.55 }
					else { bg = if current == "shop" then "#0b1222" else "#0f172a", alpha = if current == "shop" then 0.64 else 0.82, radius = 12, stroke = "#94a3b8", strokeAlpha = 0.26 }, {
					Position = UDim2.fromOffset(PageShell.X + (i - 1) * (tabW + 10), y),
					Size = UDim2.fromOffset(tabW, 38),
					Parent = holder,
				})
				if active then
					Kit.glow(tab, "#2563eb", 0.3, 10, 4)
				end
				local row = Kit.box({ Size = UDim2.fromScale(1, 1), Parent = tab })
				Kit.list(row, "X", 8, "Center", "Center")
				Kit.icon(cat.icon, 16, if active then "#ffffff" else "#cbd5e1", { LayoutOrder = 1, Parent = row })
				Kit.text({ text = cat.label, size = 13, weight = 700, color = if active then "#ffffff" else "#cbd5e1", auto = "X" }, { LayoutOrder = 2, Size = UDim2.fromOffset(0, 38), Parent = row })
				Kit.hit(tab).Activated:Connect(function()
					State.ui.shopCategory = cat.id
					render()
				end)
			end
			y += 38 + 14
		end

		-- conteúdo rolável
		local content = Kit.new("ScrollingFrame", {
			Name = "Content",
			BackgroundTransparency = 1,
			BorderSizePixel = 0,
			Position = UDim2.fromOffset(PageShell.X - 2, y - 3),
			Size = UDim2.fromOffset(PageShell.W + 14, 646 - y),
			CanvasSize = UDim2.new(),
			AutomaticCanvasSize = Enum.AutomaticSize.Y,
			ScrollBarThickness = 6,
			ScrollBarImageColor3 = Kit.hex("#38bdf8"),
			ScrollBarImageTransparency = 0.5,
			ScrollingDirection = Enum.ScrollingDirection.Y,
			Parent = holder,
		}) :: ScrollingFrame
		Kit.new("UIPadding", { PaddingTop = UDim.new(0, 3), PaddingLeft = UDim.new(0, 2), PaddingBottom = UDim.new(0, 6), Parent = content })
		Kit.box({ Name = "Inner", Size = UDim2.fromOffset(PageShell.W, 0), AutomaticSize = Enum.AutomaticSize.Y, Parent = content })

		-- rodapé
		local _, backHit = Kit.button({ text = "Voltar ao Menu", icon = "icon-back", variant = "secondary", width = PageShell.W, height = 40 }, { Position = UDim2.fromOffset(PageShell.X, 660), Parent = holder })
		backHit.Activated:Connect(function()
			Router.show("menu")
		end)

		local ctx: Ctx = {
			page = current,
			content = content,
			rerender = render,
			go = function(page: string, category: string?)
				if category then
					State.ui.shopCategory = category
				end
				current = page
				render()
			end,
		}
		pages[current].render(ctx)
	end

	State.Changed:Connect(function()
		if root.Visible then
			render()
		end
	end)

	return {
		show = function(page: any?)
			current = if typeof(page) == "string" then page else current
			root.Visible = true
			render()
		end,
		hide = function()
			root.Visible = false
		end,
		visible = function()
			return root.Visible
		end,
	}
end

return PageShell
