# 🧰 Roblox Studio Cheat Sheet (Human Edition)

Plain-English guide to how Roblox Studio's folders, tools, Sculta 3D imports, and Studio MCP work for our project. *(Full late-2026 API signatures & code snippets live in `docs/reference/ROBLOX-STUDIO-GUIDE.md` in GitHub for AI agents and deep coding.)*

---

## 1. Studio Explorer Folders (Where Everything Lives)

Think of Roblox Studio's Explorer as two sides: **Server-only (safe from exploiters)** vs. **Replicated to every player (public)**.

- **`ServerScriptService`** *(Server-only, Rojo-owned)* — All real game logic: catching, Pech duels, cash/economy, `ProfileStore` saving, `ProcessReceipt` purchases, codes. Exploiters can never see inside here.
- **`ServerStorage`** *(Server-only, Studio-owned)* — Unlaunched maps, future event props, server-only templates.
- **`ReplicatedStorage`** *(Public to all clients, Hybrid)*
  - `Shared/` (**Rojo**) — Shared `Types`, `Config`, Blink networking, shared utilities *(plus `Packages/` on Day 3 when Wally deps land)*. Never put secrets here.
  - `Assets/` (**Studio**) — Our 12 Sculta creatures, shared kite mesh, VFX, skyboxes.
- **`Workspace`** *(Public, Studio-owned)* — The sunset rooftop map, pens, vaults, `Terrain`/`Clouds`, and each player's local `CurrentCamera`.
  - *Important altitude trick:* Roblox streams out server parts beyond ~1024 studs, but our kites climb to 1600–2600+ studs! So we **render kites, strings, and sky creatures on the client** (from fast 15 Hz server updates)—client-created objects never stream out and feel buttery smooth at 60 FPS!
- **`StarterPlayer`** — `StarterPlayerScripts/Client` (**Rojo**) boots our client code once per session. Skip `StarterCharacter` (so players keep their own R15 avatars) and leave `StarterPack` **empty** (no clunky Roblox `Tool` hotbar on mobile).
- **`StarterGui`** — Kaif's UI screens (or Fusion mounts into `PlayerGui`). Always set **`ResetOnSpawn = false`** and **`ScreenInsets = CoreUISafeInsets`** so respawns don't wipe HUD state and notches/topbar buttons never cover controls.
- **`Lighting` & `SoundService`** *(Studio-owned)* — Use Unified Lighting (`Soft` + `PrioritizeLightingQuality = false` so mobile keeps long vertical view distance) and modern Audio API (`AudioPlayer` + `AudioPitchShifter` + `AudioFader` buses; set `DefaultListenerLocation = None` so our custom camera listener doesn't double-play 3D audio).

---

## 2. How Studio MCP + Rojo + Team Create Work Together

- **Built-in Roblox Studio MCP:** Ships inside Studio now (27 tools—can inspect trees, run edit/play Luau, capture viewport screenshots & playtest video, read Output logs, and even call Open Cloud APIs without copying API keys).
- **The 3 Golden Rules:**
  1. **Code edits happen in Git/Rojo (Zatch only), NEVER in Studio MCP** — Rojo overwrites Studio edits on next sync.
  2. **Kaif's UI (`StarterGui/*` + `ReplicatedStorage/UI/*`) happens via Claude Desktop/Code + Studio MCP in `DEV - flyakite`** — zero scripts inside `StarterGui`, following `#ui-contract`, protected by `$ignoreUnknownInstances: true`.
  3. **Zatch runs `rojo serve` into `DEV - flyakite` for integration** (keeping `USER - Zatch` for unstable sandbox tests) and publishes to `PROD - flyakite` via `DEV` → **File → Publish to Roblox As**.

---

## 3. 3D Assets (Sculta → Studio), Mutations & Mobile 60 FPS

- **Importing Sculta `.glb` models into Studio (Day 1 Preset):**
  - Author `1.0` Sculta unit = `1.0` Roblox stud and set Studio 3D Importer **`Scale Unit = Studs`** (exact 1:1 size, zero float drift).
  - Lock these in a saved Import Preset: **`Import Only As Model = ON`**, **`Anchored = ON`**, **`Use Imported Pivot = ON`**, and **`Merge Meshes = OFF`** (so `body`, `wing_L`, and `wing_R` stay separate parts with their wing hinges intact!).
  - *Quirk to expect:* glTF imports wrap each part in a `*_Node` child Model (`wing_L_Node → wing_L`), which is totally normal—just keep 1 material per limb in Sculta.
- **Keep launch creatures `SurfaceAppearance`-free:** Color them directly with `MeshPart.Color` + `Material`/`MaterialVariant` (plus separate `Neon` parts for glowing eyes/cores). That way all 6 code-side mutations (`Gold`, `Diamond`, `Rainbow`, `Aurora`, `Sunlit`, `Shocked`) swap instantly in code without fighting PBR textures!
- **Kaif's 50+ 2D Kite Skins:** We do **one** quick flat UV unwrap on the single shared kite mesh, hand Kaif the square PNG template, and swap skins at runtime in 1 line (`MeshPart.TextureContent`)!
- **Mobile 60 FPS Guardrails:**
  - All flying kites & creatures: `Anchored = true`, `CanCollide/CanTouch/CanQuery/CastShadow = false`, `CollisionFidelity = Box`, animated together in one `Workspace:BulkMoveTo` call per frame.
  - Keep `Highlight`s in a small pool of 12–16 (even though the cap is 255, too many tank cheap phones).
  - Keep `CanvasGroup`s small and static-sized (huge or nested ones turn **invisible** on low-end Android phones!).
  - Use Roblox's **UI Styling System** (`StyleSheet` + `$Token`s + `@PreferredInputTouch` + `@ReducedMotionEnabledTrue`) and **Input Action System** (`InputContext`s for Rooftop / Flight / Pech) so controls and themes stay clean across phone, PC, and gamepad.

---

## 4. Playtesting Tools & Launch Gotchas

- **`Server & Clients (F7)` (2–3 local windows):** How we test **Pech string-cutting duels**, 3rd-party immunity, revenge marks, and Sky Squad Wingman proximity locally.
- **Device Simulator + Network Simulator (`Test → Device Simulator`, already enabled by default):** Test on a **6.1" phone** and **Entry-Level Android** in Landscape with **Physical Size** calibrated (check thumb zones, max 4 left-rail buttons, ≥44 px taps, ≥80×80 px Pech buttons) and a **180 ms mobile lag preset** right in the viewport top bar.
- **Player Emulator (`Test → Player Emulator`):** Test **Brazil/UK/EU restricted policy** (`ArePaidRandomItemsRestricted`) for First Saturday's `2× Luck` + **Elongate** text stretch for Portuguese/Hindi/Indonesian UI!
- **Dynamic Price Check (Creator Hub):** Player Emulator doesn't show Regional Pricing discounts—use Creator Hub's Dynamic Price Check before launch to verify every price label updates live via client `GetProductInfoAsync`.
- **⚠️ HUGE Late-2026 Launch Gate (Roblox Kids & Select):**
  - New Roblox experiences publish to **16+ only** until they pass Kids & Select: Group Owner 2FA + Gov ID + **full** Content Ratings Questionnaire + `1,000 R$` refundable publishing fee (or 2-month Roblox Plus/Premium) + **100 unique plays from highly engaged age-checked 16+ users within 60 days** (or `50,000 R$` refundable Expedited Review). Plan our soft launch around clearing this gate before pushing hard to 9–14 players!
- **Remember when testing Analytics & Ads:** `AnalyticsService` calls do nothing in Studio (test in a live private server → Creator Hub `View Events`), and `AdService` doesn't render mock ads in Studio.
