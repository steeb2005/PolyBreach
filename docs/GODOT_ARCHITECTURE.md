# Godot 4.7.2 Technical Architecture

> **Engine Target:** `E:\godot\Godot_v4.7.2-stable_win64.exe` (and `_console.exe` for headless tests)  
> **Language:** GDScript 2.0 (strictly typed)  
> **Rendering:** 2D Pixel-Crisp Isometric (`canvas_items`, nearest-neighbor textures, pixel-snapped transforms)

---

## 1. Architectural Principle: Pure Simulation vs. Godot Presentation

An *Into the Breach* + *Polytopia* hybrid lives or dies on **100% deterministic previews**, **bug-free chain knockback**, and **zero-desync Undo**. Therefore, the codebase is strictly split into two layers:

```
┌────────────────────────────────────────────────────────┐
│  VIEW LAYER (src/view/, src/ui/)                       │
│  - Isometric board renderer, camera, Y-sorted sprites  │
│  - Telegraph arrows, push/bump preview arcs, VFX       │
│  - HUD, City/Unit cards, Tech Tree modal, Audio        │
│  - Reads GameState snapshots; emits PlayerCommand objs │
└─────────────────────────┬──────────────────────────────┘
                          │ Commands & Events
┌─────────────────────────▼──────────────────────────────┐
│  SIMULATION LAYER (src/sim/) — Pure RefCounted GDScript│
│  - Zero Node/SceneTree dependencies                    │
│  - GameState (deep-cloneable, serializable)            │
│  - CombatMath, DisplacementResolver, HazardSystem      │
│  - EconomySystem, TechSystem, TelegraphSystem          │
│  - PreviewEngine (runs real resolver on cloned state!) │
│  - UndoStack (snapshots before non-discovery moves)    │
│  - MobAI & TribeAI (deterministic seeded)              │
└────────────────────────────────────────────────────────┘
```

### Why Clone-Based Live Previews Matter
When the player hovers an attack or Relic target tile, `PreviewEngine` clones `GameState` (~1–2 ms for a 20×20 grid) and executes the **exact same `CommandExecutor`** that commits real turns, collecting a `SimEventLog` (damage, bumps, chains, drown kills, fires lit, telegraphs shifted/cancelled).
- **Result:** It is mathematically impossible for the preview UI to disagree with the actual outcome—even for complex 4-step Void Pull → Bump → Fire → Telegraph Redirect combos!

---

## 2. Project Directory Layout

```text
Turn Based Game/
├── project.godot                  # Godot 4.7.2 config (pixel snap, nearest filter, autoloads)
├── README.md
├── docs/                          # GDD, Art Style Guide, Architecture, Plan
├── references/                    # Original style reference PNGs + generate_art.py
├── tools/
│   └── art_gen/                   # Modular Python PIL sprite & tileset build pipeline
├── data/                          # Data-driven JSON definitions (loaded at boot)
│   ├── units.json                 # 8 playable units + Titan + Star upgrades
│   ├── relics.json                # 6 core Relics + ability parameters
│   ├── techs.json                 # 5 branches × 3 tiers (15 techs)
│   ├── buildings.json             # 9 base + 9 upgraded tile buildings
│   ├── mobs.json                  # 6 neutral map mobs + telegraph profiles
│   └── ruins.json                 # 6 ruin types & rewards
├── assets/
│   ├── sprites/
│   │   ├── tiles/                 # 72×96 isometric terrain & hazard sprites
│   │   ├── units/                 # 34×44 front/back unit sprites per faction
│   │   ├── mobs/                  # Neutral mob sprites
│   │   ├── structures/            # Cities (L1-5 + walls), buildings, ruins
│   │   ├── vfx/                   # Pixel VFX frames (fire, lightning, void, frost, sky)
│   │   └── ui/                    # 16×16 icons, badges, frames
│   └── audio/                     # Procedural/retro SFX (bump, burn, splash, click, fanfare)
├── src/
│   ├── autoload/
│   │   ├── GameData.gd            # Loads & validates JSON tables into typed definitions
│   │   └── AudioManager.gd        # Lightweight SFX player
│   ├── sim/
│   │   ├── GameState.gd           # Root serializable/cloneable match state
│   │   ├── GridMap.gd             # 14×14..20×20 tiles, terrain, hazards, fog, resources
│   │   ├── TileDataSim.gd         # Per-tile terrain, burn_turns, smoke_turns, building, ruin, dropped_relic
│   │   ├── UnitSim.gd             # Unit/Mob stats, HP, XP/Veteran, Relic, upgrades, statuses, telegraph
│   │   ├── CitySim.gd             # Owner, level, pop, border tiles, wall, connected_to_capital
│   │   ├── TribeSim.gd            # Stars, techs, awakening_cap, score, fog_grid
│   │   ├── SimEvent.gd            # Structured animation/preview events (Move, Damage, Bump, Push, Ignite, Drown, TelegraphShift...)
│   │   ├── CombatMath.gd          # Polytopia clash math + ITB flat math
│   │   ├── DisplacementResolver.gd# Step-by-step push/pull, bump damage, drown/void/ice cracks, telegraph shifts
│   │   ├── AbilityResolver.gd     # All 6 Relics + unit-signature actives + Star upgrades
│   │   ├── HazardSystem.gd        # Turn-start burn ticks, fire spread, ash collapse, smoke decay
│   │   ├── EconomySystem.gd       # Star income, tech costs, harvesting, building, city level-ups
│   │   ├── TurnManager.gd         # 4-phase loop controller (Upkeep → Player → Telegraphs → AI)
│   │   ├── PreviewEngine.gd       # Clone-based deterministic hover preview
│   │   ├── UndoManager.gd         # Snapshot stack cleared on discovery/combat/economy commits
│   │   ├── MapGenerator.gd        # Seeded symmetric/fair island & biome generator with Ruins/Mobs
│   │   ├── MobAI.gd               # Neutral mob movement & telegraph target planner
│   │   └── TribeAI.gd             # Rival 4X tribe economy + tactical move/ability evaluator
│   ├── view/
│   │   ├── MainGame.tscn / .gd    # Root match scene coordinating Sim ↔ View ↔ HUD
│   │   ├── IsoGrid.gd             # Exact grid↔screen projection & diamond hit-testing
│   │   ├── BoardView.gd           # Y-sorted terrain, structures, units, shadows, fog
│   │   ├── OverlayView.gd         # Reachable tiles, telegraph arrows, curved push arcs, impact icons
│   │   ├── VfxLayer.gd            # Animated pixel VFX & tweened bump/shake/floating damage numbers
│   │   └── CameraController.gd    # Smooth pan (WASD/drag) + integer pixel zoom (1×–4×)
│   └── ui/
│       ├── MainMenu.tscn / .gd    # Map size (14×14–20×20), mode (Domination/Glory/Perfection), seed, Tutorial/Turn 6 Demo
│       ├── HudOverlay.tscn / .gd  # Top bar (Stars, Income, Turn, Score, Awakening Slots), End Turn, Undo
│       ├── SelectionPanel.gd      # Context card: Unit stats/Relic/Upgrades OR Tile Harvest/Build OR City Train
│       ├── TechTreeModal.tscn/.gd # Interactive 5-branch × 3-tier Polytopia-style radial/column tech tree
│       ├── CityLevelModal.gd      # Binary Level-Up fork chooser (L2–L5)
│       └── VictoryModal.gd        # End-of-match summary & score breakdown
└── tests/
    ├── test_runner.gd             # Headless CLI test runner (`--headless -s tests/test_runner.gd`)
    ├── test_combat_math.gd        # Polytopia & ITB math + Bump edge cases
    ├── test_displacement.gd       # Push/pull chains, drowning, ice shatter, void, telegraph redirect
    ├── test_economy_tech.gd       # Stars, connections, tech formula, Philosophy discount, Awakening caps
    └── test_turn6_scenario.gd     # Automated verification of GDD Section 10 worked Turn 6!
```

---

## 3. Isometric Projection & Accurate Tile Picking (`IsoGrid.gd`)

Locked to `references/generate_art.py` (`W = 72, H = 36, D = 20, PAD = 40`):

```gdscript
const TILE_W: float = 72.0
const TILE_H: float = 36.0
const TILE_D: float = 20.0
const TILE_PAD: float = 40.0

## Returns top-left pixel position of the 72x96 tile sprite
static func grid_to_sprite_origin(cell: Vector2i) -> Vector2:
    return Vector2(
        (cell.x - cell.y) * (TILE_W * 0.5),
        (cell.x + cell.y) * (TILE_H * 0.5)
    )

## Returns pixel center of the tile's diamond top face
static func grid_to_diamond_center(cell: Vector2i) -> Vector2:
    var o := grid_to_sprite_origin(cell)
    return Vector2(o.x + TILE_W * 0.5, o.y + TILE_PAD + TILE_H * 0.5)

## Converts world-space mouse position to exact grid cell on the top diamond plane
static func world_to_grid(world_pos: Vector2) -> Vector2i:
    var wx: float = world_pos.x - TILE_W * 0.5
    var wy: float = world_pos.y - TILE_PAD
    var gx: float = (wx / (TILE_W * 0.5) + wy / (TILE_H * 0.5)) * 0.5
    var gy: float = (wy / (TILE_H * 0.5) - wx / (TILE_W * 0.5)) * 0.5
    return Vector2i(floori(gx), floori(gy))
```

Using the diamond top plane for hit-testing ensures every tile click lands on the exact visible tile top with zero off-by-one drift.

---

## 4. Telegraph Data Model & Displacement Redirect Logic

This is the heart of the *Into the Breach* puzzle feel. Every active telegraph is stored as a typed object on `UnitSim`:

```gdscript
class_name TelegraphIntent
extends RefCounted

enum Kind { DIRECTIONAL_MELEE, DIRECTIONAL_LINE, LOBBED_OFFSET, RADIAL_SLAM, PULL_BEAM }

var priority: int = 1               # Execution order shown on board (1, 2, 3...)
var kind: Kind = Kind.DIRECTIONAL_MELEE
var direction: Vector2i = Vector2i.ZERO  # Unit vector for directional attacks
var offset: Vector2i = Vector2i.ZERO     # Relative offset for lobbed arcs (e.g. (2, 0))
var ability_id: String = ""              # e.g. "beetle_ram", "lobber_arc", "wyrm_scorch"
var cancelled: bool = false              # True when Stunned, Frozen, or inside Smoke
```

**Why relative `direction` / `offset`?**
- When a **Thornback Beetle** (`direction = (1, 0)`) at `(4, 5)` aiming at Sawmill `(5, 5)` is pushed south to `(4, 6)`, its locked `direction` remains `(1, 0)`—so it now automatically aims at `(5, 6)`!
- When a **Bog Lobber** (`offset = (2, 0)`) is shoved 1 tile south, its lobbed landing tile shifts 1 tile south onto its own allies!
- When a unit is **pushed into Smoke**, **Frozen**, or **Stunned**, `cancelled = true` immediately grays out / crosses out its telegraph arrow in both live preview and board state.

---

## 5. Event-Driven Animation Playback

When the player commits a move, attack, or Relic ability:
1. `TurnManager` runs the deterministic command on `GameState` and returns an ordered `Array[SimEvent]` (e.g., `[CastVfx, Damage, PushStep, BumpImpact, IgniteTile, TelegraphUpdated, UnitDied]`).
2. `BoardView` and `VfxLayer` animate those events sequentially (fast, snappy 0.12–0.22s beats with impact hitstop/screen micro-shake) while locking input until playback finishes, then resync sprites to the authoritative `GameState`.
3. In headless unit tests, `View` does not exist—`TurnManager` executes synchronously at thousands of turns per second!

---

## 6. Godot 4.7.2 Project Settings Baseline

- **Viewport:** `1280 × 720` base window, stretch mode `canvas_items`, aspect `expand`
- **Textures:** `rendering/textures/canvas_textures/default_texture_filter = 0` (`Nearest`)
- **Pixel Snap:** `rendering/2d/snap/snap_2d_transforms_to_pixel = true`, `snap_2d_vertices_to_pixel = true`
- **RNG:** Dedicated `RandomNumberGenerator` instance inside `GameState` seeded per match so map generation, fire spread tie-breaks, and AI decisions are 100% reproducible.
