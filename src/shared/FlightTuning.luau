--!strict
-- Live Studio Attribute bridge for FlightConfig.
-- Server creates ReplicatedStorage.FlightTuning and populates Attributes from FlightConfig.DEFAULTS.
-- Both Server and Client read from this shared Configuration so live tuning in Studio Properties
-- stays 100% in sync (zero client/server prediction desync).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local FlightConfig = require(script.Parent.Config.FlightConfig)

local TUNING_INSTANCE_NAME = "FlightTuning"

local activeConfig: FlightConfig.FlightConfigData = FlightConfig.cloneDefaults()
local initialized = false

local function applyAttributes(container: Instance)
	for _, key in FlightConfig.TUNABLE_KEYS do
		local attr = container:GetAttribute(key)
		if
			typeof(attr) == "number"
			and attr == attr
			and attr ~= math.huge
			and attr ~= -math.huge
		then
			(activeConfig :: any)[key] = attr
		end
	end
end

local FlightTuning = {}

function FlightTuning.init(): FlightConfig.FlightConfigData
	if initialized then
		return activeConfig
	end
	initialized = true

	if RunService:IsServer() then
		local existing = ReplicatedStorage:FindFirstChild(TUNING_INSTANCE_NAME)
		local container: Configuration
		if existing and existing:IsA("Configuration") then
			container = existing
		else
			container = Instance.new("Configuration")
			container.Name = TUNING_INSTANCE_NAME
			container.Parent = ReplicatedStorage
		end

		for _, key in FlightConfig.TUNABLE_KEYS do
			if container:GetAttribute(key) == nil then
				container:SetAttribute(key, (FlightConfig.DEFAULTS :: any)[key])
			end
		end

		applyAttributes(container)
		if RunService:IsStudio() then
			container.AttributeChanged:Connect(function()
				applyAttributes(container)
			end)
		end
	else
		local container = ReplicatedStorage:FindFirstChild(TUNING_INSTANCE_NAME)
		if not container then
			container = ReplicatedStorage:WaitForChild(TUNING_INSTANCE_NAME, 5)
		end
		if container then
			applyAttributes(container)
			if RunService:IsStudio() then
				container.AttributeChanged:Connect(function()
					applyAttributes(container)
				end)
			end
		end
	end

	return activeConfig
end

function FlightTuning.get(): FlightConfig.FlightConfigData
	if not initialized then
		FlightTuning.init()
	end
	return activeConfig
end

return table.freeze(FlightTuning)
