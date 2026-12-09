--!strict
-- flyakite server entry point. Two-phase bootstrap: init() all systems,
-- then start() all systems in deterministic order.

local Systems = script:FindFirstChild("Systems")

-- Explicit priority order for systems with init() dependencies; any other
-- ModuleScripts in Systems/ boot alphabetically after these.
local BOOT_ORDER: { string } = {}

local modules: { ModuleScript } = {}
if Systems then
	for _, child in Systems:GetChildren() do
		if child:IsA("ModuleScript") then
			table.insert(modules, child)
		end
	end
end

local priority: { [string]: number } = {}
for index, name in BOOT_ORDER do
	priority[name] = index
end

table.sort(modules, function(a: ModuleScript, b: ModuleScript): boolean
	local pa = priority[a.Name]
	local pb = priority[b.Name]
	if pa and pb then
		return pa < pb
	elseif pa then
		return true
	elseif pb then
		return false
	end
	return a.Name < b.Name
end)

local loaded: { any } = {}
for _, mod in modules do
	table.insert(loaded, (require :: any)(mod))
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

print("[flyakite] server started")
