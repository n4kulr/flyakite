# Round 3 Review of GAMEPLAN v3 (Neon)

**Verdict: REVISE**

v3 is close to build-ready—the R2 Pech anti-exploit backbone, deleted Express Reel, ToS-compliant group reward, capped weight penalties, and parallel creature pipeline all landed cleanly. However, running an independent multi-day simulation (`sim/econ_r3.py`) and an adversarial pass on §5 Pech v3 uncovered **3 critical flaws** (an overnight offline-earnings explosion that breaks Day 2, a bug in `econ.py` that misled the v3 early-cost tuning + created a 3.76× Lv 7→8 cliff, and 4 mechanical/mobile UX holes in Pech v3) plus **4 major issues** (D7 Storm Front dead-end, Day 5 overscoping, a Gamepass Store-tab PRI compliance trap on Paid Luck, and a missing launch co-op hook). One clean v4 pass resolves all of them and puts the plan at `SHIP`.

---

## Numbered Issues

### 1. [CRITICAL] 100% Offline Pen Earnings Explode the Entire Launch Economy on Day 2 Morning
- **Section:** §4.3 Income (line 112), §6 Retention systems (line 159)
- **Evidence:** v3 specifies offline pen earnings at 100% of `sum($/sec)` with an **8 h cap (28,800 s)** for F2P and **24 h (86,400 s)** for VIP. Running `sim/econ_r3.py` (N=300, fixed 35% side spend):
  - A **15-min Day 1 F2P player** logs off at String **Lv 13** (Cloud Sea, pen `$1,496/s`). After 8 h offline, they wake up on Day 2 to **$43,084,464**—instantly jumping **Lv 13 → Lv 21** (+8 String levels!), **skipping the Storm Front (Lv 15) unlock on the rooftop without flying once**, and **maxing Carry (12/12) and Pen Slots (20/20)** at `t = 0` on Day 2.
  - A **30-min Day 1 F2P player** logs off at **Lv 18** (`$19,054/s`) and wakes up to **$548.8M** (VIP 24 h: **$1.62 BILLION**), instantly buying **String Lv 26–28**—past Week 1's unreleased Aurora layer before Day 2 even begins.
  - Even dropping offline rate to 20% uncapped still hands a 15-min player `$8.4M` (Lv 13 → Lv 18) and maxes Carry/Pen overnight.
- **Concrete fix:** Frame offline income diegetically as a **Rooftop Cash Vault** in §4.3 and §6:
  1. **Offline rate:** **10% of active pen `$/sec`** (up to 8 h F2P / 24 h VIP).
  2. **Vault capacity cap (scales with String Lv):** **F2P max = `1.5×` current next-String cost**; **VIP max = `3.0×` current next-String cost** (and post-2k MAU Rewarded Video `"2× Offline Claim"` doubles the claim to `3.0×`).
  3. **Sim-verified result (`sim/econ_r3.py`):** A 15-min Day 1 player (Lv 13) wakes up on Day 2 to **~$324k** → buys **+1 String (Lv 13 → 14)** + 1 side upgrade, putting them **one thrilling flight away from unlocking Storm Front (Lv 15)** instead of skipping past it! A 30-min player (Lv 17) wakes up to **~$3.04M** (VIP `$6.08M`) → +1–2 String levels, preserving the entire D2–D7 curve.

### 2. [CRITICAL] Opus's `econ.py` Has a Dead-Variable Bug (`sidecash = 0`), Making v3's Softened Early Curve Too Fast with a 3.76× Cliff at Lv 7→8
- **Section:** §4.1–4.2 (lines 93–108), `sim/econ.py` (lines 13, 35)
- **Evidence:**
  1. In `sim/econ.py`, line 13 sets `sidecash = 0` and **never increments `sidecash` anywhere**. On line 35 (`sidecash >= side*(cash) or min(cl,rl,pl) > cash`), `0 >= 0.35 * cash` is always false—so `econ.py` / `econ2.py` forced players to buy *every* cheaper Carry/Reel/Pen upgrade before ever buying String. That artificially doubled early reach times on R2's curve (4.2m Breeze / 9.5m Cloud Sea).
  2. Fixing the 35% side-spend ratio in `sim/econ_r3.py` (N=300) reveals that v3's softened early costs (`$250/$450/$800/$1,300/$2,200`) run **too fast and break §3's FTUE timeline**:
     - **Breeze:** **1.4 min** (2 casts—before players finish tasting Rooftops; §3 says 2.5–3 min).
     - **Cloud Sea (PvP):** **4.2 min**—**before** §3's 4:30–5:00 Tailwind mini-event!
     - **Storm Front:** **21.7 min** F2P (**11.2 min** for a `2× Cash + 2× String` payer—completing all launch layers in Session 1!).
  3. v3's hand-edited early table jumps from **`$2,200` (Lv 6→7)** to **`$8,280` (Lv 7→8)**—a jarring **3.76× wall** right after entering Cloud Sea (every step before is ~1.65× and every step after is 1.72×).
- **Concrete fix:** Replace §4.2's String cost curve with a monotonic smooth formula (zero cliff) verified in `sim/econ_r3.py`:
  - **Lv 1→2:** `$50` (FTUE step)
  - **Lv 2→3 (Breeze):** `$450` · **3→4:** `$800` · **4→5:** `$1,400` · **5→6:** `$2,450` · **6→7 (Cloud Sea):** `$4,300`
  - **Lv 7+:** `round(4300 × 1.75^(lv − 6))` → Lv 7→8 `$7,525` (clean **1.75×** step!), Lv 14→15 (Storm Front) `$378k`, Lv 24→25 (Aurora) `$102M`.
  - **Sim-verified active medians (Balanced 35% side, N=300):** Breeze **2.4 min** (~2.5–3m real play), Cloud Sea **5.1–6.0 min** (~6–7m real play, cleanly after Tailwind!), Storm Front **22.5 min active** (~28–32m real play with shop/duel downtime), Aurora **146 min** (~2.5–3h). *(Optional: raise late exponent to `1.80` or raise Storm Front to Lv 16 if you want Storm Front pushed to Session 2 / ~40m.)*

### 3. [CRITICAL] Pech v3 (§5) Has Four Exploits / Mobile UX Traps + a Defender Fun Deficit
- **Section:** §5 PvP: Pech (lines 130–152)
- **Evidence (adversarial walkthrough of §5):**
  1. **Undefined "pull spike" & impossible 0.4 s mobile reaction window (line 137):** §5 says Slack counters *"within 0.4 s of the opponent's pull spike,"* but never defines what triggers a pull spike! Worse, human visual reaction time (~250–350 ms) + BR/IN/ID mobile latency (~120–200 ms RTT) = **370–550 ms**—making a 0.4 s window mathematically unreactable on mobile!
  2. **Frame-1 self-damage trap on mobile transition (lines 41, 133, 136):** During flight, the player's right thumb is **already held down** (`Kheench`/climb). The instant Pech triggers, that exact right-thumb position becomes `PULL ✂️`—so players holding climb into a crossing immediately push tension into red before realizing a duel started.
  3. **Three residual exploits/edge cases:**
     - **1-Pigeon griefing bypass (line 146):** Tangled Spool (12 s cooldown) only triggers at `0 creatures`. A griefer snags **1 Rooftops Pigeon (`$1/s`)** on the 2-second climb up, bypassing the 12 s penalty while risking `$1/s` against `$1,400/s` Storm Front hauls.
     - **Winner Carry-Full loot drop bug (line 140):** *"magnets onto the winner's line (if there's carry space)."* When two 4/4 loaded players duel and the winner beats someone holding a Rainbow Sky Whalelet, having a full line means **the grand prize fails to magnet and tumbles away** while steering is still unfreezing!
     - **Post-cut 20 s shield blocks your own Revenge hunt (lines 131, 148–149):** Line 131 requires *"Neither player is shielded."* A cut player who relaunches in 10 s to hunt their red-marked cutter bounces off harmlessly because *their own* 20 s shield is still active!
  4. **Is Pech FUN for both sides? Not yet for the loaded defender:** An attacker risks little for a huge jackpot; a loaded defender who wins a clutch Pech against a naked hunter gets **zero reward**—just 5 s of stalled climb while a second vulture lines up on their sagging beam.
- **Concrete fix (tighten §5 to v4):**
  1. **Define Surge + human-reactable Slack window:** Normal green-zone Pull = steady 1.0× cut speed (safe). Holding Pull continuously for **>1.0 s** (or entering the top 25% of green = **"Power Surge"**) lights the string with **bright orange sparks** for **1.5× cut speed**—and stays **counterable by Slack for the entire Surge window** (minimum **0.75 s telegraph** + 150 ms server lag compensation). Simple, readable, fair at 180 ms ping.
  2. **0.5 s "CLASH!" lock-in grace:** Tension starts dead-center (50% green) with a 0.5 s hitstop/zoom-in where held flight input does **not** build red tension until the player releases or re-engages (or gently ramps from 0 after 0.5 s).
  3. **Close all 3 edge exploits:**
     - Trigger 12 s **Tangled Spool** whenever the loser carries **zero creatures from the duel's PvP layer** (not just `0 total`).
     - If winner's carry is full and victim's best creature > winner's weakest carried creature, **auto-swap it onto the winner's line** (or grant **+1 temporary Trophy Overcarry slot** for a stolen catch). Winner *always* gets their prize.
     - **Shield auto-breaks if you intentionally cross your Revenge target** (defensive-only against non-targets).
  4. **Make winning defense feel GREAT:** Winning any Pech grants **6 s of "Cut Momentum"** (tailwind speed boost + **2× Reel Speed**) and **4 s** (up from 2 s) of 3rd-party crossing immunity—turning a clutch defensive cut into a triumphant `"KAI PO CHE!"` fast-reel escape.

### 4. [MAJOR] D7 Storm Front Has a Progression Dead-End & Zero Cash Sink Before Week 1
- **Section:** §4.1–4.2 (lines 93–108), §4.6 (line 125), §6 (line 161)
- **Evidence:** Even with our fixed offline cap, an engaged F2P player reaches **Storm Front (Lv 15)** within **~30 min on Day 1** (and payers in **11–15 min**). By Day 2–3:
  - **Carry** maxes at 12/12 (final upgrade costs only `$91k`—trivial in Storm Front where a single Rain Imp pays `$160/s`!).
  - **Pen Slots** max at 20/20 (final slot costs `$2.46M`—under 2 minutes of Storm Front pen income!).
  - **Aurora (Lv 25)** and **Ascend** are deferred to Week 1 (§4.1, §4.6), and **String Lv 16–24** unlocks *nothing* at launch!
  - Result: By Day 3–7, cash becomes completely meaningless (`$50M+` sitting idle with nothing to buy), threatening the exact **D2–7 and D8–28** RFY retention windows we care most about.
- **Concrete fix (low-code, launch-safe):**
  1. **Scale side-upgrade caps/costs** so they stay meaningful into Storm Front: Carry `4 → 12` at `×2.8/lv` (max ~`$310k` → `$1.3M`), Pen Slots `6 → 20` at `×2.3/slot` (max ~`$26M`), plus a **3-tier Cash Kite Prestige Shop** on the rooftop (`Silk Patang $10k`, `Lightning Kite $500k`, `Storm Sovereign $25M` — cosmetic + small `+5%/+10%/+15%` cash aura, zero duel advantage, pure texture swaps on the single kite mesh!).
  2. **Make String Lv 16–20 matter inside Storm Front:** Give Storm Front an **Upper Eye (1,250–1,600 studs, Lv 18+)** with **2× Storm Dragon spawn density** (same 12 models, just higher spawn weight at high altitude) so climbing past Lv 15 has a visible physical payoff before Week 1 Aurora ships!
  3. **Ship Ascend + Aurora on Day 5–7 post-launch (first Saturday update)**—never wait 10+ days.

### 5. [MAJOR] Day 5 Is Still Heavily Overscoped and Threatens Day 6's §2 Juice Pass
- **Section:** §8 Monetization (lines 183–199), §13 Build schedule (line 258)
- **Evidence:** Day 5 currently asks 2 devs to build & test: **Upgrades UI**, **Shop UI + 15 monetization SKUs** (7 passes, 7 products, Pass Gifting = 7 more gift products, Private Server), **`PolicyService` + dynamic 100%-sum odds compliance**, **7-Day Streak**, **Bestiary Index (60 entries + layer rewards)**, **4 Weather Events** (Tailwind, Gale, Thunderstorm + *Shocked* mutation, Golden Hour), **Promo Codes**, **Group Join**, **Friend Buff**, **AND Creatures 10–12 + Rooftop Kit**. That's 2.5–3 days of work; when it slips, it cannibalizes Day 6 (the §2 Juice Pass & mobile playtest—Pillar #1!).
- **Concrete fix:**
  1. **Cut launch SKUs from ~21 products/passes down to 8 high-leverage core SKUs:** `2× Cash (99 R$)`, `2× String Growth (149 R$)`, `Auto-Reel (149 R$)`, `+4 Pen Slots (79 R$)`, `+50% Carry (129 R$)`, `VIP (249 R$)`, `Starter Pack (49 R$)`, `Cut Shield (29 R$)`, `Kite Storm (99 R$)` (plus `2× Luck` only if user picks Yes in §16 #2). **Defer to Week 1:** Pass Gifting (7 extra SKUs + recipient UI), Mega Kite Bundle, Cash Packs (5 tiers), and Robux Skin Shop.
  2. **Launch with 2 Weather Events, not 4:** Keep **Tailwind (10-min mini-event)** + **Golden Hour (hourly, 2× Gold, sunset glow)**. Defer **Thunderstorm (*Shocked*)** & **Gale** to Week 1 (saves 2 extra sky/VFX/mutation pipelines and gives Week 1 a real headline event!).
  3. **Rebalance Days 3–5:** Wire **Upgrades UI** on Day 3 (with the PvE loop) and **Core Shop + Passes** on Day 4 (Friend builds Shop while User builds Pech!), leaving Day 5 strictly for **Streak + Bestiary + 2 Weather Events + Codes + Rooftop Kit**. Day 6 remains 100% protected for §2 Juice & mobile playtesting.

### 6. [MAJOR] Paid 2× Luck: Store-Tab Exposure Trap & Live Peer Correction
- **Section:** §8 Monetization (line 187), §16 Open decisions #2 (line 280)
- **Evidence (`research/R3-neon.md` §3):**
  1. **Live Roblox API fact-check (2026-12-09):** §16 #2 states *"every peer sells luck."* Live API inspection shows **only 1 of 3 top peers** sells a Luck Gamepass: *Snipe For Animals* (198k CCU) has only `x2 Range` + `x2 Money`; *Throw Food For Animals* (71k CCU) has only `x2 Training` + `x2 Cash`; only *Grow Wings!* (34k CCU) lists `Lucky Wings` (99 R$). (*Snipe* reportedly sells consumable luck dice/snipes as in-game Developer Products, not a Gamepass.)
  2. **PRI Store-Tab & Gifting Trap (`create.roblox.com/docs/production/monetization/paid-random-items`, updated 2026-12-07):** Selling `2× Luck` as a **Gamepass** displays it on the public Roblox Experience Details **Store tab**, where your in-game `PolicyService` UI check does not run—so restricted users (`ArePaidRandomItemsRestricted == true`, e.g., Brazil/UK/AU/NL/BE minors per DevForum `#4654622`) can buy it out-of-game and Roblox cannot refund Gamepasses. Likewise, Pass Gifting must check the **recipient's** restriction flag.
- **Concrete fix:**
  1. Correct §16 #2's wording from *"every peer sells luck"* to *"1 of 3 top peers (*Grow Wings!*) sells a Luck Gamepass; #1 (*Snipe*) uses in-game consumable luck products; #2 (*Throw Food*) sells no luck pass."*
  2. Add a mandatory compliance rule to §8 line 187: **If the user chooses Yes on Paid 2× Luck (at launch or Week 1/2), implement it as an in-game-only one-time Developer Product** (persisted in `ProfileStore`, never shown on the public Store tab, gated by `PolicyService` on UI + inside `ProcessReceipt`, and blocked if a gift recipient is restricted), tested in Studio's Player Emulator before publishing. *(Neon's recommendation remains: defer to Week 1/2 to keep launch 100% PRI-exempt and protect Day 5/6.)*

### 7. [MAJOR] Co-op Signal Gap (`Intentional co-play days` Under-Serviced at Launch)
- **Section:** §6 Retention systems (line 162)
- **Evidence (`research/R3-neon.md` §1):** Roblox's canonical Discovery page (`create.roblox.com/docs/discovery`) explicitly ranks **`Intentional co-play days per user`** (unique days users return with friends via direct joins, invites, or private servers) as an **Important** RFY signal. v3's passive `+10% cash per friend` gives no active gameplay synergy and no reason to invite a friend right now.
- **Concrete fix:** Fold Proposal A (**"Sky Squad"**, ~2–3 h code) into launch §6 & §5:
  1. **No-Friendly-Fire between Roblox friends** (`IsFriendsWithAsync` cached on join) + golden pass-through chime.
  2. **Wingman Escort Bonus (+20% cash on bank)** when a friend flies escort within 150 studs in PvP skies or cuts a hunter near your loaded line.
  3. **One-tap `"Invite Friend"` HUD button** using `SocialService:PromptGameInvite` + `ReferredByPlayerId` reward (10-min free Tailwind boost for both).
  - Add Proposal B (**"Twin-String Titan"** shared co-op sky boss + **"Festival Banner"** multi-day duo streak) to the Week-1 column of §6.

### 8. [MINOR] `Types.luau` Schema Alignment & Doc Cleanups
- **Section:** §10.1 Code (line 218), §4.1 (line 95–99)
- **Evidence:** Checked `src/shared/Types.luau` directly: it currently has `luckLevel: number` (to remove), and lacks `carryLevel`, `lastLogoutTime`, `discovered`, `redeemedCodes`, `ascendLevel`, `settings`, `firstCutTutorialDone`, `hasStarterPack`, plus (if adopted) `hasLuckBoost: boolean` (if sold via Dev Product) and `weatherMutations` in `export type Mutation` (`"Shocked" | "Sunlit"` are missing from line 5 of `Types.luau`!). Also note in §4.1 that `sim median reach` numbers should be updated to match the fixed-`sidecash` sim (`sim/econ_r3.py`).
- **Concrete fix:** Add `Mutation` union extension (`"Sunlit"` at launch; `"Shocked"` Week 1) and `hasLuckBoost` (conditional) to §10.1's `PlayerProfile` checklist, and update §4.1's median reach column after picking the v4 cost curve.

---

## Psychology Audits (Requested in R2 Response)

### Audit A: Day 2 Returning Player's First 60 Seconds
*Persona: 12-year-old on mobile who played ~15 minutes on Day 1 (unlocked Cloud Sea, had 2 fun Pech duels, left at String Lv 13 with 8/12 species discovered, 2 levels shy of Storm Front).*

- **Under v3 as written (BROKEN):**
  - `0:00–0:05`: Spawns on rooftop → `"Welcome back! +$43,084,464!"` popup.
  - `0:05–0:35`: Kid taps `+1 String` eight times in a row (Lv 13 → Lv 21), maxes Carry to 12/12, maxes Pen to 20/20—**all while standing still on the rooftop.**
  - `0:35–0:60`: Kid hasn't even flown once and has already blown past Storm Front Lv 15, maxed every side upgrade, and has zero money tension left. **The entire D2–D7 motivation evaporates in 40 seconds.**
- **Under v4 with Fixed Rooftop Vault (10% rate, capped at 1.5× next String cost) + Sky Squad:**
  - `0:00–0:06`: Spawns on sunset rooftop; pen creatures are bouncing happily with floating gold coins above the **Rooftop Cash Vault** (`"VAULT FULL! +$324k"`). One juicy tap claims the coin fountain—zero modal walls!
  - `0:06–0:14`: Compact **Day 2 Streak** ribbon pops at top: `"DAY 2 CLAIMED: Neon Spool equipped! (Day 7: Phoenix Kite)"`—immediate visual upgrade on their character's hands.
  - `0:14–0:28`: Glowing arrow nudges **`+1 String (Lv 13 → 14)`** → altitude bar shoots up to `"1 LEVEL TO STORM FRONT! ⚡"` and dark thunderclouds crackle right above Cloud Sea. Kid also grabs `+1 Carry` or `+1 Pen Slot`.
  - `0:28–0:45`: Kid launches immediately with their new glowing **Neon Spool**, sees `"Golden Hour in 6:20!"` and a small `"Invite Friend (+20% Escort!)"` pill.
  - `0:45–0:60`: Snags a Cloud Ray + Puff Sheep on their first cast—**one single bank away from piercing Storm Front!** Pull is 10/10: they got an instant welcome-back win, a visible Day-2 cosmetic, and an almost-reached cliffhanger within 60 seconds.

### Audit B: Day 7 Player Sitting at Storm Front
*Persona: Dedicated F2P player who has played 15–25 min/day for 6 days, owns a full Storm Front pen (Rain Imps, Thunder Eels, 2 Storm Dragons), String Lv 18–20, Bestiary ~36/60.*

- **Under v3 as written (DANGER ZONE — weak pull if Week 1 update hasn't landed yet):**
  - **What's left to chase in v3?** Carry is maxed (12/12). Pen Slots are maxed (20/20). String Lv 19→20 gives zero new creatures or sky layer (Aurora isn't live until Week 1). Cash piles up with nothing to spend it on. Bestiary hunting for 0.03% Aurora variants is too sparse on its own without an active sink or social goal.
  - **Verdict on D7 pull in v3:** **Weak** unless the Week-1 update (Aurora + Ascend + Quests + Leaderboard + Saturday Wild Winds) ships **strictly on or before Day 7**, AND launch includes Storm-tier hooks.
- **How v4 fixes D7 pull (both pre-update AND Week-1):**
  1. **Launch-day D7 bridge (Issue #4):** Add **Upper Eye (Lv 18+ Storm Front)** with 2× Storm Dragon density + **3 Cash Prestige Kites** (`$10k / $500k / $25M` cash sinks) + **Bestiary Layer Completion Rewards** (completing Storm Front's 3 species in Gold+ unlocks the exclusive **Thunder Trail**!).
  2. **Week-1 cadence (must land by Launch Day +5/+6 — first Saturday!):**
     - **Ascend** gives our D7 Storm Front player a huge `"REBIRTH FOR +50% CASH & +25% LUCK + AURORA SPOOL!"` milestone (while keeping their prized pen!).
     - **Aurora Layer (Lv 25)** opens a brand-new glowing sky band (`Glow Jelly → Aurora Moth → Prism Fox`) right above their head.
     - **Twin-String Titan + Saturday Wild Winds + Weekly Cut Leaderboard** give our D7 veteran an *endgame social purpose*: escorting friends, leading Titan tugs, and flexing their Storm Dragon / Phoenix Kite (Day 7 Streak reward!) on top of the weekly Cut Leaderboard.
  - **Result:** On Day 7 morning, our player logs in to claim the **Day 7 Phoenix Kite**, spots **Aurora + Ascend** live (or the Saturday countdown), and texts a friend to run **Twin-String Titans** together—nailing Roblox's **D8–28 retention** and **Intentional co-play days** signals simultaneously.
