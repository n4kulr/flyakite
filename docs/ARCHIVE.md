# Archive & Decision Log

Planning history, key decision rationale, changelog, and repo pointers.

## How the plan was made
- 4-round peer review loop: Claude Opus 5.5 (drafting, synthesis, official-doc checks) + Gemini 4 Neon (research, Monte Carlo sims, monetization playbook, adversarial reviews).
- Both signed off **SHIP** at Round 4 (`GAMEPLAN.md` v4.1); v4.2 updated the team split for Zatch (macOS) and Kaif (Windows, no 3D).

## Key decisions & why
- **Capped Rooftop Vault (10%, 1.5×/3× next-String cap):** 100% uncapped offline caused a $43M D2 blowout in `sim/econ_r3.py`, skipping Storm Front from the rooftop.
- **Monotonic ×1.75 String curve:** Removed a 3.76× Lv 7→8 cliff caused by an `econ.py` `sidecash = 0` bug.
- **No Express Reel:** Paying to bank while hunted is pay-to-deny-PvP; `Auto-Reel` and `Reel Speed` cover convenience.
- **Paid `2× Luck` on first Saturday as an in-game-only Dev Product:** Gamepasses show on the public Store tab where `PolicyService` can't run; keeps launch PRI-exempt and pairs luck with Aurora.
- **Drop "Kite Fight":** 2.72M-visit dead game owns the name; a unique title earns search-attributed Audience Expansion revenue.
- **Deterministic `Kite Storm` (5 fixed 1.5× Storm Gold):** Stays outside Paid Random Items rules so it works globally.
- **Group Join rewards only:** Roblox ToS bans rewarding likes/favorites.
- **10-SKU launch store + 2 weather events (cut Kite Agility):** Prevents Day 5 overload and protects Day 6's juice pass.
- **All 3D to Zatch, all 2D + UI to Kaif:** Avoids splitting Blender with a 3D newcomer in a 7-day sprint.

## Changelog
- **v4.3.3 (2026-12-11, Opus 5.5 + Neon peer audit & fixes):** Locked **Decision B (Sky Harbor island world)**, **Sculta-only 3D modeling rule** (88 watertight `.sculta` assets covering Lobby, World 2–5 terraced launch islands, Stepping Islets, 15 creatures across all 5 worlds, 2 kites, spool, and Batches 10–13 sky landmarks), and **Edit-Mode pre-placed world binding** (`LobbySystem`, `WorldBackdropController`, `KiteController`, `LobbyController`, `PetCatalog` migrated to Sculta-only + `scripts/studio-fixup-assets.luau` / `scripts/studio-assemble-{lobby,backdrop}.luau`). Studio `SkyIslands` corridor monuments retained.
- **v4.3.2 (2026-12-09, Neon ↔ Opus 5.5):** Locked Kaif's UI workflow (Claude Design → Claude Desktop/Code + Studio MCP directly in `DEV - flyakite` `StarterGui`, no Rojo/Git), added `docs/UI-CONTRACT.md` + `docs/discord/ui-contract.md` with read-only MCP validator, recorded Roblox Group `Naeva Studios` (`4245211`) + 3 experiences + `#github-feed` webhook, updated integration/PROD publish flow.
- **v4.3.1 (2026-12-09, Neon ↔ Opus 5.5 audit):** Added `AGENTS.md`/`CLAUDE.md` with permanent Neon ↔ Opus peer-review protocol; promoted `docs/GAME-PLAN.md` to canonical spec & froze `docs/plan/GAMEPLAN.md`; upgraded `rokit.toml` (`rojo@7.7.1`, `selene@0.33.0`, `stylua@2.6.0`, `blink@0.18.9`, `lune@0.11.2`, `luau-lsp@1.70.1`) + strict `luau-lsp` & `rojo build` CI; updated `Types.luau` to v4.3; removed `docs/notion/`; added human-readable `docs/discord/` + `ONBOARDING`.
- **v4.3 (2026-12-09):** Switched primary 3D pipeline to Sculta (`wrong-nebula/sculta`, `.sculta` → multi-part `.glb`); Blender kept as optional fallback / 1-time kite UV template pass.
- **v4.2 (2026-12-09):** Zatch (Mac, all 3D) / Kaif (Windows, UI + 2D) split, cross-platform repo rules, Kaif tools TBD.
- **v4.1 (2026-12-09):** R4 SHIP polish — Starter Pack contents + `firstJoinTime`, non-stacking Prestige Kites via `ownedKites`, Day 4 monetization split, offer caps + rooftop checkout, vault cap order, `n/60` clarity, Week-2 co-op alignment.
- **v4 (2026-12-09):** Merged R3 + monetization playbook — Rooftop Vault, ×1.75 curve, Pech v4, D7 bridge, Sky Squad, 10-SKU store, `2× Offline Claim`, dev-product luck rule, thumbnails.
- **v3:** R2 fixes (no Express Reel, group-only ToS, Pech anti-exploit, weight caps, pen overflow).
- **v2:** R1 research folded in (Kite Combat positioning, Kheench/Dheel duel, 30 s FTUE, tech stack).
- **v1:** Initial draft from `docs/plan/legacy/HANDOFF.md`.

## Repo pointers
- `docs/GAME-PLAN.md` (canonical spec) · `docs/MONETIZATION.md` · `docs/reference/ROBLOX-STUDIO-GUIDE.md`
- `docs/plan/GAMEPLAN.md` (frozen v4.3 snapshot) · `docs/plan/research/MONETIZATION-neon.md` · `docs/plan/reviews/MONETIZATION-opus-verification.md`
- `docs/plan/sim/econ_r3.py` · `docs/plan/LOOP.md` · `docs/plan/reviews/*` · `docs/plan/research/R1–R3-neon.md`
