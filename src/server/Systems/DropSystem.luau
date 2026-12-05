--!strict
-- Things that fall out of the cat's fur. The cat sheds a batch all over
-- the belly on a fast timer, and every pat shakes more loose around you.
-- They stay there until you pick them up, one at a time. Each player can
-- get at most Config.LIFETIME_DROP_LIMIT drops, all time (saved).
-- The server keeps the list and decides; only the owner's client draws
-- them (DropController). Loose drops are not saved: leaving loses them.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Util = Shared:WaitForChild("Util")
local Config = require(Shared:WaitForChild("Config"))
local Remotes = require(Shared:WaitForChild("Remotes"))
local Types = require(Shared:WaitForChild("Types"))
local Economy = require(Util:WaitForChild("Economy"))
local Loot = require(Util:WaitForChild("Loot"))

local RateLimiter = require(script.Parent.Parent:WaitForChild("Util"):WaitForChild("RateLimiter"))
local DataService = require(script.Parent.DataService)
local WorldSystem = require(script.Parent.WorldSystem)

-- Extra studs allowed past Config.PICKUP_RANGE (lag, character size).
local PICKUP_SLACK = 6
-- Rays start this far above the top of the cat and go down through it.
local RAY_MARGIN = 4
-- Surfaces steeper than this (normal's Y below it) are skipped.
local MIN_UP = 0.4
local TRIES_PER_DROP = 4

type Loose = { itemId: string, position: Vector3 }
type Belly = { drops: { [number]: Loose }, count: number }

local DropSystem = {}

local rng = Random.new()
local bellies: { [Player]: Belly } = {}
local nextId = 0
local dropped: RemoteEvent
local pickedUp: RemoteEvent
local notify: RemoteEvent
local surfaceParams = RaycastParams.new()
surfaceParams.FilterType = Enum.RaycastFilterType.Include
-- Top and bottom height of the cat, measured once (it never moves).
local catSpan: { top: number, bottom: number }? = nil

-- Rays must start above the cat: one that starts inside a part never hits
-- it. (The Belly part is a big ball whose centre is deep inside the cat.)
local function spanOf(cat: Model): { top: number, bottom: number }
	local known = catSpan
	if known then
		return known
	end
	local frame, size = cat:GetBoundingBox()
	local measured = {
		top = frame.Position.Y + size.Y / 2 + RAY_MARGIN,
		bottom = frame.Position.Y - size.Y / 2 - RAY_MARGIN,
	}
	catSpan = measured
	return measured
end

local function bellyOf(player: Player): Belly
	local belly = bellies[player]
	if belly then
		return belly
	end
	local created: Belly = { drops = {}, count = 0 }
	bellies[player] = created
	return created
end

local function rootOf(player: Player): BasePart?
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	return if root and root:IsA("BasePart") then root else nil
end

-- A spot on the cat's fur `minDistance`..`maxDistance` studs from `around`
-- (not on the steps, not too steep).
local function furSpot(
	cat: Model,
	steps: Instance?,
	around: Vector3,
	minDistance: number,
	maxDistance: number
): (Vector3?, Vector3?)
	surfaceParams.FilterDescendantsInstances = { cat }
	local span = spanOf(cat)
	for _ = 1, TRIES_PER_DROP do
		local angle = rng:NextNumber(0, 2 * math.pi)
		-- sqrt spreads them evenly over the area instead of bunching in the middle.
		local t = math.sqrt(rng:NextNumber())
		local distance = minDistance + (maxDistance - minDistance) * t
		local origin = Vector3.new(
			around.X + math.cos(angle) * distance,
			span.top,
			around.Z + math.sin(angle) * distance
		)
		local hit =
			Workspace:Raycast(origin, Vector3.new(0, span.bottom - span.top, 0), surfaceParams)
		local onSteps = hit ~= nil and steps ~= nil and hit.Instance:IsDescendantOf(steps)
		if hit and not onSteps and hit.Normal.Y >= MIN_UP then
			return hit.Position, hit.Normal
		end
	end
	return nil, nil
end

-- Rolls up to `count` things and lays them on the fur around `center`.
-- Stops at the belly limit and at the all-time limit. Returns the new
-- drops and whether some didn't fit on the belly.
local function scatter(
	player: Player,
	profile: Types.Profile,
	count: number,
	center: Vector3,
	minDistance: number,
	maxDistance: number
): ({ Types.LooseDrop }, boolean)
	local new: { Types.LooseDrop } = {}
	local cat = WorldSystem.getCat()
	local belly = bellyOf(player)
	local room = Config.MAX_LOOSE_DROPS - belly.count
	local lifetimeLeft = Config.LIFETIME_DROP_LIMIT - profile.stats.totalDrops
	if cat then
		local steps = cat:FindFirstChild("PetSteps", true)
		local luck = Economy.luck(profile)
		for _ = 1, math.min(count, room, lifetimeLeft) do
			local position, normal = furSpot(cat, steps, center, minDistance, maxDistance)
			if position and normal then
				nextId += 1
				local item = Loot.roll(luck, rng)
				belly.drops[nextId] = { itemId = item.id, position = position }
				belly.count += 1
				profile.stats.totalDrops += 1
				table.insert(
					new,
					{ id = nextId, itemId = item.id, position = position, normal = normal }
				)
			end
		end
	end
	return new, room < count
end

-- A pat shakes `count` things loose around the player.
function DropSystem.spill(player: Player, profile: Types.Profile, count: number)
	local root = rootOf(player)
	if root then
		local new, bellyFull = scatter(
			player,
			profile,
			count,
			root.Position,
			Config.DROP_SPREAD_MIN,
			Config.DROP_SPREAD_MAX
		)
		dropped:FireClient(player, new, bellyFull, false)
	end
end

-- The cat sheds on its own: a batch for every player, all over the belly.
local function shed()
	local belly = WorldSystem.getBelly()
	if belly then
		for _, player in Players:GetPlayers() do
			local profile = DataService.get(player)
			if profile then
				local new = scatter(
					player,
					profile,
					Config.AUTO_DROP_BATCH,
					belly.Position,
					0,
					Config.AUTO_DROP_RADIUS
				)
				-- Quietly skip a full belly; pats already say so.
				if #new > 0 then
					dropped:FireClient(player, new, false, true)
				end
			end
		end
	end
end

local function pickUp(player: Player, dropId: unknown)
	local belly = bellies[player]
	local profile = DataService.get(player)
	local root = rootOf(player)
	local drop = if belly and type(dropId) == "number" then belly.drops[dropId] else nil
	if belly and profile and root and drop and type(dropId) == "number" then
		-- The client checks the range first, so a miss here is just ignored.
		local inReach = (root.Position - drop.position).Magnitude
			<= Config.PICKUP_RANGE + PICKUP_SLACK
		local full = Economy.pouchCount(profile) >= Economy.pouchCapacity(profile)
		if inReach and full then
			notify:FireClient(player, "Pouch full! Sell it at the Fluff Market")
		elseif inReach then
			belly.drops[dropId] = nil
			belly.count -= 1
			profile.pouch[drop.itemId] = (profile.pouch[drop.itemId] or 0) + 1
			pickedUp:FireClient(player, dropId, drop.itemId)
			DataService.changed(player)
		end
	end
end

function DropSystem.init()
	dropped = Remotes.event("Dropped")
	pickedUp = Remotes.event("PickedUp")
	notify = Remotes.event("Notify")

	-- Clicking fast is the point; allow a quick burst.
	local limiter = RateLimiter.new(12, 16)
	Remotes.event("PickUp").OnServerEvent:Connect(function(player: Player, dropId: unknown)
		if limiter.allow(player) then
			pickUp(player, dropId)
		end
	end)
	Players.PlayerRemoving:Connect(function(player)
		bellies[player] = nil
	end)
end

function DropSystem.start()
	while true do
		task.wait(Config.AUTO_DROP_INTERVAL)
		shed()
	end
end

return DropSystem
