# AGENTS.md — flyakite

Rooftop kite-flying incremental + mid-air **Pech** string-cutting PvP game for Roblox (`v4.3` spec locked).
**Team:** Zatch (macOS — systems, networking, monetization backend, **all 3D via Sculta**) · Kaif (Windows — **all UI** and **all 2D art**).
*Note: The earlier `src/` freeze in `docs/plan/LOOP.md` was lifted on 2026-12-09; this file replaces `LOOP.md` as active project guidance.*

## 1. Source-of-Truth Docs & Precedence

- **Design numbers & scope (canonical):** `docs/GAME-PLAN.md` (wins on all game/economy/PvP/store numbers).
- **Monetization playbook:** `docs/MONETIZATION.md`.
- **Roblox Studio & Engine APIs (canonical):** `docs/reference/ROBLOX-STUDIO-GUIDE.md` (wins on late-2026 Roblox API facts).
- **Open decisions & status:** `docs/HUB.md` · **Mac/Windows setup:** `docs/SETUP.md` · **Changelog:** `docs/ARCHIVE.md`.
- **Human Discord mirror (derived):** `docs/discord/*.md` + inline onboarding/build copy in `scripts/sync-discord-docs.mjs`. Always edit canonical `docs/` first, then update `docs/discord/` (and run `node scripts/sync-discord-docs.mjs`) in the same commit.
- **Frozen / historical (DO NOT edit or quote as current):** `docs/plan/GAMEPLAN.md` (frozen v4.3 snapshot), `docs/plan/LOOP.md`, `docs/plan/research/*`, `docs/plan/reviews/*`, `docs/plan/legacy/*`.

## 2. Decision & Markdown Workflow (Neon ↔ Opus 5.5 Peer Protocol)

Applies to **Zatch's sessions** (Kaif's setup may not include Gemini). For any **major** decision or doc edit, pair **Gemini 4 Neon** (web research, primary-source verification, adversarial critique, sims/benchmarks) with **Claude Opus 5.5** (drafting, synthesis, tight editing, independent verification) via your orchestrator (T3 Code: `delegate_task`) until both agree (`SHIP`):
- **What counts as "major":** any change to economy/store/PvP numbers in `docs/GAME-PLAN.md` or `docs/MONETIZATION.md`, any `src/shared/Types.luau` schema change, any new tool/dependency, or any new/rewritten `.md` doc over ~30 lines. Skip the loop for tiny 1–2 line fixes.
- **Disagreements:** Settle with primary sources or sims; escalate unresolved calls to Zatch with both positions. Log settled outcomes as one line in `docs/ARCHIVE.md`.
- **Fallback:** If the peer model is unavailable, complete the pass solo with a fresh self-review and mark the commit/note `"peer review pending"`.

## 3. Non-Negotiable Engineering Guardrails

- **Rojo vs. Roblox Studio MCP:** Git + Rojo owns all code under `src/` (`Server/`, `Shared/`, `Client/`). **NEVER** use Studio MCP (`multi_edit` / `.Source`) to edit Rojo-managed scripts—Rojo is one-way Disk → Studio and will overwrite them. Use Studio MCP only for Studio-owned folders (`Workspace`, `Lighting`, `SoundService`, `ReplicatedStorage/Assets`, visual `StarterGui`) and playtest inspection.
- **Multi-dev Studio safety:** Never run `rojo serve` from two machines into the same live `DEV` Team Create session. Use personal `USER` places for `rojo serve`; upload all Sculta meshes and R15 animations to the shared **Roblox Group**.
- **Cross-platform (Mac + Windows):** Keep LF line endings (`.gitattributes`), **zero symlinks** in Git, and **never commit** `.env`, `.mcp.json`, or `.claude/settings.local.json` (`n4kulr/flyakite` is public).
- **Strict Luau (`src/` only):** Start every `.luau` file in `src/` with `--!strict`. `ModuleScript`s must **never** `return nil` (use `return {}`). Put Blink-generated modules in `src/shared/Generated/` (excluded from StyLua & Selene).
- **Roblox engine rules:**
  - Server owns catches, Pech crossings/duels, RNG rolls, cash, and idempotent `MarketplaceService.ProcessReceipt` (verified against `ProfileStore` `LastSavedData.purchaseIdCache`).
  - Fetch dynamic/regional Robux prices via `MarketplaceService:GetProductInfoAsync` on the **Client** only (`Enum.InfoType.GamePass` / `Product`).
  - Client-render kites, `Beam` strings, and sky creatures from Blink 10–15 Hz snapshots (keeps entities >1024 studs safe from `StreamingEnabled` stream-out).
- **Sculta 3D (`wrong-nebula/sculta`):** Read `.agents/skills/sculta/SKILL.md` before writing `.sculta` scripts. Author `1.0` Sculta unit = `1` stud (Studio Importer: `Scale Unit = Studs`, `Merge Meshes = Disabled`, `Use Imported Pivot = Enabled`, `Anchored = Enabled`). Budgets: creatures 500–1.5k tris, kites <250, props ≤2k. Keep launch creatures `SurfaceAppearance`-free for code-side mutations.

## 4. Commands

```sh
rokit install                               # install pinned rojo, wally, selene, stylua, blink, lune, luau-lsp
rojo plugin install                         # match Studio's Rojo plugin to rokit.toml's Rojo version
stylua --check src                          # format check
selene src                                  # lint check
rojo build -o ci.rbxl                       # verify default.project.json
rojo sourcemap -o sourcemap.json            # generate sourcemap for luau-lsp
rojo serve                                  # live-sync src/ into personal USER place
node scripts/sync-discord-docs.mjs          # sync docs/discord/*.md + onboarding to Discord
```
