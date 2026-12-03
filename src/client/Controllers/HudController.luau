--!strict
-- HUD: coins, pouch, a button that points the way to the Fluff Market,
-- the shop panel, and toasts for drops and server messages. Buttons only
-- send requests; the server validates them.

local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Util = Shared:WaitForChild("Util")
local Config = require(Shared:WaitForChild("Config"))
local Remotes = require(Shared:WaitForChild("Remotes"))
local Types = require(Shared:WaitForChild("Types"))
local Economy = require(Util:WaitForChild("Economy"))
local Format = require(Util:WaitForChild("Format"))
local Ui = require(Util:WaitForChild("Ui"))

local GuideController = require(script.Parent.GuideController)
local StateController = require(script.Parent.StateController)

type Row = {
	button: TextButton,
	text: (profile: Types.Profile) -> string,
}

local TOAST_LIFETIME = 1.6
local FULL_WARNING_GAP = 3

local HudController = {}

local rows: { Row } = {}
local order = 0
local toastCount = 0
local coinsLabel: TextLabel
local pouchLabel: TextLabel
local toasts: Frame
local lastFullWarning = 0

local function toast(text: string, color: Color3?)
	local label = Ui.label(toasts, text, UDim2.new(1, 0, 0, 28))
	label.TextColor3 = color or Ui.TEXT
	label.TextStrokeTransparency = 0.4
	-- Newest on top.
	toastCount += 1
	label.LayoutOrder = -toastCount
	TweenService:Create(
		label,
		TweenInfo.new(TOAST_LIFETIME, Enum.EasingStyle.Quad, Enum.EasingDirection.In),
		{ TextTransparency = 1, TextStrokeTransparency = 1 }
	):Play()
	Debris:AddItem(label, TOAST_LIFETIME)
end

local function nextOrder(): number
	order += 1
	return order
end

local function addRow(list: ScrollingFrame, text: (Types.Profile) -> string, onClick: () -> ())
	local button = Ui.button(list, "", UDim2.new(1, -8, 0, 44), Ui.PANEL:Lerp(Ui.BUTTON, 0.35))
	button.LayoutOrder = nextOrder()
	button.Activated:Connect(onClick)
	table.insert(rows, { button = button, text = text })
end

local function header(list: ScrollingFrame, text: string)
	Ui.label(list, text, UDim2.new(1, -8, 0, 30)).LayoutOrder = nextOrder()
end

local function buildShop(screen: ScreenGui): Frame
	local panel = Ui.panel(screen, UDim2.new(0, 330, 0.65, 0))
	panel.AnchorPoint = Vector2.new(1, 0.5)
	panel.Position = UDim2.new(1, -12, 0.5, 0)
	panel.Visible = false
	Ui.pad(panel, 8)

	local list = Instance.new("ScrollingFrame")
	list.Size = UDim2.fromScale(1, 1)
	list.BackgroundTransparency = 1
	list.BorderSizePixel = 0
	list.ScrollBarThickness = 6
	list.AutomaticCanvasSize = Enum.AutomaticSize.Y
	list.CanvasSize = UDim2.new()
	list.Parent = panel
	local layout = Ui.list(list, 6)
	layout.VerticalAlignment = Enum.VerticalAlignment.Top

	header(list, "Upgrades")
	for _, def in Config.UPGRADES do
		addRow(list, function(profile)
			local level = Economy.upgradeLevel(profile, def.id)
			if level >= def.maxLevel then
				return `{def.displayName} · MAX`
			end
			local cost = Format.short(Economy.upgradeCost(def, level))
			return `{def.displayName} Lv{level} · {cost}c`
		end, function()
			Remotes.event("BuyUpgrade"):FireServer(def.id)
		end)
	end

	header(list, "Tools")
	for _, def in Config.TOOLS do
		addRow(list, function(profile)
			if profile.equippedTool == def.id then
				return `{def.displayName} · equipped`
			elseif profile.ownedTools[def.id] then
				return `{def.displayName} · equip`
			end
			return `{def.displayName} · {Format.short(def.price)}c`
		end, function()
			local profile = StateController.get()
			if profile and profile.ownedTools[def.id] then
				Remotes.event("EquipTool"):FireServer(def.id)
			else
				Remotes.event("BuyTool"):FireServer(def.id)
			end
		end)
	end

	header(list, "Helper cats")
	for _, def in Config.HELPERS do
		addRow(list, function(profile)
			local owned = profile.helpers[def.id] or 0
			if owned >= def.maxOwned then
				return `{def.displayName} {owned}/{def.maxOwned}`
			end
			return `{def.displayName} {owned}/{def.maxOwned} · {Format.short(def.price)}c`
		end, function()
			Remotes.event("HireHelper"):FireServer(def.id)
		end)
	end

	return panel
end

local function render()
	local profile = StateController.get()
	if profile then
		coinsLabel.Text = `🪙 {Format.short(profile.coins)}`
		pouchLabel.Text = `👜 {Economy.pouchCount(profile)}/{Economy.pouchCapacity(profile)}`
		for _, row in rows do
			row.button.Text = row.text(profile)
		end
	end
end

local function onDropped(itemIds: { string }, pouchFull: boolean)
	local best: Types.ItemDef? = nil
	local names = {}
	for _, itemId in itemIds do
		local item = Config.ITEMS_BY_ID[itemId]
		if item then
			table.insert(names, `+{item.displayName}`)
			if not best or Config.RARITY_TIER[item.rarity] > Config.RARITY_TIER[best.rarity] then
				best = item
			end
		end
	end
	if best then
		toast(table.concat(names, "  "), Config.RARITY_COLOR[best.rarity])
	end
	if pouchFull and os.clock() - lastFullWarning > FULL_WARNING_GAP then
		lastFullWarning = os.clock()
		toast("Pouch full! Follow the line to the Fluff Market", Color3.fromRGB(255, 120, 120))
	end
end

function HudController.init()
	local screen = Ui.screen("Hud", Players.LocalPlayer)

	local bar = Ui.panel(screen, UDim2.fromOffset(540, 52))
	bar.AnchorPoint = Vector2.new(0.5, 0)
	bar.Position = UDim2.new(0.5, 0, 0, 8)
	Ui.pad(bar, 6)
	Ui.list(bar, 8, true)

	coinsLabel = Ui.label(bar, "🪙 0", UDim2.new(0, 150, 1, 0))
	pouchLabel = Ui.label(bar, "👜 0/0", UDim2.new(0, 130, 1, 0))
	local sellButton =
		Ui.button(bar, "Sell 🧭", UDim2.new(0, 100, 1, 0), Color3.fromRGB(90, 200, 120))
	local shopButton = Ui.button(bar, "Shop", UDim2.new(0, 100, 1, 0))

	local shop = buildShop(screen)
	sellButton.Activated:Connect(function()
		-- Selling happens at the market counter; this only shows the way.
		GuideController.show()
		toast("Follow the line to the Fluff Market")
	end)
	shopButton.Activated:Connect(function()
		shop.Visible = not shop.Visible
	end)

	toasts = Instance.new("Frame")
	toasts.Size = UDim2.fromOffset(420, 200)
	toasts.AnchorPoint = Vector2.new(0.5, 0)
	toasts.Position = UDim2.new(0.5, 0, 0, 68)
	toasts.BackgroundTransparency = 1
	toasts.Parent = screen
	Ui.list(toasts, 2).VerticalAlignment = Enum.VerticalAlignment.Top

	StateController.changed:Connect(render)
	Remotes.event("Dropped").OnClientEvent:Connect(onDropped)
	Remotes.event("Notify").OnClientEvent:Connect(function(message: string)
		toast(message)
	end)
end

return HudController
