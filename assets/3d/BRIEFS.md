# Sculta Model Briefs — flyakite (World = Sky Harbor island, decision B, 2026-12-11)

Every model below is authored in `assets/3d/<category>/<snake_name>.sculta`, built with
`node scripts/build-3d.mjs`, uploaded under Naeva Studios (`4245211`) and imported to
`ReplicatedStorage/Assets/<Category>/<PascalName>`. Game code only clones these.

**Shared conventions**
- 1 Sculta unit = 1 stud. Sculta is Z-up; **Sculta +Y becomes Roblox −Z** ("front" = −Z).
- Pivot = base centre at Sculta origin (top surface heights noted where code depends on them).
- Budgets: creatures 500–1,500 · kites < 250 · props ≤ 2,000 · spools ≤ 400 · vfx ≤ 500 tris.
- Glow parts are named `glow_*` (imported as Neon, `PreserveMaterial = true`). Moving parts are
  separate named parts with their hinge/axis at the part's local origin, and the code drives them.
- Palette ("festival sky, sunset harbor"): sand `#F6E2AA` · warm stone `#CEAC80` · cedar
  `#BA8252` / dark `#784F32` · lawn `#62C85A` · saffron `#FFB242` · lantern `#FFCA74` ·
  festival red `#DE3A3A` · teal accents `#3D8089` · brass `#D6A448`. Rarity: Common white-grey,
  Uncommon `#38E080`, Rare `#4AD6FF`, Epic `#A460FF`, Mythic `#FF6CD6`.
- Ground meshes import with `CollisionFidelity = PreciseConvexDecomposition`; decor uses `Box`/`Hull`.
- Recolour-by-code is allowed only for biome-palette kits (`RockKit`, `SkyBastion`): code sets
  `Color` on the imported MeshParts; geometry never comes from code.

Not modelled (engine primitives, by decision): invisible anchors/hitboxes/prompt parts, the
`SpawnLocation` (invisible, under `SpawnPlazaDeck`), bay water (Terrain water), `AuroraCurtain`
(Beam VFX), string `Beam`s.

## P1 — Spawn view (what the player sees in the first 10 s)

| Asset (Props/…) | Purpose | Silhouette & key shapes | Tris | Pivot / nodes code relies on |
|---|---|---|---|---|
| `HarborIsland` | The whole lobby ground: reef shelf r132, beach r118, stone cliff rim r110, lawn r104 (top 0.8), ring boardwalk r54–59 (top 1.1), inner lawn r50 (top 1.2) | One lathe profile split into material bands: wide turquoise reef lip → soft sand slope → chunky cliff band → flat lawn, a raised planked ring and a gently domed inner lawn. Reads as a round "festival plate" from kite height | ≤1,600 | Pivot = (0,0,0) world origin, sea level −5. Parts `reef`, `beach`, `cliff`, `lawn`, `ring_curb`, `ring_boardwalk`, `inner_lawn` |
| `LanternPost` | Shared festival light: plaza, pier, decks, world islands, cove | Slim cedar post, stepped stone foot, brass bracket, paper lantern hanging under a little pagoda cap. 7 studs tall | ≤300 | Base centre. `glow_lantern` (PointLight is added by code) |
| `SpawnPlazaDeck` | Round spawn plaza at (0,·,38) | Diameter 25 (r 12.5) pale-stone disc with a gold inlay ring, 8 kite-motif tiles and a raised centre medallion where players appear | ≤700 | Base centre; top surface = 0.6 above pivot. `glow_medallion` |
| `Leaderboard` | 2× boards (cash / altitude) | Two cedar legs, a 12.4×9 dark board with a pagoda roof crest, bunting knobs. The `screen` part is a flat slab so the SurfaceGui sits on its front face | ≤400 | Base centre, board faces −Z. Parts `screen` (front = −Z), `glow_crest` (code tints it) |
| `SkyLighthouse` (rework) | SE landmark, visible from all heights | Same silhouette, trimmed to ≤ 1,900 tris (fewer segments on the tower and gallery rails) | ≤1,900 | Unchanged; code adds `LighthouseBeacon` |

## P1b — Lobby set pieces

| Asset | Purpose | Silhouette & key shapes | Tris | Pivot / nodes |
|---|---|---|---|---|
| `PathKit_Avenue` | 10-wide cobble avenue, 20-stud tile with cedar edging | Long flat slab, raised timber kerbs, faint cobble bevel rows | ≤200 | Tile centre, long axis = Sculta Y |
| `PathKit_Spur` | 6-wide plank spur to each Pet Yard | Plank boardwalk tile, 10 long | ≤150 | TOP centre |
| `FestivalGarland_Short` / `_Long` | Lantern and bunting strings (24 / 60 stud spans) | Sagging rope catenary with alternating triangle pennants and round lanterns | ≤600 each | End A at origin, end B at +X span. `glow_lanterns` |
| `LaunchPedestal` | Kite launch pedestal at plaza centre | Diameter 7 (r 3.5) octagonal brass-trimmed stone drum with a spinning-kite emblem | ≤500 | Base centre. `glow_ring`, `glow_emblem` |
| `Bollard`, `Windsock`, `KiteRack` | Plaza decor | Carved stone mushroom bollard · striped red/white windsock on a mast · A-frame rack holding 3 patang kites | ≤200 / ≤400 / ≤700 | Base centre, front −Z. Windsock `sock` part pivots at the mast ring |
| `HarborDecor_TreeA` / `TreeB` | Coastal trees (also backdrop trees) | A = leaning palm-like trunk with chunky leaf clusters · B = round canopy fig | ≤600 each | Base of trunk |
| `HarborDecor_FlowerPatch`, `_Bench`, `_Barrel`, `_Crate`, `_RopeCoil` | Clutter | Chunky, slightly oversized for readability | ≤300 each | Base centre, Bench seat faces −Z |
| `RockKit_A/B/C` | Cliff rocks, beach boulders, sky rocks (recoloured per biome) | Faceted low-poly boulders: A squat, B tall shard, C cluster; optional `glow_crack` part on C | ≤700 each | Base centre; C has `glow_crack` |
| `PetYard` | One of 8 pet yards (23×21) | Grass floor, pastel picket fence with a gap at the +Z (inward) side, lean-to shelter, bowls, sign post, collector pad | ≤1,600 | Floor centre, inward = +Z local (as `buildPen`). Parts `yard_floor`, `collector` (Touched), `sign` (SurfaceGui), `glow_collector` |
| `PierSegment` | Straight timber pier tile (portal pier, fishing dock) | Plank deck on round piles with rope rail posts, 12 wide × 10.5 long | ≤400 | Deck-top centre |
| `PierDeckIslet` | Round portal deck (r27) on a rocky islet | Plank disc with a stone ring, rocky base reaching into the water | ≤1,400 | Deck-top centre |
| `TrainingDeckPlatform` | South wind-training deck with banner arch | Long timber deck, railings, arch with a wind-swirl emblem | ≤1,400 | Deck-top centre, arch faces −Z |
| `LighthouseHeadland`, `Footbridge` | Lighthouse base and curved bridge | Rocky headland mound · humped plank bridge with rope rails | ≤900 / ≤700 | Top centre (z=0) / bridge start |
| `HarborGazebo`, `KiteSkiff` | Cove gazebo and moored boat | Hexagonal teal-roofed gazebo · small skiff with a kite sail | ≤1,200 / ≤700 | Base centre / waterline centre |

## P2 — Flight & sky

| Asset | Purpose | Silhouette & key shapes | Tris | Pivot / nodes |
|---|---|---|---|---|
| `Kites/StarterKite` (rework) | Player kite, skinned via texture | Classic patang diamond with a bamboo spine and bow, 1 sail mesh + spars + tail fin | < 250 | Centre of the sail; `sail` faces +Z camera; `bridle` (string attach) and `tail` (Trail attach) parts |
| `Kites/StormSovereign` (rework) | Prestige kite | Swept storm-diamond with lightning-edged sail | < 250 | Same nodes as StarterKite |
| `BoostHoop` | Golden boost ring | Thick torus with 4 kite-ribbon tabs, `glow_ring` | ≤500 | Ring centre, axis = Sculta Z (horizontal climb-through) |
| `CloudPuff_A/B/C` | Corridor clouds (translucent) | Lumpy faceted cumulus blobs, flat-ish bottoms | ≤250 each | Centre |
| `CatchCharm` | Caught-pet bead on the string | Faceted gem bead with a tiny ribbon | ≤100 | Centre, `glow_gem` (code tints by rarity) |
| `BreezeIsland` / `CloudIsland` / `StormIsland` / `AuroraIsland` | World launch islands 2–5 (replace procedural `buildWorldIsland` decks; keep Studio `SkyIslands` corridor monuments until dedicated large-scale Sculta monument replacements ship) | Spacious terraced deck (`r ≈ 29–32`, open North launch lane + open South portal bay) over 4 distinct multi-tier stepped rock undersides: sunlit terracotta + windmills (`inst` `rotor_L/R`) + trees + waterfall / bright stepped marble + rounded clouds + twin flank colonnades + waterfall / dark basalt battlements + twin lightning towers / violet dais + twin `StarlightArc`s + hexagonal crystal clusters | ≤2,000 each | Deck-top centre. `launch_pad`, `glow_pad`, `glow_lanterns`; return portal = `WorldPortalArch` clone at (0, −18) |
| `SteppingIslet_Meadow/Marble/Obsidian` | 11 islets along the climb | Small floating rock with themed cap (grass tuft / marble slab / obsidian shards) | ≤500 each | Top centre |

## P3 — Pets (Creatures/…, 500–1,500 tris, `body` centred at origin, `wing_L/R` hinges)

| Rework | New for launch | First Saturday |
|---|---|---|
| `Pigeon`, `PuffSheep`, `StormDragon` (→ ≤1,500) | `LostBalloon`, `GoldenPigeon`, `PaperFinch`, `SeedSprite`, `KiteSpirit`, `CloudRay`, `SkyWhalelet`, `RainImp`, `ThunderEel` | `GlowJelly`, `AuroraMoth`, `PrismFox` |

Each creature: chunky toy-like silhouette readable at 40+ studs, one emissive `glow_eyes`,
rarity tier shown by a crest or tail shape, not only colour.

## P4 — Background (Props/…)

`MountainRing_A/B`, `SeaStack`, `SkyBastion_A/B`, `Waterfall`, `KiteBuoyTower`, `SkyDirigible`
(`propeller`), `StoneAqueduct`, `Windmill` (`rotor`), `WindTurbineRing` (`rotor`), `SkyToriiGate`,
`GoldenBellShrine`, `MarbleColonnade`, `BrassObservatory`, `TeslaRelayGate`, `WreckedSkySkiff`,
`CelestialAstrolabe` (`ring_1..3`), `RotatingStarGate` (`ring`), `PrismCrystalArch`,
`CrownMonolith`. All ≤2,000 tris, base-centre pivot, low-detail bold silhouettes (seen at
200–800 studs), and moving parts rotate about their local origin.

## Retired under decision B
`Props/RooftopPad`, `Workspace.RooftopPad`, `RooftopCity` (DEV place), `Baseplate`, the default
`SpawnLocation`. Keep `SkyIslands` corridor monuments until dedicated large-scale Sculta monument replacements are approved.
