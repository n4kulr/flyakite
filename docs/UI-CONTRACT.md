# UI Contract — `flyakite` (Kaif Studio MCP ↔ Zatch Rojo Code)

Canonical specification for every `ScreenGui`, instance path, `ClassName`, attribute, StyleSheet tag, and mobile guardrail built by **Kaif** (Claude Design + Claude Desktop/Code + Roblox Studio MCP) and bound at runtime by **Zatch's** Rojo client controllers (`src/client/UI/Registry.luau` + `UiFx.luau`).
*Precedence:* `docs/GAME-PLAN.md` wins on which screens/numbers exist; **`docs/UI-CONTRACT.md` wins on instance names, hierarchy, attributes, and tags.**

---

## 1. Copy-Paste Prompt for Kaif's Claude (Desktop / Code + Roblox Studio MCP)

Paste this at the start of any UI session in `DEV - flyakite`:

```text
You are building Roblox UI for "flyakite" inside the open Studio place `DEV - flyakite` via Roblox Studio MCP.
1. First fetch and read the full UI contract:
   https://raw.githubusercontent.com/n4kulr/flyakite/main/docs/UI-CONTRACT.md
2. STRICT ALLOWLIST: Create or modify instances ONLY under `StarterGui/*` and `ReplicatedStorage/UI/*`.
   - NEVER create, edit, or delete ANY `Script`, `LocalScript`, or `ModuleScript` anywhere.
   - NEVER touch `ServerScriptService`, `ReplicatedStorage/Shared`, `ReplicatedStorage/Assets`, `StarterPlayer`, `Workspace`, `Lighting`, or `SoundService`.
   - Edit existing `ScreenGui`s IN PLACE — NEVER `:Destroy()` and recreate a root `ScreenGui`.
3. Follow every exact `ScreenGui` name, child path, `ClassName`, `DisplayOrder`, `ScreenInsets`, `ResetOnSpawn`, `SkuId`/`Surface` attribute, StyleSheet tag, and mobile guardrail (≥44 px taps, ≥80×80 px Pech buttons, no nested/fullscreen `CanvasGroup`, `PriceLabel.Text = "..."`).
4. Apply the visual style from my Claude Design layout using `ReplicatedStorage/UI/StyleSheets` tokens and tags. Express animations via StyleSheet transitions or `Fx`/`Pulse` attributes on a `UIScale` child (zero UI scripts).
5. After building or editing, ALWAYS run the read-only validator in Section 4 via `execute_luau` (`Edit`) and fix every reported issue before finishing.
```

---

## 2. Global Rules (Non-Negotiable)

1. **Allowlist & Zero Scripts:** Kaif's Claude writes **only** under `StarterGui/*` and `ReplicatedStorage/UI/*`. **Zero `Script`, `LocalScript`, or `ModuleScript` anywhere in `StarterGui` or `ReplicatedStorage/UI`.** Edit existing `ScreenGui`s in place—never destroy and rebuild a root `ScreenGui`.
2. **`ScreenGui` Standard:**
   - `StarterGui.ScreenOrientation = Enum.ScreenOrientation.LandscapeSensor`
   - Every `ScreenGui`: `ResetOnSpawn = false`, `ZIndexBehavior = Enum.ZIndexBehavior.Sibling`.
   - Set **`ScreenInsets`** only (never also toggle legacy `IgnoreGuiInset`): `Enum.ScreenInsets.CoreUISafeInsets` on all interactive UIs; `Enum.ScreenInsets.None` **only** on non-interactive fullscreen overlays (`DuelScrim`, `FlashOverlay`).
   - All modal `ScreenGui`s stay `Enabled = false` in `StarterGui` (toggle while editing, reset to `false` when done). Zatch's `UIController` enforces **only one modal open at a time**.
3. **Exact `DisplayOrder` Stack (No Ties):**
   - `10` `HUD` · `15` `DuelScrim` · `20` `PechDuel` · `22` `Reveal` · `25` `FlashOverlay` · `30` Modals (`Upgrades`, `PenVault`, `Bestiary`, `Shop`, `Streak`, `Settings`) · `35` `ContextualOffer` · `40` `Notifications`
   - *(Note: Rainbow/Aurora "sky darkens" is a 3D `Lighting` `ColorCorrectionEffect` owned by Zatch—never darken the `Reveal` cards with a UI overlay.)*
4. **Mobile & Core Touch Ergonomics (6.1" Landscape Phone ~844×390 pt):**
   - Verify every screen in **Test → Device Simulator** (`6.1" Phone` + `Entry-level Android`, Landscape, **Calibrated Physical Size**).
   - Tap targets: `UISizeConstraint.MinSize >= Vector2.new(44, 44)` on all buttons; **`Vector2.new(80, 80)`** on Pech `SlackBtn` and `PullBtn`.
   - Left HUD rail fits **max 4 stacked buttons** above `SteerZone` (`ShopBtn`, conditional `StarterPackBtn`, `UpgradesBtn`, `BestiaryBtn`). Secondary buttons (`StreakBtn`, `SettingsBtn`, `GroupRewardBtn`) sit in a compact **top-right cluster**.
   - **Core touch collision (Zatch-side):** Zatch disables CoreGui `Backpack` and sets `DevTouchMovementMode = Scriptable` (or toggles `GuiService.TouchControlsEnabled` during flight—confirm on Day 1 whether avatars walk to rooftop ProximityPrompts or stay camera-anchored). Kaif sets `SteerZone.Active = true` so drags sink cleanly, and uses plain `ImageButton`/`TextButton` on `HoldClimbBtn`, `ReelBtn`, `SlackBtn`, `PullBtn` so Zatch can bind IAS `InputBinding.UIButton` directly. Include optional `KeyHintLabel` on thumb buttons (Zatch toggles by `PreferredInput`).
   - **`CanvasGroup` safety:** Never wrap fullscreen HUDs or nest `CanvasGroup`s; keep small and static-sized (never animate `.Size`); test at `QualityLevel` 1–3.
   - **2D Icons over `ViewportFrame`:** Use 2D `ImageLabel`s for the 12 launch creatures (rendered from Sculta 4-views, uploaded under Group **Naeva Studios `4245211`**) on `Reveal` and `Bestiary` cards—never 12 live `ViewportFrame`s on mobile! Locked Bestiary silhouettes come free via `ImageColor3 = Color3.new(0, 0, 0)`.
5. **Motion & Juice Ownership:**
   - **Kaif** owns the motion spec: StyleSheet `:Hover`/`:Press` transitions + `@ReducedMotionEnabledTrue`, plus motion attributes on elements with a `UIScale` child (`Fx: "Pop" | "Shimmer" | "Bounce"`, `FxScale: number`, `FxTime: number`, `Pulse: boolean`).
   - **Zatch** owns `src/client/UI/UiFx.luau` which reads those attributes and animates `UIScale`/`UIGradient.Offset` (respecting `ReduceMotion`).
6. **Templates & Runtime Binding Safety:**
   - Place every clone template inside a `Folder` named `Templates` **inside its own `ScreenGui`**, with `Visible = false` on the template root (clones automatically inherit that `ScreenGui`'s `StyleLink`, and `UIListLayout`/`UIGridLayout` skip invisible children).
   - Zatch binds all paths in `src/client/UI/Registry.luau` inside `start()` (not `init()`, since `PlayerGui` populates after first spawn) using `PlayerGui:WaitForChild(name, 10)` + strict `IsA` checks + warn-and-soft-fail so a missing UI path never crashes flight.
7. **Dynamic Robux Prices & Localization:**
   - Every Robux buy button MUST have a `PriceLabel` initialized to `"..."` (**never hardcoded Robux**) plus string attributes `SkuId` and `Surface`. Zatch populates `"\u{E002}" .. tostring(info.PriceInRobux)` via client `MarketplaceService:GetProductInfoAsync`; if the call fails, `PriceLabel` stays `"..."` and the button still prompts.
   - Set **`AutoLocalize = false` ONLY on pure numbers, timers, Robux prices, and usernames** (`CashLabel`, `RateLabel`, `AltitudeLabel`, `PriceLabel`, `StarterTimerLabel`, etc.). Parameterized copy (`NextGoalPill`, `WeatherPill`, toasts, streak copy) uses `Translator:FormatByKey` keys owned by Zatch. Lock `"KAI PO CHE!"` and `"Info"` as manual untranslated/fixed entries.
   - Whenever `TextScaled = true`, pair with a `UITextSizeConstraint` (`MinTextSize = 14` labels / `18` buttons) so PT-BR/HI/ID text (+30% length) stays legible.

---

## 3. Launch `ScreenGui` Inventory (Exact Paths, Classes & Attributes)

| `ScreenGui` (`DisplayOrder`, `ScreenInsets`, Initial `Enabled`) | Required Descendant Path (relative to `ScreenGui`) | `ClassName` | Required Attributes / Notes | Runtime Owner |
|---|---|---|---|---|
| **`HUD`** (`10`, `CoreUISafeInsets`, `true`) | `TopBar/CashLabel`, `TopBar/RateLabel` | `TextLabel` | `AutoLocalize = false` | Zatch (`HudController`) |
| | `TopBar/WeatherPill` (`WeatherNameLabel`, `WeatherTimerLabel`) | `Frame` / `TextLabel` | Supports **active** (`Golden Hour 2:10`) & **upcoming** (`Golden Hour in 6:20`) | Zatch (`WeatherController`) |
| | `TopBar/NextGoalPill/GoalLabel` | `TextLabel` | Session-end hook (`30m to BREEZE!`) | Zatch (`HudController`) |
| | `TopRight/StreakBtn`, `TopRight/GroupRewardBtn`, `TopRight/SettingsBtn` | `GuiButton` | Compact cluster (≥44×44) | Zatch (`UIController`) |
| | `TopRight/InviteFriendBtn` | `GuiButton` | Session-end pill (`+10% & No Friendly Fire`) | Zatch (`SocialController`) |
| | `LeftRail/ShopBtn`, `LeftRail/UpgradesBtn`, `LeftRail/BestiaryBtn` (`BestiaryCountLabel`) | `GuiButton` | Max 4 buttons total on left rail; entire `LeftRail` hidden during Pech | Zatch (`UIController`) |
| | `LeftRail/StarterPackBtn` (`StarterTimerLabel`) | `GuiButton` | `SkuId="ProdStarterPack"`, `Surface="HudRail"`, `OpensModal=true`, `Visible=false` until ~3:00 Breeze; real server 24h countdown; opens `ContextualOffer` | Zatch (`ShopController`) |
| | `BoostTray` + `Templates/BoostPillTemplate` (`Icon`, `TimerLabel`) | `Frame` | Shows active Cut Shield, Group Luck, Tailwind, Cut Momentum, Wingman, Friend `+10%×N`, Week-1 boosts | Zatch (`HudController`) |
| | `AltitudeBar` (`AltitudeFill`, `LayerMarkers`, `AltitudeLabel`) | `Frame` | Right-side vertical bar; `AltitudeLabel.AutoLocalize=false` | Zatch (`FlightController`) |
| | `CarryBar` (`CarryPipsContainer`, `CarryCountLabel`) + `Templates/CarryPipTemplate` | `Frame` | Bottom-center; `CarryCountLabel.AutoLocalize=false` | Zatch (`FlightController`) |
| | `TangledSpoolBar` (`CountdownLabel`, `FillBar`) | `Frame` | `Visible=false`; 12s relaunch cooldown for empty-PvP-layer Pech loss | Zatch (`PechController`) |
| | `BottomLeft/SteerZone` (`SteerArrowHint`) | `Frame` | `Active=true`; clear of `LeftRail` | Zatch (`FlightController`) |
| | `BottomRight/HoldClimbBtn` (`KeyHintLabel?`) | `GuiButton` | Label **`HOLD UP`** (not `↑` glyph); IAS `UIButton` | Zatch (`FlightController`) |
| | `BottomRight/ReelBtn` (`KeyHintLabel?`, `AutoReelBadge`) | `GuiButton` | `AutoReelBadge` (`GuiButton`, `Visible=false` until 10 reels) with `SkuId="PassAutoReel"`, `Surface="HudRail"`, `PriceLabel` | Zatch (`FlightController` / `ShopController`) |
| | `PvPWarningBanner/BannerLabel` | `Frame` / `TextLabel` | Non-blocking `PvP SKY` warning above 420 studs | Zatch (`FlightController`) |
| | `TutorialPointer` | `ImageLabel` | `Visible=false`; generic pulsing arrow anchored to FTUE targets (`+1 String`, D2 vault) | Zatch (`FtueController`) |
| **`DuelScrim`** (`15`, `None`, `false`) | `DimOverlay` | `Frame` | Semi-transparent black scrim dimming HUD during CLASH / Pech | Zatch (`PechController`) |
| **`PechDuel`** (`20`, `CoreUISafeInsets`, `false`) | `TopCenter/ClashBanner` | `TextLabel` | `"CLASH!"` 0.5s lock-in | Zatch (`PechController`) |
| | `TopCenter/TensionCutBar` (`GreenZone`, `SurgeZone`, `TensionNeedle`, `MyCutFill`, `RivalCutFill`, `DuelTimerLabel`, `SparkTelegraphLabel`) | `Frame` | Top-center clear of thumbs; `SparkTelegraphLabel` shows `"TAP SLACK when you see orange sparks!"` | Zatch (`PechController`) |
| | `BottomLeft/SlackBtn` (`SlackCooldownFill`, `KeyHintLabel?`) | `GuiButton` | **≥80×80 px**; conical `UIGradient` on `SlackCooldownFill`; IAS `UIButton` | Zatch (`PechController`) |
| | `BottomRight/PullBtn` (`KeyHintLabel?`) | `GuiButton` | **≥80×80 px**; IAS `UIButton` | Zatch (`PechController`) |
| **`Reveal`** (`22`, `CoreUISafeInsets`, `false`) | `CardContainer` + `Templates/RevealCardTemplate` (`CreatureIcon`, `SpeciesLabel`, `SizeLabel`, `MutationBadge`, `RateLabel`, `BonusCashLabel`, `DisclosureTag`, `UpgradeTag`, `AutoSellTag`) | `Frame` | Auto-advances (≤0.35s Normal batched; 0.8s Gold/Diamond; 1.6s Rainbow/Aurora); `SkipTapZone` (`GuiButton`) for tap-to-skip; `DisclosureTag` for `"FIRST CATCH: GOLD!"` | Zatch (`RevealController`) |
| **`FlashOverlay`** (`25`, `None`, `false`) | `FlashFrame` | `Frame` | Brief white/gold flash on `KAI PO CHE!` snap (disabled if `ReduceMotion`) | Zatch (`UiFx`) |
| **`Upgrades`** (`30`, `CoreUISafeInsets`, `false`) | `Window/CloseBtn`, `Window/TabBar` (`UpgradesTabBtn`, `KitesTabBtn`) | `GuiButton` | Launch `Kites` tab equips Golden Patang, Festival Kite, Phoenix Kite, Prestige Kites | Zatch (`UpgradesController`) |
| | `Window/UpgradesPage`: `StringRow`, `CarryRow`, `ReelRow`, `PenSlotsRow` (each: `LevelLabel`, `EffectLabel`, `BuyBtn`, `CostLabel`) | `Frame` | `CostLabel.AutoLocalize=false` | Zatch (`UpgradesController`) |
| | `Window/UpgradesPage/PrestigeSection`: `SilkPatangRow`, `LightningKiteRow`, `StormSovereignRow` | `Frame` | Cash sinks (`$10k` / `$500k` / `$25M`); reuses `ownedKites` | Zatch (`UpgradesController`) |
| | `Window/UpgradesPage/Footer`: `Cash2xUpsellCard` (`BuyBtn`, `PriceLabel`), `StringGrowthUpsellCard` (`BuyBtn`, `PriceLabel`) | `Frame` | `SkuId="PassCash2x"` / `"PassStringGrowth"`, `Surface="UpgradesFooter"` | Zatch (`ShopController`) |
| | `Window/KitesPage/KiteGrid` + `Templates/KiteTileTemplate` (`KiteIcon`, `NameLabel`, `AuraLabel`, `EquipBtn`) | `ScrollingFrame` | Equip owned skins/Prestige Kites | Zatch (`UpgradesController`) |
| **`PenVault`** (`30`, `CoreUISafeInsets`, `false`) | `Window/CloseBtn`, `Window/PenCapacityLabel`, `Window/PenGrid` + `Templates/PenSlotTemplate` (`CreatureIcon`, `SpeciesLabel`, `RateLabel`, `MutationBadge`) | `Frame` | Opened via `CashVault`/`PenPlot` `ProximityPrompt` | Zatch (`PenController`) |
| | `Window/VaultSection` (`VaultAmountLabel`, `VaultFillBar`, `ClaimBtn`, `DoubleClaimBtn` [`PriceLabel`], `AdRewardBtn`, `VipVaultUpsellBtn` [`PriceLabel`]) | `Frame` | `DoubleClaimBtn`: `SkuId="ProdOffline2x"`, `Surface="VaultCard"`; `VipVaultUpsellBtn`: `SkuId="PassVIP"`, `Surface="VaultCard"`; `AdRewardBtn` (`Visible=false` until ≥2k MAU) | Zatch (`PenController` / `ShopController`) |
| **`Bestiary`** (`30`, `CoreUISafeInsets`, `false`) | `Window/CloseBtn`, `Window/ProgressLabel` (`n/60`), `Window/LayerTabs` (`RooftopsTab`, `BreezeTab`, `CloudSeaTab`, `StormFrontTab`), `Window/LayerRewardBar` | `Frame` | `ProgressLabel.AutoLocalize=false` | Zatch (`BestiaryController`) |
| | `Window/EntryGrid` + `Templates/EntryTemplate` (`CreatureIcon`, `SpeciesLabel`, `MutationPips`, `WeatherStamp`) | `ScrollingFrame` | Locked species use `CreatureIcon.ImageColor3 = Color3.new(0,0,0)` | Zatch (`BestiaryController`) |
| | `Window/OddsInfoBtn` (**text literally `"Info"`**) → `Window/OddsPopup` (`CloseBtn`, `OddsList`, `OddsTotalLabel` = `"100.00%"`) + `Templates/OddsRowTemplate` (`TierLabel`, `PercentLabel`) | `GuiButton` / `Frame` | **PRI-mandatory:** explicit `"Info"` label, ≥2 decimals summing to `100.00%`, updates live for Weather/Group/Co-op/2× Luck | Zatch (`BestiaryController`) |
| **`Shop`** (`30`, `CoreUISafeInsets`, `false`) | `Window/CloseBtn`, `Window/PassesGrid`, `Window/ProductsGrid` + `Templates/PassCardTemplate` (`TitleLabel`, `DescLabel`, `IconImage`, `BuyBtn`, `PriceLabel`, `OwnedBadge`, `GiftBtn`), `Templates/ProductCardTemplate` (`TitleLabel`, `DescLabel`, `IconImage`, `BuyBtn`, `PriceLabel`, `RibbonLabel`) | `Frame` | `Surface="Shop"`; `GiftBtn` & `RibbonLabel` default `Visible=false` (Week-1 ready); reserve `LuckBoostSlot` with attribute `PriGated = true` | Zatch (`ShopController`) |
| | `Window/CodesSection` (`CodeInputBox`, `RedeemBtn`, `CodeStatusLabel`) | `Frame` | Promo codes (`KAIPOCHE`) | Zatch (`ShopController`) |
| **`Streak`** (`30`, `CoreUISafeInsets`, `false`) | `Window/CloseBtn`, `Window/DaysGrid` (`DayCard1`..`DayCard7`, each: `RewardLabel`, `ClaimedCheck`), `Window/ClaimTodayBtn` | `Frame` | Day 7 = Phoenix Kite | Zatch (`StreakController`) |
| **`Settings`** (`30`, `CoreUISafeInsets`, `false`) | `Window/CloseBtn`, `Window/ReduceMotionToggle`, `Window/HapticsToggle`, `Window/SfxVolumeSlider`, `Window/MusicVolumeSlider` | `Frame` | Persisted in `PlayerProfile.settings` | Zatch (`SettingsController`) |
| **`ContextualOffer`** (`35`, `CoreUISafeInsets`, `false`) | `Card` (`OfferIcon`, `OfferTitle`, `OfferBody`, `AmountLabel?`, `BuyBtn` [`PriceLabel`], `AdRewardBtn`, `DismissBtn`) | `Frame` | Rooftop-only non-blocking card (`+4 Pen`, `+50% Carry`, `Cut Shield`, `Starter Pack`, `Kite Storm`, `VIP` full vault, & non-blocking D2 `VaultClaimCard` mode); `Surface="ContextCard"`; instant `DismissBtn` ≥44×44; `AdRewardBtn` hidden until ≥2k MAU | Zatch (`OfferController`) |
| **`Notifications`** (`40`, `CoreUISafeInsets`, `true`) | `ServerBannerFrame` (`BannerLabel`), `DayReturnRibbon` (`RibbonLabel`), `ToastContainer` + `Templates/ToastTemplate` (`ToastLabel`) | `Frame` | **Collision rule:** `ServerBannerFrame` queues while `PechDuel.Enabled == true` so top-center never collides | Zatch (`NotificationController`) |

*(Week-1 reserved `HUD` rail/menu names: `QuestsBtn`, `LeaderboardBtn`, `AscendBtn`.)*

---

## 4. Read-Only Studio MCP Validator (Run After Every UI Build)

Kaif's Claude runs this via `execute_luau` (`datamodel_type: "Edit"`) after building or editing any UI:

```luau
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

local issues = {}

if StarterGui.ScreenOrientation ~= Enum.ScreenOrientation.LandscapeSensor then
	table.insert(issues, "StarterGui.ScreenOrientation must be LandscapeSensor")
end

-- 1. Zero scripts under StarterGui or ReplicatedStorage/UI
for _, root in { StarterGui, ReplicatedStorage:FindFirstChild("UI") } do
	if root then
		for _, d in root:GetDescendants() do
			if d:IsA("LuaSourceContainer") then
				table.insert(issues, "FORBIDDEN SCRIPT: " .. d:GetFullName())
			end
			if d:IsA("CanvasGroup") and d:FindFirstAncestorOfClass("CanvasGroup") then
				table.insert(issues, "NESTED CanvasGroup: " .. d:GetFullName())
			end
		end
	end
end

-- 2. Check ScreenGui metadata + BuyBtn attributes
for name, spec in REQUIRED_GUIS do
	local gui = StarterGui:FindFirstChild(name)
	if not gui or not gui:IsA("ScreenGui") then
		table.insert(issues, "MISSING ScreenGui: " .. name)
		continue
	end
	if gui.ResetOnSpawn then table.insert(issues, name .. ".ResetOnSpawn must be false") end
	if gui.ZIndexBehavior ~= Enum.ZIndexBehavior.Sibling then table.insert(issues, name .. ".ZIndexBehavior must be Sibling") end
	if gui.DisplayOrder ~= spec.order then table.insert(issues, name .. ".DisplayOrder=" .. gui.DisplayOrder .. " expected " .. spec.order) end
	if gui.ScreenInsets ~= spec.insets then table.insert(issues, name .. ".ScreenInsets mismatch") end
	if gui.Enabled ~= spec.enabled then table.insert(issues, name .. ".Enabled=" .. tostring(gui.Enabled) .. " expected " .. tostring(spec.enabled)) end

	for _, d in gui:GetDescendants() do
		if d:GetAttribute("SkuId") ~= nil then
			if not d:GetAttribute("Surface") then
				table.insert(issues, "Missing Surface attribute on SkuId element: " .. d:GetFullName())
			end
			if d:GetAttribute("OpensModal") ~= true then
				local price = d:FindFirstChild("PriceLabel", true)
				if not price or not price:IsA("TextLabel") then
					table.insert(issues, "Missing PriceLabel inside: " .. d:GetFullName())
				elseif price.Text ~= "..." then
					table.insert(issues, "Hardcoded PriceLabel.Text (" .. price.Text .. ") on: " .. price:GetFullName())
				end
			end
		end
		if d:IsA("GuiButton") and d.Name ~= "SkipTapZone" then
			local sz = d:FindFirstChildOfClass("UISizeConstraint")
			local mustConstrain = d.Name == "CloseBtn"
				or d.Name == "DismissBtn"
				or (d.Parent and (d.Parent.Name == "LeftRail" or d.Parent.Name == "TopRight"))
			if mustConstrain and (not sz or sz.MinSize.X < 44 or sz.MinSize.Y < 44) then
				table.insert(issues, "Tap target missing UISizeConstraint MinSize >= 44x44: " .. d:GetFullName())
			elseif sz and (sz.MinSize.X < 44 or sz.MinSize.Y < 44) then
				table.insert(issues, "UISizeConstraint below 44x44 on: " .. d:GetFullName())
			end
		end
	end
end

-- 3. Check Pech buttons >= 80x80 and OddsInfoBtn text == "Info"
local pech = StarterGui:FindFirstChild("PechDuel")
if pech then
	for _, btnName in { "SlackBtn", "PullBtn" } do
		local btn = pech:FindFirstChild(btnName, true)
		local sz = btn and btn:FindFirstChildOfClass("UISizeConstraint")
		if not btn or not sz or sz.MinSize.X < 80 or sz.MinSize.Y < 80 then
			table.insert(issues, "PechDuel/" .. btnName .. " missing UISizeConstraint MinSize >= 80x80")
		end
	end
end
local bestiary = StarterGui:FindFirstChild("Bestiary")
local infoBtn = bestiary and bestiary:FindFirstChild("OddsInfoBtn", true)
if not infoBtn or not infoBtn:IsA("TextButton") or infoBtn.Text ~= "Info" then
	table.insert(issues, 'Bestiary/OddsInfoBtn must be a TextButton with Text == "Info"')
end

return if #issues == 0 then "UI-CONTRACT OK (0 issues)" else table.concat(issues, "\n")
```

---

## 5. Canonical Vocabularies (`SkuId`, `Surface`, StyleSheet Tags & Tokens)

- **Launch `SkuId` keys** *(never use numeric Roblox IDs in UI—`Config/ProductIds.luau` maps keys by `game.GameId`)*:
  - Passes: `PassPenSlots4`, `PassCarry50`, `PassCash2x`, `PassAutoReel`, `PassStringGrowth`, `PassVIP`
  - Dev Products: `ProdStarterPack`, `ProdOffline2x`, `ProdCutShield10m`, `ProdKiteStorm`
  - Reserved Week-1 keys: `ProdLuck2x`, `ProdProSkyBundle` *(Week-1 design note: verify Pass-bundle entitlement strategy before shipping—a Dev Product granting pass perks needs a persistence decision)*, `ProdCashPackS`, `ProdCashPackM`, `ProdCashPackL`, `ProdCashPackXL`, `ProdServer2xCash`
- **`Surface` attribute values** *(sent on Step 1 of `LogFunnelStepEvent("ShopPurchase")`)*: `HudRail`, `UpgradesFooter`, `ContextCard`, `Shop`, `VaultCard`.
- **StyleSheet Tags** *(Kaif defines rules in `ReplicatedStorage/UI/StyleSheets`; Zatch toggles tags only and never overwrites StyleRule-owned visual props)*:
  - Rarity: `.RarityNormal`, `.RarityGold`, `.RarityDiamond`, `.RarityRainbow`, `.RarityAurora`, `.RaritySunlit`, `.RarityShocked`
  - State: `.Owned`, `.Disabled`, `.Pulse`, `.Locked`, `.Selected`, `.Urgent`
- **Shared Palette `$Token`s** *(defined by Kaif on `ReplicatedStorage/UI/StyleSheets/Tokens`; Zatch mirrors rarity colors in 3D mutations)*: `$RarityNormal`, `$RarityGold`, `$RarityDiamond`, `$RarityRainbow`, `$RarityAurora`, `$PrimaryAccent`, `$DangerRed`, `$SafeGreen`.
