# Changelog

All notable changes to **PolyBreach** (Godot 4.7.2) are documented here.

---

## [Unreleased]

### Art & Sprite Pipeline (In Progress)
- Redid all **31 structure sprites** in `assets/sprites/structures/` at crisp `144×192` (`2×` tile resolution) via [build_structures_hd.py](tools/art_gen/build_structures_hd.py): directly extracted `city_l5`, `city_wall`, `farm`, `lumber_hut`, `village`, and `windmill` from the uploaded reference sheet and rebuilt the remaining 25 structures in true 2:1 isometric projection matched to its sampled limestone/timber/ink palette. Added `_draw_tile_overlay()` in [BoardView.gd](src/view/BoardView.gd) so `144×192` structures render 1:1 at default `2×` zoom, plus QA showcase [structures_showcase.png](tools/art_gen/structures_showcase.png).
- Prepared 4-direction isometric **Warrior** reference sheet (`6×12` animated spritesheet) and generated matching 4-direction 16-bit tactics RPG pixel-art sheets for **Scout**, **Rider**, **Archer**, **Defender**, **Swordsman**, **Mystic**, and **Titan** (with **Mortar** pending retry due to generator capacity).
- Added [process_unit_sheets.py](tools/art_gen/process_unit_sheets.py) to strip backgrounds, align feet, and recolor faction palettes (`blue`, `red`, `amber`, `teal`).
- Updated [UnitSim.gd](src/sim/UnitSim.gd), [TurnManager.gd](src/sim/TurnManager.gd), [AbilityResolver.gd](src/sim/AbilityResolver.gd), [BoardView.gd](src/view/BoardView.gd), and [MainGame.gd](src/view/MainGame.gd) to support 4-direction facing (`SW`, `SE`, `NW`, `NE`), `6×12` animated spritesheets, and lunge/breathing animations on `4dir` strips.

### Documentation & Tooling
- Added [AGENTS.md](AGENTS.md) codebase map, fast task router, PowerShell verification commands, and Godot 4.7 gotchas.
- Added temporary art-redesign checklists in `temp/`:
  - [temp/units_and_monsters.md](temp/units_and_monsters.md) — all 9 playable units and 6 fantasy monsters.
  - [temp/map_assets.md](temp/map_assets.md) — all 62 map PNGs and procedurally drawn map elements.
  - [temp/structures.md](temp/structures.md) — all 31 structure sprites (cities, walls, buildings, roads, trenches, ruins) with full stats/effects.

---

## [0.2.0] — Fantasy Monster Redesign
- Replaced all 6 sci-fi/alien-style neutral monsters with classic medieval-fantasy creatures while preserving all stats, telegraphed attacks, and counterplay:
  - `thornback_beetle` → **Dire Boar** (`dire_boar`) — *Tusk Charge*
  - `cinder_wisp` → **Flame Imp** (`flame_imp`) — *Firebrand*
  - `bog_lobber` → **Goblin Sapper** (`goblin_sapper`) — *Powder Keg*
  - `shard_golem` → **Stone Troll** (`stone_troll`) — *Club Quake*
  - `rift_stalker` → **Chain Wraith** (`chain_wraith`) — *Spectral Hook*
  - `dread_wyrm` → **Cinder Dragon** (`cinder_dragon`) — *Dragon Breath*
- Redrew all 6 monster sprites in [build_assets.py](tools/art_gen/build_assets.py), removed stale PNGs, re-imported into Godot 4.7.2, and updated [mobs.json](data/mobs.json), [ruins.json](data/ruins.json), [MobAI.gd](src/sim/MobAI.gd), [MapGenerator.gd](src/sim/MapGenerator.gd), [ScenarioFactory.gd](src/sim/ScenarioFactory.gd), [DisplacementResolver.gd](src/sim/DisplacementResolver.gd), [BoardView.gd](src/view/BoardView.gd), [MainGame.gd](src/view/MainGame.gd), [MainMenu.gd](src/ui/MainMenu.gd), [test_runner.gd](tests/test_runner.gd), [docs/GDD.md](docs/GDD.md), and [docs/ART_STYLE_GUIDE.md](docs/ART_STYLE_GUIDE.md).
- Re-verified: **50/50** simulation tests passed, **0** scene smoke test failures.

---

## [0.1.0] — Initial Playable Release (Godot 4.7.2)

### Design & Project Setup
- Created [README.md](README.md), [docs/GDD.md](docs/GDD.md), [docs/ART_STYLE_GUIDE.md](docs/ART_STYLE_GUIDE.md), [docs/GODOT_ARCHITECTURE.md](docs/GODOT_ARCHITECTURE.md), and [docs/IMPLEMENTATION_PLAN.md](docs/IMPLEMENTATION_PLAN.md).
- Configured [project.godot](project.godot) for Godot `4.7.2-stable` (GL Compatibility, `NEAREST` texture filter, 2D pixel snap, `AudioManager` autoload).
- Authored JSON data tables in `data/`: `units.json`, `relics.json`, `techs.json`, `buildings.json`, `mobs.json`, and `ruins.json`.
- Built deterministic PIL sprite generator [build_assets.py](tools/art_gen/build_assets.py) extending `references/generate_art.py` (`72×36` isometric blocks, `D=20`, `PAD=40`, `#241c22` ink outline), producing 146 initial sprites and [preview_contact_sheet.png](tools/art_gen/preview_contact_sheet.png).

### Simulation Engine (`src/sim/`)
- Implemented pure `RefCounted` simulation layer (`GameState`, `TileDataSim`, `UnitSim`, `CitySim`, `TribeSim`, `TelegraphIntent`, `SimEvent`).
- Implemented dual combat math ([CombatMath.gd](src/sim/CombatMath.gd)): *Polytopia* health-weighted clash + *Into the Breach* flat special damage & Bump bonuses.
- Implemented [DisplacementResolver.gd](src/sim/DisplacementResolver.gd) (step-by-step push/pull, Mountain/Wall/Unit Bumps, Water drowning, Ice → Cracked Ice → Water shatter, Void erasure, Drop-on-Death Relics, Overwatch Towers).
- Implemented [HazardSystem.gd](src/sim/HazardSystem.gd) (turn-start Burning Forest tick, spread, Ash collapse, Smoke decay).
- Implemented [AbilityResolver.gd](src/sim/AbilityResolver.gd) (6 core Relics + 8 unit signature abilities + A/B Star upgrades) and [MovementResolver.gd](src/sim/MovementResolver.gd).
- Implemented [EconomySystem.gd](src/sim/EconomySystem.gd) and [TurnManager.gd](src/sim/TurnManager.gd) (Stars economy, Trade connections, Markets, City L2–L5 binary forks, 5-branch × 3-tier Tech Tree with `(Tier × Cities) + 4` & Philosophy `-33%`, 6 Ruin types).
- Implemented clone-based [PreviewEngine.gd](src/sim/PreviewEngine.gd), non-discovery [UndoManager.gd](src/sim/UndoManager.gd), [MapGenerator.gd](src/sim/MapGenerator.gd), [ScenarioFactory.gd](src/sim/ScenarioFactory.gd) (Turn 6 Showcase), [MobAI.gd](src/sim/MobAI.gd), and [TribeAI.gd](src/sim/TribeAI.gd).

### View, UI, Audio & Tests
- Built isometric renderer ([IsoGrid.gd](src/view/IsoGrid.gd), [BoardView.gd](src/view/BoardView.gd), [CameraController.gd](src/view/CameraController.gd)), tactical overlay & live telegraph-redirect previews ([OverlayView.gd](src/view/OverlayView.gd)), elemental VFX ([VfxLayer.gd](src/view/VfxLayer.gd)), and procedural WAV SFX ([AudioManager.gd](src/autoload/AudioManager.gd)).
- Built [MainMenu.gd](src/ui/MainMenu.gd), [MainGame.gd](src/view/MainGame.gd), [SelectionPanel.gd](src/ui/SelectionPanel.gd), [TechTreeModal.gd](src/ui/TechTreeModal.gd), [CityLevelModal.gd](src/ui/CityLevelModal.gd), [VictoryModal.gd](src/ui/VictoryModal.gd), and [UiTheme.gd](src/ui/UiTheme.gd).
- Verified with headless simulation & 25-turn AI soak suite ([test_runner.gd](tests/test_runner.gd): **50 passed, 0 failed**) and scene/UI smoke test ([TestScenes.tscn](tests/TestScenes.tscn): **0 failures**).
