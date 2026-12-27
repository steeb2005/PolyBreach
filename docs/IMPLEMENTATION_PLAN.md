# Phased Implementation Plan

> **Target Engine:** Godot `4.7.2-stable` (`E:\godot\Godot_v4.7.2-stable_win64.exe`)  
> **Build Strategy:** Vertical-slice-first with strict Simulation/View separation and automated headless verification at every milestone.

---

## Milestone Roadmap

### M0 — Project Skeleton, Data Tables & Art Pipeline
- Initialize Godot 4.7.2 `project.godot` with pixel-crisp 2D settings (`NEAREST` filter, pixel snap, `GameData` autoload).
- Create all 6 structured JSON data tables in `data/` (`units.json`, `relics.json`, `techs.json`, `buildings.json`, `mobs.json`, `ruins.json`).
- Build `tools/art_gen/` extending `references/generate_art.py` to generate initial style-locked `1×` PNG assets into `assets/sprites/`:
  - All terrain & hazard tiles (`72×96`): Field, Forest, Burning Forest, Ash, Mountain, Desert, Beach, Ocean, Ice, Cracked Ice, Void Chasm, Fog.
  - All 8 playable units (front/back, faction-tinted), 6 neutral mobs, Cities (L1–L5 + Wall), core buildings, ruins, and UI icons.
- **Verification:** Open art preview sheet to visually confirm exact match to `references/3_scale_mockup.png`; verify Godot 4.7.2 boots cleanly in `--headless` mode and loads all JSON schemas without errors.

### M1 — Pure Core Simulation Engine & Headless Tests (`src/sim/`)
- Implement `GameState`, `GridMap`, `TileDataSim`, `UnitSim`, `CitySim`, `TribeSim`, `SimEvent`.
- Implement `CombatMath` (exact *Polytopia* health-weighted clash + *ITB* flat special math).
- Implement `DisplacementResolver` (step-by-step push/pull, Mountain/Wall/Unit Bump `+1/+2`, Water drown, Ice → Cracked Ice → Water, Void chasm, Anchor/Push-Immune, Telegraph shifting).
- Implement `HazardSystem` (Turn-start Burning tick, 2-turn burn lifecycle, orthogonal fire spread, Ash collapse, Smoke cancellation & decay, Firebreak Trench / Oil Moat).
- Implement `AbilityResolver` (all 6 core Relics + 8 unit signature awakenings + Star upgrades).
- Implement `PreviewEngine` (clone-based hover lookahead) and `UndoManager` (non-discovery move undo).
- **Verification:** Run headless test suite (`Godot_v4.7.2-stable_win64_console.exe --headless -s tests/test_runner.gd`) covering combat math, displacement chains, hazards, and the exact **GDD Section 10 Worked Turn 6 Scenario**.

### M2 — Isometric Board Renderer, Camera & Tactical Overlays (`src/view/`)
- Build `IsoGrid`, `BoardView` (Y-sorted diorama tiles, units, shadows, buildings, fog), `CameraController` (WASD/mouse-drag pan + integer `1×–4×` pixel zoom).
- Build `OverlayView`: reachable move diamonds, attack targets, numbered enemy telegraph badges (`1, 2, 3`), dashed neon-red/amber telegraph arrows, curved cyan push/pull preview arcs, Bump `+1` / Drown / Burn icons, and live telegraph-redirect preview!
- Build `VfxLayer`: pixel-sharp VFX animations for Ember, Kinetic, Storm chain-lightning, Void pull, Judgment sky blade, Frost crystal, plus floating damage popups and bump hit-shake.
- **Verification:** Load the playable **Turn 6 Showcase Scenario** right inside Godot 4.7.2 and confirm full hover preview + execution + Undo works visually.

### M3 — 4X Economy, Cities, Tech Tree & Ruins
- Implement `EconomySystem`: Star income, Trade Connections (Roads/Ports), Market adjacency bonuses, City population & Level 2–5 binary fork choices, Resource harvesting, Tile Buildings + Upgraded Counterparts, Unit Training, and Unit Card Star Upgrades.
- Implement full 5-branch × 3-tier **Tech Tree** (`(Tier × Cities) + 4`, Philosophy `-33%` discount).
- Implement all **6 Ruin types**, **Relic Awakening Cap**, **Reliquary swapping**, and **Drop-on-Death Relic tokens**.
- Build HUD (`HudOverlay`, `SelectionPanel`, `TechTreeModal`, `CityLevelModal`).
- **Verification:** Headless tests for tech cost scaling, trade links, city level-ups, Relic drop-on-death & steal, plus interactive playtest through Turns 1–8.

### M4 — Procedural Map Generator, Neutral Mob AI & Rival Tribe AI
- Implement seeded `MapGenerator` (14×14, 16×16, 20×20) with balanced starting Capitals, natural choke points (Mountains, Forests, Water, Ice/Void pockets), Ruins, and guarded Mob camps.
- Implement `MobAI` (all 6 mobs: Thornback Beetle, Cinder Wisp, Bog Lobber, Shard Golem, Rift Stalker, Dread Wyrm) with crisp telegraph planning and numbered turn-order resolution.
- Implement `TribeAI` (rival 4X tribe managing Stars, harvesting, tech unlocks, city expansion, standard clashes, and Relic abilities).
- **Verification:** Run headless AI-vs-AI soak tests (50 turns across multiple seeds) verifying zero crashes, valid state invariants, and active combat/hazard chains.

### M5 — Victory Modes, Main Menu, Audio & Polish
- Implement `MainMenu` (Mode selector: **Domination**, **Glory 10,000**, **Perfection 30-Turn**, plus **Turn 6 Puzzle Demo**; grid size & map seed).
- Implement `VictoryModal` with detailed score breakdown and rematch/seed replay.
- Add crisp procedural/retro UI & combat SFX (`AudioManager`), turn-phase banner transitions, keyboard shortcuts (`Space`/End Turn, `Z`/Undo, `T`/Tech Tree, `Tab`/Next Ready Unit), and tooltips.
- **Verification:** Full playthrough of all 3 victory modes + Turn 6 Demo, verifying clean UX, readable previews, and zero console errors.

---

## Pre-Build Decisions to Confirm Before M0

Before creating the Godot project and generating assets, please confirm these 4 quick choices (defaults shown are recommended):

1. **Visual Style Priority:** Use the **`references/` isometric pixel-art diorama style** (`72×36` dark-ink pixel blocks + `34×44` pixel sprites from `generate_art.py`) with high-contrast neon/pixel tactical overlays and VFX? *(Recommended — matches your `references/` folder directly.)*
2. **Initial Playable Scope:** Build **Single-Player vs. Rival AI + Neutral Mobs** first (with clean architecture ready for hotseat/online multiplayer later), or include **Local Pass-and-Play (Hotseat) 2P** in M5 as well? *(Recommended: Single-Player + Local Hotseat toggle, since both share the same turn loop!)*
3. **Relic Equipment Rule:** When a unit already has its class signature Awakening and picks up a map Relic (e.g. Warrior picks up *Void Singularity*), should the Relic **replace** its active ability (dropping the old Relic onto the tile) or give the unit a **choice** between its class active and the equipped Relic? *(Recommended: Each Awakened unit holds **1 active Relic/Awakening** at a time—swapping drops the old Relic on the tile or stores it at a Reliquary—keeping the unit card super clean like Into the Breach.)*
4. **Working Title / Window Name:** Keep **`PolyBreach`** as a placeholder title for `project.godot` and menus, or do you already have a title in mind?
