# Changelog

All notable changes to **PolyBreach** (Godot 4.7.2) are documented here.

---

## [Unreleased]

### Desert Biome & Polytopia-Style Map Generator
- **Desert terrain tiles integrated (`72×96`, `bot=94`):** Added `desert_2..3.png`, `desert_forest_0..1.png`, `desert_mountain_0..1.png`, `desert_quicksand_0.png`, `desert_void_0.png`, and `desert_beach_0..3.png` to `assets/sprites/tiles/` (and `proposed_desert_biome/`), wired across `CombatMath.gd`, `MovementResolver.gd`, `GameState.gd`, `DisplacementResolver.gd`, `TurnManager.gd`, `BoardView.gd`, `TilePreviewCard.gd`, and `DebugMenu.gd`.
- **Desert beach water & orientation fixes:** Recolored `desert_beach_0..3.png` water from turquoise to azure (`205.5°` hue) matching `water_0.png` and `beach_0..3.png` (baked into `shift_water_to_azure()` in [build_proposed_desert_tiles.py](tools/art_gen/build_proposed_desert_tiles.py)); added `_get_beach_dir()` in [TilePreviewCard.gd](src/ui/TilePreviewCard.gd) so previews orient toward adjacent water; closed the dry cliff edge at `(13, 18)` in [ScenarioFactory.gd](src/sim/ScenarioFactory.gd).
- **Updated desert forest tiles:** Replaced [desert_forest_0.png](assets/sprites/tiles/desert_forest_0.png) with the uploaded oasis tile and [desert_forest_1.png](assets/sprites/tiles/desert_forest_1.png) with the middle dense acacia scrub tile via [import_uploaded_desert_forest.py](tools/art_gen/import_uploaded_desert_forest.py).
- **Desert natural resources with unified IDs:** Created [resource_date_palm.png](assets/sprites/tiles/resource_date_palm.png), [resource_spice.png](assets/sprites/tiles/resource_spice.png), and [resource_camel.png](assets/sprites/tiles/resource_camel.png) via [import_desert_resources.py](tools/art_gen/import_desert_resources.py). Kept gameplay IDs/names unified (`fruit`, `crop`, `animal`, `ore`, `fish`) and added `TileDataSim.is_desert_terrain()` / `get_resource_sprite_key()` in [TileDataSim.gd](src/sim/TileDataSim.gd) so desert tiles automatically render desert sprites in [BoardView.gd](src/view/BoardView.gd) and [TilePreviewCard.gd](src/ui/TilePreviewCard.gd). Updated [buildings.json](data/buildings.json) (`farm` on `field`/`desert`, `mine` on `mountain`/`desert_mountain`).
- ***Polytopia*-style procedural map generator ([MapGenerator.gd](src/sim/MapGenerator.gd)):** Replaced noisy random biome/puddle scattering with map-size-scaled smooth 2D value noise (`_fbm`), random water archetypes (`archipelago`, `continents`, `lakes`), cellular puddle cleanup, contiguous **Forest** and **Desert** regions with a smooth meadow/oasis transition belt, auto-biome coastlines (`beach` / `desert_beach`), biome-matched starting rings, and coastal `fish` density so Ports & Ships matter on every map size (`14×14` to `30×30`).
- **Debug Gallery Zone D:** Expanded `ScenarioFactory.create_debug_gallery()` to `14×21` showcasing an organic Forest ↔ Desert biome merge, desert coastline, and desert resource overlays.
- Re-verified: **101/101** simulation tests passed ([test_runner.gd](tests/test_runner.gd)), **0** scene smoke test failures ([TestScenes.tscn](tests/TestScenes.tscn)).

### Combat, Capture & Relics
- **Move-before-attack rule:** Updated `UnitSim.can_move()` in [UnitSim.gd](src/sim/UnitSim.gd) so units can no longer move after attacking or acting (including Riders by default).
- **Added Skirmisher's Sigil relic** (`skirmishers_sigil`, passive Hit & Run — 1× post-attack move per turn) in [relics.json](data/relics.json), [UnitSim.gd](src/sim/UnitSim.gd), [TurnManager.gd](src/sim/TurnManager.gd), [SelectionPanel.gd](src/ui/SelectionPanel.gd), and [DebugMenu.gd](src/ui/DebugMenu.gd).
  - Created [skirmishers_sigil.png](assets/sprites/relics/skirmishers_sigil.png) (`40×40`) and [ancient_armory_skirmishers_sigil.png](assets/sprites/structures/ancient_armory_skirmishers_sigil.png) (`144×192`, emerald pedestal glow) via [import_uploaded_skirmisher.py](tools/art_gen/import_uploaded_skirmisher.py).
- **Opt-in standard attacks:** Selecting a unit now shows only reachable move tiles by default; added an **⚔ Attack** toggle button in [SelectionPanel.gd](src/ui/SelectionPanel.gd) (with target count and `[AIMING]` state) wired to `action_mode == "attack"` in [MainGame.gd](src/view/MainGame.gd).
- **Auto-capture villages & enemy cities:** Neutral villages and enemy cities now automatically capture at the start of the surviving unit's next turn (`_auto_capture_held_sites()` in [TurnManager.gd](src/sim/TurnManager.gd)), replacing the manual Capture button with a siege status plaque in [SelectionPanel.gd](src/ui/SelectionPanel.gd). Claims on Ruins remain manual.
  - Added 7 animated 4-frame **burning city siege sheets** (`city_l1`–`city_l4`, `city_l3_walled`–`city_l5_walled`) via [import_burning_cities.py](tools/art_gen/import_burning_cities.py) with dirt cliffs and outer grass rims stripped so they sit flat on any ground tile.
  - Rendered besieged sites on a dedicated lightweight `_siege_layer` at `6 Hz` in [BoardView.gd](src/view/BoardView.gd) to avoid rebuilding `_static_layer` every flame tick.

### Watercraft, Structures & UI Polish
- **Added 4 watercraft 4-direction sprite strips** (`raft`, `scout_ship`, `rammer_ship`, `bomber_ship`, `256×64` in game order `SW`/`SE`/`NW`/`NE`) via [import_uploaded_ships.py](tools/art_gen/import_uploaded_ships.py) and wired tech-tiered ship rendering with gentle water bob in [BoardView.gd](src/view/BoardView.gd).
- Replaced **Lumber Hut** (`lumber_hut.png`, scaled down to `78×65`) and replaced **Abandoned Foundry** (`abandoned_foundry.png`, `104×80`) with **Sunken Barracks** (display name updated in [ruins.json](data/ruins.json), buffs/description unchanged) via [import_lumber_and_barracks.py](tools/art_gen/import_lumber_and_barracks.py).
- **Borderless fullscreen & wider sidebar:** Set `window/size/mode=3` in [project.godot](project.godot); widened `SelectionPanel` to `370 px` ([MainGame.gd](src/view/MainGame.gd), [SelectionPanel.gd](src/ui/SelectionPanel.gd)), disabled horizontal scrolling, and enabled button word-wrapping.
- **Crop tile building fix:** Added `check_cost` to `EconomySystem.can_build()` in [EconomySystem.gd](src/sim/EconomySystem.gd) (blocking `firebreak_trench`/`oil_moat` over unharvested `crop` tiles) and updated [SelectionPanel.gd](src/ui/SelectionPanel.gd) to list resource-matching buildings (`Farm` on `crop`, `Mine` on `ore`) first, disabled with visible Star cost when unaffordable.
- Re-verified: **81/81** simulation tests passed ([test_runner.gd](tests/test_runner.gd)), **0** scene smoke test failures ([TestScenes.tscn](tests/TestScenes.tscn)).

### UI Layout Overhaul, Mob Attack Animations & Polish
- **Open-map HUD layout overhaul:** Replaced the full-height right sidebar with the bottom-left [UnitActionDock.gd](src/ui/UnitActionDock.gd) (large unit/mob sprite + stats + horizontal action row + compact A/B upgrades) and bottom-right [TilePreviewCard.gd](src/ui/TilePreviewCard.gd) (live layered isometric tile diorama preview + description + compact build/harvest/train actions).
- **Collapsible Chronicle drawer:** Stacked Chronicle above `UnitActionDock` inside a bottom-left `VBoxContainer` (`GROW_DIRECTION_BEGIN`) to prevent overlap, and added a sliding `◀`/`▶` chevron toggle tab in [MainGame.gd](src/view/MainGame.gd).
- **HP text Z-order & city banner spacing:** Raised `_ui_badge_layer.z_index = 2` (and `vfx_layer.z_index = 5`) so HP bars/text render above selection diamond outlines; nudged occupied city banners down (`y_off = 20.0`) in [BoardView.gd](src/view/BoardView.gd).
- **Curved brown dirt roads:** Rebuilt `_draw_auto_road()` in [BoardView.gd](src/view/BoardView.gd) with warm packed-earth brown tones, scattered soil/pebble speckles, and quadratic Bézier ribbons for smooth corners and flaring fork splits.
- **Flat red attack chevrons & mob push/pull previews:** Imported [attack_arrow_4dir.png](assets/sprites/vfx/attack_arrow_4dir.png) (`144×24`, `0.72×` scale, `0.75` alpha) via [import_uploaded_attack_arrows.py](tools/art_gen/import_uploaded_attack_arrows.py); removed the floating `!` warning triangle; added flat yellow isometric push/pull seam arrows when selecting `dire_boar`, `goblin_sapper`, `stone_troll`, or `chain_wraith` in [OverlayView.gd](src/view/OverlayView.gd).
- **Mob `6×4` attack animations & idle-to-attack scale audit:**
  - Added [cinder_dragon_attack.png](assets/sprites/mobs/cinder_dragon_attack.png) (`504×304`, `84×76` cells), [chain_wraith_attack.png](assets/sprites/mobs/chain_wraith_attack.png) (`480×256`, `80×64` cells), [goblin_sapper_attack.png](assets/sprites/mobs/goblin_sapper_attack.png) (`384×256`), and [dire_boar_attack.png](assets/sprites/mobs/dire_boar_attack.png) (`384×256`).
  - Rescaled `chain_wraith_attack.png` (+18% body height match) and `cinder_dragon_attack.png` (+7% body height match), and aligned `flame_imp_attack.png` onto `64×64` cells (`bot=61`) to match idle baselines.
- **Bug fixes:** Added `btn.focus_mode = Control.FOCUS_NONE` in `UiTheme.style_button()` ([UiTheme.gd](src/ui/UiTheme.gd)) so `Space` (End Turn) never re-triggers the Turn Speed button. Called `_pickup_relic()` on melee kill auto-advance in [TurnManager.gd](src/sim/TurnManager.gd) (regression test added in [test_runner.gd](tests/test_runner.gd)).

### Attack Ranges, Frozen VFX, Attack Order & Bug Fixes
- **Full attack & ability range tiles:** Added `MovementResolver.get_standard_attack_range_tiles()` and `AbilityResolver.get_ability_range_tiles()` so clicking **⚔ Attack** or any Relic/special ability (including Mystic's **Void Pull** and **Frost Sigil**) displays all revealed tiles in range (soft fill on empty/invalid tiles, bright pulsing on valid/hostile targets) while keeping clicks, previews, and execution scoped to valid targets ([MovementResolver.gd](src/sim/MovementResolver.gd), [AbilityResolver.gd](src/sim/AbilityResolver.gd), [SelectionPanel.gd](src/ui/SelectionPanel.gd), [MainGame.gd](src/view/MainGame.gd), [OverlayView.gd](src/view/OverlayView.gd)).
- **4-direction crystal ice block overlay:** Imported [unit_frozen_4dir.png](assets/sprites/vfx/unit_frozen_4dir.png) (`256×64`, `SW`/`SE`/`NW`/`NE`, translucent interior with crisp dark-blue outline) via [import_uploaded_frozen.py](tools/art_gen/import_uploaded_frozen.py) and replaced the placeholder cyan rectangle on frozen units/mobs in [BoardView.gd](src/view/BoardView.gd).
- **Hide telegraphs on frozen units:** Skipped telegraph rendering when `u.frozen` is true in [OverlayView.gd](src/view/OverlayView.gd).
- **Attack Order toggle (`⚔ Order`):** Hidden by default; added an **⚔ Order** toggle button in the top HUD bar of [MainGame.gd](src/view/MainGame.gd) (auto-turns off when clicking any tile/unit or pressing `Esc`). Removed the old floating head medallion and rendered the bold outlined red priority number centered on the attacking mob when ON ([OverlayView.gd](src/view/OverlayView.gd)).
- **Brighter HP numbers:** Switched unit HP text below the HP bar in [BoardView.gd](src/view/BoardView.gd) to `9 px` pure white (`Color.WHITE`) with a solid dark outline.
- **Enemy city debug controls:** Added `Owner: T#`, **Give City to Enemy**, and **Found Enemy City Here** to the Cities tab in [DebugMenu.gd](src/ui/DebugMenu.gd).
- **Bug fixes:** Cleared `t.resource = ""` when replacing `water`/`void` inside capital starting rings in [MapGenerator.gd](src/sim/MapGenerator.gd) (prevents fish spawning on land; regression assertion added in [test_runner.gd](tests/test_runner.gd)). Fixed mixed-indentation parser error at line 623 of [MainGame.gd](src/view/MainGame.gd).

### Units, Mobs & Attack Animations
- Replaced **all 9 playable units** (`warrior`, `scout`, `rider`, `archer`, `defender`, `swordsman`, `mortar`, `mystic`, `titan`) across all 4 factions (`blue`, `red`, `amber`, `teal`) with crisp 4-direction idle strips (`*_4dir.png`), thumbnails (`*_front.png`, `*_back.png`), and dedicated **6×4 attack animation sheets** (`*_attack.png`).
  - Added importers: [import_uploaded_attacks.py](tools/art_gen/import_uploaded_attacks.py) (`defender`, `warrior`), [import_uploaded_titan.py](tools/art_gen/import_uploaded_titan.py), [import_uploaded_rider.py](tools/art_gen/import_uploaded_rider.py), [import_uploaded_mystic.py](tools/art_gen/import_uploaded_mystic.py), and [import_uploaded_batch_units.py](tools/art_gen/import_uploaded_batch_units.py) (`archer`, `mortar`, `swordsman`), plus updated `scout`.
  - Fixed flipped source frames (`rider` Row 0 Col 2, `mystic` Row 2 Col 5, `swordsman` Row 2 Col 5, `scout` Row 2 Col 5), cleared enclosed white gaps on `titan`, and matched `titan_attack.png` scale to `TITAN_STRIP_SCALE` (`0.68`) in [BoardView.gd](src/view/BoardView.gd).
- Switched `warrior` and `flame_imp` idle/walk rendering from continuous 6×12 animated sheets to static `*_4dir.png` strips (keeping only the 4-direction attack rows as `*_attack.png`). Moved the original full `*_sheet.png` files into `references/sprite_sheets/`.
- Replaced **Chain Wraith** (`chain_wraith_4dir.png`, `chain_wraith.png`) and **Cinder Dragon** (`cinder_dragon_4dir.png`, `cinder_dragon.png`) with new 4-direction pixel-art sprites.
- Added **flying projectile VFX & deferred impacts** via [VfxLayer.gd](src/view/VfxLayer.gd), [BoardView.gd](src/view/BoardView.gd), [TurnManager.gd](src/sim/TurnManager.gd), [AbilityResolver.gd](src/sim/AbilityResolver.gd), and [MainGame.gd](src/view/MainGame.gd):
  - **Archer** fires [arrow_4dir.png](assets/sprites/vfx/arrow_4dir.png) (flat `0.42s` at 1 tile; parabolic arc `0.58–0.85s` with tangent pitch rotation at 2+ tiles; fiery tint for **Ember Arrow**).
  - **Mortar** fires [cannonball.png](assets/sprites/vfx/cannonball.png) (high parabolic lob with gliding shadow + impact ring, including **Shock Shell**).
  - **Deferred projectile impact:** Visual damage, HP drops, knockback, death removal, popups, SFX, and Victory modal wait until the arrow/cannonball physically lands (`_impact_holds` in `BoardView.gd`, `projectile_impacted` signal in `VfxLayer.gd`).
  - **Melee kill auto-advance:** Plays the full attack animation on the original tile first (`0.50s`), then smoothly slides onto the defeated enemy's tile (`0.28s`).
- Updated `archer_attack.png`, `mystic_attack.png`, and `mortar_attack.png` across all 4 factions to projectile-free attack sheets.
- Fixed crash in [MainGame.gd](src/view/MainGame.gd) (`ev.target_unit_id` → `ev.target_id`).

### Terrain, Structures & Map Rendering
- Added **6 seamless Field variants** (`field_0.png`–`field_5.png`) via [build_seamless_fields.py](tools/art_gen/build_seamless_fields.py) with weighted spatial hashing in [BoardView.gd](src/view/BoardView.gd) so grass blends organically with rare pebble accents (`~7%`).
- Replaced both **Burning Forest** frames (`burning_forest_0.png`, `burning_forest_1.png`) via [import_uploaded_burning_forest.py](tools/art_gen/import_uploaded_burning_forest.py) aligned pixel-for-pixel with `field_0.png` and `forest_0.png`.
- Fixed **Burning Forest clipping** over southern tiles/borders/buildings by moving its 3 Hz frame toggle inside `_static_layer` in exact diagonal painter order ([BoardView.gd](src/view/BoardView.gd)).
- Replaced all **Cities** with 8 rebuilt sprites (`city_l1`–`city_l5`, plus `city_l3_walled`–`city_l5_walled`) via [import_uploaded_cities.py](tools/art_gen/import_uploaded_cities.py). Removed the separate `city_wall.png` overlay and updated [BoardView.gd](src/view/BoardView.gd), [SelectionPanel.gd](src/ui/SelectionPanel.gd), [DebugMenu.gd](src/ui/DebugMenu.gd), and [fit_structures_to_tile.py](tools/art_gen/fit_structures_to_tile.py).
- Replaced static `road.png` with **procedural auto-connecting isometric roads** in [BoardView.gd](src/view/BoardView.gd) that automatically connect and straighten between adjacent roads, causeways, cities, villages, ports, and war harbors. Removed `road.png` from assets and the Preview Gallery.
- Upgraded **City Borders** to a depth-sorted translucent vertical wall (`15 px` tall) in [BoardView.gd](src/view/BoardView.gd) — back edges draw before tiles/mountains, front edges draw after tiles and occlude behind southern tiles.
- Upgraded all **6 Relics** to crisp `40×40` gothic diamond icons (`assets/sprites/relics/*.png`), rendered in a `20×20` on-board footprint.
- Added **6 relic-specific Ancient Armory shrines** (`ancient_armory_<relic>.png`) via [import_uploaded_armories.py](tools/art_gen/import_uploaded_armories.py), auto-selected in [BoardView.gd](src/view/BoardView.gd) and listed in [DebugMenu.gd](src/ui/DebugMenu.gd).
- Replaced **Forgotten Vault** (`forgotten_vault.png`) with the new mossy stone dome tomb sprite, and updated **Abandoned Foundry** (`abandoned_foundry.png`), compact **Sawmill** (`sawmill.png`, `80×81`), compact **Forge** (`forge.png`, `77×82`), and smaller **Scholar's Obelisk** (`scholars_obelisk.png`, `61×87`).
- Fixed **Farm** (`farm.png`) overflowing its tile diamond via [fix_farm_bounds.py](tools/art_gen/fix_farm_bounds.py) (repositioned all 4 components cleanly inside `(46, 75, 113, 140)`).
- Added **4-direction auto-orienting Port** (`port_0.png`–`port_3.png`, updated `port.png`) via [import_uploaded_port.py](tools/art_gen/import_uploaded_port.py) and `_get_port_dir_variant()` in [BoardView.gd](src/view/BoardView.gd) so piers automatically face water from beaches and anchor to shore from water tiles.
- Resized **Overwatch Tower** (`overwatch_tower.png`, `78×120` → `57×88`) and **Watchpost** (`watchpost.png`, `77×106` → `60×82`) via [resize_towers.py](tools/art_gen/resize_towers.py) so neither blocks cities behind it.
- Replaced **Fruit** resource (`resource_fruit.png`) with the new berry-bush trio via [import_uploaded_fruit.py](tools/art_gen/import_uploaded_fruit.py) (`86×47`, pixel-aligned with the previous placement).
- Upgraded **Water** to a **4-frame animated sheet** (`water_0.png`–`water_3.png`) via [import_uploaded_water.py](tools/art_gen/import_uploaded_water.py), cycling at `2.2 Hz` on `_static_layer` in [BoardView.gd](src/view/BoardView.gd) for exact painter-order rendering.
- Added **4-direction Beach auto-orientation** and post-sculpt validation in [MapGenerator.gd](src/sim/MapGenerator.gd) so generated beaches always orthogonally border real `water` tiles (with [BoardView.gd](src/view/BoardView.gd) prioritizing `water` over `ice`/`cracked_ice`).
- Added a **7-frame Fog Clear bursting cloud animation** ([fog_clear_sheet.png](assets/sprites/tiles/fog_clear_sheet.png)) via [import_uploaded_fog_clear.py](tools/art_gen/import_uploaded_fog_clear.py) that plays once whenever fog lifts on newly revealed tiles while keeping `fog_0.png` unchanged on unexplored tiles.

### UI, Readability & Tooling
- Minimized the **Gothic City Banner** in [BoardView.gd](src/view/BoardView.gd) from `78×22 px` down to `38–56×13 px` with full-width `2.5 px` golden population pips, tucked neatly onto the city's own tile so it stops covering tiles below (shifting slightly when a unit stands inside the city).
- Added **2×2 px Move (cyan/white) and Action (gold/crimson) micro-pips** next to the HP bar for the active player's units in [BoardView.gd](src/view/BoardView.gd).
- Fixed **Unclaimed Village** sidebar display in [SelectionPanel.gd](src/ui/SelectionPanel.gd) to show a dedicated village card with `village.png`, coordinates, and capture info (plus Road / Stone Causeway detail lines).
- **Gameplay rules:**
  - **Mountains grant `+1` bonus fog vision** (minimum radius `2`, Scouts `3`) via `GameState.get_effective_vision(u)` in [GameState.gd](src/sim/GameState.gd).
  - **Polytopia village capture rule:** Stepping, advancing, or being pushed onto an unclaimed village records `village_entered_turn = state.turn` ([UnitSim.gd](src/sim/UnitSim.gd), [DisplacementResolver.gd](src/sim/DisplacementResolver.gd), [TurnManager.gd](src/sim/TurnManager.gd)); capture is locked until next turn.
  - **Randomized, balanced spawns:** Replaced hardcoded `(2, 2)` corner starts with `_pick_spawn_anchors()` in [MapGenerator.gd](src/sim/MapGenerator.gd) so the player spawns randomly while keeping reasonable Manhattan distances between tribes.
  - **Added `30 × 30 (Epic)` map size** in [MainMenu.gd](src/ui/MainMenu.gd).
- **Sequential AI & Monster turns + Turn Speed setting:**
  - Split [TribeAI.gd](src/sim/TribeAI.gd), [MobAI.gd](src/sim/MobAI.gd), and [TurnManager.gd](src/sim/TurnManager.gd) into per-unit steppers; added smooth `walk_slide` interpolation in [BoardView.gd](src/view/BoardView.gd).
  - Added persistent **Turn Speed** (`Slow` / `Normal` / `Fast` / `Instant`, saved to `user://settings.cfg`) in both the top HUD bar ([MainGame.gd](src/view/MainGame.gd)) and Main Menu ([MainMenu.gd](src/ui/MainMenu.gd)), with smart fog skip and live camera focus.
- **Redesigned Grimoire Tech Tree** ([TechTreeModal.gd](src/ui/TechTreeModal.gd)) into a dark Gothic symmetrical 5-branch constellation with glowing prerequisite conduits, 25 custom vector sigils, corner cost pills on T1 roots, and a right-hand **Tome Sigil** dossier inspector.
- **Combat previews, fire VFX & *Into the Breach* two-click attacks:**
  - Replaced `"BURN!"` preview text with pixel-art [burn_icon.png](assets/sprites/vfx/burn_icon.png) (`1 px` dark outline, no shadow) via [import_uploaded_burn_icon.py](tools/art_gen/import_uploaded_burn_icon.py) and switched `ember_torch` / `ember_arrow` danger areas from orange to red (`#ff3b47`) in [relics.json](data/relics.json).
  - Added **6-frame animated burning flames** ([unit_burning_sheet.png](assets/sprites/vfx/unit_burning_sheet.png), `8 Hz`) centered on non-fireproof units/mobs standing on burning tiles via [import_uploaded_unit_burn.py](tools/art_gen/import_uploaded_unit_burn.py) and [BoardView.gd](src/view/BoardView.gd).
  - **Centered Gothic damage numbers & click-to-reveal** ([OverlayView.gd](src/view/OverlayView.gd)): unselected mobs hide damage numbers; clicking a mob or aiming/arming a player attack displays a bold outlined golden Gothic damage number (`UiTheme.font_display()`, `22 px`, crimson on lethal) dead-center on the target tile (paired cleanly with `burn_icon.png` when both apply).
  - **Two-click attack confirmation** ([MainGame.gd](src/view/MainGame.gd), [OverlayView.gd](src/view/OverlayView.gd)): 1st click arms/locks the target preview (`armed_target_cell`); 2nd click executes the standard attack or Relic/ability.
  - **Flat 2:1 isometric yellow seam arrows** ([move_arrow_4dir.png](assets/sprites/vfx/move_arrow_4dir.png), `144×24`, `SE`/`SW`/`NW`/`NE`) via [import_uploaded_push_arrows.py](tools/art_gen/import_uploaded_push_arrows.py): static, straddling the exact seam between pushed/pulled tiles (shown whether occupied or empty); removed amber redirect boxes and `SHIFTED!`/`SAVED!`/`KO!`/`BUMP`/`LETHAL!` text pills; skipped the caster's own leap displacement (fixes the extra center arrow on **Judgment Drop**).
- Moved all **41 PNG QA previews** (`82` files including `.import` sidecars) out of `tools/art_gen/` into `temp/art_previews/` and redirected this session's art scripts there.
- Added [.gitignore](.gitignore) configured for Godot 4, Python art scripts, temporary files, and OS/editor files.
- Re-verified: **50/50** simulation tests passed ([test_runner.gd](tests/test_runner.gd)), **0** scene smoke test failures ([TestScenes.tscn](tests/TestScenes.tscn)).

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
