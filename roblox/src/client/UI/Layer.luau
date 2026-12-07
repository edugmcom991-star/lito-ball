--!strict
-- Camadas de tela: fundo em tela cheia + área de desenho 1280x720 (16:9) que escala para qualquer tela.
-- A área usa Scale + UIAspectRatioConstraint; dentro dela, UIScale mantém textos e medidas proporcionais.
local Kit = require(script.Parent:WaitForChild("Kit"))

local Layer = {}

Layer.W = 1280
Layer.H = 720

export type Layer = {
	root: Frame, -- tela cheia (fundos)
	design: Frame, -- 1280x720 lógico, escalado
	scale: UIScale,
}

local gui: ScreenGui? = nil

function Layer.setGui(g: ScreenGui)
	gui = g
end

function Layer.create(name: string, z: number): Layer
	assert(gui, "Layer.setGui primeiro")
	local root = Kit.box({ Name = name, Size = UDim2.fromScale(1, 1), ZIndex = z, Visible = false, Parent = gui })
	-- área 16:9 centralizada (Scale + AspectRatio)
	local frame = Kit.box({
		Name = "Frame16x9",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromScale(1, 1),
		ZIndex = 10,
		Parent = root,
	})
	Kit.new("UIAspectRatioConstraint", { AspectRatio = Layer.W / Layer.H, AspectType = Enum.AspectType.FitWithinMaxSize, Parent = frame })
	local design = Kit.box({
		Name = "Design",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(Layer.W, Layer.H),
		ZIndex = 10,
		Parent = frame,
	})
	local scale = Kit.new("UIScale", { Parent = design }) :: UIScale
	local function fit()
		local w = frame.AbsoluteSize.X
		if w > 0 then
			scale.Scale = w / Layer.W
		end
	end
	frame:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit)
	fit()
	return { root = root, design = design, scale = scale }
end

return Layer
