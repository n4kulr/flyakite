-- Read-only Roblox Studio MCP / Command Bar validator for flyakite UI-CONTRACT.
-- Run via Studio MCP `execute_luau` (`datamodel_type: "Edit"`) after any UI edit in `DEV - flyakite`.

local StarterGui = game:GetService("StarterGui")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local REQUIRED_GUIS = {
	HUD = { order = 10, insets = Enum.ScreenInsets.CoreUISafeInsets, enabled = true },
	DuelScrim = { order = 15, insets = Enum.ScreenInsets.None, enabled = false },
	PechDuel = { order = 20, insets = Enum.ScreenInsets.CoreUISafeInsets, enabled = false },
	Reveal = { order = 22, insets = Enum.ScreenInsets.CoreUISafeInsets, enabled = false },
	FlashOverlay = { order = 25, insets = Enum.ScreenInsets.None, enabled = false },
	Upgrades = { order = 30, insets = Enum.ScreenInsets.CoreUISafeInsets, enabled = false },
	PenVault = { order = 30, insets = Enum.ScreenInsets.CoreUISafeInsets, enabled = false },
	Bestiary = { order = 30, insets = Enum.ScreenInsets.CoreUISafeInsets, enabled = false },
	Shop = { order = 30, insets = Enum.ScreenInsets.CoreUISafeInsets, enabled = false },
	Streak = { order = 30, insets = Enum.ScreenInsets.CoreUISafeInsets, enabled = false },
	Settings = { order = 30, insets = Enum.ScreenInsets.CoreUISafeInsets, enabled = false },
	ContextualOffer = { order = 35, insets = Enum.ScreenInsets.CoreUISafeInsets, enabled = false },
	Notifications = { order = 40, insets = Enum.ScreenInsets.CoreUISafeInsets, enabled = true },
}

local VALID_SKUS = {
	PassPenSlots4 = true,
	PassCarry50 = true,
	PassCash2x = true,
	PassAutoReel = true,
	PassStringGrowth = true,
	PassVIP = true,
	ProdStarterPack = true,
	ProdOffline2x = true,
	ProdCutShield10m = true,
	ProdKiteStorm = true,
	-- Reserved Week-1 SKUs
	ProdLuck2x = true,
	ProdProSkyBundle = true,
	ProdCashPackS = true,
	ProdCashPackM = true,
	ProdCashPackL = true,
	ProdCashPackXL = true,
	ProdServer2xCash = true,
}

local VALID_SURFACES = {
	HudRail = true,
	UpgradesFooter = true,
	ContextCard = true,
	Shop = true,
	VaultCard = true,
}

-- Required relative paths per ScreenGui (baseClass checked via :IsA)
local REQUIRED_PATHS: { [string]: { { path: string, class: string } } } = {
	HUD = {
		{ path = "TopBar/CashLabel", class = "TextLabel" },
		{ path = "TopBar/RateLabel", class = "TextLabel" },
		{ path = "TopBar/WeatherPill", class = "Frame" },
		{ path = "TopBar/WeatherPill/WeatherNameLabel", class = "TextLabel" },
		{ path = "TopBar/WeatherPill/WeatherTimerLabel", class = "TextLabel" },
		{ path = "TopBar/NextGoalPill/GoalLabel", class = "TextLabel" },
		{ path = "TopRight/StreakBtn", class = "GuiButton" },
		{ path = "TopRight/GroupRewardBtn", class = "GuiButton" },
		{ path = "TopRight/SettingsBtn", class = "GuiButton" },
		{ path = "TopRight/InviteFriendBtn", class = "GuiButton" },
		{ path = "LeftRail/ShopBtn", class = "GuiButton" },
		{ path = "LeftRail/UpgradesBtn", class = "GuiButton" },
		{ path = "LeftRail/BestiaryBtn", class = "GuiButton" },
		{ path = "LeftRail/BestiaryBtn/BestiaryCountLabel", class = "TextLabel" },
		{ path = "LeftRail/StarterPackBtn", class = "GuiButton" },
		{ path = "LeftRail/StarterPackBtn/StarterTimerLabel", class = "TextLabel" },
		{ path = "BoostTray", class = "Frame" },
		{ path = "Templates/BoostPillTemplate", class = "GuiObject" },
		{ path = "AltitudeBar", class = "Frame" },
		{ path = "AltitudeBar/AltitudeFill", class = "GuiObject" },
		{ path = "AltitudeBar/LayerMarkers", class = "GuiObject" },
		{ path = "AltitudeBar/AltitudeLabel", class = "TextLabel" },
		{ path = "CarryBar", class = "Frame" },
		{ path = "CarryBar/CarryPipsContainer", class = "GuiObject" },
		{ path = "CarryBar/CarryCountLabel", class = "TextLabel" },
		{ path = "Templates/CarryPipTemplate", class = "GuiObject" },
		{ path = "TangledSpoolBar", class = "Frame" },
		{ path = "TangledSpoolBar/CountdownLabel", class = "TextLabel" },
		{ path = "TangledSpoolBar/FillBar", class = "GuiObject" },
		{ path = "BottomLeft/SteerZone", class = "Frame" },
		{ path = "BottomLeft/SteerZone/SteerArrowHint", class = "GuiObject" },
		{ path = "BottomRight/HoldClimbBtn", class = "GuiButton" },
		{ path = "BottomRight/ReelBtn", class = "GuiButton" },
		{ path = "PvPWarningBanner/BannerLabel", class = "TextLabel" },
		{ path = "TutorialPointer", class = "ImageLabel" },
	},
	DuelScrim = {
		{ path = "DimOverlay", class = "Frame" },
	},
	PechDuel = {
		{ path = "TopCenter/ClashBanner", class = "TextLabel" },
		{ path = "TopCenter/TensionCutBar", class = "Frame" },
		{ path = "TopCenter/TensionCutBar/GreenZone", class = "GuiObject" },
		{ path = "TopCenter/TensionCutBar/SurgeZone", class = "GuiObject" },
		{ path = "TopCenter/TensionCutBar/TensionNeedle", class = "GuiObject" },
		{ path = "TopCenter/TensionCutBar/MyCutFill", class = "GuiObject" },
		{ path = "TopCenter/TensionCutBar/RivalCutFill", class = "GuiObject" },
		{ path = "TopCenter/TensionCutBar/DuelTimerLabel", class = "TextLabel" },
		{ path = "TopCenter/TensionCutBar/SparkTelegraphLabel", class = "TextLabel" },
		{ path = "BottomLeft/SlackBtn", class = "GuiButton" },
		{ path = "BottomLeft/SlackBtn/SlackCooldownFill", class = "GuiObject" },
		{ path = "BottomRight/PullBtn", class = "GuiButton" },
	},
	Reveal = {
		{ path = "CardContainer", class = "Frame" },
		{ path = "Templates/RevealCardTemplate", class = "GuiObject" },
	},
	FlashOverlay = {
		{ path = "FlashFrame", class = "Frame" },
	},
	Upgrades = {
		{ path = "Window/CloseBtn", class = "GuiButton" },
		{ path = "Window/TabBar/UpgradesTabBtn", class = "GuiButton" },
		{ path = "Window/TabBar/KitesTabBtn", class = "GuiButton" },
		{ path = "Window/UpgradesPage/StringRow", class = "Frame" },
		{ path = "Window/UpgradesPage/CarryRow", class = "Frame" },
		{ path = "Window/UpgradesPage/ReelRow", class = "Frame" },
		{ path = "Window/UpgradesPage/PenSlotsRow", class = "Frame" },
		{ path = "Window/UpgradesPage/PrestigeSection/SilkPatangRow", class = "Frame" },
		{ path = "Window/UpgradesPage/PrestigeSection/LightningKiteRow", class = "Frame" },
		{ path = "Window/UpgradesPage/PrestigeSection/StormSovereignRow", class = "Frame" },
		{ path = "Window/UpgradesPage/Footer/Cash2xUpsellCard", class = "Frame" },
		{ path = "Window/UpgradesPage/Footer/StringGrowthUpsellCard", class = "Frame" },
		{ path = "Window/KitesPage/KiteGrid", class = "ScrollingFrame" },
		{ path = "Templates/KiteTileTemplate", class = "GuiObject" },
	},
	PenVault = {
		{ path = "Window/CloseBtn", class = "GuiButton" },
		{ path = "Window/PenCapacityLabel", class = "TextLabel" },
		{ path = "Window/PenGrid", class = "GuiObject" },
		{ path = "Templates/PenSlotTemplate", class = "GuiObject" },
		{ path = "Window/VaultSection/VaultAmountLabel", class = "TextLabel" },
		{ path = "Window/VaultSection/VaultFillBar", class = "GuiObject" },
		{ path = "Window/VaultSection/ClaimBtn", class = "GuiButton" },
		{ path = "Window/VaultSection/DoubleClaimBtn", class = "GuiButton" },
		{ path = "Window/VaultSection/AdRewardBtn", class = "GuiButton" },
		{ path = "Window/VaultSection/VipVaultUpsellBtn", class = "GuiButton" },
	},
	Bestiary = {
		{ path = "Window/CloseBtn", class = "GuiButton" },
		{ path = "Window/ProgressLabel", class = "TextLabel" },
		{ path = "Window/LayerTabs/RooftopsTab", class = "GuiButton" },
		{ path = "Window/LayerTabs/BreezeTab", class = "GuiButton" },
		{ path = "Window/LayerTabs/CloudSeaTab", class = "GuiButton" },
		{ path = "Window/LayerTabs/StormFrontTab", class = "GuiButton" },
		{ path = "Window/LayerRewardBar", class = "Frame" },
		{ path = "Window/EntryGrid", class = "ScrollingFrame" },
		{ path = "Templates/EntryTemplate", class = "GuiObject" },
		{ path = "Window/OddsInfoBtn", class = "TextButton" },
		{ path = "Window/OddsPopup/CloseBtn", class = "GuiButton" },
		{ path = "Window/OddsPopup/OddsList", class = "GuiObject" },
		{ path = "Window/OddsPopup/OddsTotalLabel", class = "TextLabel" },
		{ path = "Templates/OddsRowTemplate", class = "GuiObject" },
	},
	Shop = {
		{ path = "Window/CloseBtn", class = "GuiButton" },
		{ path = "Window/PassesGrid", class = "GuiObject" },
		{ path = "Window/ProductsGrid", class = "GuiObject" },
		{ path = "Templates/PassCardTemplate", class = "GuiObject" },
		{ path = "Templates/ProductCardTemplate", class = "GuiObject" },
		{ path = "Window/CodesSection/CodeInputBox", class = "TextBox" },
		{ path = "Window/CodesSection/RedeemBtn", class = "GuiButton" },
		{ path = "Window/CodesSection/CodeStatusLabel", class = "TextLabel" },
	},
	Streak = {
		{ path = "Window/CloseBtn", class = "GuiButton" },
		{ path = "Window/DaysGrid", class = "GuiObject" },
		{ path = "Window/ClaimTodayBtn", class = "GuiButton" },
	},
	Settings = {
		{ path = "Window/CloseBtn", class = "GuiButton" },
		{ path = "Window/ReduceMotionToggle", class = "Frame" },
		{ path = "Window/HapticsToggle", class = "Frame" },
		{ path = "Window/SfxVolumeSlider", class = "Frame" },
		{ path = "Window/MusicVolumeSlider", class = "Frame" },
	},
	ContextualOffer = {
		{ path = "Card", class = "Frame" },
		{ path = "Card/OfferIcon", class = "ImageLabel" },
		{ path = "Card/OfferTitle", class = "TextLabel" },
		{ path = "Card/OfferBody", class = "TextLabel" },
		{ path = "Card/BuyBtn", class = "GuiButton" },
		{ path = "Card/AdRewardBtn", class = "GuiButton" },
		{ path = "Card/DismissBtn", class = "GuiButton" },
	},
	Notifications = {
		{ path = "ServerBannerFrame/BannerLabel", class = "TextLabel" },
		{ path = "DayReturnRibbon/RibbonLabel", class = "TextLabel" },
		{ path = "ToastContainer", class = "Frame" },
		{ path = "Templates/ToastTemplate/ToastLabel", class = "TextLabel" },
	},
}

local function findByPath(root: Instance, relPath: string): Instance?
	local cur: Instance? = root
	for segment in string.gmatch(relPath, "[^/]+") do
		if not cur then
			return nil
		end
		cur = cur:FindFirstChild(segment)
	end
	return cur
end

local issues: { string } = {}

if StarterGui.ScreenOrientation ~= Enum.ScreenOrientation.LandscapeSensor then
	table.insert(issues, "StarterGui.ScreenOrientation must be LandscapeSensor")
end

-- 1. Check ReplicatedStorage/UI/StyleSheets exists
local uiFolder = ReplicatedStorage:FindFirstChild("UI")
if not uiFolder then
	table.insert(issues, "MISSING ReplicatedStorage/UI folder")
elseif not uiFolder:FindFirstChild("StyleSheets") then
	table.insert(issues, "MISSING ReplicatedStorage/UI/StyleSheets")
end

-- 2. Zero scripts, no nested/fullscreen CanvasGroups under StarterGui or ReplicatedStorage/UI
local roots: { Instance } = { StarterGui }
if uiFolder then
	table.insert(roots, uiFolder)
end
for _, root in roots do
	for _, d in root:GetDescendants() do
		if d:IsA("LuaSourceContainer") then
			table.insert(issues, "FORBIDDEN SCRIPT: " .. d:GetFullName())
		end
		if d:IsA("CanvasGroup") then
			if d:FindFirstAncestorOfClass("CanvasGroup") then
				table.insert(issues, "NESTED CanvasGroup: " .. d:GetFullName())
			end
			if d.Size.X.Scale >= 0.7 and d.Size.Y.Scale >= 0.7 then
				table.insert(
					issues,
					"FULLSCREEN CanvasGroup (forbidden on mobile): " .. d:GetFullName()
				)
			end
		end
	end
end

-- 3. Check every required ScreenGui, paths, attributes, prices, and tap targets
for name, spec in REQUIRED_GUIS do
	local gui = StarterGui:FindFirstChild(name)
	if not gui or not gui:IsA("ScreenGui") then
		table.insert(issues, "MISSING ScreenGui: " .. name)
		continue
	end
	if gui.ResetOnSpawn then
		table.insert(issues, name .. ".ResetOnSpawn must be false")
	end
	if gui.ZIndexBehavior ~= Enum.ZIndexBehavior.Sibling then
		table.insert(issues, name .. ".ZIndexBehavior must be Sibling")
	end
	if gui.DisplayOrder ~= spec.order then
		table.insert(
			issues,
			name .. ".DisplayOrder=" .. gui.DisplayOrder .. " expected " .. spec.order
		)
	end
	if gui.ScreenInsets ~= spec.insets then
		table.insert(issues, name .. ".ScreenInsets mismatch")
	end
	if gui.Enabled ~= spec.enabled then
		table.insert(
			issues,
			name .. ".Enabled=" .. tostring(gui.Enabled) .. " expected " .. tostring(spec.enabled)
		)
	end
	if name ~= "DuelScrim" and name ~= "FlashOverlay" then
		local link = gui:FindFirstChildOfClass("StyleLink")
		if not link or not link.StyleSheet then
			table.insert(
				issues,
				"MISSING StyleLink (with StyleSheet assigned) on ScreenGui: " .. name
			)
		end
	end

	-- Check required descendant paths
	for _, req in REQUIRED_PATHS[name] or {} do
		local found = findByPath(gui, req.path)
		if not found then
			table.insert(issues, "MISSING PATH: " .. name .. "/" .. req.path)
		elseif not found:IsA(req.class) then
			table.insert(
				issues,
				"WRONG CLASS at "
					.. name
					.. "/"
					.. req.path
					.. " (got "
					.. found.ClassName
					.. ", expected "
					.. req.class
					.. ")"
			)
		end
	end

	-- Check Templates roots are invisible
	local templates = gui:FindFirstChild("Templates")
	if templates then
		for _, child in templates:GetChildren() do
			if child:IsA("GuiObject") and child.Visible then
				table.insert(issues, "Template must have Visible=false: " .. child:GetFullName())
			end
		end
	end

	-- Check SkuId, Surface, all PriceLabels, and tap targets
	for _, d in gui:GetDescendants() do
		if d.Name == "PriceLabel" and d:IsA("TextLabel") then
			if d.Text ~= "..." then
				table.insert(
					issues,
					'Hardcoded PriceLabel.Text ("'
						.. d.Text
						.. '") must be "...": '
						.. d:GetFullName()
				)
			end
			if d.AutoLocalize then
				table.insert(issues, "PriceLabel.AutoLocalize must be false: " .. d:GetFullName())
			end
		end

		local sku = d:GetAttribute("SkuId")
		if sku ~= nil then
			if typeof(sku) ~= "string" or not VALID_SKUS[sku] then
				table.insert(
					issues,
					"Invalid SkuId (" .. tostring(sku) .. ") on: " .. d:GetFullName()
				)
			end
			local surface = d:GetAttribute("Surface")
			if typeof(surface) ~= "string" or not VALID_SURFACES[surface] then
				table.insert(
					issues,
					"Missing/invalid Surface attribute on SkuId element: " .. d:GetFullName()
				)
			end
			if d:GetAttribute("OpensModal") ~= true then
				local price = d:FindFirstChild("PriceLabel", true)
				if not price or not price:IsA("TextLabel") then
					table.insert(
						issues,
						"Missing PriceLabel inside SkuId element: " .. d:GetFullName()
					)
				end
			end
		end

		if d:IsA("GuiButton") and d.Name ~= "SkipTapZone" then
			local sz = d:FindFirstChildOfClass("UISizeConstraint")
			if not sz or sz.MinSize.X < 44 or sz.MinSize.Y < 44 then
				table.insert(
					issues,
					"GuiButton missing UISizeConstraint MinSize >= 44x44: " .. d:GetFullName()
				)
			end
		end
	end
end

-- 4. Pech buttons >= 80x80 and OddsInfoBtn text == "Info"
local pech = StarterGui:FindFirstChild("PechDuel")
if pech then
	for _, btnName in { "SlackBtn", "PullBtn" } do
		local btn = pech:FindFirstChild(btnName, true)
		local sz = btn and btn:FindFirstChildOfClass("UISizeConstraint")
		if not btn or not sz or sz.MinSize.X < 80 or sz.MinSize.Y < 80 then
			table.insert(
				issues,
				"PechDuel/" .. btnName .. " missing UISizeConstraint MinSize >= 80x80"
			)
		end
	end
end

local bestiary = StarterGui:FindFirstChild("Bestiary")
local infoBtn = bestiary and bestiary:FindFirstChild("OddsInfoBtn", true)
if not infoBtn or not infoBtn:IsA("TextButton") or infoBtn.Text ~= "Info" then
	table.insert(issues, 'Bestiary/OddsInfoBtn must be a TextButton with Text == "Info"')
end

return if #issues == 0 then "UI-CONTRACT OK (0 issues)" else table.concat(issues, "\n")
