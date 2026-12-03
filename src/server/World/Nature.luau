--!strict
-- Landscape: grass terrain with rolling hills, sky and lighting, dirt
-- paths, a pond, trees, rocks and flowers.

local Lighting = game:GetService("Lighting")
local Workspace = game:GetService("Workspace")

local Build = require(script.Parent.Build)

-- A circle on the ground (x, z) that scenery must not cover.
export type Zone = { center: Vector2, radius: number }

local MAP_SIZE = 1024
local TRUNK = Color3.fromRGB(110, 76, 48)
local LEAVES = {
	Color3.fromRGB(86, 160, 70),
	Color3.fromRGB(70, 140, 62),
	Color3.fromRGB(110, 175, 80),
}
local FLOWERS = {
	Color3.fromRGB(255, 120, 150),
	Color3.fromRGB(255, 220, 90),
	Color3.fromRGB(170, 130, 255),
	Color3.fromRGB(255, 255, 255),
}

local Nature = {}

local function blocked(x: number, z: number, zones: { Zone }): boolean
	local point = Vector2.new(x, z)
	for _, zone in zones do
		if (point - zone.center).Magnitude < zone.radius then
			return true
		end
	end
	return false
end

function Nature.lighting()
	Lighting.ClockTime = 14.5
	Lighting.Brightness = 2.4
	Lighting.OutdoorAmbient = Color3.fromRGB(150, 140, 130)
	Lighting.GlobalShadows = true
	if not Lighting:FindFirstChildOfClass("Atmosphere") then
		local atmosphere = Instance.new("Atmosphere")
		atmosphere.Density = 0.28
		atmosphere.Offset = 0.15
		atmosphere.Color = Color3.fromRGB(200, 220, 235)
		atmosphere.Decay = Color3.fromRGB(120, 140, 170)
		atmosphere.Glare = 0.2
		atmosphere.Haze = 1.4
		atmosphere.Parent = Lighting
	end
end

function Nature.terrain(rng: Random)
	local terrain = Workspace.Terrain
	terrain:SetMaterialColor(Enum.Material.Grass, Color3.fromRGB(112, 172, 82))
	terrain:SetMaterialColor(Enum.Material.Ground, Color3.fromRGB(150, 112, 72))
	terrain:SetMaterialColor(Enum.Material.Sand, Color3.fromRGB(226, 208, 160))
	terrain.WaterColor = Color3.fromRGB(70, 160, 200)
	terrain.WaterTransparency = 0.6
	pcall(function()
		-- Grass blades; not settable from scripts on every engine version.
		(terrain :: any).Decoration = true
	end)
	if not terrain:FindFirstChildOfClass("Clouds") then
		local clouds = Instance.new("Clouds")
		clouds.Cover = 0.55
		clouds.Density = 0.6
		clouds.Parent = terrain
	end

	-- Flat grass, its top at y = 0.
	terrain:FillBlock(
		CFrame.new(0, -6, 0),
		Vector3.new(MAP_SIZE, 12, MAP_SIZE),
		Enum.Material.Grass
	)

	-- A ring of rolling hills closes the map in.
	local hills = 30
	for i = 1, hills do
		local angle = (i / hills) * 2 * math.pi + rng:NextNumber(-0.08, 0.08)
		local distance = rng:NextNumber(420, 480)
		local radius = rng:NextNumber(60, 110)
		local center =
			Vector3.new(math.cos(angle) * distance, -radius * 0.45, math.sin(angle) * distance)
		terrain:FillBall(center, radius, Enum.Material.Grass)
	end
end

-- Dirt path through the given points (x, z).
function Nature.path(points: { Vector2 }, width: number)
	local terrain = Workspace.Terrain
	for i = 1, #points - 1 do
		local a = Vector3.new(points[i].X, -2, points[i].Y)
		local b = Vector3.new(points[i + 1].X, -2, points[i + 1].Y)
		local length = (b - a).Magnitude
		terrain:FillBlock(
			CFrame.lookAt((a + b) / 2, b),
			Vector3.new(width, 4, length + width),
			Enum.Material.Ground
		)
	end
end

function Nature.pond(parent: Instance, center: Vector3, radius: number, rng: Random)
	local terrain = Workspace.Terrain
	local disc = CFrame.new(center + Vector3.new(0, -3, 0))
	terrain:FillCylinder(disc, 6, radius + 6, Enum.Material.Sand)
	terrain:FillCylinder(disc, 6, radius, Enum.Material.Water)

	local pad = Build.style(parent, Color3.fromRGB(70, 150, 70), Enum.Material.Grass, false)
	local flower =
		Build.style(parent, Color3.fromRGB(255, 170, 200), Enum.Material.SmoothPlastic, false)
	for _ = 1, 7 do
		local angle = rng:NextNumber(0, 2 * math.pi)
		local distance = rng:NextNumber(0, radius - 4)
		local position = center
			+ Vector3.new(math.cos(angle) * distance, 0.1, math.sin(angle) * distance)
		Build.cylinder(
			pad,
			0.2,
			rng:NextNumber(2.5, 4),
			CFrame.new(position) * CFrame.Angles(0, 0, math.pi / 2),
			"LilyPad"
		)
		if rng:NextNumber() < 0.4 then
			Build.ball(flower, 0.9, position + Vector3.new(0, 0.4, 0))
		end
	end
end

local function roundTree(parent: Instance, base: Vector3, scale: number, rng: Random)
	local trunk = Build.style(parent, TRUNK, Enum.Material.Wood)
	local leaves = Build.style(parent, LEAVES[rng:NextInteger(1, #LEAVES)], Enum.Material.Grass)
	local height = 10 * scale
	Build.post(trunk, height, 2.2 * scale, base, "Trunk")
	local top = base + Vector3.new(0, height, 0)
	Build.ball(leaves, 11 * scale, top, "Leaves")
	Build.ball(leaves, 8 * scale, top + Vector3.new(3.5, -1.5, 1) * scale, "Leaves")
	Build.ball(leaves, 8 * scale, top + Vector3.new(-3, -1, -2.5) * scale, "Leaves")
	Build.ball(leaves, 7 * scale, top + Vector3.new(0.5, 4, 0) * scale, "Leaves")
end

local function pineTree(parent: Instance, base: Vector3, scale: number)
	local trunk = Build.style(parent, TRUNK, Enum.Material.Wood)
	local needles = Build.style(parent, Color3.fromRGB(50, 112, 70), Enum.Material.Grass)
	Build.post(trunk, 6 * scale, 1.8 * scale, base, "Trunk")
	-- Stacked discs, widest at the bottom.
	for layer = 0, 3 do
		local y = (5 + layer * 3.6) * scale
		local diameter = (13 - layer * 3) * scale
		Build.post(needles, 3.4 * scale, diameter, base + Vector3.new(0, y, 0), "Needles")
	end
	Build.ball(needles, 2.2 * scale, base + Vector3.new(0, 19.5 * scale, 0), "Needles")
end

local function bush(parent: Instance, base: Vector3, rng: Random)
	local leaves = Build.style(parent, LEAVES[rng:NextInteger(1, #LEAVES)], Enum.Material.Grass)
	Build.ball(leaves, rng:NextNumber(4, 6), base + Vector3.new(0, 1.2, 0), "Bush")
	Build.ball(leaves, rng:NextNumber(3, 4.5), base + Vector3.new(2.2, 1, 1), "Bush")
end

-- Scatters trees, bushes, rocks and flowers outside the given zones.
function Nature.scatter(parent: Instance, zones: { Zone }, rng: Random)
	local function spot(minDistance: number, maxDistance: number): Vector3?
		for _ = 1, 20 do
			local angle = rng:NextNumber(0, 2 * math.pi)
			local distance = rng:NextNumber(minDistance, maxDistance)
			local x, z = math.cos(angle) * distance, math.sin(angle) * distance
			if not blocked(x, z, zones) then
				return Vector3.new(x, 0, z)
			end
		end
		return nil
	end

	for i = 1, 40 do
		local base = spot(150, 390)
		if base then
			local scale = rng:NextNumber(0.9, 1.6)
			if i % 3 == 0 then
				pineTree(parent, base, scale)
			else
				roundTree(parent, base, scale, rng)
			end
		end
	end

	for _ = 1, 30 do
		local base = spot(110, 360)
		if base then
			bush(parent, base, rng)
		end
	end

	local stone = Build.style(parent, Color3.fromRGB(140, 140, 135), Enum.Material.Slate)
	for _ = 1, 14 do
		local base = spot(120, 380)
		if base then
			local size = rng:NextNumber(3, 8)
			Build.ball(stone, size, base + Vector3.new(0, size * 0.15, 0), "Rock")
		end
	end

	for _ = 1, 22 do
		local base = spot(100, 330)
		if base then
			local style = Build.style(
				parent,
				FLOWERS[rng:NextInteger(1, #FLOWERS)],
				Enum.Material.SmoothPlastic,
				false
			)
			for _ = 1, 5 do
				local offset = Vector3.new(rng:NextNumber(-3, 3), 0.5, rng:NextNumber(-3, 3))
				Build.ball(style, rng:NextNumber(0.9, 1.4), base + offset, "Flower")
			end
		end
	end
end

return Nature
