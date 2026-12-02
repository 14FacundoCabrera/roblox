--!strict
-- Holds the latest profile the server sent. Read-only mirror: the client
-- never changes it; the server is the source of truth.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Remotes = require(Shared:WaitForChild("Remotes"))
local Types = require(Shared:WaitForChild("Types"))

local changedEvent = Instance.new("BindableEvent")
local profile: Types.Profile? = nil

local StateController = {}

-- Fires (no args) after every profile update; read it with get().
StateController.changed = changedEvent.Event

function StateController.get(): Types.Profile?
	return profile
end

function StateController.init()
	Remotes.event("ProfileChanged").OnClientEvent:Connect(function(snapshot: Types.Profile)
		profile = snapshot
		changedEvent:Fire()
	end)
end

function StateController.start()
	-- The first push may have fired before we connected.
	Remotes.event("RequestProfile"):FireServer()
end

return StateController
