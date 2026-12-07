--!strict
-- Tipos compartilhados entre cliente e servidor.

export type MissionBucket = { progress: { [string]: number }, claimed: { [string]: boolean } }

export type Profile = {
	coins: number,
	name: string,
	nationality: string,
	position: string,
	color: string,
	number: number,
	pitchTheme: string,
	profileConfigured: boolean,
	volume: number,
	muted: boolean,
	kickKey: string,
	powerKey: string,
	ownedShirts: { string },
	ownedPowers: { string },
	ownedCards: { string },
	ownedAvatars: { string },
	equippedShirt: string,
	equippedPower: string?,
	equippedCard: string,
	equippedAvatar: string,
	career: { goals: number, matches: number, assists: number, tackles: number, saves: number },
	missions: { daily: MissionBucket, weekly: MissionBucket, lifetime: MissionBucket },
}

-- Pedido de alteração de perfil enviado pelo cliente (todos os campos opcionais)
export type ProfilePatch = {
	name: string?,
	nationality: string?,
	position: string?,
	equippedAvatar: string?,
	color: string?,
	number: number?,
	pitchTheme: string?,
	volume: number?,
	muted: boolean?,
	profileConfigured: boolean?,
}

export type Result = { ok: boolean, message: string? }

return {}
