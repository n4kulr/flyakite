# Team Setup & Onboarding Guide (Zatch — macOS · Kaif — Windows)

Single reference for every tool, repo rule, and MCP integration configured for **flyakite**. Keep this updated whenever we add a tool so both machines stay in sync.

---

## 1. Who Needs What

| Tool | Zatch (macOS — Systems + 3D) | Kaif (Windows — UI + 2D Art) |
|---|---|---|
| **Git + GitHub** (`n4kulr/flyakite`) | Required | Required |
| **Roblox Studio** (latest) | Required | Required |
| **Roblox Group + Team Create (`DEV`)** | Required (Owner) | Required (Developer role) |
| **Roblox Studio MCP (built-in)** | Required | Recommended (if using Claude / Cursor / Antigravity with Studio) |
| **Rokit + Rojo + StyLua + Selene** | Required | Required if coding UI (e.g. Fusion); optional if authoring UI visually in `StarterGui` |
| **Node.js 18+** (v22 on Zatch's Mac) | Required (for Sculta & Discord MCP) | Optional (only if running Sculta or Discord MCP locally) |
| **Sculta 3D (`sculta-3d`)** | Required (all 3D models) | Not needed (Zatch owns all 3D) |
| **Discord MCP (`@quadslab.io/discord-mcp`)** | Configured (for syncing `docs/` → Discord) | Not needed (just read the Discord channels) |

---

## 2. Git & GitHub Repo Setup (Both OSes)

Repo: `https://github.com/n4kulr/flyakite`

```sh
git clone https://github.com/n4kulr/flyakite.git
cd flyakite
```

**Cross-platform rules (enforced automatically):**
- `.gitattributes` forces **LF line endings** (`* text=auto eol=lf`) and marks `.png`/`.glb`/`.rbxl`/audio as `binary` so Windows CRLF never breaks StyLua or corrupts assets.
- **No symlinks** in Git (unreliable on Windows).
- **Never commit secrets or local MCP configs:** `.env`, `.mcp.json`, and `.claude/settings.local.json` are all in `.gitignore`.

---

## 3. Roblox Toolchain (`Rokit` + `Rojo` + `StyLua` + `Selene` + `Wally`)

Install **Rokit** (toolchain manager — reads `rokit.toml` so Mac and Windows run identical versions):
- **macOS:** `curl -sSf https://raw.githubusercontent.com/rojo-rbx/rokit/main/scripts/install.sh | bash` (or `brew install rokit`)
- **Windows (PowerShell):** `irm https://raw.githubusercontent.com/rojo-rbx/rokit/main/scripts/install.ps1 | iex`

Then inside `flyakite/`:
```sh
rokit install
rojo plugin install
```
This installs `rojo`, `wally`, `selene`, `stylua`, `blink`, `lune`, and `luau-lsp` pinned in `rokit.toml`, and installs the exact matching Rojo plugin into Roblox Studio (don't install a mismatched version from the Creator Store).

**Local checks before pushing:**
```sh
stylua --check src
selene src
rojo build -o ci.rbxl
```

---

## 4. Roblox Studio Collaboration & Place Topology (CRITICAL)

We use **GitHub + Rojo for code** and **Roblox Team Create for 3D maps, models, lighting, audio, and shared testing**:

1. **One Roblox Group** owns all experiences and uploaded assets (meshes, skins, audio, and the 4 R15 animations — animations only play in games owned by the same Group).
2. **Separate Experiences (Universes) under the Group:**
   - **`DEV - KiteGame`** — Team Create ON (`Enable Studio Access to API Services = ON`). Used for map assembly, imported Sculta creatures, Lighting, Audio, Studio UI prototyping, and **Team Test** together.
   - **`USER - Zatch`** and **`USER - Kaif`** — personal copies made via **File → Publish As**. Run `rojo serve` against **your own `USER` place only**.
   - **`PROD - KiteGame`** — live game (`Enable Studio Access to API Services = OFF` so Studio never touches live player DataStores).
3. **Golden rules:**
   - **Never run `rojo serve` from two machines into the same live Team Create session** (scripts overwrite each other).
   - **Never edit Rojo-managed scripts** (`ServerScriptService/Server`, `ReplicatedStorage/Shared`, `StarterPlayerScripts/Client`) directly in Studio or via Studio MCP — Rojo is one-way Disk → Studio and will overwrite them.
   - `default.project.json` sets `"$ignoreUnknownInstances": true` on top-level services, so Rojo will **never** touch Studio-placed 3D assets (`ReplicatedStorage/Assets`), `Workspace`, `Lighting`, `SoundService`, or `StarterGui`.

---

## 5. Built-In Roblox Studio MCP Setup (Both OSes)

Roblox Studio now ships a **native built-in 27-tool MCP server** (do **not** install the archived `Roblox/studio-rust-mcp-server`).

1. Update to the latest Roblox Studio and **open a place** (not just the Start Page).
2. Click **Assistant** (top-right) → **`⋯`** → **Manage MCP Servers** → toggle **Enable Studio as MCP server** ON.
3. Click **Quick connect** and toggle on your AI clients (**Claude Code**, **Cursor**, **VS Code**, **Antigravity**, **Claude Desktop**).
   - Manual fallback paths if needed:
     - **macOS:** `/Applications/RobloxStudio.app/Contents/MacOS/StudioMCP`
     - **Windows:** `cmd.exe` with args `["/c", "%LOCALAPPDATA%\\Roblox\\mcp.bat"]`
4. Fully **quit and restart** your AI client (check macOS menu bar / Windows system tray), then verify the green connected indicator in Studio.

**Recommended Studio Settings (once open):**
- Enable **File → Beta Features → New Device Simulator** (includes the Network Simulator for testing 180 ms mobile Pech lag).
- Keep **Test → Player Emulator** handy for testing `PolicyService` (`ArePaidRandomItemsRestricted`) and PT-BR/HI/ID text elongation.

---

## 6. Sculta 3D Modeling Setup (Zatch — macOS; Optional for Kaif)

Requires **Node.js 18+** (`node -v`). Uses the zero-install WASM package `sculta-3d` (default unit `m`, authoring `1.0` Sculta unit = `1.0` Roblox stud with Studio Importer `Scale Unit = Studs`).

**Verify CLI:**
```sh
npx -y sculta-3d --version
```

**Add Sculta MCP to Claude Code (available in all repos):**
```sh
claude mcp add --scope user sculta -- npx -y -p sculta-3d sculta-mcp
```

**Agent Skill:** Already committed to this repo at `.agents/skills/sculta/SKILL.md` (auto-discovered by Antigravity, Codex, and Cursor; `AGENTS.md` / `CLAUDE.md` points Claude Code directly to it—no duplicate copy needed).

---

## 7. Discord Server & Doc Sync Setup (Zatch — Optional for Kaif)

We mirror our Git `docs/*.md` files into organized channels in the **flyakite** Discord server instead of maintaining a separate Notion workspace.

**MCP setup (already done on Zatch's Mac):**
```sh
npx @quadslab.io/discord-mcp init
```
- Writes `.mcp.json` locally (gitignored — **never commit bot tokens**).
- To run the health check from terminal: pass `DISCORD_TOKEN` / `DISCORD_GUILD_ID` or let Claude Code load `.mcp.json` automatically.

**Re-sync all repo `.md` docs to Discord anytime after editing docs:**
```sh
node scripts/sync-discord-docs.mjs
```
*(Reads `DISCORD_TOKEN` and `DISCORD_GUILD_ID` from environment variables or local `.mcp.json`, updates `#hub-decisions`, `#setup-guide`, `#game-plan`, `#monetization`, `#studio-guide`, and `#archive` cleanly with Discord-formatted sections.)*

**GitHub → Discord live feed (`#github-feed`, 60 seconds, free):**
1. In Discord: right-click `#github-feed` → **Edit Channel → Integrations → Webhooks → New Webhook** → **Copy Webhook URL**.
2. In GitHub (`n4kulr/flyakite`): **Settings → Webhooks → Add webhook** → paste URL with **`/github`** appended to the end → Content type: **`application/json`** → **Add webhook**.
