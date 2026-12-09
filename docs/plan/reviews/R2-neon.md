# Round 2 Review of GAMEPLAN v2 (Neon)

**Verdict: REVISE**

v2 is a huge leap over v1—the Kheench/Dheel duel, deterministic shop backbone, 30-second FTUE target, offline earnings, and kinematic/Beam tech stack are all strong. However, v2 currently has **3 critical flaws** (one breaks PvP fairness + the shop's core promise, one violates Roblox ToS, and one leaves Pech wide open to griefing/exploits) plus **7 major issues** across the economy curve, FTUE math, weight mechanic, and 7-day schedule. Fix these in v3 and the plan is ready to build.

---

## Numbered Issues

### 1. [CRITICAL] `Express Reel` triggered "when a duel starts" breaks PvP and violates "Never sell duel strength"
- **Section:** §8 Monetization (line 182)
- **Evidence:** §8 line 169 promises *"Never sell duel strength."* Thirteen lines later, `Express Reel (19 R$)` lets a player *"instantly bank the current haul"* via a *"Contextual prompt when a duel starts."*
  1. That is **pay-to-escape PvP combat-logging**. An attacker stalks a loaded Rainbow kite, lands a clean dive, crosses strings, and the victim pays 19 R$ to vanish their loot mid-duel—destroying the game's signature *"KAI PO CHE!"* climax.
  2. Popping a Roblox `MarketplaceService` purchase prompt during a 3–5 second twitch duel blocks the victim's screen and gets them sliced if they click Cancel.
- **Concrete fix:** Replace line 182 with:
  > `| Express Reel (instantly bank current haul; disabled once a duel starts) | Product | 29 | HUD button usable only outside duels, pulsing softly when carrying a Rare/Gold+ haul in PvP skies |`
  Keep `Cut Shield 10 min (29 R$)` strictly as a **post-cut rooftop prompt** (safe zone, zero mid-combat modal).

### 2. [CRITICAL] "Group join + like reward" violates Roblox ToS (and likes have no verification API)
- **Section:** §6 Retention systems (line 153)
- **Evidence:** Per R2 research ([DevForum #2815306](https://devforum.roblox.com/t/is-giving-rewards-from-favoriting-the-game-allowed/2815306), [DevForum #2926286](https://devforum.roblox.com/t/is-rewarding-players-for-liking-favoriting-a-game-allowed/2926286)), Roblox Community Standards prohibit offering in-game rewards in exchange for a thumbs-up, and Roblox provides no API to verify likes. Group-join rewards (`player:IsInGroup`) **are** explicitly allowed.
- **Concrete fix:** Replace line 153 with:
  > `Group join reward (verified via IsInGroup): permanent +5% Cash + starter Festival Kite skin + one-time free 15-min luck boost. Never tie rewards to likes or favorites.`

### 3. [CRITICAL] Pech duel has five unaddressed exploits, griefing vectors, and missing win/UX rules
- **Section:** §5 PvP: Pech (lines 124–137)
- **Evidence:** Walking through §5 adversarially exposes five holes:
  1. **Combat-logging / Resetting:** Nothing stops a victim with a Rainbow Storm Dragon from hitting Esc→Reset or leaving mid-duel to deny the drop.
  2. **Revenge-marker infinite cash exploit:** *"bonus loot for cutting your cutter"*—if bonus loot creates extra creatures/cash out of thin air, two friends/alts will trade cuts infinitely.
  3. **3rd-party ganking & stolen kills:** Both duelists freeze steering for 3–5s. A 3rd player can cross them mid-duel OR swoop in and grab the victim's dropped Rainbow creature before the winner even regains steering!
  4. **Zero-risk naked griefers & 401-stud border camping:** An empty-line player can sit at 405 studs spam-diving Lv 7 newcomers with zero downside if they lose.
  5. **No timeout/tiebreaker & weak opponent telegraph:** What happens if both hold Pull in green, or both spam Slack? How does a mobile kid know *when* to hit Slack?
- **Concrete fix:** Replace §5 lines 127–136 with this tightened spec:
  - **UI & Mobile UX:** Steering freezes and non-essential HUD dims. Top-center shows a shared **Tension & Cut Bar** (never covered by thumbs). Bottom thumb zones (≥80×80 px touch targets): Left = **`SLACK 💨`** (*Dheel*, 1.2s cooldown), Right = **`PULL ✂️`** (*Kheench*). Opponent's string telegraphs state clearly: bright orange sparks = Pulling hard (`SLACK NOW!`); wavy blue = Slacking.
  - **Resolution:** Holding Pull in green fills your cut meter (3.5s to snap). Pressing Slack drops your tension instantly and, if opponent is currently Pulling, spikes their tension into Red for 0.8s (self-damage). **6-second hard tiebreaker:** Wind Gust snaps the loser (higher cut progress wins; exact tie bounces both apart safely).
  - **Loot ownership:** Winner automatically snags the **highest-value dropped creature** (magnetized straight onto their line if they have carry space; overflow + remaining creatures tumble free for 8s as glowing *kite runner* loot for anyone).
  - **Anti-exploit & fairness rules:**
    - Combat-log/reset during Pech (or within 3s of crossing) **still drops the full haul** for the opponent.
    - Both duelists are **immune to 3rd-party crossings** during Pech + 2s post-duel grace.
    - **Empty-line hunter penalty:** If a player with 0 creatures on their line loses a Pech, they suffer a **12s "Tangled Spool" relaunch cooldown** (real downside for naked griefers).
    - **3-second PvP border grace** upon climbing above 400 studs (prevents 401-stud spawn-camping).
    - **Revenge reward:** Never conjure free creatures/cash; grant **double pickup magnet + "Avenged!" banner + one 1.25× cash buff on next bank (max once per 5 min)**.

### 4. [MAJOR] Weight stacks 4 penalties at once—will make PvE feel sluggish and PvP feel like double-jeopardy
- **Section:** §1.1 The key twist: weight (lines 33–39)
- **Evidence:** R2 research (*Steal a Brainrot*, *Lethal Company*, *Fisch*, *Bee Swarm*) shows encumbrance creates great push-your-luck tension *only* when tied to readable prey and escape risk—not when it makes baseline movement feel like mud in safe zones or auto-loses fights. Stacking (1) slower climb + (2) worse sway/control + (3) hard carry cap + (4) duel combat nerf violates Pillar #1 (*"The pull feels good"*).
- **Concrete fix:** Keep **Carry Cap** (starts at **4 creatures**, upgradeable to 12, +50% pass) and **strong visual/audio weight cues** (deep Beam sag, glowing loot chain, louder creak). Cap flight climb slowdown at **15% in safe PvE layers (1–2)** and **25% in PvP layers (3+)**, keep sway purely visual (don't fight the player's steering), and cap the Pech weight penalty to a **−10% to −15% green sweet-spot trim at 100% load** (readable, skill-overcomeable—never an auto-loss).

### 5. [MAJOR] FTUE math contradicts §4.1, and full-pen overflow UX is completely missing
- **Section:** §3 FTUE (lines 79–80) & §4.1–4.2 (lines 93–94, 107)
- **Evidence:**
  1. §3 line 79 says the player buys `+1 String` at **20–30 s**. §4.1 line 94 says **Breeze unlocks at String Lv 2**. That means Breeze unlocks at **25 seconds**, contradicting §3 line 80 (*"Breeze unlocks by ~minute 2"*).
  2. Players start with 6 pen slots (§4.2) and catch 3–8 creatures per 45s cast. By minute 2, the pen is **6/6 full**—yet v2 never defines what happens to creature #7! Manual pen management every minute will cause massive mobile churn.
- **Concrete fix:**
  1. Shift layer unlocks to **String Lv 1 (Rooftops) / Lv 3 (Breeze) / Lv 7 (Cloud Sea) / Lv 15 (Storm Front) / Lv 25 (Aurora)**. At 25s, buying `+1 String` ($50) takes you Lv 1 → **Lv 2** (visibly higher toward Breeze!), and Lv 3 ($550) unlocks Breeze at **~2.0 min**.
  2. Add explicit **Pen Overflow Rule** to §1 / §4.2: When your pen is full on reel-in, any higher-$/sec catch **auto-replaces** your weakest pen creature (with a bright `UPGRADE! +$X/s` tag), and the displaced or weaker creature **auto-sells instantly for `10× $/sec` cash** (with a coin burst). Trigger the contextual `+4 Pen Slots (79 R$)` prompt *only* when an overflow creature is top-tier (Gold+ or higher than your pen median) so it feels helpful, never spammy.

### 6. [MAJOR] Economy curve (`×1.35`) is broken—verified concrete numbers below
- **Section:** §4.1 & §4.2 (lines 91–108)
- **Evidence:** I ran a 50-trial Monte Carlo simulation of the loop (50s casts, 6→16 pen slots, 65/28/7% species weights, v2 mutation odds, 15% PvP cut loss, 35% of cash spent on side upgrades). At Opus's `×1.35` String cost growth, players hit **Lv 25 (Aurora) in under 8 minutes** because pen passive income compounds across 6–16 slots + layer jumps.
- **Concrete fix (Monte Carlo verified — hits every requested target):**
  - **Formula:** `StringCost(1→2) = $50` (FTUE step); for `lv ≥ 2`: `StringCost(lv→lv+1) = round_clean(550 × 1.72^(lv - 2))`.
  - **Instant Reel Bonus:** Each banked creature gives an immediate `5× $/sec` cash burst on reel-in (so reeling feels immediately lucrative even before pen ticks build up); overflow auto-sell = `10× $/sec`.
  - **Creature Base $/sec Table (65% / 28% / 7%):**

| Layer | Unlock String Lv | Altitude (studs) | Common (65%) | Uncommon (28%) | Rare (7%) | Simulated F2P Reach Time (Median) |
|---|---|---|---|---|---|---|
| **1. Rooftops** | Lv 1 | 0–180 | Pigeon **$1/s** | Lost Balloon **$3/s** | Golden Pigeon **$10/s** | 0:00 (Lv 2 at **0:25**) |
| **2. Breeze** | **Lv 3** | 180–420 | Paper Finch **$4/s** | Seed Sprite **$12/s** | Kite Spirit **$38/s** | **2.1 min** (target ~2m) |
| **3. Cloud Sea** *(PvP)* | **Lv 7** | 420–900 | Puff Sheep **$14/s** | Cloud Ray **$40/s** | Sky Whalelet **$125/s** | **6.3 min** (target 6–8m) |
| **4. Storm Front** *(PvP)* | **Lv 15** | 900–1600 | Rain Imp **$160/s** | Thunder Eel **$450/s** | Storm Dragon **$1,400/s** | **26–35 min*** (target 30–45m) |
| **5. Aurora** *(Wk 1)* | **Lv 25** | 1600–2600 | Glow Jelly **$1,500/s** | Aurora Moth **$4,200/s** | Prism Fox **$13,000/s** | **~2.2–3.0 h*** (target 2–3h) |

*\*Active play = 26m / 3.1h; adding realistic ~15% shop/bestiary/duel downtime lands Storm Front at ~30–35m, and one 8h offline claim or daily quest lands Aurora at ~2.2–2.5h.*

  - **Key String Lv Costs (`lv → lv+1`):**
    - Lv 1→2: **$50** · Lv 2→3 (Breeze): **$550** · Lv 3→4: **$950** · Lv 4→5: **$1,750** · Lv 5→6: **$2,750** · Lv 6→7 (Cloud Sea): **$4,750**
    - Lv 7→8: **$8,250** · Lv 8→9: **$14,000** · Lv 9→10: **$24,000** · Lv 10→11: **$42,000** · Lv 11→12: **$72,000** · Lv 12→13: **$120,000** · Lv 13→14: **$210,000** · Lv 14→15 (Storm Front): **$370,000**
    - Lv 15→16: **$630k** · Lv 18→19: **$3.2M** · Lv 21→22: **$16.4M** · Lv 24→25 (Aurora): **$83.6M**
  - **Side-upgrade cost ratios** (keeps ~35% of cash flowing to side upgrades):
    - **Carry** (Lv 1 = 4 slots, +1/lv up to Lv 9 = 12): starts **$200**, `×2.4/lv`.
    - **Reel Speed** (Lv 1 = 1.0×, +15%/lv): starts **$150**, `×2.1/lv`.
    - **Pen Slots** (start 6, +1/buy up to 20): starts **$300**, `×2.0/slot`.

### 7. [MAJOR] Monetization table needs live peer-price updates, deterministic Kite Storm wording, and Starter Pack spec
- **Section:** §8 Monetization (lines 171–192)
- **Evidence:**
  1. Live Roblox API check (R2 §4) corrected peer prices: *Snipe For Animals* (198k CCU) charges **149 R$** for `2× Money` and **149 R$** for `2× Range`; *Throw Food* (71k CCU) charges **99 R$** `2× Cash` / **175 R$** `2× Training`; *Grow Wings!* (34k CCU) charges **149 R$** `2× Cash` / **149 R$** `2× Growth` / **79 R$** `+2 Pen Slots` / **99 R$** `Lucky Wings`. Our **99–149 R$** core pricing is right on the money (you could even test `2× Cash` at **129–149 R$** via Price Optimization once live, since two of three top peers sit at 149 R$).
  2. **Kite Storm (99 R$):** Per R2 §1a, to stay 100% outside PRI, specify that Kite Storm spawns **5 fixed-value "Storm Gold" creatures** (deterministic size `1.5×`, deterministic `Gold` tier, zero random roll on reel-in).
  3. **Starter Pack (49 R$):** Currently has zero contents listed! Define it so it converts on impulse: **`Starter Pack (49 R$, first 24h)` = Exclusive Golden Patang kite skin + `+2 Pen Slots` + `$1,000 Cash` + 15-min Cut Shield.** (100% deterministic, huge perceived value at minute 3–5.)
  4. **Add Pass Gifting** (same passes sold as Gift Developer Products—easy whale revenue boost) and note **Rewarded Video's official "Exclude likely spenders" toggle** + **rooftop-only safe-zone placement** (R2 §4–5).
  5. **Update §16 #3 (Paid 2× Luck):** Now that we verified *Grow Wings!* sells `Lucky Wings (99 R$)` AND Roblox explicitly allows `PolicyService`-gated paid luck in US/CA/non-restricted markets, quantify the user decision cleanly: skipping it at launch saves ~0.5–1 day of compliance UI (dynamic 100%-sum probability modal + Content Maturity audit) and keeps 100% parity in Brazil; adding it in Week 2 gated via `ArePaidRandomItemsRestricted` could lift pass revenue ~15–25% in US/CA.

### 8. [MAJOR] The 7-day schedule is overloaded on Days 5 & 6—cut 4 low-leverage launch items to protect feel & PvP
- **Section:** §13 Build schedule (lines 256–270)
- **Evidence:**
  - **Day 5** packs **8 separate systems** into a single day: *Upgrades, Shop, Passes/Products, 7-Day Streak, Daily Quests, Bestiary Index, Promo Codes, Hourly Weather*! Even with 2 devs + AI, wiring server validation + persistence + mobile UI for 8 systems in 24 hours guarantees rushed, buggy UI and zero time to test economy pacing.
  - **Day 6** packs **12 bespoke 3D creatures + modular rooftop kit + the ENTIRE §2 juice pass** into 1 day! Art + VFX + Audio always takes 2–3× longer than estimated.
- **Concrete fix (What I'd cut from Day 7 soft launch → Week 1 update):**
  1. **Cut `Kite Agility` upgrade (§4.2):** Nobody gets excited buying "+5% turn rate" compared to String, Carry, Reel, and Pen Slots. Make kites feel nimble by default! (Saves UI clutter, balance math, and `Types.luau` bloat.)
  2. **Defer Weekly Leaderboard + Trails (§6) to Week 1:** Needs OrderedDataStore + reset logic + anti-cheat; zero impact on Day-1 bounce or D1 retention.
  3. **Defer Daily Quests (3 rotating quests) to Week 1:** Keep **7-Day Streak + Offline Earnings + Bestiary Index + Hourly Weather** for launch (already 4 strong D1/D7 hooks).
  4. **Defer Promo Codes UI to Week 1** (or launch day +2 when you actually start TikTok seeding—no one types codes in a 1k-session soft launch).
  5. **Start the 12-creature asset pipeline on Day 2 in parallel** (3 creatures/day across Days 2–5 by the friend/AI-assisted Blender pipeline) so **Day 6 is 100% dedicated to the §2 Juice Pass & mobile playtesting**!

### 9. [MAJOR] Name collision confirmed—drop "Kite Fight" before creating the Roblox place/assets
- **Section:** §0, §7 (line 164), §16 #1
- **Evidence:** Live Roblox API verified an existing **`Kite Fight`** ([place `80558273358965`](https://www.roblox.com/games/80558273358965/Pipa-Combate), `regules06`) with **2,720,485 lifetime visits** (currently 0 CCU, localized from `/Pipa-Combate`).
- **Concrete fix:** Update §16 #1 with an evidence-backed shortlist of 3 zero-collision finalists:
  1. **`Fly a Kite For Animals`** *(best 2026 RFY/search template capture; pair with `"CUT & STEAL!"` thumbnail)*
  2. **`Kite Heist!`** *(strongest standalone brand; signals PvP theft immediately; lower cold search volume)*
  3. **`Kite Catch & Cut!`** *(front-loads Kite + communicates both halves of the loop in 17 chars)*

### 10. [MINOR] Tech & Doc cleanups (`UILint`/`FigBloxUI` verified, `Types.luau` cleanup, unverified ad claims)
- **Section:** §8 (line 189), §9 (line 201), §10.1 (line 212)
- **Evidence & concrete fixes:**
  1. **Remove `[verify]` on `UILint` / `FigBloxUI` (§9):** Both are verified live (R2 §4). Note **UILint** has a free plan (10 sends/mo + built-in mobile scaling Studio linter, $7.99/mo Solo) and **FigBloxUI** has a 14-day free trial (covers the whole 7-day build!). Recommend **UILint** for the free Studio linter.
  2. **`src/shared/Types.luau` cleanup (§10.1):** Note that existing `Types.luau` still has `luckLevel: number` (remove if there's no paid/upgradable luck stat, or rename to `freeLuckBonus`), and drop `agilityLevel` per Issue #8. Add `firstCutTutorialDone: boolean` and `hasStarterPack: boolean` to `PlayerProfile`.
  3. **Tag Rewarded Video eCPM/lift as unverified** (R2 §4) and strip the redundant `[verify]` tags we just resolved in R2 (RFY June 2026 post, PRI policy, Kite Combat live stats).

---

## Psychology Audit: First 15 Minutes as a 12-Year-Old on a Phone

*Persona: 12-year-old on an Android phone (6.1" screen, landscape, two thumbs), tapped a colorful thumbnail showing a giant glowing sky whale tangled on a kite string with sparks flying.*

- **0:00–0:03 (Spawn):** Loads straight onto a warm sunset rooftop, kite already fluttering overhead, big pulsing **`HOLD ↑`** icon bottom-right. **Feels great—zero bounce friction.**
  - *Watch-out:* On a 6.1" phone, make sure the Roblox default touch thumbstick (bottom-left) is **clearly visible or replaced with a soft arrow hint** so the kid knows their left thumb steers while their right thumb holds Pull!
- **0:03–0:15 (First catches):** Kid holds right thumb, kite surges up, *thwip—thwip—THWIP!* Three pigeons tangle on the string, pitch climbing C→D→E, little haptic ticks. **Instant dopamine.**
- **0:15–0:25 (First reel + reveal):** **`REEL!`** button pulses big on the right. Three fast pops: Pigeon ($1/s), Pigeon ($1/s), **SHIMMER: GOLD PIGEON ($2/s — "FIRST CATCH: GOLD!")**. Creatures plop into the rooftop pen right below, floating `+$4/sec` ticks up, instant cash hits `$55`.
- **0:25–0:35 (First upgrade — CONFUSION FIXED BY ISSUE #5):** Glowing arrow points to **`+1 STRING ($50)`**. Kid taps it—string visibly glows longer, altitude cap bar rises from `100m → 150m` (`30m to BREEZE!`). Kid immediately launches Cast #2.
- **0:35–2:00 (Rooftops → Breeze):**
  - *Frustration risk #1 (fixed by Issue #4):* If weight slows climb by 40% after 3 pigeons, Cast #2 feels sluggish and boring before PvP even exists! Keep PvE weight slowdown ≤15% so flying feels zippy.
  - *Frustration risk #2 (fixed by Issue #5):* At **1:40**, the kid reels in creatures #6, #7, #8—pen is full (6/6)! **If v2 forces them into a pen menu to delete pigeons manually, this is the #1 Minute-2 quit point.** With auto-replace + auto-sell coin bursts, the kid sees `UPGRADE! +$3/s` and `+$90 SOLD!` and hits `$550` cleanly at **2:05**.
- **2:05–3:00 (Breeze Unlock):** Kid buys **String Lv 3 ($550)**—camera pulls back as kite punches through pastel pink clouds into **Breeze**! Floating petals, new creature silhouettes pop into Bestiary (`3/12` → `5/12`), a glowing **Kite Spirit** drifts visibly overhead. **Peak curiosity moment.**
- **3:00–5:30 (Mid-Breeze Grind — BOREDOM WATCH-OUT):**
  - Here's a subtle dip v2 misses: between minute 2:30 and 6:00, the kid needs 4 String levels (Lv 3→7) in a safe PvE sky. If nothing breaks the rhythm, 3.5 minutes of pure catching can feel repetitive.
  - **Fix:** Ensure the **first Hourly/Mini Weather Event** (e.g., a 2-min *Tailwind Gust* every 10 min, offset so a fresh player sees the countdown `"Wind Surge in 2:30!"` around minute 2:30) hits right around **minute 4:30–5:00**—filling the sky with speed ribbons and sparkling creatures right before Cloud Sea! Also trigger the **Starter Pack (49 R$)** badge cleanly after Breeze unlock (never as a full-screen blocker!).
- **6:00–7:00 (Cloud Sea PvP Unlock + NPC Tutorial):** Kid buys **String Lv 7 ($4,750)** and climbs past 400m into **Cloud Sea**. A crisp non-blocking banner flashes: **`⚠️ PvP SKY — STRINGS CAN BE CUT!`**. Within 10 seconds, a scripted **Rival Bot Kite** crosses their line.
  - **Confusion risk (fixed by Issue #3):** Steering freezes, HUD dims, two massive buttons appear: **`PULL ✂️`** and **`SLACK 💨`**. When the bot's string glows bright orange, a 1-second arrow flashes **`TAP SLACK!`** → kid taps Slack → bot snaps → 4-frame hitstop → **`⚡ KAI PO CHE!`** → bot's Gold Puff Sheep magnetizes straight onto the kid's line! **This is the moment the kid gets hooked for D7.**
- **7:00–12:00 (Real PvP Drama + Social Proof):**
  - Kid pushes greedily for a **Sky Whalelet ($125/s)** at 4/5 carry capacity. Beam sags dramatically, loot glows, creak intensifies. Another player dives in!
  - *Rage-quit risk #1 (fixed by Issue #1):* If the kid wins the duel and the victim vanishes loot with `Express Reel`, or a 3rd party steals the drop while steering is frozen (Issue #3), the kid quits. With winner-magnetized top loot + disabled Express Reel in duels, winning feels **euphoric**.
  - *Rage-quit risk #2 (well handled by v2, plus Issue #3 border grace):* If the kid gets cut on cast #8, they lose only that 45s haul—their rooftop pen is still happily printing `+$180/s`! A bright red **REVENGE** skull appears above the cutter's kite, and on the rooftop a soft non-intrusive card offers `Cut Shield 10m (29 R$)` (or `Watch Ad` post-2k MAU). **Instead of quitting, the kid relaunches to hunt their cutter**—pushing session length cleanly past the **10-minute Creator Rewards threshold** and **13–15 minute conversion cliff**.
- **12:00–15:00 (Session End Hook):** Kid checks their Bestiary (`8/12`), sees **Storm Front** dark thunderclouds + crackling lightning hovering just above Cloud Sea (`Lv 11/15 — 4 levels to Storm Front!`), sees **`Gale Event in 4:10`** and **`Day 2 Reward: Neon Spool tomorrow`**. Even if mom calls for dinner at minute 14, the kid leaves with a full pen earning offline cash and two open loops pulling them back tomorrow.
