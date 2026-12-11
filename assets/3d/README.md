# 3D Assets (`Sculta-Pipe` → Roblox Studio)

All 3D geometry is authored by **Zatch** using pinned **`sculta-3d@0.4.6`** (`npx -y sculta-3d@0.4.6`).

## Folder Layout
- `creatures/` — `.sculta` scripts for the 12 launch creatures + post-launch layers (`<=2,200` tris each, **including** `inst()` wings).
- `kites/` — `.sculta` scripts for hero kites (`<1,500` tris each).
- `props/` — `.sculta` scripts for rooftop kit, pen, vault, sky props (`<=2,500` tris each).
- `spools/` — `.sculta` scripts for hand spool / charkhi (`<=400` tris).
- `vfx/` — `.sculta` helper meshes for VFX (`<=500` tris).
- `previews/` — Committed 4-view `.png` studio previews rendered by `scripts/build-3d.mjs` (used by Kaif for 2D creature icons).
- `uv/` — Committed kite UV template (`kite_uv_template.svg`) for Kaif's 50+ kite skins.
- `build/` — **Gitignored** regenerable `.glb` outputs imported into `DEV - flyakite` under **Naeva Studios (`4245211`)**.
- `manifest.json` — Canonical inventory mapping `.sculta` sources to tri budgets, hinge parts, and uploaded Roblox `rbxassetid://` IDs.

## Non-Negotiable Sculta Rules for `flyakite`
1. **Units:** Author directly in default units where **`1.0` Sculta unit = `1.0` Roblox stud**. **NEVER** call `units("mm")` or `units("cm")` (they scale `.glb` down by 1,000× / 100×).
2. **UVs Mandatory:** Always include `| unwrap()` on every exported part so `.glb` emits `TEXCOORD_0` (required for `Aurora` `ForceField` creature mutations and kite skins).
3. **Articulated Hinges (`inst()` pattern):** Sculta `0.4.6` has no `pivot()` op. Author moving limbs with their hinge at `(0,0,0)` as a local `_limb` prototype, then place with `inst(_limb, at=(x,y,z), rot=(rx,ry,rz), name="wing_L")`. Keep 1 material per articulated part.
4. **Naming Conventions:**
   - Core body: `body` (center of mass at `(0,0,0)`).
   - Moving parts: `wing_L`, `wing_R`, `fin_L`, `fin_R`, `tail`, `seg_1..seg_3`. A two-material limb is split into sibling instances at the **same** hinge (`at`/`rot`), e.g. `storm_dragon`'s `wing_L` (membrane) + `wing_L_spars` (gold bones).
   - Non-mutated emissives (eyes/cores): prefix `glow_*` (tag `PreserveMaterial = true` in Studio so mutation code skips them).
5. **Studio 3D Importer Preset (Day 1):** Explicitly set `Scale Unit = Studs` (not default `Meters`), `Merge Meshes = Disabled`, `Use Imported Pivot = Enabled`, `Anchored = Enabled`. Keep launch creatures `SurfaceAppearance`-free for code-side mutations.

## Sculta 0.4.6 Authoring Gotchas
- No `floor`, `%`, `pow`, `min`/`max`, or `rand`; no list concatenation; lists of meshes are not unions (chain `| add(...)`). Build piecewise/scalloped outlines as polar macros (`abs(sin(k*t))` lobes, `abs()`-based windows).
- `sphere()` has no `rings=`; use a lathe ball (`revolve` of a half-circle) to control tri counts. Close ring profiles (torus-like `revolve`) by repeating the first point.
- Macro calls are capped at 2,048 per script — pass precomputed radii into point macros instead of re-calling them.
- `deform("bend")` is bbox-relative: pad every stacked layer to the same extent (tiny anchors, cut after) so layers share one camber (see `kites/starter_kite.sculta`).
- `--strict` checks named parts only; `inst()` prototypes are not WT-checked and are missing from the JSON tri report. `scripts/build-3d.mjs` counts tris from the exported GLB so instances are included.

## Commands
```sh
node scripts/build-3d.mjs                                  # build, validate budgets & UVs, render 4-view previews for all .sculta files
node scripts/build-3d.mjs assets/3d/creatures/pigeon.sculta # build a single model
node scripts/kite-planar-uv.mjs assets/3d/build/kites/patang.glb assets/3d/uv/kite_uv_template.svg
```
