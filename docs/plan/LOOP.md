> **Loop closed (2026-12-09):** The `src/` freeze below is **lifted**. Active project & Neon ↔ Opus 5.5 peer-review rules now live in [../../AGENTS.md](../../AGENTS.md).

# Kite Fight game-plan loop (protocol + state)

This folder holds a game plan that two AI agents write together, reviewing each other as peers:
- **Opus** (Claude Opus 5.5, the parent session)
- **Neon** (Gemini 4 Neon, running as a delegated agent through Antigravity)

**The user is the boss of both.** Neither agent overrules the other by rank. Disagreements are settled with evidence (sources, numbers, comparable games). Anything still unresolved goes in `GAMEPLAN.md` → "Open decisions for the user" with both positions laid out.

**Hard rule from the user: plan only. Do not write game code or change anything under `src/`.**

## Goal
Write one complete, opinionated game plan for Kite Fight in `GAMEPLAN.md`. The user cares most about:
1. **Core-loop satisfaction**: game feel, juice, the moment-to-moment "one more cast" pull.
2. **Retention**: D1, D7 and D30, per the Roblox Recommended-For-You weighting of D1, D2–7 and D8–28 retention plus first-play bounce.
3. **Attention/virality**: thumbnail, first 30 seconds, social moments, shareable clips.

It must also cover monetization, levels/progression, the UI workflow, a modelling tech stack, an animation tech stack, the art pipeline, team split, and a build schedule.

Context: `legacy/HANDOFF.md` (research, chosen idea, 7-day plan), `../../src/shared/Types.luau`.

## Roles
- **Neon owns all web research** (Google search). Every factual claim about the market, tools or prices should cite a URL and its date. Research goes in `research/R<n>-neon.md`.
- Opus drafts and synthesizes. Neon and Opus both critique and revise.
- Reviews go in `reviews/R<n>-<author>.md`. Each review starts with a **verdict** (ship / revise / rethink), then gives a **numbered list of issues**, each with a severity, the evidence and a concrete fix.

## Round log
| Round | Step | Who | Output | Status |
|---|---|---|---|---|
| 1 | Deep research | Neon | research/R1-neon.md | done |
| 1 | Draft v1 | Opus | GAMEPLAN.md (v1) | done |
| 1b | Response to research + revise to v2 (research folded in early) | Opus | reviews/R1-opus-on-neon-research.md, GAMEPLAN.md (v2) | done |
| 2 | Review v2 + answer Opus's pushback + gap research + canonical URLs | Neon | reviews/R2-neon.md, research/R2-neon.md | done |
| 2 | Revise to v3, rebut where disagreeing | Opus | GAMEPLAN.md (v3), reviews/R2-opus-response.md, sim/econ*.py | done |
| 3 | Review v3 + the asks in R2-opus-response.md | Neon | reviews/R3-neon.md, research/R3-neon.md | done |
| 3 | Monetization deep-dive (user request: friend's revenue is all Creator Rewards; wants the statistically best money plan) | Neon (parallel run) | research/MONETIZATION-neon.md | done (Opus spot-check of official pages in progress) |
| 3 | Revise to v4 / final, merging the R3 review + monetization playbook into §8 | Opus | GAMEPLAN.md (v4), reviews/R3-opus-response.md | done |
| 4 | Ship/no-ship check on v4 | Neon | reviews/R4-neon.md | done |
| 4 | SHIP agreed. v4.1 polish applied; Notion hub refreshed | Opus | GAMEPLAN.md v4.1, Notion | done |

Each agent updates its row's status when it finishes. Add rows if more rounds are needed. Stop when a review verdict is "ship" from both agents, or after round 5.

## Fallback: if Opus is unavailable (usage limit)
If Opus can't continue, **Neon takes over both roles** and keeps going without waiting:
1. Read this file and find the first row that isn't "done".
2. Do that step even if it's an Opus step: revise `GAMEPLAN.md` yourself and bump its version and changelog.
3. Self-review with fresh eyes. Write `reviews/R<n>-neon-solo.md` and revise again. Run at most 3 solo rounds.
4. Mark rows done, note "Opus unavailable, Neon solo" in the log, and leave a summary at the bottom of this file for the user and for Opus to pick up later.
When Opus comes back, it reads the log and the changelog and resumes the peer loop.

## Shared copy for the user's friend
A formatted copy lives in Notion: "Kite Fight: Game Plan Hub" (private draft, owned by the user):
https://app.notion.com/p/4308b4980c9e810fa055e32f4a6b3219
Child pages: Game Plan v2 (current), Review: Opus on Neon's research, Research R1 (Neon), Game Plan v1 (archived).
After each new version, Opus updates the hub (or Neon, in the fallback, if it has Notion access; otherwise note "Notion out of date" here).


## Outcome (2026-12-09)
Both agents signed off with SHIP at R4. Plan = GAMEPLAN.md v4.1. Loop closed. Next: user decisions in GAMEPLAN §16, then Day 0/Day 1 build when the user says go.
