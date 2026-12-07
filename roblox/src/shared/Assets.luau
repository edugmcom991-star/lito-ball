--!strict
-- Gerado a partir de roblox_assets/map*.json (conta nova). Só imagens próprias, sem personagens/marcas.
local Assets = {}

Assets.Id = {
	icons = "rbxassetid://103635214744831",
	ui = "rbxassetid://81908953778845",
	bgMenu = "rbxassetid://89291060067765",
	bgPages = "rbxassetid://70495002539288",
	menu = "rbxassetid://83307964019885",
	nav = "rbxassetid://103073139880612",
	cardTiles = "rbxassetid://123056774331681",
}

Assets.CareerCard = {
	gold = "rbxassetid://92539199943953",
	dino = "rbxassetid://107085710939061",
	waifu = "rbxassetid://98736982311811",
	isagi = "rbxassetid://74067335146550",
	chigiri = "rbxassetid://90477546439769",
	kurumi = "rbxassetid://97398678072779",
}
-- tamanho de cada imagem de carta (2x de 254x372 + margem)
Assets.CareerCardRect = { 0, 0, 516, 752 }

Assets.Icons = {
	["icon-litocoin"] = { 0, 0, 80, 80 },
	["icon-bolt"] = { 80, 0, 80, 80 },
	["icon-fullscreen"] = { 160, 0, 80, 80 },
	["icon-exit-fullscreen"] = { 240, 0, 80, 80 },
	["icon-play"] = { 320, 0, 80, 80 },
	["icon-duel-1v1"] = { 400, 0, 80, 80 },
	["icon-duo-2v2"] = { 480, 0, 80, 80 },
	["icon-training"] = { 560, 0, 80, 80 },
	["icon-shop"] = { 640, 0, 80, 80 },
	["icon-inventory"] = { 720, 0, 80, 80 },
	["icon-options"] = { 0, 80, 80, 80 },
	["icon-credits"] = { 80, 80, 80, 80 },
	["icon-shirt"] = { 160, 80, 80, 80 },
	["icon-career"] = { 240, 80, 80, 80 },
	["icon-card"] = { 320, 80, 80, 80 },
	["icon-palette"] = { 400, 80, 80, 80 },
	["icon-audio"] = { 480, 80, 80, 80 },
	["icon-gamepad"] = { 560, 80, 80, 80 },
	["icon-back"] = { 640, 80, 80, 80 },
	["icon-skill-cannon"] = { 720, 80, 80, 80 },
	["icon-skill-sprint"] = { 0, 160, 80, 80 },
	["icon-skill-phantom"] = { 80, 160, 80, 80 },
	["icon-skill-vision"] = { 160, 160, 80, 80 },
	["icon-skill-curve"] = { 240, 160, 80, 80 },
	["icon-skill-twoOne"] = { 320, 160, 80, 80 },
	["icon-skill-snakeTackle"] = { 400, 160, 80, 80 },
	["icon-skill-control"] = { 480, 160, 80, 80 },
	["icon-skill-eagle"] = { 560, 160, 80, 80 },
	["icon-skill-sniper"] = { 640, 160, 80, 80 },
	["icon-skill-shadow"] = { 720, 160, 80, 80 },
	["icon-user-pfp"] = { 0, 240, 80, 80 },
	["icon-skill-ego"] = { 80, 240, 80, 80 },
	["icon-missions"] = { 160, 240, 80, 80 },
	["icon-stat-ball"] = { 240, 240, 80, 80 },
	["icon-stat-stadium"] = { 320, 240, 80, 80 },
	["icon-stat-gloves"] = { 400, 240, 80, 80 },
	["icon-card-gold"] = { 480, 240, 80, 80 },
	["icon-card-dino"] = { 560, 240, 80, 80 },
	["icon-card-waifu"] = { 640, 240, 80, 80 },
	["icon-card-isagi"] = { 720, 240, 80, 80 },
	["icon-card-chigiri"] = { 0, 320, 80, 80 },
	["icon-card-kurumi"] = { 80, 320, 80, 80 },
	["shield-lb"] = { 160, 320, 80, 80 },
} :: { [string]: { number } }

Assets.UI = {
	["ch24"] = { rect = { 0, 0, 208, 208 }, slice = { 100, 100, 108, 108 }, scale = 0.25 },
	["ch24s"] = { rect = { 212, 0, 208, 208 }, slice = { 100, 100, 108, 108 }, scale = 0.25 },
	["ch18"] = { rect = { 424, 0, 160, 160 }, slice = { 76, 76, 84, 84 }, scale = 0.25 },
	["ch16"] = { rect = { 588, 0, 144, 144 }, slice = { 68, 68, 76, 76 }, scale = 0.25 },
	["ch16s"] = { rect = { 736, 0, 144, 144 }, slice = { 68, 68, 76, 76 }, scale = 0.25 },
	["ch14"] = { rect = { 884, 0, 128, 128 }, slice = { 60, 60, 68, 68 }, scale = 0.25 },
	["ch14s"] = { rect = { 0, 212, 128, 128 }, slice = { 60, 60, 68, 68 }, scale = 0.25 },
	["ch14s15"] = { rect = { 132, 212, 128, 128 }, slice = { 60, 60, 68, 68 }, scale = 0.25 },
	["tw10"] = { rect = { 264, 212, 96, 96 }, slice = { 44, 44, 52, 52 }, scale = 0.25 },
	["tw10s"] = { rect = { 364, 212, 96, 96 }, slice = { 44, 44, 52, 52 }, scale = 0.25 },
	["tw8"] = { rect = { 464, 212, 80, 80 }, slice = { 36, 36, 44, 44 }, scale = 0.25 },
	["tw8s"] = { rect = { 548, 212, 80, 80 }, slice = { 36, 36, 44, 44 }, scale = 0.25 },
	["tw7"] = { rect = { 632, 212, 72, 72 }, slice = { 32, 32, 40, 40 }, scale = 0.25 },
	["tw7s"] = { rect = { 708, 212, 72, 72 }, slice = { 32, 32, 40, 40 }, scale = 0.25 },
	["pill"] = { rect = { 784, 212, 80, 88 }, slice = { 36, 2, 44, 86 }, scale = 0.25 },
	["pills"] = { rect = { 868, 212, 80, 88 }, slice = { 36, 2, 44, 86 }, scale = 0.25 },
	["glow"] = { rect = { 0, 344, 160, 160 }, slice = { 64, 64, 96, 96 }, scale = 0.5 },
	["cornerBand"] = { rect = { 164, 344, 144, 144 } },
	["flag_BR"] = { rect = { 312, 344, 96, 64 } },
	["flag_JP"] = { rect = { 412, 344, 96, 64 } },
	["flag_AR"] = { rect = { 512, 344, 96, 64 } },
	["flag_FR"] = { rect = { 612, 344, 96, 64 } },
	["flag_ES"] = { rect = { 712, 344, 96, 64 } },
	["flag_DE"] = { rect = { 812, 344, 96, 64 } },
	["flag_EN"] = { rect = { 912, 344, 96, 64 } },
	["flag_PT"] = { rect = { 0, 508, 96, 64 } },
	["flag_IT"] = { rect = { 100, 508, 96, 64 } },
	["flag_UY"] = { rect = { 200, 508, 96, 64 } },
	["pitch_classic"] = { rect = { 300, 508, 184, 128 } },
	["pitch_futsal"] = { rect = { 488, 508, 184, 128 } },
	["pitch_cyber"] = { rect = { 676, 508, 184, 128 } },
	["pitch_jurassic"] = { rect = { 0, 640, 184, 128 } },
	["title"] = { rect = { 188, 640, 700, 140 } },
} :: { [string]: any }

Assets.Menu = {
	panel = { 0, 0, 1024, 459 },
	play = { 0, 462, 856, 246 },
}

Assets.Nav = {
	shop = { 0, 0, 308, 188 },
	shop_h = { 0, 380, 308, 188 },
	inventory = { 310, 0, 308, 188 },
	inventory_h = { 310, 380, 308, 188 },
	career = { 620, 0, 308, 188 },
	career_h = { 620, 380, 308, 188 },
	missions = { 0, 190, 308, 188 },
	missions_h = { 0, 570, 308, 188 },
	options = { 310, 190, 308, 188 },
	options_h = { 310, 570, 308, 188 },
	credits = { 620, 190, 308, 188 },
	credits_h = { 620, 570, 308, 188 },
} :: { [string]: { number } }

Assets.CardTiles = {
	card_gold = { deck = { 0, 0, 256, 168 }, shop = { 0, 340, 256, 280 } },
	card_dino = { deck = { 258, 0, 256, 168 }, shop = { 258, 340, 256, 280 } },
	card_waifu = { deck = { 516, 0, 256, 168 }, shop = { 516, 340, 256, 280 } },
	card_isagi = { deck = { 0, 170, 256, 168 }, shop = { 0, 622, 256, 280 } },
	card_chigiri = { deck = { 258, 170, 256, 168 }, shop = { 258, 622, 256, 280 } },
	card_kurumi = { deck = { 516, 170, 256, 168 }, shop = { 516, 622, 256, 280 } },
} :: { [string]: { deck: { number }, shop: { number } } }

-- Campos (drawPitch do original a 2x), 4 blocos de 1000x600 por tema: sup-esq, sup-dir, inf-esq, inf-dir
Assets.Pitch = {
	classic = { "rbxassetid://124227183967389", "rbxassetid://102346716536241", "rbxassetid://78475064832368", "rbxassetid://84556920318120" },
	futsal = { "rbxassetid://126175655729498", "rbxassetid://122750575824115", "rbxassetid://101698163972341", "rbxassetid://115010883510939" },
	cyber = { "rbxassetid://86877627544931", "rbxassetid://114487162113155", "rbxassetid://117260834866645", "rbxassetid://95739131366543" },
	jurassic = { "rbxassetid://90197055506070", "rbxassetid://137518758009344", "rbxassetid://92597327155338", "rbxassetid://104722418398068" },
} :: { [string]: { string } }

-- bg_pages: 4 quadros de 512x288
Assets.Pages = {
	default = { 0, 0, 512, 288 },
	missions = { 512, 0, 512, 288 },
	credits = { 0, 288, 512, 288 },
	overlay = { 512, 288, 512, 288 },
}

-- Artes neon das habilidades (recortes das referências do eduardo, aprovados por ele em 2026-12-07).
-- w/h = tamanho em pixels da imagem enviada (usado para espelhar com ImageRectSize).
Assets.Skills = {
	pantera = { id = "rbxassetid://82419105888887", w = 367, h = 166 },
	serpente_bote = { id = "rbxassetid://137440920886157", w = 420, h = 212 },
	curva_rastro = { id = "rbxassetid://140152411607625", w = 588, h = 185 },
	visao_alvo = { id = "rbxassetid://93847753145235", w = 255, h = 180 },
	visao_olhos = { id = "rbxassetid://97573219219561", w = 385, h = 117 },
	abelha = { id = "rbxassetid://72615875720672", w = 148, h = 130 },
	abelha_bola = { id = "rbxassetid://81845179672110", w = 260, h = 188 },
	abelha_arco = { id = "rbxassetid://109751985647124", w = 355, h = 173 },
} :: { [string]: { id: string, w: number, h: number } }

return Assets
