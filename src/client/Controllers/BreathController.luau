--!strict
-- Makes the cat breathe: its body and fur patches (parts with the
-- "Breathes" attribute) swell a little and settle, around the cat's
-- "BreathCenter" attribute. Client only, so it costs the server nothing;
-- your own character rides the belly up and down. Things on the belly
-- move with it (DropController uses BreathController.offset).

local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

-- Seconds per breath, in and out.
local PERIOD = 4.5
-- How much the body grows at full breath, as a fraction of its size
-- (0.01 of an 80-stud radius lifts the top of the belly 0.8 studs).
local SWELL = 0.01

type Rest = { part: BasePart, cframe: CFrame, size: Vector3 }

local BreathController = {}

local center: Vector3? = nil
local rests: { Rest } = {}
local swell = 0

-- How far a point that sits on the body at rest has moved right now.
function BreathController.offset(restPosition: Vector3): Vector3
	local c = center
	if c then
		return (restPosition - c) * swell
	end
	return Vector3.zero
end

local function setUp(cat: Instance)
	local found = cat:GetAttribute("BreathCenter")
	if typeof(found) == "Vector3" then
		center = found
		for _, descendant in cat:GetDescendants() do
			if descendant:IsA("BasePart") and descendant:GetAttribute("Breathes") == true then
				table.insert(rests, {
					part = descendant,
					cframe = descendant.CFrame,
					size = descendant.Size,
				})
			end
		end
	end
end

function BreathController.start()
	-- The server builds the cat; a hand-made cat without the attributes
	-- simply doesn't breathe.
	setUp(Workspace:WaitForChild("Cat"))
	local c = center
	if c and #rests > 0 then
		RunService.RenderStepped:Connect(function()
			-- Smooth in and out: 0 at rest, 1 at full breath.
			local phase = (1 - math.cos(os.clock() * 2 * math.pi / PERIOD)) / 2
			swell = SWELL * phase
			for _, rest in rests do
				local position = rest.cframe.Position
				rest.part.Size = rest.size * (1 + swell)
				rest.part.CFrame = rest.cframe.Rotation + (position + (position - c) * swell)
			end
		end)
	end
end

return BreathController
