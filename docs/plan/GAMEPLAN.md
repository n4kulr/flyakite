# Kite game (title TBD): Game Plan

**Version:** v4.3, **SHIP** (both agents signed off in R4; Neon's 7 polish items applied; 3D pipeline updated to Sculta). Next: Zatch's decisions (§16), then the build.
**Sources:** `research/R1–R3-neon.md`, `research/MONETIZATION-neon.md`, `reviews/*` (incl. `MONETIZATION-opus-verification.md`), `sim/econ_r3.py` (the authoritative sim; `econ.py`/`econ2.py` had a spend-ordering bug).
**Tags:** `[tune]` = tune from playtests and analytics · `[decide]` = §16 · `[est]` = an estimate without an official source.

---

## 0. The game in one breath
> Fly your kite above the rooftops, snag glowing sky creatures on your string, reel them home for a rarity reveal, and cut rival strings mid-haul to steal their catch. **Kai po che!**

**Positioning.** *Kite Combat* (126.5M visits, ~900 CCU) is a pure PvP kite arena, and a dead *Kite Fight* (2.7M visits) owns our old name. The 2026 meta is "Verb For Animals" incrementals (*Snipe For Animals* ~198k CCU, *Throw Food* ~71k, *Grow Wings!* ~34k), and sky-catching is already being cloned. **We're the only kite game with a catch-pen-upgrade loop, and the only sky-catcher with heists.** Cutting is the signature.

**Pillars:** (1) the pull feels good · (2) greed vs. safety · (3) the sky is shared · (4) there's always a next layer.

**Audience:** US/EU 9–14 first (most of the revenue `[est]`). The South Asian rooftop-festival flavor is the charm. India, Brazil and Indonesia bring volume and virality (mobile performance + regional pricing).

---

## 1. Core loop
| Scale | Loop | Feeling |
|---|---|---|
| **2 s** | Steer through a creature → *thwip*, tangled → bead glow, pitch-up chime, a slight dip | "Got one" |
| **30–60 s cast** | Climb → fill your carry (4 at start) → the line sags and glows → bank or push | Push-your-luck |
| **Reel (≤6 s)** | Reveals (size → mutation → $/s) + an instant reel bonus (5× $/s) | Variable payoff |
| **5–15 min** | +1 String / Carry / Reel / Pen → next layer → new silhouettes | Visible progress |
| **Days/weeks** | Rooftop Vault, streak, weather, Saturday update, Ascend, co-op | Come back tomorrow, bring a friend |

### 1.1 Weight
Carry cap 4 → 12 (the pass gives +50%). Strong sag, glow and creak cues make a loaded kite read as loot. Climb slowdown at full load is at most **15% (PvE) / 25% (PvP)**. Sway is visual only. The duel penalty at full load trims the green zone by **10–15%**. At the cap, REEL pulses (or Auto-Reel fires).

### 1.2 Kite control (Day 1)
Hold = Kheench (climb, tension up), release = Dheel (drift). Steer with mouse X, the stick, or a left-thumb drag zone with a visible arrow hint. Gust ribbons give a climb burst and an FOV kick. At the cap, the line thrums and the camera pushes in. The camera sits behind and below, looking up the string, and pulls back with altitude. Kinematic spring-damped CFrame flight, client-predicted and server-validated. Nimble by default.

---

## 2. Moment-to-moment feel (juice budget, the top priority)
| Moment | Visual | Audio | Camera/haptics |
|---|---|---|---|
| Catch | Snap, squash-stretch, sparkle, bead glow | Chime, +1 semitone per creature this cast | 3-frame hitstop, nudge, haptic tick |
| Heavy line | Beam sag, glowing chain | Creak gets louder | Visual sway |
| Full | Taut line vibrates, REEL pulses | Tension hum | Slight push-in |
| Reel | Chain zips down | Rising whirr (pitch shifter) | — |
| Reveal: Normal | Pop 0→1.25→1.0, ≤0.35 s, batched | Thud + coin tick | — |
| Reveal: Gold/Diamond | Shimmer, 0.8 s | Shimmer sting | Light shake |
| Reveal: Rainbow/Aurora | Sky darkens, 1.6 s tease → burst, server banner | Riser → drop → fanfare | Big shake (Reduce Motion respected) |
| Pen overflow | Old creature → coin poof; new one lands with "UPGRADE! +$X/s" | Coin cascade | — |
| Vault claim (D2+) | A coin fountain from the rooftop vault | Jackpot jingle | — |
| Pech: CLASH | 0.5 s hitstop + zoom, "CLASH!" | Metallic sting | HUD dims |
| Pech: Power Surge | Opponent's string throws **orange sparks** | Sizzle pitches up | — |
| Cut, winner | Whip-snap, best creature magnets to you, rest tumble as loot | 4-frame hitstop → TWANG → **"KAI PO CHE!"** | Shake + flash |
| Cut, loser | Kite flutters home, red revenge mark on the cutter | Soft "aww" | Gentle |
| Defensive win | **Cut Momentum** tailwind streaks | Whoosh | FOV kick |

Rules: pooled number pops · shown odds = real odds · a Reduce Motion setting · audio and particles on the same frame.

---

## 3. The first session (FTUE + audited psychology)
Zero modals, zero text walls (the RFY first-play bounce at 0–60 s and 61–180 s is a "Most Important" negative signal, verified). **Zero purchase offers before ~3:00.**

| Time | What happens |
|---|---|
| 0–3 s | Rooftop, kite already flying; pulsing HOLD ↑ (right thumb) + steer arrow (left thumb) |
| 3–15 s | A glowing pigeon flock: 3 guaranteed catches, chime climbing C→D→E |
| 15–25 s | REEL → 3 reveals, the 3rd a disclosed one-time "FIRST CATCH: GOLD!" → pen → $/s → reel bonus |
| 25–35 s | Arrow to **+1 String ($50)** → "30 m to BREEZE!" |
| 0:35–3:00 | Casts 2–4; pen overflow auto-replaces and auto-sells; **Breeze (Lv 3) at ~2.5–3 min** |
| ~3:00 | **Starter Pack** badge pulses on the left HUD rail (never blocks play) |
| 3:00–5:30 | **Tailwind** mini-event (2 min every 10 min, timed so a new player hits it at ~4:30–5:00) breaks the repetition |
| ~6–7 min | Lv 7 → **Cloud Sea**. A non-blocking "⚠ PvP SKY" banner. A bot kite crosses → CLASH → a one-time "TAP SLACK when you see orange sparks!" → guaranteed KAI PO CHE → the bot's Gold Puff Sheep magnets onto your line |
| 7–12 min | Real PvP and greed. If cut: haul-only loss, the pen keeps printing, a revenge mark, a Cut Shield offer **on the rooftop only** |
| 12–15 min | Session-end pulls: index 8/12, Storm Front lightning overhead, "Golden Hour in 6:20", "Day 2 reward: Neon Spool", the **Invite Friend** pill |

**D2 first 60 s (audited):** a vault coin fountain (**capped**, see §4.3) → Day 2 streak ribbon (Neon Spool equipped) → arrow to +1 String → "1 LEVEL TO STORM FRONT ⚡" → launch. The kid gets a win, a cosmetic and a cliffhanger within 60 s.

---

## 4. Progression & economy (`[tune]`; verified by `sim/econ_r3.py`, N=300)

### 4.1 Layers & creatures
| Layer | String Lv | Altitude | PvP | Common 65% | Uncommon 28% | Rare 7% | Sim median (balanced player) |
|---|---|---|---|---|---|---|---|
| Rooftops | 1 | 0–180 | No | Pigeon $1/s | Lost Balloon $3/s | Golden Pigeon $10/s | 0:00 |
| Breeze | 3 | 180–420 | No | Paper Finch $4 | Seed Sprite $12 | Kite Spirit $38 | ~2.4 min active (~3 real) |
| Cloud Sea | 7 | 420–900 | Yes | Puff Sheep $14 | Cloud Ray $40 | Sky Whalelet $125 | ~5–6 active (~6–7 real) |
| Storm Front | 15 | 900–1600 | Yes | Rain Imp $160 | Thunder Eel $450 | Storm Dragon $1,400 | ~22 active (~28–32 real) |
| ↳ **Upper Eye** | **18** | 1250–1600 | Yes | same 3 species, **2× Storm Dragon density** | | | launch-day endgame band |
| *Aurora* (1st Saturday) | 25 | 1600–2600 | Yes | Glow Jelly $1,500 | Aurora Moth $4,200 | Prism Fox $13,000 | ~2.5 h |
| *Space Edge* (wk 2) | 40 | 2600+ | Yes | Comet Fox | Moon Moth | Star Whale | — |

12 models at launch. Rares are visible from the layer below. Payers (2× Cash + 2× String) reach Storm Front at ~11 min. That's fine, because the Upper Eye, prestige kites and the index keep them going.

### 4.2 Costs (monotonic, no cliffs)
- **+1 String:** Lv1→2 **$50** · 2→3 **$450** · 3→4 **$800** · 4→5 **$1,400** · 5→6 **$2,450** · 6→7 **$4,300** · then `round(4300 × 1.75^(lv−6))` (7→8 $7,525 · 14→15 ≈ $378k · 24→25 ≈ $102M).
- **Carry:** 4 → 12; $200, **×2.8/lv**.
- **Reel Speed:** +15%/lv; $150, ×2.1/lv.
- **Pen Slots:** 6 → 20; $300, **×2.3/slot**.
- **Prestige Kites (cash sinks):** Silk Patang **$10k** (+5% cash aura) · Lightning Kite **$500k** (+10%) · Storm Sovereign **$25M** (+15%). Texture swaps on the shared mesh, no duel effect. **Auras don't stack:** only the highest owned one applies.

### 4.3 Income
- **Pen:** the sum of $/s while online.
- **Reel bonus:** 5× $/s per banked creature.
- **Pen overflow:** a better catch auto-replaces the weakest creature, which auto-sells for 10× $/s. The +4 Pen Slots offer shows only on a Gold+ or above-median overflow.
- **Rooftop Cash Vault (offline):** **10% of pen $/s** for up to 8 h (VIP 24 h), **capped at 1.5× your next String cost** (VIP 3×), computed from base pen $/s. **The cap applies first**; the **2× Offline Claim** product or a rewarded ad then doubles the claim. `[tune]` At 10%, Cloud Sea+ players fill the cap in ~45 min offline. That's fine (active play is >10× faster, and VIP's value is the bigger cap), but drop the rate to 2–3% if the fill bar should span 4–8 h. *Why:* at 100% uncapped, a 15-min D1 player woke up to $43M and skipped Storm Front from the rooftop (sim). With the cap, they wake up one level short of Storm Front.

### 4.4 Rolls
Size 0.5–3× (long tail). Mutation: Normal · Gold 2× (8%) · Diamond 3× (2%) · Rainbow 8× (0.3%) · Aurora 20× (0.03%). Free luck sources: weather, co-op, index rewards, Ascend. **Odds are always visible** (Bestiary "Info" button). Launch weather mutation: *Sunlit* (Golden Hour). Week 1: *Shocked* (Thunderstorm).

### 4.5 Index (Sky Bestiary)
12 species × 5 base mutations = the `n/60` HUD counter (weather mutations like *Sunlit* show as bonus stamps outside the 60), silhouettes, and per-layer completion rewards. Completing Storm Front's 3 species at Gold+ → the **Thunder Trail**.

### 4.6 Ascend (first Saturday)
Unlocks at Storm Front. Resets String/Carry/Reel/cash for a permanent +cash% / +luck% and a tier skin. The pen is kept.

---

## 5. PvP: Pech (the kite duel), v4 spec
**Trigger:** strings cross (server segment-distance) above 420 studs. Neither player is shielded (see revenge), neither is in border grace, neither is in a duel, and **they aren't Roblox friends** (no friendly fire).

**Flow:**
1. **CLASH (0.5 s):** hitstop + zoom. Tension starts at center-green. **Held flight input builds no tension during the lock-in** (so you can't take frame-1 self-damage).
2. **Duel (max 6 s):** steering is frozen and the HUD dims. A shared Tension & Cut bar sits top-center. Buttons are ≥80×80 px: **left SLACK 💨** (1.2 s cooldown), **right PULL ✂️** (hold).
   - **Pull in green** fills your cut meter at 1.0× (3.5 s of steady green pull = snap). Pulling in red damages *your* line.
   - **Power Surge:** holding Pull >1.0 s (or staying in the top 25% of green) cuts at **1.5×**, but your string throws **orange sparks** for the whole surge.
   - **Slack** drops your tension instantly. **Slack during an opponent's Surge** shoves them into red for 0.8 s. The surge telegraph lasts ≥0.75 s, plus 150 ms of server lag compensation, so it's reactable on mobile at ~180 ms ping.
   - Full load trims your green by 10–15%.
3. **Resolution:** at 6 s, a gust snaps whoever has less cut progress (an exact tie bounces both apart).

**Outcomes:**
- **Winner:** "KAI PO CHE!". **The victim's best creature always reaches the winner**: it magnets on, or auto-swaps with the winner's weakest carried creature, or uses a +1 temporary Trophy Overcarry slot. The rest tumble as loot for 8 s, open to anyone.
- **Any winner gets 6 s of Cut Momentum** (tailwind + 2× Reel Speed) and **4 s of third-party immunity**. A defender who wins a clutch duel can now escape and bank.
- **Loser:** the kite drifts home and only the haul is lost. The pen is never touched.

**Anti-exploit:**
- Leaving or resetting during Pech, or within 3 s of a crossing, drops the full haul to the opponent.
- No third-party crossings during Pech + 4 s.
- **Tangled Spool (12 s relaunch):** applies if the loser carried **zero creatures from the duel's PvP layer** (closes the one-pigeon bypass).
- 3 s grace after climbing past 420. A 20 s shield after being cut. **Your shield breaks if you deliberately cross your revenge target.** Attacker cooldown; no re-attacking the same player within 60 s.
- **Revenge reward:** double pickup magnet + "AVENGED!" + 1.25× cash on the next bank (max once per 5 min). It never creates creatures or cash from nothing.
- **No paid item affects a duel or lets you escape one.**
- Bot kites fill empty PvP skies and run the tutorial.

---

## 6. Retention & co-op
| Window | Launch | First Saturday / week 1 |
|---|---|---|
| **First play** | §3 | — |
| **D1** | **Rooftop Vault** (capped) + claim fountain · next streak reward shown at logout · weather tease | — |
| **D2–7** | 7-day streak (day 7 = Phoenix Kite) · **2 weather events:** Tailwind (10-min mini) + Golden Hour (hourly, 2× Gold, *Sunlit*) · Upper Eye · Prestige Kites | 3 daily quests · Thunderstorm (*Shocked*) + Gale |
| **D8–28** | Index completion rewards | **Ascend + Aurora** (must ship by the first Saturday) · **Saturday "Wild Winds" hour** · weekly cut leaderboard |
| **Co-op** (the RFY "intentional co-play days" signal, verified) | **Sky Squad** (~2–3 h of code): no friendly fire between friends · **Wingman bonus +20% cash on bank** when a friend with their own active line flies escort within 150 studs in PvP skies (or cuts a hunter near you) · one-tap **Invite Friend** (`SocialService:PromptGameInvite`) with a referral Tailwind for both · +10% cash per friend in the server (cap 3) | **Week 2:** **Twin-String Titan** (a shared sky boss that needs 2+ kites) · **Festival Banner** (a duo streak) |
| **Community** | Group join reward via `IsInGroup` (+5% cash + Festival Kite skin + one free 15-min luck boost). **Never reward likes or favorites.** · Launch codes (`KAIPOCHE`) | A new code with each update |
| **Seasonal** | — | Uttarayan Jan 10–18 (peak Fri 15/Sat 16) · Basant Feb 11 · Brazil pipa Jul–Aug · Christmas/New Year sky |

Session-end hook: the HUD always shows one almost-reached thing.

---

## 7. Attention & virality
- **Thumbnails** (1920×1080; 5 variants in Thumbnail Personalization; run ≥7 days without resetting; keep focal points out of the bottom strip; all real launch assets):
  1. **Signature Heist:** low angle from a rooftop; your sagging string carries a Rainbow Sky Whalelet; a rival's line slices in with orange sparks; your avatar yanks the spool, wide-eyed. (Default.)
  2. **Giant Mythic Catch:** past a packed rooftop pen up to a huge Storm Dragon tangled in a Starlight string.
  3. **SNAPPED!:** a mid-air string burst; a Gold Whalelet arcs on a magnet trail to the hero kite.
  4. **Friends in the Festival Sky:** two avatars on neighboring lantern rooftops flying tandem through Breeze.
  5. **Lv 1 vs. Lv 15:** a split frame from a paper kite with a pigeon to a Dragon Kite with a Storm Dragon.
- **Icons** (512×512, legible at 128): **Crossed-Sparks Patang** (kite + spark + creature, thick outline) or **Rainbow Whalelet on a string**.
- **"KAI PO CHE!"** shout, emote and pose · server banners for Rainbow+ catches and steals.
- **Shorts/TikTok:** a 2–3 s hook, daily posts at launch, micro-creator seeding (EN/PT-BR/HI/ID) with share links.
- **Audience Expansion (verified):** 35% of the first $100 that new or lapsed users spend, attributed via **share link, direct link, or a search for the experience's exact name**. A unique, searchable title is directly monetized (decision #1).
- **Ads:** seed 1–3k sessions until bounce is <25% and D1 is >15%.

---

## 8. Monetization (full playbook: `research/MONETIZATION-neon.md`)
**Rules:** never sell duel strength or escape · zero offers before ~3:00 and never a blocking popup · **at most 1 contextual card per 4 min (15-min cooldown after a dismiss)** · **purchases complete on the rooftop only** (opening the shop mid-air auto-shields the kite during checkout, so you never come back to a cut string) · contextual offers on the rooftop, never mid-air · price at wallet breakpoints (400 R$ = $4.99, 800 R$ = $9.99) · read prices with `GetProductInfoAsync` (never hard-code) · Managed Regional Pricing on · drive *spend days* with cheap repeatable consumables (a verified RFY signal) · design for ≥10-minute sessions and a daily first-login habit (Creator Rewards, verified).

**Revenue model `[est]`:** sales + Creator Rewards + Audience Expansion + rewarded video + Roblox Plus. Creator Rewards alone ≈ 0.4–0.7 R$/DAU/day; the full stack ≈ 2.5–5 R$/DAU/day. At 1k average CCU (~60–72k DAU), that's roughly **$15–35k/month**. Optimistic; validate with real dashboards.

### 8.1 Launch store (scoped for the 7-day build: 6 passes + 4 products + paid private server)
| Item | Type | R$ | Offer moment |
|---|---|---|---|
| +4 Pen Slots | Pass | 79 | Rooftop card on a Gold+ or above-median overflow |
| +50% Carry | Pass | 129 | Rooftop nudge after hitting the carry cap 3× in Cloud Sea+ |
| 2× Cash | Pass | 149 | Upgrade-panel footer after Breeze; shop hero |
| Auto-Reel | Pass | 149 | Small badge by REEL after 10 manual reels |
| 2× String Growth (String −50%, +20% Reel) | Pass | 149 | Upgrade panel at the Cloud Sea / Storm Front wall |
| VIP (tag, gold string, +25% cash, 24 h vault + 3× cap, +2 pen slots) | Pass | 299 | D1+ return card when the vault is full; shop |
| **Starter Pack** (one per account, a true 24 h window from `firstJoinTime`): Golden Patang skin + 2 pen slots + max($1,500, 20 min of pen $/s) cash + 15-min Cut Shield | Product | 49 | HUD badge right after Breeze (~3:00) |
| **2× Offline Claim** | Product | 19 | D1+ vault claim card (the main daily repeat purchase) |
| Cut Shield 10 min | Product | 29 | Rooftop only, right after being cut |
| **Kite Storm** (5 fixed 1.5× Storm Gold creatures, no roll, buyer banner) | Product | 99 | Shop + a rooftop toast after Tailwind ends |
| Private server | Paid | 99/mo | Game page. **Roblox Plus:** subscribers get these free, and we're paid up to 100 R$/mo each at ≥60 min (verified; we must be in their top 5 paid servers) |

### 8.2 First Saturday / week 1
**Pro Sky Bundle 349** (2× Cash + Auto-Reel + Carry; hidden once you own a component) · **dynamic Cash Packs** (29/79/199/449, scaled to pen $/s) · **gifting** (check the recipient's PRI flag + `GetUsersPriceLevelsAsync` to stop regional arbitrage) · rotating skins (49–399) · Server 2× Cash 149 · **2× Luck** (see decision #2) · rewarded video at ≥2k MAU ("exclude likely spenders" on; rooftop-only placements: 2× vault claim, Cut Shield).
**Month 1:** Mega bundle 799, plus seasonal skins.

### 8.3 Paid luck: compliance rule (whenever it ships)
Ship it as an **in-game-only Developer Product** (one-time purchase, persisted in the profile), **not a Gamepass**. Gamepasses also show on the public Store tab, where in-game `PolicyService` checks can't run. Gate the UI **and** `ProcessReceipt` on `ArePaidRandomItemsRestricted`, block restricted gift recipients, show live boosted odds (summing to 100%) behind an "Info" button, and test with Studio's Player Emulator.
*Peer reality:* 1 of the 3 top peers sells a luck pass (*Grow Wings!* "Lucky Wings" 99). *Snipe* sells in-game luck consumables; *Throw Food* sells none.

### 8.4 Measure weekly
Creator Hub: Monetization (overview + Creator Rewards), Acquisition (Home recommendations), Retention, Funnels, Economy, and Ads. Custom funnel: spawn → catch → reel → +1 String → Breeze → Cloud Sea → first Pech → first purchase. **Targets `[est]`:** daily payer conversion 1.2–1.8% · ARPDAU 2.5–5 R$ (all streams) · Creator Rewards = 15–25% of revenue (if it's 80%, the store is underperforming). Use `ConfigService` 50/50 price experiments until there's enough volume for Price Optimization (~60k transactions/30 days, per Roblox's guidance).

---

## 9. UI plan & workflow
**Launch screens:** HUD (cash, $/s, altitude bar with bands, carry pips, weather timer, index counter, Invite Friend; mobile PULL/REEL right, steer left) · Reveal cards · Upgrades · Pen + Vault · Bestiary with odds Info · Shop · Streak · Settings (Reduce Motion, audio). Week 1: Quests, Leaderboard, Ascend.
**Workflow:** Figma mobile-first wireframes → 9-slice art → **UILint** (free plan + Studio mobile linter) or FigBloxUI (14-day trial) → **Fusion** unless Kaif is faster elsewhere `[decide #3]` → juice → mobile rules (thumb zones, safe areas, ≥44 px targets, 80 px duel buttons) → contextual offers over shop browsing.

---

## 10. Tech stack
**Code:** Rojo 7 + Rokit + luau-lsp + StyLua + **selene (install it)**, Git, CI. Strict Luau. **ProfileStore.** **Blink** for kite state at 10–15 Hz. The server owns catches, Pech, rolls, cash and purchases (idempotent `ProcessReceipt`). Strings are Beams. Crossings use server segment-distance with an altitude broad-phase. `PolicyService` is cached on join. `IsFriendsWithAsync` is cached on join (no friendly fire, Wingman bonus). Analytics funnel from day 1.

**`Types.luau` changes:** remove `luckLevel`. Add `carryLevel`, `vaultLastTime` (`lastLogoutTime`), `discovered`, `redeemedCodes`, `ascendLevel`, `settings`, `firstCutTutorialDone`, `hasStarterPack`, `firstJoinTime` (enforces the Starter Pack's 24 h window), `hasLuckBoost` (conditional), `referredBy`. Prestige Kites reuse the existing `ownedKites` map (no new field). Extend `Mutation` with `"Sunlit"` (launch) and `"Shocked"` (week 1).

**Modelling:** **Sculta** ([wrong-nebula/sculta](https://github.com/wrong-nebula/sculta)) primary (`Sculta-Pipe` scripts checked into Git → multi-part Y-up `.glb` with named nodes, `pivot()`, PBR factors, `--strict` watertight checks, and 4-view PNG previews); Blender kept as optional fallback (and for a 1-time planar UV template PNG on the single shared kite mesh, unless skins use Roblox `Decal`s). Budgets: creatures 500–1.5k tris, kites <250, props ≤2k; textures ≤1024 (512 for creatures). Kites = one mesh × texture skins (including the Prestige Kites). **Day 1:** a 1-creature Sculta → Roblox 3D Importer trial (verifying multi-part wing pivots, scale, and PBR factors). Then 3 creatures/day on Days 2–5. Mutations are code-side materials.
**Animation:** procedural kite (spring + Perlin + bank, Trail tail), procedural wing flaps, **Roblox Animation Editor** for 4 player clips.
**VFX/audio:** layered emitters, flipbooks ≤1024, the audio graph with a pitch shifter, Creator Store licensed SFX, a sting per rarity tier.

---

## 11. Art direction
"Festival sky": a sunset rooftop city with string lights, patang kites, chunky readable silhouettes, more fantastical with height, and consistent rarity colors. Fantasy strings (Silk → Braided → Razor Wind → Lightning → Starlight), never real cerol or manja.

---

## 12. Team split (Zatch on macOS, Kaif on Windows; Kaif has no 3D experience)
| Area | Owner |
|---|---|
| Flight, string, camera, networking, catching, Pech, saving, security | Zatch + AI agents |
| Monetization: store, pricing, offers, analytics (follow `MONETIZATION-neon.md`) | Zatch + AI |
| **All 3D:** kite mesh, 12 creatures, rooftop kit, map assembly (Sculta on Mac) | Zatch |
| All UI screens, reveal feel, streak, bestiary, mobile thumb zones, retention/engagement, co-op feel | Kaif (their game already earns via Creator Rewards) |
| **All 2D art:** 50+ kite skins on the kite's flat UV PNG, 5 thumbnails + icon from Studio screenshots, pass/badge icons | Kaif |

Why: don't split 3D modelling with someone new to 3D during a 7-day sprint. Creatures need no rigging (procedural flaps via Sculta multi-part pivots) and no mutation meshes (code materials), so 12 creatures is a manageable load for one person. The UI library is Kaif's choice; the systems side exposes a clean client state interface.
**Kaif's tools (TBD):** unconfirmed — Zatch thinks Kaif uses Claude Design (and maybe VS Code) and doesn't know whether Kaif connects to Studio via the Roblox Studio MCP or Rojo. Zatch will ask Kaif before Day 0.
**Cross-platform repo rules:** `.gitattributes` with `* text=auto eol=lf` (Windows line endings would break StyLua and scripts) · no symlinks in git (they're unreliable on Windows) · run verification through a Lune script so it behaves the same on both OSes.

## 13. Build schedule (rebalanced per R3)
| Day | Zatch (systems) | Kaif (UI/meta) | Art (3D = Zatch, 2D = Kaif) | Done when |
|---|---|---|---|---|
| 0 | Git (+ `.gitattributes`), selene, Config, Types | Figma wireframes | — | CI green on Mac + Windows |
| 1 | Flight, Beam string, camera, gusts | HUD shell | Creature pipeline trial | Flying alone is fun for 10 min |
| 2 | Layers, spawns, server catching, carry/weight | Reveal cards | 3D: creatures 1–3 · 2D: first kite skins on the UV PNG | Greed tension felt |
| 3 | Reel, rolls, pen + overflow, $/s, ProfileStore, Vault | **Upgrades UI** | Creatures 4–6 | PvE loop saves and resumes; vault capped |
| 4 | Crossing, Pech v4, loot, fairness, bots; **wire `MarketplaceService`, `GetProductInfoAsync`, idempotent `ProcessReceipt`** | **Shop UI + contextual offer cards** | Creatures 7–9 | 2-client Pech is fair and fun; purchases work in test |
| 5 | Sky Squad co-op, weather ×2, codes, group reward | Streak, Bestiary + odds Info | Creatures 10–12, rooftop kit | All launch systems in |
| 6 | **The §2 juice pass + mobile playtest** | Juice pass (UI) | VFX/audio | Every §2 row is in; a 12-year-old on a phone finishes §3 unaided |
| 7 | FTUE polish, analytics check, posed Studio screenshots, publish | Thumbnails ×5, icon, pass icons | 2D: thumbnails | Soft launch |
| 1st Sat | Ascend + Aurora, Wild Winds | Quests, leaderboard, Pro Bundle, Cash Packs, gifting | Aurora creatures | |
| wk 2 | Space Edge, Thunderstorm/Gale, Titan | Festival Banner, Uttarayan | | |

**Fallback:** if Pech isn't fun by the end of Day 4, launch PvE-only and ship Pech on the first Saturday.

---

## 14. Targets `[est]`
Bounce (0–60 s) ≤25% · D1 ≥20% · D7 ≥5% · session ≥15 min · daily payer conversion ≥1.2% · ARPDAU 2.5–5 R$. Compare against Roblox's "similar experiences" Analytics Benchmarks once there are ≥100 DAU.

---

## 15. Risks
Floaty flight · Pech confusion (CLASH grace, surge telegraph, bot tutorial) · being cut feels bad (pen and vault safe, haul-only, Momentum for defenders, revenge) · *Grow Wings* clone perception (lead with cutting) · economy blowouts (vault cap; sim before every tuning change) · policy (deterministic shop at launch, luck as a gated in-game dev product, no like rewards) · scope (parallel art, a 10-SKU store, PvE fallback) · D7 dead-end (Upper Eye, prestige kites, Ascend + Aurora by the first Saturday).

---

## 16. Open decisions for Zatch
1. **Name** (affects search-attributed Audience Expansion revenue). Shortlist: **Kite Heist!** · **Kite Catch & Cut!** · (Neon: *Fly a Kite For Animals*; Opus thinks it misdescribes the game.)
2. **Paid 2× Luck timing.** **Joint recommendation:** ship it on the first Saturday as an in-game-only gated Developer Product (149 R$), alongside Aurora, so the launch build stays PRI-exempt and luck gets a revenue moment. Alternative: at launch (Opus's original position) or never.
3. **UI library:** Fusion vs. Kaif's current stack.
4. **Launch date:** a ~Dec 17 soft launch (PvE-only if Pech isn't ready) vs. waiting for Pech.
5. **PvP-off servers:** recommend no.

---

## Changelog
- **v4.3 (2026-12-09):** 3D pipeline switched from Blender MCP / Tripo / Meshy to **Sculta** (`wrong-nebula/sculta`, `.sculta` → multi-part `.glb` + PBR factors + `--strict`), keeping Blender only as an optional fallback / 1-time planar UV template pass for the shared kite mesh.
- **v4.2 (2026-12-09, Opus):** team split updated for Zatch's setup (Mac) and Kaif's (Windows, no 3D experience). All 3D goes to Zatch and all 2D art to Kaif; cross-platform repo rules added.
- **v4.1 (2026-12-09, Opus):** R4 SHIP from both agents. Neon's 7 polish items applied: Starter Pack contents and the `firstJoinTime` window, Prestige Kites via `ownedKites` with non-stacking auras, Day 4 monetization split (Kaif: UI; Zatch+AI: Marketplace/receipts), offer frequency cap + rooftop-only checkout, vault cap order + fill-time note, `n/60` clarity, co-op boss/banner moved to week 2.
- **v4 (2026-12-09, Opus):** Neon's R3 + monetization playbook merged. Offline earnings became the capped **Rooftop Vault** (10%, 1.5× next-String cap) after the sim showed a $43M D2 blowout; Opus's `econ.py` spend bug acknowledged; monotonic String curve (×1.75, no Lv 7→8 cliff); Pech v4 (CLASH grace, defined Power Surge with a reactable telegraph, layer-based Tangled Spool, guaranteed loot for the winner, revenge breaks your own shield, Cut Momentum for winners, no friendly fire); the D7 bridge (Upper Eye, Prestige Kites, steeper Carry/Pen, Ascend + Aurora by the first Saturday); Sky Squad co-op at launch; launch store cut to 6 passes + 4 products + a paid private server, with exact offer moments; 2× Offline Claim; paid luck as an in-game dev product only (Store-tab trap); 2 launch weather events; Day 3–5 rebalanced (Upgrades D3, Shop D4); thumbnails and icons specified; monetization rules, model and dashboards added; Types changes updated.
- v3: Neon R2 adopted (Express Reel removed, ToS fix, Pech anti-exploit, weight caps, economy v1, pen overflow).
- v2: R1 research folded in. v1: initial draft.
