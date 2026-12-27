# AGENTS.md — PolyBreach Codebase Map & Fast Lookup Guide

> **Engine:** Godot `4.7.2-stable` (`E:\godot\Godot_v4.7.2-stable_win64.exe` / `Godot_v4.7.2-stable_win64_console.exe`)  
> **Art Generator Python (with Pillow):** `C:\Users\user\AppData\Local\Programs\Python\Python313\python.exe`  
> **Visual Theme:** Medieval high-fantasy 2:1 isometric pixel-art diorama (`references/generate_art.py`), paired with high-contrast neon tactical overlays & pixel VFX. Monsters are **classic fantasy** (not alien/sci-fi).

---

## 1. Fast Task Router ("Where to Look First")

| If you need to... | Open these exact files |
| :--- | :--- |
| **Edit or add a playable unit / Star upgrades** | `data/units.json`, `src/sim/UnitSim.gd`, `src/sim/AbilityResolver.gd`, `tools/art_gen/build_assets.py` |
| **Edit or add a Relic or 1×/turn special ability** | `data/relics.json`, `src/sim/AbilityResolver.gd`, `src/view/VfxLayer.gd`, `tools/art_gen/build_assets.py` |
| **Edit or add a fantasy monster / telegraph** | `data/mobs.json`, `data/ruins.json`, `src/sim/MobAI.gd`, `src/sim/TurnManager.gd`, `src/sim/MapGenerator.gd`, `tools/art_gen/build_assets.py` |
| **Change Polytopia clash or Bump damage math** | `src/sim/CombatMath.gd`, `src/sim/DisplacementResolver.gd` |
| **Change push/pull, drowning, ice shatter, void, fire, smoke** | `src/sim/DisplacementResolver.gd`, `src/sim/HazardSystem.gd` |
| **Change Stars economy, techs, buildings, city level-ups** | `data/techs.json`, `data/buildings.json`, `src/sim/EconomySystem.gd`, `src/ui/TechTreeModal.gd`, `src/ui/CityLevelModal.gd` |
| **Change Ruins or City/Village capture rewards** | `data/ruins.json`, `src/sim/TurnManager.gd` (`claim_ruin_or_capture`) |
| **Change live hover previews or Undo behavior** | `src/sim/PreviewEngine.gd`, `src/sim/UndoManager.gd`, `src/view/OverlayView.gd` |
| **Change map generation or AI behavior** | `src/sim/MapGenerator.gd`, `src/sim/MobAI.gd`, `src/sim/TribeAI.gd` |
| **Change the Turn 6 Showcase Demo** | `src/sim/ScenarioFactory.gd`, `src/view/MainGame.gd` (`_start_match`), `tests/test_runner.gd` |
| **Change isometric projection, board drawing, or camera** | `src/view/IsoGrid.gd`, `src/view/BoardView.gd`, `src/view/CameraController.gd` |
| **Change HUD, unit/tile card, menus, or visual styling** | `src/ui/UiTheme.gd`, `src/ui/SelectionPanel.gd`, `src/ui/MainMenu.gd`, `src/view/MainGame.gd`, `src/ui/VictoryModal.gd` |
| **Change or add procedural SFX** | `src/autoload/AudioManager.gd` |
| **Regenerate sprites / change pixel art** | `tools/art_gen/build_assets.py` → outputs to `assets/sprites/` + `tools/art_gen/preview_contact_sheet.png` |

---

## 2. Full Project Directory Map

### Root & Docs
- `project.godot` — Godot 4.7.2 config (GL Compatibility, `NEAREST` texture filter, 2D pixel snap, `MainMenu.tscn`, `AudioManager` autoload).
- `README.md` — Project overview and doc links.
- `docs/GDD.md` — Full 11-section Game Design Document.
- `docs/ART_STYLE_GUIDE.md` — Palette, `72×36` tile geometry (`D=20, PAD=40`), character/monster/building specs.
- `docs/GODOT_ARCHITECTURE.md` — Simulation/View split, clone-preview pattern, isometric math.
- `docs/IMPLEMENTATION_PLAN.md` — Milestone roadmap (M0–M5).
- `references/` — Original visual target PNGs (`1_terrain_tiles.png`, `2_characters.png`, `3_scale_mockup.png`) and `generate_art.py`.

### Data Tables (`data/` — loaded statically by `GameData`)
- `data/units.json` — 8 playable classes (`warrior`, `scout`, `rider`, `archer`, `defender`, `swordsman`, `mortar`, `mystic`) + `titan`, stats, keywords, veteran traits, A/B Star upgrades.
- `data/relics.json` — 6 core Relics (`ember_torch`, `kinetic_gauntlet`, `storm_conduit`, `void_singularity`, `judgment_crest`, `frost_sigil`) + 8 unit signature abilities.
- `data/mobs.json` — 6 classic fantasy monsters (`dire_boar`, `flame_imp`, `goblin_sapper`, `stone_troll`, `chain_wraith`, `cinder_dragon`).
- `data/techs.json` — 5 branches × 3 tiers (25 techs total).
- `data/buildings.json` — 9 base + 9 upgraded tile buildings.
- `data/ruins.json` — 6 ruin landmarks and their fantasy guards/rewards.

### Core Autoload & Static Registry (`src/autoload/`)
- `src/autoload/GameData.gd` — `class_name GameData` (pure **static** JSON loader; works in both scenes and `-s` headless CLI scripts).
- `src/autoload/AudioManager.gd` — Autoload singleton synthesizing procedural 16-bit WAV SFX (auto-muted in headless mode).

### Pure Simulation Layer (`src/sim/` — Zero SceneTree/Node Dependencies)
- `GameState.gd` — Root deep-cloneable state (`tiles`, `units`, `cities`, `tribes`, `fog`, deterministic seeded RNG).
- `TileDataSim.gd` — Per-tile terrain, burn/smoke timers, resource, building, road/causeway, ruin, dropped relic, city ownership.
- `UnitSim.gd` — Playable unit or neutral monster state, HP/stats, veteran/awakened flags, relic/upgrades, statuses, `TelegraphIntent`.
- `CitySim.gd` — City level, population, wall/workshop/parks, borders, trade link, pending level-up choices.
- `TribeSim.gd` — Stars, unlocked techs, awakening cap, score, fog bitmask, match stats.
- `TelegraphIntent.gd` — Relative `direction` / `offset` telegraph model (`get_target_cells()` automatically reflects pushes!).
- `SimEvent.gd` — Structured event DTO bridging `src/sim/` → `VfxLayer` & combat log.
- `CombatMath.gd` — *Polytopia* health-weighted clash formula + terrain/wall defense bonuses + Bump damage calculation.
- `DisplacementResolver.gd` — Flat damage, step-by-step push/pull, bumps, drowning, void erasure, ice cracking/shattering, fire ignition, Drop-on-Death Relics, Overwatch Towers.
- `HazardSystem.gd` — Turn-start fire tick, Burning Forest spread → Ash collapse, smoke decay.
- `AbilityResolver.gd` — Valid target finder + execution for all 6 Relics, 8 unit signature abilities, and A/B Star upgrades.
- `MovementResolver.gd` — BFS reachable tiles (forest slow, roads, climbing, sailing, ZOC, escape) + standard attack targets.
- `EconomySystem.gd` — Star income, Market bonuses, trade links, tech cost formula `(Tier × Cities) + 4` + Philosophy `-33%`, harvesting, building, city level forks, unit training, upgrades.
- `TurnManager.gd` — 4-phase turn loop (`start_tribe_turn`, `move_unit`, `standard_attack`, `claim_ruin_or_capture`, `recover_or_heal_unit`, `execute_telegraphs`, `check_victory`).
- `PreviewEngine.gd` — Clones `GameState` and runs real resolvers to produce 100% desync-free hover previews.
- `UndoManager.gd` — Snapshot stack for non-discovery Move Undo.
- `MapGenerator.gd` — Seeded `14×14` / `16×16` / `20×20` map builder with Capitals, Villages, Ruins, and fantasy monsters.
- `ScenarioFactory.gd` — Builds the canonical Turn 6 Showcase Scenario.
- `MobAI.gd` — Neutral monster movement & priority-numbered telegraph locking.
- `TribeAI.gd` — Rival 4X tribe AI (city forks, techs, harvesting, buildings, training, movement, relics, clashes).

### Isometric View & Input (`src/view/`)
- `MainGame.tscn` / `MainGame.gd` — Root match scene connecting Sim ↔ View ↔ UI, input handling, keyboard shortcuts, End Turn cycle.
- `IsoGrid.gd` — Exact `72×36` (`D=20, PAD=40`) grid↔screen projection, diamond hit-testing, polygon helpers.
- `BoardView.gd` — Back-to-front diagonal (`c + r`) painter-ordered renderer for terrain, borders, structures, units, HP bars, fog, smoke.
- `OverlayView.gd` — Reachable/attack/ability highlights, dashed neon telegraph arrows, curved push arcs, Bump/Burn/Lethal badges, telegraph redirect previews.
- `VfxLayer.gd` — Pixel-crisp elemental VFX (fire, kinetic, storm lightning, void, judgment beam, frost) + floating text popups.
- `CameraController.gd` — WASD/right-drag pan + `1×–4×` integer zoom + bump screen-shake.

### UI & Modals (`src/ui/`)
- `MainMenu.tscn` / `MainMenu.gd` — Mode selector (Domination, Glory 10k, Perfection 30T, Turn 6 Showcase), grid size, tribe count, seed, 2P Hotseat toggle.
- `UiTheme.gd` — Shared dark-slate/ink/cream `StyleBoxFlat` helpers.
- `SelectionPanel.gd` — Context card for Units (stats, Relic toggle, upgrades, claim/heal), Monsters (telegraph info), Cities (train units), and Tiles (harvest/build/upgrade/terraform).
- `TechTreeModal.gd` — Interactive 5-branch × 3-tier Tech Tree.
- `CityLevelModal.gd` — Binary City Level-Up fork selector (L2–L5+).
- `VictoryModal.gd` — End-of-match score breakdown and rematch controls.

### Assets, Art Tools & Tests
- `tools/art_gen/build_assets.py` — Deterministic PIL generator producing all `assets/sprites/{tiles,units,mobs,structures,relics}/*.png` + `preview_contact_sheet.png`.
- `tests/test_runner.gd` — Headless simulation & 25-turn AI soak test suite (`50` assertions).
- `tests/TestScenes.tscn` / `tests/test_scenes.gd` — Full Godot scene & UI smoke test (boots with autoloads).

---

## 3. Fast Verification & Build Commands (Windows PowerShell)

```powershell
# 1. Regenerate all pixel-art sprites + QA contact sheet
& "C:\Users\user\AppData\Local\Programs\Python\Python313\python.exe" "e:\Slop\Personal Projects\Turn Based Game\tools\art_gen\build_assets.py"

# 2. Import any newly added PNGs or class_name scripts into Godot 4.7.2 (do NOT add --quit with --import)
& "E:\godot\Godot_v4.7.2-stable_win64_console.exe" --headless --path "e:\Slop\Personal Projects\Turn Based Game" --import

# 3. Run pure simulation & AI soak tests (50 assertions, ~2s)
& "E:\godot\Godot_v4.7.2-stable_win64_console.exe" --headless --path "e:\Slop\Personal Projects\Turn Based Game" -s "res://tests/test_runner.gd"

# 4. Run full scene + autoload + hover preview + End Turn smoke test (~2s)
& "E:\godot\Godot_v4.7.2-stable_win64_console.exe" --headless --path "e:\Slop\Personal Projects\Turn Based Game" "res://tests/TestScenes.tscn"

# 5. Launch playable game window
& "E:\godot\Godot_v4.7.2-stable_win64.exe" --path "e:\Slop\Personal Projects\Turn Based Game"
```

---

## 4. Critical Conventions & Gotchas

1. **Keep `src/sim/` 100% pure (`RefCounted`):** Never reference `Node`, `SceneTree`, `AudioManager`, or `BoardView` inside `src/sim/`. Emit `SimEvent` records instead so headless tests and clone-based previews stay instant and deterministic.
2. **GDScript 4.7 Strict Typing Gotchas:**
   - Always type loop variables over inline array literals: `for dir: Vector2i in [Vector2i(1, 0), ...]:` (otherwise `var np := pos + dir` fails type inference).
   - Assign into typed arrays (`Array[String]`) using `.assign([...])`, not `= [...]`.
3. **Standalone `-s` Scripts vs. `.tscn` Scenes:** `godot --headless -s script.gd` does **not** load `[autoload]` singletons (`AudioManager`). Keep `GameData` as a static `class_name` and run UI/scene tests through `res://tests/TestScenes.tscn`.
4. **Art Style Lock:** Keep `W=72, H=36, D=20, PAD=40`, `INK=#241c22`, and `TEXTURE_FILTER_NEAREST`. Always delete stale PNGs and run `--import` when renaming sprites.
