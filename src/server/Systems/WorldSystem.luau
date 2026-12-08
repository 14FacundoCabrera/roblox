--!strict
-- Builds the world when the place doesn't have one yet: the cat and its
-- steps, the Fluff Market, the Paw Shop, the farm and the landscape. A
-- piece already in Workspace under the same name (Cat, Market, PawShop,
-- Farm, Scenery) is left alone, so each one can be replaced with a hand-made model in Studio.

local Workspace = game:GetService("Workspace")

local World = script.Parent.Parent:WaitForChild("World")
local Build = require(World:WaitForChild("Build"))
local Cat = require(World:WaitForChild("Cat"))
local Farm = require(World:WaitForChild("Farm"))
local Market = require(World:WaitForChild("Market"))
local Nature = require(World:WaitForChild("Nature"))
local Shop = require(World:WaitForChild("Shop"))

-- Layout (x, z). The cat sits at the origin; see World/Cat for its shape.
-- The market and the shop stand on either side of the foot of the steps.
local MARKET_POSITION = Vector3.new(42, 0, 138)
local SHOP_POSITION = Vector3.new(-42, 0, 138)
local FARM_ORIGIN = Vector3.new(-70, 0, -210)
local POND_CENTER = Vector3.new(-190, 0, 60)
local POND_RADIUS = 22
-- From the foot of the steps to each door (doors face the steps).
local STEPS_TO_MARKET = { Vector2.new(0, 158), Vector2.new(28, 143) }
local STEPS_TO_SHOP = { Vector2.new(0, 158), Vector2.new(-28, 143) }
-- Swings out around the shop's helper statues.
local STEPS_TO_FARM = {
	Vector2.new(0, 158),
	Vector2.new(-30, 180),
	Vector2.new(-110, 162),
	Vector2.new(-150, 40),
	Vector2.new(-120, -100),
	Vector2.new(-70, -180),
}

local WorldSystem = {}

local cat: Model? = nil
local belly: BasePart? = nil
local sellPrompt: ProximityPrompt? = nil
local shopPrompt: ProximityPrompt? = nil

local function pathZones(points: { Vector2 }, zones: { Nature.Zone })
	for i = 1, #points - 1 do
		local a, b = points[i], points[i + 1]
		local steps = math.ceil((b - a).Magnitude / 15)
		for s = 0, steps do
			table.insert(zones, { center = a:Lerp(b, s / steps), radius = 12 })
		end
	end
end

local function buildScenery()
	-- The terrain replaces the template baseplate.
	local baseplate = Workspace:FindFirstChild("Baseplate")
	if baseplate then
		baseplate:Destroy()
	end

	local scenery = Build.model("Scenery", Workspace)
	local rng = Random.new(3) -- fixed seed: same world on every server
	Nature.lighting()
	Nature.terrain(rng)
	Nature.path(STEPS_TO_MARKET, 10)
	Nature.path(STEPS_TO_SHOP, 10)
	Nature.path(STEPS_TO_FARM, 8)
	Nature.pond(scenery, POND_CENTER, POND_RADIUS, rng)
	if not Workspace:FindFirstChild("Farm") then
		Farm.build(Workspace, FARM_ORIGIN)
	end

	local zones: { Nature.Zone } = {
		{ center = Vector2.zero, radius = 140 }, -- cat, head and tail
		{ center = Vector2.new(0, 155), radius = 25 }, -- bottom of the steps
		{ center = Vector2.new(MARKET_POSITION.X, MARKET_POSITION.Z), radius = 35 },
		{ center = Vector2.new(SHOP_POSITION.X, SHOP_POSITION.Z), radius = 35 },
		{ center = Vector2.new(FARM_ORIGIN.X + 40, FARM_ORIGIN.Z + 10), radius = 120 },
		{ center = Vector2.new(POND_CENTER.X, POND_CENTER.Z), radius = POND_RADIUS + 18 },
	}
	pathZones(STEPS_TO_MARKET, zones)
	pathZones(STEPS_TO_SHOP, zones)
	pathZones(STEPS_TO_FARM, zones)
	Nature.scatter(scenery, zones, rng)
end

local function setupCat()
	local existing = Workspace:FindFirstChild("Cat")
	local found = existing and existing:FindFirstChild("Belly", true)
	if existing and existing:IsA("Model") and found and found:IsA("BasePart") then
		cat, belly = existing, found
		return
	end
	if existing then
		warn("[WorldSystem] Workspace.Cat has no Belly part; building the default cat")
		existing.Name = "CatWithoutBelly"
	end
	-- Other spawns would drop players far from the cat.
	for _, descendant in Workspace:GetDescendants() do
		if descendant:IsA("SpawnLocation") then
			descendant.Enabled = false
		end
	end
	cat, belly = Cat.build(Workspace)
end

local function setupMarket()
	local existing = Workspace:FindFirstChild("Market")
	local prompt = existing and existing:FindFirstChildWhichIsA("ProximityPrompt", true)
	if prompt then
		sellPrompt = prompt
		return
	end
	local _, built = Market.build(Workspace, MARKET_POSITION, Cat.STEPS_BOTTOM)
	sellPrompt = built
end

local function setupShop()
	local existing = Workspace:FindFirstChild("PawShop")
	local prompt = existing and existing:FindFirstChildWhichIsA("ProximityPrompt", true)
	if prompt then
		shopPrompt = prompt
		return
	end
	local _, built = Shop.build(Workspace, SHOP_POSITION, Cat.STEPS_BOTTOM)
	shopPrompt = built
end

-- The cat model; standing on any part of it counts as being on the cat.
function WorldSystem.getCat(): Model?
	return cat
end

-- The belly part, where helper cats sit. Nil only before init().
function WorldSystem.getBelly(): BasePart?
	return belly
end

-- The prompt at the Fluff Market counter that sells the pouch.
function WorldSystem.getSellPrompt(): ProximityPrompt?
	return sellPrompt
end

-- The prompt at the Paw Shop counter that opens the tool and helper shop.
function WorldSystem.getShopPrompt(): ProximityPrompt?
	return shopPrompt
end

function WorldSystem.init()
	if not Workspace:FindFirstChild("Scenery") then
		buildScenery()
	end
	setupCat()
	setupMarket()
	setupShop()
end

return WorldSystem
