--!strict
-- Central de Missões (renderMissions do menus.js) — só visual nesta etapa
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Catalog = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Catalog"))
local UI = script.Parent.Parent
local Kit = require(UI:WaitForChild("Kit"))
local Widgets = require(UI:WaitForChild("Widgets"))
local Client = UI.Parent
local Router = require(Client:WaitForChild("Router"))
local State = require(Client:WaitForChild("State"))
local PageShell = require(script.Parent:WaitForChild("PageShell"))

local Missions = {}

local function readyCount(tab: string): number
	local bucket = (State.profile.missions :: any)[tab]
	local n = 0
	for _, m in Catalog.Missions[tab] do
		if (bucket.progress[m.id] or 0) >= m.target and not bucket.claimed[m.id] then
			n += 1
		end
	end
	return n
end

local function missionCard(tab: string, m: Catalog.Mission): Frame
	local bucket = (State.profile.missions :: any)[tab]
	local progress = math.clamp(bucket.progress[m.id] or 0, 0, m.target)
	local claimed = bucket.claimed[m.id] == true
	local ready = progress >= m.target and not claimed

	local card = Widgets.panel(if ready
		then { gradient = { { 0, "#2c220c", 0.92 }, { 1, "#0e1322", 0.96 } }, angle = 155, radius = 14, stroke = "#fbbf24", strokeAlpha = 0.72 }
		else { gradient = { { 0, "#0d1930", 0.92 }, { 1, "#070d1b", 0.96 } }, angle = 155, radius = 14, stroke = if claimed then "#4ade80" else "#38bdf8", strokeAlpha = if claimed then 0.28 else 0.24 }, {
		Size = UDim2.fromOffset(300, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
	})
	Kit.new("UIPadding", { PaddingTop = UDim.new(0, 15), PaddingBottom = UDim.new(0, 15), Parent = card })

	-- ação à direita
	local action = Kit.box({ AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -16, 0.5, 0), Size = UDim2.fromOffset(0, 30), AutomaticSize = Enum.AutomaticSize.X, Parent = card })
	local actionW: number
	if claimed then
		local f = Kit.fill("#22c55e", 0.14, { Size = UDim2.fromOffset(0, 30), AutomaticSize = Enum.AutomaticSize.X, Parent = action })
		Kit.corner(f, 9)
		Kit.stroke(f, "#4ade80", 1, 0.45)
		Kit.padding(f, 0, 11, 0, 11)
		Kit.text({ text = "RESGATADA", size = 11, weight = 800, color = "#4ade80", auto = "X" }, { Size = UDim2.fromOffset(0, 30), Parent = f })
		actionW = 100
	elseif ready then
		local f = Kit.fill("#ffffff", 1, { Size = UDim2.fromOffset(0, 34), AutomaticSize = Enum.AutomaticSize.X, Parent = action })
		Kit.corner(f, 10)
		Kit.gradient(f, { { 0, "#f59e0b" }, { 1, "#d97706" } }, 135)
		Kit.stroke(f, "#fde047", 1, 1)
		Kit.glow(f, "#f59e0b", 0.4, 10)
		Kit.padding(f, 0, 14, 0, 14)
		Kit.text({ text = "RESGATAR", size = 12, weight = 900, color = "#0b1120", auto = "X" }, { Size = UDim2.fromOffset(0, 34), Parent = f })
		Kit.hit(f).Activated:Connect(function()
			Router.toast(State.claim(tab, m.id).message or "")
		end)
		actionW = 100
	else
		local f = Kit.fill("#0f172a", 0.75, { Size = UDim2.fromOffset(0, 30), AutomaticSize = Enum.AutomaticSize.X, Parent = action })
		Kit.corner(f, 9)
		Kit.stroke(f, "#94a3b8", 1, 0.24)
		Kit.padding(f, 0, 11, 0, 11)
		Kit.text({ text = "EM PROGRESSO", size = 11, weight = 800, color = "#94a3b8", auto = "X" }, { Size = UDim2.fromOffset(0, 30), Parent = f })
		actionW = 116
	end

	local main = Kit.box({ Position = UDim2.fromOffset(16, 0), Size = UDim2.new(1, -(32 + actionW + 14), 0, 0), AutomaticSize = Enum.AutomaticSize.Y, Parent = card })
	Kit.list(main, "Y", 6)

	local head = Kit.box({ LayoutOrder = 1, Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, Parent = main })
	local reward = Kit.fill("#f59e0b", 0.16, { AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.fromScale(1, 0.5), Size = UDim2.fromOffset(0, 22), AutomaticSize = Enum.AutomaticSize.X, Parent = head })
	Kit.corner(reward, 999)
	Kit.stroke(reward, "#fbbf24", 1, 0.45)
	Kit.padding(reward, 0, 9, 0, 9)
	Kit.list(reward, "X", 4, "Center", "Center")
	Kit.icon("icon-litocoin", 15, nil, { LayoutOrder = 1, Parent = reward })
	Kit.text({ text = "+" .. Kit.num(m.reward), size = 12, weight = 800, color = "#fde047", auto = "X" }, { LayoutOrder = 2, Size = UDim2.fromOffset(0, 22), Parent = reward })
	Kit.text({ text = m.title, size = 15, weight = 800, color = "#f8fafc", wrap = true, auto = "Y", y = "Top", lineHeight = 1.1 }, { Size = UDim2.new(1, -86, 0, 0), Parent = head })

	Kit.text({ text = m.desc, size = 12.5, color = "#cbd5e1", wrap = true, auto = "Y", y = "Top", lineHeight = 1.25 }, { LayoutOrder = 2, Parent = main })

	local prog = Kit.box({ LayoutOrder = 3, Size = UDim2.new(1, 0, 0, 16), Parent = main })
	local barW = 160
	local bar = Kit.fill("#0f172a", 0.9, { AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.fromScale(0, 0.5), Size = UDim2.new(1, -60, 0, 8), Parent = prog })
	local _ = barW
	Kit.corner(bar, 999)
	Kit.stroke(bar, "#94a3b8", 1, 0.25)
	local fill = Kit.fill("#ffffff", 1, { Size = UDim2.fromScale(progress / m.target, 1), Parent = bar })
	Kit.corner(fill, 999)
	if claimed then
		Kit.gradient(fill, { { 0, "#22c55e" }, { 1, "#4ade80" } }, 90)
	elseif ready then
		Kit.gradient(fill, { { 0, "#f59e0b" }, { 1, "#fde047" } }, 90)
	else
		Kit.gradient(fill, { { 0, "#38bdf8" }, { 1, "#22d3ee" } }, 90)
	end
	Kit.text({ text = (if claimed then m.target else progress) .. " / " .. m.target, size = 11.5, weight = 800, mono = true, color = "#e2e8f0", x = "Left" }, { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, 0, 0, 0), Size = UDim2.fromOffset(50, 16), Parent = prog })
	if claimed then
		for _, d in card:GetDescendants() do
			if d:IsA("TextLabel") then
				d.TextTransparency = 0.32
			end
		end
	end
	return card
end

function Missions.render(ctx: PageShell.Ctx)
	local inner = ctx.content:FindFirstChild("Inner") :: Frame
	Kit.list(inner, "Y", 14)
	local tabKey = State.ui.missionTab

	-- barra de abas
	local top = Kit.box({ LayoutOrder = 1, Size = UDim2.new(1, 0, 0, 44), Parent = inner })
	Kit.fill("#38bdf8", 0.22, { AnchorPoint = Vector2.new(0, 1), Position = UDim2.fromScale(0, 1), Size = UDim2.new(1, 0, 0, 1), Parent = top })
	local tabs = Kit.box({ Size = UDim2.new(0, 600, 1, -2), Parent = top })
	Kit.list(tabs, "X", 6, "Left", "Center")
	local hint = ""
	for i, t in Catalog.MissionTabs do
		local selected = t.key == tabKey
		if selected then
			hint = t.hint
		end
		local tab = Kit.box({ LayoutOrder = i, Size = UDim2.fromOffset(0, 42), AutomaticSize = Enum.AutomaticSize.X, Parent = tabs })
		local row = Kit.box({ Size = UDim2.fromOffset(0, 42), AutomaticSize = Enum.AutomaticSize.X, Parent = tab })
		Kit.padding(row, 0, 16, 0, 16)
		Kit.list(row, "X", 8, "Left", "Center")
		Kit.text({ text = Kit.upper(t.label), size = 13.5, weight = 800, color = if selected then "#f8fafc" else "#94a3b8", auto = "X" }, { LayoutOrder = 1, Size = UDim2.fromOffset(0, 42), Parent = row })
		local rc = readyCount(t.key)
		if rc > 0 then
			local b = Kit.fill("#ffffff", 1, { LayoutOrder = 2, Size = UDim2.fromOffset(19, 19), Parent = row })
			Kit.corner(b, 999)
			Kit.gradient(b, { { 0, "#f59e0b" }, { 1, "#ef4444" } }, 135)
			Kit.text({ text = tostring(rc), size = 11, weight = 900, color = "#ffffff", x = "Center" }, { Size = UDim2.fromScale(1, 1), Parent = b })
		end
		if selected then
			Kit.fill("#38bdf8", 1, { AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, 0), Size = UDim2.new(0.8, 0, 0, 3), Parent = tab })
		end
		Kit.hit(tab).Activated:Connect(function()
			State.ui.missionTab = t.key
			ctx.rerender()
		end)
	end
	Kit.text({ text = hint, size = 12, weight = 600, color = "#94a3b8", x = "Right" }, { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, 0, 0, 2), Size = UDim2.fromOffset(500, 30), Parent = top })

	local grid = Kit.box({ LayoutOrder = 2, Size = UDim2.new(1, 0, 0, 200), Parent = inner })
	local cards: { Frame } = {}
	for _, m in Catalog.Missions[tabKey] do
		table.insert(cards, missionCard(tabKey, m))
	end
	Widgets.flowGrid(grid, cards, 3, (1133 - 24) / 3, 12, 12, true)
end

return Missions
