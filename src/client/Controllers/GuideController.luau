--!strict
-- Draws a glowing line from the player to the Fluff Market when it's time
-- to sell: while the pouch is full, or for a while after asking for it.
-- Hidden once the player reaches the market.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Economy = require(Shared:WaitForChild("Util"):WaitForChild("Economy"))

local StateController = require(script.Parent.StateController)

-- Seconds the line stays up after GuideController.show().
local SHOW_FOR = 15
-- Studs from the market at which the line disappears.
local ARRIVED = 20

local GuideController = {}

local showUntil = 0
local beam: Beam
local fromPoint: Attachment

local function marketTarget(): Attachment?
	local market = Workspace:FindFirstChild("Market")
	local found = market and market:FindFirstChild("GuideTarget", true)
	return if found and found:IsA("Attachment") then found else nil
end

-- Shows the way to the market for a while.
function GuideController.show()
	showUntil = os.clock() + SHOW_FOR
end

function GuideController.init()
	fromPoint = Instance.new("Attachment")
	fromPoint.Name = "GuideFrom"

	beam = Instance.new("Beam")
	beam.Name = "MarketGuide"
	beam.Attachment0 = fromPoint
	beam.Color = ColorSequence.new(Color3.fromRGB(255, 215, 90))
	beam.Transparency = NumberSequence.new(0.25)
	beam.Width0 = 1.4
	beam.Width1 = 1.4
	beam.FaceCamera = true
	beam.LightEmission = 1
	beam.LightInfluence = 0
	beam.Segments = 1
	beam.Enabled = false
	beam.Parent = Workspace
end

function GuideController.start()
	RunService.Heartbeat:Connect(function()
		local profile = StateController.get()
		local character = Players.LocalPlayer.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		local target = marketTarget()
		local visible = false
		if profile and target and root and root:IsA("BasePart") then
			if fromPoint.Parent ~= root then
				fromPoint.Parent = root
			end
			beam.Attachment1 = target
			local full = Economy.pouchCount(profile) >= Economy.pouchCapacity(profile)
			local away = (root.Position - target.WorldPosition).Magnitude > ARRIVED
			visible = away and (full or os.clock() < showUntil)
			if not away then
				showUntil = 0
			end
		end
		beam.Enabled = visible
	end)
end

return GuideController
