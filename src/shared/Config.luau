--!strict
-- Tunable gameplay values. NOTE: replicated to clients — nothing secret here,
-- and the server never trusts a client-reported value from this file.

local Types = require(script.Parent.Types)

local ITEMS: { Types.ItemDef } = {
	{ id = "hair", displayName = "Hair", rarity = "Common", weight = 700, sellPrice = 1 },
	{
		id = "dust_bunny",
		displayName = "Dust Bunny",
		rarity = "Uncommon",
		weight = 200,
		sellPrice = 4,
	},
	{ id = "dandruff", displayName = "Dandruff", rarity = "Rare", weight = 80, sellPrice = 15 },
	{ id = "burdock", displayName = "Burdock", rarity = "Epic", weight = 18, sellPrice = 60 },
	{
		id = "golden_whisker",
		displayName = "Golden Whisker",
		rarity = "Legendary",
		weight = 2,
		sellPrice = 400,
	},
}

-- Tools are for picking things up off the belly. They don't change pats
-- or luck: pats use PAT_COOLDOWN, luck comes only from the Luck upgrade.
local TOOLS: { Types.ToolDef } = {
	{
		id = "hand",
		displayName = "Bare Hand",
		icon = "✋",
		price = 0,
		pickRate = 0.5,
		pickCount = 1,
		pickRadius = 0,
		range = 8,
	},
	{
		id = "rubber_glove",
		displayName = "Rubber Glove",
		icon = "🧤",
		price = 150,
		pickRate = 1,
		pickCount = 1,
		pickRadius = 0,
		range = 10,
	},
	{
		id = "fine_comb",
		displayName = "Fine Comb",
		icon = "🦔",
		price = 1200,
		pickRate = 1,
		pickCount = 2,
		pickRadius = 3,
		range = 12,
	},
	{
		id = "slicker_brush",
		displayName = "Slicker Brush",
		icon = "🖌️",
		price = 8000,
		pickRate = 1,
		pickCount = 3,
		pickRadius = 5,
		range = 14,
	},
	{
		id = "vacuum",
		displayName = "Vacuum",
		icon = "🌪️",
		price = 50000,
		pickRate = 1,
		pickCount = 5,
		pickRadius = 8,
		range = 18,
	},
}

local UPGRADES: { Types.UpgradeDef } = {
	{
		id = "pat_speed",
		displayName = "Faster Pats",
		icon = "⚡",
		description = "5% less time between pats",
		baseCost = 25,
		costGrowth = 1.35,
		maxLevel = 20,
	},
	{
		id = "pouch_size",
		displayName = "Bigger Pouch",
		icon = "👜",
		description = "+10 pouch space",
		baseCost = 40,
		costGrowth = 1.4,
		maxLevel = 30,
	},
	{
		id = "luck",
		displayName = "Lucky Paws",
		icon = "🍀",
		description = "Rarer finds",
		baseCost = 100,
		costGrowth = 1.5,
		maxLevel = 20,
	},
}

local HELPERS: { Types.HelperDef } = {
	{
		id = "kitten",
		displayName = "Kitten",
		icon = "🐱",
		price = 500,
		patInterval = 3,
		maxOwned = 3,
		color = Color3.fromRGB(235, 235, 235),
	},
	{
		id = "tabby",
		displayName = "Tabby",
		icon = "🐈",
		price = 5000,
		patInterval = 1.5,
		maxOwned = 3,
		color = Color3.fromRGB(205, 140, 70),
	},
	{
		id = "chonk",
		displayName = "Chonky Helper",
		icon = "😼",
		price = 40000,
		patInterval = 0.75,
		maxOwned = 2,
		color = Color3.fromRGB(95, 95, 105),
	},
}

local RARITY_TIER: { [Types.Rarity]: number } = {
	Common = 0,
	Uncommon = 1,
	Rare = 2,
	Epic = 3,
	Legendary = 4,
}

-- Built-in Roblox client sounds, so the project needs no uploads. Swap any
-- id for a Creator Store sound ("rbxassetid://123..."). An empty id turns
-- that sound off; "purr" is off until you give it a looping purr sound.
local SOUNDS: { [string]: Types.SoundDef } = {
	-- every pat on the cat
	pat = { id = "rbxasset://sounds/action_jump_land.mp3", volume = 0.5, speed = 1.7 },
	-- something lands on the belly
	pop = { id = "rbxasset://sounds/volume_slider.ogg", volume = 0.3, speed = 1.5 },
	-- picking something up; rarer things play higher, Rare and up add a chime
	pickUp = { id = "rbxasset://sounds/volume_slider.ogg", volume = 0.7, speed = 1 },
	-- loops while you hold the pointer on the cat
	purr = { id = "", volume = 0.4, speed = 1 },
}

local RARITY_COLOR: { [Types.Rarity]: Color3 } = {
	Common = Color3.fromRGB(220, 220, 220),
	Uncommon = Color3.fromRGB(120, 220, 120),
	Rare = Color3.fromRGB(90, 160, 255),
	Epic = Color3.fromRGB(190, 110, 255),
	Legendary = Color3.fromRGB(255, 200, 60),
}

local function index<T>(list: { T }, idOf: (T) -> string): { [string]: T }
	local map: { [string]: T } = {}
	for _, entry in list do
		local id = idOf(entry)
		assert(map[id] == nil, `duplicate id {id}`)
		map[id] = entry
	end
	return table.freeze(map)
end

local function freezeAll<K, T>(list: { [K]: T }): { [K]: T }
	for _, entry in list do
		table.freeze(entry :: any)
	end
	return table.freeze(list)
end

return table.freeze({
	PROFILE_VERSION = 1,
	AUTOSAVE_INTERVAL = 60,

	STARTING_TOOL = "hand",
	BASE_POUCH_SIZE = 20,
	POUCH_PER_LEVEL = 10,
	PAT_SPEED_PER_LEVEL = 0.05,
	LUCK_PER_LEVEL = 0.05,
	MIN_PAT_COOLDOWN = 0.05,
	-- Seconds between pats before the Pat Speed upgrade, whatever you hold.
	PAT_COOLDOWN = 0.6,
	-- Things each pat shakes loose around you.
	DROPS_PER_PAT = 1,
	-- The cat sheds on its own: every AUTO_DROP_INTERVAL seconds,
	-- AUTO_DROP_BATCH things land on each player's belly, within
	-- AUTO_DROP_RADIUS studs of its centre.
	AUTO_DROP_INTERVAL = 0.5,
	AUTO_DROP_BATCH = 6,
	AUTO_DROP_RADIUS = 28,
	-- Things lying on the belly per player at once. Past this, nothing new
	-- drops until some are picked up. Keeps the client from lagging.
	MAX_LOOSE_DROPS = 150,
	-- Things that can ever drop for one player, all time (saved in stats).
	LIFETIME_DROP_LIMIT = 1_000_000_000,
	-- Drops land this many studs (min, max) from the player.
	DROP_SPREAD_MIN = 2.5,
	DROP_SPREAD_MAX = 9,

	ITEMS = freezeAll(ITEMS),
	ITEMS_BY_ID = index(ITEMS, function(item: Types.ItemDef)
		return item.id
	end),
	TOOLS = freezeAll(TOOLS),
	TOOLS_BY_ID = index(TOOLS, function(tool: Types.ToolDef)
		return tool.id
	end),
	UPGRADES = freezeAll(UPGRADES),
	UPGRADES_BY_ID = index(UPGRADES, function(upgrade: Types.UpgradeDef)
		return upgrade.id
	end),
	HELPERS = freezeAll(HELPERS),
	HELPERS_BY_ID = index(HELPERS, function(helper: Types.HelperDef)
		return helper.id
	end),

	RARITY_TIER = table.freeze(RARITY_TIER),
	RARITY_COLOR = table.freeze(RARITY_COLOR),
	SOUNDS = freezeAll(SOUNDS),

	-- Published place ids. Set both after publishing (see README).
	PLACES = table.freeze({
		LOBBY = 0,
		GAME = 0,
	}),
	-- Host plus friends. Also set the game place's Max Players to this.
	MAX_PARTY_SIZE = 6,
	-- Only the host's Roblox friends may join their party.
	PARTY_FRIENDS_ONLY = true,
})
