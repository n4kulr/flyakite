# 🪁 Kite Game (Title TBD) — Hub & Decisions

> **The game in one breath:** Fly your kite above the rooftops, snag glowing sky creatures on your string, reel them home for a rarity reveal, and cut rival strings mid-haul to steal their catch. **Kai po che!**

**Where we're at:** Game plan (v4.3) is locked, repo & Discord are set up, and nothing is coded yet. Next up: lock the 3 open decisions below, finish `#setup-zatch` / `#setup-kaif`, and start Day 0.

---

## Who Owns What

- **Zatch (macOS):** All game systems (kite flight, string physics/Beams, Pech PvP, networking, saving, anti-cheat, store backend & analytics) + **all 3D art** (kite mesh, 12 sky creatures, rooftop kit in Sculta).
- **Kaif (Windows):** **All UI** (8 launch screens, reveal feel, mobile thumb zones, streak, bestiary, retention & co-op feel) + **all 2D art** (50+ kite skins painted on the shared kite UV PNG, 5 thumbnails, game icon, pass icons).

---

## Open Decisions (Let's lock these in `#dev-sync`)

1. **Final game title** — We're dropping *Kite Fight* (a dead 2.7M-visit game already owns that name, and a unique searchable title earns us 35% Audience Expansion revenue on Roblox). Shortlist:
   - **Kite Heist!** *(strongest standalone brand, signals stealing right away)*
   - **Kite Catch & Cut!** *(explains both halves of the game in 17 chars)*
   - **Fly a Kite For Animals** *(rides the 2026 search trend, though hides the cutting twist)*
2. **Kaif's UI tools & Studio sync** — Let us know what you're fastest with (Claude Design / VS Code / Fusion / native Studio UI) and whether you want to push UI via Rojo or build straight in Studio's `StarterGui`.
3. **Soft launch timing** — Aim for ~Dec 17 soft launch (with a PvE-only fallback if Pech PvP isn't fun by Day 4) vs. holding launch until Pech is rock-solid.
4. **PvP-off servers?** — Recommendation is **no** (bottom 2 sky layers are already 100% safe, and splitting servers empties PvP skies).

**Already agreed:**
- Paid `2× Luck` (149 R$ in-game gated Dev Product) + `Ascend` + `Aurora` layer all ship together on the **First Saturday** update so launch stays 100% policy-simple.

---

## Channel Map

- `#setup-guide` — Plain-English overview of how our Mac/Windows tools, GitHub, Rojo, and Roblox Studio work together.
- `#game-plan` — How the game plays, sky layers, Pech duels, retention, and the 7-day schedule.
- `#monetization` — How we stack direct sales on top of Creator Rewards (4×–7× more money on the same players).
- `#studio-guide` — Practical Roblox Studio cheat sheet (folders, Studio MCP, Sculta `.glb` imports, playtesting).
- `#archive` — Quick summary of why we made our biggest design calls.
