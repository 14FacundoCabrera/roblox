--!strict
-- HUD: coins, pouch, a button that points the way to the Fluff Market,
-- the upgrades window (upgrades are only sold here; tools and helpers are
-- sold at the Paw Shop), and toasts for drops and server messages. Buttons
-- only send requests; the server validates them.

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

type Updater = (profile: Types.Profile) -> ()

local TOAST_LIFETIME = 1.6
local FULL_WARNING_GAP = 3

local HudController = {}

local updaters: { Updater } = {}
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

local function buildUpgrades(screen: ScreenGui): Frame
	local window, content = Ui.window(screen, "⬆ Upgrades")
	local grid = Ui.grid(content, UDim2.fromOffset(170, 220))
	for i, def in Config.UPGRADES do
		local card = Ui.card(grid, def.icon, def.displayName, i)
		card.button.Activated:Connect(function()
			Remotes.event("BuyUpgrade"):FireServer(def.id)
		end)
		table.insert(updaters, function(profile)
			local level = Economy.upgradeLevel(profile, def.id)
			card.info.Text = `{def.description}\nLv {level}/{def.maxLevel}`
			if level >= def.maxLevel then
				Ui.setButton(card.button, "MAX", false)
			else
				local cost = Economy.upgradeCost(def, level)
				Ui.setButton(card.button, `🪙 {Format.short(cost)}`, profile.coins >= cost)
			end
		end)
	end
	return window
end

local function render()
	local profile = StateController.get()
	if profile then
		coinsLabel.Text = `🪙 {Format.short(profile.coins)}`
		pouchLabel.Text = `👜 {Economy.pouchCount(profile)}/{Economy.pouchCapacity(profile)}`
		for _, update in updaters do
			update(profile)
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

	local bar = Ui.panel(screen, UDim2.fromOffset(560, 52))
	bar.AnchorPoint = Vector2.new(0.5, 0)
	bar.Position = UDim2.new(0.5, 0, 0, 8)
	Ui.pad(bar, 6)
	Ui.list(bar, 8, true)

	coinsLabel = Ui.label(bar, "🪙 0", UDim2.new(0, 150, 1, 0))
	pouchLabel = Ui.label(bar, "👜 0/0", UDim2.new(0, 130, 1, 0))
	local sellButton =
		Ui.button(bar, "Sell 🧭", UDim2.new(0, 100, 1, 0), Color3.fromRGB(90, 200, 120))
	local upgradesButton = Ui.button(bar, "Upgrades ⬆", UDim2.new(0, 120, 1, 0))

	local upgrades = buildUpgrades(screen)
	sellButton.Activated:Connect(function()
		-- Selling happens at the market counter; this only shows the way.
		GuideController.show()
		toast("Follow the line to the Fluff Market")
	end)
	upgradesButton.Activated:Connect(function()
		upgrades.Visible = not upgrades.Visible
		render()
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
