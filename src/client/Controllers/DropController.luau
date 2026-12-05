--!strict
-- Draws this player's things lying on the cat's belly (hair, dust bunnies,
-- dandruff, burdock, whiskers) and picks one up per click or tap. A piece
-- only goes away when the server confirms it went in the pouch.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Remotes = require(Shared:WaitForChild("Remotes"))
local Types = require(Shared:WaitForChild("Types"))

local HudController = require(script.Parent.HudController)
local SoundController = require(script.Parent.SoundController)

local RAY_LENGTH = 500
-- Size of the invisible box you click; bigger than the piece itself.
local HITBOX = 2.6
-- Seconds before the same piece can be asked for again (if the server said
-- no, e.g. the pouch was full).
local RETRY_AFTER = 0.75
-- Rare and up show their name; Epic and up also sparkle.
local RARE_TIER = Config.RARITY_TIER["Rare" :: Types.Rarity]
local EPIC_TIER = Config.RARITY_TIER["Epic" :: Types.Rarity]
local CALICO = {
	Color3.fromRGB(235, 140, 50),
	Color3.fromRGB(40, 32, 30),
	Color3.fromRGB(250, 246, 238),
}

type Piece = { model: Model, position: Vector3 }
type Look = (model: Model, frame: CFrame, rng: Random) -> ()

local DropController = {}

local folder: Folder
local pieces: { [number]: Piece } = {}
local asked: { [number]: number } = {}
local pickUp: RemoteEvent
local hover: Highlight
local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Include

local function part(
	model: Model,
	shape: Enum.PartType,
	size: Vector3,
	cframe: CFrame,
	color: Color3,
	material: Enum.Material
): Part
	local piece = Instance.new("Part")
	piece.Shape = shape
	piece.Size = size
	piece.CFrame = cframe
	piece.Color = color
	piece.Material = material
	piece.Anchored = true
	piece.CanCollide = false
	piece.CanQuery = false
	piece.CanTouch = false
	piece.CastShadow = false
	piece.Parent = model
	return piece
end

-- A thin cylinder from a to b.
local function strand(
	model: Model,
	a: Vector3,
	b: Vector3,
	width: number,
	color: Color3,
	material: Enum.Material
)
	local length = (b - a).Magnitude
	local cframe = CFrame.lookAt((a + b) / 2, b) * CFrame.Angles(0, math.pi / 2, 0)
	part(model, Enum.PartType.Cylinder, Vector3.new(length, width, width), cframe, color, material)
end

-- How each item looks. `frame` sits on the fur, Y along the surface normal.
local LOOKS: { [string]: Look } = {
	hair = function(model, frame, rng)
		-- A small tuft of calico hairs.
		for i = 1, 4 do
			local angle = i * 1.6 + rng:NextNumber(-0.3, 0.3)
			local a = frame * Vector3.new(math.cos(angle) * 0.2, 0.1, math.sin(angle) * 0.2)
			local b = frame
				* Vector3.new(
					math.cos(angle) * 1.1,
					rng:NextNumber(0.2, 0.6),
					math.sin(angle) * 1.1
				)
			strand(model, a, b, 0.12, CALICO[rng:NextInteger(1, #CALICO)], Enum.Material.Fabric)
		end
	end,
	dust_bunny = function(model, frame, rng)
		local grey = Color3.fromRGB(170, 165, 160)
		part(
			model,
			Enum.PartType.Ball,
			Vector3.one * 1.3,
			frame * CFrame.new(0, 0.5, 0),
			grey,
			Enum.Material.Fabric
		)
		for _ = 1, 3 do
			local offset = Vector3.new(rng:NextNumber(-0.6, 0.6), 0.35, rng:NextNumber(-0.6, 0.6))
			part(
				model,
				Enum.PartType.Ball,
				Vector3.one * 0.7,
				frame * CFrame.new(offset),
				grey,
				Enum.Material.Fabric
			)
		end
	end,
	dandruff = function(model, frame, rng)
		for _ = 1, 7 do
			local offset = Vector3.new(rng:NextNumber(-0.8, 0.8), 0.08, rng:NextNumber(-0.8, 0.8))
			part(
				model,
				Enum.PartType.Block,
				Vector3.new(0.35, 0.08, 0.3),
				frame * CFrame.new(offset) * CFrame.Angles(0, rng:NextNumber(0, math.pi), 0),
				Color3.fromRGB(252, 252, 250),
				Enum.Material.SmoothPlastic
			)
		end
	end,
	burdock = function(model, frame, rng)
		local center = frame * CFrame.new(0, 0.6, 0)
		local green = Color3.fromRGB(110, 150, 60)
		part(model, Enum.PartType.Ball, Vector3.one * 1.1, center, green, Enum.Material.Grass)
		-- Hooked spikes all around.
		for _ = 1, 10 do
			local direction = rng:NextUnitVector()
			strand(
				model,
				center.Position,
				center.Position + direction * 0.85,
				0.1,
				Color3.fromRGB(150, 120, 60),
				Enum.Material.Wood
			)
		end
	end,
	golden_whisker = function(model, frame, _rng)
		local a = frame * Vector3.new(-1.2, 0.15, 0)
		local b = frame * Vector3.new(1.2, 0.35, 0.2)
		strand(model, a, b, 0.14, Color3.fromRGB(255, 205, 70), Enum.Material.Neon)
	end,
}

local function fallbackLook(item: Types.ItemDef): Look
	return function(model, frame, _rng)
		part(
			model,
			Enum.PartType.Ball,
			Vector3.one,
			frame * CFrame.new(0, 0.5, 0),
			Config.RARITY_COLOR[item.rarity],
			Enum.Material.SmoothPlastic
		)
	end
end

-- Rare and better things sparkle and show their name.
local function decorate(model: Model, hitbox: BasePart, item: Types.ItemDef)
	local tier = Config.RARITY_TIER[item.rarity]
	if tier >= RARE_TIER then
		local tag = Instance.new("BillboardGui")
		tag.Size = UDim2.fromOffset(120, 24)
		tag.StudsOffset = Vector3.new(0, 1.8, 0)
		tag.MaxDistance = 45
		tag.LightInfluence = 0
		local label = Instance.new("TextLabel")
		label.Size = UDim2.fromScale(1, 1)
		label.BackgroundTransparency = 1
		label.Font = Enum.Font.FredokaOne
		label.TextScaled = true
		label.TextColor3 = Config.RARITY_COLOR[item.rarity]
		label.TextStrokeTransparency = 0.3
		label.Text = item.displayName
		label.Parent = tag
		tag.Parent = hitbox
	end
	if tier >= EPIC_TIER then
		local sparkles = Instance.new("Sparkles")
		sparkles.SparkleColor = Config.RARITY_COLOR[item.rarity]
		sparkles.Parent = hitbox
		local light = Instance.new("PointLight")
		light.Color = Config.RARITY_COLOR[item.rarity]
		light.Range = 6
		light.Brightness = 1.5
		light.Parent = hitbox
	end
	model.Name = item.id
end

local function spawnPiece(drop: Types.LooseDrop)
	local item = Config.ITEMS_BY_ID[drop.itemId]
	if item and not pieces[drop.id] then
		-- Lie flat on the fur, turned a random way.
		local rng = Random.new(drop.id)
		local up = drop.normal.Unit
		local right = up:Cross(Vector3.zAxis)
		right = if right.Magnitude < 1e-3 then Vector3.xAxis else right.Unit
		local frame = CFrame.fromMatrix(drop.position, right, up)
			* CFrame.Angles(0, rng:NextNumber(0, 2 * math.pi), 0)

		local model = Instance.new("Model")
		local hitbox = Instance.new("Part")
		hitbox.Name = "Hitbox"
		hitbox.Size = Vector3.one * HITBOX
		hitbox.CFrame = frame * CFrame.new(0, HITBOX / 2 - 0.4, 0)
		hitbox.Transparency = 1
		hitbox.Anchored = true
		hitbox.CanCollide = false
		hitbox.CanTouch = false
		hitbox:SetAttribute("DropId", drop.id)
		hitbox.Parent = model
		model.PrimaryPart = hitbox

		local look = LOOKS[item.id] or fallbackLook(item)
		look(model, frame, rng)
		decorate(model, hitbox, item)
		model.Parent = folder
		pieces[drop.id] = { model = model, position = drop.position }
	end
end

local function onDropped(drops: { Types.LooseDrop }, _bellyFull: boolean, shed: boolean)
	for _, drop in drops do
		spawnPiece(drop)
	end
	if #drops > 0 and not shed then
		SoundController.play("pop", 0.9 + math.random() * 0.3)
	end
end

local function onPickedUp(dropId: number, itemId: string)
	local piece = pieces[dropId]
	if piece then
		piece.model:Destroy()
	end
	pieces[dropId] = nil
	asked[dropId] = nil
	local item = Config.ITEMS_BY_ID[itemId]
	if item then
		local tier = Config.RARITY_TIER[item.rarity]
		SoundController.play("pickUp", 1 + tier * 0.15)
		if tier >= RARE_TIER then
			SoundController.chime(1 + (tier - RARE_TIER) * 0.2)
		end
	end
end

-- The piece the ray hits first, unless the cat is in front of it.
local function pieceAlong(ray: Ray): (number?, Piece?)
	local cat = Workspace:FindFirstChild("Cat")
	rayParams.FilterDescendantsInstances = if cat then { folder, cat } else { folder }
	local hit = Workspace:Raycast(ray.Origin, ray.Direction * RAY_LENGTH, rayParams)
	local id = if hit then hit.Instance:GetAttribute("DropId") else nil
	if type(id) == "number" then
		return id, pieces[id]
	end
	return nil, nil
end

-- Picks up the piece under `ray`, if any. True when the click hit a piece,
-- so the click doesn't also start petting.
function DropController.pickAt(ray: Ray): boolean
	local id, piece = pieceAlong(ray)
	if id and piece then
		local character = Players.LocalPlayer.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		local now = os.clock()
		if
			root
			and root:IsA("BasePart")
			and (root.Position - piece.position).Magnitude > Config.PICKUP_RANGE
		then
			HudController.toast("Get closer to pick that up")
		elseif now >= (asked[id] or 0) then
			asked[id] = now + RETRY_AFTER
			pickUp:FireServer(id)
		end
		return true
	end
	return false
end

function DropController.init()
	pickUp = Remotes.event("PickUp")
	folder = Instance.new("Folder")
	folder.Name = "MyDrops"
	folder.Parent = Workspace

	hover = Instance.new("Highlight")
	hover.FillColor = Color3.new(1, 1, 1)
	hover.FillTransparency = 0.7
	hover.OutlineColor = Color3.new(1, 1, 1)
	hover.DepthMode = Enum.HighlightDepthMode.Occluded
	hover.Parent = folder

	Remotes.event("Dropped").OnClientEvent:Connect(onDropped)
	Remotes.event("PickedUp").OnClientEvent:Connect(onPickedUp)
end

function DropController.start()
	-- Outline the piece under the mouse.
	RunService.RenderStepped:Connect(function()
		local camera = Workspace.CurrentCamera
		local adornee: Model? = nil
		if camera and UserInputService.MouseEnabled then
			local mouse = UserInputService:GetMouseLocation()
			local _, piece = pieceAlong(camera:ViewportPointToRay(mouse.X, mouse.Y))
			adornee = if piece then piece.model else nil
		end
		if hover.Adornee ~= adornee then
			hover.Adornee = adornee
		end
	end)
end

return DropController
