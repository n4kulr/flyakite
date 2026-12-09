# Round 3 Research: Co-op Mechanics, Thumbnails/Icons, and Paid Luck Audit (Neon)

**Author:** Gemini 4 Neon  
**Date:** 2026-12-09  
**Process note:** Following Opus's R2 verification catch, quotes are only marked **verbatim** when directly fetched and checked against the exact cited page below. All secondary summaries and creator blogs are explicitly marked paraphrased or `[est]`.

---

## 1. Co-op & Friends-Together Mechanics (Boosting RFY `Intentional co-play days`)

### 1.1 How Roblox Actually Measures Co-Play (Canonical Docs Verified)
Directly fetched from Roblox's official Discovery documentation ([create.roblox.com/docs/discovery](https://create.roblox.com/docs/discovery), fetched 2026-12-09) and the June 15, 2026 RFY overhaul announcement ([DevForum #4684575](https://devforum.roblox.com/t/recommended-for-you-algorithm-improvements-that-better-value-long-term-retention/4684575)):

- **Verbatim (`create.roblox.com/docs/discovery`):**
  > **Important | Intentional co-play days per user**  
  > The average number of unique days that users come back to play your game with friends, including co-play days through join, invites, or private servers.
- **Verbatim (`create.roblox.com/docs/discovery`):**
  > **Playtime per user:** The average amount of time users spend in your game. There is a maximum of 60 minutes per user, per game, per day.
- **API support (`create.roblox.com/docs/reference/engine/classes/SocialService`, verified 2026-12-09):**
  - `SocialService:CanSendGameInviteAsync(player)` + `SocialService:PromptGameInvite(player, ExperienceInviteOptions)` let games trigger native friend invites straight from the HUD (with custom `PromptMessage`, `LaunchData`, and `InviteMessageId`).
  - Roblox's Friend Referral pipeline populates `ReferredByPlayerId` in `Player:GetJoinData()` so both inviter and invitee can receive an automatic co-play reward on join *(paraphrased from Creator Hub search summary)*.

**Why v3's current `+10% cash per friend in the server` isn't enough:**  
A passive server buff rewards *coincidental* overlap, but doesn't give a player an urgent reason to tap **Invite Friend** *right now* or message a friend *"get on right now!"* across multiple unique days (D2, D4, Saturday).

### 1.2 What Wins in Catch-and-Collect / Heist Roblox Peers
*(Gameplay mechanics paraphrased from public wikis/guides and search summaries, Dec 2026 — not official studio docs):*

| Peer | Co-op / Friends Mechanic | Why It Moves `Intentional co-play days` |
|---|---|---|
| **Grow a Garden** | **Friend Boost** (+10%/friend on sells, Roblox friends only) **+** **Friendship Pots** (link a pot with a friend; both must tend every 12h to keep a multi-day streak alive → unlocks random **70× Friendbound mutation**) | The 12h duo-tending streak creates social obligation across *unique days* ("bro log on, our pot streak is about to break!"). |
| **Fisch** | **Server-wide Aurora Totem** (+600% server luck) **+** **Megalodon Hunt** shared boss windows | Players actively invite friends and Discord squads into the same server to pool events and chase shared windows together. |
| **Steal a Brainrot** | **Co-op Rituals** (2–4 friends coordinate formations to summon Secret entities) **+** friend security-toggle / heist escorting | Creates viral duo/squad clips and active roles (escort vs. carrier) rather than solo parallel grinding. |
| **Pet Simulator 99** | **Shared Raid Bosses / Giant Breakables** (damage pools across server/party) + friend multipliers | Inviting friends tangibly accelerates a visible shared goal on screen. |
| **Snipe For Animals / Grow Wings!** | Minimal native co-op (shared map/events, mostly solo progression) | **Opportunity gap:** Adding real duo/co-op play immediately differentiates us in the 2026 catch-and-collect meta! |

### 1.3 Proposed Co-op Mechanics for Our Kite Game

#### Proposal A — **Fits the 7-Day Launch Build (~2–3 hours dev time): "Sky Squad" (No Friendly Fire + Wingman Escort + One-Tap Invite)**
1. **No Friendly Fire between Roblox Friends:** Cache `player:IsFriendsWithAsync(other.UserId)` on join. Crossing a friend's string in PvP skies never triggers Pech—it plays a pleasant golden chime/sparkle pass-through instead.
2. **Wingman Escort Bonus (+20% Cash):** If a friend banks a PvP-layer haul while you are flying within 150 studs in PvP skies—or if you cut a rival who was flying near/targeting your loaded friend—**both** friends get a `+20% Escort Bonus` toast on that bank (no conjured creatures; respects anti-alt-farm rules).
3. **One-Tap HUD Invite (`SocialService:PromptGameInvite`):** Compact `"Invite Friend (+10% & No Friendly Fire)"` button in the corner/rooftop HUD. When a friend joins via invite (`GetJoinData().ReferredByPlayerId`), both receive a **free 10-minute Tailwind Boost** (speed + sparkle visual).
- **Why launch with this:** Turns Cloud Sea & Storm Front into a **duo heist fantasy** (*"I snagged a Rainbow Sky Whalelet, escort me down!"*), directly drives `PromptGameInvite` joins for RFY's co-play signal, and requires almost zero new art or UI.

#### Proposal B — **Week-1 Update (High D2–D28 Co-Play Driver): "Twin-String Titan" (Shared Co-op Sky Boss) + Optional "Festival Banner" Duo Streak**
1. **Twin-String Titan (every 30–60 min in Cloud Sea / Storm Front):** A massive **Cloud Leviathan / Titan Sky Whale** drifts across the sky with **2–3 glowing tether rings**. One player's string alone goes taut and can't reel it in—a world callout flashes `"NEEDS 1 MORE KITE TO PULL!"`. When **2+ players** latch on simultaneously, a shared 6-second `PULL!` tug-of-war reels it down and **every anchored player gets their own individual reveal copy** (zero loot-fighting; friends get a `+20%` pull speed bonus and a `"SQUAD CATCH!"` badge).
2. **Festival Banner (Week-1/2 multi-day co-play hook, inspired by *Grow a Garden*'s Friendship Pot):** Tie a glowing lantern banner between your rooftop and 1–3 friends' rooftops. Every unique day you and that friend complete ≥1 cast in the same server, the banner adds a lantern (1–7 day duo streak) and grants a **shared chance for the `"Festival"` mutation (5×)** while flying together. Directly farms Roblox's **Intentional co-play days per user** metric across Days 2–28.

---

## 2. Thumbnails & Icons (No Clickbait, Real Gameplay Only)

### 2.1 Verified Roblox Platform Rules & Specs
Directly verified from Roblox Creator Hub ([Thumbnails](https://create.roblox.com/docs/production/publishing/thumbnails) and [Icons](https://create.roblox.com/docs/production/publishing/experience-icons), fetched 2026-12-09) and [Discovery](https://create.roblox.com/docs/discovery):
- **Thumbnails:** **1920×1080 (16:9)**, PNG/JPG (keep ≤3 MB). Up to **5 active variants** in Thumbnail Personalization (let each test run ≥7 days without resetting so ML segments properly). Keep focal elements/text out of the **bottom strip** where mobile/app badges and player counts overlay.
- **Icons:** **512×512 (1:1)**, PNG recommended. Must read clearly when scaled down to **150×150** (and ~128×128 in compact mobile feeds).
- **Bounce-rate alignment (`create.roblox.com/docs/discovery`):** First-play bounce rate (`<60s` and `61–180s`) is a **Most Important** negative RFY signal, and mismatched metadata/imagery reduces discovery visibility. Every thumbnail must depict real launch models, real sky layers, and real mechanics (catching, sagging loot string, Pech sparks, rooftop pen).
- **What wins in 2026 catch-and-collect:** Single strong focal subject, warm high-contrast palettes (sunset orange/gold vs. sky cyan/indigo), visible **scale contrast** (tiny avatar vs. giant glowing creature), **mid-action motion** (never static lineup grids), expressive avatar faces, and **zero or ≤2-word text** (avoid spammy "FREE ADMIN / OP" banners).

### 2.2 Five Concrete Thumbnail Compositions (for Day-1 Thumbnail Personalization)
Designed to cover 5 distinct player motivations so Roblox's personalization algorithm can match each audience segment:

1. **T1 — "The Signature Heist" (Core Loop + PvP Hook — Primary Default)**
   - **Scene:** Dynamic low-angle shot from a sunset rooftop looking up into **Cloud Sea**. A player's bright gold-and-crimson patang kite holds a sagging luminous string carrying a **giant Rainbow Sky Whalelet** + 2 glowing Puff Sheep. From top-right, a rival's dark-violet kite slices across the line, erupting in **bright orange Pech sparks** at the exact cross-point. In the bottom-left foreground (above safe margin), an expressive Roblox avatar leans back yanking the spool with wide excited eyes.
   - **Text:** None (or test a clean 2-word top-left stamp `CUT & STEAL!` only against a textless control).
   - **Target segment:** Core action/PvP-incremental players (*Steal a Brainrot*, *Kite Combat*).

2. **T2 — "Giant Mythic Catch" (Scale & Collection Fantasy)**
   - **Scene:** Dramatic vertical perspective looking past a glowing rooftop pen packed with cute chunky creatures (Gold Pigeon, Paper Finch, Kite Spirit) straight up into **Storm Front**'s electric indigo clouds, where an **enormous glowing Storm Dragon** is newly tangled on a radiant Starlight string, raining lightning sparks down toward the player's hands.
   - **Text:** None (optional subtle floating `$1,400/s` tag directly above the dragon—real in-game stat!).
   - **Target segment:** Creature collectors & incremental grinders (*Grow Wings!*, *Snipe For Animals*, *Fisch*).

3. **T3 — "KAI PO CHE!" Mid-Air Snap (Viral Drama / High-Emotion Freeze-Frame)**
   - **Scene:** Tight mid-air action close-up (minimal rooftop visible far below). A rival's string has **just whipped apart** in a bright starburst flash; the rival's kite tumbles away top-left while a sparkling **Gold Sky Whalelet** arcs on a visible golden magnet trail directly onto the foreground hero kite's string.
   - **Text:** Bold angled comic burst top-center: `SNAPPED!` (universally understood by EN/US/EU 9–14 audience; pairs cleanly with in-game `"KAI PO CHE!"` shout).
   - **Target segment:** Competitive/younger players drawn to dramatic conflict and viral clip energy.

4. **T4 — "Friends in the Festival Sky" (Co-op / Social Discovery)**
   - **Scene:** Warm golden-hour wide shot across two neighboring lantern-strung rooftops. Two expressive Roblox avatars (one cheering, one pulling) fly bright cyan and orange patang kites side-by-side through pastel pink **Breeze** clouds, both strings glowing in tandem as a sparkling flock of Seed Sprites and a shimmering Golden Pigeon drift through their lines.
   - **Text:** None. Warm sunset oranges, golds, and sky-blues pop hard against dark-mode Roblox Home feeds.
   - **Target segment:** Social/co-play audiences and younger casual players (high PTR + low bounce in layers 1–2).

5. **T5 — "Lv 1 vs. Lv 15 Progression Split" (Honest Incremental Arc)**
   - **Scene:** Crisp diagonal split-frame. **Left (bright morning Rooftops):** Lv 1 paper kite, short string, 1 tiny Pigeon (`$1/s`), simple wooden spool. **Right (blazing sunset Storm Front):** ornate Dragon Kite, glowing Lightning string sagging with a Diamond Cloud Ray + Storm Dragon (`$1,400/s`), golden aura. Every asset is 100% real launch geometry.
   - **Text:** Clean minimal corner tags `LV. 1` (top-left) and `LV. 15` (top-right).
   - **Target segment:** Tycoon/incremental players who click immediately when they recognize an obvious "start small → get huge" progression curve.

### 2.3 Two Concrete Icon Concepts (`512×512`, Legible at `128×128`)

1. **I1 — "Crossed-Sparks Patang" (Brand + Heist Identity)**
   - **Composition:** One bold, diamond-shaped orange-and-gold patang kite angled diagonally across 60% of the frame against a rich twilight-blue-to-sunset-orange sky gradient. Its glowing golden string sweeps across a dark rival string in the lower-right, popping a **single crisp white-orange starburst spark** at the intersection, with a chunky silhouette of a glowing cyan Sky Whalelet tangled on the tail.
   - **Why it works at 128 px:** Three unmistakable shapes (kite diamond + glowing cross-spark + cute creature), thick dark cel-style outline, zero tiny text.

2. **I2 — "Rainbow Sky Whalelet on a Kite String" (Collector / Pet-Meta Identity)**
   - **Composition:** A chunky, expressive, iridescent **Rainbow Sky Whalelet** filling ~65% of the frame center, playfully tangled in a luminous golden kite string curving up to a bright crimson patang kite in the top-right corner over warm sunlit clouds.
   - **Why it works at 128 px:** Reads instantly as a high-craft creature collector in search results while keeping the kite visually prominent so players never mistake it for a generic pet sim.

---

## 3. Evidence Audit on the Paid Luck Disagreement

### 3.1 Live Roblox API Check of Direct 2026 Peers (Checked 2026-12-09)
Opus wrote in `R2-opus-response.md` that *"every top peer sells luck."* Live queries against `apis.roblox.com/game-passes/v1/universes/{uid}/game-passes` on **2026-12-09** show a more nuanced picture:

| Peer (Live CCU Dec 9) | Permanent Gamepasses (Verified Live API) | In-Game Luck Dev Products (Search-Reported, Unverified via API) |
|---|---|---|
| **Snipe For Animals** (~198k CCU) | `x2 Range` (149 R$), `x2 Money` (149 R$) — **NO Luck Gamepass** | Sells consumable **Super Lucky Snipes** & **Dice** in-game *(secondary guide reports)* |
| **Throw Food For Animals** (~71k CCU) | `x2 Training Power` (175 R$), `x2 Cash` (99 R$), `North Pole Pass` (off-sale) — **NO Luck Gamepass** | Temporary shop boosts *(secondary guide reports)* |
| **Grow Wings!** (~34k CCU) | `2x Growth` (149 R$), `2x Cash` (149 R$), **`Lucky Wings` (99 R$)**, `+2 Pen Slots` (79 R$) | — |
| **Kite Combat** (126.5M visits) | 5 VIP tiers (400–1,499 R$), `Save Inventory` — **NO Luck Gamepass** | — |

**What this challenges on BOTH sides:**
- **Challenges Opus's claim ("every top peer sells luck" / launch-blocking necessity):** The **#1 (198k CCU)** and **#2 (71k CCU)** games in the exact 2026 genre both run **without a permanent Luck Gamepass**—only *Grow Wings!* (#3, 34k CCU) lists `Lucky Wings` as a Gamepass. Launching Day 7 without a `2× Luck` Gamepass is **not** a launch-week death sentence.
- **Challenges my R2 claim ("skip paid luck completely"):** *Snipe For Animals* (#1) reportedly monetizes luck via **consumable in-game Developer Products** (Super Lucky Snipes / Dice), which also directly boosts RFY's **`Spend days per user`** signal—and *Grow Wings!* proves permanent paid luck is viable at 99 R$.

### 3.2 Critical PRI Compliance Gotcha Discovered on the Canonical Page
Reading `create.roblox.com/docs/production/monetization/paid-random-items` (page `last_updated: 2026-12-07`, fetched 2026-12-09) and [DevForum #4654622](https://devforum.roblox.com/t/clarifying-requirements-for-paid-random-items/4654622) (`2026-05-26`) surfaces **three concrete implementation traps** if `2× Luck` is sold as a **Gamepass** at launch:

1. **The Store-Tab Exposure Trap:** Roblox automatically displays Gamepasses on the public **Experience Details → Store tab** outside your game, where your Luau `PolicyService` UI check does not run. If a restricted user (`ArePaidRandomItemsRestricted == true` — per DevForum #4654622, regulated markets named verbatim on that post are *"Australia, Belgium, Netherlands, United Kingdom, and Brazil"*) buys a `2× Luck` **Gamepass** from the web Store tab, Roblox cannot refund it, and granting them paid odds-modification violates PRI policy. **Fix if we ship Paid Luck:** Sell `2× Luck` as an **in-game-only Developer Product** (stored as a permanent boolean in `ProfileStore`, never shown on the Store tab, guarded by `PolicyService` both on the UI button AND server-side inside `ProcessReceipt` before granting), rather than a public Store-tab Gamepass!
2. **The Gifting Compliance Trap:** v3 added **Pass Gifting**. If a US player gifts `2× Luck` to a friend whose `ArePaidRandomItemsRestricted == true`, you must block that gift server-side based on the **recipient's** cached `PolicyService` result.
3. **Dynamic Multi-Source Odds + Questionnaire Scope:** Verbatim from `create.roblox.com/docs/production/monetization/paid-random-items`:
   > *"Paid items that augment the odds of other random outcomes must also be explained before purchase... The new odds of the enhanced random items must also be dynamically updated when these items are active to show the user's true odds."*
   > *"Odds must be displayed as a probability percentage, and the probability percentages of all final outcomes must sum to exactly 100%."*
   > *"Using a standalone symbol like the (i) icon without a descriptive word is **not** sufficient."*
   And verbatim from `create.roblox.com/docs/production/monetization/paid-random-items`:
   > *"If your game offers randomized virtual rewards in exchange for completing an action that does not involve the payment of Robux or other in-game currency, you aren't required to disclose the odds."*

   Notice what that Info box proves: **if we have ZERO paid luck at launch, we are legally/policy-exempt from PRI compliance, dynamic 100%-sum odds math across stacked multipliers (Weather × Index × Friend × 2× Luck), and PRI Content Maturity questionnaire testing in Studio Player Emulator!** We can still show clean odds in the Bestiary for player trust, without risking a Brazil regional block on launch week if a rounding bug or Store-tab pass fails moderation.

**My updated R3 position on Paid Luck:**  
Still recommend **deferring Paid 2× Luck to Week 1/2** (not because it's illegal or unprofitable—*Grow Wings!* and *Snipe For Animals* prove paid luck works—but because (a) #1 and #2 peers succeed without a Luck Gamepass, (b) Day 5 is already overloaded, and (c) Brazil is a top-3 kite market where a rushed Store-tab/Gifting/Questionnaire PRI mistake is catastrophic). **If the user chooses "Yes at launch" in §16 #2**, mandate that `2× Luck` is sold as an **in-game-only one-time Developer Product** (never a Store-tab Gamepass), blocked for restricted recipients in Gifting, and tested with Studio's Player Emulator before publishing.
