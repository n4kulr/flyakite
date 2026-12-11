--!strict
-- flyakite client entry point. Two-phase bootstrap: init() all controllers,
-- then start() all controllers in deterministic order.

local Controllers = script:FindFirstChild("Controllers")

-- Explicit priority order for controllers with init() dependencies; any other
-- ModuleScripts in Controllers/ boot alphabetically after these.
local BOOT_ORDER: { string } = {
	"InputController",
	"CameraController",
	"WorldBackdropController",
	"LobbyController",
	"KiteController",
}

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

local loaded: { { name: string, mod: any } } = {}
for _, mod in modules do
	local ok, result = xpcall(function()
		return (require :: any)(mod)
	end, debug.traceback)
	if ok then
		table.insert(loaded, { name = mod.Name, mod = result })
	else
		warn(`[flyakite] client require failed for {mod.Name}:\n{result}`)
	end
end

for _, entry in loaded do
	if typeof(entry.mod.init) == "function" then
		local ok, err = xpcall(entry.mod.init, debug.traceback)
		if not ok then
			warn(`[flyakite] client init failed for {entry.name}:\n{err}`)
		end
	end
end

for _, entry in loaded do
	if typeof(entry.mod.start) == "function" then
		task.spawn(function()
			local ok, err = xpcall(entry.mod.start, debug.traceback)
			if not ok then
				warn(`[flyakite] client start failed for {entry.name}:\n{err}`)
			end
		end)
	end
end

print("[flyakite] client started")
