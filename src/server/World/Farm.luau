--!strict
-- Decorative farm: red barn, silo, fenced crop field, hay, a scarecrow and
-- some chickens. Pure scenery; nothing here is interactive yet.

local Build = require(script.Parent.Build)

local BARN_RED = Color3.fromRGB(168, 44, 38)
local ROOF = Color3.fromRGB(92, 70, 64)
local TRIM = Color3.fromRGB(245, 240, 230)
local WOOD = Color3.fromRGB(150, 105, 65)
local SOIL = Color3.fromRGB(110, 76, 50)
local HAY = Color3.fromRGB(232, 196, 96)
local LEAF = Color3.fromRGB(80, 160, 70)
local CARROT = Color3.fromRGB(240, 130, 40)
local PUMPKIN = Color3.fromRGB(235, 140, 35)
local WHEAT = Color3.fromRGB(226, 190, 90)
local METAL = Color3.fromRGB(190, 195, 205)

local Farm = {}

local function buildBarn(farm: Model, frame: CFrame)
	local function at(x: number, y: number, z: number): CFrame
		return frame * CFrame.new(x, y, z)
	end
	local red = Build.style(farm, BARN_RED, Enum.Material.WoodPlanks)
	local roof = Build.style(farm, ROOF, Enum.Material.Slate)
	local trim = Build.style(farm, TRIM, Enum.Material.SmoothPlastic)
	local door = Build.style(farm, Color3.fromRGB(120, 32, 30), Enum.Material.WoodPlanks)

	local width, height, depth = 36, 20, 44
	Build.block(red, Vector3.new(width, height, depth), at(0, height / 2, 0), "Barn")

	-- Gable: stepped fill under two roof slabs.
	for k = 0, 4 do
		local w = width * (1 - (k + 0.5) / 5)
		Build.block(
			red,
			Vector3.new(w, 2.1, depth - 0.4),
			at(0, height + 1.05 + k * 2.1, 0),
			"Gable"
		)
	end
	local slope = math.rad(30)
	local slabLength = (width / 2 + 2) / math.cos(slope)
	for _, side in { -1, 1 } do
		local cframe = at(side * width / 4, height + math.tan(slope) * width / 4 + 0.6, 0)
			* CFrame.Angles(0, 0, -side * slope)
		Build.block(roof, Vector3.new(slabLength, 1.2, depth + 3), cframe, "Roof")
	end

	-- Front (local -Z): big door with a white X, hayloft window, corner trim.
	local front = -depth / 2
	Build.block(door, Vector3.new(14, 14, 0.4), at(0, 7, front - 0.2), "Door")
	for _, angle in { math.rad(45), math.rad(-45) } do
		Build.block(
			trim,
			Vector3.new(19.2, 0.8, 0.3),
			at(0, 7, front - 0.5) * CFrame.Angles(0, 0, angle)
		)
	end
	Build.block(trim, Vector3.new(15.6, 0.8, 0.3), at(0, 14.2, front - 0.5))
	for _, x in { -7.4, 7.4 } do
		Build.block(trim, Vector3.new(0.8, 14, 0.3), at(x, 7, front - 0.5))
	end
	Build.block(
		Build.style(farm, Color3.fromRGB(40, 30, 30)),
		Vector3.new(6, 6, 0.4),
		at(0, 25, front - 0.2),
		"Hayloft"
	)
	for _, x in { -width / 2, width / 2 } do
		for _, z in { -depth / 2, depth / 2 } do
			Build.block(trim, Vector3.new(1, height, 1), at(x, height / 2, z))
		end
	end
end

local function buildSilo(farm: Model, base: Vector3)
	local metal = Build.style(farm, METAL, Enum.Material.Metal)
	local band = Build.style(farm, Color3.fromRGB(150, 155, 165), Enum.Material.Metal, false)
	Build.post(metal, 34, 14, base, "Silo")
	for y = 6, 30, 8 do
		Build.post(band, 0.6, 14.4, base + Vector3.new(0, y, 0))
	end
	Build.ball(metal, 14, base + Vector3.new(0, 34, 0), "SiloDome")
end

local function crop(farm: Model, kind: number, position: Vector3, rng: Random)
	local leaf = Build.style(farm, LEAF, Enum.Material.Grass, false)
	if kind == 0 then -- carrots: orange top and leaves
		Build.ball(
			Build.style(farm, CARROT, Enum.Material.SmoothPlastic, false),
			1.4,
			position + Vector3.new(0, 0.5, 0)
		)
		for i = 0, 2 do
			local cframe = CFrame.new(position + Vector3.new(0, 1.8, 0))
				* CFrame.Angles(0, i * 2.1, 0.3)
			Build.block(leaf, Vector3.new(0.3, 2.2, 0.6), cframe)
		end
	elseif kind == 1 then -- cabbages
		Build.ball(leaf, rng:NextNumber(2.4, 3.2), position + Vector3.new(0, 1, 0))
	elseif kind == 2 then -- pumpkins
		local size = rng:NextNumber(2.6, 3.6)
		Build.ball(
			Build.style(farm, PUMPKIN, Enum.Material.SmoothPlastic, false),
			size,
			position + Vector3.new(0, size * 0.4, 0)
		)
		Build.post(leaf, 0.8, 0.4, position + Vector3.new(0, size * 0.8, 0))
	else -- wheat
		local wheat = Build.style(farm, WHEAT, Enum.Material.Grass, false)
		for i = 0, 3 do
			local offset = Vector3.new(math.cos(i * 1.6) * 0.6, 0, math.sin(i * 1.6) * 0.6)
			Build.post(wheat, rng:NextNumber(2.5, 3.5), 0.35, position + offset)
		end
	end
end

local function buildField(farm: Model, center: Vector3, rng: Random)
	local soil = Build.style(farm, SOIL, Enum.Material.Ground)
	local rows, length = 6, 60
	for row = 0, rows - 1 do
		local z = center.Z - 24 + row * 9.6
		Build.block(soil, Vector3.new(length + 4, 0.6, 5), CFrame.new(center.X, 0.3, z), "Soil")
		for x = -length / 2, length / 2, 5 do
			crop(farm, row % 4, Vector3.new(center.X + x, 0.6, z), rng)
		end
	end

	-- Fence with a gap facing the path (local -X side).
	local fence = Build.style(farm, WOOD, Enum.Material.Wood)
	local halfX, halfZ = 38, 34
	local corners = {
		Vector3.new(center.X - halfX, 0, center.Z - halfZ),
		Vector3.new(center.X + halfX, 0, center.Z - halfZ),
		Vector3.new(center.X + halfX, 0, center.Z + halfZ),
		Vector3.new(center.X - halfX, 0, center.Z + halfZ),
	}
	for i, a in corners do
		local b = corners[i % 4 + 1]
		local posts = math.floor((b - a).Magnitude / 8)
		for p = 0, posts - 1 do
			local from = a:Lerp(b, p / posts)
			local to = a:Lerp(b, (p + 1) / posts)
			local isGate = i == 4 and (p == math.floor(posts / 2) or p == math.floor(posts / 2) - 1)
			Build.block(
				fence,
				Vector3.new(0.8, 4, 0.8),
				CFrame.new(from + Vector3.new(0, 2, 0)),
				"FencePost"
			)
			if not isGate then
				for _, y in { 1.4, 3.1 } do
					Build.rod(
						fence,
						from + Vector3.new(0, y, 0),
						to + Vector3.new(0, y, 0),
						0.35,
						true
					)
				end
			end
		end
	end

	-- Scarecrow in the middle.
	local post = Build.style(farm, WOOD, Enum.Material.Wood)
	local shirt = Build.style(farm, Color3.fromRGB(70, 110, 180), Enum.Material.Fabric)
	local hay = Build.style(farm, HAY, Enum.Material.Grass)
	local spot = center + Vector3.new(0, 0, 4.8)
	Build.post(post, 9, 0.7, spot)
	Build.block(
		shirt,
		Vector3.new(2.4, 3, 1.4),
		CFrame.new(spot + Vector3.new(0, 6, 0)),
		"Scarecrow"
	)
	Build.rod(post, spot + Vector3.new(-4, 6.8, 0), spot + Vector3.new(4, 6.8, 0), 0.5)
	Build.ball(hay, 2.2, spot + Vector3.new(0, 8.8, 0), "ScarecrowHead")
	Build.post(
		Build.style(farm, Color3.fromRGB(90, 60, 40), Enum.Material.Fabric),
		0.3,
		4,
		spot + Vector3.new(0, 9.6, 0)
	)
	Build.post(
		Build.style(farm, Color3.fromRGB(90, 60, 40), Enum.Material.Fabric),
		1.4,
		2.2,
		spot + Vector3.new(0, 9.8, 0)
	)
end

local function buildHay(farm: Model, origin: Vector3)
	local hay = Build.style(farm, HAY, Enum.Material.Grass)
	for i, offset in { Vector3.new(0, 0, 0), Vector3.new(6.5, 0, 0), Vector3.new(3.2, 5, 0) } do
		local position = origin + offset + Vector3.new(0, 2.5, 0)
		Build.cylinder(
			hay,
			6,
			5,
			CFrame.new(position) * CFrame.Angles(0, math.rad(90 + i * 4), 0),
			"HayBale"
		)
	end
	Build.ball(hay, 12, origin + Vector3.new(-12, 2, 6), "Haystack")
end

local function buildChickens(farm: Model, origin: Vector3, rng: Random)
	local white = Build.style(farm, Color3.fromRGB(250, 250, 245), Enum.Material.Fabric, false)
	local beak = Build.style(farm, Color3.fromRGB(245, 170, 40), Enum.Material.SmoothPlastic, false)
	local comb = Build.style(farm, Color3.fromRGB(220, 50, 50), Enum.Material.SmoothPlastic, false)
	for _ = 1, 5 do
		local position = origin + Vector3.new(rng:NextNumber(-10, 10), 0, rng:NextNumber(-6, 6))
		local frame = CFrame.new(position) * CFrame.Angles(0, rng:NextNumber(0, 2 * math.pi), 0)
		Build.ball(white, 1.8, (frame * CFrame.new(0, 1.1, 0)).Position, "Chicken")
		Build.ball(white, 1.1, (frame * CFrame.new(0, 2.1, -0.7)).Position)
		Build.block(beak, Vector3.new(0.3, 0.3, 0.5), frame * CFrame.new(0, 2.05, -1.3))
		Build.block(comb, Vector3.new(0.2, 0.5, 0.6), frame * CFrame.new(0, 2.7, -0.7))
	end
end

-- Builds the farm around `origin` (the barn's front faces +Z).
function Farm.build(parent: Instance, origin: Vector3): Model
	local farm = Build.model("Farm", parent)
	local rng = Random.new(11)
	local barnFrame = CFrame.lookAt(origin, origin + Vector3.new(0, 0, 1))
	buildBarn(farm, barnFrame)
	buildSilo(farm, origin + Vector3.new(-28, 0, 4))
	buildHay(farm, origin + Vector3.new(20, 0, 30))
	buildChickens(farm, origin + Vector3.new(-6, 0, 38), rng)
	buildField(farm, origin + Vector3.new(80, 0, 10), rng)
	return farm
end

return Farm
