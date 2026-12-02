--!strict
-- Lobby UI: create, join, leave and start parties. Buttons only send
-- requests; PartySystem on the server validates them.

local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Remotes = require(Shared:WaitForChild("Remotes"))
local Types = require(Shared:WaitForChild("Types"))
local Ui = require(Shared:WaitForChild("Util"):WaitForChild("Ui"))

local localPlayer = Players.LocalPlayer

local PartyController = {}

local list: ScrollingFrame
local status: TextLabel
local createButton: TextButton
local leaveButton: TextButton
local startButton: TextButton

local function render(parties: { Types.PartyInfo })
	for _, child in list:GetChildren() do
		if child:IsA("GuiObject") then
			child:Destroy()
		end
	end

	local mine: Types.PartyInfo? = nil
	for _, party in parties do
		if table.find(party.memberUserIds, localPlayer.UserId) then
			mine = party
		end
	end

	for index, party in parties do
		local count = `{#party.memberNames}/{party.maxSize}`
		local text = `{party.hostName}'s party {count}`
		local open = not mine and not party.starting and #party.memberNames < party.maxSize
		local row =
			Ui.button(list, if open then `{text} · Join` else text, UDim2.new(1, -8, 0, 40))
		row.LayoutOrder = index
		if open then
			row.Activated:Connect(function()
				Remotes.event("JoinParty"):FireServer(party.hostUserId)
			end)
		else
			row.AutoButtonColor = false
			row.BackgroundColor3 = Ui.PANEL:Lerp(Ui.BUTTON, 0.25)
		end
	end

	local isHost = mine ~= nil and mine.hostUserId == localPlayer.UserId
	createButton.Visible = mine == nil
	leaveButton.Visible = mine ~= nil
	startButton.Visible = isHost
	if mine then
		status.Text = if mine.starting
			then "Starting…"
			else `In party: {table.concat(mine.memberNames, ", ")}`
	else
		status.Text = `Make a party and bring up to {Config.MAX_PARTY_SIZE - 1} friends`
	end
end

local function notice(screen: ScreenGui, message: string)
	local label = Ui.label(screen, message, UDim2.fromOffset(460, 32))
	label.AnchorPoint = Vector2.new(0.5, 1)
	label.Position = UDim2.new(0.5, 0, 1, -24)
	label.TextStrokeTransparency = 0.4
	Debris:AddItem(label, 3)
end

function PartyController.init()
	local screen = Ui.screen("Lobby", localPlayer)

	local panel = Ui.panel(screen, UDim2.new(0, 380, 0.7, 0))
	panel.AnchorPoint = Vector2.new(0, 0.5)
	panel.Position = UDim2.new(0, 16, 0.5, 0)
	Ui.pad(panel, 10)

	local title = Ui.label(panel, "Cat Belly Groomer", UDim2.new(1, 0, 0, 36))
	title.Position = UDim2.new()
	status = Ui.label(panel, "", UDim2.new(1, 0, 0, 26))
	status.Position = UDim2.new(0, 0, 0, 40)

	local actions = Instance.new("Frame")
	actions.BackgroundTransparency = 1
	actions.Size = UDim2.new(1, 0, 0, 44)
	actions.Position = UDim2.new(0, 0, 0, 72)
	actions.Parent = panel
	Ui.list(actions, 8, true)
	createButton = Ui.button(actions, "Create party", UDim2.new(0, 160, 1, 0))
	leaveButton = Ui.button(actions, "Leave", UDim2.new(0, 110, 1, 0), Color3.fromRGB(200, 90, 90))
	startButton = Ui.button(actions, "Play!", UDim2.new(0, 110, 1, 0), Color3.fromRGB(90, 200, 120))

	list = Instance.new("ScrollingFrame")
	list.BackgroundTransparency = 1
	list.BorderSizePixel = 0
	list.Position = UDim2.new(0, 0, 0, 124)
	list.Size = UDim2.new(1, 0, 1, -124)
	list.ScrollBarThickness = 6
	list.AutomaticCanvasSize = Enum.AutomaticSize.Y
	list.CanvasSize = UDim2.new()
	list.Parent = panel
	Ui.list(list, 6).VerticalAlignment = Enum.VerticalAlignment.Top

	createButton.Activated:Connect(function()
		Remotes.event("CreateParty"):FireServer()
	end)
	leaveButton.Activated:Connect(function()
		Remotes.event("LeaveParty"):FireServer()
	end)
	startButton.Activated:Connect(function()
		Remotes.event("StartParty"):FireServer()
	end)

	Remotes.event("PartiesChanged").OnClientEvent:Connect(render)
	Remotes.event("Notify").OnClientEvent:Connect(function(message: string)
		notice(screen, message)
	end)
	render({})
end

function PartyController.start()
	Remotes.event("RequestParties"):FireServer()
end

return PartyController
