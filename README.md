# Kite Game (flyakite)

Roblox game built with [Rojo](https://rojo.space) and [Sculta](https://github.com/wrong-nebula/sculta).

## Docs

- [Hub & Open Decisions](docs/HUB.md)
- [Team Setup Guide (Mac & Windows)](docs/SETUP.md)
- [Game Plan (v4.3)](docs/GAME-PLAN.md)
- [Monetization Playbook](docs/MONETIZATION.md)
- [Roblox Studio & Engine Guide](docs/reference/ROBLOX-STUDIO-GUIDE.md)
- [Archive & Decision Log](docs/ARCHIVE.md)

## Development

1. Install the toolchain: `rokit install`
2. Start syncing: `rojo serve`
3. In Roblox Studio, connect with the Rojo plugin.

## Structure

- `src/shared` → ReplicatedStorage/Shared — types, config, pure utilities
- `src/server` → ServerScriptService/Server — authoritative game systems
- `src/client` → StarterPlayerScripts/Client — rendering, input, UI

## Checks

- Format: `stylua src`
- Lint: `selene src`
