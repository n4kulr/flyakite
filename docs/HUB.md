# Kite Game (Title TBD)

> 🪁 Fly your kite above the rooftops, snag glowing sky creatures on your string, reel them home for a rarity reveal, and cut rival strings mid-haul to steal their catch. **Kai po che!**

**Status:** Plan final; infra live (`Naeva Studios` Group `4245211`, 3 places created, `servePlaceIds` locked to `DEV` + `USER - Zatch`, `#github-feed` webhook live); Kaif's UI workflow & `UI-CONTRACT.md` locked. Next: lock title + launch date, start Day 0/1.

## Docs
- [SETUP.md](SETUP.md) — Mac (Zatch) & Windows (Kaif) onboarding, Rojo + Studio MCP, Sculta, Discord sync.
- [GAME-PLAN.md](GAME-PLAN.md) — Canonical v4.3 spec: economy, Pech PvP, store, tech stack, art, schedule.
- [UI-CONTRACT.md](UI-CONTRACT.md) — Exact `StarterGui` paths, attributes, StyleSheet tags, and validator for Kaif's Claude + Studio MCP.
- [MONETIZATION.md](MONETIZATION.md) — Revenue streams, 10 rules, offer timeline, policy, dashboards, price testing.
- [ROBLOX-STUDIO-GUIDE.md](reference/ROBLOX-STUDIO-GUIDE.md) — Late-2026 Roblox Studio Explorer, MCP + Rojo rules, Sculta `.glb` pipeline, APIs.
- [ARCHIVE.md](ARCHIVE.md) — Planning history, decision rationale, changelog, repo links.

## Decisions
- **Already agreed:**
  - **World = Sky Harbor Island (Decision B) + Sculta-Only & Edit-Mode Pre-Placed World:** Every 3D model is authored in Sculta (`assets/3d/**/*.sculta`), imported to `ReplicatedStorage/Assets`, and permanently placed in Studio Edit Mode (`workspace.LobbyWorld` + `workspace.WorldBackdrop`) via `scripts/studio-assemble-*.luau`; runtime server/client code binds directly to the pre-placed Studio world without respawning procedural Parts. Studio `SkyIslands` corridor monuments stay until dedicated large-scale Sculta replacements ship.
  - Paid `2× Luck` (in-game gated Dev Product, 149 R$) + `Ascend` ship first Saturday with Aurora.
  - **Kaif's UI workflow:** Claude Design (palette/layout) → Claude Desktop/Code + **Roblox Studio MCP** directly into `DEV - flyakite` `StarterGui` & `ReplicatedStorage/UI` (no Rojo/Rokit/Git needed for Kaif; follows [UI-CONTRACT.md](UI-CONTRACT.md)).
  - **Roblox Group:** **Naeva Studios (`4245211`)** — Owner meets 2FA + ID-verification requirements; Kaif (`kaifchocho`) has the **Developer** role.
- **Name:** *Kite Heist!* · *Kite Catch & Cut!* · *Fly a Kite For Animals* (drops *Kite Fight* collision; exact-name search earns Audience Expansion).
- **Launch date:** ~Dec 17 soft launch (PvE fallback if Pech isn't ready Day 4) vs. wait for Pech.
- **PvP-off servers:** Recommended no.
- **By Day 4 / Week 1:** Whether paid timed boosts (`Cut Shield` / Starter Pack shield) persist across disconnects, where Thunder Trail is stored, and Week-1 `Pro Sky Bundle` entitlement model.

## Team
| Name | OS | Owns |
|---|---|---|
| **Zatch** | macOS | Systems, Pech PvP, networking, saving, security, store backend/analytics, **all 3D** (Sculta) |
| **Kaif** | Windows (no 3D) | **All UI** (Claude Design + Studio MCP in `StarterGui` per `UI-CONTRACT.md`), **all 2D art** (50+ kite UV skins, 12 creature icons, 5 thumbnails, game/pass icons) |
