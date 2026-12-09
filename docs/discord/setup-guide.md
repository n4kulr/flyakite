# ⚙️ How Our Setup Works (Mac + Windows)

You don't need to memorize every tool—here's the plain-English map of how Zatch (Mac) and Kaif (Windows) work together without ever overwriting each other.

---

## GitHub vs. Roblox Studio Team Create (We Use Both)

They solve completely different halves of the project:

- **GitHub + Rojo (Zatch only) owns all CODE** (`src/`, configs, networking, saving, Sculta `.sculta` files, docs).
  - Why: AI coding agents are way faster and safer on local Git files—real diffs, branches, instant rollbacks, and automatic formatting/type-checking in CI.
- **Roblox Studio Team Create (`DEV - flyakite`) owns 3D & VISUAL UI** (imported Sculta creatures, rooftop map, Lighting, Audio, Kaif's UI built via Claude Design + Claude Desktop/Code + Studio MCP, and **Team Test** together).
  - Kaif **doesn't need Rojo, Rokit, or Git at all**—he builds visual `ScreenGui`s inside `StarterGui` + `ReplicatedStorage/UI` (per `#ui-contract`, zero scripts), and Zatch's Rojo code binds straight to them!

---

## Our 3 Roblox Places (Under **Naeva Studios**, Group ID `4245211`)

We share **Naeva Studios (`4245211`)** (Zatch = Owner, Kaif = Developer) so all uploaded 3D meshes, 2D skins, creature icons, audio, and animations work seamlessly across all 3 places:

1. **`DEV - flyakite`** (`Universe 10782793210` · `Place 90273263878270`) — Team Create ON, API Services ON, Avatar = R15 Only. Shared workshop where Kaif builds all visual UI with Claude + Studio MCP, Zatch imports Sculta 3D + runs `rojo serve` for integration sessions (safe because Zatch is the sole Rojo user!), and both run **Team Test**.
2. **`USER - Zatch`** (`Universe 10782794077` · `Place 95484689597881`) — Optional solo sandbox for unstable code experiments before syncing into `DEV`. (`servePlaceIds` in `default.project.json` is locked to `DEV` + `USER - Zatch` only.)
3. **`PROD - flyakite`** (`Universe 10782794622` · `Place 101881205810927`) — Live public game (API Services **OFF** in Studio; blocked from `rojo serve`). Release flow: open `DEV - flyakite` → **File → Publish to Roblox As** → overwrite `PROD - flyakite`.

**The 2 rules so we never clash:**
- **Kaif's Claude + Studio MCP** modifies **only** `StarterGui/*` and `ReplicatedStorage/UI/*` (**zero scripts**; edit existing `ScreenGui`s in place).
- **Never edit Rojo-managed code** (`Server/`, `Shared/`, `Client/`) inside Studio or via Studio MCP—Rojo overwrites it on next sync.

---

## Quick Tool Overview

- **Roblox Studio MCP (built-in):** Ships inside Studio—open a place → **Assistant** → `⋯` → **Manage MCP Servers** → turn it on and hit **Quick connect** (**Claude Desktop** or **Claude Code** on Windows for Kaif, since Claude Design itself doesn't connect to Studio MCP).
- **Rokit + Rojo (`rokit install` then `rojo plugin install`, Zatch only):** Keeps `rojo`, `stylua`, `selene`, `wally`, `blink`, `lune`, and `luau-lsp` pinned plus the matching Studio plugin.
- **Sculta 3D (`npx -y sculta-3d`):** Zatch-only. Fast Rust/WASM 3D engine that turns clean text scripts into watertight `.glb` creatures/props + 4-view PNG previews in milliseconds.
- **Discord Doc Sync (`node scripts/sync-discord-docs.mjs`):** Zatch runs this whenever we update `docs/discord/*.md` to refresh these channels cleanly. `.mcp.json` and `.env` are gitignored so secrets never leak to GitHub.

*(Full step-by-step checklists are in `#setup-zatch` and `#setup-kaif` under **ONBOARDING**!)*
