# Round 4 Ship/No-Ship Review of GAMEPLAN v4 (Neon)

**Verdict: SHIP**

No critical issues remain. v4 cleanly resolves all 8 R3 issues, faithfully merges the monetization playbook (`research/MONETIZATION-neon.md`) and Opus's canonical spot-check (`MONETIZATION-opus-verification.md`), stays 100% PRI-exempt at launch, protects Day 6's §2 juice pass, and passes an independent N=500 economy audit on v4's exact parameters (`sim/econ_r3.py`). Ready to lock for build and sync to Notion.

---

## 1. Merge Verification Audit (R3 Fixes + Monetization Playbook)

| Area | Check | Status |
|---|---|---|
| **§4 Numbers & D7 bridge** | Monotonic ×1.75 String curve (`$50/$450/$800/$1,400/$2,450/$4,300` then `round(4300 × 1.75^(lv−6))`), Carry `×2.8`, Pen `×2.3`, 3 Prestige Kites (`$10k/$500k/$25M`), Upper Eye (Lv 18, 2× Storm Dragon density), capped Rooftop Vault (`10%`, 8 h F2P / 24 h VIP, `1.5×` / `3×` next-String cap), Bestiary Thunder Trail, Ascend + Aurora by 1st Saturday. | **Verified** — nothing lost or mangled; sim matches §4.1. |
| **§5 Pech v4** | No friendly fire between Roblox friends, 0.5 s CLASH lock-in grace (zero frame-1 self-damage), defined Power Surge (`>1.0 s` or top 25% green, orange sparks, `≥0.75 s` telegraph + `150 ms` lag comp, synced with §2 & §3), layer-based Tangled Spool (closes 1-pigeon bypass), guaranteed winner loot (magnet / auto-swap / Trophy Overcarry), 6 s Cut Momentum + 4 s 3rd-party immunity, revenge breaks own shield, anti-combat-log, zero P2W. | **Verified** — all 4 R3 Pech holes closed cleanly. |
| **§6 Retention & co-op** | Sky Squad co-op at launch (no friendly fire, Wingman `+20%` with smart anti-AFK active-line check, `PromptGameInvite` + referral Tailwind, `+10%/friend` cap 3), 2 launch weather events (Tailwind + Golden Hour *Sunlit*; Thunderstorm/Gale deferred to wk 1), Group Join only (`IsInGroup`, zero like/fav rewards), verified seasonal dates. | **Verified** — high RFY alignment. |
| **§8 Store & compliance** | Scoped to 6 passes (`+4 Pen` 79, `+50% Carry` 129, `2× Cash` 149, `Auto-Reel` 149, `2× String` 149, `VIP` 299) + 4 products (`Starter Pack` 49, `2× Offline Claim` 19, `Cut Shield` 29, deterministic `Kite Storm` 99) + Paid Private Server (99/mo with verified Roblox Plus top-5 / ≥60 min nuance). Pro Bundle, Cash Packs, Gifting (`GetUsersPriceLevelsAsync` + recipient PRI check), Rotating Skins, Server 2× Cash, Rewarded Video (≥2k MAU), and Paid 2× Luck cleanly staged post-launch. §8.3 enforces dev-product-only rule for luck (avoids Store-tab trap), `PolicyService` UI + `ProcessReceipt` gating, live 100%-sum odds behind `"Info"`, Player Emulator QA, and corrected peer count (1 of 3). Zero offers before ~3:00; `GetProductInfoAsync` dynamic pricing; Managed Regional Pricing ON; weekly dashboards + `ConfigService` vs. ~60k tx/30d Price Opt guidance. | **Verified** — launch is 100% PRI-exempt and policy-clean. |
| **§10 Tech & §13 Schedule** | `Types.luau` diff matches `src/shared/Types.luau` (`luckLevel` removed, `Mutation` extended). Days 3–5 rebalanced (Upgrades UI D3, Shop D4, 2 weather events + Streak/Bestiary/Sky Squad D5), protecting Day 6 for §2 Juice + mobile playtest. Clear Day-4 PvE fallback. | **Verified** — realistic for 2 devs + AI in 7 days. |

---

## 2. v4 Exact Economy Simulation (`docs/plan/sim/econ_r3.py`, N=500)

Updated `sim/econ_r3.py` Section 4 with v4's exact parameters: monotonic `×1.75` String curve, **Carry `×2.8`** (8 steps, last `$269,859`, total `$419,669`), **Pen `×2.3`** (14 steps, last `$15,121,091`, total `$26,752,468`), **Upper Eye at Lv 18** (`2×` Storm Dragon weight), **3 Prestige Kites** (`$10k` +5% / `$500k` +10% / `$25M` +15%, total `$25.51M`), and the **Rooftop Vault cap**.

### Single-Session Pacing Medians (active play minutes; real play adds ~20–30% shop/duel downtime)

| Archetype | Breeze (Lv 3) | Cloud Sea (Lv 7) | Storm Front (Lv 15) | Upper Eye (Lv 18) | Aurora (Lv 25, 1st Sat) |
|---|---:|---:|---:|---:|---:|
| **Balanced (35% side + Prestige)** | **2.4 m** | **5.1 m** | **22.6 m** | **31.1 m** | **126.7 m** (~2.1 h active / ~2.5 h real) |
| Balanced (no Prestige) | 2.4 m | 5.1 m | 23.4 m | 32.0 m | 139.2 m |
| String Rusher (optimal) | 1.4 m | 5.1 m | 22.5 m | 30.3 m | 126.7 m |
| Unlucky PvP (35% cut loss) | 2.4 m | 5.1 m | 25.1 m | 34.5 m | 136.8 m |
| Payer (`2× Cash` + `2× String`) | 1.4 m | 3.3 m | 11.2 m | 15.5 m | 50.2 m |

All §4.1 targets hold: Breeze lands right at ~2.5–3 m real, Cloud Sea lands cleanly after the 4:30–5:00 Tailwind (~6–7 m real), Storm Front lands at ~28–32 m real (~11 m active for payers), and Upper Eye gives both F2P (~38–42 m real) and payers (~15.5 m active) a distinct launch endgame stretch backed by `$52.7M` in Carry/Pen/Prestige sinks.

### Day 1 → Day 2 Rooftop Vault Claim Audit (N=500, 10% pen $/s, cap 1.5× F2P / 3.0× VIP)

| Scenario | D1 Logout State (Median) | D2 Vault Claim | D2 `t=0` Post-Spend State |
|---|---|---:|---|
| **15-min D1 + 8 h F2P (1.5× cap)** | Lv 13 (`$1,265/s`) | **`$324,210`** | **Lv 14**, Carry 10/12, Pen 13/20, Kite 1/3 *(1 lv shy of Storm Front)* |
| 15-min D1 + 8 h F2P + **2× Claim (19 R$)** | Lv 13 (`$1,275/s`) | **`$648,420`** | **Lv 14**, Carry 11/12, Pen 13/20, Kite 1/3 *(bounded even if doubled)* |
| 15-min D1 + 24 h VIP (3.0× cap) | Lv 13 (`$1,263/s`) | **`$648,420`** | **Lv 14**, Carry 11/12, Pen 13/20, Kite 1/3 |
| **30-min D1 + 8 h F2P (1.5× cap)** | Lv 17 (`$15,432/s`) | **`$3,040,732`** | **Lv 18 (Upper Eye)**, Carry 12/12, Pen 16/20, Kite 2/3 |
| 30-min D1 + 8 h F2P + **2× Claim (19 R$)** | Lv 17 (`$15,333/s`) | **`$6,081,465`** | **Lv 19**, Carry 12/12, Pen 16/20, Kite 2/3 |
| 30-min D1 + 24 h VIP (3.0× cap) | Lv 17 (`$15,495/s`) | **`$6,081,465`** | **Lv 19**, Carry 12/12, Pen 16/20, Kite 2/3 |
| 30-min D1 + 24 h VIP + **2× Claim (19 R$)** | Lv 17 (`$15,513/s`) | **`$12,162,930`** | **Lv 19**, Carry 12/12, Pen 17/20, Kite 2/3 *(still has Pen 18–20 + $25M Kite)* |

Zero blowout across every tier—even VIP + `2× Offline Claim` stays cleanly inside the launch progression arc.

---

## 3. Minor Polish (Non-Blocking, 7 Items)

1. **Inline Starter Pack contents (§8.1, line 190):** Add the playbook's bundle inline (`Golden Patang skin + 2 Pen Slots + max($1,500, 20 min Pen $/s) cash + 15-min Cut Shield`) so Day 4 builders don't need to cross-reference `MONETIZATION-neon.md`.
2. **`Types.luau` schema polish (§10, line 218):** Add `firstJoinTime: number` (to server-enforce the genuine 24 h Starter Pack window) and note that Prestige Kites can reuse the existing `ownedKites: { [string]: boolean }` map instead of adding a duplicate `prestigeKites` field.
3. **Clarify Day 4 monetization split (§12 vs. §13):** §12 assigns monetization to `User + AI`, while §13 Day 4 lists `Shop + 6 passes + 4 products` under `Friend (UI/meta)`. Note explicitly: Friend builds Shop UI & contextual cards; User + AI wires `MarketplaceService`, `GetProductInfoAsync`, and idempotent `ProcessReceipt`.
4. **Checkout safety & offer frequency guardrails (§8):** Carry one line from the playbook into §8: max 1 contextual rooftop card per 4 min (15-min cooldown on dismiss), and if a player opens `SHOP` from the left rail while airborne, lock purchases to rooftop-only or auto-shield the kite during the mobile checkout sheet so they never return to a cut string.
5. **Vault cap order & fill-time `[tune]` note (§4.3):** Clarify that the `1.5×`/`3×` next-String cap uses base pen `$/s` and is applied *before* `2× Offline Claim` / RV doubling. Note for post-launch tuning: at 10% rate, Cloud Sea+ players fill the `1.5×` cap in ~45 min offline (not an exploit—active play is still >10× faster—and VIP's real benefit is the `3×` cap; drop rate to ~2–3% if you want the fill bar to span 4–8 h).
6. **Prestige Kite aura rule & Bestiary `n/60` clarity (§4.2, §4.5):** State whether Prestige Kite auras (`+5%/+10%/+15%`) apply from the highest owned/equipped kite (not stacked to +30%), and clarify that weather mutations (*Sunlit*, *Shocked*) display as bonus stamps rather than breaking the `n/60` (12 species × 5 base mutations) counter.
7. **Align Twin-String Titan & Festival Banner timing (§6 vs. §13):** §6 lists both under `First Saturday / week 1`, while §13 sensibly puts them in `wk 2` so First Saturday stays focused on Ascend + Aurora + Quests + Pro Bundle/Cash Packs/Gifting. Keep §13's `wk 2` placement and align §6's cell.

---

## 4. Neon's Final Position on Decision #2 (Paid 2× Luck Timing)

Neon fully endorses the **joint recommendation**: ship Paid `2× Luck` on the **first Saturday** alongside Aurora as an **in-game-only one-time Developer Product (149 R$)**—never a Store-tab Gamepass—strictly gated on UI, `ProcessReceipt`, and Gifting recipient checks via `PolicyService.ArePaidRandomItemsRestricted`, with live 100%-sum odds behind an `"Info"` button verified in Studio's Player Emulator. This hits the statistical and operational sweet spot: live API checks prove neither #1 (*Snipe For Animals*) nor #2 (*Throw Food*) depends on a launch Luck Gamepass, so keeping Day 7 100% PRI-exempt protects our 7-day build and prevents a launch-week compliance mishap in Brazil (a top-3 kite market), while pairing `2× Luck` with Aurora and Ascend on Saturday gives early buyers a fresh, high-margin spend moment once retention is proven and QA has bandwidth for proper Player Emulator testing.
