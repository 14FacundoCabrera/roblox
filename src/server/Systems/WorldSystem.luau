--!strict
-- Builds a placeholder cat if the place has none. To use a real model, put a
-- Model named "Cat" in Workspace with a BasePart named "Belly" inside it;
-- this system then leaves the world alone.

local Workspace = game:GetService("Workspace")

local BELLY_DIAMETER = 140
-- Studs of the belly ball hidden under the ground, so only a dome shows.
local BELLY_SINK = 45
local HEAD_DIAMETER = 50

local FUR = Color3.fromRGB(235, 160, 90)
local BELLY_FUR = Color3.fromRGB(250, 228, 205)
local DARK = Color3.fromRGB(30, 25, 30)

local WorldSystem = {}

local belly: BasePart? = nil

local function anchored(part: BasePart, color: Color3, parent: Instance)
	part.Anchored = true
	part.Color = color
	part.Material = Enum.Material.Fabric
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	part.Parent = parent
end

local function ball(
	name: string,
	diameter: number,
	position: Vector3,
	color: Color3,
	parent: Instance
): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Shape = Enum.PartType.Ball
	part.Size = Vector3.one * diameter
	part.Position = position
	anchored(part, color, parent)
	return part
end

local function buildCat(): BasePart
	local cat = Instance.new("Model")
	cat.Name = "Cat"

	local radius = BELLY_DIAMETER / 2
	local center = Vector3.new(0, radius - BELLY_SINK, 0)
	local bellyPart = ball("Belly", BELLY_DIAMETER, center, BELLY_FUR, cat)

	-- Head resting on the ground beside the belly, face up.
	local headRadius = HEAD_DIAMETER / 2
	local headCenter = Vector3.new(radius + headRadius - 10, headRadius, 0)
	ball("Head", HEAD_DIAMETER, headCenter, FUR, cat)

	for _, side in { -1, 1 } do
		local ear = Instance.new("WedgePart")
		ear.Name = "Ear"
		ear.Size = Vector3.new(4, 16, 14)
		ear.CFrame = CFrame.new(headCenter + Vector3.new(4, headRadius - 2, side * 12))
			* CFrame.Angles(0, if side > 0 then math.pi else 0, 0)
		anchored(ear, FUR, cat)

		local eyeDirection = Vector3.new(0.45, 0.85, side * 0.3).Unit
		ball("Eye", 7, headCenter + eyeDirection * (headRadius - 2), DARK, cat)
	end

	-- Paws up in the air, as cats sleeping belly-up do.
	for i, offset in
		{
			Vector3.new(30, 0, -40),
			Vector3.new(30, 0, 40),
			Vector3.new(-45, 0, -30),
			Vector3.new(-45, 0, 30),
		}
	do
		local paw = ball("Paw", 22, center + offset + Vector3.new(0, radius * 0.55, 0), FUR, cat)
		paw.Name = `Paw{i}`
	end

	local spawn = Instance.new("SpawnLocation")
	spawn.Name = "BellySpawn"
	spawn.Size = Vector3.new(10, 1, 10)
	spawn.Position = center + Vector3.new(0, radius + 1, 0)
	spawn.Transparency = 1
	spawn.CanCollide = false
	spawn.CanQuery = false
	spawn.Neutral = true
	spawn.Anchored = true
	spawn.Duration = 0
	spawn.Parent = cat

	cat.Parent = Workspace
	return bellyPart
end

-- The part players stand on. Nil only before init().
function WorldSystem.getBelly(): BasePart?
	return belly
end

function WorldSystem.init()
	local existing = Workspace:FindFirstChild("Cat")
	if existing then
		local found = existing:FindFirstChild("Belly", true)
		if found and found:IsA("BasePart") then
			belly = found
			return
		end
		warn("[WorldSystem] Workspace.Cat has no Belly part; building the placeholder cat")
		existing.Name = "CatWithoutBelly"
	end

	if not Workspace:FindFirstChild("Baseplate") then
		local ground = Instance.new("Part")
		ground.Name = "Ground"
		ground.Size = Vector3.new(512, 2, 512)
		ground.Position = Vector3.new(0, -1, 0)
		anchored(ground, Color3.fromRGB(120, 180, 110), Workspace)
		ground.Material = Enum.Material.Grass
	end

	-- Other spawns would drop players inside the belly ball.
	for _, descendant in Workspace:GetDescendants() do
		if descendant:IsA("SpawnLocation") then
			descendant.Enabled = false
		end
	end

	belly = buildCat()
end

return WorldSystem
