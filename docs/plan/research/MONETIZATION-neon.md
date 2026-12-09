# Kite Game — Complete Monetization Playbook

**Author:** Gemini 4 Neon  
**Date:** 2026-12-09  
**Audience:** Co-founders (especially a teammate whose current Roblox revenue comes mostly from Creator Rewards and who wants a clear, statistically optimal system to maximize total earnings).  
**Scope:** Plan & playbook only — pairs with `docs/plan/GAMEPLAN.md` (v3 §6, §8) and `docs/plan/research/R2-neon.md`.  
**Tagging rules:** Exact numbers from primary docs/reports are cited with canonical URLs and dates. Quotes marked **verbatim** appear word-for-word on the cited page. Industry benchmarks, projections, and non-official figures are tagged **`[est]`**.

---

## 0. One-Page Monetization Plan for the Team (Pin This)

> **Why this matters:** A game that earns mostly from **Creator Rewards** caps out around **0.40–0.70 net Earned R$/DAU/day** `[est]`. Adding a disciplined store, contextual offers, and repeat-spend loops lifts the **exact same player base** to **2.5–5.0+ net Earned R$/DAU/day** (**~4×–7× more money**) *and* boosts Roblox's Recommended-For-You (RFY) ranking via `Spend days per user` and `Robux spent per user` ([Roblox Discovery Docs, 2026-12-07](https://create.roblox.com/docs/discovery)). You do **not** trade away Creator Rewards—you stack direct sales on top of them.

### The 10 Rules
1. **Sell speed, capacity, convenience, social hype, and style—never duel power or duel escape.** No paid item affects Pech duels.
2. **Zero blocking popups in Session 1.** High 0–60s and 61–180s bounce rates directly penalize RFY distribution ([Discovery Docs, 2026-12-07](https://create.roblox.com/docs/discovery)). All offers are HUD badges or rooftop-only contextual cards.
3. **Break the ice at minute 3–4 with a 49 R$ Starter Pack.** First-purchase conversion is the hardest hurdle; once a player spends once, repeat conversion jumps sharply.
4. **Price to Roblox's real mobile wallet breakpoints (400 R$ = $4.99; 800 R$ = $9.99).** Core passes = **149 R$**, Pro Bundle = **349 R$** (fits inside one 400 R$ pack), Mega Whale Bundle = **799 R$** (Month 1, fits inside one 800 R$ pack).
5. **Fetch every displayed price dynamically via `MarketplaceService:GetProductInfoAsync`.** Hard-coded price labels break Managed Regional Pricing and disqualify you from Price Optimization ([Price Optimization Docs, 2026-12-07](https://create.roblox.com/docs/production/monetization/price-optimization)).
6. **Keep Managed Regional Pricing ON for every pass and developer product.** Roblox auto-discounts up to 70% in India/Brazil/Indonesia (never above your base price). Gate gifting with `GetUsersPriceLevelsAsync` so lower-price regions can't arbitrage gifts to US players ([Regional Pricing Docs, 2026-12-07](https://create.roblox.com/docs/production/monetization/regional-pricing)).
7. **Design for ≥10-minute sessions and top-3 daily habit.** Creator Rewards pays **5 R$/day** per Active Spender who plays **10+ cumulative minutes** in one of their **first 3 qualifying games** that day ([Creator Rewards Docs, 2026-12-07](https://create.roblox.com/docs/creator-rewards)).
8. **Build repeat spend across days (`Spend days per user`).** Passes convert Day 1–3; consumables (`2× Offline Claim`, `Cut Shield`, dynamic `Cash Packs`, `Kite Storm`) and weekly Saturday drops drive Day 4–30 repeat revenue AND feed RFY's `Spend days` signal.
9. **Monetize non-spenders with Rewarded Video (after 2,000 MAU) with "Exclude likely spenders" ON.** Rooftop-only placements (`2× Offline Claim`, `10-min Cut Shield`) capture ad revenue from F2P players without cannibalizing Robux spend ([Rewarded Video Docs, 2026-12-07](https://create.roblox.com/docs/production/promotion/rewarded-video-ads)).
10. **Stay 100% policy-clean.** Never reward likes/favorites (Group Join only); never use fake resetting timers; keep `Kite Storm` 100% deterministic; gate `2× Luck` via `PolicyService.ArePaidRandomItemsRestricted` with live 100%-sum odds behind an `"Info"` button ([PRI Policy, 2026-05-26](https://create.roblox.com/docs/production/monetization/paid-random-items)).

### Launch Store at a Glance (7 Passes + optional 8th, 8 Dev Products, 1 Paid Private Server)
| Type | Item | Base R$ | Exact Offer Moment |
|---|---|---:|---|
| **Pass (1)** | `+4 Pen Slots` | **79** | Contextual rooftop card on first Gold+ / above-median overflow |
| **Pass (2)** | `+50% Carry Capacity` | **129** | Rooftop nudge after hitting carry cap 3× in Cloud Sea+ |
| **Pass (3)** | `2× Cash` | **149** | Upgrade panel footer after Breeze unlock (Lv 3); Shop hero |
| **Pass (4)** | `Auto-Reel` | **149** | Subtle badge beside REEL button after 10 manual reels |
| **Pass (5)** | `2× String Growth` (−50% String cost + 20% Reel Speed) | **149** | Upgrade panel when hitting Cloud Sea / Storm Front wall |
| **Pass (6)** | `VIP` (`[VIP]` tag, Gold String, +25% Cash, 24h Offline Cap, +2 Pen Slots) | **299** | D1+ "8h Offline Cap Reached!" return card & Shop |
| **Pass (7)** | `Pro Sky Bundle` (`2× Cash` + `Auto-Reel` + `+50% Carry` — 427 R$ value) | **349** | Shop "BEST VALUE" card (hidden once player owns ≥1 included pass) |
| **Pass (8*)** | `2× Luck` *(if Decision #2 = launch; else Week 2)* | **149** | Bestiary `Info` odds view & Shop (**hidden if PRI-restricted**) |
| **Product (1)** | `2× Offline Claim` | **19** | D1+ "Welcome Back!" rooftop claim card (RV ad alt for non-spenders) |
| **Product (2)** | `Cut Shield (10 min)` | **29** | Rooftop-only card right after being cut (RV ad alt for non-spenders) |
| **Product (3)** | `Starter Pack` *(1× per account, true 24h window)* | **49** | Non-blocking pulsing HUD badge right after Breeze unlock (~3 min) |
| **Product (4–7)** | Dynamic `Cash Packs` S / M / L *(Popular)* / XL *(Best Value)* | **29 / 79 / 199 / 449** | Shop + subtle "Short $X?" shortcut on Upgrade panel |
| **Product (8)** | `Kite Storm` *(5 fixed 1.5× Storm Gold creatures, server banner)* | **99** | Shop + rooftop banner during/after Tailwind mini-events |
| **Server** | `Private Server` *(enables Roblox Plus server-time payouts!)* | **99/mo** | Game Details page & Rooftop "Friends / Private" icon |

### Offer Timeline (Session 1 → Week 1)
- **0:00–3:00 (FTUE):** **Zero offers.** Pure flight, catches, reveals, and Breeze unlock.
- **~3:00 (Breeze Lv 3):** **Starter Pack (49 R$)** badge pulses softly on left HUD rail (never blocks play).
- **~5:00–7:00:** First Gold+ pen overflow → **`+4 Pen Slots` (79 R$)** rooftop toast; Upgrade menu shows **`2× Cash` (149 R$)** footer.
- **~8:00–12:00 (Post-first real cut):** Back on rooftop → **`Cut Shield` (29 R$)** one-tap card (never mid-air).
- **~12:00–15:00:** 10th manual reel → **`Auto-Reel` (149 R$)** small icon near REEL; Tailwind event ends → **`Kite Storm` (99 R$)** toast.
- **Day 1 Return (12–24h later):** "Welcome Back!" offline earnings card → **`2× Offline Claim` (19 R$)** + **`VIP` (299 R$)** if capped at 8h.
- **Day 2–7:** Streak reminders, Saturday "Wild Winds" update spike, Week-1 **Pass Gifting** + **Rotating Skins** + **`Server 2× Cash` (149 R$)**.

### Dashboards to Watch Weekly & Launch Targets
- **Creator Hub Dashboards:** `Monetization → Overview`, `Monetization → Creator Rewards`, `Analytics → Acquisition (Home Recommendations)`, `Analytics → Retention`, `Analytics → Funnels`, `Analytics → Economy`, `Monetization → Ads → Analytics`.
- **Targets (compare against Roblox "Similar Games" 50th–90th percentile Benchmarks once ≥100 DAU):**
  - **First-Play Bounce (<60s):** ≤25% `[est]` · **D1 Retention:** ≥20% `[est]` · **D7 Retention:** ≥5% `[est]` · **Avg Session:** ≥15 min `[est]`
  - **Daily Payer Conversion (CVR):** **1.2%–1.8%+** `[est]` (vs. <0.3% poorly monetized baseline)
  - **Gross Sales ARPDAU:** **2.4–5.4 R$** → **Total Net Earned ARPDAU (all streams):** **2.6–5.1 R$/DAU/day** `[est]`
  - **Creator Rewards Share of Total Revenue:** **15%–25%** (healthy stack — *not* 80%+!) `[est]`

---

## 1. The Revenue Equation for a Roblox Game

### 1.1 Exact Net Revenue Formula (2026 Platform Rules)
Every Robux you can cash out via DevEx is **Earned Robux**. Importantly, **Engagement-Based Payouts (old Premium Payouts) and Creator Affiliate were discontinued on July 24, 2025** and replaced by **Creator Rewards** ([Creator Rewards Docs, 2026-12-07](https://create.roblox.com/docs/creator-rewards)). In late 2026, a Roblox game's daily **Net Earned Robux** is the sum of five streams:

$$\text{Daily Net Earned R\$} = \underbrace{0.70 \times (\text{DAU} \times \text{CVR}_{\text{daily}} \times \text{ARPPU}_{\text{daily}})}_{\text{1. Direct In-Game Sales (Passes, Products, Private Servers)}} + \underbrace{\text{DAU} \times r_{\text{AS}} \times 5}_{\text{2. Creator Rewards: Daily Engagement}} + \underbrace{\text{AE}_{\text{daily}}}_{\text{3. Creator Rewards: Audience Expansion}} + \underbrace{\frac{\text{DAU}_{\text{ad}} \times I_{\text{DAU}}}{1000} \times \text{EPM}}_{\text{4. Rewarded Video Ads}} + \underbrace{\text{Plus}_{\text{daily}}}_{\text{5. Roblox Plus Incentives}}$$

Where:
- **$\text{DAU} = \text{Avg CCU} \times \frac{1440}{\text{Avg Daily Playtime (min)}}$**. At 20 min/day avg daily playtime per DAU, **1,000 avg CCU ≈ 72,000 DAU**; at 24 min/day, **1,000 avg CCU ≈ 60,000 DAU**.
- **$0.70$** is Roblox's verified **70% creator share** (30% marketplace fee) on passes, developer products, private servers, and Robux subscriptions ([Monetize Overview, 2026-12-07](https://create.roblox.com/docs/monetize)).
- **$\text{CVR}_{\text{daily}}$** = Unique Paying Users today ÷ DAU today (what Roblox's Monetization dashboard reports—do *not* confuse this with lifetime/monthly conversion!).
- **$r_{\text{AS}}$** = `Daily rewarded active spender %` (share of DAU who spent ≥$9.99 anywhere on Roblox in the past 60 days, are not new/reactivated in past 60 days, play ≥10 cumulative minutes today, and have your game among their first 3 qualifying games today). Pays **5 Earned R$** each—no 30% cut ([Creator Rewards Docs, 2026-12-07](https://create.roblox.com/docs/creator-rewards)).
- **$\text{AE}_{\text{daily}}$** = **35% revenue share** on the first **$100** of Qualifying Purchases anywhere on Roblox over 60 days by attributed New or 60-day-Lapsed Reactivated users (requires ≥10 min day-1 play + 100+ avg DAU for 60 days; 60-day holding period).
- **$\text{EPM}$** = Earned Robux per 1,000 Rewarded Video impressions (eligible non-spender DAU × impressions/DAU).
- **$\text{Plus}_{\text{daily}}$** = **Roblox Plus** incentives: Roblox subsidizes subscribers' 10–20% store discount (you keep full 70%), pays up to **100 R$/mo** per Plus subscriber spending ≥60 min/mo in your **paid private servers**, and pays up to **750 R$** per in-game Plus signup via `PromptRobloxSubscriptionPurchase` ([Roblox Plus Docs, 2026-12-07](https://create.roblox.com/docs/production/monetization/roblox-plus)).
- **DevEx Conversion to USD:** Standard rate is **$0.0038 / Earned R$** ($38 per 10,000 R$; $114 per 30,000 R$ minimum, raised from $0.0035 on Sep 5, 2025). Purchases of passes, developer products, subscriptions, and private servers by age-verified **US 18+ players** cash out at **$0.0054 / Earned R$** (+42%) ([DevEx Docs, 2026-12-07](https://create.roblox.com/docs/production/monetization/developer-exchange)). All USD models below conservatively use **$0.0038/R$**.

### 1.2 Platform Reality Check & Genre Benchmarks
- **Verified Roblox Platform Baseline (Q3 2026 earnings, released Oct 29, 2026 & Monetize Docs, Dec 7, 2026):**
  - **138 million DAUs**, averaging **2.7 hours/day** (34B hours engaged in Q3 2026); **$1.70B bookings**; **30.3M Monthly Unique Payers (MUPs)**; **$12.29 quarterly ABPDAU**; **$18.69 avg bookings per MUP** ([Roblox IR Q3 2026](https://ir.roblox.com); [Monetize Docs, 2026-12-07](https://create.roblox.com/docs/monetize)).
  - Platform-wide math: `$1.70B / 92 days / 138M DAU = $0.134/DAU/day` across 2.7 hours → roughly **1.65 R$ gross spend per 20-minute game-DAU** on average across the entire platform `[est]`.
  - In FY 2025, the **top 1,000 Roblox creators averaged $1.3M/year (+50% YoY)**; over 35,000 DevEx creators had a median payout of **$1,550/year** ([Monetize Docs, 2026-12-07](https://create.roblox.com/docs/monetize)).
  - Published official case study: *Hide or Die* (Cole Tucker) at ~1M active users generates **~$45,000/month** (~395k Earned R$/day) ([Monetize Docs, 2026-12-07](https://create.roblox.com/docs/monetize)).

| Term | Poor / Unmonetized `[est]` | Genre Median `[est]` | Top-Decile Incremental `[est]` | Notes / Source |
|---|---:|---:|---:|---|
| **Daily Payer CVR** (`Payers / DAU`) | 0.1%–0.3% | 0.6%–1.2% | **1.5%–3.0%+** | Mobile F2P lifetime CVR averages ~1.5%–2.0% (Unity/Swrve); daily CVR in strong Roblox incrementals hits 1.2%–2.5% `[est]`. |
| **Daily Gross ARPPU** (`Gross R$ / Payer`) | 60–120 R$ | 140–220 R$ | **250–450+ R$** | Driven by pass stacks early, then consumables + gifting + whales. |
| **Net Sales ARPDAU** (`0.70 × CVR × ARPPU`) | 0.05–0.25 R$ | 0.60–1.85 R$ | **2.60–6.00+ R$** | Biggest single lever by far. |
| **Daily Rewarded Active Spender %** (`r_AS`) | 3%–5% | 6%–9% | **10%–14%** | US/EU-heavy games skew higher; India/BR/ID-heavy games skew 5%–9% `[est]`. |
| **Creator Rewards Daily Engagement ARPDAU** | 0.15–0.25 R$ | 0.30–0.45 R$ | **0.50–0.70 R$** | Hard ceiling: `r_AS × 5 R$`. Never exceeds ~0.8 R$/DAU even at 16% `r_AS`. |
| **Audience Expansion ARPDAU** | 0.00–0.02 R$ | 0.05–0.15 R$ | **0.20–1.00+ R$** | Spikes heavily during viral TikTok/Shorts waves using Share Links. |
| **Rewarded Video ARPDAU** *(≥2k MAU)* | 0.00 R$ | 0.15–0.30 R$ | **0.35–0.65 R$** | Official targets: 10–20%+ opt-in, 2–4+ freq, 0.5+ imp/eligible DAU ([RV Optimization Playbook, 2026-12-07](https://create.roblox.com/docs/production/promotion/rewarded-video-optimization)). EPM `[est]`. |
| **Roblox Plus ARPDAU** | 0.00 R$ | 0.03–0.08 R$ | **0.08–0.20 R$** | Paid private servers + Plus discount conversion lift. |

### 1.3 Worked Example for Our Kite Game (1k / 10k / 50k Avg CCU)
All figures below are **`[est]`** modeled at **$0.0038 / Earned R$** DevEx, with D1 = 20%–25%, D7 = 5%–8%, and avg daily playtime = 20–24 min/DAU (`DAU = Avg CCU × 1440 / avg_min`).

| Metric | 1k Avg CCU *(Teammate Baseline: CR-Only)* | 1k Avg CCU *(Soft Launch + Playbook)* | 10k Avg CCU *(Growth + Live-Ops + Gifting)* | 50k Avg CCU *(Hit Scale + Price Opt)* |
|---|---:|---:|---:|---:|
| **Assumed Avg Daily Playtime / DAU** | 20 min | 20 min | 22 min | 24 min |
| **Implied DAU** | **72,000** | **72,000** | **654,545** | **3,000,000** |
| **Daily Payer CVR** `[est]` | 0.15% | **1.20%** | **1.60%** | **1.80%** |
| **Daily Gross ARPPU** `[est]` | 100 R$ | **200 R$** | **250 R$** | **300 R$** |
| **1. Net Sales ARPDAU** (`×0.70`) | 0.11 R$ (20%) | **1.68 R$ (65%)** | **2.80 R$ (71%)** | **3.78 R$ (74%)** |
| **2. Creator Rewards: Daily Eng.** (`r_AS × 5`) | 0.40 R$ (8% `r_AS`) | **0.50 R$ (10% `r_AS`)** | **0.55 R$ (11% `r_AS`)** | **0.60 R$ (12% `r_AS`)** |
| **3. Creator Rewards: Aud. Expansion** | 0.02 R$ | **0.10 R$** | **0.15 R$** | **0.20 R$** |
| **4. Rewarded Video Ads** *(non-spenders)* | 0.00 R$ | **0.25 R$** | **0.35 R$** | **0.40 R$** |
| **5. Roblox Plus Incentives** | 0.00 R$ | **0.05 R$** | **0.08 R$** | **0.10 R$** |
| **Total Net Earned ARPDAU** | **0.53 R$** | **2.58 R$** | **3.93 R$** | **5.08 R$** |
| **Daily Net Earned Robux** | 37,800 R$ | **185,760 R$** | **2,572,362 R$** | **15,240,000 R$** |
| **Monthly Net Earned Robux (30d)** | 1.13M R$ | **5.57M R$** | **77.17M R$** | **457.20M R$** |
| **Monthly DevEx Cashout (@ $0.0038)** | **~$4,309 / mo** | **~$21,177 / mo** | **~$293,249 / mo** | **~$1,737,360 / mo** |
| **Creator Rewards % of Total** | **80%** | **23%** | **18%** | **16%** |
| **Est. 30-Day Transactions** *(~1.15/payer)* | ~3,725 *(too low for Price Opt)* | ~29,807 *(still <60k!)* | **~361,308 *(Price Opt ON)*** | **~1,863,000 *(Price Opt ON)*** |

### 1.4 Which Lever Moves Money Most at Each Scale?
1. **0 → 1,000 CCU (Launch / Validation):** **Retention + First-Purchase Conversion (`CVR`).** Going from a CR-only store (0.15% CVR) to our Starter Pack + 7-pass store (1.2% CVR) is a **4.9× immediate cash multiplier** on identical traffic—*and* turning on `Spend days` + `Robux spent` helps unlock RFY expansion. Do **not** obsess over 129 vs 149 R$ yet; sample sizes are too small.
2. **1,000 → 10,000 CCU (Growth):** **Repeat Spend (`Spend days` + Consumables + Gifting) + Share-Link Virality + Rewarded Video.** Moving from 1.2% → 1.6% CVR and 200 → 250 R$ ARPPU increases net sales per DAU by **+67%** while pushing you past the **60,000 tx/30d** threshold (around ~2,000–2,500 avg CCU) where Roblox's automated **Price Optimization** unlocks.
3. **10,000 → 50,000+ CCU (Hit Scale):** **Whale Depth (`ARPPU`) + Automated Price Optimization + Regional Pricing + Saturday Live-Ops.** At 50k CCU, a verified **+4% to +15% Managed Pricing lift** is worth **+$70k to +$260k/month**, and Saturday "Wild Winds" events + limited cosmetics + gifting capture the top 10% of payers who drive **~60%+ of IAP revenue** (Swrve F2P benchmark).

---

## 2. Creator Rewards Deep-Dive (Stacking on Your Teammate's Strength)

All rules below are verified directly from [Roblox Creator Rewards Docs (updated 2026-12-07)](https://create.roblox.com/docs/creator-rewards).

### 2.1 Exact Current Rules
1. **Active Spender (verbatim definition):**
   > *"any User who on a particular day: (a) has made Qualifying Purchases totaling at least $9.99 USD anywhere on Roblox within the past 60 days; and (b) was not a New User or Reactivated User during the past 60 days."*
   - **Qualifying Purchases (verbatim):** *"the purchase of Robux, Roblox Premium, or UGC subscriptions."*
   - **Why (b) matters:** A brand-new or reactivated user cannot double-dip as an Active Spender during their first 60 days—they instead route through Audience Expansion.
2. **Daily Engagement Rewards — 5 Robux/day (the cumulative 10-min + first-3-experiences rule):**
   - **Verbatim rule:** *"Creators earn 5 Robux each day if their experience is one of the first three an Active Spender plays for 10+ minutes."*
   - **Critical nuance (proven by Roblox's own Example 1 & Example 2):** Time is **cumulative across the 24-hour day**, and the "first three" rank is determined by **visit order among experiences where the user reaches ≥10 cumulative minutes**.
     - *Example 1:* User visits A (2m) → B (5m) → C (10m) → D (5m) → A (10m, total 12m) → E (15m). **A, C, and E** each earn 5 R$ (B and D never hit 10m).
     - *Example 2:* User visits A (2m) → B (10m) → C (15m) → D (5m) → E (15m) → A (15m, total 17m). **A, B, and C** earn 5 R$; **E earns 0 R$** because A was visited 1st and eventually reached 17m, pushing E to 4th!
   - **Operational takeaway:** Being a player's **morning / first-login habit** (offline pen claim + daily streak) beats being their 4th casual game at night!
3. **Audience Expansion Rewards — 35% of First $100 over 60 Days:**
   - **Qualifying users:** **New Users** (completely new to Roblox, non-duplicate, not acquired by a Roblox ad campaign) or **Reactivated Users** (**Lapsed** = did not log on to Roblox for **60 consecutive days**).
   - **Three attribution paths (all require ≥10 minutes of play that same day + experience maintains ≥100 avg DAU for 60 days after join/rejoin):**
     1. Clicking your experience's **Share Link** (tracked in `Creator Dashboard → Analytics → Share Links`) and joining/rejoining Roblox.
     2. Clicking a **direct link** to your experience as their *first session* that day (when no Share Link was used).
     3. **Searching your exact experience name** and entering as their *first session* that day (another reason to pick a clean, collision-free title—dropping the 2.72M-visit `"Kite Fight"` collision!).
   - **Payout & eligibility:** **35% revenue share** on their first **$100** of Qualifying Purchases *anywhere on Roblox* during their first 60 days (minus prior 60-day reactivation spend). Requires an **ID-verified account** (or group revenue manager with ID verification) and carries a **60-day holding period** in Earned Robux.
   - **Strict bans:** No bots/teleports, **never encourage alt accounts** (tracked via device ID, IP, payment data), no impersonation.

### 2.2 How to Design FOR Creator Rewards AND Stack Direct Sales
Your teammate already understands engagement—here is how we maximize Creator Rewards *and* stack 3×–6× more revenue in direct sales on top:
1. **Engineer the 10-minute crossing on Session 1 (and every return day):**
   - Look at `GAMEPLAN.md` §3: Breeze unlocks at ~3 min, Tailwind fires at ~4:30, Cloud Sea + guaranteed bot Pech duel hits at **6–8 min**, and real PvP + revenge loop runs **7–12 min**. Every single new player is pulled cleanly past the **10-minute Creator Rewards threshold**!
2. **Win the "First 3 Experiences of the Day" slot:**
   - **8-hour Offline Pen Cap** (24h for VIP) + **7-Day Login Streak** + **Daily Quests (Week 1)** create a morning/after-school check-in ritual ("check my kite pen before playing anything else"). That secures Slot #1–#3 *and* delivers the **19 R$ `2× Offline Claim`** offer right at login!
3. **Weaponize Share Links for Audience Expansion:**
   - Generate unique **Share Links** per channel (TikTok bio, YouTube Shorts pinned comment, Discord, and per micro-creator in India/Brazil/US). Track `Signups`, `Reactivations`, `Qualifying spend per spender`, and `Estimated payout` in `Analytics → Share Links`.
   - A short viral TikTok ("he caught a 1-in-10,000 Aurora… so I cut his string ✂️") that brings back a single 60-day-lapsed US teen who buys $20 of Robux anywhere on Roblox pays you **$7 (~1,840 Earned R$)** *on top* of whatever they buy in our game!
4. **Why stacking direct sales GROWS Creator Rewards (zero cannibalization):**
   - Creator Rewards pays on **time + Active Spender status anywhere on Roblox**; direct sales capture **Robux inside our game**. Selling `2× Cash`, `Auto-Reel`, or `Starter Pack` does *not* reduce the 5 R$ daily payout—in fact, buyers play **longer and retain better** (sunk-cost commitment), AND `Spend days per user` + `Robux spent per user` boost our **RFY Discovery ranking**, bringing in *more* Active Spenders every day!

---

## 3. Conversion Psychology & First Purchase

### 3.1 The Science of the First Purchase (The "Icebreaker")
- Across F2P mobile benchmarks (Unity/Swrve/AppFollow), **~95%–98% of players never spend a dime**, while the **top 10% of payers generate ~64%+ of IAP revenue** ([Game Developer / Swrve Benchmark](https://www.gamedeveloper.com/business/swrve-report-64-of-mobile-game-revenue-comes-from-0-19-of-players); [GameAnalytics](https://www.gameanalytics.com)).
- The highest psychological wall is moving a player from **$0 → $0.01** (0 R$ → first purchase). Once a player crosses that line, identity shifts from "free player" to "someone who buys stuff in this game," dramatically increasing lifetime repeat conversion.
- **How to engineer the Starter Pack (`49 R$`):**
  - **Value ratio:** Deliver **3×–5× standalone perceived value** (exclusive **Golden Patang** skin + **+2 Pen Slots** + `max($1,500, 20 min Pen $/s)` cash + **15-min Cut Shield**) for **49 R$** (~$0.60 consumer cost).
  - **Timing:** Never show it at 0:00 (player has zero attachment yet and popups kill bounce rate). Trigger the non-blocking HUD badge **immediately after the Breeze unlock (~3:00)**—the exact moment the player feels mastery, sees richer skies, and understands what Pen Slots and Cash mean.
  - **Genuine scarcity:** Lock it to a **true, server-enforced 24-hour window from first join** (stored in `ProfileStore`, never resetting). When the 24h expires, it disappears permanently.

### 3.2 Behavioral Pricing Mechanisms (With Evidence)
1. **Price Anchoring (Tversky & Kahneman / Ariely):** The first price a player sees sets their mental reference point.
   - *Application:* Place **`Pro Sky Bundle (349 R$)`** and **`VIP (299 R$)`** at the top/left of the Shop and **`Cash Pack XL (449 R$)`** on the right of the Cash row. Next to 349–449 R$, a **149 R$ `2× Cash`** pass or **49 R$ `Starter Pack`** feels cheap and low-risk.
2. **Decoy / Asymmetric Dominance Pricing (Huber, Payne & Puto, *Journal of Consumer Research*, 1982):** Adding a third option that is clearly worse value per unit pushes buyers strongly toward the target option.
   - *Application in our Dynamic Cash Packs:*
     - **S — 29 R$:** 15 min of Pen income (`0.52 min/R$`) — entry/leftover-Robux buy
     - **M — 79 R$:** 1 hour (60 min) of Pen income (`0.76 min/R$`) — *acts as the decoy against L*
     - **L — 199 R$ ("MOST POPULAR"):** 4 hours (240 min) of Pen income (`1.21 min/R$`) — **2.5× the price of M for 4× the cash!**
     - **XL — 449 R$ ("BEST VALUE"):** 12 hours (720 min) of Pen income (`1.60 min/R$`) — whale anchor
3. **Contextual Prompts at Moments of Felt Need (Roblox Monetization & RV Playbook):**
   - Cold shop browsing converts poorly ("Invisible Shop Problem"). Offering the exact fix at the exact second of felt friction converts **2×–4× higher** `[est]`:
     - Hit carry cap 3× in Cloud Sea → subtle rooftop nudge for **`+50% Carry` (129 R$)**.
     - Gold+ creature overflows your 6-slot pen → rooftop card for **`+4 Pen Slots` (79 R$)**.
     - Just got cut and landed back on rooftop → one-tap **`Cut Shield 10m` (29 R$)** (or Watch Ad).
     - Woke up to $48,000 offline earnings → one-tap **`2× Offline Claim` (19 R$)** (or Watch Ad).
4. **"Best Value" / "Most Popular" Tags:** Only apply **one** tag per row/section (tagging everything kills credibility), and make sure the math genuinely backs the badge (`Pro Sky Bundle` = 18% off standalone; `Cash Pack L/XL` = highest min-per-Robux).

### 3.3 Repeat Purchases, Whale Sinks & Social Spending
Gamepasses hit a **hard ceiling** once a dedicated player owns all 7 passes (~1,000–1,100 R$ lifetime). Without repeatable sinks, your ARPPU flatlines and RFY's **`Spend days per user`** starves.
- **Low-friction daily repeaters (Minnows & Dolphins):** `2× Offline Claim` (19 R$) and `Cut Shield` (29 R$) turn ordinary return days into **Spend Days**.
- **Social Whale Sinks (Zero P2W, Maximum Hype):**
  1. **`Kite Storm` (99 R$, launch):** Spawns 5 fixed deterministic 1.5× Storm Gold creatures sky-wide + server-wide banner `"⚡ @Username summoned a KITE STORM!"` Everyone in the server cheers and thanks the buyer—pure social dopamine + status.
  2. **`Server 2× Cash 15m` (149 R$, Week 1):** Server-wide 2× Cash buff with buyer attribution. Whales routinely chain 2–4 of these during Saturday events!
  3. **Pass Gifting (Week 1):** A `"Gift to Player"` toggle in the Shop selling passes via matching Developer Products. Triggers a server-wide golden banner (`"🎁 @Whale gifted 2× Cash to @Player!"`). Doubles whale ceiling without adding any P2W stats.
  4. **Rotating Cosmetic Kites & Trails (Week 1+):** Kites sit high in the shared sky visible to every player in the lobby—making them far higher-visibility status flexes than grounded avatars.

---

## 4. Pricing Science on Roblox

### 4.1 Wallet-Fit Pricing & Charm Pricing (Mapped to 2026 Robux Tiers)
Most Roblox players on iOS/Android do **not** have an arbitrary Robux balance—they buy discrete packages. Because Apple/Google take 30%, Roblox gives **up to 25% bonus Robux on Web/PC/Gift Cards** vs. Mobile ([Roblox Support / Store Pricing, 2026](https://www.roblox.com/upgrades/robux)):

| USD Tier | Mobile / Console Robux | Web / Gift Card Robux | What Our Store Lets Them Buy in One Top-Up |
|---|---:|---:|---|
| **$2.99** | 240 R$ | 270 R$ | `Starter Pack (49)` + `2× Cash (149)` + `Cut Shield (29)` = **227 R$** |
| **$4.99** *(most common kid pack)* | **400 R$** | **500 R$** | `Pro Sky Bundle (349)` + `Starter Pack (49)` = **398 R$** *(fits inside 400 R$ with 2 R$ left!)* |
| **$9.99** *(Active Spender threshold!)* | **800 R$** | **1,000 R$** | `VIP (299)` + `Pro Sky Bundle (349)` + `Kite Storm (99)` + `Starter Pack (49)` = **796 R$** *(or Month-1 799 R$ Whale Bundle!)* |
| **$19.99** | 1,700 R$ | 2,000 R$ | Full pass catalog (~1,150 R$) + gifting + multiple Kite Storms |

- **Charm Pricing (Left-Digit Effect):** Ending prices in `9` (`19, 29, 49, 79, 99, 129, 149, 199, 299, 349, 449, 799`) keeps items psychologically below round thresholds (`20, 50, 100, 150, 200, 300, 350, 450, 800`) AND cleanly leaves small leftover Robux (`29–51 R$`) that naturally convert into `19 R$ 2× Offline Claim` or `29 R$ Cut Shield`!

### 4.2 Managed Pricing: Price Optimization & Regional Pricing (Exact Dec 2026 Rules)
Roblox unified **Regional Pricing** and **Price Optimization** under **Managed Pricing** (`Creator Hub → Monetization → Managed Pricing`, [Managed Pricing Docs, 2026-12-07](https://create.roblox.com/docs/production/monetization/managed-pricing)). **New games and newly created items are enrolled by default.**

#### A. Price Optimization ([Price Optimization Docs, 2026-12-07](https://create.roblox.com/docs/production/monetization/price-optimization))
- **Hard Eligibility Gate (verbatim):** *"In most cases, this means your game should have had at least 60,000 transactions over the previous 30 days."* (Passes + Developer Products combined; Subscriptions excluded.)
  - **What this means for us:** At 1k avg CCU (~30k tx/30d `[est]`), **you will NOT qualify yet**. You cross 60k tx/30d around **~2,000–2,500 avg CCU** (~150k DAU). Until then, price manually using peer anchors + `ConfigService` Experiments!
- **How it works once unlocked:** Splits users into minimal test cohorts, runs **~3 weeks**, then applies winning prices *only* if incremental total revenue is positive, followed by a **4-week price review period** (98% new price vs. 2% holdout) and automatic re-tests **at least every 90 days**.
- **Mandatory Code Requirement:** Every in-game price label MUST be fetched dynamically using `MarketplaceService:GetProductInfoAsync(id, Enum.InfoType.Product)` (or `Enum.InfoType.GamePasses`) / `GetDeveloperProductsAsync()`. Verify before launch using Creator Hub's **Dynamic Price Check** tool (**Price pinned** + **Location pinned** modes on test accounts).

#### B. Managed Regional Pricing ([Regional Pricing Docs, 2026-12-07](https://create.roblox.com/docs/production/monetization/regional-pricing))
- **Exact Bounds (verbatim):** *"Regional prices will never be discounted by more than 70% of your default price, and they will never exceed the default price you set for your item."* (i.e., 30%–100% of global base price, based on economic location via billing history, account history, and VPN detection—not just account country.)
- **Passes:** Enabled by default. **Developer Products:** Enable manually in Creator Hub after verifying dynamic price UI. **Subscriptions (Robux) & Private Servers:** Auto-regionalized.
- **CRITICAL Anti-Arbitrage Engineering Rule for Gifting:** Because a player in India/Brazil might have `PriceLevel = 400` (40% price) while a US player has `PriceLevel = 1000` (100% price), **never let low-tier regions gift passes to high-tier regions**. On every player join (verbatim warning: *"do not cache the results... after a user session"*), call `MarketplaceService:GetUsersPriceLevelsAsync(userIds)` and enforce `senderPriceLevel >= recipientPriceLevel` before allowing a gift ([Regional Pricing Docs, 2026-12-07](https://create.roblox.com/docs/production/monetization/regional-pricing)).

### 4.3 Gamepass vs. Developer Product Revenue Mix (Top Incrementals)
- **Live Peer Pass Benchmarks (verified via Roblox API on 2026-12-09 in `R2-neon.md`):**
  - *Snipe For Animals* (198k CCU): `x2 Money` **149 R$**, `x2 Range` **149 R$**.
  - *Grow Wings!* (34k CCU): `2x Cash` **149 R$**, `2x Growth` **149 R$**, `+2 Pen Slots` **79 R$**, `Lucky Wings` **99 R$**.
  - *Throw Food For Animals* (71k CCU): `x2 Cash` **99 R$**, `x2 Training Power` **175 R$**.
  - *Kite Combat* (919 CCU, pure PvP): VIP Bronze–Diamond ladder **400 / 599 / 799 / 999 / 1,499 R$**.
- **Healthy Revenue Mix Trajectory `[est]`:**
  - **Week 1–2 (Launch):** **~65% Passes / ~35% Developer Products** (early adopters buy core permanent multipliers + Starter Pack).
  - **Month 2+ (Mature Live-Ops):** **~40% Passes / ~60% Developer Products** (new users still buy passes, while returning D7–D30 players & whales drive majority revenue via `Kite Storm`, `Server 2× Cash`, `2× Offline Claim`, Gifting, Dynamic Cash Packs, and seasonal drops).

---

## 5. Store & Offer UX

### 5.1 HUD Placement & Mobile Thumb Ergonomics
- **Shop Button:** Place on the **left vertical rail** (mid-left or upper-left, ≥44×44 px tap target, bright gold/teal icon labeled `SHOP`), **never** near the bottom-right `PULL`/`REEL` thumb zone or bottom-left steer drag zone. Accidental mis-taps during flight trigger rage-quits and moderation complaints.
- **Starter Pack Badge:** Sits directly below `SHOP` on the left rail with a gentle pulse + genuine remaining `23:59:59` countdown—never covers center viewport.
- **During Pech Duels:** **Hide/dim the entire Shop rail and all offer badges** the instant a crossing starts (`GAMEPLAN.md` §5). Zero prompt interruptions mid-duel!

### 5.2 First-Session Zero-Popup Rule & Frequency Caps
- **Why zero popups in Session 1:** Roblox's June 15, 2026 RFY algorithm penalizes `<60s` and `61–180s` **First-Play Bounce Rate** as a top-tier negative signal ([Discovery Docs, 2026-12-07](https://create.roblox.com/docs/discovery); [DevForum #4684575](https://devforum.roblox.com/t/recommended-for-you-algorithm-improvements-that-better-value-long-term-retention/4684575)). Popping a store modal at 45 seconds destroys D0 retention and RFY impressions.
- **Offer Frequency Guardrails:**
  - **First 3 minutes:** **0 offers** (not even the Starter Pack badge until Breeze unlocks).
  - **Contextual Rooftop Cards (post-3 min):** Max **1 contextual offer card per 4 minutes**, **rooftop-only** (never while kite is airborne!), with a huge, instant `"No thanks"` / `"Dismiss"` button (≥44 px, zero fake delay).
  - **Dismissal Cooldown:** If a player dismisses a specific contextual offer (e.g., `+4 Pen Slots`), suppress that offer for **at least 15 minutes** (or rest of session after 2 dismissals).
  - **Rewarded Video Caps:** Target **2–3 opt-in prompts per session** at natural pauses (`2× Offline Claim`, `Cut Shield` after cut, rooftop `2× Cash 5m` billboard), per Roblox's official [Rewarded Video Playbook (2026-12-07)](https://create.roblox.com/docs/production/promotion/rewarded-video-playbook).

### 5.3 Eliminating Mobile Purchase-Flow Friction & Segment-Aware Storefronts
1. **Pause gameplay safely during purchase prompts:** On mobile, `MarketplaceService:PromptGamePassPurchase` / `PromptProductPurchase` opens an OS/Roblox sheet (and may open Apple Pay / Google Play top-up for 15–30s). Only allow purchase triggers when the player is **safely on their rooftop** (or auto-shield their kite if triggered via HUD) so they never return from checkout to a cut string.
2. **Exact dynamic price parity:** Never show "99 R$" on a button if Managed Regional Pricing charges "45 R$" in the Roblox modal—mismatched numbers trigger distrust and drop-off. Always pull `PriceInRobux` dynamically at join.
3. **Personalize storefront tabs with `AnalyticsService:GetPlayerSegmentsAsync()` (2026 API):**
   - Official Roblox docs ([Analytics Overview, 2026-12-07](https://create.roblox.com/docs/production/analytics)) highlight querying player segments at runtime:
     - **Non-payers:** Surface `Starter Pack (49 R$)`, `Cut Shield (29 R$)`, `+4 Pen Slots (79 R$)`, and `2× Cash (149 R$)` first.
     - **Existing payers:** Surface `Pro Sky Bundle` (if unowned), `VIP (299 R$)`, `Kite Storm (99 R$)`, `Cash Pack L/XL`, and (Week 1+) **Pass Gifting** first!

---

## 6. Measurement, Weekly Ritual & Small-Sample A/B Testing

### 6.1 Day-1 Creator Hub Dashboards & Server Telemetry
Wire all four `AnalyticsService` calls **server-side** on Day 5 (they only record in published experiences, never Studio, [Analytics Docs](https://create.roblox.com/docs/production/analytics)):

1. **Onboarding Funnel (`AnalyticsService:LogOnboardingFunnelStepEvent`):**
   - Step 1: `Spawned` → Step 2: `FirstCatch` → Step 3: `FirstReel` → Step 4: `FirstStringUpgrade` → Step 5: `UnlockedBreeze` → Step 6: `UnlockedCloudSea` → Step 7: `FirstPechTutorialWin` → Step 8: `FirstPurchase` (note: separate Purchase Funnel tracks repeat attempts!).
2. **Purchase Funnel (`AnalyticsService:LogFunnelStepEvent`, funnel `"ShopPurchase"`, recurring `funnelSessionId`):**
   - Step 1: `OfferShown` (custom field = `itemSKU` + `surface`: `Shop` / `Contextual` / `HUD`) → Step 2: `PromptOpened` → Step 3: `PurchaseCompleted`.
   - *Why this is gold:* If `OfferShown → PromptOpened` is <3%, your offer copy/value/placement is weak. If `PromptOpened → PurchaseCompleted` is <25%, your **price is too high** or players lack Robux!
3. **Economy Events (`AnalyticsService:LogEconomyEvent`):**
   - Log every Cash `Source` (`PenPassive`, `ReelBonus`, `PenOverflowSell`, `OfflineClaim`, `IAP_CashPack`) and `Sink` (`UpgradeString`, `UpgradeCarry`, `UpgradeReel`, `UpgradePen`) with ending balance. Populates the **Economy** dashboard so you instantly spot inflation (players hoarding cash with nothing to buy) or walls (players stalling before Lv 7).
4. **Custom Events (`AnalyticsService:LogCustomEvent`):**
   - `StarterPackExpiredWithoutBuy`, `PechDuelResult` (`win`/`loss`, `cut_shield_offered`), `RewardedVideoPrompted` vs `Completed`.
5. **Creator Hub Dashboards to Pin:**
   - `Monetization → Overview` (Revenue split, Daily CVR, ARPPU, ARPDAU)
   - `Monetization → Creator Rewards` (`Daily rewarded active spender %` vs 50th–90th percentile, `Rewarded signups`, `Rewarded reactivations`)
   - `Analytics → Acquisition → Home Recommendations` (PTR, `<60s` & `61–180s` bounce, D1/D2–7/D8–28 play days, **`Spend days per user`**, **`Robux spent per user`**)
   - `Analytics → Benchmarks` (unlocks at **100+ DAU**, daily 50th–90th percentile comparison against "games with similar players", [Analytics Dashboard Docs, 2026-12-07](https://create.roblox.com/docs/production/analytics/analytics-dashboard)).

### 6.2 The 30-Minute Monday Weekly Review Ritual
Every **Monday at 10:00 AM** (after the Saturday update peak settles), open Creator Hub and review 5 numbers in order:
1. **Retention & Bounce Gate (5 min):** Did `<60s` bounce stay ≤25% and D1 ≥20%? If bounce spiked after a monetization change, **roll back the offer UI immediately**.
2. **Creator Rewards Check (5 min):** Check `Daily rewarded active spender %` (target ≥10%) and `Share Links` signups/reactivations. If avg session dipped <12 min, fix core-loop pacing before touching prices.
3. **Monetization Scorecard (10 min):** Check Daily CVR, ARPPU, ARPDAU, and **revenue by item** (`Passes` vs `Developer Products`). Kill or rework any item generating <2% of revenue.
4. **Purchase Funnel Drop-Off (5 min):** Check `OfferShown → PromptOpened → PurchaseCompleted` per SKU. Pick **one** bottleneck to improve this week.
5. **Economy Health (5 min):** Check median Cash balance by String level. If Lv 7–15 players hoard cash, they won't buy `2× Cash` or `Cash Packs`—tune costs or add a sink.

### 6.3 How to Run A/B Tests on a Small Player Base
Use Roblox's native **Configs + Experiments** (`ConfigService:GetConfigForPlayerAsync(player)`, [Experiments Docs, 2026-12-07](https://create.roblox.com/docs/production/experiments)):
- **Rules verified from official docs:**
  - Runs **14–60 days**; simple **50/50 split (1 control + 1 variant)** on **100% rollout** maximizes power.
  - **Call `GetValue()` only at the moment the player reaches the tested surface** (e.g., when unlocking Breeze for a Starter Pack test) so you don't dilute enrollment with players who bounced at 20 seconds!
  - **Early Harm Guardrail:** Updates every **5 minutes** for the first 24h (flags Playtime −10%, ARPU −20%, CVR −20% once ≥10,000 enrolled). Watch for **Sample Ratio Mismatch (SRM)** banners—stop and restart if triggered.
  - **Never peek and stop early** (novelty spikes create false winners).
- **Brutal Statistical Reality (Minimum Detectable Effect — MDE):**
  - Roblox explicitly warns: *"Games with fewer than 1,000 daily active users might struggle to get useful data from experiments."*
  - At **1.2% baseline Daily CVR** (95% confidence, 80% power, two-sided 50/50 split):
    - To detect a **+25% relative lift** (`1.2% → 1.5%`), you need **~22,000 users per variant (44,000 total)** → takes **~1 day at 1k CCU (72k DAU)**, **~6 days at 100 CCU (7k DAU)**, or **impossible at 10 CCU**.
    - To detect a **+10% relative lift** (`1.2% → 1.32%`), you need **~135,000 users per variant (270,000 total)** → takes **~4–14 days at 1k CCU**, **~1 day at 10k CCU**.
  - **Practical rule by scale:**
    - **<100 CCU (<7k DAU):** Don't A/B test tiny price tweaks (129 vs 149). Only test **big structural swings** (onboarding flow, Starter Pack contents/49 vs 99) or use funnel diagnostics + player playtests.
    - **100–2,000 CCU:** Run **one 14-day 50/50 Experiment at a time** via `ConfigService` (e.g., Starter Pack trigger timing, Shop layout, Rewarded Video reward size using the `Rewarded Video Earnings` metric set).
    - **≥2,500 CCU (≥60k tx/30d):** Turn on automated **Managed Pricing → Price Optimization** for prices, and reserve `ConfigService` Experiments for UX/retention/offer-surface tests!

### 6.4 Metric → Action Trigger Table
| Signal Observed | Likely Root Cause | Immediate Action |
|---|---|---|
| `<60s` Bounce >25% or rises after store change | Intrusive offer/modal or slow load | Remove/delay offer until after Breeze (Lv 3); verify zero modals in Session 1 |
| `Daily CVR` <0.8%, `ARPPU` healthy (≥200 R$) | Invisible shop or weak first-purchase hook | Audit `OfferShown → PromptOpened`; add Starter Pack HUD badge + contextual rooftop cards |
| `Daily CVR` ≥1.5%, `ARPPU` <130 R$ | Players buy Starter Pack only; no repeat sinks | Push `2× Offline Claim`, `Kite Storm`, `VIP`, Pass Gifting, and Saturday limited drops |
| `PromptOpened → Completed` <20% on a pass | Price exceeds player wallet / weak value framing | Check Regional Pricing is ON; test lower tier or bundle inside 400 R$ mobile pack |
| `Daily rewarded active spender %` <6% | Sessions <10 min OR poor D1 return (not top-3 game) | Strengthen 5–10 min Cloud Sea Pech hook + D1 offline pen claim; check region mix |
| `Spend days per user` flat while D7 rises | Pass-only store; veterans have nothing left to buy | Ship Week-1 `Server 2× Cash`, Gifting, Rotating Skins, and Month-1 Event Pass |
| Rewarded Video `Opt-in` <10% (after 2k MAU) | Buried in menu or weak reward | Surface rooftop-only at moment of need (`2× Offline Claim` / post-cut `Cut Shield`); show exact reward before click ([RV Optimization Playbook](https://create.roblox.com/docs/production/promotion/rewarded-video-optimization)) |

---

## 7. Live-Ops Revenue Calendar

### 7.1 The Weekly Cadence: Saturday "Wild Winds" Peak
- Roblox officially notes that platform traffic *"usually peaks on a Saturday and lowers during weekdays"* ([Discovery Docs, 2026-12-07](https://create.roblox.com/docs/discovery)).
- Top 2025–2026 hits (*Grow a Garden*, *Steal a Brainrot*) proved that a **predictable Saturday update + 30-minute live developer event** ("Admin Abuse" / "Wild Winds") manufactures recurring CCU and revenue spikes: players pre-queue 30–60 minutes early, social chat erupts, and impulse spending on multipliers, server storms, and limited cosmetics surges.
- **Sustainable 2-Person Weekly Rhythm (Zero Burnout):**
  - **Mon:** 30-min Analytics review + pick 1 funnel/balance tweak.
  - **Tue–Thu:** Build **small, modular update** (1 new kite skin texture + 1 new creature or weather mutation + 1 code + 1 system/layer every 2 weeks). Publish **Roblox Experience Event** page by Thursday so players hit **"Notify Me"** ([Discovery Docs](https://create.roblox.com/docs/discovery)).
  - **Fri:** QA + post 15-sec TikTok/Shorts teaser with **Share Link** (drives Audience Expansion!).
  - **Sat (10:00 AM EST / 3:00 PM UTC — hits US morning + EU afternoon + India evening + Brazil midday simultaneously!):** Ship update → run **30-min "Wild Winds" live event** (config-driven boosted weather + special visible sky event + limited Saturday skin available for 48 hours Sat–Sun).

### 7.2 12-Month Seasonal Revenue Calendar (2026–2027 Verified Dates)
| Window | Event & Exact Dates | Primary Region / Spend Driver | Revenue Play (Zero P2W, Genuine End Dates) |
|---|---|---|---|
| **Dec 20, 2026 – Jan 3, 2027** | **Winter / Christmas / New Year** *(Peak: Dec 25–27)* | **US/EU** (massive Robux gift-card influx!) | `Snowfall Sky` weather + `Frosty` mutation + **Winter Starlight Kite** (199 R$, leaves Jan 3) + Gift-a-Pass promo banner ("Spend your holiday Robux with friends!") |
| **Jan 10–18, 2027** | **Uttarayan / Makar Sankranti Festival** *(Makar Sankranti = **Thu Jan 14, 2027**; Vasi Uttarayan = **Fri Jan 15**; Weekend peak **Fri Jan 15 – Sun Jan 17**)* | **India + South Asian diaspora (US/UK/CA)** — our cultural signature moment! | Rooftop lanterns & fireworks skybox, **Uttarayan Royal Patang** limited skin (99 R$), **Night Lantern Kite Storm** reskin (99 R$), 2-week **Festival Event Pass** (Free + 199 R$ Premium track), Hindi/Gujarati creator Share-Link push |
| **Feb 8–14, 2027** | **Basant Panchami** *(**Thu Feb 11, 2027**)* + Valentine's Weekend | **South Asia + Global** | **Golden Mustard Basant Kite** (149 R$), `Sunlit` weather bonus, Valentine's **Duo Gifting** badge |
| **Mar 26 – Apr 11, 2027** | **Spring Break / Easter** | **US/EU** | Spring Blossom sky layer event + `2× Offline` weekend + limited pastel trail bundle (199 R$) |
| **Jul 1 – Aug 31, 2027** | **Brazil Pipa Season + Northern Summer** *(Winter dry-wind school break in Brazil + US summer)* | **Brazil** (massive volume) + **US/EU** | **Pipa Festival** event (fantasy Wind-Silk strings—*never* real cerol/manja!), Portuguese creator Share Links, Regional Pricing verified for BRL purchasing power |
| **Oct 18–31, 2027** | **Halloween Sky** | **US/EU** | Haunted Night skybox, Spooky `Phantom` mutation, limited **Ghost Kite** (199 R$) |
| **Nov 24–30, 2027** | **Thanksgiving / Black Friday** | **US/EU** | **Genuine 48-hour discount** on 2 selected passes or a true limited **Obsidian Kite Bundle** (never fake slashed prices!) |

---

## 8. Policy Guardrails (What Gets Games Moderated or De-Ranked)

1. **Paid Random Items (PRI) — Updated May 26, 2026 ([Creator Hub PRI Policy](https://create.roblox.com/docs/production/monetization/paid-random-items); [DevForum #4654622](https://devforum.roblox.com/t/clarifying-requirements-for-paid-random-items/4654622)):**
   - **Luck passes (`2× Luck`) count as Probability Modifier Items.** They ARE allowed for eligible users (including US & Canada) ONLY if you:
     1. Check `PolicyService:GetPolicyInfoForPlayerAsync(player).ArePaidRandomItemsRestricted` server-side on join and **hide + block purchase** for restricted users (**Australia, Belgium, Netherlands, UK, Brazil** — test with Studio's Player Emulator!).
     2. Display exact numeric probabilities summing to **100%** behind a button explicitly labeled **`"Info"`** or **`"Details"`** (never just `(i)`), updating **dynamically** when `2× Luck` is active.
     3. Answer the Content Maturity questionnaire accurately.
   - **`Kite Storm` MUST stay 100% deterministic** (spawns 5 fixed `1.5×` Storm Gold creatures with zero RNG roll on catch) so it stays outside PRI and works globally including Brazil/UK.
2. **No Rewards for Likes or Favorites (Banned under ToS):**
   - Never offer cash, skins, or boosts for liking/favoriting the game ([DevForum #2815306](https://devforum.roblox.com/t/is-giving-rewards-from-favoriting-the-game-allowed/2815306); [DevForum #2926286](https://devforum.roblox.com/t/is-rewarding-players-for-liking-favoriting-a-game-allowed/2926286)). **Group Join rewards** (`player:IsInGroup(groupId)`) ARE allowed and safe.
3. **Kids / Select Reward-Driven Media Feed Ban — Aug 25, 2026 ([DevForum #4829188](https://devforum.roblox.com/t/roblox-kids-and-select-new-restrictions-on-reward-driven-media-feeds/4829188)):**
   - Do **not** build auto-looping video/short feeds that grant in-game rewards. Official **Rewarded Video Ads** (`AdService`) are explicitly exempt in Roblox's FAQ.
4. **Rewarded Video Ads Rules ([Rewarded Video Docs, 2026-12-07](https://create.roblox.com/docs/production/promotion/rewarded-video-ads)):**
   - Requires 13+ ID-verified creator, approved Content Maturity questionnaire, and **≥2,000 monthly unique visitors**.
   - Rewards MUST be **Developer Products** (never Robux!).
   - **Safe-zone rule (verbatim):** *"Video ads shouldn't negatively impact the user's character during gameplay... only show ads in safe zones like the game lobby."* → Rooftop-only!
   - Call `AdService:GetAdAvailabilityNowAsync` **only right before showing an offer**, not on join (protects fill rate & EPM).
   - Enable **"Exclude your most likely purchasers from Rewarded Video Ads"** for any reward that also has a Robux purchase button (`2× Offline Claim`, `Cut Shield`).
5. **Discovery De-Ranking Traps ([Discovery Docs, 2026-12-07](https://create.roblox.com/docs/discovery)):**
   - Never put `"Free Robux!"` or giveaway promises in titles/thumbnails (`Leading with giveaways` triggers reduced exposure).
   - Never use clickbait thumbnails that don't match gameplay (`Mismatched metadata` + high `<60s` bounce kills RFY).
6. **Anti-Dark-Pattern Rules (Platform & Global FTC/EU/UK Enforcement):**
   - **NO fake resetting countdown timers** (Starter Pack 24h window and seasonal skin end dates must be 100% real and server-enforced).
   - **NO fake "was 500 R$, NOW 149 R$!" discounts** on items never actually sold at 500 R$.
   - **NO purchase prompts placed over gameplay action buttons** (no accidental-tap traps).
   - **NO pay-to-win / pay-to-escape PvP** (destroys D7 retention, tanks like ratio, and kills organic virality).

---

## 9. Critique of `GAMEPLAN.md` §8 & Final Proposed Store

### 9.1 Blunt Audit of v3 §8 (`GAMEPLAN.md` lines 180–205)
| §8 Item / Feature | Verdict | Why (Evidence) | Fix |
|---|---|---|---|
| `2× Cash` (99 → test 129–149) | **Mispriced (too low)** | Live API peers (*Snipe For Animals* 198k CCU, *Grow Wings!* 34k CCU) price `2× Cash` at **149 R$**. Launching at 99 R$ sacrifices ~33% gross margin on your #1 pass while below the 60k tx/30d Price Optimization gate. | Launch at **149 R$** (Regional Pricing auto-discounts to ~45–90 R$ in IN/BR/ID). |
| `VIP` (249 R$: tag, gold string, +10% cash, 24h cap) | **Weak value / bad math** | `+10% cash` for 249 R$ looks terrible next to `+100% cash` (`2× Cash`) for 149 R$. Players won't buy it. | Upgrade to **299 R$**: `[VIP]` tag + Gold String + **+25% Cash (stackable)** + **24h Offline Cap** + **+2 Pen Slots**. |
| `Mega Kite Bundle` (Pass, 399–499 R$) | **Undefined & poor wallet fit** | No contents specified; 499 R$ breaks the **$4.99 / 400 R$ mobile pack** barrier! Also, selling a Pass bundle to someone who already bought `2× Cash` creates double-buy frustration. | Replace at launch with **`Pro Sky Bundle` (349 R$)** = `2× Cash` + `Auto-Reel` + `+50% Carry` (427 R$ standalone, fits inside ONE 400 R$ mobile pack; auto-hide if player already owns any included pass). Add `799 R$ Sky Emperor Pack` in Month 1. |
| `2× String Growth` (149 R$) | **Redundant framing** | "String costs −50%" feels conceptually identical to `2× Cash`, causing buyer confusion ("do they stack?"). | Keep stacking clearly AND add **+20% Reel Speed** (`2× String Growth: Half-Price String + Faster Reel`, explicitly labeled *"Stacks with 2× Cash!"*). |
| `Starter Pack` (49 R$, fixed `$1,000`) | **Cash scales poorly** | Fixed `$1,000` is tiny by minute 6 (Cloud Sea Lv 6→7 costs `$2,200`). | Make cash **`max($1,500, 20 min Pen $/s)`** so it stays irresistible for the full 24h window. |
| `Cash packs` (25–999 R$) | **Underspecified** | Fixed cash packs break in incrementals; needs exact 4-tier decoy/anchor ladder. | Define 4 dynamic packs: **29 / 79 / 199 (Popular) / 449 (Best Value)** scaling to `15m / 1h / 4h / 12h` of Pen $/s. |
| **Missing: `2× Offline Claim` (19 R$)** | **Missing #1 repeat-day trigger** | Without a cheap D1+ return spend button, `Spend days per user` underperforms. | Add **`2× Offline Claim` (19 R$)** on the "Welcome Back!" rooftop modal (plus Rewarded Video option for non-spenders at ≥2k MAU). |
| `Kite skins / trails` + `Gifting` in launch table | **Scope bloat for Day 5** | Building 5+ cosmetic SKUs + multi-ID gifting + anti-arbitrage `GetUsersPriceLevelsAsync` in a 7-day sprint risks bugs on core `ProcessReceipt`. | Keep **Golden Patang** inside Starter Pack for launch; ship **Pass Gifting (with `GetUsersPriceLevelsAsync`) + Rotating Skins + `Server 2× Cash` (149 R$)** in **Week 1**. |
| `Private Server` (100/mo) | **Minor tweak + missed upside** | 99 R$ is cleaner charm pricing; §8 misses **Roblox Plus paid private server payouts** (up to 100 R$/mo per Plus user playing ≥60 min!). | Price at **99 R$/mo** (paid, never free) to collect both direct rentals AND Roblox Plus server-time payouts. |

### 9.2 Final Proposed Launch Store (Day 7 Soft Launch)
Strictly **≤8 Passes** (7 core + 1 optional PRI-gated) and **≤8 Developer Products**, every single one dynamically priced via `MarketplaceService` with Managed Regional Pricing ON:

#### Passes (7 Core + 1 Optional = ≤8)
| # | Pass Name | Base R$ | Benefit | Exact Offer Moment |
|---|---|---:|---|---|
| 1 | **`+4 Pen Slots`** | **79** | +4 rooftop pen slots permanently | Contextual rooftop card on first Gold+ / above-median pen overflow |
| 2 | **`+50% Carry`** | **129** | +50% kite carry cap (rounded up; 4→6 at start, 12→18 max) | Rooftop nudge after hitting carry cap 3× in Cloud Sea+ |
| 3 | **`2× Cash`** | **149** | 2× all passive pen, reel bonus & overflow cash | Upgrade panel footer after Breeze unlock (Lv 3); Shop hero |
| 4 | **`Auto-Reel`** | **149** | Auto-reels cleanly on carry cap (never auto-reels mid-Pech) | Subtle icon badge beside pulsing REEL button after 10 manual reels |
| 5 | **`2× String Growth`** | **149** | −50% String upgrade costs + +20% Reel Speed (*stacks with 2× Cash!*) | Upgrade panel nudge on Cloud Sea / Storm Front String wall |
| 6 | **`VIP`** | **299** | `[VIP]` tag, Gold String, +25% Cash (stackable), **24h Offline Cap**, +2 Pen Slots | D1+ "8h Offline Cap Reached!" return card & Shop anchor |
| 7 | **`Pro Sky Bundle`** | **349** | `2× Cash` + `Auto-Reel` + `+50% Carry` (**427 R$ value — Save 18%**, fits 400 R$ mobile pack) | Shop top "BEST VALUE" card (hidden if player owns any of the 3 passes) |
| 8* | **`2× Luck`** *(Decision #2)* | **149** | 2× Rare & Mutation roll weights (**hidden + blocked if `ArePaidRandomItemsRestricted`**; live 100%-sum odds in Bestiary `Info`) | Bestiary `Info` odds panel & Shop *(defer to Week 2 if Day-5 sprint is tight)* |

#### Developer Products (8 Total = ≤8)
| # | Product Name | Base R$ | Benefit | Exact Offer Moment |
|---|---|---:|---|---|
| 1 | **`2× Offline Claim`** | **19** | Doubles current pending offline pen payout on claim | D1+ "Welcome Back!" rooftop card *(RV ad alt for non-spenders at ≥2k MAU)* |
| 2 | **`Cut Shield (10m)`** | **29** | 10 min PvP crossing immunity in Cloud Sea+ | Rooftop-only card right after being cut *(never mid-air; RV ad alt at ≥2k MAU)* |
| 3 | **`Starter Pack`** | **49** | **1× per account, true 24h window:** Golden Patang skin + 2 Pen Slots + `max($1,500, 20m $/s)` + 15m Cut Shield | Non-blocking pulsing HUD badge unlocked at Breeze (Lv 3, ~3 min) |
| 4 | **`Cash Pack S`** | **29** | `max($1,500, 15 min Pen $/s)` instant cash | Shop + subtle "Short $X?" shortcut on Upgrade panel |
| 5 | **`Cash Pack M`** *(Decoy)* | **79** | `max($6,000, 1 hr Pen $/s)` instant cash | Shop |
| 6 | **`Cash Pack L`** *(Popular)* | **199** | `max($25,000, 4 hr Pen $/s)` instant cash | Shop ("MOST POPULAR" badge) |
| 7 | **`Cash Pack XL`** *(Anchor)* | **449** | `max($90,000, 12 hr Pen $/s)` instant cash | Shop ("BEST VALUE" whale anchor) |
| 8 | **`Kite Storm`** | **99** | Spawns **5 fixed 1.5× Storm Gold** sky creatures server-wide + buyer banner (100% deterministic, zero PRI) | Shop + rooftop banner after Tailwind mini-event & Saturday peaks |

- **Paid Private Server:** **99 R$/month** (unlocks direct rentals + Roblox Plus ≥60-min server-time payouts).

### 9.3 Week-1 & Month-1 Store Expansion Roadmap
- **Week-1 Additions (once D1 ≥20% & bounce ≤25% confirmed):**
  1. **Pass Gifting:** Matching Gift Dev Products for core passes (`+4 Pen`, `+50% Carry`, `2× Cash`, `Auto-Reel`, `2× String`, `VIP`), **strictly gated by `GetUsersPriceLevelsAsync`** (`senderPriceLevel >= recipientPriceLevel`).
  2. **`Server 2× Cash (15 min)` (149 R$):** Second social whale sink with server-wide buyer attribution (zero PRI).
  3. **Rotating Cosmetic Shop (3–4 slots, 49 / 99 / 199 / 399 R$):** Kite textures + string trails (one mesh × texture pipeline, zero stats).
  4. **Rewarded Video Ads (once ≥2,000 MAU):** `2× Offline Claim` + `10m Cut Shield` (with `"Exclude likely spenders"` **ON**) + rooftop `"Watch Ad for 5m 2× Cash"` billboard (`"Exclude likely spenders"` **OFF** since unique reward).
- **Month-1 Additions (once D7 ≥5% & scaling toward 10k CCU):**
  1. **2-Week Deterministic Seasonal Event Pass (Free + 199 R$ Premium Track):** Timed for **Uttarayan (Jan 10–18, 2027)** and **Basant (Feb 8–14, 2027)**—100% deterministic milestones, zero RNG/PRI.
  2. **`Sky Club` Robux Subscription (199 R$/mo):** Auto-regionalized recurring pass (daily free Cut Shield, +15% Cash, monthly exclusive kite skin).
  3. **`Sky Emperor Pack` (799 R$):** Whale bundle fitting one **$9.99 / 800 R$** mobile pack (VIP + exclusive Aurora Patang + Rainbow Trail + 3× Kite Storm tokens).
  4. **Wearable UGC Avatar Kite Backpacks:** Sell in-game via `PromptPurchase` (30% creator share + 10% in-game commission = 40% total) so players advertise our game across all of Roblox.
  5. **Automated Managed Pricing → Price Optimization:** Automatically activates once passing **60,000 transactions/30 days** (~2.5k avg CCU), re-optimizing every 90 days.

---

## 10. Source Index (Canonical URLs & Dates)

- **Creator Rewards (rules, Active Spender, 5 R$ daily, 35% Audience Expansion, 60-day hold):** [create.roblox.com/docs/creator-rewards](https://create.roblox.com/docs/creator-rewards) (updated `2026-12-07`)
- **Managed Pricing (unified opt-in, defaults):** [create.roblox.com/docs/production/monetization/managed-pricing](https://create.roblox.com/docs/production/monetization/managed-pricing) (updated `2026-12-07`)
- **Price Optimization (60k tx/30d threshold, ~3-week test, 4-week review, Dynamic Price Check):** [create.roblox.com/docs/production/monetization/price-optimization](https://create.roblox.com/docs/production/monetization/price-optimization) (updated `2026-12-07`)
- **Regional Pricing (30%–100% bounds, `GetUsersPriceLevelsAsync` anti-arbitrage):** [create.roblox.com/docs/production/monetization/regional-pricing](https://create.roblox.com/docs/production/monetization/regional-pricing) (updated `2026-12-07`)
- **Monetize Overview (70% creator share, Q3 2026 138M DAU / 2.7h/day, FY25 top-1k $1.3M avg, *Hide or Die* $45k/mo):** [create.roblox.com/docs/monetize](https://create.roblox.com/docs/monetize) (updated `2026-12-07`)
- **Developer Exchange (DevEx $0.0038 standard, $0.0054 US 18+, 30k R$ min):** [create.roblox.com/docs/production/monetization/developer-exchange](https://create.roblox.com/docs/production/monetization/developer-exchange) (updated `2026-12-07`)
- **Roblox Plus (subsidized 10–20% discounts, up to 100 R$/mo paid private server time, up to 750 R$ signup bounty):** [create.roblox.com/docs/production/monetization/roblox-plus](https://create.roblox.com/docs/production/monetization/roblox-plus) (updated `2026-12-07`)
- **Rewarded Video Ads, Playbook & Optimization Playbook (2k MAU, Feb 2026 RBX4 survey 81%/48%/22%, "Exclude likely spenders", 10–20%+ opt-in / 2–4+ freq / 0.5+ imp/DAU):** [rewarded-video-ads](https://create.roblox.com/docs/production/promotion/rewarded-video-ads) · [rewarded-video-playbook](https://create.roblox.com/docs/production/promotion/rewarded-video-playbook) · [rewarded-video-optimization](https://create.roblox.com/docs/production/promotion/rewarded-video-optimization) (updated `2026-12-07`)
- **Discovery / RFY Signals (`First play bounce rate`, `Spend days per user`, `Robux spent per user`, Saturday peak, quality exposure):** [create.roblox.com/docs/discovery](https://create.roblox.com/docs/discovery) (updated `2026-12-07`) · [DevForum #4684575](https://devforum.roblox.com/t/recommended-for-you-algorithm-improvements-that-better-value-long-term-retention/4684575) (`2026-06-15`)
- **Analytics, Monetization Metrics, Benchmarks (100+ DAU, 50th–90th percentile) & `GetPlayerSegmentsAsync`:** [analytics](https://create.roblox.com/docs/production/analytics) · [analytics/monetization](https://create.roblox.com/docs/production/analytics/monetization) · [analytics-dashboard](https://create.roblox.com/docs/production/analytics/analytics-dashboard) (updated `2026-12-07`)
- **Experiments & `ConfigService` (14–60d, MDE, Early Harm 5-min alerts, SRM, Rewarded Video metric set):** [create.roblox.com/docs/production/experiments](https://create.roblox.com/docs/production/experiments) (updated `2026-12-07`)
- **Policy Guardrails — PRI (May 26, 2026), Kids/Select Media Feeds (Aug 25, 2026), Like Rewards Ban:** [paid-random-items](https://create.roblox.com/docs/production/monetization/paid-random-items) · [DevForum #4654622](https://devforum.roblox.com/t/clarifying-requirements-for-paid-random-items/4654622) · [DevForum #4829188](https://devforum.roblox.com/t/roblox-kids-and-select-new-restrictions-on-reward-driven-media-feeds/4829188) · [DevForum #2815306](https://devforum.roblox.com/t/is-giving-rewards-from-favoriting-the-game-allowed/2815306)
- **Roblox Q3 2026 Financial Results (Oct 29, 2026):** [ir.roblox.com](https://ir.roblox.com)
- **Behavioral Economics & F2P Benchmarks:** Huber, Payne & Puto (1982), *Journal of Consumer Research* (Decoy Effect); Swrve Mobile Monetization Report via [Game Developer](https://www.gamedeveloper.com/business/swrve-report-64-of-mobile-game-revenue-comes-from-0-19-of-players); [GameAnalytics](https://www.gameanalytics.com); live Roblox peer pass pricing audited in `docs/plan/research/R2-neon.md` (`2026-12-09`).
