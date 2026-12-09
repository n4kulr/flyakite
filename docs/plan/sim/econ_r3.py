"""
Round 3 Economy Audit & Multi-Day Simulation (Neon)
Reproduces and verifies:
1. Bug in Opus's econ.py / econ2.py (`sidecash` initialized to 0 and never incremented).
2. v3 pacing across 5 archetypes (Balanced 35% side, String Rusher, Opus buggy sim, Unlucky PvP, Payer).
3. v3 Lv 6->7->8 cost discontinuity ($2,200 -> $8,280 = 3.76x jump).
4. Day 1 -> Day 2 offline earnings collapse at 100% pen rate (8h F2P / 24h VIP).
5. Proposed v4 smooth cost curve + scaled/capped offline earnings rule.
"""
import random
import statistics

LAYERS = [
    (1, [1, 3, 10]),          # Rooftops
    (3, [4, 12, 38]),         # Breeze
    (7, [14, 40, 125]),       # Cloud Sea (PvP)
    (15, [160, 450, 1400]),   # Storm Front (PvP)
    (25, [1500, 4200, 13000]) # Aurora (Wk 1)
]
W = [0.65, 0.28, 0.07]
MUT = [(1, 0.8967), (2, 0.08), (3, 0.02), (8, 0.003), (20, 0.0003)]

def scost_v3(lv):
    early = {1: 50, 2: 250, 3: 450, 4: 800, 5: 1300, 6: 2200}
    return early.get(lv, round(550 * 1.72 ** (lv - 2)))

def scost_r2(lv):
    return 50 if lv == 1 else round(550 * 1.72 ** (lv - 2))

def scost_v4_prop(lv):
    # Monotonic smooth curve (~1.75x every step from Lv2+): eliminates 3.76x cliff at Lv7->8
    early = {1: 50, 2: 450, 3: 800, 4: 1400, 5: 2450, 6: 4300}
    if lv in early:
        return early[lv]
    return round(4300 * 1.75 ** (lv - 6))

def roll(lv, luck_mult=1.0, upper_eye=False):
    L = [l for l in LAYERS if lv >= l[0]][-1][1]
    if upper_eye and 18 <= lv < 25:
        # Upper Eye (Lv 18+ inside Storm Front): 2x Storm Dragon density (0.07 -> 0.14, renormalized or 65:28:14)
        w = [0.65 / 1.07, 0.28 / 1.07, 0.14 / 1.07]
    else:
        w = W
    b = random.choices(L, w)[0]
    s = min(3.0, max(0.5, random.lognormvariate(0, 0.25)))
    if luck_mult == 1.0:
        probs = [p for _, p in MUT]
    else:
        non_norm = [p * luck_mult for _, p in MUT[1:]]
        probs = [max(0.0, 1.0 - sum(non_norm))] + non_norm
    m = random.choices([x for x, _ in MUT], probs)[0]
    return b * s * m

PRESTIGE_KITES = [
    (10_000.0, 0.05),      # Silk Patang
    (500_000.0, 0.10),     # Lightning Kite
    (25_000_000.0, 0.15),  # Storm Sovereign
]

def sim_single_session(
    scost_fn=scost_v3,
    archetype="balanced",
    cast=50,
    cutloss=0.15,
    cash_mult=1.0,
    string_disc=1.0,
    luck_mult=1.0,
    max_hours=5.0,
    carry_mult=2.4,
    pen_mult=2.0,
    upper_eye=False,
    buy_prestige=False,
):
    t = 0.0; cash = 0.0; lv = 1; pen = []; slots = 6; carry = 4; reel = 1.0
    cl, rl, pl = 200.0, 150.0, 300.0
    marks = {}; first = True; ts = 0.0; tside = 0.0
    prestige_idx = 0; aura_bonus = 0.0

    while t < max_hours * 3600 and lv < 25:
        n = 3 if first else carry
        catches = [roll(lv, luck_mult, upper_eye=upper_eye) for _ in range(n)]
        if first:
            catches[-1] *= 2.0; first = False
        dur = cast if t > 30 else 25.0
        dt = dur + 6.0 / reel
        t += dt
        eff_mult = cash_mult * (1.0 + aura_bonus)
        cash += sum(pen) * dt * eff_mult
        if lv >= 7 and random.random() < cutloss:
            catches = []
        for c in catches:
            cash += 5.0 * c * eff_mult
            if len(pen) < slots:
                pen.append(c)
            else:
                pen.sort()
                if c > pen[0]:
                    cash += 10.0 * pen[0] * eff_mult; pen[0] = c
                else:
                    cash += 10.0 * c * eff_mult

        while True:
            bought = False
            sc = scost_fn(lv) * string_disc
            opts = []
            if carry < 12: opts.append(("c", cl))
            opts.append(("r", rl))
            if slots < 20: opts.append(("p", pl))
            if buy_prestige and prestige_idx < len(PRESTIGE_KITES):
                opts.append(("k", PRESTIGE_KITES[prestige_idx][0]))
            k, cst = min(opts, key=lambda x: x[1])

            if archetype == "rusher":
                if cash >= sc:
                    cash -= sc; lv += 1; ts += sc; bought = True
                elif cst <= 0.25 * sc and cash >= cst:
                    cash -= cst; tside += cst; bought = True
                    if k == "c": carry += 1; cl *= carry_mult
                    elif k == "r": reel *= 1.15; rl *= 2.1
                    elif k == "p": slots += 1; pl *= pen_mult
                    elif k == "k": aura_bonus = PRESTIGE_KITES[prestige_idx][1]; prestige_idx += 1
            elif archetype == "balanced":
                want_side = (tside / (ts + tside + 1e-9)) < 0.35 and cst <= sc
                if want_side and cash >= cst:
                    cash -= cst; tside += cst; bought = True
                    if k == "c": carry += 1; cl *= carry_mult
                    elif k == "r": reel *= 1.15; rl *= 2.1
                    elif k == "p": slots += 1; pl *= pen_mult
                    elif k == "k": aura_bonus = PRESTIGE_KITES[prestige_idx][1]; prestige_idx += 1
                elif cash >= sc:
                    cash -= sc; lv += 1; ts += sc; bought = True
            elif archetype == "opus_bug":
                if cash >= sc and cst > cash:
                    cash -= sc; lv += 1; ts += sc; bought = True
                elif cash >= cst:
                    cash -= cst; tside += cst; bought = True
                    if k == "c": carry += 1; cl *= carry_mult
                    elif k == "r": reel *= 1.15; rl *= 2.1
                    elif k == "p": slots += 1; pl *= pen_mult
                    elif k == "k": aura_bonus = PRESTIGE_KITES[prestige_idx][1]; prestige_idx += 1

            if bought:
                for L in (3, 7, 15, 18, 25):
                    if lv == L and L not in marks:
                        marks[L] = t / 60.0
            else:
                break
    return marks, lv, sum(pen), carry, slots, prestige_idx

def sim_day1_to_day2(
    d1_minutes,
    offline_hours,
    offline_rate,
    scost_fn,
    cap_mult=None,
    archetype="balanced",
    carry_mult=2.4,
    pen_mult=2.0,
    upper_eye=False,
    buy_prestige=False,
    double_claim=False,
):
    t = 0.0; cash = 0.0; lv = 1; pen = []; slots = 6; carry = 4; reel = 1.0
    cl, rl, pl = 200.0, 150.0, 300.0; first = True; ts = 0.0; tside = 0.0
    prestige_idx = 0; aura_bonus = 0.0

    def spend():
        nonlocal cash, lv, carry, reel, slots, cl, rl, pl, ts, tside, prestige_idx, aura_bonus
        while True:
            bought = False
            sc = scost_fn(lv)
            opts = []
            if carry < 12: opts.append(("c", cl))
            opts.append(("r", rl))
            if slots < 20: opts.append(("p", pl))
            if buy_prestige and prestige_idx < len(PRESTIGE_KITES):
                opts.append(("k", PRESTIGE_KITES[prestige_idx][0]))
            k, cst = min(opts, key=lambda x: x[1])
            want_side = (tside / (ts + tside + 1e-9)) < 0.35 and cst <= sc
            if archetype == "rusher":
                want_side = cst <= 0.25 * sc
            if want_side and cash >= cst:
                cash -= cst; tside += cst; bought = True
                if k == "c": carry += 1; cl *= carry_mult
                elif k == "r": reel *= 1.15; rl *= 2.1
                elif k == "p": slots += 1; pl *= pen_mult
                elif k == "k": aura_bonus = PRESTIGE_KITES[prestige_idx][1]; prestige_idx += 1
            elif cash >= sc:
                cash -= sc; lv += 1; ts += sc; bought = True
            if not bought:
                break

    while t < d1_minutes * 60:
        n = 3 if first else carry
        catches = [roll(lv, upper_eye=upper_eye) for _ in range(n)]
        if first:
            catches[-1] *= 2.0; first = False
        dt = (50.0 if t > 30 else 25.0) + 6.0 / reel
        eff_mult = 1.0 + aura_bonus
        t += dt; cash += sum(pen) * dt * eff_mult
        if lv >= 7 and random.random() < 0.15:
            catches = []
        for c in catches:
            cash += 5.0 * c * eff_mult
            if len(pen) < slots: pen.append(c)
            else:
                pen.sort()
                if c > pen[0]: cash += 10.0 * pen[0] * eff_mult; pen[0] = c
                else: cash += 10.0 * c * eff_mult
        spend()

    d1_lv, d1_pen = lv, sum(pen)
    off = d1_pen * (offline_hours * 3600.0) * offline_rate
    if cap_mult is not None:
        off = min(off, scost_fn(lv) * cap_mult)
    if double_claim:
        off *= 2.0
    cash += off
    spend()
    return d1_lv, d1_pen, off, lv, carry, slots, prestige_idx

if __name__ == "__main__":
    random.seed(42)
    print("=== 1. STRING COST CURVES ===")
    for name, fn in [("v3 (current)", scost_v3), ("v4 smooth (proposed)", scost_v4_prop)]:
        print(f"\n[{name}]")
        for lv in [1, 2, 3, 4, 5, 6, 7, 8, 14, 15, 24]:
            c1, c2 = fn(lv), fn(lv + 1)
            print(f"  Lv {lv:2d}->{lv+1:2d}: ${c1:>11,}  (step ratio: {c2/c1:.2f}x)")

    print("\n=== 2. SINGLE-SESSION PACING (N=300) ===")
    for curve_name, fn in [("v3", scost_v3), ("R2 orig", scost_r2), ("v4 smooth", scost_v4_prop)]:
        print(f"\n--- Curve: {curve_name} ---")
        for label, kw in [
            ("Opus econ2 (sidecash=0 bug)", dict(archetype="opus_bug")),
            ("Balanced (fixed 35% side)",   dict(archetype="balanced")),
            ("String Rusher (optimal)",     dict(archetype="rusher")),
            ("Unlucky PvP (35% cut loss)",  dict(archetype="balanced", cutloss=0.35)),
            ("Payer (2x Cash + 2x Str)",    dict(archetype="balanced", cash_mult=2.0, string_disc=0.5)),
        ]:
            runs = [sim_single_session(scost_fn=fn, **kw)[0] for _ in range(300)]
            parts = []
            for L, nm in [(3, "Breeze"), (7, "Cloud"), (15, "Storm"), (25, "Aurora")]:
                v = sorted(r[L] for r in runs if L in r)
                parts.append(f"{nm}:{statistics.median(v):5.1f}m" if v else f"{nm}:>5h")
            print(f"  {label:28s} | " + " | ".join(parts))

    print("\n=== 3. DAY 1 -> DAY 2 OFFLINE EARNINGS AUDIT (N=300) ===")
    cases = [
        ("v3 15m D1 + 8h @ 100% (F2P)",       15,  8, 1.00, scost_v3,      None),
        ("v3 30m D1 + 8h @ 100% (F2P)",       30,  8, 1.00, scost_v3,      None),
        ("v3 30m D1 + 24h @ 100% (VIP)",      30, 24, 1.00, scost_v3,      None),
        ("v4 15m D1 + 8h @ 10% (no cap)",     15,  8, 0.10, scost_v4_prop, None),
        ("v4 30m D1 + 8h @ 10% (no cap)",     30,  8, 0.10, scost_v4_prop, None),
        ("v4 15m D1 + 8h @ 10%, cap 1.5xStr", 15,  8, 0.10, scost_v4_prop, 1.5),
        ("v4 30m D1 + 8h @ 10%, cap 1.5xStr", 30,  8, 0.10, scost_v4_prop, 1.5),
        ("v4 30m D1 + 24h VIP @ 10%, cap 3x", 30, 24, 0.10, scost_v4_prop, 3.0),
    ]
    for tag, d1m, oh, rate, fn, cap in cases:
        res = [sim_day1_to_day2(d1m, oh, rate, fn, cap) for _ in range(300)]
        print(
            f"  {tag:36s} | D1 Lv {statistics.median(x[0] for x in res):4.1f} "
            f"(${statistics.median(x[1] for x in res):7,.0f}/s) -> Off ${statistics.median(x[2] for x in res):12,.0f} "
            f"-> D2 t=0 Lv {statistics.median(x[3] for x in res):4.1f}, Car {statistics.median(x[4] for x in res):4.1f}, Pen {statistics.median(x[5] for x in res):4.1f}"
        )

    print("\n=== 4. V4 EXACT AUDIT (Carry x2.8, Pen x2.3, Upper Eye Lv18, Prestige Kites, N=500) ===")
    print("\n[Side-upgrade max costs under v4]")
    c_costs = [round(200 * 2.8 ** i) for i in range(8)]   # 4->12 = 8 upgrades
    p_costs = [round(300 * 2.3 ** i) for i in range(14)]  # 6->20 = 14 upgrades
    print(f"  Carry (4->12, x2.8): last=${c_costs[-1]:,}, total=${sum(c_costs):,}")
    print(f"  Pen   (6->20, x2.3): last=${p_costs[-1]:,}, total=${sum(p_costs):,}")
    print(f"  Prestige Kites: $10k (+5%), $500k (+10%), $25M (+15%), total=$25,510,000")

    print("\n--- v4 Single-Session Pacing (N=500, active minutes) ---")
    v4_kw = dict(scost_fn=scost_v4_prop, carry_mult=2.8, pen_mult=2.3, upper_eye=True, buy_prestige=True)
    for label, kw in [
        ("Balanced (35% side + Prestige)", dict(archetype="balanced")),
        ("Balanced (no Prestige)",         dict(archetype="balanced", buy_prestige=False)),
        ("String Rusher (optimal)",        dict(archetype="rusher")),
        ("Unlucky PvP (35% cut loss)",     dict(archetype="balanced", cutloss=0.35)),
        ("Payer (2x Cash + 2x Str)",       dict(archetype="balanced", cash_mult=2.0, string_disc=0.5)),
    ]:
        merged = {**v4_kw, **kw}
        runs = [sim_single_session(**merged) for _ in range(500)]
        parts = []
        for L, nm in [(3, "Breeze"), (7, "Cloud"), (15, "Storm"), (18, "UpperEye"), (25, "Aurora")]:
            v = sorted(r[0][L] for r in runs if L in r[0])
            parts.append(f"{nm}:{statistics.median(v):5.1f}m" if v else f"{nm}:>5h")
        print(f"  {label:32s} | " + " | ".join(parts))

    print("\n--- v4 Day 1 -> Day 2 Vault Claim Audit (N=500) ---")
    v4_cases = [
        ("15m D1 + 8h F2P (cap 1.5x)",           15,  8, 0.10, 1.5, False),
        ("15m D1 + 8h F2P + 2x Claim (19 R$)",   15,  8, 0.10, 1.5, True),
        ("15m D1 + 24h VIP (cap 3.0x)",          15, 24, 0.10, 3.0, False),
        ("30m D1 + 8h F2P (cap 1.5x)",           30,  8, 0.10, 1.5, False),
        ("30m D1 + 8h F2P + 2x Claim (19 R$)",   30,  8, 0.10, 1.5, True),
        ("30m D1 + 24h VIP (cap 3.0x)",          30, 24, 0.10, 3.0, False),
        ("30m D1 + 24h VIP + 2x Claim (19 R$)",  30, 24, 0.10, 3.0, True),
    ]
    for tag, d1m, oh, rate, cap, dbl in v4_cases:
        res = [
            sim_day1_to_day2(
                d1m, oh, rate, scost_v4_prop, cap_mult=cap,
                carry_mult=2.8, pen_mult=2.3, upper_eye=True, buy_prestige=True, double_claim=dbl
            )
            for _ in range(500)
        ]
        print(
            f"  {tag:36s} | D1 Lv {statistics.median(x[0] for x in res):4.1f} "
            f"(${statistics.median(x[1] for x in res):7,.0f}/s) -> Vault ${statistics.median(x[2] for x in res):11,.0f} "
            f"-> D2 t=0 Lv {statistics.median(x[3] for x in res):4.1f}, Car {statistics.median(x[4] for x in res):4.1f}, Pen {statistics.median(x[5] for x in res):4.1f}, Kite {statistics.median(x[6] for x in res):3.1f}"
        )
