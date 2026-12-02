--!strict
-- Hold click / touch on the cat to pet it. Sends at most one "Pet" per
-- cooldown; the server re-checks everything, this only paces the requests.

local Debris = game:GetService("Debris")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Remotes = require(Shared:WaitForChild("Remotes"))
local Economy = require(Shared:WaitForChild("Util"):WaitForChild("Economy"))

local StateController = require(script.Parent.StateController)

local RAY_LENGTH = 500
local POOF_TWEEN = TweenInfo.new(0.3, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)

local PetController = {}

local pet: RemoteEvent
local holding = false
local pointer = Vector2.zero
local pointerIsTouch = false
local nextPat = 0
local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Include

local function isPointer(input: InputObject): boolean
	return input.UserInputType == Enum.UserInputType.MouseButton1
		or input.UserInputType == Enum.UserInputType.Touch
end

local function track(input: InputObject)
	pointerIsTouch = input.UserInputType == Enum.UserInputType.Touch
	pointer = Vector2.new(input.Position.X, input.Position.Y)
end

local function catUnderPointer(): Vector3?
	local camera = Workspace.CurrentCamera
	local cat = Workspace:FindFirstChild("Cat")
	if not camera or not cat then
		return nil
	end
	-- Touch positions exclude the top bar inset; mouse location includes it.
	local ray = if pointerIsTouch
		then camera:ScreenPointToRay(pointer.X, pointer.Y)
		else (function()
			local mouse = UserInputService:GetMouseLocation()
			return camera:ViewportPointToRay(mouse.X, mouse.Y)
		end)()
	rayParams.FilterDescendantsInstances = { cat }
	local result = Workspace:Raycast(ray.Origin, ray.Direction * RAY_LENGTH, rayParams)
	return if result then result.Position else nil
end

local function poof(position: Vector3)
	local puff = Instance.new("Part")
	puff.Shape = Enum.PartType.Ball
	puff.Size = Vector3.one
	puff.Position = position
	puff.Anchored = true
	puff.CanCollide = false
	puff.CanQuery = false
	puff.Material = Enum.Material.Neon
	puff.Color = Color3.new(1, 1, 1)
	puff.Parent = Workspace
	TweenService:Create(puff, POOF_TWEEN, { Size = Vector3.one * 4, Transparency = 1 }):Play()
	Debris:AddItem(puff, POOF_TWEEN.Time)
end

function PetController.init()
	pet = Remotes.event("Pet")

	UserInputService.InputBegan:Connect(function(input, processed)
		if not processed and isPointer(input) then
			holding = true
			track(input)
		end
	end)
	UserInputService.InputChanged:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.Touch then
			track(input)
		end
	end)
	UserInputService.InputEnded:Connect(function(input)
		if isPointer(input) then
			holding = false
		end
	end)
end

function PetController.start()
	RunService.Heartbeat:Connect(function()
		local profile = StateController.get()
		local now = os.clock()
		if holding and profile and now >= nextPat then
			local hit = catUnderPointer()
			if hit then
				nextPat = now + Economy.patCooldown(profile)
				pet:FireServer()
				poof(hit)
			end
		end
	end)
end

return PetController
