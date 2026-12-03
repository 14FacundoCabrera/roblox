--!strict
-- Helpers for building anchored scenery out of primitive parts, so the
-- project needs no uploaded assets. Each helper takes a Style (where the
-- part goes and how it looks) plus its shape.

export type Style = {
	parent: Instance,
	color: Color3,
	material: Enum.Material,
	-- false for small decoration players shouldn't trip on
	collide: boolean,
}

local Build = {}

function Build.style(
	parent: Instance,
	color: Color3,
	material: Enum.Material?,
	collide: boolean?
): Style
	return {
		parent = parent,
		color = color,
		material = material or Enum.Material.SmoothPlastic,
		collide = collide ~= false,
	}
end

local function finish(part: BasePart, style: Style, name: string?)
	part.Anchored = true
	part.Color = style.color
	part.Material = style.material
	part.CanCollide = style.collide
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	if name then
		part.Name = name
	end
	part.Parent = style.parent
end

function Build.block(style: Style, size: Vector3, cframe: CFrame, name: string?): Part
	local part = Instance.new("Part")
	part.Size = size
	part.CFrame = cframe
	finish(part, style, name)
	return part
end

function Build.ball(style: Style, diameter: number, position: Vector3, name: string?): Part
	local part = Instance.new("Part")
	part.Shape = Enum.PartType.Ball
	part.Size = Vector3.one * diameter
	part.Position = position
	finish(part, style, name)
	return part
end

-- A cylinder whose axis runs along the CFrame's X axis.
function Build.cylinder(
	style: Style,
	length: number,
	diameter: number,
	cframe: CFrame,
	name: string?
): Part
	local part = Instance.new("Part")
	part.Shape = Enum.PartType.Cylinder
	part.Size = Vector3.new(length, diameter, diameter)
	part.CFrame = cframe
	finish(part, style, name)
	return part
end

-- An upright cylinder standing on `base`.
function Build.post(
	style: Style,
	height: number,
	diameter: number,
	base: Vector3,
	name: string?
): Part
	local cframe = CFrame.new(base + Vector3.new(0, height / 2, 0))
		* CFrame.Angles(0, 0, math.pi / 2)
	return Build.cylinder(style, height, diameter, cframe, name)
end

-- A cylinder (or square beam) from point a to point b.
function Build.rod(style: Style, a: Vector3, b: Vector3, diameter: number, square: boolean?): Part
	local direction = b - a
	local up = if math.abs(direction.Unit.Y) > 0.99 then Vector3.xAxis else Vector3.yAxis
	-- lookAt points -Z at b; the extra turn lines the part's X axis up with it.
	local cframe = CFrame.lookAt((a + b) / 2, b, up) * CFrame.Angles(0, math.pi / 2, 0)
	if square then
		return Build.block(style, Vector3.new(direction.Magnitude, diameter, diameter), cframe)
	end
	return Build.cylinder(style, direction.Magnitude, diameter, cframe)
end

function Build.wedge(style: Style, size: Vector3, cframe: CFrame, name: string?): WedgePart
	local part = Instance.new("WedgePart")
	part.Size = size
	part.CFrame = cframe
	finish(part, style, name)
	return part
end

function Build.model(name: string, parent: Instance): Model
	local model = Instance.new("Model")
	model.Name = name
	model.Parent = parent
	return model
end

-- A floating text label, e.g. a sign over a building.
function Build.label(
	adornee: BasePart,
	text: string,
	offset: number,
	maxDistance: number
): BillboardGui
	local gui = Instance.new("BillboardGui")
	gui.Size = UDim2.fromOffset(260, 56)
	gui.StudsOffsetWorldSpace = Vector3.new(0, offset, 0)
	gui.MaxDistance = maxDistance
	gui.LightInfluence = 0
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.FredokaOne
	label.TextScaled = true
	label.TextColor3 = Color3.new(1, 1, 1)
	label.TextStrokeTransparency = 0.2
	label.Text = text
	label.Parent = gui
	gui.Parent = adornee
	return gui
end

return Build
