--!strict
-- Janela "Configure seu Perfil de Atleta" (#profile-onboarding-dialog)
local UI = script.Parent.Parent
local Kit = require(UI:WaitForChild("Kit"))
local Widgets = require(UI:WaitForChild("Widgets"))
local Layer = require(UI:WaitForChild("Layer"))
local Client = UI.Parent
local Router = require(Client:WaitForChild("Router"))
local State = require(Client:WaitForChild("State"))

local Onboarding = {}

local MASK = "#0d1529"

function Onboarding.create(): Router.Screen
	local layer = Layer.create("Onboarding", 45)
	local root, d = layer.root, layer.design
	local _, win = Widgets.dialog(d, root, 760, 542, 89)

	local draft = { name = "Lito", nationality = "BR", position = "ATA", avatar = "pfp_default" }

	Kit.pill("Boas-vindas ao Litoball", { Position = UDim2.fromOffset(23, 22), Parent = win })
	Kit.text({ text = "Configure seu Perfil de Atleta", size = 21.6, weight = 700, color = "#f8fafc" }, { Position = UDim2.fromOffset(23, 60), Size = UDim2.fromOffset(600, 28), Parent = win })
	Kit.text({
		text = "Essas informações aparecem na sua Cartinha Oficial e nas comemorações de gol. Você pode editar tudo depois em Opções.",
		size = 13.76,
		color = "#94a3b8",
		wrap = true,
		y = "Top",
		lineHeight = 1.15,
	}, { Position = UDim2.fromOffset(23, 94), Size = UDim2.fromOffset(714, 40), Parent = win })

	-- campos (montados a cada abertura para refletir o perfil)
	local body = Kit.box({ Name = "Body", Size = UDim2.fromScale(1, 1), Parent = win })

	local function build()
		body:ClearAllChildren()
		local p = State.profile
		draft.name, draft.nationality, draft.position, draft.avatar = p.name, p.nationality, p.position, p.equippedAvatar

		Kit.text({ text = "Nome no Card *", size = 13.1, weight = 700, color = "#cbd5e1" }, { Position = UDim2.fromOffset(23, 148), Size = UDim2.fromOffset(300, 18), Parent = body })
		local _, nameBox = Widgets.input(p.name, 14, { Position = UDim2.fromOffset(23, 170), Size = UDim2.fromOffset(350, 39), Parent = body })
		nameBox:GetPropertyChangedSignal("Text"):Connect(function()
			draft.name = nameBox.Text
		end)

		Kit.text({ text = "Nacionalidade", size = 13.1, weight = 700, color = "#cbd5e1" }, { Position = UDim2.fromOffset(387, 148), Size = UDim2.fromOffset(300, 18), Parent = body })
		local sel = Widgets.select(Widgets.nationalityOptions(), p.nationality, function(v)
			draft.nationality = v
		end, { Position = UDim2.fromOffset(387, 170), Size = UDim2.fromOffset(350, 39), ZIndex = 20, Parent = body })
		local _ = sel

		local pos = Widgets.fieldset("Posição em Campo", MASK, { Position = UDim2.fromOffset(23, 228), Size = UDim2.fromOffset(714, 68), Parent = body })
		Widgets.positionPills(p.position, function(v)
			draft.position = v
		end, { Position = UDim2.fromOffset(15, 20), Size = UDim2.fromOffset(686, 33), Parent = pos })

		local pics = Widgets.fieldset("Foto de Perfil (desbloqueadas)", MASK, { Position = UDim2.fromOffset(23, 315), Size = UDim2.fromOffset(714, 139), Parent = body })
		Widgets.avatarPicker(p.ownedAvatars, p.equippedAvatar, function(v)
			draft.avatar = v
		end, { Position = UDim2.fromOffset(15, 20), Size = UDim2.fromOffset(686, 83), Parent = pics })
		Kit.text({ text = 'Compre mais fotos exclusivas na Loja em "Fotos de Perfil".', size = 12.16, color = "#94a3b8" }, { Position = UDim2.fromOffset(15, 108), Size = UDim2.fromOffset(600, 16), Parent = pics })
	end

	local _, skipHit = Kit.button({ text = "Configurar depois", variant = "secondary", width = 352, height = 40 }, { Position = UDim2.fromOffset(23, 477), Parent = win })
	local _, saveHit = Kit.button({ text = "Salvar Perfil", variant = "primary", width = 352, height = 44 }, { Position = UDim2.fromOffset(385, 475), Parent = win })

	local function hide()
		root.Visible = false
	end
	skipHit.Activated:Connect(function()
		State.update({ profileConfigured = true })
		hide()
	end)
	saveHit.Activated:Connect(function()
		local res = State.update({
			name = draft.name,
			nationality = draft.nationality,
			position = draft.position,
			equippedAvatar = draft.avatar,
			profileConfigured = true,
		})
		if not res.ok then
			Router.toast(res.message or "Não foi possível salvar")
			return
		end
		hide()
		Router.toast("Perfil de " .. State.profile.name .. " salvo!")
	end)

	return {
		show = function()
			build()
			root.Visible = true
		end,
		hide = hide,
		visible = function()
			return root.Visible
		end,
	}
end

return Onboarding
