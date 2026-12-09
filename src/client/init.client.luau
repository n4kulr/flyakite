--!strict
-- flyakite client entry point. Two-phase bootstrap: init() all controllers,
-- then start() all controllers in deterministic order.

local Controllers = script:FindFirstChild("Controllers")

-- Explicit priority order for controllers with init() dependencies; any other
-- ModuleScripts in Controllers/ boot alphabetically after these.
local BOOT_ORDER: { string } = {}

local modules: { ModuleScript } = {}
if Controllers then
	for _, child in Controllers:GetChildren() do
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

for _, controller in loaded do
	if typeof(controller.init) == "function" then
		controller.init()
	end
end

for _, controller in loaded do
	if typeof(controller.start) == "function" then
		task.spawn(controller.start)
	end
end

print("[flyakite] client started")
