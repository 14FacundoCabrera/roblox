--!strict
-- Small helpers for code-built UI, shared by the game and lobby clients.
-- Swap for a UI library (Fusion, react-lua) once screens grow.

local Ui = {}

Ui.FONT = Enum.Font.FredokaOne
Ui.PANEL = Color3.fromRGB(45, 32, 52)
Ui.BUTTON = Color3.fromRGB(255, 150, 90)
Ui.TEXT = Color3.fromRGB(255, 255, 255)
Ui.MUTED = Color3.fromRGB(215, 200, 225)
Ui.CARD = Color3.fromRGB(72, 54, 86)
Ui.BUY = Color3.fromRGB(90, 200, 120)
Ui.DISABLED = Color3.fromRGB(110, 100, 116)
Ui.TAB = Color3.fromRGB(95, 78, 110)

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

function Ui.label(parent: Instance, text: string, size: UDim2, maxTextSize: number?): TextLabel
	local label = Instance.new("TextLabel")
	label.Size = size
	label.BackgroundTransparency = 1
	styleText(label, text, maxTextSize or 24)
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

-- Sets a box's button text and whether it can be pressed.
function Ui.setButton(button: TextButton, text: string, enabled: boolean, color: Color3?)
	button.Text = text
	button.AutoButtonColor = enabled
	button.Active = enabled
	button.BackgroundColor3 = if enabled then color or Ui.BUY else Ui.DISABLED
end

-- A centred window with a title and a close button. Hidden at first.
-- Returns the window and the frame to put its content in.
function Ui.window(screen: ScreenGui, title: string): (Frame, Frame)
	local window = Ui.panel(screen, UDim2.fromScale(0.62, 0.66))
	window.AnchorPoint = Vector2.new(0.5, 0.5)
	window.Position = UDim2.fromScale(0.5, 0.54)
	window.Visible = false
	local limit = Instance.new("UISizeConstraint")
	limit.MinSize = Vector2.new(320, 300)
	limit.MaxSize = Vector2.new(760, 540)
	limit.Parent = window

	local heading = Ui.label(window, title, UDim2.new(1, -70, 0, 40), 30)
	heading.Position = UDim2.fromOffset(16, 8)
	heading.TextXAlignment = Enum.TextXAlignment.Left

	local close = Ui.button(window, "✕", UDim2.fromOffset(36, 36), Color3.fromRGB(220, 80, 80))
	close.AnchorPoint = Vector2.new(1, 0)
	close.Position = UDim2.new(1, -10, 0, 10)
	close.Activated:Connect(function()
		window.Visible = false
	end)

	local content = Instance.new("Frame")
	content.BackgroundTransparency = 1
	content.Position = UDim2.fromOffset(12, 56)
	content.Size = UDim2.new(1, -24, 1, -68)
	content.Parent = window
	return window, content
end

-- A scrolling grid of equal boxes.
function Ui.grid(parent: Instance, cell: UDim2): ScrollingFrame
	local scroll = Instance.new("ScrollingFrame")
	scroll.Size = UDim2.fromScale(1, 1)
	scroll.BackgroundTransparency = 1
	scroll.BorderSizePixel = 0
	scroll.ScrollBarThickness = 6
	scroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
	scroll.CanvasSize = UDim2.new()
	local layout = Instance.new("UIGridLayout")
	layout.CellSize = cell
	layout.CellPadding = UDim2.fromOffset(12, 12)
	layout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = scroll
	local padding = Instance.new("UIPadding")
	padding.PaddingTop = UDim.new(0, 4)
	padding.Parent = scroll
	scroll.Parent = parent
	return scroll
end

export type Card = {
	frame: Frame,
	stroke: UIStroke,
	info: TextLabel,
	button: TextButton,
}

-- One shop box: a big icon, a name, an info line and a button.
function Ui.card(parent: Instance, icon: string, title: string, order: number): Card
	local frame = Instance.new("Frame")
	frame.BackgroundColor3 = Ui.CARD
	frame.BorderSizePixel = 0
	frame.LayoutOrder = order
	Ui.round(frame, 12)
	local stroke = Instance.new("UIStroke")
	stroke.Color = Ui.PANEL:Lerp(Ui.TEXT, 0.25)
	stroke.Thickness = 2
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.Parent = frame

	local iconLabel = Ui.label(frame, icon, UDim2.fromScale(1, 0.32), 56)
	iconLabel.Position = UDim2.fromScale(0, 0.04)
	local name = Ui.label(frame, title, UDim2.new(1, -12, 0.14, 0), 22)
	name.Position = UDim2.new(0, 6, 0.36, 0)
	local info = Ui.label(frame, "", UDim2.new(1, -12, 0.24, 0), 16)
	info.Position = UDim2.new(0, 6, 0.51, 0)
	info.TextColor3 = Ui.MUTED
	local button = Ui.button(frame, "", UDim2.new(1, -16, 0.18, 0))
	button.Position = UDim2.new(0, 8, 0.79, 0)

	frame.Parent = parent
	return { frame = frame, stroke = stroke, info = info, button = button }
end

return Ui
