# 💰 Monetization Plan (Human Edition)

> **The big takeaway (especially for Kaif):** Creator Rewards alone caps around **0.4–0.7 Robux per DAU/day**. Layering a smart store, rooftop contextual offers, cheap daily repeaters, and rewarded ads on top of the **exact same players** lifts earnings to **2.5–5.0 Robux per DAU/day (4×–7× more money)**—with **zero cannibalization** of Creator Rewards! In fact, buyers play longer and trigger Roblox's `Spend days` algorithm boost, bringing in *more* Active Spenders.

---

## Our 5 Revenue Streams (How Money Stacks)

1. **Direct In-Game Sales (70% creator share):** Game Passes, Developer Products, and Paid Private Servers. By far the #1 earner.
2. **Creator Rewards — Daily Engagement (5 R$/day, no 30% cut):** Pays 5 Earned R$ per Active Spender (spent ≥$9.99 on Roblox in the last 60 days) who plays **≥10 minutes** in one of their **first 3 games** that day. Our Rooftop Vault + 7-day streak makes us a morning check-in habit so we land in their top 3!
3. **Creator Rewards — Audience Expansion (35% of first $100 over 60 days):** Pays 35% on purchases anywhere on Roblox by new or 60-day-lapsed players who find us via a **Share Link**, direct link, or **searching our exact game name** and play ≥10 min. (That's why picking a unique, collision-free name directly prints money!)
4. **Rewarded Video Ads (after 2,000 MAU):** Monetizes F2P players on the rooftop (`2× Offline Claim`, `Cut Shield`). Always turn **"Exclude likely spenders" ON** so ads never steal Robux sales.
5. **Roblox Plus Incentives:** Roblox covers Plus subscribers' 10%/20% store discounts out of their own pocket (zero loss to us), and pays us up to **100 R$/mo** per Plus subscriber who plays ≥60 min in our **99 R$/mo Paid Private Server** (if we're in their top 5 paid servers).

**Rough monthly ballpark (at `$0.0038 / R$` DevEx):**
- **1,000 avg CCU** (~72k DAU): Creator Rewards alone ≈ `~$4.3k/mo` → **With our store stack ≈ `~$15k–$35k/mo`** (~$21k midpoint).
- **10,000 avg CCU:** ≈ `~$290k/mo` · **50,000 avg CCU:** ≈ `~$1.7M/mo`. *(Estimates to validate with real Creator Hub dashboards.)*

---

## Our 10 Store Rules

1. **Zero pay-to-win in PvP:** Sell speed, capacity, convenience, hype, and style—never duel power or duel escape.
2. **Zero offers before ~3:00 and zero blocking popups in Session 1:** Early popups spike 0–3 min bounce rate and tank Roblox recommendations.
3. **Keep offers polite & safe:** Max **1 contextual card every 4 min** (15-min cooldown if dismissed; quiet for the session after 2 dismissals). Rooftop-only offers and checkout (opening Shop mid-air auto-shields your kite so you never return from checkout to a cut string!). Hide the shop rail during Pech duels.
4. **Break the ice at ~3:00 with the 49 R$ Starter Pack:** Getting a player to make their very first purchase is the hardest jump; once they buy once, repeat spend takes off. True server-enforced 24h window from first join.
5. **Price to mobile wallet packs + end in `9`:** Kids buy **400 R$ ($4.99)** or **800 R$ ($9.99)** packs (`Starter Pack 49` + `Pro Sky Bundle 349` = `398 R$`, fits inside one $4.99 pack!).
6. **Never hardcode Robux prices in UI:** Always fetch live prices on the **Client** via `MarketplaceService:GetProductInfoAsync` so Managed Regional Pricing works and displays match checkout.
7. **Keep Managed Regional Pricing ON:** Auto-discounts 30%–100% for India, Brazil, and Indonesia (never above base price). For Week-1 gifting, check `GetUsersPriceLevelsAsync` so cheap regions can't gift-arbitrage to US players.
8. **Design for ≥10-min sessions & daily check-ins:** Cloud Sea Pech hits at 6–7 min, revenge runs 7–12 min, and the capped Rooftop Vault + 7-day streak pulls them back first thing tomorrow.
9. **Turn on Rewarded Video at 2,000 MAU:** Rooftop-only, `"Exclude likely spenders"` ON.
10. **Stay 100% policy-clean:** Group Join rewards only (never likes/favorites) · `Kite Storm` 100% deterministic (zero RNG) · no fake timers or fake crossed-out prices · no reward-for-watching-feeds.

---

## The Launch Store (6 Passes + 4 Products + Private Server)

**Permanent Passes:**
- **`+4 Pen Slots` (79 R$)** — Rooftop card on your first Gold+ or above-median pen overflow.
- **`+50% Carry` (129 R$)** — Rooftop nudge after hitting carry cap 3× in Cloud Sea+.
- **`2× Cash` (149 R$)** — Upgrade panel footer after Breeze; Shop hero.
- **`Auto-Reel` (149 R$)** — Small badge next to REEL after 10 manual reels.
- **`2× String Growth` (149 R$)** — Half-price String upgrades + 20% faster Reel; offered at the Cloud Sea / Storm Front wall.
- **`VIP` (299 R$)** — `[VIP]` tag, Gold String, +25% cash, 24h vault + 3× vault cap, +2 pen slots; offered on Day 1+ return when the vault is full.

**Repeatable Developer Products:**
- **`Starter Pack` (49 R$, 1× per account, true 24h window)** — Golden Patang skin + 2 pen slots + `max($1,500, 20 min pen $/s)` cash + 15-min Cut Shield. Pulses softly on the left HUD rail right after Breeze (~3:00).
- **`2× Offline Claim` (19 R$)** — Right on the Day 1+ Rooftop Vault claim card (our #1 daily repeat-spend button!).
- **`Cut Shield 10 min` (29 R$)** — Rooftop only, right after being cut.
- **`Kite Storm` (99 R$)** — Spawns **5 fixed 1.5× Storm Gold creatures** sky-wide (100% deterministic, zero RNG) + server-wide buyer banner. Offered in Shop + rooftop toast after Tailwind ends.

**Paid Private Server (`99 R$/mo`):** Lock this price before launch (changing it later cancels all active subs!).

**First Saturday / Week 1 Additions:**
- **`2× Luck` (149 R$ — already agreed for First Saturday alongside Aurora!):** Must be an **in-game-only one-time Developer Product** (NEVER a Gamepass, because the web Store tab bypasses `PolicyService`!). Hide & block for restricted regions (`ArePaidRandomItemsRestricted`), and show live 100%-sum odds behind a button literally labeled `"Info"`.
- **`Pro Sky Bundle` (349 R$)** (`2× Cash` + `Auto-Reel` + `+50% Carry`; hidden if you already own any piece) · dynamic **Cash Packs** (`29 / 79 / 199 Popular / 449 Best Value`) · **Pass Gifting** · rotating **Kite Skins** (49–399 R$) · **`Server 2× Cash` (149 R$)** · **Rewarded Video** at 2k MAU.

---

## Weekly Monday Check-In & Live-Ops Rhythm

**Every Monday (30 min in Creator Hub):**
1. **Bounce & D1 gate:** First-play bounce ≤25% and D1 ≥20%? If a store UI change spiked bounce, roll it back immediately.
2. **Creator Rewards:** Check `Daily rewarded active spender %` (aim ≥10%) and Share Link signups.
3. **Store scorecard:** Aim for **1.2%–1.8% daily payer conversion**, **2.5–5 R$ ARPDAU**, and **Creator Rewards = 15%–25% of revenue** (if it's 80%, the store needs work). Cut/rework any SKU under 2% of revenue.
4. **Purchase funnel:** `<3%` Offer Shown → Prompt Opened = weak placement/copy; `<25%` Opened → Completed = price or wallet mismatch.
5. **Price testing:** Don't A/B test tiny price tweaks under 100 CCU. Between 100–2k CCU, run one 14-day 50/50 `ConfigService` test at a time. At ~2.5k+ CCU (~60k transactions/30d), turn on automated **Price Optimization**.

**Weekly Peak:** Ship a small modular drop + 30-min **"Wild Winds"** live event every **Saturday 10:00 AM EST / 3:00 PM UTC** (publish the Roblox Event page by Thursday for *"Notify Me"*!).
**Big Seasonal Waves:** Winter/New Year (Dec 20–Jan 3) · **Uttarayan / Makar Sankranti (Jan 10–18 — our cultural signature!)** · Basant (Feb 11) · Brazil Pipa Season (Jul–Aug).
