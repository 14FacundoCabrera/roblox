--!strict
-- Loads, autosaves and releases player profiles. A session lock stored next
-- to the profile stops two servers from holding the same profile at once
-- (fast server hops, teleports), which is the usual cause of lost progress.
-- Other systems read and mutate profiles through DataService.get(), then
-- call DataService.changed() so the owner's client gets the new state.

local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Remotes = require(Shared:WaitForChild("Remotes"))
local Types = require(Shared:WaitForChild("Types"))

local RateLimiter = require(script.Parent.Parent:WaitForChild("Util"):WaitForChild("RateLimiter"))

type Lock = { jobId: string, at: number }
type Record = { profile: Types.Profile, lock: Lock? }
type Entry = { profile: Types.Profile, canSave: boolean }

-- Bump the suffix only to start everyone from scratch. Use migrations
-- (see reconcile) for schema changes instead.
local STORE_NAME = "PlayerProfiles_v1"
local LOAD_ATTEMPTS = 5
local SAVE_ATTEMPTS = 3
-- A lock older than this belongs to a crashed server and may be taken over.
-- Autosave refreshes the lock, so keep it well above AUTOSAVE_INTERVAL.
local LOCK_TIMEOUT = 5 * 60
-- Profile updates to clients are batched to at most this many per second.
local SYNC_RATE = 5

local DataService = {}

local store: DataStore? = nil
local entries: { [Player]: Entry } = {}
local dirty: { [Player]: boolean } = {}
local loadedListeners: { (Player, Types.Profile) -> () } = {}
local pendingSaves = 0
local profileChanged: RemoteEvent

local function defaultProfile(): Types.Profile
	return {
		version = Config.PROFILE_VERSION,
		coins = 0,
		pouch = {},
		equippedTool = Config.STARTING_TOOL,
		ownedTools = { [Config.STARTING_TOOL] = true },
		upgrades = {},
		helpers = {},
		stats = { totalPats = 0, totalEarned = 0, totalDrops = 0 },
	}
end

local function copyNumbers(source: any, into: { [string]: number })
	if type(source) ~= "table" then
		return
	end
	for key, value in source do
		if type(key) == "string" and type(value) == "number" then
			into[key] = value
		end
	end
end

-- Builds a valid profile from whatever is stored: missing fields get
-- defaults, unknown fields are dropped. Add version migrations here.
local function reconcile(data: any): Types.Profile
	local profile = defaultProfile()
	if type(data) ~= "table" then
		return profile
	end
	-- Example migration:
	-- if (data.version or 1) < 2 then data.coins = (data.coins or 0) * 10 end
	if type(data.coins) == "number" then
		profile.coins = data.coins
	end
	if type(data.equippedTool) == "string" then
		profile.equippedTool = data.equippedTool
	end
	copyNumbers(data.pouch, profile.pouch)
	copyNumbers(data.upgrades, profile.upgrades)
	copyNumbers(data.helpers, profile.helpers)
	if type(data.ownedTools) == "table" then
		for toolId, owned in data.ownedTools do
			if type(toolId) == "string" and owned == true then
				profile.ownedTools[toolId] = true
			end
		end
	end
	if type(data.stats) == "table" then
		copyNumbers(data.stats, profile.stats :: any)
	end
	if not profile.ownedTools[profile.equippedTool] then
		profile.equippedTool = Config.STARTING_TOOL
	end
	return profile
end

local function keyFor(player: Player): string
	return `player_{player.UserId}`
end

local function lockedByOther(record: any): boolean
	if type(record) ~= "table" or type(record.lock) ~= "table" then
		return false
	end
	local lock = record.lock
	local age = os.time() - (tonumber(lock.at) or 0)
	return lock.jobId ~= game.JobId and age < LOCK_TIMEOUT
end

-- Returns the profile and whether it may be saved, or nil if it could not
-- be loaded (the caller kicks the player rather than risk overwriting).
local function loadFrom(dataStore: DataStore, player: Player): (Types.Profile?, boolean)
	for attempt = 1, LOAD_ATTEMPTS do
		local blocked = false
		local ok, result = pcall(function()
			return dataStore:UpdateAsync(keyFor(player), function(old: any): any
				blocked = lockedByOther(old)
				if blocked then
					return nil -- cancel: another server still has this profile
				end
				local record = if type(old) == "table" then old else {}
				record.lock = { jobId = game.JobId, at = os.time() }
				return record
			end)
		end)

		if ok and not blocked then
			return reconcile(if type(result) == "table" then result.profile else nil), true
		end
		if not ok then
			warn(`[DataService] load {player.UserId} attempt {attempt} failed: {result}`)
			if RunService:IsStudio() then
				warn(
					"[DataService] enable Studio API access to test saving; using a temporary profile"
				)
				return defaultProfile(), false
			end
		end
		if player.Parent == nil then
			return nil, false
		end
		task.wait(2 ^ attempt)
	end
	return nil, false
end

local function load(player: Player): (Types.Profile?, boolean)
	local dataStore = store
	if dataStore then
		return loadFrom(dataStore, player)
	end
	warn(`[DataService] no DataStore; {player.Name} gets a temporary profile`)
	return defaultProfile(), false
end

local function saveTo(dataStore: DataStore, player: Player, entry: Entry, release: boolean): boolean
	for attempt = 1, SAVE_ATTEMPTS do
		local stolen = false
		local ok, err = pcall(function()
			dataStore:UpdateAsync(keyFor(player), function(old: any): any
				-- An autosave that lands after the leave-save must not re-lock.
				if not release and entries[player] ~= entry then
					return nil
				end
				stolen = lockedByOther(old)
				if stolen then
					return nil
				end
				local record: Record = {
					profile = entry.profile,
					lock = if release then nil else { jobId = game.JobId, at = os.time() },
				}
				return record
			end)
		end)
		if ok then
			if stolen then
				-- Another server took over; writing now would roll its data back.
				warn(`[DataService] lock for {player.UserId} was taken over; not saving`)
				entry.canSave = false
			end
			return not stolen
		end
		warn(`[DataService] save {player.UserId} attempt {attempt} failed: {err}`)
		if attempt < SAVE_ATTEMPTS then
			task.wait(2 ^ attempt)
		end
	end
	return false
end

local function save(player: Player, entry: Entry, release: boolean): boolean
	local dataStore = store
	if dataStore and entry.canSave then
		return saveTo(dataStore, player, entry, release)
	end
	return true
end

local function trackedSave(player: Player, entry: Entry, release: boolean)
	pendingSaves += 1
	save(player, entry, release)
	pendingSaves -= 1
end

local function setupLeaderstats(player: Player, profile: Types.Profile)
	local leaderstats = Instance.new("Folder")
	leaderstats.Name = "leaderstats"
	local coins = Instance.new("IntValue")
	coins.Name = "Coins"
	coins.Value = profile.coins
	coins.Parent = leaderstats
	leaderstats.Parent = player
end

local function sync(player: Player)
	local entry = entries[player]
	if not entry then
		return
	end
	local leaderstats = player:FindFirstChild("leaderstats")
	local coins = leaderstats and leaderstats:FindFirstChild("Coins")
	if coins and coins:IsA("IntValue") then
		coins.Value = entry.profile.coins
	end
	profileChanged:FireClient(player, entry.profile)
end

local function onPlayerAdded(player: Player)
	local profile, canSave = load(player)
	if profile and player.Parent then
		entries[player] = { profile = profile, canSave = canSave }
		setupLeaderstats(player, profile)
		for _, listener in loadedListeners do
			task.spawn(listener, player, profile)
		end
		sync(player)
	elseif profile then
		-- Left while loading: release the lock just taken.
		save(player, { profile = profile, canSave = canSave }, true)
	elseif player.Parent then
		player:Kick("Your data could not be loaded. Please rejoin in a minute.")
	end
end

local function onPlayerRemoving(player: Player)
	dirty[player] = nil
	local entry = entries[player]
	if not entry then
		return
	end
	entries[player] = nil
	trackedSave(player, entry, true)
end

local function onClose()
	for player, entry in entries do
		entries[player] = nil
		task.spawn(trackedSave, player, entry, true)
	end
	local deadline = os.clock() + 25
	while pendingSaves > 0 and os.clock() < deadline do
		task.wait(0.1)
	end
end

-- The loaded profile, or nil while loading / after leaving. Mutate it in
-- place, then call DataService.changed(player).
function DataService.get(player: Player): Types.Profile?
	local entry = entries[player]
	return if entry then entry.profile else nil
end

-- Queues the profile to be sent to its owner (batched).
function DataService.changed(player: Player)
	if entries[player] then
		dirty[player] = true
	end
end

-- Runs for every profile that loads, including ones already loaded.
function DataService.onLoaded(listener: (Player, Types.Profile) -> ())
	table.insert(loadedListeners, listener)
	for player, entry in entries do
		task.spawn(listener, player, entry.profile)
	end
end

function DataService.init()
	profileChanged = Remotes.event("ProfileChanged")
	local requestProfile = Remotes.event("RequestProfile")
	local limiter = RateLimiter.new(2, 4)

	local ok, result = pcall(function()
		return DataStoreService:GetDataStore(STORE_NAME)
	end)
	if ok then
		store = result
	else
		warn(`[DataService] DataStores unavailable ({result}); progress will not save`)
	end

	requestProfile.OnServerEvent:Connect(function(player: Player)
		if limiter.allow(player) then
			sync(player)
		end
	end)

	Players.PlayerAdded:Connect(onPlayerAdded)
	Players.PlayerRemoving:Connect(onPlayerRemoving)
	for _, player in Players:GetPlayers() do
		task.spawn(onPlayerAdded, player)
	end
	game:BindToClose(onClose)

	local elapsed = 0
	RunService.Heartbeat:Connect(function(dt)
		elapsed += dt
		if elapsed < 1 / SYNC_RATE then
			return
		end
		elapsed = 0
		for player in dirty do
			sync(player)
		end
		table.clear(dirty)
	end)
end

function DataService.start()
	while true do
		task.wait(Config.AUTOSAVE_INTERVAL)
		for player, entry in entries do
			task.spawn(trackedSave, player, entry, false)
		end
	end
end

return DataService
