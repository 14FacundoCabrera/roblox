--!strict
-- The Fluff Market: the only place to sell the pouch. A wooden stall with
-- a striped awning, a shopkeeper cat, and a ProximityPrompt on the counter.
-- Clients find "GuideTarget" (an Attachment) to draw the way here.

local Build = require(script.Parent.Build)

local WOOD = Color3.fromRGB(181, 128, 80)
local WOOD_DARK = Color3.fromRGB(128, 86, 52)
local RED = Color3.fromRGB(226, 72, 72)
local WHITE = Color3.fromRGB(250, 246, 238)
local GREY = Color3.fromRGB(150, 150, 160)

local Market = {}

-- Builds the stall at `position`, its front facing `facing`. Returns the
-- model and the prompt that sells the pouch.
function Market.build(
	parent: Instance,
	position: Vector3,
	facing: Vector3
): (Model, ProximityPrompt)
	local market = Build.model("Market", parent)
	local frame = CFrame.lookAt(position, Vector3.new(facing.X, position.Y, facing.Z))
	local function at(x: number, y: number, z: number): CFrame
		return frame * CFrame.new(x, y, z)
	end

	local wood = Build.style(market, WOOD, Enum.Material.WoodPlanks)
	local dark = Build.style(market, WOOD_DARK, Enum.Material.Wood)

	-- Deck, back wall, corner posts. Front is local -Z.
	Build.block(wood, Vector3.new(26, 1, 18), at(0, 0.5, 0), "Deck")
	Build.block(dark, Vector3.new(26, 14, 1), at(0, 8, 8.5), "BackWall")
	for _, x in { -12.5, 12.5 } do
		for _, z in { -8.5, 8.5 } do
			Build.block(dark, Vector3.new(1, 15, 1), at(x, 8, z), "Post")
		end
	end

	-- Counter.
	Build.block(dark, Vector3.new(20, 4, 3), at(0, 3, -5), "Counter")
	local counterTop = Build.block(wood, Vector3.new(21, 0.6, 3.6), at(0, 5.3, -5), "CounterTop")

	-- Striped awning, tilted down towards the front, with a scalloped edge.
	local red = Build.style(market, RED, Enum.Material.Fabric)
	local white = Build.style(market, WHITE, Enum.Material.Fabric)
	local stripes = 9
	local stripeWidth = 28 / stripes
	for i = 0, stripes - 1 do
		local x = -14 + stripeWidth * (i + 0.5)
		local style = if i % 2 == 0 then red else white
		Build.block(
			style,
			Vector3.new(stripeWidth, 0.6, 19),
			at(x, 16, 0) * CFrame.Angles(math.rad(-12), 0, 0)
		)
		Build.ball(style, stripeWidth, at(x, 13.6, -9.4).Position, "Scallop")
	end

	-- Sign over the awning.
	local sign = Build.block(wood, Vector3.new(18, 4, 0.6), at(0, 20.5, 8.2), "Sign")
	local gui = Instance.new("SurfaceGui")
	gui.Face = Enum.NormalId.Front
	gui.LightInfluence = 0
	gui.PixelsPerStud = 40
	local text = Instance.new("TextLabel")
	text.Size = UDim2.fromScale(1, 1)
	text.BackgroundTransparency = 1
	text.Font = Enum.Font.FredokaOne
	text.TextScaled = true
	text.TextColor3 = WHITE
	text.TextStrokeTransparency = 0.3
	text.Text = "FLUFF MARKET"
	text.Parent = gui
	gui.Parent = sign
	Build.label(sign, "💰 Sell here", 6, 600)

	-- Goods on the counter: jars of fluff.
	local glass = Build.style(market, Color3.fromRGB(210, 235, 245), Enum.Material.Glass, false)
	local fluff = Build.style(market, Color3.fromRGB(255, 230, 205), Enum.Material.Fabric, false)
	for _, x in { -7, -4.5, 6 } do
		local jar = Build.post(glass, 2.4, 1.8, at(x, 5.6, -5).Position)
		jar.Transparency = 0.4
		Build.ball(fluff, 1.4, at(x, 6.5, -5).Position)
	end
	local burdock = Build.style(market, Color3.fromRGB(110, 150, 60), Enum.Material.Grass, false)
	Build.ball(burdock, 1.6, at(3.5, 6.4, -5).Position, "Burdock")

	-- A weighing scale.
	local metal = Build.style(market, GREY, Enum.Material.Metal, false)
	Build.post(metal, 1.6, 0.4, at(9, 5.6, -5).Position)
	Build.block(metal, Vector3.new(2.4, 0.2, 2.4), at(9, 7.3, -5), "ScalePan")

	-- Shopkeeper cat behind the counter.
	local keeper = Build.style(market, Color3.fromRGB(120, 120, 130), Enum.Material.Fabric)
	Build.ball(keeper, 5, at(0, 3.5, 1).Position, "KeeperBody")
	Build.ball(keeper, 4.2, at(0, 7.2, 0.5).Position, "KeeperHead")
	for _, x in { -1.2, 1.2 } do
		Build.wedge(
			keeper,
			Vector3.new(0.5, 1.6, 1.4),
			at(x, 9.4, 0.6) * CFrame.Angles(0, math.pi / 2, 0),
			"KeeperEar"
		)
	end
	Build.label(Build.ball(keeper, 0.5, at(0, 9, 0.5).Position), "Mr. Whiskers", 2.5, 60)

	-- Selling happens at the counter.
	local promptPoint = Instance.new("Attachment")
	promptPoint.Name = "SellPoint"
	promptPoint.Position = Vector3.new(0, 0.5, -2)
	promptPoint.Parent = counterTop
	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = "Sell pouch"
	prompt.ObjectText = "Fluff Market"
	prompt.HoldDuration = 0.3
	prompt.MaxActivationDistance = 14
	prompt.RequiresLineOfSight = false
	prompt.Parent = promptPoint

	local guide = Instance.new("Attachment")
	guide.Name = "GuideTarget"
	guide.Position = Vector3.new(0, 3, -12)
	guide.Parent = counterTop

	return market, prompt
end

return Market
