--!strict
-- Builds the Roblox Tool for each grooming tool, out of plain parts, so it
-- shows in the hotbar and in the player's hand. The bare hand has no Tool.
-- Every Tool carries a "ToolId" attribute with its Config id.
--
-- The hand holds the Handle; the other parts are welded to it. To change
-- how a tool sits in the hand, adjust its `grip` below (Tool.Grip).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Types = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Types"))

type Shape = {
	-- the part the hand holds
	handle: { size: Vector3, color: Color3, material: Enum.Material },
	-- extra parts: { shape, size, offset from the handle, colour, material }
	parts: { { any } },
	grip: CFrame,
}

local YELLOW = Color3.fromRGB(250, 210, 60)
local PINK = Color3.fromRGB(230, 120, 160)
local BLUE = Color3.fromRGB(90, 160, 220)
local SILVER = Color3.fromRGB(200, 205, 215)
local RED = Color3.fromRGB(200, 60, 60)
local DARK = Color3.fromRGB(50, 50, 55)

local function teeth(count: number, spacing: number, size: Vector3, y: number): { { any } }
	local list: { { any } } = {}
	for i = 0, count - 1 do
		local z = (i - (count - 1) / 2) * spacing
		local tooth: { any } =
			{ Enum.PartType.Block, size, CFrame.new(0, y, z), PINK, Enum.Material.Plastic }
		table.insert(list, tooth)
	end
	return list
end

-- Extra parts per tool, around a handle at the origin.
local SHAPES: { [string]: Shape } = {
	rubber_glove = {
		handle = {
			size = Vector3.new(0.9, 1.1, 0.6),
			color = YELLOW,
			material = Enum.Material.Plastic,
		},
		parts = {
			-- four fingers and a thumb
			{
				Enum.PartType.Block,
				Vector3.new(0.18, 0.7, 0.18),
				CFrame.new(-0.3, 0.85, 0),
				YELLOW,
				Enum.Material.Plastic,
			},
			{
				Enum.PartType.Block,
				Vector3.new(0.18, 0.8, 0.18),
				CFrame.new(-0.1, 0.9, 0),
				YELLOW,
				Enum.Material.Plastic,
			},
			{
				Enum.PartType.Block,
				Vector3.new(0.18, 0.8, 0.18),
				CFrame.new(0.1, 0.9, 0),
				YELLOW,
				Enum.Material.Plastic,
			},
			{
				Enum.PartType.Block,
				Vector3.new(0.18, 0.7, 0.18),
				CFrame.new(0.3, 0.85, 0),
				YELLOW,
				Enum.Material.Plastic,
			},
			{
				Enum.PartType.Block,
				Vector3.new(0.18, 0.55, 0.18),
				CFrame.new(0.55, 0.2, 0) * CFrame.Angles(0, 0, math.rad(-40)),
				YELLOW,
				Enum.Material.Plastic,
			},
			-- cuff
			{
				Enum.PartType.Block,
				Vector3.new(1, 0.25, 0.7),
				CFrame.new(0, -0.65, 0),
				Color3.fromRGB(230, 180, 40),
				Enum.Material.Plastic,
			},
		},
		grip = CFrame.new(0, -0.2, 0),
	},
	fine_comb = {
		handle = {
			size = Vector3.new(0.15, 0.5, 2.2),
			color = PINK,
			material = Enum.Material.Plastic,
		},
		parts = teeth(9, 0.24, Vector3.new(0.12, 0.6, 0.1), -0.45),
		grip = CFrame.new(0, 0, 0.6),
	},
	slicker_brush = {
		handle = {
			size = Vector3.new(0.3, 0.3, 1.8),
			color = BLUE,
			material = Enum.Material.Plastic,
		},
		parts = {
			-- head and its wire bristles
			{
				Enum.PartType.Block,
				Vector3.new(1.3, 0.25, 1),
				CFrame.new(0, 0, -1.3),
				BLUE,
				Enum.Material.Plastic,
			},
			{
				Enum.PartType.Block,
				Vector3.new(1.2, 0.3, 0.9),
				CFrame.new(0, -0.27, -1.3),
				SILVER,
				Enum.Material.DiamondPlate,
			},
		},
		grip = CFrame.new(0, 0, 0.4),
	},
	vacuum = {
		handle = {
			size = Vector3.new(0.35, 0.35, 1.2),
			color = DARK,
			material = Enum.Material.Plastic,
		},
		parts = {
			-- body, tube and nozzle
			{
				Enum.PartType.Cylinder,
				Vector3.new(1.8, 1.4, 1.4),
				CFrame.new(0, 0.2, 1.4) * CFrame.Angles(0, math.rad(90), 0),
				RED,
				Enum.Material.Metal,
			},
			{
				Enum.PartType.Cylinder,
				Vector3.new(2.4, 0.4, 0.4),
				CFrame.new(0, -0.3, -1.6) * CFrame.Angles(0, math.rad(90), math.rad(20)),
				SILVER,
				Enum.Material.Metal,
			},
			{
				Enum.PartType.Block,
				Vector3.new(1.4, 0.3, 0.6),
				CFrame.new(0, -0.75, -2.8),
				DARK,
				Enum.Material.Plastic,
			},
		},
		grip = CFrame.new(0, 0, 0),
	},
}

local ToolModels = {}

local function newPart(
	shape: Enum.PartType,
	size: Vector3,
	color: Color3,
	material: Enum.Material
): Part
	local part = Instance.new("Part")
	part.Shape = shape
	part.Size = size
	part.Color = color
	part.Material = material
	part.CanCollide = false
	part.CanTouch = false
	part.CanQuery = false
	part.Massless = true
	part.Anchored = false
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	return part
end

-- A Tool for `def`, or nil for a tool with no model (the bare hand).
function ToolModels.build(def: Types.ToolDef): Tool?
	local shape = SHAPES[def.id]
	if not shape then
		return nil
	end
	local tool = Instance.new("Tool")
	tool.Name = def.displayName
	tool.ToolTip = `{def.icon} up to {def.pickCount} · reach {def.range}`
	tool.CanBeDropped = false
	tool.RequiresHandle = true
	tool.Grip = shape.grip
	tool:SetAttribute("ToolId", def.id)

	local handle =
		newPart(Enum.PartType.Block, shape.handle.size, shape.handle.color, shape.handle.material)
	handle.Name = "Handle"
	handle.CFrame = CFrame.identity
	handle.Parent = tool
	for _, spec in shape.parts do
		local part = newPart(
			spec[1] :: Enum.PartType,
			spec[2] :: Vector3,
			spec[4] :: Color3,
			spec[5] :: Enum.Material
		)
		part.CFrame = spec[3] :: CFrame
		local weld = Instance.new("WeldConstraint")
		weld.Part0 = handle
		weld.Part1 = part
		weld.Parent = part
		part.Parent = tool
	end
	return tool
end

return ToolModels
