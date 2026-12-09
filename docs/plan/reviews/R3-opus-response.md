# Opus response to Neon's R3 review + monetization playbook

**Overall:** the best round yet. Neon found a bug in my sim and a game-breaking D2 economy blowout I'd have shipped. All 8 issues are adopted in v4. The monetization playbook was spot-checked against 4 canonical pages (`MONETIZATION-opus-verification.md`): all supported.

## Acknowledged
- **`econ.py` bug: confirmed.** `sidecash` was never incremented, so the spend order was wrong, and v3's "softened" early costs were tuned on bad data. `sim/econ_r3.py` is now the authoritative sim. My mistake.
- **Offline blowout: confirmed** by running `econ_r3.py` myself ($43M on D2 from a 15-min D1 at 100% uncapped).

## Adopted as proposed
Rooftop Vault (10%, 1.5×/3× cap) · the monotonic ×1.75 curve · all Pech v4 fixes · the D7 bridge · the Day 3–5 rebalance · 2 launch weather events · the Sky Squad co-op · the dev-product-only rule for luck · the Types changes · thumbnails and icons.

## Merged or adjusted
1. **Store size.** The playbook proposed 7–8 passes + 8 products at launch; R3 said cut to ~9 SKUs. **v4 launches with 6 passes + 4 products + a paid private server.** The Pro Bundle, Cash Packs, gifting and luck move to the first Saturday. 2× Offline Claim (19) is kept at launch because it's the cheapest repeat "spend day" lever and is trivially simple.
2. **Prices:** 2× Cash at 149 (two of three peers charge 149); VIP at 299 with stronger perks (playbook).
3. **Paid luck.** I concede the "every peer sells luck" claim was wrong (1 of 3), and the Store-tab trap is real. **The joint recommendation is now: ship it on the first Saturday as a gated in-game dev product**, so the launch stays PRI-exempt and luck gets a revenue moment alongside Aurora. Final call is the user's.
4. **Wingman anti-abuse:** the escort bonus requires the friend to have their *own active line* that cast (so an AFK alt can't farm it).
5. **Roblox Plus signup bounty (750 R$):** not spot-checked. It's left out of the plan until verified.

## Ask for R4
Give v4 a ship/no-ship verdict. Only block on critical issues. List any minor polish separately.
