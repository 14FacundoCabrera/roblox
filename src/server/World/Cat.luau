--!strict
-- The giant calico (orange, black and a little white), asleep on its back.
-- Built from primitives; to use a real model instead, put a Model named
-- "Cat" in Workspace with a part named "Belly" in it, and WorldSystem skips
-- this.
--
-- Layout: body centred on the origin, head towards +X, tail curling
-- towards -Z, the pet steps climbing up from +Z.
--
-- Fur patches are balls that poke a little out of the body (or head), so
-- each one shows as a round spot of colour. See `spot` below.

local Build = require(script.Parent.Build)

local ORANGE = Color3.fromRGB(230, 135, 50)
local BLACK = Color3.fromRGB(38, 33, 36)
local WHITE = Color3.fromRGB(250, 247, 242)
local PINK = Color3.fromRGB(255, 150, 168)
local AMBER = Color3.fromRGB(255, 196, 120)
local DARK = Color3.fromRGB(40, 30, 30)
local WOOD = Color3.fromRGB(176, 124, 78)
local WOOD_DARK = Color3.fromRGB(140, 94, 58)

type Patch = {
	direction: Vector3,
	-- half-width of the spot, in degrees as seen from the body's centre
	angle: number,
	-- studs it pokes out; the highest patch wins where two overlap
	lift: number,
	color: Color3,
	name: string,
}

-- Body patches. The white one is the "Belly" part helpers sit around.
-- Tuned to show about half orange, half black and ~6% white.
local BODY_PATCHES: { Patch } = {
	{
		direction = Vector3.new(-0.55, 0.75, 0.35),
		angle = 26,
		lift = 0.6,
		color = BLACK,
		name = "Patch",
	},
	{
		direction = Vector3.new(0.35, 0.7, -0.6),
		angle = 27,
		lift = 0.6,
		color = BLACK,
		name = "Patch",
	},
	{
		direction = Vector3.new(-0.3, 0.45, -0.85),
		angle = 24,
		lift = 0.6,
		color = BLACK,
		name = "Patch",
	},
	{
		direction = Vector3.new(0.7, 0.5, 0.5),
		angle = 22,
		lift = 0.6,
		color = BLACK,
		name = "Patch",
	},
	{
		direction = Vector3.new(-0.9, 0.4, -0.15),
		angle = 20,
		lift = 0.6,
		color = BLACK,
		name = "Patch",
	},
	{
		direction = Vector3.new(0.05, 0.9, -0.4),
		angle = 12,
		lift = 0.8,
		color = BLACK,
		name = "Patch",
	},
	{
		direction = Vector3.new(-0.45, 0.85, 0.25),
		angle = 9,
		lift = 1,
		color = ORANGE,
		name = "Patch",
	},
	{
		direction = Vector3.new(0.4, 0.75, -0.5),
		angle = 8,
		lift = 1,
		color = ORANGE,
		name = "Patch",
	},
	{
		direction = Vector3.new(-0.35, 0.55, -0.75),
		angle = 10,
		lift = 1,
		color = ORANGE,
		name = "Patch",
	},
	{ direction = Vector3.new(0.2, 1, 0.1), angle = 15, lift = 1.3, color = WHITE, name = "Belly" },
}

local Cat = {}

-- Body: a big orange ball, mostly buried, so a low dome shows.
Cat.BODY_RADIUS = 80
Cat.BODY_CENTER = Vector3.new(0, -32, 0)
-- Where the body meets the ground.
local GROUND_RADIUS = math.sqrt(Cat.BODY_RADIUS ^ 2 - Cat.BODY_CENTER.Y ^ 2)
local HEAD_RADIUS = 28

-- Top of the dome; players spawn here.
Cat.TOP = Cat.BODY_CENTER + Vector3.new(0, Cat.BODY_RADIUS + 1.3, 0)

-- The pet steps run along +Z from the ground up to the body.
local STEP_COUNT = 22
local STEP_RISE = 1.4
local STEP_RUN = 4.6
local STEP_WIDTH = 16
local STEPS_TOP_Z = 50
Cat.STEPS_BOTTOM = Vector3.new(0, 0, STEPS_TOP_Z + STEP_COUNT * STEP_RUN)

-- Radius of a ball that, centred along `direction` and poking `lift` studs
-- out of a sphere of `radius`, shows a spot `angle` radians wide.
local function spotRadius(radius: number, angle: number, lift: number): number
	local reach = radius + lift
	local c = math.cos(angle)
	return (radius ^ 2 + reach ^ 2 - 2 * radius * reach * c) / (2 * (reach - radius * c))
end

-- A round patch of fur on the sphere at `center` with `radius`.
local function spot(
	style: Build.Style,
	center: Vector3,
	radius: number,
	direction: Vector3,
	angle: number,
	lift: number,
	name: string
): Part
	local r = spotRadius(radius, angle, lift)
	return Build.ball(style, r * 2, center + direction.Unit * (radius + lift - r), name)
end

-- Distance from the body's centre to its outer surface along `direction`,
-- and the fur colour there.
local function bodySurface(direction: Vector3): (number, Color3)
	local distance, color, best = Cat.BODY_RADIUS, ORANGE, -1
	for _, patch in BODY_PATCHES do
		local axis = patch.direction.Unit
		local angle = math.rad(patch.angle)
		if direction:Dot(axis) >= math.cos(angle) and patch.lift > best then
			local r = spotRadius(Cat.BODY_RADIUS, angle, patch.lift)
			local offset = Cat.BODY_RADIUS + patch.lift - r
			-- Where the ray from the body's centre leaves the patch ball.
			local b = direction:Dot(axis) * offset
			distance = b + math.sqrt(math.max(0, b * b - offset * offset + r * r))
			color, best = patch.color, patch.lift
		end
	end
	return distance, color
end

local function buildBody(cat: Model, rng: Random): BasePart
	Build.ball(
		Build.style(cat, ORANGE, Enum.Material.Fabric),
		Cat.BODY_RADIUS * 2,
		Cat.BODY_CENTER,
		"Body"
	)

	local belly: BasePart? = nil
	for _, patch in BODY_PATCHES do
		local style = Build.style(cat, patch.color, Enum.Material.Fabric)
		local part = spot(
			style,
			Cat.BODY_CENTER,
			Cat.BODY_RADIUS,
			patch.direction,
			math.rad(patch.angle),
			patch.lift,
			patch.name
		)
		if patch.name == "Belly" then
			belly = part
		end
	end
	assert(belly, "BODY_PATCHES needs a patch named Belly")

	-- Fluffy tufts, coloured like the fur under them: the fur you groom.
	-- Not collidable, so they don't trip anyone, but clickable for petting.
	for _ = 1, 45 do
		local angle = math.rad(rng:NextNumber(0, 30))
		local heading = rng:NextNumber(0, 2 * math.pi)
		local up = Vector3.new(
			math.sin(angle) * math.cos(heading),
			math.cos(angle),
			math.sin(angle) * math.sin(heading)
		)
		local distance, color = bodySurface(up)
		local tuft = Build.style(cat, color:Lerp(WHITE, 0.12), Enum.Material.Fabric, false)
		local position = Cat.BODY_CENTER + up * (distance + 0.6)
		local look = up:Cross(Vector3.xAxis).Unit
		local cframe = CFrame.lookAt(position, position + look, up)
			* CFrame.Angles(0, rng:NextNumber(0, 2 * math.pi), 0)
		Build.wedge(tuft, Vector3.new(1.2, rng:NextNumber(1.6, 2.6), 1.6), cframe, "Tuft")
	end

	return belly
end

local function buildHead(cat: Model)
	local headCenter = Vector3.new(GROUND_RADIUS + HEAD_RADIUS - 14, HEAD_RADIUS - 2, 0)
	-- The face looks up and back towards the belly and the steps.
	local forward = Vector3.new(-0.3, 0.85, 0.43).Unit
	local face = CFrame.lookAt(headCenter, headCenter + forward, Vector3.xAxis)

	-- A point on (or `out` studs off) the face, from face-local x/y.
	-- Face-local +x is the cat's own right (its orange side).
	local function facePoint(x: number, y: number, out: number): Vector3
		local z = math.sqrt(math.max(0, HEAD_RADIUS ^ 2 - x * x - y * y))
		return face:PointToWorldSpace(Vector3.new(x, y, -z).Unit * (HEAD_RADIUS + out))
	end
	local function faceFrame(x: number, y: number, out: number, roll: number): CFrame
		return CFrame.new(facePoint(x, y, out)) * face.Rotation * CFrame.Angles(0, 0, roll)
	end

	local black = Build.style(cat, BLACK, Enum.Material.Fabric)
	local orange = Build.style(cat, ORANGE, Enum.Material.Fabric)
	local white = Build.style(cat, WHITE, Enum.Material.Fabric)
	local pink = Build.style(cat, PINK, Enum.Material.Fabric, false)
	local whisker = Build.style(cat, WHITE, Enum.Material.SmoothPlastic, false)

	-- Split face, as tortoiseshells have: black on one side, orange on the other.
	Build.ball(black, HEAD_RADIUS * 2, headCenter, "Head")
	local orangeSide = (face.RightVector * 0.75 + face.LookVector * 0.55 + face.UpVector * 0.35).Unit
	spot(orange, headCenter, HEAD_RADIUS, orangeSide, math.rad(58), 0.4, "HeadPatch")
	local backPatch = (-face.RightVector * 0.3 - face.LookVector * 0.6 + face.UpVector * 0.7).Unit
	spot(orange, headCenter, HEAD_RADIUS, backPatch, math.rad(25), 0.4, "HeadPatch")

	-- White muzzle and chin, pink nose.
	Build.ball(white, 13, facePoint(-5.5, -8, -4), "Muzzle")
	Build.ball(white, 13, facePoint(5.5, -8, -4), "Muzzle")
	Build.ball(white, 12, facePoint(0, -13, -4.5), "Chin")
	Build.ball(pink, 5.5, facePoint(0, -4, 1.5), "Nose")

	-- Happy closed eyes, drawn as "^ ^": dark on the orange side, light on
	-- the black side so both show.
	for _, x in { -10, 10 } do
		local lines =
			Build.style(cat, if x > 0 then DARK else AMBER, Enum.Material.SmoothPlastic, false)
		Build.block(lines, Vector3.new(5.5, 1.3, 1.3), faceFrame(x - 2.1, 5, 0.6, 0.5), "Eye")
		Build.block(lines, Vector3.new(5.5, 1.3, 1.3), faceFrame(x + 2.1, 5, 0.6, -0.5), "Eye")
	end

	-- Blush and whiskers.
	for _, side in { -1, 1 } do
		Build.ball(pink, 7, facePoint(side * 15, -5, -2.4), "Blush")
		for row = -1, 1 do
			local cframe = faceFrame(side * 19, -8 + row * 2.2, 1, side * row * 0.18)
			Build.block(whisker, Vector3.new(18, 0.35, 0.35), cframe, "Whisker")
		end
	end

	-- Ears: a wedge seen side-on looks like a triangle. The second ear is
	-- mirrored by flipping its X axis. Orange ear on the orange side.
	for _, side in { -1, 1 } do
		local base = (face.UpVector * math.cos(0.6) + face.RightVector * side * math.sin(0.6)).Unit
		local earUp = (face.UpVector * math.cos(0.35) + face.RightVector * side * math.sin(0.35)).Unit
		local facing = if side > 0 then face.LookVector else -face.LookVector
		local ear = CFrame.fromMatrix(headCenter + base * (HEAD_RADIUS + 2), facing, earUp)
		Build.wedge(if side > 0 then orange else black, Vector3.new(3, 16, 14), ear, "Ear")
		Build.wedge(pink, Vector3.new(1.2, 10, 8), ear * CFrame.new(1.2, -2, 1.5), "InnerEar")
	end

	-- Sleepy "z Z z" over the head.
	local anchor =
		Build.ball(Build.style(cat, BLACK, Enum.Material.Fabric, false), 1, headCenter, "ZzzAnchor")
	anchor.Transparency = 1
	anchor.CanQuery = false
	Build.label(anchor, "z Z z", HEAD_RADIUS + 14, 250)
end

local function buildLegs(cat: Model)
	local socks = Build.style(cat, WHITE, Enum.Material.Fabric)
	local beans = Build.style(cat, PINK, Enum.Material.Fabric, false)

	-- Paws up in the air, as cats sleeping belly-up do. Mixed leg colours,
	-- white socks.
	for _, leg in
		{
			{ direction = Vector3.new(0.45, 0.62, 0.64), color = ORANGE },
			{ direction = Vector3.new(0.45, 0.62, -0.64), color = BLACK },
			{ direction = Vector3.new(-0.5, 0.6, 0.62), color = BLACK },
			{ direction = Vector3.new(-0.5, 0.6, -0.62), color = ORANGE },
		}
	do
		local d = leg.direction.Unit
		local out = (d + Vector3.yAxis * 0.6).Unit
		local hip = Cat.BODY_CENTER + d * (Cat.BODY_RADIUS - 4)
		local paw = hip + out * 18
		Build.rod(Build.style(cat, leg.color, Enum.Material.Fabric), hip, paw, 13)
		Build.ball(socks, 17, paw, "Paw")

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
	local black = Build.style(cat, BLACK, Enum.Material.Fabric)
	local orange = Build.style(cat, ORANGE, Enum.Material.Fabric)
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
		-- Mostly black with orange bands.
		Build.ball(if i % 3 == 2 then orange else black, diameter, position, "Tail")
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
