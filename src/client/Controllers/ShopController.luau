--!strict
-- The Paw Shop window: tools and helper cats as boxes in two tabs. It opens
-- when the player uses the prompt at the Paw Shop counter and closes when
-- they walk away. Buttons only send requests; the server checks the price
-- and that the player is still at the shop.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Util = Shared:WaitForChild("Util")
local Config = require(Shared:WaitForChild("Config"))
local Remotes = require(Shared:WaitForChild("Remotes"))
local Types = require(Shared:WaitForChild("Types"))
local Format = require(Util:WaitForChild("Format"))
local Ui = require(Util:WaitForChild("Ui"))

local StateController = require(script.Parent.StateController)

-- Studs from the counter at which the window closes. A bit less than the
-- server's SHOP_RANGE, so a purchase from an open window always counts.
local CLOSE_DISTANCE = 22
local CARD_SIZE = UDim2.fromOffset(170, 220)

type Updater = (profile: Types.Profile) -> ()

local ShopController = {}

local window: Frame
local updaters: { Updater } = {}
local shopPosition: Vector3? = nil

local function price(amount: number): string
	return `🪙 {Format.short(amount)}`
end

local function toolCard(grid: ScrollingFrame, def: Types.ToolDef, order: number)
	local card = Ui.card(grid, def.icon, def.displayName, order)
	local pace = if def.pickRate >= 1
		then `{def.pickRate} pick/s`
		else `1 pick every {1 / def.pickRate}s`
	local reach = if def.pickCount > 1
		then `Up to {def.pickCount} at once · radius {def.pickRadius}`
		else "One at a time"
	card.info.Text = `{pace} · reach {def.range}\n{reach}`
	card.button.Activated:Connect(function()
		local profile = StateController.get()
		if profile and profile.ownedTools[def.id] then
			Remotes.event("EquipTool"):FireServer(def.id)
		else
			Remotes.event("BuyTool"):FireServer(def.id)
		end
	end)
	table.insert(updaters, function(profile)
		if profile.equippedTool == def.id then
			Ui.setButton(card.button, "Equipped", false)
			card.stroke.Color = Ui.BUY
		elseif profile.ownedTools[def.id] then
			Ui.setButton(card.button, "Equip", true, Ui.BUTTON)
			card.stroke.Color = Ui.TAB
		else
			Ui.setButton(card.button, price(def.price), profile.coins >= def.price)
			card.stroke.Color = Ui.TAB
		end
	end)
end

local function helperCard(grid: ScrollingFrame, def: Types.HelperDef, order: number)
	local card = Ui.card(grid, def.icon, def.displayName, order)
	card.stroke.Color = def.color
	card.button.Activated:Connect(function()
		Remotes.event("HireHelper"):FireServer(def.id)
	end)
	table.insert(updaters, function(profile)
		local owned = profile.helpers[def.id] or 0
		card.info.Text = `Pats every {def.patInterval}s\nOwned {owned}/{def.maxOwned}`
		if owned >= def.maxOwned then
			Ui.setButton(card.button, "MAX", false)
		else
			Ui.setButton(card.button, price(def.price), profile.coins >= def.price)
		end
	end)
end

local function render()
	local profile = StateController.get()
	if profile and window.Visible then
		for _, update in updaters do
			update(profile)
		end
	end
end

local function open(position: Vector3)
	shopPosition = position
	window.Visible = true
	render()
end

local function close()
	shopPosition = nil
	window.Visible = false
end

function ShopController.init()
	local screen = Ui.screen("PawShop", Players.LocalPlayer)
	local content
	window, content = Ui.window(screen, "🐾 Paw Shop")

	-- Tabs along the top, one grid of boxes per tab.
	local tabBar = Instance.new("Frame")
	tabBar.Size = UDim2.new(1, 0, 0, 40)
	tabBar.BackgroundTransparency = 1
	tabBar.Parent = content
	Ui.list(tabBar, 8, true)
	local pages = Instance.new("Frame")
	pages.Position = UDim2.fromOffset(0, 50)
	pages.Size = UDim2.new(1, 0, 1, -50)
	pages.BackgroundTransparency = 1
	pages.Parent = content

	local tools = Ui.grid(pages, CARD_SIZE)
	for i, def in Config.TOOLS do
		toolCard(tools, def, i)
	end
	local helpers = Ui.grid(pages, CARD_SIZE)
	helpers.Visible = false
	for i, def in Config.HELPERS do
		helperCard(helpers, def, i)
	end

	local tabs: { { button: TextButton, page: ScrollingFrame } } = {}
	local function showPage(page: ScrollingFrame)
		for _, tab in tabs do
			local active = tab.page == page
			tab.page.Visible = active
			tab.button.BackgroundColor3 = if active then Ui.BUTTON else Ui.TAB
		end
	end
	local function addTab(text: string, page: ScrollingFrame)
		local button = Ui.button(tabBar, text, UDim2.new(0, 140, 1, 0), Ui.TAB)
		button.Activated:Connect(function()
			showPage(page)
		end)
		table.insert(tabs, { button = button, page = page })
	end
	addTab("🧤 Tools", tools)
	addTab("🐱 Helpers", helpers)
	showPage(tools)

	-- The window's ✕ hides it; forget the shop too.
	window:GetPropertyChangedSignal("Visible"):Connect(function()
		if not window.Visible then
			shopPosition = nil
		end
	end)

	StateController.changed:Connect(render)
	Remotes.event("OpenShop").OnClientEvent:Connect(function(position: unknown)
		if typeof(position) == "Vector3" then
			open(position)
		end
	end)
end

function ShopController.start()
	RunService.Heartbeat:Connect(function()
		local position = shopPosition
		local character = Players.LocalPlayer.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		if position and root and root:IsA("BasePart") then
			if (root.Position - position).Magnitude > CLOSE_DISTANCE then
				close()
			end
		end
	end)
end

return ShopController
