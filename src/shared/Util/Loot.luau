--!strict
-- Drop rolls. Pure: pass in the Random so results are reproducible in tests.

local Shared = script.Parent.Parent
local Config = require(Shared.Config)
local Types = require(Shared.Types)

local Loot = {}

-- Picks one item. Luck multiplies each weight by (1 + luck) ^ tier, so the
-- rarest tiers gain the most.
function Loot.roll(luck: number, rng: Random): Types.ItemDef
	local weights = table.create(#Config.ITEMS, 0)
	local total = 0
	for i, item in Config.ITEMS do
		local weight = item.weight * (1 + luck) ^ Config.RARITY_TIER[item.rarity]
		weights[i] = weight
		total += weight
	end

	local pick = rng:NextNumber() * total
	for i, item in Config.ITEMS do
		pick -= weights[i]
		if pick <= 0 then
			return item
		end
	end
	return Config.ITEMS[#Config.ITEMS]
end

return Loot
