# ⚙️ How Our Setup Works (Mac + Windows)

You don't need to memorize every tool—here's the plain-English map of how Zatch (Mac) and Kaif (Windows) work together without ever overwriting each other.

---

## GitHub vs. Roblox Studio Team Create (We Use Both)

They solve completely different halves of the project:

- **GitHub + Rojo owns all CODE** (`src/`, configs, networking, saving, Sculta `.sculta` files, docs).
  - Why: AI coding agents (Claude / Antigravity / Cursor) are way faster and safer on local Git files—you get real diffs, branches, instant rollbacks, and automatic formatting/linting.
- **Roblox Studio Team Create (`DEV` place) owns 3D & VISUALS** (imported Sculta creatures, rooftop map, Lighting, Audio, Studio-built UI, and testing together via **Team Test**).
  - Why: `.rbxl` files are binary and can't merge in Git, and Rojo can't live-sync 3D mesh geometry anyway.
- **Kaif's UI (`StarterGui`) works either way:** If Kaif codes UI (like Fusion), it lives in GitHub. If Kaif builds UI visually inside Roblox Studio, it lives safely in `StarterGui`—our `default.project.json` tells Rojo to **never** touch Studio-owned folders.

---

## Our 4 Roblox Places (Under 1 Shared Group)

We create **one Roblox Group** (Zatch = Owner, Kaif = Developer) so we share all uploaded 3D meshes, skins, audio, and animations cleanly. Under that Group, we keep **separate Experiences** (because DataStores and Game Passes are shared per Experience):

1. **`DEV - KiteGame`** — Team Create ON, API Services ON. Shared workshop for map assembly, 3D imports, Lighting/Audio, visual UI, and **Team Test** playtesting together.
2. **`USER - Zatch`** & **`USER - Kaif`** — Personal copies (`File → Publish As`) for daily coding with `rojo serve`.
3. **`PROD - KiteGame`** — Live public game (API Services **OFF** in Studio so nobody can accidentally mess with real player saves).

**The #1 rule so we never clash:**
- **Never run `rojo serve` from two computers into the same live `DEV` Team Create session at the same time**—scripts will overwrite each other. Code in your own `USER` place, push to GitHub, and sync `main` into `DEV`.

---

## Quick Tool Overview

- **Roblox Studio MCP (built-in):** Roblox Studio ships its own native MCP server now—just open a place → **Assistant** → `⋯` → **Manage MCP Servers** → turn it on and hit **Quick connect** (works for Claude Code, Antigravity, Cursor, VS Code on both Mac & Windows).
  - *Rule:* Never let Studio MCP edit Rojo-managed code (`Server/`, `Shared/`, `Client/`). Use it for inspecting the scene, tweaking `Workspace`/`Lighting`/`SoundService`, and running playtests!
- **Rokit + Rojo (`rokit install` then `rojo plugin install`):** Gives Mac and Windows the exact same versions of `rojo`, `stylua`, `selene`, `wally`, `blink`, `lune`, and `luau-lsp`, plus the exact matching Rojo Studio plugin. Always keep `.gitattributes` LF line endings and **never use symlinks** (breaks Windows).
- **Sculta 3D (`npx -y sculta-3d`):** Zatch-only. Fast Rust/WASM 3D engine that turns clean text scripts into watertight `.glb` creatures/props + 4-view PNG previews in milliseconds.
- **Discord Doc Sync (`node scripts/sync-discord-docs.mjs`):** Zatch runs this whenever we update `docs/discord/*.md` to refresh these channels cleanly. `.mcp.json` and `.env` are gitignored so secrets never leak to GitHub.

*(Full step-by-step checklists are in `#setup-zatch` and `#setup-kaif` under **ONBOARDING**!)*
