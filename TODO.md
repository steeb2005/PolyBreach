# TODO — PolyBreach

Tracked overhaul list for visuals, UI, and enemy telegraph mechanics.

---

## 1. Redo the UI
- [ ] Redesign overall HUD layout and theme in [UiTheme.gd](src/ui/UiTheme.gd) (cleaner, more cohesive medieval-tactics aesthetic).
- [ ] Redesign top HUD bar in [MainGame.gd](src/view/MainGame.gd) (Stars, Income, Turn, Awakening Slots, quick action buttons).
- [ ] Redesign right-side context card in [SelectionPanel.gd](src/ui/SelectionPanel.gd) (make unit stats, Relic abilities, A/B upgrades, city training, and tile build actions easier to read and act on).
- [ ] Make city unit-training eligibility clearer when a unit occupies the city or the unit cap is full.
- [ ] Add an on-map **city population / level-up indicator** (e.g., *Polytopia*-style pip bar under the city nameplate in [BoardView.gd](src/view/BoardView.gd) showing how much Pop/upgrades remain until the city levels up).
- [ ] Redesign [TechTreeModal.gd](src/ui/TechTreeModal.gd), [CityLevelModal.gd](src/ui/CityLevelModal.gd), [VictoryModal.gd](src/ui/VictoryModal.gd), and [MainMenu.gd](src/ui/MainMenu.gd).
- [ ] Polish bottom-left event log and turn/phase toast banners in [MainGame.gd](src/view/MainGame.gd).

## 2. Change the Sprites (Units & Monsters)
> Reference checklist: [temp/units_and_monsters.md](temp/units_and_monsters.md)

### Playable Units (`assets/sprites/units/{blue,red,amber,teal}/`)
- [ ] **Warrior** (`warrior`) — integrate full `6×12` animated sheet across all 4 factions & verify alignment on tiles.
- [ ] **Scout** (`scout`) — verify generated 4-direction sprite & faction recolors.
- [ ] **Rider** (`rider`) — verify generated 4-direction sprite & faction recolors.
- [ ] **Archer** (`archer`) — verify generated 4-direction sprite & faction recolors.
- [ ] **Defender** (`defender`) — verify generated 4-direction sprite & faction recolors.
- [ ] **Swordsman** (`swordsman`) — verify generated 4-direction sprite & faction recolors.
- [ ] **Mortar** (`mortar`) — finish generating 4-direction sprite sheet & process all 4 factions.
- [ ] **Mystic** (`mystic`) — verify generated 4-direction sprite & faction recolors.
- [ ] **Titan** (`titan`) — verify generated 4-direction sprite & faction recolors.

### Neutral Fantasy Monsters (`assets/sprites/mobs/`)
- [ ] **Dire Boar** (`dire_boar`) — redo sprite to match new tactics RPG art style.
- [ ] **Flame Imp** (`flame_imp`) — redo sprite to match new tactics RPG art style.
- [ ] **Goblin Sapper** (`goblin_sapper`) — redo sprite to match new tactics RPG art style.
- [ ] **Stone Troll** (`stone_troll`) — redo sprite to match new tactics RPG art style.
- [ ] **Chain Wraith** (`chain_wraith`) — redo sprite to match new tactics RPG art style.
- [ ] **Cinder Dragon** (`cinder_dragon`) — redo sprite to match new tactics RPG art style.

## 3. Change Enemy Telegraph Attacks
- [ ] Redesign enemy telegraph visuals and indicators in [OverlayView.gd](src/view/OverlayView.gd) (clearer attack arrows, impact tiles, priority badges, and redirected/cancelled states).
- [ ] Review and update enemy telegraph attack behaviors & rules in [MobAI.gd](src/sim/MobAI.gd), [TelegraphIntent.gd](src/sim/TelegraphIntent.gd), and [TurnManager.gd](src/sim/TurnManager.gd) (`execute_telegraphs`).
- [ ] Decide whether enemies should also telegraph intended movement or remain attack-only.
- [ ] Update monster telegraph definitions in [mobs.json](data/mobs.json) and verify live hover previews in [PreviewEngine.gd](src/sim/PreviewEngine.gd).

## 4. Redo the Tiles
> Reference checklist: [temp/map_assets.md](temp/map_assets.md)

- [ ] Redo core terrain tiles (`field_0..2`, `forest_0..2`, `mountain_0..1`, `desert_0..1`, `beach_0`, `water_0..1`) with **genuinely distinct visual variants** (e.g., plain grass vs. wildflowers vs. pebbles, varied mountain peak silhouettes).
- [ ] **Fix Beach tile (`beach_0.png`)** — redo/align coastal sand-to-water transition.
- [ ] **Fix Fog of War tile (`fog_0.png`)** — redo fog tile look/blending.
- [ ] Redo hazard & state tiles (`burning_forest_0..1`, `ash_0`, `ice_0`, `cracked_ice_0`, `void_0`).
- [ ] **Fix Natural Resource overlays** (`resource_fruit`, `resource_crop`, `resource_animal`, `resource_ore`, `resource_fish`).
- [ ] Redo dropped Relic pickup tokens in `assets/sprites/relics/` (`ember_torch`, `kinetic_gauntlet`, `storm_conduit`, `void_singularity`, `judgment_crest`, `frost_sigil`).

## 5. Redo the Structures
> Reference checklist: [temp/structures.md](temp/structures.md) · QA sheet: [tools/art_gen/structures_showcase.png](tools/art_gen/structures_showcase.png)

- [x] Extract 6 reference-quality structures (`city_l5`, `city_wall`, `farm`, `lumber_hut`, `village`, `windmill`).
- [x] Temporary procedural `144×192` pass for the other 25 structures (working in-game, pending art upgrade).
- [ ] **Replace the 25 procedural structures** (`city_l1`–`city_l4`, `sawmill`, `mine`, `forge`, `port`, `war_harbor`, `market`, `grand_exchange`, `watchpost`, `overwatch_tower`, `reliquary`, `grand_shrine`, `road`, `stone_causeway`, `firebreak_trench`, `oil_moat`, and all 6 ruins) with hand-drawn / generated art matching the `windmill` reference style.
- [ ] **Fix City + City Wall alignment/layering** — `city_l1`–`city_l4` and `city_wall.png` don't mesh together cleanly (scale, footprint, and front/back wall occlusion).

## 6. Upcoming Features & Biomes
- [ ] Make a desert map.
- [ ] Make a snow map.
- [ ] Make different tribes with different sprites.
- [ ] Make attack animations for mobs, and add more mobs that suit each biome.
- [ ] Increase distance between islands to make use of the ships.
- [x] Overhaul the UI layout (`UnitActionDock` + `TilePreviewCard` + top bar; full-height right sidebar removed):
  - **Bottom-left:** character sprite with a horizontal row of its available actions (attacks, abilities, recover) right next to it.
  - **Bottom-right:** full preview of the clicked tile (including structures, resources, and description).
  - **Top bar:** keep the remaining HUD info and controls.
- [ ] Make more hazard tiles that kill instantly.

## 7. Completed Recently
- [x] **Move-before-attack + Skirmisher's Sigil:** Units cannot move after attacking/acting by default; added passive `skirmishers_sigil` relic (1× post-attack move) + `ancient_armory_skirmishers_sigil.png`.
- [x] **Opt-in Attack button & wider sidebar:** Attacks only show on the board when clicking **⚔ Attack** in the right sidebar; widened `SelectionPanel` to `370 px` with horizontal scroll disabled; set game to borderless fullscreen (`window/size/mode=3`).
- [x] **Watercraft sprites:** Extracted 4-direction strips for `raft`, `scout_ship`, `rammer_ship`, and `bomber_ship` and wired tech-tiered ship rendering on water tiles in `BoardView.gd`.
- [x] **Lumber Hut & Sunken Barracks:** Replaced `lumber_hut.png` with compact `78×65` cabin; replaced `abandoned_foundry.png` with **Sunken Barracks** (`104×80`) and updated display name in `data/ruins.json`.
- [x] **Auto-capture & burning city siege sheets:** Neutral villages and enemy cities auto-capture at the start of the surviving unit's next turn; added 7 animated 4-frame burning city sheets (`6 Hz`) as the siege indicator.
- [x] **Mob `6×4` attack animations & scale audit:** Added `cinder_dragon`, `chain_wraith`, `goblin_sapper`, and `dire_boar` attack sheets (only `stone_troll` remaining); rescaled `chain_wraith`, `cinder_dragon`, and aligned `flame_imp` attack sheets to match idle sizes & baselines.
- [x] **Combat readability & bug fixes:** Added collapsible Chronicle chevron drawer, fixed HP Z-order above selection outlines, curved brown dirt roads, flat red isometric attack chevrons, removed floating `!` hazard triangle, added yellow push/pull arrows on selected mobs, fixed `Space` vs Turn Speed focus bug, and fixed Relic pickup on melee kill-advance.

---

## Verification After Major Changes
- Run Godot import pass: `--headless --path . --import`
- Run simulation tests: `--headless --path . -s "res://tests/test_runner.gd"` (target: 81/81 passing)
- Run scene smoke test: `--headless --path . "res://tests/TestScenes.tscn"` (target: 0 failures)
