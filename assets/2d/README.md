# 2D Art Assets (Kaif — Windows)

All 2D artwork is owned by **Kaif** and uploaded under Roblox Group **Naeva Studios (`4245211`)**.

## Folder Layout & Specs
- `kite-skins/` — `1024×1024` (or `512×512`) PNGs painted over `assets/3d/uv/kite_uv_template.svg`. Nose faces **UP** (`+Y` on canvas); extend colors 12–16 px past UV outline for mipmap bleed.
- `creature-icons/` — `512×512` **100% transparent RGBA PNGs** (clean alpha cutout, **zero opaque background or opaque glow** — locked Bestiary silhouettes tint `ImageColor3 = Color3.new(0, 0, 0)`). Reference Zatch's 4-view renders in `assets/3d/previews/`.
- `store-icons/` — `512×512` PNGs (Game Passes + Dev Products; keep key focal art inside center circular safe zone).
- `hud-icons/` — `256×256` transparent PNGs (HUD buttons, boost pills, weather stamps, plus 1 shared `512×512` seamless high-contrast `Aurora` `ForceField` energy texture).
- `thumbnails/` — `1920×1080` PNGs (5 launch variants for Thumbnail Personalization; keep focal points clear of the bottom overlay strip).
- `game-icon/` — `512×512` PNG (legible at `128×128`).
