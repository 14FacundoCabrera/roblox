--!strict
-- The Paw Shop: a little cottage where tools and helper cats are sold. The
-- counter holds a ProximityPrompt that opens the shop window on the
-- client; the server only accepts tool and helper purchases near it.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))

local Build = require(script.Parent.Build)

local WALL = Color3.fromRGB(250, 228, 196)
local ROOF = Color3.fromRGB(70, 130, 190)
local TRIM = Color3.fromRGB(128, 86, 52)
local FLOOR = Color3.fromRGB(181, 128, 80)
local WHITE = Color3.fromRGB(250, 246, 238)
local GLASS = Color3.fromRGB(190, 225, 245)

-- Size of the cottage (local X, Y, Z). The front (local -Z) has the door.
local WIDTH, HEIGHT, DEPTH = 30, 14, 24
local DOOR_WIDTH, DOOR_HEIGHT = 10, 12
local FLOOR_TOP = 1

local Shop = {}

local function sign(parent: BasePart, text: string)
	local gui = Instance.new("SurfaceGui")
	gui.Face = Enum.NormalId.Front
	gui.LightInfluence = 0
	gui.PixelsPerStud = 40
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.FredokaOne
	label.TextScaled = true
	label.TextColor3 = WHITE
	label.TextStrokeTransparency = 0.3
	label.Text = text
	label.Parent = gui
	gui.Parent = parent
end

-- A sitting cat made of balls: body, head and two ears.
local function catFigure(style: Build.Style, size: number, frame: CFrame, name: string)
	Build.ball(style, size, (frame * CFrame.new(0, size / 2, 0)).Position, name)
	local head = size * 0.8
	local headFrame = frame * CFrame.new(0, size + head * 0.3, -size * 0.1)
	Build.ball(style, head, headFrame.Position)
	for _, side in { -1, 1 } do
		Build.wedge(
			style,
			Vector3.new(head * 0.12, head * 0.4, head * 0.3),
			headFrame
				* CFrame.new(side * head * 0.28, head * 0.5, 0)
				* CFrame.Angles(0, math.pi / 2, 0)
		)
	end
end

local function buildWalls(shop: Model, at: (number, number, number) -> CFrame)
	local wall = Build.style(shop, WALL, Enum.Material.Plaster)
	local trim = Build.style(shop, TRIM, Enum.Material.Wood)
	local wallY = FLOOR_TOP + HEIGHT / 2
	local halfW, halfD = WIDTH / 2, DEPTH / 2

	Build.block(
		Build.style(shop, FLOOR, Enum.Material.WoodPlanks),
		Vector3.new(WIDTH, FLOOR_TOP, DEPTH),
		at(0, FLOOR_TOP / 2, 0),
		"Floor"
	)
	Build.block(wall, Vector3.new(WIDTH, HEIGHT, 1), at(0, wallY, halfD - 0.5), "BackWall")
	for _, side in { -1, 1 } do
		Build.block(
			wall,
			Vector3.new(1, HEIGHT, DEPTH),
			at(side * (halfW - 0.5), wallY, 0),
			"SideWall"
		)
		-- Front wall on each side of the doorway.
		local pieceWidth = (WIDTH - DOOR_WIDTH) / 2
		Build.block(
			wall,
			Vector3.new(pieceWidth, HEIGHT, 1),
			at(side * (DOOR_WIDTH / 2 + pieceWidth / 2), wallY, -halfD + 0.5),
			"FrontWall"
		)
		-- Corner beams and door frame.
		for _, z in { -halfD, halfD } do
			Build.block(trim, Vector3.new(1.2, HEIGHT, 1.2), at(side * halfW, wallY, z))
		end
		Build.block(
			trim,
			Vector3.new(0.8, DOOR_HEIGHT, 1.4),
			at(side * (DOOR_WIDTH / 2 + 0.4), FLOOR_TOP + DOOR_HEIGHT / 2, -halfD + 0.5)
		)
		-- A window in each side wall.
		local pane = Build.style(shop, GLASS, Enum.Material.Glass, false)
		Build.block(trim, Vector3.new(0.3, 6, 7), at(side * (halfW + 0.1), wallY, 0))
		Build.block(pane, Vector3.new(0.4, 5, 6), at(side * (halfW + 0.15), wallY, 0), "Window").Transparency =
			0.3
	end
	local lintel = HEIGHT - DOOR_HEIGHT
	Build.block(
		wall,
		Vector3.new(DOOR_WIDTH, lintel, 1),
		at(0, FLOOR_TOP + DOOR_HEIGHT + lintel / 2, -halfD + 0.5),
		"Lintel"
	)
	Build.block(
		trim,
		Vector3.new(DOOR_WIDTH + 1.6, 0.8, 1.4),
		at(0, FLOOR_TOP + DOOR_HEIGHT + 0.4, -halfD + 0.5)
	)

	-- A step up to the door and a mat inside it.
	Build.block(
		Build.style(shop, TRIM, Enum.Material.WoodPlanks),
		Vector3.new(DOOR_WIDTH + 2, FLOOR_TOP / 2, 3),
		at(0, FLOOR_TOP / 4, -halfD - 1.5),
		"Step"
	)
	Build.block(
		Build.style(shop, Color3.fromRGB(200, 70, 70), Enum.Material.Fabric, false),
		Vector3.new(6, 0.1, 3),
		at(0, FLOOR_TOP + 0.05, -halfD + 3),
		"Doormat"
	)
end

local function buildRoof(shop: Model, at: (number, number, number) -> CFrame)
	local wall = Build.style(shop, WALL, Enum.Material.Plaster)
	local roof = Build.style(shop, ROOF, Enum.Material.Slate)
	local top = FLOOR_TOP + HEIGHT
	local slope = math.rad(30)

	-- Gable: stepped fill under two roof slabs.
	local steps = 4
	local stepHeight = math.tan(slope) * WIDTH / 2 / steps
	for k = 0, steps - 1 do
		local w = WIDTH * (1 - (k + 0.5) / steps)
		Build.block(
			wall,
			Vector3.new(w, stepHeight, DEPTH),
			at(0, top + stepHeight * (k + 0.5), 0),
			"Gable"
		)
	end
	local slabLength = (WIDTH / 2 + 2) / math.cos(slope)
	for _, side in { -1, 1 } do
		local cframe = at(side * WIDTH / 4, top + math.tan(slope) * WIDTH / 4 + 0.6, 0)
			* CFrame.Angles(0, 0, -side * slope)
		Build.block(roof, Vector3.new(slabLength, 1.2, DEPTH + 3), cframe, "Roof")
	end
	Build.post(
		Build.style(shop, Color3.fromRGB(150, 150, 160), Enum.Material.Brick),
		6,
		3,
		at(-WIDTH / 4, top + 4, DEPTH / 4).Position,
		"Chimney"
	)

	-- Sign on the front gable, and a label everyone can see from afar.
	local board = Build.block(
		Build.style(shop, TRIM, Enum.Material.WoodPlanks),
		Vector3.new(16, 3.6, 0.4),
		at(0, top + 2.6, -DEPTH / 2 - 0.2),
		"Sign"
	)
	sign(board, "PAW SHOP")
	Build.label(board, "🛒 Tools & Helpers", 8, 600)
end

local function buildInside(shop: Model, at: (number, number, number) -> CFrame): BasePart
	local trim = Build.style(shop, TRIM, Enum.Material.Wood)
	local wood = Build.style(shop, FLOOR, Enum.Material.WoodPlanks)

	-- Counter, with the shopkeeper behind it.
	Build.block(trim, Vector3.new(18, 4, 3), at(0, FLOOR_TOP + 2, 3), "Counter")
	local counterTop =
		Build.block(wood, Vector3.new(19, 0.6, 3.6), at(0, FLOOR_TOP + 4.3, 3), "CounterTop")
	local keeper = Build.style(shop, Color3.fromRGB(235, 205, 160), Enum.Material.Fabric)
	catFigure(keeper, 5, at(0, FLOOR_TOP, 7.5), "Keeper")
	Build.label(Build.ball(keeper, 0.5, at(0, FLOOR_TOP + 9, 7.5).Position), "Mittens", 2.5, 60)

	-- Shelf on the back wall with the tools for sale.
	local small = Build.style(shop, TRIM, Enum.Material.Wood, false)
	Build.block(small, Vector3.new(22, 0.5, 1.6), at(0, FLOOR_TOP + 8, DEPTH / 2 - 1.8), "Shelf")
	local shelf = FLOOR_TOP + 8.25
	local z = DEPTH / 2 - 1.8
	-- Rubber glove.
	Build.ball(
		Build.style(shop, Color3.fromRGB(250, 210, 60), Enum.Material.Plastic, false),
		1.6,
		at(-8, shelf + 0.8, z).Position,
		"Glove"
	)
	-- Fine comb: a spine and teeth.
	local comb = Build.style(shop, Color3.fromRGB(230, 120, 160), Enum.Material.Plastic, false)
	Build.block(comb, Vector3.new(3, 0.5, 0.3), at(-3.5, shelf + 2, z), "Comb")
	for i = 0, 5 do
		Build.block(comb, Vector3.new(0.2, 1.2, 0.2), at(-4.75 + i * 0.5, shelf + 1.2, z))
	end
	-- Slicker brush: handle and bristle pad.
	local brush = Build.style(shop, Color3.fromRGB(90, 160, 220), Enum.Material.Plastic, false)
	Build.block(brush, Vector3.new(0.5, 2.2, 0.4), at(1.5, shelf + 1.1, z), "Brush")
	Build.block(brush, Vector3.new(2, 1.2, 0.8), at(1.5, shelf + 2.6, z))
	-- Vacuum standing in the corner.
	local vacuum = Build.style(shop, Color3.fromRGB(200, 60, 60), Enum.Material.Metal, false)
	local corner = at(WIDTH / 2 - 3, FLOOR_TOP, DEPTH / 2 - 3).Position
	Build.post(vacuum, 3, 2.4, corner, "Vacuum")
	Build.rod(vacuum, corner + Vector3.new(0, 3, 0), corner + Vector3.new(0, 7.5, 0), 0.4)

	-- A warm lamp under the ceiling.
	local lamp = Build.ball(
		Build.style(shop, Color3.fromRGB(255, 225, 160), Enum.Material.Neon, false),
		1.6,
		at(0, FLOOR_TOP + HEIGHT - 1.5, 0).Position,
		"Lamp"
	)
	local light = Instance.new("PointLight")
	light.Range = 30
	light.Brightness = 1.5
	light.Color = Color3.fromRGB(255, 220, 170)
	light.Parent = lamp

	return counterTop
end

-- Statues of the helper cats on pedestals beside the shop.
local function buildDisplay(shop: Model, at: (number, number, number) -> CFrame)
	local pedestal = Build.style(shop, TRIM, Enum.Material.WoodPlanks)
	for i, def in Config.HELPERS do
		local z = -DEPTH / 2 + 3 + (i - 1) * 7
		local x = WIDTH / 2 + 4.5
		Build.block(pedestal, Vector3.new(4, 1, 4), at(x, 0.5, z), "Pedestal")
		local style = Build.style(shop, def.color, Enum.Material.Fabric)
		catFigure(style, 2 + i * 0.6, at(x, 1, z), def.id)
	end
end

-- Builds the shop at `position`, its door facing `facing`. Returns the model
-- and the prompt that opens the shop window.
function Shop.build(parent: Instance, position: Vector3, facing: Vector3): (Model, ProximityPrompt)
	local shop = Build.model("PawShop", parent)
	local frame = CFrame.lookAt(position, Vector3.new(facing.X, position.Y, facing.Z))
	local function at(x: number, y: number, z: number): CFrame
		return frame * CFrame.new(x, y, z)
	end

	buildWalls(shop, at)
	buildRoof(shop, at)
	local counterTop = buildInside(shop, at)
	buildDisplay(shop, at)

	-- The prompt sits on the customer's side of the counter.
	local promptPoint = Instance.new("Attachment")
	promptPoint.Name = "ShopPoint"
	promptPoint.Position = Vector3.new(0, 0.5, -2)
	promptPoint.Parent = counterTop
	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = "Shop"
	prompt.ObjectText = "Paw Shop"
	prompt.HoldDuration = 0
	prompt.MaxActivationDistance = 12
	prompt.RequiresLineOfSight = false
	prompt.Parent = promptPoint

	return shop, prompt
end

return Shop
