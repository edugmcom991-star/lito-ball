--!strict
-- Catálogo do LitoBall (portado de js/config.js). Fonte única para cliente e servidor.

export type Shirt = { id: string, name: string, price: number, description: string, colors: { string }, badge: string }
export type Power = { id: string, name: string, price: number, description: string, cooldown: number }
export type Avatar = { id: string, name: string, price: number, rarity: string, description: string, icon: string }
export type Card = {
	id: string,
	name: string,
	price: number,
	theme: string,
	badge: string,
	iconId: string,
	rarity: string,
	description: string,
	colors: { string },
}
export type Mission = { id: string, title: string, desc: string, target: number, reward: number }
export type Position = { id: string, label: string }
export type Nationality = { code: string, name: string }
export type PitchTheme = { id: string, name: string, subtitle: string }
export type Mode = { id: string, chip: string, name: string, desc: string, icon: string, tone: string }

local Catalog = {}

Catalog.WELCOME_BONUS = 500000

Catalog.Shirts = {
	{ id = "flamengo", name = "Flamengo", price = 500, description = "Camisa rubro-negra com escudo vetorial CRF.", colors = { "#171717", "#c8102e" }, badge = "CRF" },
	{ id = "vasco", name = "Vasco da Gama", price = 750, description = "Camisa preta e branca com faixa diagonal e cruz.", colors = { "#111111", "#f5f5f5" }, badge = "✚" },
	{ id = "santos", name = "Santos", price = 1000, description = "Listras alvinegras com detalhes dourados.", colors = { "#111111", "#f8f8f8" }, badge = "SFC" },
	{ id = "decisao", name = "Decisão Futebol Clube", price = 1500, description = "Camisa azul e branca com escudo DFC.", colors = { "#1769aa", "#f2f7ff" }, badge = "DFC" },
} :: { Shirt }

Catalog.Powers = {
	{ id = "cannon", name = "Chute de Pistola", price = 1000, cooldown = 8, description = "Arma o próximo chute com força explosiva e animação de disparo." },
	{ id = "sprint", name = "Speedster", price = 800, cooldown = 12, description = "Explosão feral em velocidade máxima com o arranque da pantera escarlate, rastro de garras rubi e onda sônica." },
	{ id = "phantom", name = "Drible da Abelha", price = 1200, cooldown = 12, description = "Drible acrobático de Meguru Bachira: dá um chapéu aéreo por cima do adversário com asas douradas e favos de mel." },
	{ id = "vision", name = "Visão de Campo", price = 1000, cooldown = 16, description = "Por 20s, revela padrões táticos, aumenta a velocidade e libera um passe longo, curvo e teleguiado para um aliado." },
	{ id = "curve", name = "Curva Impossível", price = 1200, cooldown = 12, description = "Mostra a prévia em arco e dispara um chute com efeito Magnus letal rumo ao gol." },
	{ id = "twoOne", name = "Toque e Passa", price = 1500, cooldown = 18, description = "Tabela rápida com devolução de primeira e arrancada." },
	{ id = "snakeTackle", name = "Bote da Serpente", price = 1500, cooldown = 20, description = "Avança em bote instantâneo contra o portador para desarmar com precisão." },
	{ id = "control", name = "Domínio Perfeito", price = 800, cooldown = 10, description = "Amortece e cola a bola no pé instantaneamente ao ativar perto dela." },
	{ id = "eagle", name = "Salto de Águia", price = 1000, cooldown = 11, description = "Estende bem o alcance do próximo chute ou interceptação até executar o golpe." },
	{ id = "sniper", name = "Instinto de Artilheiro", price = 1500, cooldown = 14, description = "Chute potente e certeiro ao finalizar na zona ofensiva." },
	{ id = "shadow", name = "WEB", price = 1200, cooldown = 15, description = "Conjura uma teia tática no gramado (4,5s) que prende o adversário ao entrar, zera sua velocidade e interrompe arrancadas e habilidades." },
	{ id = "copy", name = "Camaleão", price = 1800, cooldown = 16, description = "Copia a última habilidade usada pelo adversário: aperte para copiar e aperte de novo em até 10s para usar." },
	{ id = "ego", name = "Despertar do Ego", price = 2000, cooldown = 18, description = "Aumenta bastante a velocidade e potência de chute por 5 segundos." },
} :: { Power }

-- Ícone vetorial de cada poder (no original é o fallback SVG; os retratos de anime NÃO vão ao Roblox)
Catalog.SkillIcons = {
	cannon = "icon-skill-cannon",
	sprint = "icon-skill-sprint",
	phantom = "icon-skill-phantom",
	vision = "icon-skill-vision",
	curve = "icon-skill-curve",
	twoOne = "icon-skill-twoOne",
	snakeTackle = "icon-skill-snakeTackle",
	control = "icon-skill-control",
	eagle = "icon-skill-eagle",
	sniper = "icon-skill-sniper",
	shadow = "icon-skill-shadow",
	ego = "icon-skill-ego",
	copy = "icon-palette",
} :: { [string]: string }

Catalog.Avatars = {
	{ id = "pfp_default", name = "Brasão Padrão", price = 0, rarity = "Inicial", icon = "icon-career", description = "Emblema padrão do atleta Litoball para usar desde a primeira partida." },
	{ id = "pfp_isagi", name = "Yoichi Isagi", price = 400, rarity = "Egoísta", icon = "icon-career", description = "Foto de perfil oficial de Yoichi Isagi para exibir na sua Cartinha e Carreira." },
	{ id = "pfp_kurona", name = "Ranze Kurona", price = 500, rarity = "Tubarão Rápido", icon = "icon-career", description = "Foto de perfil exclusiva de Kurona, mestre das tabelas em alta velocidade." },
	{ id = "pfp_aiku", name = "Oliver Aiku", price = 700, rarity = "Muralha Defensiva", icon = "icon-career", description = "Foto de perfil de Oliver Aiku com aura defensiva de capitão." },
	{ id = "pfp_sae", name = "Sae Itoshi", price = 800, rarity = "New Gen XI", icon = "icon-career", description = "Foto de perfil premium de Sae Itoshi para atletas de elite." },
} :: { Avatar }

Catalog.Cards = {
	{ id = "card_gold", name = "Card Ouro Clássico", price = 0, theme = "gold", badge = "FUT", iconId = "icon-card-gold", rarity = "Ouro Lendário", description = "Edição Ouro Lendário premium com filigrana geométrica, moldura dupla esculpida e brilho metálico.", colors = { "#fef08a", "#d97706", "#78350f" } },
	{ id = "card_dino", name = "Card Dinossauro", price = 1500, theme = "dino", badge = "REX", iconId = "icon-card-dino", rarity = "Pré-Histórico", description = "Arte pré-histórica jurássica com T-Rex estilizado, iluminação esmeralda e bordas de âmbar.", colors = { "#86efac", "#15803d", "#14532d" } },
	{ id = "card_waifu", name = "Card Anime Waifu", price = 1800, theme = "waifu", badge = "KWI", iconId = "icon-card-waifu", rarity = "Kawaii Edition", description = "Visual exclusivo estilo anime com acabamento perolado, bordas pastel e detalhes em rosa brilhante.", colors = { "#fbcfe8", "#f43f5e", "#be185d" } },
	{ id = "card_isagi", name = "Card Yoichi Isagi", price = 2000, theme = "isagi", badge = "ACE", iconId = "icon-card-isagi", rarity = "Blue Lock Ace", description = "Tema cibernético com peças de quebra-cabeça holográficas, visão espacial e verde fluorescente.", colors = { "#4ade80", "#059669", "#064e3b" } },
	{ id = "card_chigiri", name = "Card Hyoma Chigiri", price = 2000, theme = "chigiri", badge = "SPD", iconId = "icon-card-chigiri", rarity = "Pantera Vermelha", description = "Tema da Pantera Vermelha em rosa-choque e rubi incandescente com faíscas cortantes de velocidade.", colors = { "#fda4af", "#e11d48", "#881337" } },
	{ id = "card_kurumi", name = "Card Kurumi", price = 2200, theme = "kurumi", badge = "KRM", iconId = "icon-card-kurumi", rarity = "Crimson Clockwork", description = "Edição sombria carmesim e ouro envelhecido com estética de engrenagens temporais e aura gótica.", colors = { "#fb7185", "#991b1b", "#1c1917" } },
} :: { Card }

-- Cor da borda de cada tema de carta (style.css .card-theme-*)
Catalog.CardBorder = {
	gold = "#fde047",
	dino = "#4ade80",
	waifu = "#f9a8d4",
	isagi = "#34d399",
	chigiri = "#fb7185",
	kurumi = "#f43f5e",
} :: { [string]: string }

Catalog.Positions = {
	{ id = "ATA", label = "Atacante" },
	{ id = "MEI", label = "Meia" },
	{ id = "ALA", label = "Ala / Ponta" },
	{ id = "ZAG", label = "Zagueiro / Fixo" },
	{ id = "GOL", label = "Goleiro-Linha" },
} :: { Position }

Catalog.Nationalities = {
	{ code = "BR", name = "Brasil" },
	{ code = "JP", name = "Japão" },
	{ code = "AR", name = "Argentina" },
	{ code = "FR", name = "França" },
	{ code = "ES", name = "Espanha" },
	{ code = "DE", name = "Alemanha" },
	{ code = "EN", name = "Inglaterra" },
	{ code = "PT", name = "Portugal" },
	{ code = "IT", name = "Itália" },
	{ code = "UY", name = "Uruguai" },
} :: { Nationality }

Catalog.PitchThemes = {
	{ id = "classic", name = "Campo Clássico", subtitle = "Grama verde natural" },
	{ id = "futsal", name = "Quadra de Futsal", subtitle = "Piso amadeirado & área D" },
	{ id = "cyber", name = "Arena Futurista", subtitle = "Neon ciano & grade tática" },
	{ id = "jurassic", name = "Arena Jurássica", subtitle = "Fóssil T-Rex & bordas âmbar" },
} :: { PitchTheme }

Catalog.Modes = {
	{ id = "training", chip = "SOLO", name = "Treino Livre", desc = "Sem placar · pratique chutes e dribles", icon = "icon-training", tone = "emerald" },
	{ id = "match", chip = "1v1", name = "1v1 Clássico", desc = "Duelo direto · 3 min ou 5 gols", icon = "icon-duel-1v1", tone = "amber" },
	{ id = "2v2", chip = "2v2", name = "2v2 Duplas", desc = "Arena ampla · tabelas e passes", icon = "icon-duo-2v2", tone = "cyan" },
	{ id = "3v3", chip = "3v3", name = "3v3 Trios", desc = "Campo expandido · fixo e alas", icon = "icon-duo-2v2", tone = "violet" },
	{ id = "4v4", chip = "4v4", name = "4v4 Tático", desc = "Formação com pivô, alas e fixo", icon = "icon-duo-2v2", tone = "rose" },
	{ id = "5v5", chip = "5v5", name = "5v5 Completo", desc = "Arena máxima · goleiro-linha ativo", icon = "icon-duo-2v2", tone = "gold" },
} :: { Mode }

Catalog.Missions = {
	daily = {
		{ id = "d_play_2", title = "Aquecimento na Arena", desc = "Jogue 2 partidas oficiais (1v1 ou 2v2).", target = 2, reward = 120 },
		{ id = "d_goals_5", title = "Faro de Gol", desc = "Marque 5 gols em partidas (1v1 ou 2v2).", target = 5, reward = 150 },
		{ id = "d_powers_4", title = "Mestre das Habilidades", desc = "Ative qualquer poder equipado 4 vezes.", target = 4, reward = 140 },
		{ id = "d_win_1", title = "Vencedor do Dia", desc = "Vença 1 partida no modo 1v1 ou 2v2.", target = 1, reward = 220 },
	},
	weekly = {
		{ id = "w_play_10", title = "Maratona Semanal", desc = "Complete 10 partidas oficiais na semana.", target = 10, reward = 600 },
		{ id = "w_goals_25", title = "Artilharia Pesada", desc = "Marque 25 gols somados em 1v1 e 2v2.", target = 25, reward = 750 },
		{ id = "w_wins_5", title = "Sequência Vitoriosa", desc = "Conquiste 5 vitórias em partidas oficiais.", target = 5, reward = 900 },
		{ id = "w_win_2v2_3", title = "Sintonia de Dupla", desc = "Vença 3 partidas no modo 2v2 — Duplas.", target = 3, reward = 850 },
	},
	lifetime = {
		{ id = "l_first_goal", title = "Primeiro Gol na História", desc = "Marque seu 1º gol em partida oficial.", target = 1, reward = 500 },
		{ id = "l_unlock_3", title = "Colecionador de Elite", desc = "Desbloqueie 3 itens (camisas ou poderes) na Loja.", target = 3, reward = 1200 },
		{ id = "l_win_1v1_5", title = "Rei do Duelo 1v1", desc = "Vença 5 partidas no modo clássico 1v1.", target = 5, reward = 1500 },
		{ id = "l_win_2v2_5", title = "Campeão das Duplas", desc = "Vença 5 partidas no modo 2v2.", target = 5, reward = 1800 },
		{ id = "l_goals_50", title = "Artilheiro Lendário", desc = "Alcance 50 gols marcados em partidas oficiais.", target = 50, reward = 2500 },
		{ id = "l_matches_25", title = "Veterano do Litoball", desc = "Conclua 25 partidas oficiais na carreira.", target = 25, reward = 3000 },
	},
} :: { [string]: { Mission } }

Catalog.MissionTabs = {
	{ key = "daily", label = "Diárias", hint = "Renova todo dia à 00:00 (horário local)" },
	{ key = "weekly", label = "Semanais", hint = "Renova toda segunda-feira" },
	{ key = "lifetime", label = "De Vida", hint = "Conquistas permanentes da conta (1x por carreira)" },
}

Catalog.ColorPresets = { "#2b70f6", "#10b981", "#f59e0b", "#8b5cf6", "#06b6d4", "#ec4899" }

function Catalog.find<T>(list: { T }, id: string): T?
	for _, item in list do
		if (item :: any).id == id then
			return item
		end
	end
	return nil
end

function Catalog.hasNationality(code: string): boolean
	for _, n in Catalog.Nationalities do
		if n.code == code then
			return true
		end
	end
	return false
end

return Catalog
