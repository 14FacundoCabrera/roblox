--!strict
-- Handles pats. The client only says "I patted"; the server decides whether
-- it counts (cooldown, standing on the belly) and what drops.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Util = Shared:WaitForChild("Util")
local Config = require(Shared:WaitForChild("Config"))
local Remotes = require(Shared:WaitForChild("Remotes"))
local Types = require(Shared:WaitForChild("Types"))
local Economy = require(Util:WaitForChild("Economy"))
local Loot = require(Util:WaitForChild("Loot"))

local DataService = require(script.Parent.DataService)
local WorldSystem = require(script.Parent.WorldSystem)

-- Network jitter can bunch pats together; accept one this many seconds early.
-- The long-run rate stays capped at one pat per cooldown.
local JITTER = 0.1

local PettingSystem = {}

local rng = Random.new()
local nextAllowed: { [Player]: number } = {}
local dropped: RemoteEvent

local function isOnBelly(player: Player): boolean
	local belly = WorldSystem.getBelly()
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if belly and root and root:IsA("BasePart") then
		local size = belly.Size
		local reach = math.max(size.X, size.Y, size.Z) / 2 + Config.PAT_REACH
		return (root.Position - belly.Position).Magnitude <= reach
	end
	return false
end

-- Rolls up to `count` drops into the pouch, stopping when it is full.
-- Returns the ids added. Used by pats and by helper cats.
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
	if profile and now >= allowedAt - JITTER and isOnBelly(player) then
		nextAllowed[player] = math.max(now, allowedAt) + Economy.patCooldown(profile)
		profile.stats.totalPats += 1
		local wanted = Economy.equippedTool(profile).dropsPerPat
		local added = PettingSystem.grantDrops(player, profile, wanted)
		dropped:FireClient(player, added, #added < wanted)
	end
end

function PettingSystem.init()
	dropped = Remotes.event("Dropped")
	Remotes.event("Pet").OnServerEvent:Connect(onPet)
	Players.PlayerRemoving:Connect(function(player)
		nextAllowed[player] = nil
	end)
end

return PettingSystem
