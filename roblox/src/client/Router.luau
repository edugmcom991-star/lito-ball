--!strict
-- Troca de telas. Telas "base" (menu, páginas, HUD) são exclusivas; janelas ficam por cima.
local Router = {}

export type Screen = {
	show: (args: any?) -> (),
	hide: () -> (),
	visible: () -> boolean,
}

local screens: { [string]: Screen } = {}
local BASE = { menu = true, page = true, hud = true }
local current: string? = nil

function Router.register(name: string, screen: Screen)
	screens[name] = screen
end

function Router.get(name: string): Screen?
	return screens[name]
end

function Router.show(name: string, args: any?)
	local s = screens[name]
	assert(s, "tela desconhecida: " .. name)
	if BASE[name] then
		for other, os in screens do
			if BASE[other] and other ~= name then
				os.hide()
			end
		end
		current = name
	end
	s.show(args)
end

function Router.hide(name: string)
	local s = screens[name]
	if s then
		s.hide()
	end
end

function Router.current(): string?
	return current
end

-- Aviso flutuante (.power-toast), definido pela HUD
Router.toast = function(_msg: string) end

return Router
