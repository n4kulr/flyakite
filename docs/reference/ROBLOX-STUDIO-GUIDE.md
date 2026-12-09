# Roblox Studio & Engine Engineering Guide (Late-2026 Verified)

Consolidated technical reference for **Kite Game** (`docs/GAME-PLAN.md` v4.3 — Zatch on macOS + Kaif on Windows, Rojo 7 + Rokit + Wally + Blink + Sculta + Roblox Studio MCP). Every API, property, enum, and tool path below was verified directly against `create.roblox.com` (`2026-12-09`), `MadStudioRoblox/ProfileStore` (`v1.0.3`), `1Axen/Blink` (`v0.18.9`), and `wrong-nebula/sculta` (`v0.4.6`).

---

## 0. Urgent Pre-Day-0 Catches (Read First)

1. ~~**Runtime crash bug in `src/shared/Types.luau:28`:**~~ **Fixed** (`return nil` → `return {}`).
2. ~~**Wrong Wally scope in `wally.toml:12`:**~~ **Fixed** (`lm-loleris/profilestore@1.0.3`).
3. ~~**Non-deterministic boot order in `src/server/init.server.luau` & `src/client/init.client.luau`:**~~ **Fixed** (deterministic `BOOT_ORDER` + alphabetical sort; explicit `$ignoreUnknownInstances: true` added to `default.project.json`).
4. **Roblox Studio MCP changed in April 2026:** The old `Roblox/studio-rust-mcp-server` is **archived/deprecated**. Use **Roblox Studio's native built-in 27-tool MCP server** (`/Applications/RobloxStudio.app/Contents/MacOS/StudioMCP` on macOS; `cmd.exe /c %LOCALAPPDATA%\Roblox\mcp.bat` on Windows).
5. **StreamingEnabled vs. Kite Altitude:** `Workspace.StreamingTargetRadius` defaults to `1024` studs, while Storm Front/Aurora/Space Edge climb to `1600–2600+` studs. **Client-render kites, `Beam` strings, and sky creatures** into a client-created `Folder` in `Workspace` (100% exempt from stream-out) driven by server Blink snapshots.
6. **Late-2026 Roblox Kids & Select 16+ Gate:** New experiences publish to **16+ only** until passing Kids & Select requirements: creator ID verification + 2FA + **full** Content Ratings Questionnaire + `1,000 R$` refundable fee (or 2-month Roblox Plus/Premium sub) + **100 unique plays from highly engaged age-checked 16+ users within 60 days** (or `50,000 R$` refundable Expedited Review). Factor this into the soft launch before targeting ages 9–14.

---

## 1. Studio Explorer Hierarchy (DataModel Folders & Replication)

| Folder / Service | Replicates Server → Client? | Client Writes Replicate Up? | Legacy Scripts Run Here? | Kite Game Ownership & Usage |
|---|---|---|---|---|
| **`Workspace`** | Yes (subject to `StreamingEnabled`) | Physics of network-owned unanchored parts only | `Script` (Server); `LocalScript` only inside `Character` | **Studio-owned:** rooftop map, vaults, pens, `Terrain`/`Clouds`, `CurrentCamera` (local), plus a **client-created** `ClientSkyEntities` folder for kites/creatures/beams. |
| **`ReplicatedStorage`** | Yes (full on join; **never streams out**) | No | `Script` (`RunContext=Client` only); `LocalScript` does **not** run | **Hybrid:** `Shared/` + `Packages/` (**Rojo**); `Assets/` (12 Sculta creatures, 1 kite mesh, VFX, Lighting presets) (**Studio**). **100% public to exploiters** — zero server secrets. |
| **`ServerStorage`** | **No** (server-only) | N/A | **No** (`ModuleScript`s can be `require`d) | **Studio-owned:** unlaunched event maps, server-only prefabs/templates. |
| **`ReplicatedFirst`** | Yes (**replicates first**) | No | `LocalScript` & `RunContext=Client` | Keep empty (or minimal) for instant 0–3 s rooftop FTUE. Adding anything dismisses Roblox's default loader after ~5 s. |
| **`ServerScriptService`** | **No** (server-only) | N/A | `Script` (`Legacy` or `Server`) | **Rojo-owned:** `Server/` (`init.server.luau`, `Systems/`, Blink server, `ProcessReceipt`, Pech, Economy) + `ServerPackages/` (`ProfileStore`). Keep `LoadStringEnabled = false`. |
| **`StarterPlayer`** | Cloned per `Player` | No | Cloned `LocalScript`s run in target | `StarterPlayerScripts/Client` (**Rojo**, persists across respawns); `StarterCharacterScripts` (per-spawn; drop `Animate`/`Health` overrides if needed); optional `StarterHumanoid`; skip `StarterCharacter` so players keep their own R15 avatars. |
| **`StarterGui`** | Cloned to `PlayerGui` | No | `LocalScript`s inside cloned GUIs | **Kaif's UI** (or Fusion mounts into `PlayerGui`). Set **`ResetOnSpawn = false`** and **`ScreenInsets = CoreUISafeInsets`** on every persistent `ScreenGui`. |
| **`StarterPack`** | Cloned to `Backpack` | No | `LocalScript`s inside `Tool`s | **Leave empty** & disable CoreGui Backpack (`StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.Backpack, false)`). Custom flight/reel/Pech controls beat `Tool` UX on mobile. |
| **`Lighting`** | Yes (client overrides stay local) | No | No | **Studio-owned:** Unified Lighting (`LightingStyle = Soft`, `PrioritizeLightingQuality = false` for mobile draw distance), single `Sky`, single `Atmosphere`, `Bloom`/`ColorCorrection`/`SunRays`. |
| **`SoundService`** | Service props replicate | No | No | **Studio-owned:** set **`DefaultListenerLocation = Enum.ListenerLocation.None`** so our custom camera `AudioListener` doesn't double-hear 3D sounds. |
| **`Players`** | Yes (`Player` instances) | No | Inside `PlayerScripts`/`PlayerGui` | Live players, `PlayerAdded`/`PlayerRemoving`, `GetFriendsInServerAsync`, `Attributes` for public stats, `leaderstats`. |
| **`MaterialService`** | Yes | No | No | Pre-authored `MaterialVariant`s for rooftop brick/terracotta and code-side mutations (`Sunlit`, `Shocked`, `Diamond`, `Gold`). |

### Startup Replication Order
1. `ReplicatedFirst` replicates and its client scripts run (do **not** assume `ReplicatedStorage` exists yet).
2. `ReplicatedStorage`, `StarterGui`, `Lighting`, and initial `Workspace` replicate → `game.Loaded` fires.
3. `StarterPlayerScripts` (`LocalScript`s) and `RunContext=Client` scripts in `ReplicatedStorage` run.
4. `Player.Character` spawns → `StarterCharacterScripts` run.

### Core Engine Services (Late-2026 Verified)
- **`RunService` Frame Order:**
  1. `PreRender` *(replaces `RenderStepped`; client-only)* / `BindToRenderStep` — camera + visual kite/string CFrame sync.
  2. `PreAnimation` — before `Animator` runs.
  3. `PreSimulation` *(replaces `Stepped`)* — before physics (and `Motor6D.Transform`).
  4. *(Engine Physics Step)*
  5. `PostSimulation` — immediately after physics.
  6. `Heartbeat` — end of frame (Blink 10–15 Hz send accumulator, server crossing broad-phase, economy ticks, UI/VFX).
- **Input Action System (IAS) — Production / GA (`ContextActionService` is planned for deprecation):**
  - Organize `InputContext`s under `ReplicatedStorage/Inputs` (`RooftopContext`, `FlightContext`, `PechDuelContext`). Toggle `InputContext.Enabled` on CLASH to atomically freeze steering and enable `DuelPull` / `DuelSlack`.
  - `InputAction` (`Bool`, `Direction1D`/`2D`/`3D`, `ViewportPosition`): listen to `Pressed`/`Released`/`StateChanged`, and **poll `:GetState()` per frame** for held analog axes. (`InputAction:Fire()` is deprecated; use `InputBinding:Fire(state)`.)
  - `InputBinding.UIButton` binds mobile `TextButton`/`ImageButton` directly to a `Bool` `InputAction` alongside keyboard/gamepad keys!
  - Pair with `UserInputService` for the custom left-thumb drag steering zone, mouse X (`GetMouseLocation()`), and `PreferredInput` (`Touch` / `KeyboardAndMouse` / `Gamepad` — never rely on `TouchEnabled` alone).
- **Lighting & Dynamic Altitude/Weather Swapping:**
  - `Lighting.Technology` is **deprecated** → use `Lighting.LightingStyle` (`Soft` or `Realistic`) + `PrioritizeLightingQuality = false` (preserves vertical draw distance on mobile so upper-layer rares stay visible from below).
  - Client edits to `Lighting`, `Sky`, `Atmosphere`, `Clouds` (under `Workspace.Terrain`), and post-processing stay **100% local**. Keep **one** persistent `Atmosphere` + post-processing stack and lerp values by altitude `Y` + weather; preload `Sky` presets via `ContentProvider:PreloadAsync` and mask hard cubemap swaps at layer boundaries with a brief `Atmosphere.Haze` cloud-bank pass-through.
- **Modern Audio API (`Sound` / `SoundGroup` discouraged):**
  - Graph: `[2D/Catch] AudioPlayer (use .Asset, NOT deprecated .AssetId) → AudioPitchShifter (Pitch = 2^(semitone/12), range 0.5..2.0) → SfxBus (AudioFader) → MasterBus (AudioFader) → AudioDeviceOutput`.
  - 3D audio: `AudioPlayer → AudioEmitter` (parent **must** be an `Attachment`, `Camera`, or `PVInstance`) heard by client `AudioListener` on `CurrentCamera` → `World3DBus` → `MasterBus`.
  - **Gotcha:** `AudioPlayer.Ended` does **not** fire if `Looping == true` or stopped via `:Stop()`. Pool 2D one-shot `AudioPlayer`s on the client and always stop + destroy `Wire`s cleanly on despawn.
- **Collision Groups (`PhysicsService` / `WorldRoot`):** Legacy `CreateCollisionGroup`/`SetPartCollisionGroup` are deprecated. Register once at edit time or server boot via `workspace:RegisterCollisionGroup(name)` + `workspace:CollisionGroupSetCollidable(a, b, false)` (e.g., disable `"Players"` vs `"Players"` rooftop shoving) and set `part.CollisionGroup = "Players"`.
- **`CollectionService`:** Tag rooftop stations (`LaunchPad`, `CashVault`, `PenPlot`, `GustRibbon`) via Studio's Tag Editor or `inst:AddTag(...)`. Always pair `GetTagged` + `GetInstanceAddedSignal` + `GetInstanceRemovedSignal` (handles both destroy and stream-out).
- **`TweenService:SmoothDamp` (2026 C++ native):** Critically damped spring supporting `number`, `Vector2`, `Vector3`, and **`CFrame`** — ideal for client kinematic kite flight & camera follow.
- **Script Types & `RunContext`:**
  - `Script` supports `RunContext`: `Legacy`, `Server`, `Client`, `Plugin`. **NEVER** put a `RunContext = Client` `Script` inside `StarterPlayerScripts`/`StarterGui`/`StarterPack` (both the template AND every player's clone will execute!).
  - Our repo uses `emitLegacyScripts = true` (`LocalScript` in `StarterPlayerScripts.Client`), which is standard Rojo. Don't flip `emitLegacyScripts = false` unless moving `Client` to `ReplicatedStorage`.
  - **Avoid `Actor` / Parallel Luau for launch** — our 20–30 kite workload runs in <0.2 ms serially, and Actors duplicate `ModuleScript` caches and disallow `require()` while desynchronized.

---

## 2. Roblox Studio MCP + Rojo + Git Workflow (Mac & Windows)

### 2.1 Official Built-In Roblox Studio MCP Server (27 Tools)
- **Setup inside Studio (Zatch macOS & Kaif Windows):**
  1. Open an actual place (not just the Start Page).
  2. Click **Assistant** (top-right) → **`⋯`** → **Manage MCP Servers** → toggle **Enable Studio as MCP server** ON.
  3. Use **Quick connect** (natively supports **Antigravity, Claude Code, Claude Desktop, Cursor, VS Code, Codex CLI, Gemini CLI**), or configure manually:
     - **macOS:** `/Applications/RobloxStudio.app/Contents/MacOS/StudioMCP` (`claude mcp add --transport stdio Roblox_Studio -- /Applications/RobloxStudio.app/Contents/MacOS/StudioMCP`)
     - **Windows:** `cmd.exe` with args `["/c", "%LOCALAPPDATA%\\Roblox\\mcp.bat"]`
  4. Fully **quit & restart** your AI client (check menu bar / system tray) and verify the green connected indicator in Studio + `list_roblox_studios`.
- **Key Tools:**
  - *Inspection & Edits:* `list_roblox_studios` (multi-window `studio_id`), `search_game_tree`, `inspect_instance`, `script_read`, `script_search`, `script_grep`, `multi_edit`, `execute_luau` (`Edit` | `Client` | `Server`), `save_place`.
  - *Automated Playtesting:* `get_studio_state`, `start_stop_play`, `get_console_output`, `screen_capture` (screenshots **and playtest video!**), `character_navigation`, `user_keyboard_input`, `user_mouse_input`, `subagent` (`explore` / `playtest`).
  - *Assets & Open Cloud:* `search_asset`, `insert_asset`, `upload_image`, `store_image`, `generate_material`/`generate_mesh`/`generate_animation`, `http_get` (`create.roblox.com`), `skill` (`rbx-import-asset`, `rbx-permissions`, etc.), and **`open_cloud_invoke`** (zero API keys — uses Studio session + **MCP Permissions** panel, requires a published place).
- **What Built-In MCP CANNOT Do (and Optional Companion):**
  - No multi-client (`Server & Clients`) playtesting, no MicroProfiler / ScriptProfiler captures, no direct Device/Network Simulator toggles, no debugger breakpoints, and no `.rbxm` disk export/import.
  - Optional community supplement if needed: **`@chrrxs/robloxstudio-mcp`** (maintained successor to archived `boshyxd/robloxstudio-mcp`, 51 tools on `127.0.0.1:58741` over WebSocket — adds `multiplayer_playtest`, `capture_micro_profiler`, `capture_script_profiler`, `set_network_profile`, `set_device_simulator`), or its **read-only `@chrrxs/robloxstudio-mcp-inspector`** edition for safe profiling alongside Rojo.

### 2.2 Rojo + Studio MCP Conflict Rules (Non-Negotiable)
- **`rojo serve` is strictly one-way (Disk → Studio).**
  - **FORBIDDEN via Studio MCP:** Calling `multi_edit` or modifying `.Source` on any script under Rojo-managed paths (`ServerScriptService/Server`, `ReplicatedStorage/Shared`, `StarterPlayerScripts/Client`, `Packages`, `ServerPackages`). Rojo will silently overwrite it on next sync or diverge from Git.
  - **ALLOWED via Studio MCP:** Reading scripts/trees, editing **Studio-owned** folders (`Workspace`, `Lighting`, `SoundService`, `ReplicatedStorage/Assets`, `MaterialService`, or `StarterGui` if Kaif authors UI in Studio), running playtests, reading `get_console_output`, and capturing viewport screenshots/video.
- **`$ignoreUnknownInstances` Rule in `default.project.json`:**
  - Nodes **without** `$path` default to `$ignoreUnknownInstances = true` (Studio assets preserved). Nodes **with** `$path` default to `false` (Studio-only children inside them get deleted!).
  - **Never put `$path` directly on a top-level service.** Mount Rojo only on dedicated subfolders (`Shared`, `Packages`, `Server`, `ServerPackages`, `Client`), and set `"servePlaceIds": [<devPlaceId>]` so nobody syncs to the wrong place.
  - Rojo **cannot live-sync `MeshPart.MeshId` or binary Terrain** — Sculta `.glb` imports and maps belong in Studio/Cloud, not synced live through Rojo.
- **Why keep Rojo 7 over Roblox's native Script Sync (GA June 2026):** Script Sync is Studio-first, ignores attributes/tags on scripts, has no `default.project.json` or headless `rojo build`, and lacks clean Wally/Blink/Lune CI integration. Keep **Partially Managed Rojo 7**.

### 2.3 Two-Dev Place Topology (Zatch macOS + Kaif Windows)
Group: **Naeva Studios (`4245211`)** (Zatch = Owner, meets 2FA + ID-verification requirements; Kaif = Developer role `822440679`), owning **3 separate Experiences (Universes)** — because DataStores, Game Passes, and Dev Products are Universe-scoped:
1. **`DEV - flyakite`** (Team Create ON, `Enable Studio Access to API Services = ON`, Avatar = `R15 Only`). Kaif builds all visual UI in `StarterGui/*` and `ReplicatedStorage/UI/*` via Claude Desktop/Code + Studio MCP (no Rojo). Because Zatch is the **sole Rojo user**, Zatch can `rojo serve` directly into `DEV - flyakite` for integration sessions (verify Rojo + Team Create script drafts on Day 0) and run **Team Test** with Kaif.
2. **`USER - Zatch`** (`Enable Studio Access to API Services = ON`) — optional personal sandbox for unstable code experiments. Lock `default.project.json` `"servePlaceIds"` to `DEV` + `USER - Zatch` only.
3. **`PROD - flyakite`** (`Enable Studio Access to API Services = OFF` so Studio can never corrupt live player saves). Release flow: open `DEV - flyakite` → **File → Publish to Roblox As** → overwrite `PROD - flyakite`.
- **Group ownership rule:** Upload all Sculta meshes, 2D kite skins, 12 creature icons, pass/thumb icons, audio, and the **4 player animations** under **Naeva Studios (`4245211`)** (animations only play in experiences owned by the exact same creator/Group).
- **Cross-platform repo hygiene:** `.gitattributes` with `* text=auto eol=lf`, **zero symlinks**, pinned `rokit.toml` (`rojo`, `blink@0.18.9`, `lune`, `stylua`, `selene`, `wally`, `luau-lsp`), and commit `wally.lock` once Wally dependencies are added.

### 2.4 Studio Tools & Testing Workflows (Next Gen Studio UI)
- **Key Panels (`Window` / `Home` / `Script` / `UI` tabs):** Explorer, Properties (`⌘+Shift+P`), Output (`⌘+K`), Command Bar (`⌘+9`), Asset Manager (bulk uploads, nested folders), 3D Importer (`File → Import`), Tag Editor, Collision Groups Editor (`Window → 3D`), Material Manager, Animation Editor (`Avatar` tab — 4 R15 player clips), Style Editor (`UI` tab), Script Profiler (`F9 → ScriptProfiler`), MicroProfiler (`⌘+⌥+F6` Mac / `Ctrl+Alt+F6` Win — target ≤16.67 ms; on phone via `<phone-ip>:1338`), Scene Analysis.
- **Playtesting Modes:**
  - **Test (`F5`)** / **Test Here** (drop straight into Cloud Sea `Y=450` or Storm Front `Y=1000`) / **Run (`F8`)** / **Client-Server Toggle** / **Pause + Step Forward (1/60 s)** (verify 3–4 frame hitstop & 0.5 s CLASH).
  - **Server & Clients (`F7`, 2–3 clients):** Primary testbed for **Pech string-cutting duels**, 4 s third-party immunity, revenge marks, and Sky Squad Wingman escort (+20% within 150 studs).
  - **Device Simulator (`Test → Device Simulator`, graduated out of Beta — enabled by default):** Sits in the viewport top bar with live mid-playtest switching. Test **6.1" phone** + **Entry-level Android** in Landscape with **Calibrated Physical Size** to verify thumb zones, notches, ≥44 px buttons, and ≥80×80 px Pech buttons.
  - **Network Simulator (built right into the Device Simulator top bar):** Save a custom **`Pech Mobile 180ms`** preset (**Inbound `85 ms / 25 ms jitter / 0.40% loss`**, **Outbound `95 ms / 30 ms / 0.50%`**) to verify ≥0.75 s Power Surge sparks + 150 ms lag compensation feel fair.
  - **Player Emulator (`Test → Player Emulator → Enable Test Profile`):** Test Locale, Elongate (+30–50% text stretch for PT-BR/HI/ID), and **Region/Policy flags** (`ArePaidRandomItemsRestricted`) — note: persists even when closed!
  - **Dynamic Price Check (Creator Hub):** Player Emulator does *not* simulate Managed Regional Pricing discounts; use Creator Hub's **Dynamic Price Check** (Price pinned + Location pinned) to verify live `GetProductInfoAsync` UI labels.

---

## 3. 3D Asset Pipeline (Sculta `.glb`), Materials, VFX & UI

### 3.1 Sculta `.glb` → Roblox 3D Importer Exact Settings & Gotchas
Sculta automatically converts Z-up → glTF Y-up `(x, z, -y)`, flips UV V, preserves `pivot(...)` as glTF node `translation`, and emits scalar PBR factors only (no embedded image textures).

- **Recommended Scale Convention:** Keep Sculta at default `units("m")`, author **1.0 Sculta unit = 1.0 Roblox stud** (`1 stud = 0.28 m`), and leave Roblox 3D Importer **`Scale Unit = Studs`** (1:1 exact dimensions, zero `0.28` drift). Save a team **Import Preset** on Day 1:
  - `Import Only As Model = Enabled` · `Anchored = Enabled` · `Set Pivot to Scene Origin = Enabled` · `Scale Unit = Studs` · **`Merge Meshes = Disabled`** (CRITICAL: enabling merges `body`/`wing_L`/`wing_R` into 1 mesh!) · **`Use Imported Pivot = Enabled`** · `Make Double Sided = Disabled`.
- **glTF Hierarchy & `_Node` Quirk:** Unlike `.fbx` (`Model → MeshPart`), `.glb` imports as **`Model → Child Model (per glTF node) → MeshPart (per primitive)`**, and because Sculta names both node and mesh identically (e.g. `"wing_L"`), Studio appends **`_Node`** (`wing_L_Node → wing_L`).
  - **Rule:** Keep **1 material per articulated limb** in Sculta so each limb stays 1 `MeshPart`; either flatten the wrapper `*_Node` `Model` in Studio (confirming `MeshPart.PivotOffset` stays at the wing hinge) or resolve limbs by `FindFirstChild("wing_L", true)`.
- **PBR Factor Gotchas & Code-Side Mutations:**
  - Roblox `SurfaceAppearance` is texture-map-driven (not scalar metallic/roughness) and overrides `MeshPart.Material`/`MaterialVariant`/`Color`.
  - **Best practice for our 12 launch creatures:** Keep creatures **without a `SurfaceAppearance`** — set base `MeshPart.Color` + `Enum.Material` (or `MaterialVariant`) in Studio, and author glowing eyes/cores as separate named Sculta parts set to `Enum.Material.Neon`. Then all 6 code-side mutations (`Gold` = `Foil`, `Diamond` = faceted `MaterialVariant` or `Glass` at `Transparency = 0` [note: **`Glass` refraction is disabled on mobile** and translucent `Glass` occludes Beams/Particles behind it!], `Rainbow` = `Neon` + HSV cycle, `Aurora` = `ForceField` [**requires 0:1 UVs + high-contrast `TextureContent` on `MeshPart`**!], `Sunlit` / `Shocked` = pre-authored `MaterialVariant` in `MaterialService`) work via instant property swaps!
- **Applying Kaif's 50+ 2D Kite Skins on 1 Shared Mesh:**
  - Do a **1-time planar UV unwrap** on the single shared kite mesh → give Kaif the flat square PNG template.
  - **Standard 50+ skins:** Set **`MeshPart.TextureContent = Content.fromUri(assetId)`** (`ReadWrite` at runtime, synchronous, zero yield, lowest VRAM, works with `Material`/`MaterialVariant`). *(Note: any child `SurfaceAppearance` overrides `TextureContent`.)*
  - **Prestige/Hero PBR kites:** `SurfaceAppearance` map properties are `PluginSecurity` (`ReadOnly` at runtime) — either clone pre-authored `SurfaceAppearance` templates from `ReplicatedStorage` (instant) or call `AssetService:CreateSurfaceAppearanceAsync(...)` and cache per skinId on the client. (`EmissiveStrength`/`EmissiveTint` ARE `ReadWrite` at runtime!)
  - **Open Cloud Publish Caveat:** Open Cloud Place Publishing (`PATCH /assets/v1/assets/{placeId}`) does **not** update `SurfaceAppearance` instances — publish PBR updates from Studio (or load cloud Model IDs).

### 3.2 Mobile 60 FPS Budgets, Procedural Animation & VFX
- **Flying Entity Part Properties:** `Anchored = true`, `CanCollide = false`, `CanTouch = false`, `CanQuery = false`, `CastShadow = false`, `DoubleSided = false`, `CollisionFidelity = Box` *(Studio-only)*, `RenderFidelity = Automatic` (<250 High / 250–500 Med / ≥500 Low — keeps distant rares readable), `FluidFidelity = UseCollisionGeometry`.
- **Single-Pass Procedural Animation (`Workspace:BulkMoveTo`):**
  - Drive all 20 kites + 40 flapping creatures (~140–180 anchored `MeshPart`s) client-side on `RunService.PreRender` using pre-computed `restPivotOffset` + `limb.PivotOffset:Inverse()`, writing into reusable `parts[]`/`cframes[]` arrays and calling **`workspace:BulkMoveTo(parts, cframes, Enum.BulkMoveMode.FireCFrameChanged)`** once per frame (throttle distant >350 stud or off-screen creatures to 15–20 Hz).
- **Kite Strings (`Beam`):** Cubic Bézier `P0 = Attachment0.WorldPosition`, `P1 = P0 + Attachment0.WorldAxis * CurveSize0`, `P2 = P3 - Attachment1.WorldAxis * CurveSize1`, `P3 = Attachment1.WorldPosition`. Evaluate that exact Bézier in Luau to pin tangled creature "beads" onto the sagging string! Set `FaceCamera = true`, `Segments = 12–16` (local) / `6–8` (remote), `LightInfluence = 0`, reverse `TextureSpeed` during Reel.
- **VFX & Pooling:**
  - **`Highlight` Limit (2026):** Expanded from 31 → **255**, **but** `Enabled = false` still consumes a slot AND every active highlight adds mobile GPU cost. Maintain a client pool of **12–16 `Highlight`s** dynamically assigned by priority (Pech rival → Revenge target `AlwaysOnTop` → nearby Rainbow/Aurora → nearest Gold/Diamond).
  - **`ParticleEmitter`:** Keep `Enabled = false` and call `emitter:Emit(n)` on the exact audio frame; use `Orientation = VelocityParallel` for Pech orange sparks and Cut Momentum streaks; set **`TimeScale = 0`** during 3–4 frame hitstop to freeze bursts mid-air! Flipbooks ≤1024×1024 (`Custom` / `Grid4x4`, `OneShot`).
  - **`BillboardGui` Pops:** Pre-allocate 24–32 `Attachment`s directly on `Workspace.Terrain` paired with pooled `BillboardGui`s (`Enabled = false` when idle) — zero per-pop `Instance.new`/`Destroy`.

### 3.3 UI System (2026) & Mobile Ergonomics
- **`ScreenGui` Standard:** `ResetOnSpawn = false`, `ZIndexBehavior = Sibling`, `ScreenInsets = CoreUISafeInsets` (use `None` **only** for non-interactive fullscreen scrims/flashes). When projecting 3D world coords into `CoreUISafeInsets` UI via `WorldToViewportPoint`, subtract `GuiService:GetGuiInset()` (or use `WorldToScreenPoint`).
- **Modern Layout & Visual Primitives:**
  - `UIListLayout` + **`UIFlexItem`** (`Grow`/`Shrink`/`Fill`) for responsive bars/rows; `UIGridLayout` for Bestiary (`n/60`) & Pen Slots.
  - `UICorner` (now supports per-corner radii), `UIStroke` (now supports `BorderStrokePosition` + **`StrokeSizingMode = ScaledSize`**), `UIGradient` (now supports **`Type = Conical`** for radial SLACK cooldowns + animated `Offset` shimmer), `UISizeConstraint` (`MinSize = 44×44` standard, **`80×80`** Pech buttons), `UIScale` (pop-in juice without reflow).
  - **`CanvasGroup` Mobile Warning:** Allocates an offscreen GPU render target capped by `QualityLevel` — exceeding the cap renders **completely blank on low-end phones**! Never wrap fullscreen HUDs or nest `CanvasGroup`s, never animate `.Size` (animate `UIScale`/`GroupTransparency`), recycle small cards/toasts, and test at `QualityLevel` 1–3.
- **Roblox UI Styling System (`StyleSheet`, `StyleRule`, `StyleDerive`, `StyleLink`, `$Token`):**
  - Attach 1 `StyleLink` per root `ScreenGui`; assign `CollectionService` tags (`.PrimaryButton`, `.RarityGold`, `.DuelBtn`); supports `:Hover`/`:Press`, `::UICorner`/`::UIStroke` phantoms, native CSS-like transitions (`SetPropertyTransition`), and built-in `@PreferredInputTouch` + **`@ReducedMotionEnabledTrue`** queries!
  - Works seamlessly with **both** Fusion (omit styled properties from Fusion tables since explicit instance properties override `StyleRule`s) and Studio's visual **Style Editor**.
- **`ProximityPrompt` (`Style = Custom`, `Exclusivity = OneGlobally`):** Setting `Style = Custom` **removes built-in mobile tapping** — wire your custom prompt's `GuiButton` (`≥44×44`) to `prompt:InputHoldBegin()` / `prompt:InputHoldEnd()`, set `RequiresLineOfSight = false` on rooftop stations, and swap glyphs from `PromptShown(prompt, inputType)`.
- **Mobile Haptics:** Use `HapticEffect` (`UIClick`, `GameplayCollision`, `GameplayExplosion`) gated by user settings.

---

## 4. Networking, Data Persistence & Server Security

### 4.1 Networking (`UnreliableRemoteEvent` + `buffer` + Blink `v0.18.9`)
- **Remote Primitives:**
  - `RemoteEvent`: reliable, FIFO ordered per event, ~500 req/s client→server throttle. Use for discrete events (Catch, Reel, Reveal, Pech CLASH/Slack/Pull/Resolve, Upgrades, Shop, Vault, Weather).
  - **`UnreliableRemoteEvent`:** unreliable, unordered, **hard 1,000-byte payload cap** (drops silently >1,000 B in prod; warns in Studio). Include a `u16` sequence counter to drop stale packets.
  - `RemoteFunction`: **NEVER call `InvokeClient()` from the server** (exploiters can hang the coroutine forever, disconnect-crash, or throw errors back to server).
- **Blink (`1Axen/Blink`, pin `v0.18.9` in `rokit.toml`):**
  - Compiles `.blink` IDL into `--!strict --!native --!optimize 2` Luau using `buffer` (`readbits`/`writebits`, `readvectorf32x3`).
  - **CRITICAL Transport Difference:** Blink **batches Reliable events** once per `Heartbeat` into 1 buffer, **but fires Unreliable events immediately**! Therefore define **one** batched `KiteStates` unreliable event (`(u16, KiteSnapshot[1..32])`) fired once per 12–15 Hz tick — **never** 1 unreliable fire per kite.
  - **Kite Bandwidth Math:** 13 bytes/kite (`u8 slotId`, `3×i16` pos @ 0.25 stud, `3×i8` angles, `u8` flags) × 30 kites = **~396 bytes/packet** (<1,000 B cap) × 15 Hz = **~5.94 KB/s** per client (well under the 50 KB/s Roblox ceiling).
  - **Built-in NaN Defense:** Blink bounded floats (e.g. `f32(-1..1)`) automatically reject `NaN` and `±Inf`; *unbounded* `f32`/`f64`/`vector` do **not** — always bound client inputs in `.blink`! Avoid `SingleSync`/`ManySync` handlers (use `SingleAsync`/`ManyAsync` or `Polling`).
- **State Replication Split:**
  - **`Player` `Attributes`:** Public scalar stats (`Cash`, `CashPerSec`, `StringLevel`, `CarryCount`, `CarryCap`, `ShieldUntil`, `RevengeTargetUserId`, `EquippedKite`, `InPech`) + world state on `ReplicatedStorage` (`ActiveWeather`, `WeatherEndsAt`). *(Note: Attributes and `RemoteEvent`s are **not** ordered relative to each other!)*
  - **`ValueBase`:** **ONLY** the 1–2 columns inside `player.leaderstats`.
  - **Blink Reliable Events:** Private/nested data (Pen list, carried hauls, Bestiary `n/60`, codes, Vault preview, Pech duel telemetry).
- **Client Prediction & 150 ms Pech Lag Compensation:**
  - Share a pure deterministic `FlightSim.luau` module; client predicts locally at 60 Hz while server integrates authoritative position from validated inputs (`steerX ∈ [-1, 1]`, `buttonMask`) and clamps `pos.Y <= maxAltitude(stringLevel)`.
  - For Pech Power Surge / Slack: server stores `surgeStartTime` & `surgeEndTime` (`workspace:GetServerTimeNow()`). On `PechSlack`, compute `halfRtt = math.clamp(defender:GetNetworkPing() * 0.5, 0, 0.150)` and allow counter if `attacker.isSurging` or `(tNow - attacker.surgeEndTime) <= math.min(0.15, halfRtt + 0.05)` while enforcing the 1.2 s Slack cooldown strictly on `tNow`.

### 4.2 Data Persistence (`DataStoreService` + `ProfileStore`)
- **2026 `DataStoreService` Quotas:**
  - **6-second per-key cooldown is RETIRED** — replaced by per-key rolling 60 s throughput: **4 MB/min write**, **25 MB/min read** (1 KB minimum rounding per request). Max key size = **4 MB** JSON (`500 MB + 1 MB × lifetime users` experience storage).
  - Per-server request budgets/min: `StandardRead/Write = 60 + 40 × players`, `OrderedWrite = 30 + 5 × players`, `OrderedList = 5 + 2 × players`. `UpdateAsync` consumes **both** Read & Write. `GetAsync` caches 4 s per DataStore instance.
- **`ProfileStore` (`lm-loleris/profilestore@1.0.3`):**
  - Core flow: `ProfileStore.New("PlayerData", TEMPLATE)` → `PlayerStore:StartSessionAsync("Player_" .. userId, { Cancel = ... })` (never `Steal = true` in prod; kick if `nil`) → `profile:AddUserId(userId)` (GDPR RTBF) → run ordered `PlayerProfile.version` migrations → `profile:Reconcile()`.
  - Hooks: `profile.OnLastSave(reason)` (stamp `vaultLastTime = os.time()` + apply combat-log penalty when `reason ~= "Shutdown"`), `profile.OnSessionEnd` (clear cache & kick — too late to write `profile.Data`!), `profile:EndSession()` on `PlayerRemoving`.
  - **Offline Studio:** Use `PlayerStore.Mock` when offline; **do not** register a duplicate `BindToClose` for `EndSession()` (`ProfileStore` registers its own automatically).
  - **Cross-server gifting (Week 1):** `PlayerStore:MessageAsync(key, msg)` + `profile:MessageHandler(fn)`.
- **`OrderedDataStore` (Week-1 Cut Leaderboard):** Rotate store name weekly (`WeeklyCuts_2026_W51`), poll Top 50 every 60–90 s per server, flush player deltas every 2–3 min + `PlayerRemoving`. Skip `MemoryStoreService` for launch/Week 1.

### 4.3 Server Security & Anti-Exploit Checklist
- Exploiters can decompile everything in `ReplicatedStorage`/`StarterGui`/`StarterPlayer`, spoof any remote args (`NaN`, `±Inf`, cyclic tables), and fly/teleport any part they have NetworkOwnership of. Keep all rolls, Pech logic, economy math, codes, and receipts inside `ServerScriptService`.
- **Every Client → Server remote:** Per-player token bucket rate-limiter + `math.isfinite(x)` (2026 Luau built-in; catches `NaN`/`±Inf` which bypass `x < min or x > max`!) + integer/range/string-allowlist validation.
- **Crossing Detection (Zero `.Touched`):** Broad-phase (both active, `Y > 420`, not in Pech/4 s immunity/3 s border grace/checkout shield, not friends via cached `GetFriendsInServerAsync`, not on 60 s re-attack cooldown, shield check with revenge-target break exception, 3D AABB overlap) → narrow-phase 3D segment-to-segment closest distance (`s, t ∈ [0.05, 1]`, crossing `Y > 420`).
- **Anti-Combat-Log:** Hook `Players.PlayerRemoving`, `player.CharacterRemoving`, `humanoid.Died`, AND `profile.OnLastSave(reason ~= "Shutdown")` with an idempotent `duel.resolved` flag — drops full haul to opponent during Pech or within 3 s of crossing.
- **Staging vs. Prod IDs & Settings:** Separate Group Universes (`DEV`/`STAGING` vs `PROD`), `ProductIds.luau` switched on `game.GameId`. Studio Security: `Allow HTTP = OFF`, `Allow Third Party Sales = OFF`, `Allow Third Party Teleports = OFF`, `Enable Studio Access to API Services = ON (Staging) / OFF (Prod)`, `Workspace.RejectCharacterDeletions = Enabled`, `Workspace.SignalBehavior = Deferred`, Avatar = **R15 Only** + clamped scale.
- **Localization (PT-BR / HI / ID):** All 3 are officially supported by Roblox Automatic Translation. Enable ATC + Automatic Cleanup, set **`GuiObject.AutoLocalize = false`** on dynamic numbers/timers/usernames, and lock `"KAI PO CHE!"` as a manual entry.

---

## 5. Monetization, Policy, Social, Analytics & Creator Hub APIs

### 5.1 `MarketplaceService`
- **Passes:** On join, `task.spawn` all 6 `UserOwnsGamePassAsync(userId, passId)` checks concurrently (engine auto-batches). Listen to `PromptGamePassPurchaseFinished` **on Server ONLY** for grants. Never permanently save pass ownership into `ProfileStore` (keeps compatibility with refunds & Dec 2026 Pass Free Trials; keep Free Trials OFF at launch, or check `GetPassOwnershipAsync(player, passId).Owned`).
- **Developer Products & `ProcessReceipt`:**
  - Assign **`MarketplaceService.ProcessReceipt` ONCE** globally on the server (stick with `ProcessReceipt` over `BindReceiptHandler` because `ProcessReceipt` exposes `receiptInfo.ProductPurchaseChannel`, needed for `Enum.ProductPurchaseChannel.AdReward`).
  - **Idempotent `ProfileStore` pattern:** Store a rolling 100-entry `profile.Data.purchaseIdCache`. On receipt: verify `profile:IsActive()` + compliance gates (`PolicyService`, `!hasStarterPack`) → if `PurchaseId` not in cache, `pcall(grant)` and append → call `profile:Save()` and yield on `profile.OnAfterSave:Wait()` until `PurchaseId` appears in **`profile.LastSavedData.purchaseIdCache`** → ONLY THEN return `Enum.ProductPurchaseDecision.PurchaseGranted` (else `NotProcessedYet`).
- **Dynamic & Regional Pricing:**
  - Call **`MarketplaceService:GetProductInfoAsync(id, Enum.InfoType.GamePass | Enum.InfoType.Product)`** *(note: singular `GamePass`! `GetProductInfo` is deprecated)* **strictly on the CLIENT** for UI price labels — server calls lack local player context and return global base prices instead of Regional Pricing / Price Optimization / Roblox Plus discounts! Display `info.PriceInRobux`.
  - **Verified Anti-Arbitrage API (Week-1 Gifting):** `MarketplaceService:GetUsersPriceLevelsAsync(userIds: { number })` returns `{ { UserId: number, PriceLevel: number } }` (`1..1000`, `1000` = global price). Never cache across sessions; require `senderPriceLevel >= recipientPriceLevel`.
- **Paid Private Servers:** Detect via `game.PrivateServerId ~= "" and game.PrivateServerOwnerId ~= 0`. Prompt in-game via `MarketplaceService:PromptVIPServerPurchase(player)`. **Lock `99 R$/mo` before launch** — changing price later cancels all active subscriptions!

### 5.2 `PolicyService` (Paid Random Items Compliance)
- Call `PolicyService:GetPolicyInfoForPlayerAsync(player)` **once on Server `PlayerAdded`** (3-retry `pcall`), cache per session, **fail-closed** (`ArePaidRandomItemsRestricted = true`, `AreAdsAllowed = false`).
- For First Saturday's **`2× Luck` in-game-only Dev Product**: hide UI, block gift recipients, **and** block inside `ProcessReceipt` when `ArePaidRandomItemsRestricted == true`; show live 100%-sum odds behind a button explicitly labeled **`"Info"`** or **`"Details"`** (bare `(i)` icon fails!). Test via **Studio → Test → Player Emulator**.

### 5.3 `SocialService`, Friends & Groups (Sky Squad & Group Reward)
- **Invites:** Check `SocialService:CanSendGameInviteAsync(player)` → call `SocialService:PromptGameInvite(player, opts)` with `ExperienceInviteOptions` (`PromptMessage`, `InviteMessageId` from Creator Hub, `LaunchData` ≤200 chars). **Caveat:** `GameInvitePromptClosed`'s `recipientIds` is always empty `{}` — never grant rewards on close!
- **Referrals:** Read `Player:GetJoinData().ReferredByPlayerId` on Server `PlayerAdded` (persist `profile.Data.referredBy` so invitee triggers referral Tailwind once only). Note `LaunchData` can arrive a few seconds after join (poll up to ~10 s) and is untrusted.
- **Friends (No Friendly Fire + Wingman + `+10%/friend`):** Use **`Player:GetFriendsInServerAsync()`** (2026 fast path) and **`Player:IsFriendsWithAsync(userId)`** (`IsFriendsWith` is deprecated). Cache symmetric friend matrix on Server `PlayerAdded` for zero-yield Pech checks.
- **Group Join Reward:** Use **`Player:IsInGroupAsync(GROUP_ID)`** on join (`IsInGroup` is deprecated) + client **`GroupService:PromptJoinAsync(GROUP_ID)`** for an in-game join modal. **Cache gotcha:** `PromptJoinAsync` clears only the *client's* `IsInGroupAsync` cache, not the server's — if claiming immediately mid-session after `Joined`, verify server-side via uncached `GroupService:GetGroupsAsync(player.UserId)`.

### 5.4 `AnalyticsService`, `ConfigService` & `AdService`
- **`AnalyticsService` (Server-only; no-ops in Studio — test in live private place → `View Events`):**
  - Global rate limit: `120 + 20 × CCU` calls/min. Custom field keys MUST be `Enum.AnalyticsCustomFieldKeys.CustomField01/02/03.Name` with **string values** (max 8,000 unique tuples).
  - `LogOnboardingFunnelStepEvent(player, step, stepName?, customFields?)` (guard duplicates with profile flags; custom fields apply from Step 1 only).
  - `LogFunnelStepEvent(player, "ShopPurchase", guid, step, stepName?, customFields?)` (max 10 funnels; pass `itemSKU` + `surface` on Step 1).
  - `LogEconomyEvent(player, flowType, "Cash", positiveAmount, endingBalance, transactionTypeName, itemSku?, customFields?)` (`amount` always positive).
  - `LogCustomEvent(player, eventName, value?, customFields?)` (max 100 unique event names).
  - **Verified Personalization API:** `AnalyticsService:GetPlayerSegmentsAsync(player)` (Server-only, cached per session, never throws on missing data → returns `HasData = false` + 8 typed Enums including `ActivePayerStatus` and `PlatformSpenderStatus == Active` [≥$9.99/60d]).
- **`ConfigService` (Experiments, Server-only):**
  - `ConfigService:GetConfigForPlayerAsync(player)` → `snapshot:GetValue(key)`. **CRITICAL:** Call `GetValue(key)` **only when the player reaches the tested surface** (first call enrolls them; never call blindly on `PlayerAdded`!). Use `SetTestingValue` / staged Configs for Studio testing.
- **`AdService` (Rewarded Video, post-launch ≥2,000 MAU):**
  - Client: call `AdService:GetAdAvailabilityNowAsync(Enum.AdFormat.RewardedVideo)` **right before showing** the rooftop card (1 check = 1 ad play), and `RegisterAdOpportunityAsync(guiButton, placementId)` to track Opt-In Rate.
  - Server: `local reward = AdService:CreateAdRewardFromDevProductId(devProductId)` → `AdService:ShowRewardedVideoAdAsync(player, reward, placementId)`.
  - **Grant ONLY inside `ProcessReceipt`** when `receiptInfo.ProductPurchaseChannel == Enum.ProductPurchaseChannel.AdReward` (never from `ShowAdResult.ShowCompleted`!). Studio does not render mock ads — wrap with an `IsStudio()` test hook.

### 5.5 Creator Hub Launch Sequence Checklist
1. **Day 0–1:** Group Owner 2FA + ID Verification → Create **Group** (`100 R$`, grant `Manage share links`) → Publish private **DEV/STAGING** + **PROD** Universes under Group → `Enable Studio Access to API Services = ON` on Staging only.
2. **Day 3–4:** Create 6 Passes (Managed Pricing ON, Free Trials OFF) + 4 Dev Products (Managed Pricing ON; keep `Starter Pack` & `2× Offline Claim` **Unlisted** on web Store tab so they can't be bought out of context) → run **Dynamic Price Check** (Price + Location pinned) to verify dynamic client pricing.
3. **Day 5–6:** Create Sky Squad **Notification String** (`Engagement → Notifications`) → verify `AnalyticsService` events in live private playtest (`View Events`) → verify `PolicyService` in Studio **Player Emulator**.
4. **Day 7:** Complete **FULL Content Ratings Questionnaire** (avoid quick 16+-only checkbox) → satisfy **Kids & Select** (`1,000 R$` refundable fee or 2-mo Plus/Premium + track 100 engaged 16+ plays in `Manage Audience`) → enable **Paid Private Server (`99 R$/mo`)** → upload `512×512` Icon + **5 Active Thumbnails** (Thumbnail Personalization ON; don't edit for ≥7 days) → create per-channel **Share Links** (35% Audience Expansion).
5. **Post-Launch:** Day +1 Referral Rewards Banner → Thu before 1st Sat **Experience Event** ("Wild Winds" + Aurora + `2× Luck` gated Dev Product) → ≥100 DAU Benchmarks → ≥2,000 MAU Rewarded Video (`Exclude likely spenders = ON`).
