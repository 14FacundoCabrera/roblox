--!strict
-- The giant orange tabby, asleep on its back. Built from primitives; to use
-- a real model instead, put a Model named "Cat" in Workspace with a part
-- named "Belly" in it, and WorldSystem skips this.
--
-- Layout: body centred on the origin, head towards +X, tail curling
-- towards -Z, the pet steps climbing up from +Z.

local Build = require(script.Parent.Build)

local ORANGE = Color3.fromRGB(240, 160, 80)
local STRIPE = Color3.fromRGB(196, 108, 48)
local CREAM = Color3.fromRGB(255, 238, 218)
local TUFT = Color3.fromRGB(244, 222, 196)
local PINK = Color3.fromRGB(255, 150, 168)
local DARK = Color3.fromRGB(50, 38, 42)
local WHITE = Color3.fromRGB(255, 255, 255)
local WOOD = Color3.fromRGB(176, 124, 78)
local WOOD_DARK = Color3.fromRGB(140, 94, 58)

local Cat = {}

-- Body: a big ball, mostly buried, so a low dome shows.
Cat.BODY_RADIUS = 80
Cat.BODY_CENTER = Vector3.new(0, -32, 0)
-- Cream belly patch: a smaller ball raised just enough that a cap pokes out.
local BELLY_RADIUS = 75
local BELLY_RAISE = 6
-- Where the body meets the ground.
local GROUND_RADIUS = math.sqrt(Cat.BODY_RADIUS ^ 2 - Cat.BODY_CENTER.Y ^ 2)
local HEAD_RADIUS = 28

-- Top of the belly; players spawn here.
Cat.TOP = Cat.BODY_CENTER + Vector3.new(0, BELLY_RAISE + BELLY_RADIUS, 0)

-- The pet steps run along +Z from the ground up to the body.
local STEP_COUNT = 22
local STEP_RISE = 1.4
local STEP_RUN = 4.6
local STEP_WIDTH = 16
local STEPS_TOP_Z = 50
Cat.STEPS_BOTTOM = Vector3.new(0, 0, STEPS_TOP_Z + STEP_COUNT * STEP_RUN)

local function buildBody(cat: Model, rng: Random): BasePart
	local fur = Build.style(cat, ORANGE, Enum.Material.Fabric)
	Build.ball(fur, Cat.BODY_RADIUS * 2, Cat.BODY_CENTER, "Body")

	local cream = Build.style(cat, CREAM, Enum.Material.Fabric)
	local bellyCenter = Cat.BODY_CENTER + Vector3.new(0, BELLY_RAISE, 0)
	local belly = Build.ball(cream, BELLY_RADIUS * 2, bellyCenter, "Belly")

	-- Fluffy tufts on the belly: the fur you are grooming. Not collidable,
	-- so they don't trip anyone, but clickable for petting.
	local tufts = Build.style(cat, TUFT, Enum.Material.Fabric, false)
	for _ = 1, 45 do
		local angle = math.rad(rng:NextNumber(0, 30))
		local heading = rng:NextNumber(0, 2 * math.pi)
		local up = Vector3.new(
			math.sin(angle) * math.cos(heading),
			math.cos(angle),
			math.sin(angle) * math.sin(heading)
		)
		local position = bellyCenter + up * (BELLY_RADIUS + 0.6)
		local look = up:Cross(Vector3.xAxis).Unit
		local cframe = CFrame.lookAt(position, position + look, up)
			* CFrame.Angles(0, rng:NextNumber(0, 2 * math.pi), 0)
		Build.wedge(tufts, Vector3.new(1.2, rng:NextNumber(1.6, 2.6), 1.6), cframe, "Tuft")
	end

	return belly
end

local function buildHead(cat: Model)
	local headCenter = Vector3.new(GROUND_RADIUS + HEAD_RADIUS - 14, HEAD_RADIUS - 2, 0)
	-- The face looks up and back towards the belly and the steps.
	local forward = Vector3.new(-0.3, 0.85, 0.43).Unit
	local face = CFrame.lookAt(headCenter, headCenter + forward, Vector3.xAxis)

	-- A point on (or `out` studs off) the face, from face-local x/y.
	local function facePoint(x: number, y: number, out: number): Vector3
		local z = math.sqrt(math.max(0, HEAD_RADIUS ^ 2 - x * x - y * y))
		return face:PointToWorldSpace(Vector3.new(x, y, -z).Unit * (HEAD_RADIUS + out))
	end
	local function faceFrame(x: number, y: number, out: number, roll: number): CFrame
		return CFrame.new(facePoint(x, y, out)) * face.Rotation * CFrame.Angles(0, 0, roll)
	end

	local fur = Build.style(cat, ORANGE, Enum.Material.Fabric)
	local cream = Build.style(cat, CREAM, Enum.Material.Fabric)
	local stripes = Build.style(cat, STRIPE, Enum.Material.Fabric, false)
	local pink = Build.style(cat, PINK, Enum.Material.Fabric, false)
	local dark = Build.style(cat, DARK, Enum.Material.SmoothPlastic, false)
	local whisker = Build.style(cat, WHITE, Enum.Material.SmoothPlastic, false)

	Build.ball(fur, HEAD_RADIUS * 2, headCenter, "Head")

	-- Muzzle, chin and nose.
	Build.ball(cream, 13, facePoint(-5.5, -8, -4), "Muzzle")
	Build.ball(cream, 13, facePoint(5.5, -8, -4), "Muzzle")
	Build.ball(cream, 12, facePoint(0, -13, -4.5), "Chin")
	Build.ball(pink, 5.5, facePoint(0, -4, 1.5), "Nose")

	-- Happy closed eyes, drawn as "^ ^".
	for _, x in { -10, 10 } do
		Build.block(dark, Vector3.new(5.5, 1.3, 1.3), faceFrame(x - 2.1, 5, 0.3, 0.5), "Eye")
		Build.block(dark, Vector3.new(5.5, 1.3, 1.3), faceFrame(x + 2.1, 5, 0.3, -0.5), "Eye")
	end

	-- Blush and whiskers.
	for _, side in { -1, 1 } do
		Build.ball(pink, 7, facePoint(side * 15, -5, -2.6), "Blush")
		for row = -1, 1 do
			local cframe = faceFrame(side * 19, -8 + row * 2.2, 1, side * row * 0.18)
			Build.block(whisker, Vector3.new(18, 0.35, 0.35), cframe, "Whisker")
		end
	end

	-- Tabby "M" on the forehead.
	Build.block(stripes, Vector3.new(2.2, 8, 1.2), faceFrame(-6, 15, 0, 0.25), "Stripe")
	Build.block(stripes, Vector3.new(2.2, 9, 1.2), faceFrame(0, 16.5, 0, 0), "Stripe")
	Build.block(stripes, Vector3.new(2.2, 8, 1.2), faceFrame(6, 15, 0, -0.25), "Stripe")

	-- Ears: a wedge seen side-on looks like a triangle. The second ear is
	-- mirrored by flipping its X axis.
	for _, side in { -1, 1 } do
		local base = (face.UpVector * math.cos(0.6) + face.RightVector * side * math.sin(0.6)).Unit
		local earUp = (face.UpVector * math.cos(0.35) + face.RightVector * side * math.sin(0.35)).Unit
		local facing = if side > 0 then face.LookVector else -face.LookVector
		local ear = CFrame.fromMatrix(headCenter + base * (HEAD_RADIUS + 2), facing, earUp)
		Build.wedge(fur, Vector3.new(3, 16, 14), ear, "Ear")
		Build.wedge(pink, Vector3.new(1.2, 10, 8), ear * CFrame.new(1.2, -2, 1.5), "InnerEar")
	end

	-- Sleepy "z Z z" over the head.
	local anchor = Build.ball(
		Build.style(cat, ORANGE, Enum.Material.Fabric, false),
		1,
		headCenter,
		"ZzzAnchor"
	)
	anchor.Transparency = 1
	anchor.CanQuery = false
	Build.label(anchor, "z Z z", HEAD_RADIUS + 14, 250)
end

local function buildLegs(cat: Model)
	local fur = Build.style(cat, ORANGE, Enum.Material.Fabric)
	local sock = Build.style(cat, CREAM, Enum.Material.Fabric)
	local beans = Build.style(cat, PINK, Enum.Material.Fabric, false)

	-- Paws up in the air, as cats sleeping belly-up do.
	for _, direction in
		{
			Vector3.new(0.45, 0.62, 0.64),
			Vector3.new(0.45, 0.62, -0.64),
			Vector3.new(-0.5, 0.6, 0.62),
			Vector3.new(-0.5, 0.6, -0.62),
		}
	do
		local d = direction.Unit
		local out = (d + Vector3.yAxis * 0.6).Unit
		local hip = Cat.BODY_CENTER + d * (Cat.BODY_RADIUS - 4)
		local paw = hip + out * 18
		Build.rod(fur, hip, paw, 13)
		Build.ball(sock, 17, paw, "Paw")

		-- Toe beans on the pad facing the sky.
		local across = out:Cross(Vector3.xAxis).Unit
		local along = out:Cross(across).Unit
		Build.ball(beans, 7, paw + out * 7, "Bean")
		for t = -1, 1 do
			local toe = (out + across * t * 0.4 + along * 0.45).Unit
			Build.ball(beans, 3.2, paw + toe * 8.2, "Bean")
		end
	end
end

local function buildTail(cat: Model)
	local fur = Build.style(cat, ORANGE, Enum.Material.Fabric)
	local stripes = Build.style(cat, STRIPE, Enum.Material.Fabric)
	local tip = Build.style(cat, CREAM, Enum.Material.Fabric)
	local segments = 16
	for i = 0, segments - 1 do
		local t = i / (segments - 1)
		local angle = t * math.pi * 0.8
		local diameter = 18 - 8 * t
		local position = Vector3.new(
			-(GROUND_RADIUS - 4) - 42 * math.sin(angle),
			diameter / 2 + 12 * t * t,
			-42 * (1 - math.cos(angle))
		)
		local style = if i >= segments - 2 then tip elseif i % 3 == 2 then stripes else fur
		Build.ball(style, diameter, position, "Tail")
	end
end

-- Wooden pet steps, from the ground up onto the belly (the dome is too
-- steep to climb anywhere else).
local function buildSteps(parent: Instance)
	local steps = Build.model("PetSteps", parent)
	local light = Build.style(steps, WOOD, Enum.Material.WoodPlanks)
	local darker = Build.style(steps, WOOD_DARK, Enum.Material.WoodPlanks)
	for i = 1, STEP_COUNT do
		local height = i * STEP_RISE
		local z = STEPS_TOP_Z + (STEP_COUNT - i) * STEP_RUN
		local style = if i % 2 == 0 then light else darker
		Build.block(
			style,
			Vector3.new(STEP_WIDTH, height, STEP_RUN),
			CFrame.new(0, height / 2, z),
			"Step"
		)
	end

	local rail = Build.style(steps, WOOD_DARK, Enum.Material.Wood)
	local bottomZ = STEPS_TOP_Z + (STEP_COUNT - 1) * STEP_RUN
	for _, x in { -STEP_WIDTH / 2, STEP_WIDTH / 2 } do
		for i = 1, STEP_COUNT, 3 do
			local z = STEPS_TOP_Z + (STEP_COUNT - i) * STEP_RUN
			Build.post(rail, 4, 0.8, Vector3.new(x, i * STEP_RISE, z))
		end
		local low = Vector3.new(x, STEP_RISE + 4, bottomZ)
		local high = Vector3.new(x, STEP_COUNT * STEP_RISE + 4, STEPS_TOP_Z)
		Build.rod(rail, low, high, 0.7)
	end

	local sign = Build.block(
		light,
		Vector3.new(1, 6, 1),
		CFrame.new(STEP_WIDTH / 2 + 3, 3, bottomZ + 6),
		"Sign"
	)
	Build.label(sign, "⬆ Climb up to pet the cat", 5, 160)
end

-- Builds the cat and its steps. Returns the cat model and its belly part.
function Cat.build(parent: Instance): (Model, BasePart)
	local cat = Instance.new("Model")
	cat.Name = "Cat"
	local rng = Random.new(7) -- fixed seed: same cat on every server

	local belly = buildBody(cat, rng)
	buildHead(cat)
	buildLegs(cat)
	buildTail(cat)

	local spawn = Instance.new("SpawnLocation")
	spawn.Name = "BellySpawn"
	spawn.Size = Vector3.new(10, 1, 10)
	spawn.Position = Cat.TOP + Vector3.new(0, 1, 0)
	spawn.Transparency = 1
	spawn.CanCollide = false
	spawn.CanQuery = false
	spawn.Neutral = true
	spawn.Anchored = true
	spawn.Duration = 0
	spawn.Parent = cat

	cat.PrimaryPart = belly
	cat.Parent = parent
	buildSteps(parent)
	return cat, belly
end

return Cat
