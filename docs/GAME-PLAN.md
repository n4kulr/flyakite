# Game Plan

Canonical game spec (v4.3). Frozen peer-review snapshot: `docs/plan/GAMEPLAN.md`.
**Tags:** `[tune]` = tune from playtests and analytics · `[est]` = estimate without an official source.

## 0. Pitch, positioning & pillars
> Fly your kite above the rooftops, snag glowing sky creatures on your string, reel them home for a rarity reveal, and cut rival strings mid-haul to steal their catch. **Kai po che!**

- **Positioning:** *Kite Combat* (126.5M visits, ~900 CCU) is a pure PvP kite arena; a dead *Kite Fight* (2.7M visits) owns our old name. The 2026 meta is "Verb For Animals" incrementals (*Snipe For Animals* ~198k CCU, *Throw Food* ~71k, *Grow Wings!* ~34k). We are the only kite game with a catch-pen-upgrade loop, and the only sky-catcher with heists. Cutting is the signature.
- **Pillars:** (1) the pull feels good · (2) greed vs. safety · (3) the sky is shared · (4) there is always a next layer.
- **Audience:** US/EU 9–14 first (most of the revenue `[est]`). South Asian rooftop-festival flavor is the charm. India, Brazil, and Indonesia bring volume and virality (mobile performance + Managed Regional Pricing).

---

## 1. Core loop, weight & controls
| Scale | Loop | Feeling |
|---|---|---|
| **2 s** | Steer through a creature → *thwip*, tangled → bead glow, pitch-up chime, slight dip | "Got one" |
| **30–60 s cast** | Climb → fill carry (4 at start) → line sags and glows → bank or push | Push-your-luck |
| **Reel (≤6 s)** | Reveals (size → mutation → $/s) + instant reel bonus (5× $/s) | Variable payoff |
| **5–15 min** | +1 String / Carry / Reel / Pen → next layer → new silhouettes | Visible progress |
| **Days/weeks** | Rooftop Vault, streak, weather, Saturday update, Ascend, co-op | Return tomorrow, bring a friend |

- **Weight:** Carry cap `4 → 12` (`+50%` pass). Strong Beam sag, glowing loot chain, and creak cues read as loot. Climb slowdown at full load ≤ **15% (PvE) / 25% (PvP)**. Sway is visual only. Full-load duel penalty trims green zone by **10–15%**. At cap, `REEL` pulses (or Auto-Reel fires).
- **Kite control (Day 1):** Hold = **Kheench** (climb, tension up); release = **Dheel** (drift). Steer via mouse X, stick, or left-thumb drag zone with visible arrow hint. Gust ribbons grant climb burst + FOV kick. At cap, line thrums and camera pushes in. Camera sits behind and below looking up the string, pulling back with altitude. Kinematic spring-damped `CFrame` flight, client-predicted and server-validated. Nimble by default.

---

## 2. Moment-to-moment feel (juice budget, top priority)
| Moment | Visual | Audio | Camera / haptics |
|---|---|---|---|
| Catch | Snap, squash-stretch, sparkle, bead glow | Chime, +1 semitone per creature this cast | 3-frame hitstop, nudge, haptic tick |
| Heavy line | Beam sag, glowing chain | Creak gets louder | Visual sway |
| Full | Taut line vibrates, REEL pulses | Tension hum | Slight push-in |
| Reel | Chain zips down | Rising whirr (pitch shifter) | — |
| Reveal: Normal | Pop 0→1.25→1.0, ≤0.35 s, batched | Thud + coin tick | — |
| Reveal: Gold / Diamond | Shimmer, 0.8 s | Shimmer sting | Light shake |
| Reveal: Rainbow / Aurora | Sky darkens, 1.6 s tease → burst, server banner | Riser → drop → fanfare | Big shake (Reduce Motion respected) |
| Pen overflow | Old creature → coin poof; new lands with "UPGRADE! +$X/s" | Coin cascade | — |
| Vault claim (D2+) | Coin fountain from rooftop vault | Jackpot jingle | — |
| Pech: CLASH | 0.5 s hitstop + zoom, "CLASH!" | Metallic sting | HUD dims |
| Pech: Power Surge | Opponent's string throws **orange sparks** | Sizzle pitches up | — |
| Cut, winner | Whip-snap, best creature magnets to you, rest tumble as loot | 4-frame hitstop → TWANG → **"KAI PO CHE!"** | Shake + flash |
| Cut, loser | Kite flutters home, red revenge mark on cutter | Soft "aww" | Gentle |
| Defensive win | **Cut Momentum** tailwind streaks | Whoosh | FOV kick |

Rules: pooled number pops · shown odds = real odds · Reduce Motion setting · audio and particles on the same frame.

---

## 3. First session (FTUE) & D2 return
Zero modals, zero text walls (0–60 s and 61–180 s first-play bounce is a top negative RFY signal). **Zero purchase offers before ~3:00.**

| Time | Event |
|---|---|
| 0–3 s | Rooftop, kite already flying; pulsing `HOLD UP` (right thumb) + steer arrow (left thumb) |
| 3–15 s | Glowing pigeon flock: 3 guaranteed catches, chime climbing C→D→E |
| 15–25 s | `REEL` → 3 reveals, 3rd is a disclosed one-time "FIRST CATCH: GOLD!" → pen → $/s → reel bonus |
| 25–35 s | Arrow to **+1 String ($50)** → "30 m to BREEZE!" |
| 0:35–3:00 | Casts 2–4; pen overflow auto-replaces and auto-sells; **Breeze (Lv 3) at ~2.5–3 min** |
| ~3:00 | **Starter Pack** badge pulses on left HUD rail (never blocks play) |
| 3:00–5:30 | **Tailwind** mini-event (2 min every 10 min, timed so new players hit it at ~4:30–5:00) |
| ~6–7 min | Lv 7 → **Cloud Sea**. Non-blocking `[!] PvP SKY` banner. Bot kite crosses → CLASH → one-time "TAP SLACK when you see orange sparks!" → guaranteed KAI PO CHE → bot's Gold Puff Sheep magnets onto line |
| 7–12 min | Real PvP and greed. If cut: haul-only loss, pen keeps printing, revenge mark, Cut Shield offer **on rooftop only** |
| 12–15 min | Session-end pulls: index 8/12, Storm Front lightning overhead, "Golden Hour in 6:20", "Day 2 reward: Neon Spool", **Invite Friend** pill |

**D2 first 60 s:** Capped vault coin fountain → Day 2 streak ribbon (Neon Spool equipped) → arrow to +1 String → "1 LEVEL TO STORM FRONT" → launch.

---

## 4. Progression & economy `[tune]`

### 4.1 Layers & creatures
| Layer | String Lv | Altitude | PvP | Common 65% | Uncommon 28% | Rare 7% | Target median (balanced) |
|---|---|---|---|---|---|---|---|
| Rooftops | 1 | 0–180 | No | Pigeon $1/s | Lost Balloon $3/s | Golden Pigeon $10/s | 0:00 |
| Breeze | 3 | 180–420 | No | Paper Finch $4 | Seed Sprite $12 | Kite Spirit $38 | ~2.4 min active (~3 real) |
| Cloud Sea | 7 | 420–900 | Yes | Puff Sheep $14 | Cloud Ray $40 | Sky Whalelet $125 | ~5–6 active (~6–7 real) |
| Storm Front | 15 | 900–1600 | Yes | Rain Imp $160 | Thunder Eel $450 | Storm Dragon $1,400 | ~22 active (~28–32 real) |
| — **Upper Eye** | **18** | 1250–1600 | Yes | Same 3 species, **2× Storm Dragon density** | — | — | Launch-day endgame band |
| *Aurora* (1st Sat) | 25 | 1600–2600 | Yes | Glow Jelly $1,500 | Aurora Moth $4,200 | Prism Fox $13,000 | ~2.5 h |
| *Space Edge* (wk 2) | 40 | 2600+ | Yes | Comet Fox | Moon Moth | Star Whale | — |

12 creature models at launch. Rares are visible from the layer below. Payers (`2× Cash` + `2× String`) reach Storm Front in ~11 min; Upper Eye, Prestige Kites, and Bestiary keep them progressing.

### 4.2 Costs (monotonic, no cliffs)
- **+1 String:** Lv 1→2 **$50** · 2→3 **$450** · 3→4 **$800** · 4→5 **$1,400** · 5→6 **$2,450** · 6→7 **$4,300** · then `round(4300 × 1.75^(lv−6))` (7→8 `$7,525` · 14→15 `~$378k` · 24→25 `~$102M`).
- **Carry:** `4 → 12`; `$200`, `×2.8/lv`.
- **Reel Speed:** `+15%/lv`; `$150`, `×2.1/lv`.
- **Pen Slots:** `6 → 20`; `$300`, `×2.3/slot`.
- **Prestige Kites (cash sinks):** Silk Patang **$10k** (+5% cash aura) · Lightning Kite **$500k** (+10%) · Storm Sovereign **$25M** (+15%). Texture swaps on the shared kite mesh; no duel effect. **Auras do not stack** — highest owned applies.

### 4.3 Income, rolls, index & Ascend
- **Pen:** Sum of $/s while online.
- **Reel bonus:** `5× $/s` per banked creature.
- **Pen overflow:** Higher-$/s catch auto-replaces weakest pen creature, which auto-sells for `10× $/s`. Show `+4 Pen Slots` offer only on a Gold+ or above-median overflow.
- **Rooftop Cash Vault (offline):** **10% of base pen $/s** up to 8 h (VIP 24 h), **capped at 1.5× next String cost** (VIP `3×`). **Cap applies first**; `2× Offline Claim` or rewarded video then doubles the claim. `[tune]` At 10%, Cloud Sea+ players fill the cap in ~45 min offline (active play is >10× faster; VIP's value is the `3×` cap); drop rate to 2–3% if the fill bar should span 4–8 h.
- **Rolls:** Size `0.5–3×` (long tail). Mutations: Normal · Gold 2× (8%) · Diamond 3× (2%) · Rainbow 8× (0.3%) · Aurora 20× (0.03%). Free luck sources: weather, co-op, index rewards, Ascend. Odds always visible via Bestiary `"Info"` button. Weather mutations: *Sunlit* (Golden Hour, launch), *Shocked* (Thunderstorm, week 1).
- **Sky Bestiary (Index):** 12 species × 5 base mutations = `n/60` HUD counter (weather mutations show as bonus stamps outside the 60), silhouettes, per-layer completion rewards. Storm Front's 3 species at Gold+ → **Thunder Trail**.
- **Ascend (first Saturday):** Unlocks at Storm Front. Resets String/Carry/Reel/cash for permanent `+cash%` / `+luck%` and a tier skin. Pen is kept.

---

## 5. PvP: Pech (kite duel)
- **Trigger:** Strings cross (server segment-distance) above 420 studs. Neither player is shielded (see revenge exception), neither is in border grace, neither is in a duel, and **not Roblox friends** (no friendly fire).
- **Flow:**
  1. **CLASH (0.5 s):** Hitstop + zoom. Tension starts center-green. **Held flight input builds no tension during lock-in** (prevents frame-1 self-damage).
  2. **Duel (max 6 s):** Steering freezes, HUD dims, shop rail hides. Shared Tension & Cut bar sits top-center. Buttons ≥80×80 px: left **SLACK** (1.2 s cooldown), right **PULL** (hold).
     - Pull in green fills cut meter at `1.0×` (3.5 s steady = snap). Pulling in red damages *your* line.
     - **Power Surge:** Holding Pull >1.0 s (or top 25% of green) cuts at **1.5×**, throwing **orange sparks** for the entire surge.
     - **Slack** drops tension instantly; **Slack during opponent's Surge** shoves them into red for 0.8 s. Surge telegraph ≥0.75 s + 150 ms server lag compensation (reactable on mobile at ~180 ms ping).
     - Full carry load trims green zone by 10–15%.
  3. **Resolution:** At 6 s, a gust snaps whoever has less cut progress (exact tie bounces both apart).
- **Outcomes:**
  - **Winner:** "KAI PO CHE!". **Victim's best creature always reaches winner** (magnets on, auto-swaps with winner's weakest carried creature, or uses a +1 temporary Trophy Overcarry slot). Remaining creatures tumble as loot for 8 s for anyone.
  - **Any winner** gets **6 s Cut Momentum** (tailwind + 2× Reel Speed) and **4 s third-party immunity**.
  - **Loser:** Kite drifts home; haul-only loss; pen untouched.
- **Anti-exploit:**
  - Leaving or resetting during Pech, or within 3 s of a crossing, drops full haul to opponent.
  - No third-party crossings during Pech + 4 s.
  - **Tangled Spool (12 s relaunch):** Applies if loser carried **zero creatures from the duel's PvP layer**.
  - 3 s border grace climbing past 420 studs. 20 s shield after being cut (**breaks if you deliberately cross your revenge target**). Attacker cooldown: no re-attacking same player within 60 s.
  - **Revenge reward:** Double pickup magnet + "AVENGED!" + 1.25× cash on next bank (max once per 5 min; never creates creatures/cash from nothing).
  - **No paid item affects a duel or lets you escape one.**
  - Bot kites populate empty PvP skies and run the tutorial.

---

## 6. Retention, co-op & virality
| Window | Launch | First Saturday / Week 1+ |
|---|---|---|
| **First play** | §3 FTUE | — |
| **D1** | Capped **Rooftop Vault** + claim fountain · next streak reward shown at logout · weather tease | — |
| **D2–7** | 7-day streak (day 7 = Phoenix Kite) · **2 weather events:** Tailwind (10-min mini) + Golden Hour (hourly, 2× Gold, *Sunlit*) · Upper Eye · Prestige Kites | 3 daily quests · Thunderstorm (*Shocked*) + Gale |
| **D8–28** | Index completion rewards | **Ascend + Aurora** (first Saturday) · Saturday "Wild Winds" hour · weekly cut leaderboard |
| **Co-op** (RFY intentional co-play signal) | **Sky Squad** (~2–3 h code): no friendly fire between friends · **Wingman +20% cash on bank** when a friend with their own active line flies escort within 150 studs in PvP skies (or cuts a hunter near you) · one-tap **Invite Friend** (`SocialService:PromptGameInvite`) with referral Tailwind for both · +10% cash per friend in server (cap 3) | **Week 2:** **Twin-String Titan** (shared sky boss needing 2+ kites) · **Festival Banner** (duo streak) |
| **Community** | Group join reward via `IsInGroup` (+5% cash + Festival Kite skin + one free 15-min luck boost). **Never reward likes or favorites.** · Launch code (`KAIPOCHE`) | New code each update |
| **Seasonal** | — | Christmas/New Year sky (Dec 20–Jan 3 `[tune]`) · Uttarayan (Jan 10–18, peak Fri 15/Sat 16) · Basant (Feb 11) · Brazil pipa (Jul–Aug) |

- **Session-end hook:** HUD always shows one almost-reached goal.
- **Thumbnails** (1920×1080; 5 variants in Thumbnail Personalization; run ≥7 days without resetting; focal points clear of bottom strip; real launch assets):
  1. **Signature Heist (default):** Low rooftop angle; sagging string with Rainbow Sky Whalelet; rival line slicing in with orange sparks; wide-eyed avatar yanking spool.
  2. **Giant Mythic Catch:** Past packed rooftop pen up to a huge Storm Dragon tangled in Starlight string.
  3. **SNAPPED!:** Mid-air string burst; Gold Whalelet arcing on magnet trail to hero kite.
  4. **Friends in the Festival Sky:** Two avatars on neighboring lantern rooftops flying tandem in Breeze.
  5. **Lv 1 vs. Lv 15:** Split frame from paper kite + pigeon to Dragon Kite + Storm Dragon.
- **Icons** (512×512, legible at 128): **Crossed-Sparks Patang** (kite + spark + creature, thick outline) or **Rainbow Whalelet on a string**.
- **Virality & acquisition:** "KAI PO CHE!" shout/emote/pose · server banners for Rainbow+ catches and steals · daily 2–3 s hook Shorts/TikTok at launch + micro-creator seeding (EN/PT-BR/HI/ID) with Share Links · **Audience Expansion** pays 35% of first $100 spend from new/lapsed users via Share Link, direct link, or exact name search · **Ads:** seed 1–3k sessions until bounce <25% and D1 >15%.

---

## 7. Store & monetization
See [MONETIZATION.md](MONETIZATION.md) for revenue math, the 10 rules, offer cadence, dashboards, and A/B testing.

**Guardrails:** never sell duel strength or escape · no offers before ~3:00, never a blocking popup · max 1 contextual card per 4 min · rooftop-only offers and checkout · prices fetched live (`GetProductInfoAsync`) · Managed Regional Pricing ON.

### 7.1 Launch store (6 passes + 4 products + paid private server)
| Item | Type | R$ | Offer moment |
|---|---|---|---|
| `+4 Pen Slots` | Pass | 79 | Rooftop card on Gold+ or above-median overflow |
| `+50% Carry` | Pass | 129 | Rooftop nudge after hitting carry cap 3× in Cloud Sea+ |
| `2× Cash` | Pass | 149 | Upgrade-panel footer after Breeze; Shop hero |
| `Auto-Reel` | Pass | 149 | Small badge by REEL after 10 manual reels |
| `2× String Growth` (String −50%, +20% Reel) | Pass | 149 | Upgrade panel at Cloud Sea / Storm Front wall |
| `VIP` (`[VIP]` tag, gold string, +25% cash, 24 h vault + 3× cap, +2 pen slots) | Pass | 299 | D1+ return card when vault is full; Shop |
| **Starter Pack** (1× per account, true 24 h window from `firstJoinTime`): Golden Patang skin + 2 pen slots + `max($1,500, 20 min pen $/s)` cash + 15-min Cut Shield | Product | 49 | Left HUD rail badge right after Breeze (~3:00) |
| `2× Offline Claim` | Product | 19 | D1+ vault claim card (primary daily repeat purchase) |
| `Cut Shield 10 min` | Product | 29 | Rooftop only, right after being cut |
| **Kite Storm** (5 fixed 1.5× Storm Gold creatures, deterministic/no roll, buyer banner) | Product | 99 | Shop + rooftop toast after Tailwind ends |
| Private Server | Paid | 99/mo | Game page. **Roblox Plus:** subscribers get free access; Roblox pays us 70% of the server price (max 100 R$/mo) per subscriber with ≥60 min in the 30 days before renewal, if we're in their top 5 paid servers |

### 7.2 First Saturday / Week 1 & Month 1
- **First Saturday / Week 1:** `Pro Sky Bundle` 349 (`2× Cash` + `Auto-Reel` + `+50% Carry`; hidden once player owns any component) · dynamic `Cash Packs` (29/79/199/449 scaled to pen $/s) · Pass Gifting (check recipient PRI flag + `GetUsersPriceLevelsAsync` to stop regional arbitrage) · rotating skins (49–399) · `Server 2× Cash` 149 · **`2× Luck` 149 (agreed for first Saturday)** · Rewarded Video at ≥2k MAU ("Exclude likely spenders" ON; rooftop-only: `2× Offline Claim`, `Cut Shield`).
- **Month 1:** Mega bundle 799 + seasonal skins.

### 7.3 Paid `2× Luck`, measurement & price testing
Compliance rules (in-game-only Dev Product, `PolicyService` gating in UI + `ProcessReceipt`, live 100% odds behind "Info"), dashboards, telemetry and price-testing cadence: see [MONETIZATION.md](MONETIZATION.md) §4–5.

---

## 8. UI screens & workflow
- **Launch screens (exact paths & attributes in [UI-CONTRACT.md](UI-CONTRACT.md)):** `HUD` (cash, $/s, altitude bar, carry pips, boost tray, Tangled Spool bar, weather active/upcoming pill, next-goal pill, 4-button left rail, top-right cluster, mobile `HOLD UP`/REEL right, steer left) · `DuelScrim` · `PechDuel` · `Reveal` (auto-advancing cards + 2D creature icons) · `FlashOverlay` · `Upgrades` (with `Kites` equip tab) · `PenVault` · `Bestiary` (`n/60` + compliance `"Info"` odds popup) · `Shop` (with promo codes) · `Streak` · `Settings` · `ContextualOffer` (rooftop-only cards + D2 non-blocking `VaultClaimCard`) · `Notifications`.
- **Week 1 screens:** Quests, Leaderboard, Ascend (hidden rail/offer slots reserved in `UI-CONTRACT.md`).
- **Kaif's confirmed UI workflow:** Design layouts/palettes in **Claude Design**, then have **Claude Desktop / Claude Code + Roblox Studio MCP** build visual `ScreenGui`s + `StyleSheet` tokens directly inside `DEV - flyakite` (`StarterGui/*` and `ReplicatedStorage/UI/*`, **zero scripts**). Kaif does **not** use Rojo/Rokit/Git. Zatch's Rojo client controllers (`Registry.luau` + `UiFx.luau`) bind live data, button clicks, and `Fx`/`Pulse` animations to Kaif's elements.
- **Mobile & UX rules:** 6.1" landscape phone layout (max 4 left-rail buttons), `ScreenInsets = CoreUISafeInsets`, `ZIndexBehavior = Sibling`, `ResetOnSpawn = false`, ≥44 px tap targets, ≥80×80 px Pech buttons, 2D creature icons (no `ViewportFrame`s), contextual rooftop offers over shop browsing.

---

## 9. Tech stack & art direction
- **Code:** Rojo 7 + Rokit + luau-lsp + StyLua + **selene (install)**, Git, CI. Strict Luau. **ProfileStore.** **Blink** for kite state at 10–15 Hz. Server owns catches, Pech, rolls, cash, and purchases (idempotent `ProcessReceipt`). Strings are `Beam`s; crossings use server segment-distance with altitude broad-phase. Cache `PolicyService` and `IsFriendsWithAsync` on join. Analytics funnel from Day 1.
- **`Types.luau` changes:** Remove `luckLevel`. Add `carryLevel`, `vaultLastTime` (`lastLogoutTime`), `discovered`, `redeemedCodes`, `ascendLevel`, `settings`, `firstCutTutorialDone`, `hasStarterPack`, `firstJoinTime` (24 h Starter Pack window), `hasLuckBoost` (first Saturday), `referredBy`. Prestige Kites reuse `ownedKites`. Extend `Mutation` with `"Sunlit"` (launch) and `"Shocked"` (week 1).
- **Cross-platform repo rules (Mac + Windows):** `.gitattributes` with `* text=auto eol=lf` · no symlinks in git · Lune verification script for OS parity.
- **Modelling (Zatch, Sculta on macOS):** **Sculta** ([wrong-nebula/sculta](https://github.com/wrong-nebula/sculta)) primary (`Sculta-Pipe` scripts in Git → multi-part Y-up `.glb` with named nodes, `pivot()`, PBR factors, `--strict` watertight checks, and 4-view PNG previews); Blender kept only as an optional fallback (or a 1-time planar UV template PNG on the shared kite mesh, unless skins use Roblox `Decal`s). Budgets: creatures 500–1.5k tris, kites <250, props ≤2k; textures ≤1024 (512 creatures). Kites = 1 mesh × texture skins (including Prestige Kites). **Day 1:** 1-creature Sculta → Roblox 3D Importer trial (multi-part wing pivots, scale, PBR factors), then 3 creatures/day Days 2–5. Mutations are code-side materials.
- **Animation:** Procedural kite (spring + Perlin + bank, Trail tail), procedural wing flaps, **Roblox Animation Editor** for 4 player clips.
- **VFX / audio:** Layered emitters, flipbooks ≤1024, audio graph with pitch shifter, Creator Store licensed SFX, sting per rarity tier.
- **Art direction:** "Festival sky" — sunset rooftop city with string lights, patang kites, chunky readable silhouettes growing more fantastical with height, consistent rarity colors. Fantasy strings (`Silk → Braided → Razor Wind → Lightning → Starlight`), never real cerol or manja.

---

## 10. Team split & build schedule
- **Zatch (macOS):** Systems, Pech PvP, networking, saving, security, store backend/pricing/analytics, **all 3D** (kite mesh, 12 creatures, rooftop kit, map assembly via Sculta).
- **Kaif (Windows, no 3D):** **All UI** (Claude Design → Claude Desktop/Code + Studio MCP in `StarterGui` per `UI-CONTRACT.md`, motion specs via `StyleSheet` + `Fx`/`Pulse` attributes), **all 2D art** (50+ kite skins on flat UV PNG, 12 creature icons from Sculta 4-views, 5 thumbnails + icon from Studio screenshots, pass/badge icons — uploaded under Group **Naeva Studios `4245211`**).

| Day | Zatch (systems) | Kaif (UI / meta) | Art (3D = Zatch, 2D = Kaif) | Done when |
|---|---|---|---|---|
| 0 | Git (+ `.gitattributes`), Rokit/Rojo, Config, Types, `Registry.luau` | Claude Design wireframes | — | CI green; Studio MCP + Rojo verified on `DEV` |
| 1 | Flight, Beam string, camera, gusts | HUD shell (`StarterGui/HUD`) | 3D: creature pipeline trial | Flying alone is fun for 10 min |
| 2 | Layers, spawns, server catching, carry/weight | Reveal cards (`Reveal`) | 3D: creatures 1–3 · 2D: first kite skins + creature icons 1–3 | Greed tension felt |
| 3 | Reel, rolls, pen + overflow, $/s, ProfileStore, Vault | **Upgrades + Kites UI** (`Upgrades`, `PenVault`) | 3D: creatures 4–6 · 2D: creature icons 4–6 | PvE loop saves/resumes; vault capped |
| 4 | Crossing, Pech, loot, fairness, bots; `MarketplaceService`, `GetProductInfoAsync`, idempotent `ProcessReceipt` | **Shop UI + contextual offer cards** (`Shop`, `ContextualOffer`, `PechDuel`) | 3D: creatures 7–9 · 2D: creature icons 7–9 | 2-client Pech fair and fun; test purchases work |
| 5 | Sky Squad co-op, 2 weather events, codes, group reward | Streak, Bestiary + odds `"Info"`, Settings | 3D: creatures 10–12, rooftop kit · 2D: creature icons 10–12 | All launch systems in |
| 6 | **§2 juice pass (`UiFx.luau` + 3D VFX) + mobile playtest** | UI motion spec (`StyleSheet` + `Fx`/`Pulse` attrs) & polish | VFX / audio | Every §2 row in; 12-year-old on phone finishes §3 unaided |
| 7 | FTUE polish, analytics check, posed Studio screenshots, publish | Thumbnails ×5, icon, pass icons | 2D: thumbnails | Soft launch |
| 1st Sat | Ascend + Aurora, Wild Winds, `2× Luck` (gated Dev Product) | Quests, leaderboard, Pro Bundle, Cash Packs, gifting | 3D/2D: Aurora creatures | First Saturday drop live |
| wk 2 | Space Edge, Thunderstorm/Gale, Twin-String Titan | Festival Banner, Uttarayan prep | Space Edge assets | Week 2 update live |

**Fallback:** If Pech isn't fun by end of Day 4, soft-launch PvE-only and ship Pech on the first Saturday.

---

## 11. Targets `[est]` & risks
- **Targets `[est]`:** 0–60 s bounce ≤25% · D1 ≥20% · D7 ≥5% · session ≥15 min · daily payer conversion ≥1.2% · ARPDAU 2.5–5 R$ · Creator Rewards 15–25% of revenue. Compare against Roblox "similar experiences" Analytics Benchmarks at ≥100 DAU.
- **Risks:** Floaty flight · Pech confusion (CLASH grace, surge telegraph, bot tutorial) · losing a cut feels bad (pen/vault safe, haul-only, Cut Momentum, revenge) · *Grow Wings* clone perception (lead with cutting) · economy blowouts (vault cap; re-sim before tuning changes) · policy (deterministic launch shop, `2× Luck` as gated in-game Dev Product, no like rewards) · scope (parallel art, 10-SKU launch store, Day 4 PvE fallback) · D7 dead-end (Upper Eye, Prestige Kites, Ascend + Aurora on first Saturday).
