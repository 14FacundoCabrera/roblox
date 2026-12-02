--!strict
-- Lobby parties: a host plus friends, up to Config.MAX_PARTY_SIZE players.
-- Starting teleports the whole party into a new reserved server of the game
-- place, so that server holds only this group.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TeleportService = game:GetService("TeleportService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Remotes = require(Shared:WaitForChild("Remotes"))
local Types = require(Shared:WaitForChild("Types"))

type Party = {
	host: Player,
	members: { Player },
	starting: boolean,
}

local TELEPORT_ATTEMPTS = 3

local PartySystem = {}

-- Keyed by host.
local parties: { [Player]: Party } = {}
local partyOf: { [Player]: Party } = {}
local partiesChanged: RemoteEvent
local notify: RemoteEvent

local function snapshot(): { Types.PartyInfo }
	local list = {}
	for host, party in parties do
		local ids, names = {}, {}
		for _, member in party.members do
			table.insert(ids, member.UserId)
			table.insert(names, member.DisplayName)
		end
		table.insert(list, {
			hostUserId = host.UserId,
			hostName = host.DisplayName,
			memberUserIds = ids,
			memberNames = names,
			maxSize = Config.MAX_PARTY_SIZE,
			starting = party.starting,
		})
	end
	return list
end

local function broadcast()
	partiesChanged:FireAllClients(snapshot())
end

local function leave(player: Player)
	local party = partyOf[player]
	if not party then
		return
	end
	if party.host == player then
		for _, member in party.members do
			partyOf[member] = nil
			if member ~= player then
				notify:FireClient(member, "The host left; party closed")
			end
		end
		parties[player] = nil
	else
		partyOf[player] = nil
		local index = table.find(party.members, player)
		if index then
			table.remove(party.members, index)
		end
	end
end

local function create(player: Player)
	if partyOf[player] then
		return
	end
	local party = { host = player, members = { player }, starting = false }
	parties[player] = party
	partyOf[player] = party
end

-- Why `player` can't join `party` right now, or nil if they can.
local function joinProblem(player: Player, party: Party?): string?
	if partyOf[player] then
		return "Leave your current party first"
	elseif party and not party.starting then
		return if #party.members >= Config.MAX_PARTY_SIZE then "That party is full" else nil
	end
	return "That party is no longer open"
end

local function tryJoin(player: Player, host: Player): string?
	local problem = joinProblem(player, parties[host])
	if problem then
		return problem
	end
	if Config.PARTY_FRIENDS_ONLY then
		local checked, isFriend = pcall(player.IsFriendsWith, player, host.UserId)
		if not (checked and isFriend) then
			return `Only {host.DisplayName}'s friends can join`
		end
		-- The friend check yields: re-validate against the current state.
		problem = joinProblem(player, parties[host])
		if problem then
			return problem
		end
	end
	local party = parties[host]
	if party then
		table.insert(party.members, player)
		partyOf[player] = party
		return nil
	end
	return "That party is no longer open"
end

local function join(player: Player, hostUserId: unknown)
	local host = if type(hostUserId) == "number" then Players:GetPlayerByUserId(hostUserId) else nil
	local problem = if host then tryJoin(player, host) else "Party not found"
	if problem then
		notify:FireClient(player, problem)
	end
end

local function start(player: Player)
	local party = parties[player]
	if not party or party.starting then
		return
	end
	if Config.PLACES.GAME == 0 then
		notify:FireClient(player, "Set Config.PLACES.GAME to the game place id first")
		return
	end

	party.starting = true
	broadcast()
	local options = Instance.new("TeleportOptions")
	options.ShouldReserveServer = true
	local members = table.clone(party.members)

	for attempt = 1, TELEPORT_ATTEMPTS do
		local ok, err = pcall(
			TeleportService.TeleportAsync,
			TeleportService,
			Config.PLACES.GAME,
			members,
			options
		)
		if ok then
			return
		end
		warn(`[PartySystem] teleport attempt {attempt} failed: {err}`)
		task.wait(attempt)
	end

	if parties[player] == party then
		party.starting = false
	end
	notify:FireClient(player, "Could not start the game; try again")
	broadcast()
end

function PartySystem.init()
	partiesChanged = Remotes.event("PartiesChanged")
	notify = Remotes.event("Notify")

	local recent: { [Player]: number } = {}
	local function connect(name: Remotes.RemoteName, handler: (Player, unknown) -> ())
		Remotes.event(name).OnServerEvent:Connect(function(player: Player, arg: unknown)
			-- One lobby action per player per 0.3 s is plenty.
			local now = os.clock()
			if now - (recent[player] or 0) < 0.3 then
				return
			end
			recent[player] = now
			handler(player, arg)
			broadcast()
		end)
	end

	connect("CreateParty", create)
	connect("JoinParty", join)
	connect("LeaveParty", leave)
	connect("StartParty", start)
	Remotes.event("RequestParties").OnServerEvent:Connect(function(player: Player)
		partiesChanged:FireClient(player, snapshot())
	end)

	TeleportService.TeleportInitFailed:Connect(function(player: Player, _result, message: string)
		notify:FireClient(player, `Teleport failed: {message}`)
		local party = partyOf[player]
		if party then
			party.starting = false
			broadcast()
		end
	end)

	Players.PlayerRemoving:Connect(function(player)
		recent[player] = nil
		if partyOf[player] then
			leave(player)
			broadcast()
		end
	end)
end

return PartySystem
