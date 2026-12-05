--!strict
-- Selling the pouch (only at the Fluff Market counter) and spending coins.
-- Upgrades can be bought anywhere (HUD). Tools and helper cats only at the
-- Paw Shop counter. Every argument from the client is checked against
-- Config; prices always come from the server, never the client.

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
local ToolSystem = require(script.Parent.ToolSystem)
local WorldSystem = require(script.Parent.WorldSystem)

-- Extra studs allowed past the prompt's range (lag, character size).
local SELL_SLACK = 6
-- How far from the Paw Shop counter tool and helper purchases still count.
-- The client closes the shop window a bit before this (ShopController).
local SHOP_RANGE = 25

type Handler = (player: Player, profile: Types.Profile, arg: unknown) -> ()

local ShopSystem = {}

local notify: RemoteEvent
local shopPoint: Attachment? = nil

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
		tell(player, "Your pouch is empty — go pet the cat!")
		return
	end
	profile.coins += value
	profile.stats.totalEarned += value
	table.clear(profile.pouch)
	tell(player, `Sold for {Format.short(value)} coins`)
end

local function within(player: Player, point: Attachment, range: number): boolean
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	return root ~= nil
		and root:IsA("BasePart")
		and (root.Position - point.WorldPosition).Magnitude <= range
end

-- Tools and helpers are only sold at the Paw Shop counter.
local function atShop(player: Player): boolean
	local point = shopPoint
	if point and within(player, point, SHOP_RANGE) then
		return true
	end
	tell(player, "Visit the Paw Shop to buy that")
	return false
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
	if
		def
		and not profile.ownedTools[def.id]
		and atShop(player)
		and spend(player, profile, def.price)
	then
		profile.ownedTools[def.id] = true
		-- It goes in the hotbar and straight into the player's hand.
		ToolSystem.sync(player, profile)
		ToolSystem.equip(player, profile, def.id)
	end
end

local function equipTool(player: Player, profile: Types.Profile, toolId: unknown)
	local def = lookup(Config.TOOLS_BY_ID, toolId)
	if def then
		ToolSystem.equip(player, profile, def.id)
	end
end

local function hireHelper(player: Player, profile: Types.Profile, helperId: unknown)
	local def = lookup(Config.HELPERS_BY_ID, helperId)
	if def then
		local owned = profile.helpers[def.id] or 0
		if owned >= def.maxOwned then
			tell(player, `You already have every {def.displayName}`)
		elseif atShop(player) and spend(player, profile, def.price) then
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

	connect("BuyUpgrade", buyUpgrade)
	connect("BuyTool", buyTool)
	connect("EquipTool", equipTool)
	connect("HireHelper", hireHelper)
end

local function sellAt(prompt: ProximityPrompt)
	local limiter = RateLimiter.new(1, 2)
	prompt.Triggered:Connect(function(player: Player)
		-- Roblox already checks the prompt's range; check again ourselves.
		local point = prompt.Parent
		local profile = DataService.get(player)
		if
			profile
			and limiter.allow(player)
			and point
			and point:IsA("Attachment")
			and within(player, point, prompt.MaxActivationDistance + SELL_SLACK)
		then
			sell(player, profile)
			DataService.changed(player)
		end
	end)
end

-- The prompt only opens the window; buying goes through the remotes above.
local function openAt(prompt: ProximityPrompt)
	local parent = prompt.Parent
	if parent and parent:IsA("Attachment") then
		local point: Attachment = parent
		shopPoint = point
		local openShop = Remotes.event("OpenShop")
		local limiter = RateLimiter.new(2, 4)
		prompt.Triggered:Connect(function(player: Player)
			if limiter.allow(player) then
				openShop:FireClient(player, point.WorldPosition)
			end
		end)
	else
		warn("[ShopSystem] the shop prompt must sit in an Attachment; the Paw Shop is closed")
	end
end

-- Runs after every system's init(), so the market and shop exist by now.
function ShopSystem.start()
	local prompt = WorldSystem.getSellPrompt()
	if prompt then
		sellAt(prompt)
	else
		warn("[ShopSystem] no sell prompt; selling is disabled")
	end
	local shop = WorldSystem.getShopPrompt()
	if shop then
		openAt(shop)
	else
		warn("[ShopSystem] no shop prompt; tools and helpers can't be bought")
	end
end

return ShopSystem
