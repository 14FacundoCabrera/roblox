--!strict
-- Owned grooming tools are real Roblox Tools in the player's hotbar. The
-- one in your hand is the one you pet with; an empty hand is the bare hand.
-- The server builds the Tools and watches which one is held, and keeps
-- profile.equippedTool (what Economy reads) in step with it.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Types = require(Shared:WaitForChild("Types"))

local ToolModels = require(script.Parent.Parent:WaitForChild("World"):WaitForChild("ToolModels"))
local DataService = require(script.Parent.DataService)

local BARE_HAND = Config.STARTING_TOOL

local ToolSystem = {}

local function toolIdOf(instance: Instance): string?
	local id = instance:GetAttribute("ToolId")
	return if instance:IsA("Tool") and type(id) == "string" then id else nil
end

-- The player's Tool for `toolId`, in the backpack or in their hand.
local function findTool(player: Player, toolId: string): Tool?
	local containers: { Instance? } = { player:FindFirstChildOfClass("Backpack"), player.Character }
	for _, container in containers do
		if container then
			for _, child in container:GetChildren() do
				if child:IsA("Tool") and toolIdOf(child) == toolId then
					return child
				end
			end
		end
	end
	return nil
end

-- Puts a Tool in the backpack for every owned tool that has none yet.
function ToolSystem.sync(player: Player, profile: Types.Profile)
	local backpack = player:FindFirstChildOfClass("Backpack")
	if backpack then
		for _, def in Config.TOOLS do
			if profile.ownedTools[def.id] and not findTool(player, def.id) then
				local tool = ToolModels.build(def)
				if tool then
					tool.Parent = backpack
				end
			end
		end
	end
end

-- Puts `toolId` in the player's hand (or empties it for the bare hand).
function ToolSystem.equip(player: Player, profile: Types.Profile, toolId: string)
	if profile.ownedTools[toolId] then
		local character = player.Character
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		local tool = findTool(player, toolId)
		if humanoid and tool then
			humanoid:EquipTool(tool)
		elseif humanoid then
			humanoid:UnequipTools()
		end
		profile.equippedTool = toolId
		DataService.changed(player)
	end
end

local function watchCharacter(player: Player, character: Model)
	-- A Tool moved into the character is now in hand.
	character.ChildAdded:Connect(function(child)
		local toolId = toolIdOf(child)
		local profile = DataService.get(player)
		if toolId and profile and profile.ownedTools[toolId] then
			profile.equippedTool = toolId
			DataService.changed(player)
		end
	end)
	-- Put back in the backpack: the hand is empty. A Tool destroyed with
	-- the character (death) keeps the choice for the next life.
	character.ChildRemoved:Connect(function(child)
		local toolId = toolIdOf(child)
		local profile = DataService.get(player)
		local backpack = player:FindFirstChildOfClass("Backpack")
		if
			toolId
			and profile
			and profile.equippedTool == toolId
			and backpack
			and child.Parent == backpack
		then
			profile.equippedTool = BARE_HAND
			DataService.changed(player)
		end
	end)

	-- Each life starts with a fresh backpack: refill it, then hand back
	-- the tool that was in use.
	task.defer(function()
		local profile = DataService.get(player)
		if profile and character.Parent then
			player:WaitForChild("Backpack", 10)
			ToolSystem.sync(player, profile)
			if profile.equippedTool ~= BARE_HAND then
				character:WaitForChild("Humanoid", 10)
				ToolSystem.equip(player, profile, profile.equippedTool)
			end
		end
	end)
end

local function onLoaded(player: Player, _profile: Types.Profile)
	player.CharacterAdded:Connect(function(character)
		watchCharacter(player, character)
	end)
	local character = player.Character
	if character then
		watchCharacter(player, character)
	end
end

function ToolSystem.init()
	DataService.onLoaded(onLoaded)
end

return ToolSystem
