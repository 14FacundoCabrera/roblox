--!strict
-- Small helpers for code-built UI, shared by the game and lobby clients.
-- Swap for a UI library (Fusion, react-lua) once screens grow.

local Ui = {}

Ui.FONT = Enum.Font.FredokaOne
Ui.PANEL = Color3.fromRGB(45, 32, 52)
Ui.BUTTON = Color3.fromRGB(255, 150, 90)
Ui.TEXT = Color3.fromRGB(255, 255, 255)

function Ui.screen(name: string, player: Player): ScreenGui
	local gui = Instance.new("ScreenGui")
	gui.Name = name
	gui.ResetOnSpawn = false
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.Parent = player:WaitForChild("PlayerGui")
	return gui
end

function Ui.round(target: GuiObject, radius: number?)
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, radius or 10)
	corner.Parent = target
end

function Ui.pad(target: GuiObject, pixels: number)
	local padding = Instance.new("UIPadding")
	local amount = UDim.new(0, pixels)
	padding.PaddingTop = amount
	padding.PaddingBottom = amount
	padding.PaddingLeft = amount
	padding.PaddingRight = amount
	padding.Parent = target
end

function Ui.list(target: GuiObject, gap: number, horizontal: boolean?): UIListLayout
	local layout = Instance.new("UIListLayout")
	layout.Padding = UDim.new(0, gap)
	layout.FillDirection = if horizontal
		then Enum.FillDirection.Horizontal
		else Enum.FillDirection.Vertical
	layout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	layout.VerticalAlignment = Enum.VerticalAlignment.Center
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = target
	return layout
end

function Ui.panel(parent: Instance, size: UDim2): Frame
	local frame = Instance.new("Frame")
	frame.Size = size
	frame.BackgroundColor3 = Ui.PANEL
	frame.BackgroundTransparency = 0.15
	frame.BorderSizePixel = 0
	Ui.round(frame)
	frame.Parent = parent
	return frame
end

local function styleText(object: TextLabel | TextButton, text: string, maxSize: number)
	-- Both classes share these properties; the checker can't see that on a union.
	local target = object :: any
	target.Text = text
	target.Font = Ui.FONT
	target.TextColor3 = Ui.TEXT
	target.TextScaled = true
	local constraint = Instance.new("UITextSizeConstraint")
	constraint.MaxTextSize = maxSize
	constraint.Parent = target
end

function Ui.label(parent: Instance, text: string, size: UDim2): TextLabel
	local label = Instance.new("TextLabel")
	label.Size = size
	label.BackgroundTransparency = 1
	styleText(label, text, 24)
	label.Parent = parent
	return label
end

function Ui.button(parent: Instance, text: string, size: UDim2, color: Color3?): TextButton
	local button = Instance.new("TextButton")
	button.Size = size
	button.BackgroundColor3 = color or Ui.BUTTON
	button.BorderSizePixel = 0
	button.AutoButtonColor = true
	styleText(button, text, 22)
	Ui.round(button, 8)
	button.Parent = parent
	return button
end

return Ui
