--!strict
-- Hired helper cats: player-sized cats that roam the belly and pat it for
-- their owner on a timer. Their drops go into the owner's pouch.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Types = require(Shared:WaitForChild("Types"))

local DataService = require(script.Parent.DataService)
local PettingSystem = require(script.Parent.PettingSystem)
local WorldSystem = require(script.Parent.WorldSystem)

type Helper = {
	def: Types.HelperDef,
	timer: number,
	body: BasePart,
	model: Model,
}

local TICK = 0.25
local HOP_TWEEN = TweenInfo.new(0.35, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
-- Helpers roam within this fraction of the belly's width around its centre.
local SPREAD = 0.25

local HelperSystem = {}

local rng = Random.new()
local helpers: { [Player]: { Helper } } = {}
local folder: Folder
local spotParams = RaycastParams.new()
spotParams.FilterType = Enum.RaycastFilterType.Include

-- A random spot on top of the cat near the belly, standing on its surface.
local function randomSpot(): CFrame
	local belly = WorldSystem.getBelly()
	local cat = WorldSystem.getCat()
	if belly and cat then
		spotParams.FilterDescendantsInstances = { cat }
		local spread = belly.Size.X * SPREAD
		local offset =
			Vector3.new(rng:NextNumber(-spread, spread), 0, rng:NextNumber(-spread, spread))
		local origin = belly.Position + offset + Vector3.new(0, belly.Size.Y, 0)
		local hit = Workspace:Raycast(origin, Vector3.new(0, -belly.Size.Y * 2, 0), spotParams)
		if hit then
			local up = hit.Normal
			local right = up:Cross(Vector3.zAxis)
			right = if right.Magnitude < 1e-3 then Vector3.xAxis else right.Unit
			return CFrame.fromMatrix(hit.Position + up * 1.3, right, up)
		end
	end
	return CFrame.new(0, 60, 0)
end

-- Placeholder look: body + head in the helper's colour, about player size.
-- Swap for a rigged cat model later; only `body` needs to stay.
local function buildModel(def: Types.HelperDef, owner: Player): (Model, BasePart)
	local model = Instance.new("Model")
	model.Name = `{owner.Name}_{def.id}`

	local body = Instance.new("Part")
	body.Name = "Body"
	body.Size = Vector3.new(2.6, 2.6, 4)
	body.Color = def.color
	body.Material = Enum.Material.Fabric
	body.Anchored = true
	body.CanCollide = false
	body.CFrame = randomSpot()
	body.Parent = model

	local head = Instance.new("Part")
	head.Name = "Head"
	head.Shape = Enum.PartType.Ball
	head.Size = Vector3.one * 2.4
	head.Color = def.color
	head.Material = Enum.Material.Fabric
	head.CanCollide = false
	head.Massless = true
	head.CFrame = body.CFrame * CFrame.new(0, 1.2, -2)
	head.Parent = model

	local weld = Instance.new("WeldConstraint")
	weld.Part0 = body
	weld.Part1 = head
	weld.Parent = body

	local tag = Instance.new("BillboardGui")
	tag.Size = UDim2.fromOffset(160, 30)
	tag.StudsOffset = Vector3.new(0, 3.5, 0)
	tag.MaxDistance = 80
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.FredokaOne
	label.TextScaled = true
	label.TextColor3 = Color3.new(1, 1, 1)
	label.TextStrokeTransparency = 0.5
	label.Text = `{owner.DisplayName}'s {def.displayName}`
	label.Parent = tag
	tag.Parent = body

	model.PrimaryPart = body
	model.Parent = folder
	return model, body
end

-- Spawns models for helpers in the profile that don't have one yet.
function HelperSystem.refresh(player: Player, profile: Types.Profile)
	if player.Parent == nil then
		return
	end
	local list: { Helper } = helpers[player] or {}
	helpers[player] = list
	for _, def in Config.HELPERS do
		local have = 0
		for _, helper in list do
			if helper.def == def then
				have += 1
			end
		end
		for _ = have + 1, math.min(profile.helpers[def.id] or 0, def.maxOwned) do
			local model, body = buildModel(def, player)
			local helper: Helper = {
				def = def,
				timer = rng:NextNumber(0, def.patInterval),
				body = body,
				model = model,
			}
			table.insert(list, helper)
		end
	end
end

function HelperSystem.init()
	folder = Instance.new("Folder")
	folder.Name = "Helpers"
	folder.Parent = Workspace

	DataService.onLoaded(HelperSystem.refresh)
	Players.PlayerRemoving:Connect(function(player)
		local list: { Helper }? = helpers[player]
		if list then
			for _, helper in list do
				helper.model:Destroy()
			end
		end
		helpers[player] = nil
	end)
end

function HelperSystem.start()
	local last = os.clock()
	while true do
		task.wait(TICK)
		local now = os.clock()
		local dt = now - last
		last = now
		for player, list in helpers do
			local profile = DataService.get(player)
			if profile then
				for _, helper in list do
					helper.timer += dt
					if helper.timer >= helper.def.patInterval then
						helper.timer %= helper.def.patInterval
						PettingSystem.grantDrops(player, profile, 1)
						TweenService:Create(helper.body, HOP_TWEEN, { CFrame = randomSpot() })
							:Play()
					end
				end
			end
		end
	end
end

return HelperSystem
