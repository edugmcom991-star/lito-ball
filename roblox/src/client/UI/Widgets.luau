--!strict
-- Componentes maiores reutilizados pelas telas (janelas, campos, cartões)
local UserInputService = game:GetService("UserInputService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Catalog = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Catalog"))
local Kit = require(script.Parent:WaitForChild("Kit"))
local Theme = require(script.Parent:WaitForChild("Theme"))

local W = {}

type Props = Kit.Props

-- Painel arredondado com fundo, borda e cantos (equivalente a cartões CSS)
export type PanelOpts = {
	bg: string?,
	alpha: number?,
	gradient: { { any } }?,
	angle: number?,
	radius: number?,
	stroke: string?,
	strokeAlpha: number?,
	strokeWidth: number?,
}
function W.panel(o: PanelOpts, props: Props?): Frame
	local p: Props = props or {}
	local f: Frame
	if o.gradient then
		p.BackgroundColor3 = Color3.new(1, 1, 1)
		p.BackgroundTransparency = 0
		p.BorderSizePixel = 0
		f = Kit.new("Frame", p)
		Kit.gradient(f, o.gradient, o.angle)
	else
		f = Kit.fill(o.bg or "#0f172a", o.alpha or 1, p)
	end
	Kit.corner(f, o.radius or 14)
	if o.stroke then
		Kit.stroke(f, o.stroke, o.strokeWidth or 1, o.strokeAlpha or 1)
	end
	return f
end

-- Janela (dialog.cyber-dialog) com fundo escurecido. Retorna (overlay, janela)
function W.dialog(layerDesign: Frame, layerRoot: Frame, width: number, height: number, top: number): (Frame, Frame)
	local backdrop = Kit.fill("#020617", 0.76, { Name = "Backdrop", Size = UDim2.fromScale(1, 1), ZIndex = 1, Parent = layerRoot })
	Kit.new("TextButton", { BackgroundTransparency = 1, Text = "", Size = UDim2.fromScale(1, 1), AutoButtonColor = false, Parent = backdrop })
	local win = W.panel({
		gradient = { { 0, "#0a1122", 0.98 }, { 1, "#0f172a", 0.98 } },
		angle = 165,
		radius = 18,
		stroke = "#38bdf8",
		strokeAlpha = 0.42,
	}, { Name = "Dialog", Position = UDim2.fromOffset((1280 - width) / 2, top), Size = UDim2.fromOffset(width, height), Parent = layerDesign })
	Kit.ui("glow", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0.5, 24), Size = UDim2.new(1, 120, 1, 120), ImageColor3 = Color3.new(0, 0, 0), ImageTransparency = 0.15, ZIndex = 0, Parent = layerDesign })
	return backdrop, win
end

-- fieldset com legenda que interrompe a borda
function W.fieldset(legend: string, maskColor: string, props: Props?): Frame
	local f = W.panel({ bg = "#0f172a", alpha = 0.56, radius = 12, stroke = "#94a3b8", strokeAlpha = 0.22 }, props)
	local lg = Kit.fill(maskColor, 1, { Name = "Legend", Position = UDim2.fromOffset(14, -8), Size = UDim2.fromOffset(0, 16), AutomaticSize = Enum.AutomaticSize.X, ZIndex = 3, Parent = f })
	Kit.padding(lg, 0, 8, 0, 8)
	Kit.text({ text = Kit.upper(legend), size = 12.5, weight = 700, color = "#7dd3fc", auto = "X" }, { Size = UDim2.fromOffset(0, 16), ZIndex = 3, Parent = lg })
	return f
end

-- Campo de texto (.profile-field input)
function W.input(value: string, maxLen: number, props: Props?): (Frame, TextBox)
	local f = W.panel({ bg = "#020617", alpha = 0.72, radius = 10, stroke = "#94a3b8", strokeAlpha = 0.32 }, props)
	local box = Kit.new("TextBox", {
		BackgroundTransparency = 1,
		Size = UDim2.new(1, -22, 1, 0),
		Position = UDim2.fromOffset(11, 0),
		Text = value,
		PlaceholderText = "Seu apelido em campo",
		PlaceholderColor3 = Theme.C.muted,
		TextColor3 = Theme.C.text,
		TextSize = 14.7,
		FontFace = Theme.font(400),
		TextXAlignment = Enum.TextXAlignment.Left,
		ClearTextOnFocus = false,
		Parent = f,
	}) :: TextBox
	local st = f:FindFirstChildOfClass("UIStroke") :: UIStroke
	box.Focused:Connect(function()
		st.Color = Theme.C.cyan
		st.Transparency = 0
		st.Thickness = 2
	end)
	box.FocusLost:Connect(function()
		st.Color = Theme.C.slate
		st.Transparency = 0.68
		st.Thickness = 1
	end)
	box:GetPropertyChangedSignal("Text"):Connect(function()
		if utf8.len(box.Text) and (utf8.len(box.Text) :: number) > maxLen then
			box.Text = string.sub(box.Text, 1, (utf8.offset(box.Text, maxLen + 1) :: number) - 1)
		end
	end)
	return f, box
end

-- Seletor (substitui o <select>): botão + lista suspensa
export type Option = { value: string, label: string }
function W.select(options: { Option }, current: string, onPick: (string) -> (), props: Props?): Frame
	local f = W.panel({ bg = "#020617", alpha = 0.72, radius = 10, stroke = "#94a3b8", strokeAlpha = 0.32 }, props)
	local function labelOf(v: string): string
		for _, o in options do
			if o.value == v then
				return o.label
			end
		end
		return v
	end
	local label = Kit.text({ text = labelOf(current), size = 14.7, color = Theme.C.text }, { Position = UDim2.fromOffset(15, 0), Size = UDim2.new(1, -40, 1, 0), Parent = f })
	Kit.icon("icon-back", 12, Theme.C.text, { AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -12, 0.5, 0), Rotation = -90, Parent = f })
	local list = W.panel({ bg = "#0b1220", alpha = 1, radius = 8, stroke = "#38bdf8", strokeAlpha = 0.42 }, {
		Name = "List",
		Visible = false,
		Position = UDim2.new(0, 0, 1, 4),
		Size = UDim2.new(1, 0, 0, #options * 26 + 8),
		ZIndex = 80,
		Parent = f,
	})
	Kit.padding(list, 4)
	Kit.list(list, "Y", 0)
	for i, o in options do
		local row = Kit.new("TextButton", {
			BackgroundTransparency = 1,
			BackgroundColor3 = Theme.C.cyan,
			Size = UDim2.new(1, 0, 0, 26),
			Text = "  " .. o.label,
			TextColor3 = Theme.C.text,
			TextSize = 13.5,
			FontFace = Theme.font(500),
			TextXAlignment = Enum.TextXAlignment.Left,
			AutoButtonColor = false,
			LayoutOrder = i,
			ZIndex = 81,
			Parent = list,
		}) :: TextButton
		Kit.corner(row, 6)
		row.MouseEnter:Connect(function()
			row.BackgroundTransparency = 0.8
		end)
		row.MouseLeave:Connect(function()
			row.BackgroundTransparency = 1
		end)
		row.Activated:Connect(function()
			label.Text = o.label
			list.Visible = false
			onPick(o.value)
		end)
	end
	local hit = Kit.hit(f)
	hit.ZIndex = 5
	hit.Activated:Connect(function()
		list.Visible = not list.Visible
	end)
	return f
end

function W.nationalityOptions(): { Option }
	local out = {}
	for _, n in Catalog.Nationalities do
		table.insert(out, { value = n.code, label = n.name .. " (" .. n.code .. ")" })
	end
	return out
end

-- Bandeira (atlas UI)
function W.flag(code: string, w: number, h: number, props: Props?): ImageLabel
	local p: Props = props or {}
	p.Size = UDim2.fromOffset(w, h)
	local img = Kit.ui("flag_" .. code, p)
	Kit.corner(img, 3)
	return img
end

-- Pílulas de posição (.pos-pill-option). Retorna o container; onPick(posId)
function W.positionPills(current: string, onPick: (string) -> (), props: Props?): Frame
	local p: Props = props or {}
	p.AutomaticSize = Enum.AutomaticSize.Y
	local row = Kit.box(p)
	local layout = Kit.list(row, "X", 8)
	layout.Wraps = true
	local pills: { [string]: { frame: Frame, stroke: UIStroke } } = {}
	local function paint(sel: string)
		for id, v in pills do
			local on = id == sel
			v.frame.BackgroundColor3 = Kit.hex(if on then "#0ea5e9" else "#0f172a")
			v.frame.BackgroundTransparency = if on then 0.8 else 0.18
			v.stroke.Color = Kit.hex(if on then "#38bdf8" else "#94a3b8")
			v.stroke.Transparency = if on then 0 else 0.72
		end
	end
	for i, pos in Catalog.Positions do
		local f = Kit.fill("#0f172a", 0.82, { Size = UDim2.fromOffset(0, 33), AutomaticSize = Enum.AutomaticSize.X, LayoutOrder = i, Parent = row })
		Kit.corner(f, 10)
		local st = Kit.stroke(f, "#94a3b8", 1, 0.28)
		local inner = Kit.box({ Size = UDim2.fromOffset(0, 33), AutomaticSize = Enum.AutomaticSize.X, Parent = f })
		Kit.padding(inner, 0, 11, 0, 11)
		Kit.list(inner, "X", 6, "Left", "Center")
		Kit.text({ text = pos.id, size = 13.1, weight = 800, color = "#ffffff", auto = "X" }, { LayoutOrder = 1, Size = UDim2.fromOffset(0, 33), Parent = inner })
		Kit.text({ text = pos.label, size = 11, weight = 500, color = "#e2e8f0", auto = "X" }, { LayoutOrder = 2, Size = UDim2.fromOffset(0, 33), Parent = inner })
		pills[pos.id] = { frame = f, stroke = st }
		Kit.hit(f).Activated:Connect(function()
			paint(pos.id)
			onPick(pos.id)
		end)
	end
	paint(current)
	return row
end

-- Brasão padrão (.pfp-default-badge)
function W.pfpBadge(size: number, props: Props?): Frame
	local p: Props = props or {}
	p.Size = UDim2.fromOffset(size, size)
	local f = Kit.fill("#0f172a", 0.92, p)
	Kit.corner(f, 999)
	Kit.gradient(f, { { 0, "#38bdf8", 0.5 }, { 1, "#0f172a", 1 } }, 180)
	Kit.stroke(f, "#38bdf8", 1.5, 0.65)
	Kit.icon("icon-career", size * 0.59, "#7dd3fc", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Parent = f })
	return f
end

-- Botões de foto de perfil adquiridas (.avatar-picker-btn)
function W.avatarPicker(owned: { string }, current: string, onPick: (string) -> (), props: Props?): Frame
	local p: Props = props or {}
	p.AutomaticSize = Enum.AutomaticSize.Y
	local grid = Kit.box(p)
	local layout = Kit.list(grid, "X", 8)
	layout.Wraps = true
	local btns: { [string]: { frame: Frame, stroke: UIStroke } } = {}
	local function paint(sel: string)
		for id, v in btns do
			local on = id == sel
			v.frame.BackgroundColor3 = Kit.hex(if on then "#f59e0b" else "#0f172a")
			v.frame.BackgroundTransparency = if on then 0.84 else 0.18
			v.stroke.Color = Kit.hex(if on then "#fbbf24" else "#94a3b8")
			v.stroke.Transparency = if on then 0 else 0.72
		end
	end
	for i, av in Catalog.Avatars do
		if table.find(owned, av.id) then
			local f = Kit.fill("#0f172a", 0.82, { Size = UDim2.fromOffset(129, 83), LayoutOrder = i, Parent = grid })
			Kit.corner(f, 10)
			local st = Kit.stroke(f, "#94a3b8", 1, 0.28)
			W.pfpBadge(44, { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 10), Parent = f })
			Kit.text({ text = av.name, size = 12.2, color = "#e2e8f0", x = "Center" }, { Position = UDim2.fromOffset(0, 58), Size = UDim2.new(1, 0, 0, 16), Parent = f })
			btns[av.id] = { frame = f, stroke = st }
			Kit.hit(f).Activated:Connect(function()
				paint(av.id)
				onPick(av.id)
			end)
		end
	end
	paint(current)
	return grid
end

-- Disco do jogador (botão com número), como Player.draw do canvas
function W.playerDisc(color: string, number: number, size: number, props: Props?): Frame
	local p: Props = props or {}
	p.Size = UDim2.fromOffset(size, size)
	local f = Kit.fill(color, 1, p)
	Kit.corner(f, 999)
	Kit.stroke(f, "#000000", math.max(2, size * 0.04), 0.72)
	Kit.gradient(f, { { 0, "#ffffff", 1 }, { 0.55, "#dddddd", 1 }, { 1, "#9a9a9a", 1 } }, 160)
	local ring = Kit.box({ AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(0.72, 0.72), Parent = f })
	Kit.corner(ring, 999)
	Kit.stroke(ring, "#ffffff", math.max(1, size * 0.022), 0.32)
	local t = Kit.text({ text = tostring(number), size = size * 0.4, weight = 800, color = "#ffffff", x = "Center" }, { Name = "Number", Size = UDim2.fromScale(1, 1), Parent = f })
	Kit.new("UIStroke", { Color = Color3.new(0, 0, 0), Transparency = 0.5, Thickness = math.max(1, size * 0.025), Parent = t })
	return f
end

-- Interruptor de caixa (.toggle-row)
function W.checkbox(text: string, checked: boolean, onChange: (boolean) -> (), props: Props?): Frame
	local p: Props = props or {}
	p.Size = p.Size or UDim2.fromOffset(260, 20)
	local f = Kit.box(p)
	local box = Kit.fill("#ffffff", 1, { Size = UDim2.fromOffset(17, 17), Position = UDim2.fromOffset(0, 1.5), Parent = f })
	Kit.corner(box, 3)
	local st = Kit.stroke(box, "#767676", 1, 1)
	local mark = Kit.text({ text = "✓", size = 13, weight = 900, color = "#ffffff", x = "Center" }, { Size = UDim2.fromScale(1, 1), Parent = box })
	Kit.text({ text = text, size = 13, weight = 600, color = "#e2e8f0" }, { Position = UDim2.fromOffset(26, 0), Size = UDim2.new(1, -26, 1, 0), Parent = f })
	local state = checked
	local function paint()
		box.BackgroundColor3 = if state then Theme.C.cyan else Color3.new(1, 1, 1)
		st.Color = if state then Theme.C.cyan else Kit.hex("#767676")
		mark.Visible = state
	end
	paint()
	Kit.hit(f).Activated:Connect(function()
		state = not state
		paint()
		onChange(state)
	end)
	return f
end

-- Controle deslizante (input range)
function W.slider(value: number, onChange: (number) -> (), props: Props?): Frame
	local p: Props = props or {}
	p.Size = p.Size or UDim2.new(1, 0, 0, 16)
	local f = Kit.box(p)
	local track = Kit.fill("#efefef", 1, { AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.fromScale(0, 0.5), Size = UDim2.new(1, 0, 0, 8), Parent = f })
	Kit.corner(track, 4)
	Kit.stroke(track, "#b2b2b2", 1, 1)
	local fill = Kit.fill("#38bdf8", 1, { Size = UDim2.fromScale(value / 100, 1), Parent = track })
	Kit.corner(fill, 4)
	local knob = Kit.fill("#38bdf8", 1, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(value / 100, 0.5), Size = UDim2.fromOffset(16, 16), ZIndex = 3, Parent = f })
	Kit.corner(knob, 999)
	local dragging = false
	local function setFromX(x: number)
		local rel = math.clamp((x - track.AbsolutePosition.X) / math.max(1, track.AbsoluteSize.X), 0, 1)
		local v = math.floor(rel * 100 + 0.5)
		fill.Size = UDim2.fromScale(v / 100, 1)
		knob.Position = UDim2.fromScale(v / 100, 0.5)
		onChange(v)
	end
	local hit = Kit.hit(f)
	hit.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			dragging = true
			setFromX(input.Position.X)
		end
	end)
	UserInputService.InputChanged:Connect(function(input)
		if dragging and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
			setFromX(input.Position.X)
		end
	end)
	UserInputService.InputEnded:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			dragging = false
		end
	end)
	return f
end

-- Distribui filhos em grade de `cols` colunas com largura fixa; a altura de cada linha
-- é a do filho mais alto (como grid/subgrid do CSS). Filhos devem ter AutomaticSize Y.
function W.flowGrid(container: Frame, items: { Frame }, cols: number, colW: number, gapX: number, gapY: number, equalize: boolean?)
	for i, item in items do
		item.Size = UDim2.fromOffset(colW, item.Size.Y.Offset)
		item.Position = UDim2.fromOffset(((i - 1) % cols) * (colW + gapX), 0)
		item.Parent = container
	end
	local function relayout()
		local y = 0
		local row = 0
		while row * cols < #items do
			local maxH = 0
			for c = 1, cols do
				local item = items[row * cols + c]
				if item then
					local ratio = if item.AbsoluteSize.X > 0 then colW / item.AbsoluteSize.X else 1
					maxH = math.max(maxH, item.AbsoluteSize.Y * ratio)
				end
			end
			for c = 1, cols do
				local item = items[row * cols + c]
				if item then
					item.Position = UDim2.fromOffset((c - 1) * (colW + gapX), y)
					if equalize then
						item.AutomaticSize = Enum.AutomaticSize.None
						item.Size = UDim2.fromOffset(colW, maxH)
					end
				end
			end
			y += maxH + gapY
			row += 1
		end
		container.Size = UDim2.new(container.Size.X.Scale, container.Size.X.Offset, 0, math.max(0, y - gapY))
	end
	task.defer(function()
		task.wait()
		relayout()
	end)
end

return W
