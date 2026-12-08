--!strict
-- Hold click / touch on the cat to pet it. Sends at most one "Pet" per
-- cooldown; the server re-checks everything, this only paces the requests.
-- Holding on something lying on the belly picks it up instead
-- (DropController). Each pat plays a sound; the purr loops while petting.

local Debris = game:GetService("Debris")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Remotes = require(Shared:WaitForChild("Remotes"))
local Economy = require(Shared:WaitForChild("Util"):WaitForChild("Economy"))

local DropController = require(script.Parent.DropController)
local SoundController = require(script.Parent.SoundController)
local StateController = require(script.Parent.StateController)

local RAY_LENGTH = 500
local POOF_TWEEN = TweenInfo.new(0.3, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
-- The purr keeps going this long after the last pat that hit the cat.
local PURR_HOLD = 0.6

local PetController = {}

local pet: RemoteEvent
local holding = false
local pointer = Vector2.zero
local pointerIsTouch = false
local nextPat = 0
local lastHit = -math.huge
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

local function pointerRay(): Ray?
	local camera = Workspace.CurrentCamera
	if camera and pointerIsTouch then
		-- Touch positions exclude the top bar inset; mouse location includes it.
		return camera:ScreenPointToRay(pointer.X, pointer.Y)
	elseif camera then
		local mouse = UserInputService:GetMouseLocation()
		return camera:ViewportPointToRay(mouse.X, mouse.Y)
	end
	return nil
end

local function catUnderPointer(): Vector3?
	local ray = pointerRay()
	local cat = Workspace:FindFirstChild("Cat")
	if ray and cat then
		rayParams.FilterDescendantsInstances = { cat }
		local result = Workspace:Raycast(ray.Origin, ray.Direction * RAY_LENGTH, rayParams)
		return if result then result.Position else nil
	end
	return nil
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
			track(input)
			holding = true
			-- A quick tap can end before the next frame; try a pick-up now.
			local ray = pointerRay()
			if ray then
				DropController.pickAt(ray)
			end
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
		-- On a piece, the hold picks things up; anywhere else on the cat, it pets.
		local ray = if holding then pointerRay() else nil
		local onPiece = ray ~= nil and DropController.pickAt(ray)
		if holding and profile and not onPiece and now >= nextPat then
			local hit = catUnderPointer()
			if hit then
				nextPat = now + Economy.patCooldown(profile)
				lastHit = now
				pet:FireServer()
				poof(hit)
				SoundController.play("pat", 0.85 + math.random() * 0.3)
			end
		end
		SoundController.setLooping("purr", holding and now - lastHit < PURR_HOLD)
	end)
end

return PetController
