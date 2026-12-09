# Monetization

<callout icon="💰" color="green_bg">
Creator Rewards alone caps near **0.4–0.7 net Earned R$/DAU/day** `[est]`. Stacking direct sales, contextual rooftop offers, repeat consumables, and ads on the same player base lifts total earnings to **2.5–5.0 net Earned R$/DAU/day** (~4×–7× more) **without** reducing Creator Rewards—and boosts Recommended-For-You (RFY) distribution via `Spend days per user` and `Robux spent per user`.
</callout>

For the full launch store SKU table, prices, contents, and exact offer moments, see [[Game Plan]].
**Tags:** Official Roblox rules are unmarked (verified Dec 2026) · `[est]` = projection/benchmark · `[verify API]` = API name not yet checked against Roblox docs; confirm before coding.

---

## 1. The 5 revenue streams (how money actually stacks)
Old Engagement-Based Payouts and Creator Affiliate ended July 2025. Every Robux you cash out via DevEx is **Earned Robux** (`$0.0038 / R$` standard; `$0.0054 / R$` for US 18+ age-verified purchases; 30,000 R$ minimum).

1. **Direct In-Game Sales (70% creator share):** Passes, Developer Products, Robux Subscriptions, and Paid Private Servers (`0.70 × DAU × Daily CVR × Daily Gross ARPPU`). Biggest revenue lever by far.
2. **Creator Rewards — Daily Engagement (5 R$/day, no 30% cut):** Pays **5 Earned R$** per **Active Spender** (spent ≥$9.99 on Robux, Premium, or UGC subscriptions anywhere on Roblox in the past 60 days, and not new/reactivated in the past 60 days) who plays **≥10 cumulative minutes** in one of their **first 3 qualifying experiences** that day.
   - *Key nuance:* "First 3" is ranked by **visit order** among games where the user reaches ≥10 cumulative minutes that day. Being a morning/first-login habit (Rooftop Vault + 7-day streak) secures Slot #1–#3.
   - *Zero cannibalization:* Direct sales do not reduce the 5 R$ payout—buyers play longer, and RFY spend signals bring in *more* Active Spenders.
3. **Creator Rewards — Audience Expansion (35% of first $100 over 60 days):** Pays 35% on qualifying purchases anywhere on Roblox by New Users or 60-day-Lapsed Reactivated Users who play ≥10 min day-1 (experience must keep ≥100 avg DAU for 60 days; ID-verified creator; 60-day holding period). Three attribution paths: **Share Link**, **direct link**, or **searching our exact experience name**.
4. **Rewarded Video Ads (post-launch, ≥2,000 MAU):** Non-spender monetization via `AdService`. Requires 13+ ID-verified creator + approved Content Maturity. Rewards must be Developer Products (never Robux), rooftop-only safe zone, call `GetAdAvailabilityNowAsync` right before showing the offer. Turn **"Exclude likely spenders" ON** for any reward also sold for Robux (`2× Offline Claim`, `Cut Shield`).
5. **Roblox Plus Incentives:** Roblox covers subscribers' 10% (first 2 months) / 20% (after) store discount with zero margin loss to us. Plus subscribers get our **99 R$/mo Paid Private Server** free, and Roblox pays us **70% of the server price capped at 100 R$/mo** per Plus subscriber who logs ≥60 cumulative minutes over the 30 days before renewal (must be in their top 5 paid private servers).

### What this looks like by scale `[est]`
Modeled conservatively at `$0.0038 / Earned R$` DevEx (`DAU = Avg CCU × 1440 / avg daily playtime min`; note: daily playtime across return sessions is ~20–24 min/DAU while single-session target is ≥15 min):

| Metric | 1k CCU (CR-only baseline) | 1k CCU (Soft launch + store) | 10k CCU (Growth + live-ops) | 50k CCU (Hit scale + Price Opt) |
|---|---:|---:|---:|---:|
| Implied DAU (20–24 min/day) | 72,000 | 72,000 | 654,545 | 3,000,000 |
| Daily Payer CVR / Gross ARPPU | 0.15% / 100 R$ | **1.20% / 200 R$** | **1.60% / 250 R$** | **1.80% / 300 R$** |
| Net Sales ARPDAU (×0.70) | 0.11 R$ | 1.68 R$ | 2.80 R$ | 3.78 R$ |
| Creator Rewards (Daily + AE) | 0.42 R$ | 0.60 R$ | 0.70 R$ | 0.80 R$ |
| Rewarded Video + Roblox Plus | 0.00 R$ | 0.30 R$ | 0.43 R$ | 0.50 R$ |
| **Total Net Earned ARPDAU** | **0.53 R$** | **2.58 R$** | **3.93 R$** | **5.08 R$** |
| **Est. Monthly DevEx (USD)** | **~$4.3k** | **~$21k** *(band: $15–35k)* | **~$293k** | **~$1.74M** |
| Creator Rewards % of total | 80% | 23% | 18% | 16% |
| Est. 30-day transactions | ~3.7k | ~30k *(below Price Opt)* | ~361k *(Price Opt ON)* | ~1.86M *(Price Opt ON)* |

- **Top lever by stage:** `0 → 1k CCU`: Retention + first-purchase CVR (Starter Pack + core passes). `1k → 10k CCU`: Repeat `Spend days` (consumables, gifting, Share Links, RV) to cross ~60k tx/30d. `10k → 50k+ CCU`: Whale sinks, automated Price Optimization, Saturday events.

---

## 2. The 10 rules
1. **Sell speed, capacity, convenience, social hype, and style — never duel power or duel escape.** Zero paid items affect Pech duels.
2. **Zero blocking popups in Session 1, zero offers before ~3:00.** `<60 s` and `61–180 s` first-play bounce rates heavily penalize RFY.
3. **Cap contextual frequency and keep checkout safe:** Max **1 contextual card per 4 min** (**15-min cooldown** after dismiss; suppress for session after 2 dismissals). **Rooftop-only** contextual cards and checkout (opening Shop mid-air auto-shields kite during checkout). Hide shop rail completely during Pech.
4. **Break the ice at ~3:00 with the 49 R$ Starter Pack** (true server-enforced 24 h window from `firstJoinTime`). Moving a player from 0 R$ to their first purchase unlocks repeat spend.
5. **Price to mobile wallet breakpoints + charm pricing:** `400 R$` = $4.99 mobile (500 web); `800 R$` = $9.99 mobile (1,000 web). End prices in `9` (`19, 29, 49, 79, 99, 129, 149, 199, 299, 349, 449, 799`). `Pro Sky Bundle (349)` + `Starter Pack (49)` = 398 R$ (fits one 400 R$ pack).
6. **Fetch every displayed price dynamically via `MarketplaceService:GetProductInfoAsync`.** Hard-coded prices break Regional Pricing and disqualify Price Optimization. Verify with Creator Hub's Dynamic Price Check.
7. **Keep Managed Regional Pricing ON** (auto-discounts 30%–100% of base price; never above base). For Week-1 Pass Gifting, call `MarketplaceService:GetUsersPriceLevelsAsync` `[verify API]` per session (do not cache across sessions) and require `senderPriceLevel >= recipientPriceLevel` to block regional arbitrage.
8. **Design for ≥10-min sessions and top-3 daily habit** (Cloud Sea PvP at 6–7 min, revenge loop 7–12 min, capped Rooftop Vault + 7-day streak at login) to win Creator Rewards *and* repeat `Spend days`.
9. **Turn on Rewarded Video at ≥2,000 MAU** with **"Exclude likely spenders" ON** for `2× Offline Claim` and `Cut Shield` (rooftop-only; optional unique rooftop `5m 2× Cash` ad can keep exclusion OFF).
10. **Stay 100% policy-clean:** Group Join rewards only (`IsInGroup`, never likes/favorites) · `Kite Storm` 100% deterministic (5 fixed 1.5× Storm Gold, zero RNG) · no fake timers or fake slashed prices · no reward-driven media feeds · no "Free Robux" / clickbait metadata · follow Paid Luck compliance rules below.

---

## 3. Offer timeline & pricing psychology
**Pricing tactics:**
- **Anchoring:** Put `VIP (299)` (and First Saturday's `Pro Sky Bundle 349`) top-left of Shop so `149 R$` passes and `49 R$` Starter Pack look low-risk.
- **Decoy pricing (First Saturday dynamic Cash Packs):** `S` 29 R$ (`max($1,500, 15m $/s)`) · `M` 79 R$ (`max($6,000, 1h $/s)`, decoy) · `L` 199 R$ (`max($25,000, 4h $/s)`, "MOST POPULAR") · `XL` 449 R$ (`max($90,000, 12h $/s)`, "BEST VALUE"). Only one badge per row.
- **Segment-aware Shop (`AnalyticsService:GetPlayerSegmentsAsync` `[verify API]`):** Show non-payers `Starter Pack`, `Cut Shield`, `+4 Pen Slots`, `2× Cash` first; show payers `VIP`, `Kite Storm`, and (Week 1+) `Pro Sky Bundle`, `Cash Pack L/XL`, and Gifting first.

**Offer timeline (aligned to launch vs. First Saturday scope):**
- **0:00–3:00:** Zero offers.
- **~3:00 (Breeze Lv 3):** `Starter Pack` (49 R$) pulses softly on left HUD rail (below SHOP; away from thumb zones).
- **~5:00–7:00:** First Gold+/above-median pen overflow → `+4 Pen Slots` (79 R$) rooftop card; Upgrade panel footer shows `2× Cash` (149 R$).
- **~8:00–12:00 (post-cut, on rooftop):** `Cut Shield 10m` (29 R$) one-tap card.
- **~12:00–15:00:** 10th manual reel → `Auto-Reel` (149 R$) badge beside REEL; hitting carry cap 3× in Cloud Sea+ → `+50% Carry` (129 R$) rooftop nudge; Tailwind ends → `Kite Storm` (99 R$) rooftop toast; Cloud Sea/Storm Front wall → `2× String Growth` (149 R$).
- **Day 1+ return:** Rooftop Vault claim card (10% base pen $/s, capped at 1.5× next String cost / 3× VIP, cap applied first) → `2× Offline Claim` (19 R$) + `VIP` (299 R$) when vault hits cap.
- **First Saturday / Week 1:** Add `2× Luck` (149 R$, gated Dev Product), `Pro Sky Bundle` (349 R$, hidden if owning any piece), dynamic `Cash Packs` (29/79/199/449), `Server 2× Cash` (149 R$), Pass Gifting, rotating skins (49–399), and Rewarded Video (at ≥2k MAU).
- **Month 1:** `Mega Bundle` (799 R$) + seasonal skins (agreed). *Candidates, not yet agreed:* deterministic Event Pass (Free + 199 R$ Premium), `Sky Club` subscription (199 R$/mo), wearable UGC kite backpacks.

---

## 4. Paid `2× Luck` & policy guardrails
`2× Luck` (149 R$, agreed for **first Saturday** alongside Aurora) is a Probability Modifier under Roblox's Paid Random Items (PRI) policy:
- **In-game-only one-time Developer Product** (stored in `ProfileStore` as `hasLuckBoost`), **never a Gamepass** (public Store tab cannot run `PolicyService`).
- Check `PolicyService:GetPolicyInfoForPlayerAsync(player).ArePaidRandomItemsRestricted` on join (cached) **and** inside `ProcessReceipt` to hide and block purchase for restricted users. Block restricted gift recipients too. Never hard-code country lists.
- Display exact live numeric probabilities summing to **100%** behind a button explicitly labeled `"Info"` or `"Details"` (updates dynamically when `2× Luck` is active).
- Answer Content Maturity accurately and verify restricted/unrestricted flows in Studio's **Player Emulator** before shipping.

---

## 5. Weekly dashboards, targets & price testing
**Server telemetry (Day 5, via `AnalyticsService`):**
1. **Onboarding Funnel (`LogOnboardingFunnelStepEvent`):** `Spawned → FirstCatch → FirstReel → FirstStringUpgrade → UnlockedBreeze → UnlockedCloudSea → FirstPechTutorialWin → FirstPurchase`.
2. **Purchase Funnel (`LogFunnelStepEvent`, `"ShopPurchase"`):** `OfferShown` (`itemSKU` + `surface`) → `PromptOpened` → `PurchaseCompleted`. (`<3%` Shown→Opened = weak placement/copy; `<25%` Opened→Completed = price/wallet mismatch.)
3. **Economy (`LogEconomyEvent`):** Log every cash source and sink with ending balance.
4. **Custom (`LogCustomEvent`):** `StarterPackExpiredWithoutBuy`, `PechDuelResult`, `RewardedVideoPrompted/Completed`.

**30-min Monday ritual (Creator Hub):** Pin `Monetization → Overview`, `Creator Rewards`, `Acquisition → Home Recommendations`, `Retention`, `Funnels`, `Economy`, `Benchmarks` (unlocks at 100+ DAU), and `Ads`. Review in order: (1) Bounce ≤25% & D1 ≥20% (rollback UI if bounce spiked) · (2) `Daily rewarded active spender %` (target ≥10% `[est]`) & Share Links · (3) Daily CVR (1.2–1.8% `[est]`), ARPPU, ARPDAU (2.5–5 R$ `[est]`), CR share (15–25% `[est]`), cut/rework SKUs <2% revenue · (4) Purchase funnel bottleneck · (5) Cash hoarding vs. walls by String level.

| Signal | Likely cause | Action |
|---|---|---|
| `<60 s` bounce >25% | Intrusive offer or slow load | Delay offers past Breeze; confirm zero Session-1 modals |
| Daily CVR <0.8%, ARPPU ≥200 R$ | Invisible shop / weak icebreaker | Audit `OfferShown → PromptOpened`; strengthen Starter Pack & rooftop cards |
| Daily CVR ≥1.5%, ARPPU <130 R$ | Starter Pack only; weak repeaters | Surface `2× Offline Claim`, `Kite Storm`, `VIP`, Gifting, Saturday drops |
| `PromptOpened → Completed` <20% | Price > wallet or Regional Pricing off | Verify Regional Pricing ON; fit bundles inside 400 R$ pack |
| Rewarded Active Spender % <6% | Sessions <10 min or weak D1 habit | Tighten 6–10 min Cloud Sea Pech hook + D1 vault claim |
| `Spend days` flat while D7 rises | Pass-only ceiling | Ship `Server 2× Cash`, Gifting, rotating skins, Event Pass |
| RV opt-in <10% (≥2k MAU) | Buried placement or unclear reward | Rooftop-only at moment of need; state exact reward up front |

**Price testing & live-ops cadence:**
- **<100 CCU (<7k DAU):** Do not A/B test small price tweaks (insufficient sample; +25% lift at 1.2% CVR needs ~44k users). Test big UX/onboarding swings via funnel diagnostics.
- **100–2,000 CCU:** One 14-day 50/50 `ConfigService` Experiment at a time (`GetValue()` called only when reaching the tested surface; watch 5-min Early Harm alerts and SRM; never peek and stop early).
- **≥2,500 CCU (~60k transactions/30d guidance):** Enable automated **Managed Pricing → Price Optimization** (~3-week test, 4-week 98/2 review, re-tests every ~90 days); keep `ConfigService` for UX/offer tests.
- **Weekly peak:** Ship modular update + 30-min **"Wild Winds"** live event every **Saturday 10:00 AM EST / 3:00 PM UTC** (publish Roblox Experience Event page by Thursday for "Notify Me"; post Friday teaser with Share Link).
- **Seasonal peaks (2026–2027):** Winter/New Year (Dec 20–Jan 3) · Uttarayan (Jan 10–18, peak Fri 15/Sat 16) · Basant (around Feb 11) · Spring (Mar 26–Apr 11) · Brazil Pipa (Jul–Aug) · Halloween (Oct 18–31) · Black Friday (Nov 24–30).
