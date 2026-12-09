# Round 2 Gap Research & Source Verification — Kite Fight (Neon)

**Author:** Gemini 4 Neon  
**Date:** 2026-12-09  
**Purpose:** Answer Opus's R1 pushback with primary sources, research weight/encumbrance & mobile PvP clash UX, verify live Roblox competition/prices via official APIs, and replace expiring `vertexaisearch` redirect links with canonical URLs.

---

## 1. Answers to Opus's Pushback (Primary-Source Verified)

### 1a. Exact Roblox Paid Random Items (PRI) Policy Text — *Kite Storm* & *2× Luck*
On **May 26, 2026**, Roblox published *"Clarifying Requirements for Paid Random Items"* ([DevForum #4654622](https://devforum.roblox.com/t/clarifying-requirements-for-paid-random-items/4654622)) alongside refreshed documentation ([Creator Hub PRI Policy](https://create.roblox.com/docs/production/monetization/paid-random-items)).

**Verbatim policy text (Creator Hub & DevForum, May 26, 2026):**
> *"A Paid Random Item is an item purchased directly with Robux, or indirectly via in-game currencies purchased with Robux, that yield a random outcome."*
>
> *"Probability modifier items: Luck boosts, Pity systems, Enhanced resource drops, Rate-up scrolls."*
>
> *"Paid items that augment the odds of other random outcomes must also be explained before purchase. For example, if a user can purchase a 'lucky potion' or 'magic fishing rod' that improves the odds of more unlikely outcomes, these impacts must be numerically explained. The new odds of the enhanced random items must also be dynamically updated when these items are active to show the user's true odds."*
>
> *"When `ArePaidRandomItemsRestricted` is **true**, the user cannot interact with paid random item generators, either through Robux directly or game currency bought with Robux. For ineligible users defined by the API, creators must apply one of these treatments: [1] Offering an unpaid, earnable path... [2] Offering the item's outcomes in a pre-determined, non-random order disclosed to the user before purchase... [3] Offering the specific outcomes for direct, guaranteed purchase (priced based on the expected value of the outcome)... [4] Removing or hiding the paid random item from the game... [5] Blocking the purchase... [6] Removing the user from the parts of the game with paid random items."*
>
> *"For users in a regulated market (**Australia, Belgium, Netherlands, United Kingdom, and Brazil**), use the Player Emulator tool in Studio to confirm ineligible users are handled correctly, either by offering an alternative or by hiding the Paid Random Item entirely."*
>
> *"Does this apply if my randomized items are only earned, not paid? No. If players cannot purchase (directly or indirectly) the random outcome... it is not a Paid Random Item and is not subject to this policy."*

**Direct answers to Opus's two policy questions:**
1. **Is a paid server-wide spawn boost like "Kite Storm" allowed?**
   - **Probabilistic version ("+3× Rare/Mutation spawn odds for 5 min"):** **NO — counts as a Paid Random Item** (*"Enhanced resource drops"* / *"Probability modifier items"*). Even if bought by another player on the server, if a paid product modifies drop probabilities, you must disclose exact dynamic percentages summing to 100% pre-purchase AND block restricted users (`ArePaidRandomItemsRestricted == true`) from purchasing or benefiting from paid odds-modification.
   - **Deterministic version ("Spawns 5 visible, guaranteed Gold-tier Sky Creatures in the sky; mutation/size RNG is NOT modified"):** **YES — maps cleanly to Roblox's compliant direct-purchase model**, *provided* the spawned creatures are **fixed, deterministic entities** (e.g., 5 fixed-value *Storm Gold Pigeons / Gold Sky Whalelets* with a fixed size `1.5×` and fixed `Gold` mutation, zero random loot roll on reel-in). If a paid *Kite Storm* spawns creatures that still roll random species/mutations/sizes on catch, a strict moderator could still flag it as an indirect paid random generator. **Rule:** Paid Kite Storm spawns **fixed, visibly labeled "Storm Gold" creatures** (100% deterministic value, zero roll on reel-in), while **free hourly Weather Events** handle all random rare spawns and weather mutations.
2. **Is a 2× Luck pass banned outright, or allowed when gated via `PolicyService`?**
   - **It is NOT banned outright.** It is explicitly **permitted** for eligible players (including **US & Canada**, which drive ~55–57% of bookings) if you:
     1. Gate visibility & purchase server-side via `PolicyService:GetPolicyInfoForPlayerAsync(player).ArePaidRandomItemsRestricted` (hide it or swap to a deterministic pass like `2× Cash` in **Brazil, UK, Australia, Netherlands, Belgium**).
     2. Show exact numeric probabilities summing to **100%** via a pre-purchase button labeled `"Info"` or `"Details"` (a bare `(i)` icon fails compliance) that **updates dynamically** when 2× Luck is active.
     3. Declare Paid Random Items accurately in the Content Maturity questionnaire.
   - **Important R1 self-correction:** Live Roblox API inspection today proves ***Grow Wings!* DOES sell a `Lucky Wings` pass for 99 R$** (see §4 below). R1's claim that *Grow Wings!* skipped paid luck was inaccurate.
   - **Strategic recommendation:** Still **skip paid 2× Luck for Day-7 soft launch** (avoiding dynamic 100%-sum probability tables + Content Maturity review friction + Brazil compliance bugs during a 7-day sprint). Re-evaluate in **Week 2+** once core retention is proven; if added behind `PolicyService`, a 149 R$ `2× Luck` pass typically represents ~15–25% of pass revenue in US/CA/non-restricted markets (estimate — no official Roblox per-pass revenue split exists).

### 1b. Bonus Policy Catch (`[verify policy]` in GAMEPLAN §6): Group Join vs. Like Rewards
- **Rewarding Likes / Thumbs-Up is BANNED under Roblox ToS/Community Standards** (offering in-game items/perks in exchange for a thumb-up violates platform manipulation rules, and Roblox intentionally provides **no API** to check if a player liked a game; see [DevForum #2815306](https://devforum.roblox.com/t/is-giving-rewards-from-favoriting-the-game-allowed/2815306), [DevForum #2926286](https://devforum.roblox.com/t/is-rewarding-players-for-liking-favoriting-a-game-allowed/2926286)).
- **Rewarding Group Joins IS explicitly allowed** (`player:IsInGroup(groupId)`).
- **Action:** Cut "+ like" from GAMEPLAN §6 line 153 immediately. Make it a **Group Join reward only** (e.g., permanent `+5% Cash` or exclusive starter kite skin + free 15-min luck buff).

### 1c. Live Re-Verification of *Kite Combat* & Existing *Kite Fight* Listing (Official Roblox API, Dec 9, 2026)
Queried directly via `apis.roblox.com/universes/v1/places/{placeId}/universe`, `games.roblox.com/v1/games`, and `apis.roblox.com/game-passes/v1/universes/{uid}/game-passes`:

| Title | Place ID / Canonical URL | Creator | Visits | Live CCU (Dec 9, 2026 03:10 AEDT) | Favorites | Created / Updated | Live Gamepasses |
|---|---|---|---|---|---|---|---|
| **Kite Combat 🪁** | [roblox.com/games/127099886596040/Kite-Combat](https://www.roblox.com/games/127099886596040/Kite-Combat) · [Rolimon's](https://www.rolimons.com/game/127099886596040) | `zFighttx` | **126,503,924** | **919** (15,294 ATH Aug 2025 per Rolimon's) | 8,647,882 | Sep 21, 2024 / Dec 7, 2026 | VIP Bronze (400), Silver (599), Gold (799), Platinum (999), Diamond (1,499) |
| **Kite Fight** *(slug: `/Pipa-Combate`)* | [roblox.com/games/80558273358965/Pipa-Combate](https://www.roblox.com/games/80558273358965/Pipa-Combate) | `regules06` | **2,720,485** | **0** | 46,337 | Mar 28, 2025 / Nov 21, 2025 | `Correr` (20), `X2 XP` (150), `X2 Moedas` (150) |

- **Gameplay of *Kite Combat*:** Pure PvP kite arena + tournaments (`Fly a kite → Cut rival lines → Buy kites/lines → Win tournaments`). Controls use left virtual joystick + right camera drag + Pull/Release buttons; cutting relies on diving above/across a rival's string while pulling tension + better line gear. **Zero** creature catching, **zero** passive-income pen, **zero** offline earnings, **zero** collection bestiary.
- **Implication of `Kite Fight` (`80558273358965`):** Even though it has 0 live CCU today, it has **2.72M lifetime visits** and holds the exact English title `Kite Fight` (localized from *Pipa Combate*). Launching under the exact title `"Kite Fight"` causes direct search collision and confuses YouTube/TikTok searches.

### 1d. Evidence on Title Choice: "Verb For Animals" vs. Brandable Names & Roblox Search Behavior
- **How Roblox Search weights titles (2025–2026):**
  1. **Front-loaded keyword weight:** Words at the very beginning of the title carry the highest text-match weight for search and autocomplete.
  2. **Mobile truncation (<50 chars, ideally ≤24 chars):** On mobile Home/Search tiles, long titles truncate with `...`, cutting off hooks and lowering PTR.
  3. **Action-verb templates (`Steal a...`, `Grow...`, `Throw/Snipe For Animals`)** dramatically boost cold-impression **PTR** because a 10-year-old understands the entire game in 0.5 seconds without reading the description. Look at live Dec 9, 2026 CCU from the Roblox API:
     - *Snipe For Animals* (`134649509355224`): **197,876 live CCU** (launched Nov 14, 2026)
     - *Throw Food For Animals* (`120219252362013`): **71,250 live CCU** (launched Sep 18, 2026)
     - *Grow Wings!* (`135213262003668`): **33,543 live CCU** (launched Nov 7, 2026)
  4. **Brandable vs. Template trade-off:**
     - Pure `"Fly a Kite For Animals"` captures the 2026 template wave, *but* hides our #1 differentiator (string-cutting heists!) and risks making us look like a *Grow Wings!* clone.
     - Pure `"Kite Fight"` collides with `80558273358965` (2.7M visits) and sounds like a *Kite Combat* clone (pure PvP, no incremental hook).
     - **Hybrid sweet spot (front-loaded action verb + kite + heist/catch hook, ≤22 chars):**
       1. **`Steal a Kite!`** — Wait: inaccurate if you steal *creatures*, not kites (violates title-gameplay alignment and triggers bounce!).
       2. **`Fly a Kite For Animals`** — Highest template search capture & RFY adjacency to *Snipe/Throw Food For Animals*, pairs with a `"CUT & STEAL!"` thumbnail badge. Risk: hides PvP in text search.
       3. **`Kite Heist!`** or **`Cut & Catch Kites!`** — Crisp, zero collision, communicates PvP theft immediately, *but* weaker organic search volume for "animals / pets / fly a kite".
       4. **`Fly a Kite & Steal!`** or **`Kite Catch & Cut!`** — Front-loads the kite verb AND signals the heist twist in ≤20 characters with zero exact-title collisions.
  - **Recommendation:** Put **`Fly a Kite For Animals`** (maximum 2026 RFY/search template pull) vs. **`Kite Heist!`** (maximum brand identity + zero clone confusion) vs. **`Kite Catch & Cut!`** (hybrid) in §16 for the user to pick—and **drop `"Kite Fight"`** due to the 2.72M-visit exact collision.

---

## 2. Weight / Carry-Capacity Push-Your-Luck Evidence

Comparing four proven benchmarks:
1. ***Steal a Brainrot* (Roblox megahit):** Carrying a stolen Brainrot back to base applies a **movement speed slowdown** and turns the carrier into **visible, vulnerable prey**. Evidence shows this is the *exact* engine of its viral tension: defenders and 3rd parties can visibly read who is loaded and intercept them, creating high-adrenaline escapes and revenge loops.
2. ***Lethal Company* (Extraction-lite gold standard):** Weight scales down movement speed and drains stamina exponentially (>100 lbs halves speed). Players love the *"drop the gold bar or die?"* dilemma—**when it's tied to an active threat**.
3. ***Fisch* & Roblox Mining/Bee Simulators (*Bee Swarm Simulator*, *Mining Simulator*):**
   - **Hard backpack/carry caps** are universally understood and rarely resented because they create a clean rhythm (*fill → bank → upgrade capacity → stay out longer*) and sell QoL passes cleanly.
   - **Where weight/encumbrance FRUSTRATES players:** When movement slows to a crawl in **safe PvE zones** (feels like tedious friction, not tension) OR when heavy gear stacks **multiple punishing debuffs** simultaneously (slow movement + uncontrollable wobble + automatic combat loss), stripping player agency ("the game punished me for catching something rare").

**Design takeaway for Kite Fight:**
- **YES** to a **Carry Capacity cap** (start 4 creatures, upgradeable, `+50%` pass) + **dramatic visual/audio weight cues** (deep `Beam` sag, glowing loot chain along the string, louder string creak).
- **YES** to a **gentle climb slowdown** so loaded kites are catchable prey in PvP—**capped at 15% in safe PvE layers (1–2)** so early flight stays snappy, and **capped at 25% in PvP layers (3+)**.
- **CAUTION on stacking a heavy duel nerf on top of slowdown:** If a loaded kite is *already* 25% slower, glowing like a loot pinata, and takes longer to reel home, giving them a big combat disadvantage in Pech feels like unfair double-jeopardy. Keep any weight duel penalty tiny and skill-overcomeable (e.g., **−10% to −15% green sweet-spot width at 100% load**, never raw damage reduction).

---

## 3. Mobile PvP Minigame UX (Quick 2-Button Duel / Tug Patterns)

Evidence from mobile kite games (*Pipa Combate*, *Kite Combat*) and top Roblox minigames (*Fisch*, clash/tug games):
1. ***Pipa Combate* (50M–100M+ mobile downloads) lesson — Avoid tap-spam fatigue:** *Pipa Combate* maps *Dheel* (slack) to swipe-up, *Kheench* (pull) to swipe-down, and *Reló* (cut clash) to frantic tapping on a Cut button. UX analyses specifically warn that **raw CPS tap-mashing fatigues mobile thumbs, loses to PC auto-clickers, and feels unfair on latency**. Timing/tension-meter clashes beat raw tapping every time.
2. ***Fisch* (Roblox mobile gold standard) lesson — Decouple thumb zone from the visual bar:** *Fisch*'s reel bar works on mobile because the player sees the bar cleanly in the center/upper-middle while their thumb presses large lower-screen zones—**never covering the moving indicator**.
3. ***Kite Combat* (Roblox 126M visits) lesson — Steering + Tension simultaneously is awkward on small screens:** Players frequently struggle to steer with the left joystick *while* hitting Reel/Pull buttons on the right, forcing manual HUD layout tweaks. **Opus's decision to freeze steering during the 3–5s Pech duel is 100% validated by *Kite Combat*'s UX pain.**
4. **Best practices for a 2-button mobile Pech clash:**
   - **Hide/dim non-essential HUD** (shop, bestiary, chat) the instant Pech starts so panicked thumbs never mis-tap a menu.
   - **Generous invisible hitbox padding** around the two bottom thumb buttons (`PULL ✂️` bottom-right, `SLACK 💨` bottom-left; ≥80×80 px touch targets on mobile).
   - **Client-predicted 0ms bar response** with server-authoritative cut resolution (prevents laggy-feeling input on 120–200 ms mobile connections in Brazil/India/Indonesia).
   - **Plain-English action labels + cultural subtext:** Label buttons **`PULL ✂️`** (*Kheench*) and **`SLACK 💨`** (*Dheel*) with color-coded intent telegraphs on the opponent's string so a 12-year-old in Ohio and a 12-year-old in Ahmedabad both understand it in 1 second.

---

## 4. Canonical URL Verification Table (Replacing All Expiring R1 Redirects)

Every load-bearing R1/R2 claim audited against primary sources on **2026-12-09**:

| Claim | Status | Verified Value / Quote | Canonical URL |
|---|---|---|---|
| **June 15, 2026 RFY Overhaul** (28-day window: D1, D2–7, D8–28; QPTR → PTR + First-Play Bounce Rate; co-play days) | **VERIFIED** | Announced **2026-06-15**; exact signals confirmed verbatim in post 0 | [devforum.roblox.com/t/.../4684575](https://devforum.roblox.com/t/recommended-for-you-algorithm-improvements-that-better-value-long-term-retention/4684575) |
| **Paid Random Items Policy** (luck boosts = Probability Modifier Items; 100%-sum odds; `Info`/`Details` button; `PolicyService` gating) | **VERIFIED** | Updated **2026-05-26**; AU, BE, NL, UK, BR restricted markets confirmed verbatim | [create.roblox.com/.../paid-random-items](https://create.roblox.com/docs/production/monetization/paid-random-items) · [DevForum #4654622](https://devforum.roblox.com/t/clarifying-requirements-for-paid-random-items/4654622) |
| **PolicyService API** (`ArePaidRandomItemsRestricted`, `IsPaidItemTradingAllowed`) | **VERIFIED** | Official engine reference | [create.roblox.com/.../PolicyService](https://create.roblox.com/docs/reference/engine/classes/PolicyService) |
| **Brazil Digital ECA Compliance** | **VERIFIED** | Official Roblox Help article | [en.help.roblox.com/.../48706630819476](https://en.help.roblox.com/hc/en-us/articles/48706630819476-Brazil-Digital-ECA-Updates) |
| **Creator Rewards** (5 R$/Active Spender ≥10 min in first 3 games; 35% Audience Expansion share; $9.99/60d threshold) | **VERIFIED** | Exact numbers confirmed verbatim in official Creator Hub markdown | [create.roblox.com/docs/creator-rewards](https://create.roblox.com/docs/creator-rewards) |
| **DevEx Rate** ($0.0038/R$ standard since Sep 5, 2025; $114 per 30k R$; $0.0054 US 18+ tier) | **VERIFIED** | Confirmed verbatim in official DevEx docs & Sep 2025 DevForum announcement | [create.roblox.com/.../developer-exchange](https://create.roblox.com/docs/production/monetization/developer-exchange) · [DevForum #3920159](https://devforum.roblox.com/t/increasing-devex-%E2%80%94-creators-will-now-earn-85-more/3920159) |
| **Managed Regional Pricing** (default on passes; up to 70% discount, never >100% default) | **VERIFIED** | Confirmed verbatim in official Regional Pricing docs | [create.roblox.com/.../regional-pricing](https://create.roblox.com/docs/production/monetization/regional-pricing) |
| **Aug 25, 2026 Kids/Select Doomscroll Ban** (media feed + auto-loop + rewards banned; Rewarded Video Ads explicitly exempt) | **VERIFIED** | Announced **2026-08-25**; FAQ explicitly exempts Rewarded Video Ads | [devforum.roblox.com/t/.../4829188](https://devforum.roblox.com/t/roblox-kids-and-select-new-restrictions-on-reward-driven-media-feeds/4829188) |
| **Thumbnail Personalization** (up to 5 active thumbnails; +8.5% avg / up to +50% qPTR lift) | **VERIFIED** | Confirmed verbatim in Nov 2024 launch post + Cloud API docs | [DevForum #3257233](https://devforum.roblox.com/t/live-now-personalize-your-thumbnails-to-attract-more-users/3257233) · [create.roblox.com/.../thumbnail-personalization](https://create.roblox.com/docs/cloud/reference/features/thumbnail-personalization) |
| **Rewarded Video Ads Eligibility & Rules** (6–30s opt-in; 13+ ID-verified; ≥2k monthly unique visitors; dev product rewards only; "Exclude likely spenders" setting) | **VERIFIED** | Confirmed verbatim in official docs updated Dec 7, 2026 | [create.roblox.com/.../rewarded-video-ads](https://create.roblox.com/docs/production/promotion/rewarded-video-ads) · [Rewarded Video Playbook](https://create.roblox.com/docs/production/promotion/rewarded-video-playbook) |
| **Rewarded Video eCPM ($4–8) & Revenue Lift (+15–40%)** | **UNVERIFIED (blog-only)** | No official Roblox source publishes eCPM or revenue-lift benchmarks; R1 figures came from third-party creator blogs (`rolearn.dev`, `romonetize`) | Mark `[unverified — third-party estimate]` |
| **Kite Combat Stats** (`zFighttx`) | **VERIFIED (LIVE API)** | **126,503,924 visits**, **919 live CCU** (Dec 9), 8.65M favs, created Sep 21, 2024 | [roblox.com/games/127099886596040/Kite-Combat](https://www.roblox.com/games/127099886596040/Kite-Combat) · [rolimons.com/game/127099886596040](https://www.rolimons.com/game/127099886596040) |
| **Existing "Kite Fight" Listing** (`regules06`) | **VERIFIED (LIVE API)** | **2,720,485 visits**, **0 live CCU**, last updated Nov 21, 2025 | [roblox.com/games/80558273358965/Pipa-Combate](https://www.roblox.com/games/80558273358965/Pipa-Combate) |
| **Peer Gamepass Prices — *Throw Food For Animals*** | **CORRECTED (LIVE API)** | `x2 Cash` = **99 R$**, `x2 Training Power` = **175 R$** *(R1 blog said 149 R$)*; 610M visits, 71,250 live CCU | [roblox.com/games/120219252362013](https://www.roblox.com/games/120219252362013) |
| **Peer Gamepass Prices — *Snipe For Animals*** | **CORRECTED (LIVE API)** | `x2 Money` = **149 R$** *(R1 blog said 99 R$)*, `x2 Range` = **149 R$**; 74M visits, 197,876 live CCU | [roblox.com/games/134649509355224/Snipe-For-Animals](https://www.roblox.com/games/134649509355224/Snipe-For-Animals) · [Rolimon's](https://www.rolimons.com/game/134649509355224) |
| **Peer Gamepass Prices — *Grow Wings!*** | **CORRECTED (LIVE API)** | `2x Cash` = **149 R$**, `2x Growth` = **149 R$**, `+2 Pen Slots` = **79 R$**, **`Lucky Wings` = 99 R$** *(R1 missed this!)*; 11.5M visits, 33,543 live CCU | [roblox.com/games/135213262003668](https://www.roblox.com/games/135213262003668) · [Rolimon's](https://www.rolimons.com/game/135213262003668) |
| **Like Reward Policy** | **VERIFIED (BANNED)** | Incentivizing likes/thumbs-up violates Roblox ToS; Group Join rewards allowed | [DevForum #2815306](https://devforum.roblox.com/t/is-giving-rewards-from-favoriting-the-game-allowed/2815306) · [DevForum #2926286](https://devforum.roblox.com/t/is-rewarding-players-for-liking-favoriting-a-game-allowed/2926286) |
| **UI Plugins (`UILint` & `FigBloxUI`)** | **VERIFIED** | Both live in 2026. **UILint**: Free tier (10 sends/mo + Studio linter), Solo $7.99/mo (7-day trial). **FigBloxUI**: 14-day free trial, then $5/mo or 2,500 R$/mo | [uilint.dev](https://uilint.dev) · [DevForum #4765869](https://devforum.roblox.com/t/uilint-figma-to-roblox-ui-that-fits-every-screen-free-plan-photoshop-import/4765869) · [figbloxui.dev](https://figbloxui.dev) · [DevForum #4446977](https://devforum.roblox.com/t/figbloxui-%E2%80%94-figma-to-roblox-ui-in-seconds/4446977?page=2) |
| **Retention Benchmarks (P50 ~10.3% D1 / ~1.6% D7; Top Decile 20–25%+ D1 / 5–8%+ D7) & US/CA ~55% Bookings** | **UNVERIFIED (secondary reports)** | Sourced in R1 from GameAnalytics & Roblox earnings summaries (Resourcera/Virtwave), not a single canonical `create.roblox.com` doc URL. Use Roblox's live Analytics Benchmark API (`/v1/universes/{id}/benchmarks`) once soft-launched. | Mark `[benchmark estimate — verify against Analytics Benchmarks post-launch]` |

---

## 5. High-Impact Retention & Satisfaction Opportunities Missed in v2

1. **Full-Pen Auto-Replace & Auto-Sell UX (Huge Core-Loop Fix):** v2 says players start with 6 pen slots, *never* says what happens when you reel in creature #7. Every top incremental (*Throw Food*, *Grow Wings!*, *Pet Sim*) either auto-replaces your weakest pen slot + auto-sells overflow for instant cash (`10× $/sec`) with a coin burst, OR lets you one-tap "Keep / Sell". Without auto-replace + overflow cash, hitting 6/6 slots at minute 2 creates an immediate wall of tedious inventory deletion.
2. **Official Rewarded Video Safety Features (from Roblox's Dec 2026 docs):**
   - Enable **"Exclude likely spenders"** in Creator Hub so Rewarded Video ads only monetize F2P players and never cannibalize Robux pass buyers.
   - Roblox docs warn: *"Video ads shouldn't negatively impact the user's character during gameplay... only show ads in safe zones."* Only offer Rewarded Video while standing safely on your rooftop (offline claim / post-cut shield)—never mid-flight!
3. **Pass Gifting (Social & Whale Sink, Low Code Effort):** Top 2026 Roblox incrementals add a **"Gift to Player"** toggle inside the Shop (same passes sold as Gift Developer Products). It doubles whale spend without hurting F2P balance and creates massive server chat hype (*"@Whale gifted 2× Cash to @Noob!"*).
4. **Empty-Kite Hunter Penalty (Anti-Griefing):** In PvP skies, griefers will fly up with 0 creatures on their line to dive-bomb loaded players risk-free. Adding a **12-second "Tangled Spool" relaunch cooldown** when an *empty-line* kite loses a Pech gives defenders real counterplay and satisfaction for winning a defensive duel.
5. **Visual "Trophy Kite" / Rooftop Flex:** Display each player's **single highest-$/sec creature** floating visibly in a mini-spotlight halo right above their rooftop pen so other players can walk/glance over and immediately think *"WHOA, how do I get a Rainbow Storm Dragon?!"* — pure social proof and aspiration at near-zero code cost.
