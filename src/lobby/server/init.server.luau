--!strict
-- cat-belly-groomer server entry point (lobby place). Two-phase bootstrap:
-- init() every system (create remotes, connect events), then start() every
-- system (long-running loops), so no system starts before its peers exist.

local Systems = script:FindFirstChild("Systems")

local loaded: { [string]: any } = {}
if Systems then
	for _, child in Systems:GetChildren() do
		if child:IsA("ModuleScript") then
			loaded[child.Name] = (require :: any)(child)
		end
	end
end

for _, system in loaded do
	if typeof(system.init) == "function" then
		system.init()
	end
end

for _, system in loaded do
	if typeof(system.start) == "function" then
		task.spawn(system.start)
	end
end

print("[cat-belly-groomer] lobby server started")
