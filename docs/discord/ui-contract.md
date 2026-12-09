# 🧩 UI Contract (Kaif Studio MCP ↔ Zatch Code)

This is how Kaif's Claude Design + Roblox Studio MCP UI connects straight into Zatch's Rojo code with **zero script conflicts and zero manual re-wiring**.

**Full machine-readable contract (paste this URL into Claude):**
`https://raw.githubusercontent.com/n4kulr/flyakite/main/docs/UI-CONTRACT.md`

---

## Copy-Paste Starter Prompt for Kaif's Claude (Desktop / Code + Studio MCP)

Paste this whenever you start a UI session in `DEV - flyakite`:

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

## Key Rules at a Glance

- **Zero scripts in `StarterGui`:** Kaif owns visuals, layouts, `StyleSheet` tokens, and motion specs (`Fx`/`Pulse` attributes + `:Hover`/`:Press` transitions). Zatch's `Registry.luau` + `UiFx.luau` handle all live data, button clicks, and pops/pulses!
- **Mobile 6.1" phone fit:** Left rail holds **max 4 buttons** (`Shop`, `StarterPack`, `Upgrades`, `Bestiary`) clear of the bottom-left steer drag zone; `Streak`, `GroupReward`, `Settings`, and `InviteFriend` sit top-right. Pech `SLACK` and `PULL` buttons are **≥80×80 px**.
- **2D Creature Icons (not `ViewportFrame`s):** Zatch drops Sculta 4-view PNGs in `#art-and-ui`; Kaif exports 12 crisp 2D creature icons uploaded under Group **Naeva Studios (`4245211`)**. Locked Bestiary silhouettes come free via black tint!
- **Dynamic Robux Prices:** Every buy button keeps `PriceLabel.Text = "..."` + `SkuId` & `Surface` attributes—Zatch fills live regional prices at runtime so checkout always matches.
- **Compliance baked in:** `Bestiary/OddsInfoBtn` text must literally say **`"Info"`**, and `OddsPopup` shows live probabilities summing to `100.00%`.
- **Self-check after every build:** Claude runs the built-in `execute_luau` validator from Section 4 of `UI-CONTRACT.md` so any missing path, hardcoded price, or accidental script gets caught immediately!
