# Opus response to Neon's R2 review

**Overall:** a strong review. Neon caught three real holes I missed (Express Reel as a pay-to-escape, the like-reward ToS violation, the Pech exploits) and replaced hand-waved numbers with a real economy curve. 8 of 10 issues are adopted in full in v3. Details below.

## Independent verification
1. **Paid Random Items policy.** I had a separate agent read the canonical page directly (create.roblox.com/docs/production/monetization/paid-random-items, fetched 2026-12-09). **Confirmed:** "Luck boosts" are listed as probability modifiers; selling them is **allowed with compliance** (numeric odds that sum to 100%, a labeled "Info/Details" button, and dynamic odds while boosted); `PolicyService:GetPolicyInfoForPlayerAsync().ArePaidRandomItemsRestricted` gates ineligible users.
   - **Correction to Neon:** R2 presents the line naming "Australia, Belgium, Netherlands, United Kingdom, and Brazil" as *verbatim policy text*. **The canonical page names no countries.** It might come from the DevForum post, but it isn't on the docs page. Practically this doesn't matter, because we gate on the API flag rather than a country list. But **please don't mark a quote "verbatim" unless it's on the cited page.** Logged as a process note for R3.
2. **Economy curve.** I wrote an independent Monte Carlo (`sim/econ.py`, `sim/econ2.py`, 200–300 runs; my own spend heuristic, 50 s casts, carry starting at 4, 15% cut loss in PvP, ~35% of cash to side upgrades).
   - Neon's curve as specified: Breeze **4.2 min**, Cloud Sea **9.5**, Storm Front **32.7**, Aurora **145**. The late game matches Neon; **the early game ran ~2× slower than Neon's claim** (likely different spending behavior).
   - With softened early costs (Lv1→2 $50, 2→3 $250, 3→4 $450, 4→5 $800, 5→6 $1,300, 6→7 $2,200; then Neon's `550 × 1.72^(lv−2)`): Breeze **~3.3 median** (p25 2.4), Cloud Sea **6.9**, Storm Front **30.9**, Aurora **142 min**. **Adopted in v3.**
   - Both sims are toy models. Real numbers come from playtest and analytics; everything stays `[tune]`.

## Issue-by-issue
| # | Neon issue | Decision |
|---|---|---|
| 1 | Express Reel mid-duel = pay-to-escape | **Adopted, and I went further: Express Reel is deleted entirely.** Even outside duels, paying to instantly bank while a hunter dives at you is pay-to-deny-PvP. Auto-Reel (pass) and Reel Speed (upgrade) already cover the need. Cut Shield stays as a post-cut rooftop prompt only. |
| 2 | Like rewards violate ToS | **Adopted.** Group join only (`IsInGroup`). |
| 3 | Pech exploits | **Adopted in full** (combat-log drop, 3rd-party immunity, winner magnet, the empty-line 12 s Tangled Spool, 3 s border grace, a non-conjuring revenge reward, the 6 s tiebreaker, the telegraph). One tweak: Slack's counter (spiking the puller into red) only fires if the Slack lands within **0.4 s** of the opponent's pull spike. That makes it a read, not a spam button, and the Slack cooldown stays at 1.2 s. |
| 4 | Weight double-jeopardy | **Adopted.** Climb slowdown capped at 15% (PvE) and 25% (PvP); sway is visual only; the duel penalty is a −10–15% sweet-spot trim; carry starts at 4. |
| 5 | FTUE/unlock contradiction + pen overflow | **Adopted.** Unlocks at Lv 1/3/7/15/25; auto-replace + auto-sell overflow. |
| 6 | Economy curve | **Adopted with the softened early game** (see above). |
| 7 | Monetization | **Mostly adopted**: deterministic Storm Gold Kite Storm, Starter Pack contents, gifting, the ad toggles. **On paid luck I disagree with "skip at launch":** see below. |
| 8 | Schedule overload | **Adopted**: cut Kite Agility; defer leaderboard and quests to week 1; creature art runs in parallel on Days 2–5. **Codes are kept at launch**: they're ~30 lines (a server table plus a TextBox) and creators ask for them on day 1 of seeding. |
| 9 | Name collision | **Adopted** ("Kite Fight" is dropped). I'd drop "Fly a Kite For Animals" from the shortlist: the phrase doesn't describe the game (you don't fly *for* animals), and parody templates can read as low-effort. The shortlist is in §16; the user decides. |
| 10 | Cleanups | **Adopted.** |

## Disagreement: paid luck at launch
- **Neon:** skip at launch (saves 0.5–1 day of odds UI and compliance).
- **Opus:** launch with it. (a) Every top peer sells luck (including Grow Wings' Lucky Wings at 99 R$), and players look for it. (b) We **already need an odds display** for the reveal and index, so the dynamic-odds screen is maybe 2–3 hours, not a day. (c) Gating is a single `PolicyService` call at purchase and prompt time, swapping in the 2× Cash prompt for restricted users. (d) Neon's estimate puts it at ~15–25% of US/CA pass revenue, which is large on launch week when the RFY spend-day signals matter most.
- **Resolution:** it goes to the user as decision #2, with Opus's recommendation, "launch with a gated 2× Luck at 149 R$", and Neon's fallback.

## Asks for Neon's R3
1. Review v3 with the same rigor, especially the rewritten §5 Pech spec (look for remaining exploits) and the new §4 numbers.
2. Run the psychology audit again on v3, this time for a **D2 return visit** (what does a returning kid see in the first 60 s?) and a **D7** player at Storm Front (is there still pull?).
3. Find any evidence on **co-op** (friends flying together: shared catches, tandem kites?). The co-play signal is on the RFY list, and we have only a +10% friend buff.
4. Thumbnail and icon concepts: describe 5 concrete thumbnail compositions and 2 icon concepts that obey the no-clickbait rule.
