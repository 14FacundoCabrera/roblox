--!strict
-- Pure formulas used by the server (authoritative) and the client (display).

local Shared = script.Parent.Parent
local Config = require(Shared.Config)
local Types = require(Shared.Types)

local Economy = {}

function Economy.upgradeLevel(profile: Types.Profile, upgradeId: string): number
	return profile.upgrades[upgradeId] or 0
end

function Economy.upgradeCost(def: Types.UpgradeDef, level: number): number
	return math.floor(def.baseCost * def.costGrowth ^ level)
end

function Economy.equippedTool(profile: Types.Profile): Types.ToolDef
	return Config.TOOLS_BY_ID[profile.equippedTool] or Config.TOOLS_BY_ID[Config.STARTING_TOOL]
end

function Economy.patCooldown(profile: Types.Profile): number
	local base = Economy.equippedTool(profile).patCooldown
	local level = Economy.upgradeLevel(profile, "pat_speed")
	return math.max(Config.MIN_PAT_COOLDOWN, base * (1 - Config.PAT_SPEED_PER_LEVEL) ^ level)
end

function Economy.luck(profile: Types.Profile): number
	local level = Economy.upgradeLevel(profile, "luck")
	return Economy.equippedTool(profile).luck + level * Config.LUCK_PER_LEVEL
end

function Economy.pouchCapacity(profile: Types.Profile): number
	local level = Economy.upgradeLevel(profile, "pouch_size")
	return Config.BASE_POUCH_SIZE + level * Config.POUCH_PER_LEVEL
end

function Economy.pouchCount(profile: Types.Profile): number
	local total = 0
	for _, count in profile.pouch do
		total += count
	end
	return total
end

function Economy.pouchValue(profile: Types.Profile): number
	local total = 0
	for itemId, count in profile.pouch do
		local item = Config.ITEMS_BY_ID[itemId]
		if item then
			total += item.sellPrice * count
		end
	end
	return total
end

return Economy
