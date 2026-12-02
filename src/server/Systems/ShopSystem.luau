--!strict
-- Selling the pouch and spending coins: upgrades, tools, helper cats.
-- Every argument from the client is checked against Config; prices always
-- come from the server's Config, never from the client.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Remotes = require(Shared:WaitForChild("Remotes"))
local Types = require(Shared:WaitForChild("Types"))
local Economy = require(Shared:WaitForChild("Util"):WaitForChild("Economy"))
local Format = require(Shared:WaitForChild("Util"):WaitForChild("Format"))

local RateLimiter = require(script.Parent.Parent:WaitForChild("Util"):WaitForChild("RateLimiter"))
local DataService = require(script.Parent.DataService)
local HelperSystem = require(script.Parent.HelperSystem)

type Handler = (player: Player, profile: Types.Profile, arg: unknown) -> ()

local ShopSystem = {}

local notify: RemoteEvent

local function tell(player: Player, message: string)
	notify:FireClient(player, message)
end

local function spend(player: Player, profile: Types.Profile, cost: number): boolean
	if profile.coins < cost then
		tell(player, `Need {Format.short(cost - profile.coins)} more coins`)
		return false
	end
	profile.coins -= cost
	return true
end

local function sell(player: Player, profile: Types.Profile)
	local value = Economy.pouchValue(profile)
	if value <= 0 then
		tell(player, "Your pouch is empty — pet the cat!")
		return
	end
	profile.coins += value
	profile.stats.totalEarned += value
	table.clear(profile.pouch)
	tell(player, `Sold for {Format.short(value)} coins`)
end

-- Looks up a client-sent id; anything that isn't a known id gives nil.
local function lookup<T>(map: { [string]: T }, key: unknown): T?
	return if type(key) == "string" then map[key] else nil
end

local function buyUpgrade(player: Player, profile: Types.Profile, upgradeId: unknown)
	local def = lookup(Config.UPGRADES_BY_ID, upgradeId)
	if def then
		local level = Economy.upgradeLevel(profile, def.id)
		if level >= def.maxLevel then
			tell(player, `{def.displayName} is maxed`)
		elseif spend(player, profile, Economy.upgradeCost(def, level)) then
			profile.upgrades[def.id] = level + 1
		end
	end
end

local function buyTool(player: Player, profile: Types.Profile, toolId: unknown)
	local def = lookup(Config.TOOLS_BY_ID, toolId)
	if def and not profile.ownedTools[def.id] and spend(player, profile, def.price) then
		profile.ownedTools[def.id] = true
		profile.equippedTool = def.id
	end
end

local function equipTool(_player: Player, profile: Types.Profile, toolId: unknown)
	local def = lookup(Config.TOOLS_BY_ID, toolId)
	if def and profile.ownedTools[def.id] then
		profile.equippedTool = def.id
	end
end

local function hireHelper(player: Player, profile: Types.Profile, helperId: unknown)
	local def = lookup(Config.HELPERS_BY_ID, helperId)
	if def then
		local owned = profile.helpers[def.id] or 0
		if owned >= def.maxOwned then
			tell(player, `You already have every {def.displayName}`)
		elseif spend(player, profile, def.price) then
			profile.helpers[def.id] = owned + 1
			HelperSystem.refresh(player, profile)
		end
	end
end

function ShopSystem.init()
	notify = Remotes.event("Notify")
	local limiter = RateLimiter.new(6, 10)

	local function connect(name: Remotes.RemoteName, handler: Handler)
		Remotes.event(name).OnServerEvent:Connect(function(player: Player, arg: unknown)
			if not limiter.allow(player) then
				return
			end
			local profile = DataService.get(player)
			if profile then
				handler(player, profile, arg)
				DataService.changed(player)
			end
		end)
	end

	connect("Sell", sell)
	connect("BuyUpgrade", buyUpgrade)
	connect("BuyTool", buyTool)
	connect("EquipTool", equipTool)
	connect("HireHelper", hireHelper)
end

return ShopSystem
