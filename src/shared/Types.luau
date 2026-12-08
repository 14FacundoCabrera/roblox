--!strict
-- Shared type definitions. Types that cross the client/server boundary
-- (remote payloads, profile schema) live here so both sides agree.

export type Rarity = "Common" | "Uncommon" | "Rare" | "Epic" | "Legendary"

-- Something you pick up off the cat and sell.
export type ItemDef = {
	id: string,
	displayName: string,
	rarity: Rarity,
	-- Relative drop weight before luck is applied.
	weight: number,
	sellPrice: number,
}

-- One thing lying on the cat's belly, waiting for its owner to pick it up.
-- Only the owner's client draws it.
export type LooseDrop = {
	id: number,
	itemId: string,
	position: Vector3,
	-- The cat's surface normal under it, so it lies flat.
	normal: Vector3,
}

-- A sound the client plays. `id` is an asset URL; empty turns it off.
export type SoundDef = {
	id: string,
	volume: number,
	-- PlaybackSpeed; higher sounds higher and shorter.
	speed: number,
}

-- What you pet the cat with. One is equipped at a time.
export type ToolDef = {
	id: string,
	displayName: string,
	-- emoji shown on its shop box
	icon: string,
	price: number,
	-- Pick-ups per second while you click or hold on things on the belly.
	pickRate: number,
	-- Most things one pick-up takes: the one you click plus its neighbours.
	pickCount: number,
	-- Neighbours within this many studs of the clicked thing come along.
	pickRadius: number,
	-- How far from you (studs) you can pick things up.
	range: number,
}

export type UpgradeDef = {
	id: string,
	displayName: string,
	icon: string,
	description: string,
	baseCost: number,
	costGrowth: number,
	maxLevel: number,
}

-- A player-sized cat that pats the belly for its owner.
export type HelperDef = {
	id: string,
	displayName: string,
	icon: string,
	price: number,
	-- Seconds between the helper's pats.
	patInterval: number,
	maxOwned: number,
	color: Color3,
}

-- Saved per player, and sent as-is to the owning client: nothing secret.
export type Profile = {
	version: number,
	coins: number,
	-- itemId -> count currently carried
	pouch: { [string]: number },
	equippedTool: string,
	ownedTools: { [string]: boolean },
	-- upgradeId -> level
	upgrades: { [string]: number },
	-- helperId -> count hired
	helpers: { [string]: number },
	stats: {
		totalPats: number,
		totalEarned: number,
		-- Things ever dropped on the belly for this player.
		-- Drops stop at Config.LIFETIME_DROP_LIMIT.
		totalDrops: number,
	},
}

-- One lobby party as shown to every player in the lobby.
export type PartyInfo = {
	hostUserId: number,
	hostName: string,
	memberUserIds: { number },
	memberNames: { string },
	maxSize: number,
	starting: boolean,
}

return nil
