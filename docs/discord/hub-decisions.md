# 🪁 Kite Game (Title TBD) — Hub & Decisions

> **The game in one breath:** Fly your kite above the rooftops, snag glowing sky creatures on your string, reel them home for a rarity reveal, and cut rival strings mid-haul to steal their catch. **Kai po che!**

**Where we're at:** Plan (v4.3) locked, infra live (**Naeva Studios** Group `4245211`, 3 places created, `#github-feed` webhook live), and Kaif's UI workflow confirmed (Claude Design → Claude Desktop/Code + Studio MCP in `StarterGui`, zero Rojo). Next up: lock the final title + soft-launch date, grab `DEV` / `USER - Zatch` Place IDs for `servePlaceIds`, and start Day 0/1!

---

## Who Owns What

- **Zatch (macOS):** All game code (`src/` via Git + Rojo — kite flight, Beam strings, Pech PvP, networking, saving, anti-cheat, store backend & analytics) + **all 3D art** (kite mesh, 12 sky creatures, rooftop kit in Sculta).
- **Kaif (Windows):** **All UI** (Claude Design → Claude Desktop/Code + Studio MCP directly in `DEV - flyakite` `StarterGui` per `#ui-contract` — zero Rojo/Git needed!) + **all 2D art** (50+ kite skins on the shared kite UV PNG, 12 creature icons, 5 thumbnails, game icon, pass icons — uploaded under **Naeva Studios `4245211`**).

---

## Open Decisions (Let's lock these in `#dev-sync`)

1. **Final game title** — We're dropping *Kite Fight* (a dead 2.7M-visit game already owns that name, and a unique searchable title earns us 35% Audience Expansion revenue on Roblox). Shortlist:
   - **Kite Heist!** *(strongest standalone brand, signals stealing right away)*
   - **Kite Catch & Cut!** *(explains both halves of the game in 17 chars)*
   - **Fly a Kite For Animals** *(rides the 2026 search trend, though hides the cutting twist)*
2. **Soft launch timing** — Aim for ~Dec 17 soft launch (with a PvE-only fallback if Pech PvP isn't fun by Day 4) vs. holding launch until Pech is rock-solid.
3. **PvP-off servers?** — Recommendation is **no** (bottom 2 sky layers are already 100% safe, and splitting servers empties PvP skies).

**Already agreed:**
- Paid `2× Luck` (149 R$ in-game gated Dev Product) + `Ascend` + `Aurora` layer ship together on the **First Saturday** update so launch stays 100% policy-simple.
- **Kaif's UI workflow:** Claude Design + Claude Desktop/Code + Roblox Studio MCP straight into `StarterGui` (follows `#ui-contract`).
- **Roblox Group:** **Naeva Studios (`4245211`)** (Kaif = Developer role).

---

## Channel Map

- `#setup-guide` — Plain-English overview of how our Mac/Windows tools, GitHub, Rojo, and Roblox Studio work together.
- `#ui-contract` — Exact `StarterGui` names, rules, and copy-paste prompt for Kaif's Claude + Studio MCP.
- `#game-plan` — How the game plays, sky layers, Pech duels, retention, and the 7-day schedule.
- `#monetization` — How we stack direct sales on top of Creator Rewards (4×–7× more money on the same players).
- `#studio-guide` — Practical Roblox Studio cheat sheet (folders, Studio MCP, Sculta `.glb` imports, playtesting).
- `#archive` — Quick summary of why we made our biggest design calls.
