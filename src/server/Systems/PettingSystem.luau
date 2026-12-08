--!strict
-- Handles pats. The client only says "I patted"; the server decides whether
-- it counts (cooldown, standing on the cat) and what drops. Drops land on
-- the belly (DropSystem) for the player to pick up; helper cats put theirs
-- straight in the pouch.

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

local DataService = require(script.Parent.DataService)
local DropSystem = require(script.Parent.DropSystem)
local WorldSystem = require(script.Parent.WorldSystem)

-- Network jitter can bunch pats together; accept one this many seconds early.
-- The long-run rate stays capped at one pat per cooldown.
local JITTER = 0.1
-- How far below the character to look for the cat. Covers a jump.
local FLOOR_RAY = 14

local PettingSystem = {}

local rng = Random.new()
local nextAllowed: { [Player]: number } = {}
local floorParams = RaycastParams.new()
floorParams.FilterType = Enum.RaycastFilterType.Include

-- True when the cat is right under the player's feet (not the steps, not
-- the ground next to it).
local function isOnCat(player: Player): boolean
	local cat = WorldSystem.getCat()
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if cat and root and root:IsA("BasePart") then
		floorParams.FilterDescendantsInstances = { cat }
		return Workspace:Raycast(root.Position, Vector3.new(0, -FLOOR_RAY, 0), floorParams) ~= nil
	end
	return false
end

-- Rolls up to `count` drops straight into the pouch, stopping when it is
-- full. Returns the ids added. Used by helper cats.
function PettingSystem.grantDrops(player: Player, profile: Types.Profile, count: number): { string }
	local space = Economy.pouchCapacity(profile) - Economy.pouchCount(profile)
	local luck = Economy.luck(profile)
	local added = {}
	for _ = 1, math.min(count, space) do
		local item = Loot.roll(luck, rng)
		profile.pouch[item.id] = (profile.pouch[item.id] or 0) + 1
		table.insert(added, item.id)
	end
	if #added > 0 then
		DataService.changed(player)
	end
	return added
end

local function onPet(player: Player)
	local profile = DataService.get(player)
	local now = os.clock()
	local allowedAt = nextAllowed[player] or 0
	if profile and now >= allowedAt - JITTER and isOnCat(player) then
		nextAllowed[player] = math.max(now, allowedAt) + Economy.patCooldown(profile)
		profile.stats.totalPats += 1
		DropSystem.spill(player, profile, Config.DROPS_PER_PAT)
		DataService.changed(player)
	end
end

function PettingSystem.init()
	Remotes.event("Pet").OnServerEvent:Connect(onPet)
	Players.PlayerRemoving:Connect(function(player)
		nextAllowed[player] = nil
	end)
end

return PettingSystem
