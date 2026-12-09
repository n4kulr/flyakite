# Kite Fight: session handoff (2026-12-09)

## Who / goal
- Solo Roblox dev (possibly teaming up with a friend who runs a profitable 2D daily-word Roblox game).
- Wants a highly monetizable, satisfying, not-saturated Roblox game, buildable and deployable in ~1 week.
- Tools: Roblox Studio, Rojo/Wally/StyLua via rokit (selene NOT installed), Blender (Blender.app + Blender MCP connector, which also has Nano Banana image gen + 3D gen, both cost credits), Gemini API key (free tier; user has Google AI Plus).
- Security: user pasted a Gemini API key in the earlier chat. Told them to revoke it and make a new one; store new key in `.env` (gitignored), never paste in chat.

## Research findings (Dec 2026, third-party trackers: RoStats, Trendoday, GGRecon, Bloxodes)
- Current meta = "Verb For Animals" incremental loop: one verb → "+1" stat raises range → further zones with better luck → catch with size/mutation roll (e.g. Gold 2x, Diamond 3x, Rainbow 8x, Dark Matter 20x) → pen on plot earns cash/sec → upgrade.
  - Throw Food For Animals (Sep 2026, peak 2.47M), Snipe For Animals (Nov, peak 851K, #1 trending Dec 5–7), Throw An Egg Into Space (Nov 10, peak ~202K), Grow Wings (Dec, catch birds in 6 sky layers, closest competitor to our idea).
- Second wave: ragdoll/crash physics (Hyper Realistic Ragdoll, Ragdoll Soccer, Crash Engine, Realistic Ragdoll Traps).
- Steal-games: Steal An Egg was #1 (Jul–Nov) but its treadmill reel-watching mechanic triggered Roblox's Aug 2026 ban on reward-for-watching-feed games in Kids/Select. Avoid such mechanics.
- Keyboard Escape (+1 Speed) declining (−85K avg in Oct); "+1 Speed X Escape" clones saturated.
- Roblox algorithm (June 15, 2026): Recommended For You weighs D1, D2–7, D8–28 retention + first-play bounce rate. Daily streaks/quests help.
- Clones appear within a week; originals keep most players (Steal a Brainrot ~92% of its clone category).
- 2D question: solo daily word games are small on Roblox (Wordle Race peak 878; One A Day puzzles peak ~4K) but steady. Social UI games work (Draw Me! ~289M visits). Breakouts are 3D.
- Gemini 4 Neon: real Google model released 2026-11-18, API id `gemini-4-neon`, $3/$15 per M tokens, app access for AI Pro/Ultra (AI Plus not listed), API needs paid tier. Not connected as a tool in Claude sessions; usable via script with user's key.

## Chosen idea: KITE FIGHT
Fly a kite higher, snag rare sky creatures, cut other players' strings to steal their catch. Launch before Makar Sankranti / Uttarayan (Jan 14); markets India/Pakistan (patang/manja, Basant) + Brazil (pipa/cerol). No kite game found on Roblox.

Core loop:
1. Fly from rooftop; kite climbs as high as string level allows.
2. Fly through sky creatures; they tangle on the line.
3. Reel home → luck roll for size (0.5x–3x) + mutation.
4. Pen on plot pays cash/sec.
5. Buy +1 String / reel speed / luck → next layer.
Twist: shared sky; cross another player's line and hold to saw; win the tug → their kite snaps and creatures being reeled fall free for anyone to grab.

Sky layers: Rooftops (start, safe: pigeon, lost balloon) · Breeze (Lv 2, safe: paper finch, seed sprite) · Cloud Sea (Lv 6: puff sheep, cloud ray) · Storm Front (Lv 14: thunder eel, rain imp) · Aurora (Lv 25: aurora moth, glow jelly) · Space Edge (Lv 40: star whale, comet fox).
Mutations: Normal 1x, Gold 2x, Diamond 3x, Rainbow 8x, Aurora 20x.
Fair PvP: bottom 2 layers no-cut; cuts drop only what's being reeled, never pen; cooldown after cut + respawn shield; best string earned not bought; revenge marker on whoever cut you.
Monetization (prices to A/B test): Passes: 2x Cash 199, 2x Luck 249, Auto-Reel 149, +4 Pen Slots 99, VIP 299. Repeatable dev products: Luck Boost 15m 49, Kite Storm (server-wide rare spawns) 99, Cut Shield 10m 29, cash packs 25–999. Cosmetics: kite skins & string trails 49–399 (kites are flat → one AI image per skin).
7-day plan: D1 kite flight/string/camera · D2 layers/spawns/tangling · D3 reel/luck roll/pen/cash/saving · D4 string crossing & cutting · D5 shop/passes/daily streak/quests · D6 art pass (Blender + Gemini) · D7 thumbnail/icon/tuning/publish.
Roadmap: ~Dec 17 soft launch + ads · Christmas break winter sky event · ~Jan 10 festival update (Sankranti kites, Kite Storm) · Jan 14 push.
Risks: Grow Wings overlap (lead with kites + cutting) · getting cut feels bad (safe layers, pen safe, revenge marker) · clones (weekly updates, own the name) · policy (no watch-for-reward).
Proposed split with friend: Systems (flight, cutting, saving, security) / UI & economy (shop, passes, daily streak, luck-roll feel — friend's strength) / Art split.

Backup ideas (not chosen): Chain Reaction (domino + ragdoll incremental); Secret Santa Party (2D/UI seasonal social game).

## Project state
- Path: /Users/nakul/dev/flyakite
- Scaffolded (roblox-dev:setup): default.project.json, wally.toml, selene.toml, stylua.toml, rokit.toml, .gitignore, .github/workflows/ci.yml, README.md, src/shared/Types.luau (PlayerProfile + CaughtCreature types), src/server/init.server.luau and src/client/init.client.luau (two-phase init/start bootstrap over Systems/ and Controllers/ folders). Empty: src/shared/Util, src/server/Systems, src/client/Controllers. Config.luau not yet written. Not a git repo yet.
- Pitch brief page: docs/brief.html, published privately at https://claude.ai/artifact/LV8Mficu7sJcZJPrqRXj1t (user must share it via Share menu for the friend to open it).
- A Discord-formatted version of the brief (3 messages) was given in chat.
- Next step: waiting for user + friend to confirm plan/roles, then build Day 1 (kite flight + string). Use roblox-dev skills (architecture, security, datastores, ui).
