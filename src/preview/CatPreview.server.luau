--!strict
-- Cat preview place: builds only the cat and its steps on plain grass, so
-- the model can be checked without the rest of the game. It uses the same
-- builder as the game (src/server/World/Cat.luau).
--
--   rojo serve cat-preview.project.json
--
-- In Studio press Run (F8) to fly the camera around it, or Play to walk on it.

local Lighting = game:GetService("Lighting")
local ServerScriptService = game:GetService("ServerScriptService")
local Workspace = game:GetService("Workspace")

local World = ServerScriptService:WaitForChild("World")
local Build = require(World:WaitForChild("Build"))
local Cat = require(World:WaitForChild("Cat"))

-- Remove a cat left over from an earlier run.
for _, name in { "Cat", "PetSteps" } do
	local old = Workspace:FindFirstChild(name)
	if old then
		old:Destroy()
	end
end

if not Workspace:FindFirstChild("Baseplate") and not Workspace:FindFirstChild("PreviewGround") then
	local grass = Build.style(Workspace, Color3.fromRGB(112, 172, 82), Enum.Material.Grass)
	Build.block(grass, Vector3.new(600, 2, 600), CFrame.new(0, -1, 0), "PreviewGround")
end
for _, descendant in Workspace:GetDescendants() do
	if descendant:IsA("SpawnLocation") then
		descendant.Enabled = false
	end
end
Lighting.ClockTime = 14.5

Cat.build(Workspace)
print("[CatPreview] cat built")
