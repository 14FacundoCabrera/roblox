--!strict
-- Every RemoteEvent in the game, by name. The server creates them on first
-- use; clients wait for them. Payload shapes are documented per name.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

export type RemoteName =
	-- client -> server: ask for a ProfileChanged now (no args)
	"RequestProfile"
	-- server -> client: (profile: Types.Profile)
	| "ProfileChanged"
	-- client -> server: one pat (no args; the server decides what it's worth)
	| "Pet"
	-- server -> client: (drops: { Types.LooseDrop }, bellyFull: boolean, shed: boolean)
	-- new things on the belly; bellyFull when some didn't fit; shed when the
	-- cat's timer dropped them (no pop sound) rather than a pat
	| "Dropped"
	-- client -> server: (dropId: number) pick one thing up off the belly
	| "PickUp"
	-- server -> client: (dropId: number, itemId: string) it went in the pouch
	| "PickedUp"
	-- client -> server: (upgradeId: string)
	| "BuyUpgrade"
	-- client -> server: (toolId: string)
	| "BuyTool"
	-- client -> server: (toolId: string)
	| "EquipTool"
	-- client -> server: (helperId: string)
	| "HireHelper"
	-- server -> client: (message: string)
	| "Notify"
	-- server -> client: (shopPosition: Vector3) the player opened the Paw Shop
	| "OpenShop"
	-- lobby, client -> server: no args
	| "CreateParty"
	-- lobby, client -> server: (hostUserId: number)
	| "JoinParty"
	-- lobby, client -> server: no args
	| "LeaveParty"
	-- lobby, client -> server: host only, no args
	| "StartParty"
	-- lobby, client -> server: no args
	| "RequestParties"
	-- lobby, server -> client: (parties: { Types.PartyInfo })
	| "PartiesChanged"

local FOLDER_NAME = "Remotes"

local Remotes = {}

local function folder(): Folder
	if RunService:IsServer() then
		local existing = ReplicatedStorage:FindFirstChild(FOLDER_NAME)
		if existing and existing:IsA("Folder") then
			return existing
		end
		local created = Instance.new("Folder")
		created.Name = FOLDER_NAME
		created.Parent = ReplicatedStorage
		return created
	end
	return ReplicatedStorage:WaitForChild(FOLDER_NAME) :: Folder
end

function Remotes.event(name: RemoteName): RemoteEvent
	local parent = folder()
	if RunService:IsServer() then
		local existing = parent:FindFirstChild(name)
		if existing and existing:IsA("RemoteEvent") then
			return existing
		end
		local created = Instance.new("RemoteEvent")
		created.Name = name
		created.Parent = parent
		return created
	end
	return parent:WaitForChild(name) :: RemoteEvent
end

return Remotes
