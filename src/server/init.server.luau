--!strict
-- flyakite server entry point. Two-phase bootstrap: init() all systems,
-- then start() all systems in deterministic order.
--
-- Zero pop-in: characters are held back until every init() has run, so LobbySystem has
-- built the whole LobbyWorld off-tree and parented it to workspace in one step before
-- anyone spawns into it.

local Players = game:GetService("Players")
Players.CharacterAutoLoads = false

local Systems = script:FindFirstChild("Systems")

-- Explicit priority order for systems with init() dependencies; any other
-- ModuleScripts in Systems/ boot alphabetically after these.
local BOOT_ORDER: { string } = {
	"PenSystem",
	"LobbySystem",
	"FlightSystem",
}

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

local loaded: { { name: string, mod: any } } = {}
for _, mod in modules do
	local ok, result = xpcall(function()
		return (require :: any)(mod)
	end, debug.traceback)
	if ok then
		table.insert(loaded, { name = mod.Name, mod = result })
	else
		warn(`[flyakite] server require failed for {mod.Name}:\n{result}`)
	end
end

for _, entry in loaded do
	if typeof(entry.mod.init) == "function" then
		local ok, err = xpcall(entry.mod.init, debug.traceback)
		if not ok then
			warn(`[flyakite] server init failed for {entry.name}:\n{err}`)
		end
	end
end

-- World is fully built: let characters load, and spawn anyone who joined during init.
Players.CharacterAutoLoads = true
for _, player in Players:GetPlayers() do
	if not player.Character then
		task.spawn(player.LoadCharacter, player)
	end
end

for _, entry in loaded do
	if typeof(entry.mod.start) == "function" then
		task.spawn(function()
			local ok, err = xpcall(entry.mod.start, debug.traceback)
			if not ok then
				warn(`[flyakite] server start failed for {entry.name}:\n{err}`)
			end
		end)
	end
end

print("[flyakite] server started")
