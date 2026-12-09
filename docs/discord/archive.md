# 🗂️ Why We Made Our Biggest Design Calls

Quick reference so we never accidentally undo a hard-won fix later in the sprint:

- **Capped Rooftop Cash Vault (10% rate, capped at 1.5× / 3× next String cost):** Uncapped 100% offline income gave a 15-min Day-1 player **$43M** on Day 2 morning in our economy simulation—skipping Storm Front from the rooftop without flying once. The cap makes Day 2 exciting instead of broken.
- **Smooth `×1.75` String cost curve:** Fixed a harsh 3.76× wall at Lv 7→8 right when players entered Cloud Sea.
- **Cut `Express Reel` completely:** Paying to bank mid-chase or mid-duel is pay-to-deny-PvP and ruins the *KAI PO CHE!* heist fantasy. `Auto-Reel` + `Reel Speed` cover convenience fairly.
- **Paid `2× Luck` on First Saturday as an in-game-only Dev Product:** Selling it as a Gamepass exposes it on the web Store tab where `PolicyService` can't block restricted regions (like Brazil, one of our top kite markets!). Keeping launch 100% PRI-exempt protects Day 7 and gives Aurora a hype revenue moment on Saturday.
- **Dropped the name "Kite Fight":** A dead 2.72M-visit game owns that exact name. A unique, searchable title earns 35% Audience Expansion payouts when players search for us.
- **Deterministic `Kite Storm` (5 fixed 1.5× Storm Gold creatures):** Zero RNG means it stays outside Paid Random Items rules and works in every country.
- **Group Join rewards only (zero like/favorite rewards):** Roblox ToS bans rewarding thumbs-ups/favorites.
- **10-SKU launch store + 2 weather events (cut Kite Agility):** Keeps Day 5 realistic and protects Day 6's Juice Pass.
- **Sculta for 3D (Zatch), 2D + UI (Kaif):** Keeps 3D modeling fast, Git-friendly, and out of Kaif's hair during a 7-day sprint.

*(Full version history, Monte Carlo scripts, and raw research logs live in `docs/plan/` on GitHub.)*
