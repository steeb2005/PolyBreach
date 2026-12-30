# TODO — PolyBreach

Tracked overhaul list for visuals, UI, and enemy telegraph mechanics.

---

## 1. Redo the UI
- [x] Redesign overall HUD layout and theme in [UiTheme.gd](src/ui/UiTheme.gd) (cleaner, more cohesive medieval-tactics aesthetic).
- [x] Redesign top HUD bar in [MainGame.gd](src/view/MainGame.gd) (Stars, Income, Turn, Awakening Slots, quick action buttons).
- [x] Redesign right-side context card in [SelectionPanel.gd](src/ui/SelectionPanel.gd) (make unit stats, Relic abilities, A/B upgrades, city training, and tile build actions easier to read and act on).
- [x] Make city unit-training eligibility clearer when a unit occupies the city or the unit cap is full.
- [x] Add an on-map **city population / level-up indicator** (e.g., *Polytopia*-style pip bar under the city nameplate in [BoardView.gd](src/view/BoardView.gd) showing how much Pop/upgrades remain until the city levels up).
- [x] Redesign [TechTreeModal.gd](src/ui/TechTreeModal.gd), [CityLevelModal.gd](src/ui/CityLevelModal.gd), [VictoryModal.gd](src/ui/VictoryModal.gd), and [MainMenu.gd](src/ui/MainMenu.gd).
- [x] Polish bottom-left event log and turn/phase toast banners in [MainGame.gd](src/view/MainGame.gd).

## 2. Change the Sprites (Units & Monsters)
> Reference checklist: [temp/units_and_monsters.md](temp/units_and_monsters.md)

### Playable Units (`assets/sprites/units/{blue,red,amber,teal}/`)
- [x] **Warrior** (`warrior`) — integrate full `6×12` animated sheet across all 4 factions & verify alignment on tiles.
- [x] **Scout** (`scout`) — verify generated 4-direction sprite & faction recolors.
- [x] **Rider** (`rider`) — verify generated 4-direction sprite & faction recolors.
- [x] **Archer** (`archer`) — verify generated 4-direction sprite & faction recolors.
- [x] **Defender** (`defender`) — verify generated 4-direction sprite & faction recolors.
- [x] **Swordsman** (`swordsman`) — verify generated 4-direction sprite & faction recolors.
- [x] **Mortar** (`mortar`) — finish generating 4-direction sprite sheet & process all 4 factions.
- [x] **Mystic** (`mystic`) — verify generated 4-direction sprite & faction recolors.
- [x] **Titan** (`titan`) — verify generated 4-direction sprite & faction recolors.

### Neutral Fantasy Monsters (`assets/sprites/mobs/`)
- [x] **Dire Boar** (`dire_boar`) — redo sprite to match new tactics RPG art style.
- [x] **Flame Imp** (`flame_imp`) — redo sprite to match new tactics RPG art style.
- [x] **Goblin Sapper** (`goblin_sapper`) — redo sprite to match new tactics RPG art style.
- [x] **Stone Troll** (`stone_troll`) — redo sprite to match new tactics RPG art style.
- [x] **Chain Wraith** (`chain_wraith`) — redo sprite to match new tactics RPG art style.
- [x] **Cinder Dragon** (`cinder_dragon`) — redo sprite to match new tactics RPG art style.

## 3. Change Enemy Telegraph Attacks
- [x] Redesign enemy telegraph visuals and indicators in [OverlayView.gd](src/view/OverlayView.gd) (clearer attack arrows, impact tiles, priority badges, and redirected/cancelled states).
- [x] Review and update enemy telegraph attack behaviors & rules in [MobAI.gd](src/sim/MobAI.gd), [TelegraphIntent.gd](src/sim/TelegraphIntent.gd), and [TurnManager.gd](src/sim/TurnManager.gd) (`execute_telegraphs`).
- [x] Decide whether enemies should also telegraph intended movement or remain attack-only.
- [x] Update monster telegraph definitions in [mobs.json](data/mobs.json) and verify live hover previews in [PreviewEngine.gd](src/sim/PreviewEngine.gd).

## 4. Redo the Tiles
> Reference checklist: [temp/map_assets.md](temp/map_assets.md)

- [x] Redo core terrain tiles (`field_0..2`, `forest_0..2`, `mountain_0..1`, `desert_0..1`, `beach_0`, `water_0..1`) with **genuinely distinct visual variants** (e.g., plain grass vs. wildflowers vs. pebbles, varied mountain peak silhouettes).
- [x] **Fix Beach tile (`beach_0.png`)** — redo/align coastal sand-to-water transition.
- [x] **Fix Fog of War tile (`fog_0.png`)** — redo fog tile look/blending.
- [x] Redo hazard & state tiles (`burning_forest_0..1`, `ash_0`, `ice_0`, `cracked_ice_0`, `void_0`).
- [x] **Fix Natural Resource overlays** (`resource_fruit`, `resource_crop`, `resource_animal`, `resource_ore`, `resource_fish`).
- [x] Redo dropped Relic pickup tokens in `assets/sprites/relics/` (`ember_torch`, `kinetic_gauntlet`, `storm_conduit`, `void_singularity`, `judgment_crest`, `frost_sigil`).

## 5. Redo the Structures
> Reference checklist: [temp/structures.md](temp/structures.md) · QA sheet: [tools/art_gen/structures_showcase.png](tools/art_gen/structures_showcase.png)

- [x] Extract 6 reference-quality structures (`city_l5`, `city_wall`, `farm`, `lumber_hut`, `village`, `windmill`).
- [x] Temporary procedural `144×192` pass for the other 25 structures (working in-game, pending art upgrade).
- [x] **Replace the 25 procedural structures** (`city_l1`–`city_l4`, `sawmill`, `mine`, `forge`, `port`, `war_harbor`, `market`, `grand_exchange`, `watchpost`, `overwatch_tower`, `reliquary`, `grand_shrine`, `road`, `stone_causeway`, `firebreak_trench`, `oil_moat`, and all 6 ruins) with hand-drawn / generated art matching the `windmill` reference style.
- [x] **Fix City + City Wall alignment/layering** — `city_l1`–`city_l4` and `city_wall.png` don't mesh together cleanly (scale, footprint, and front/back wall occlusion).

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
- [x] **Desert biome tiles & unified resources:** Integrated all 12 desert tiles (azure `desert_beach_0..3` matching `water_0`, updated oasis `desert_forest_0` & acacia `desert_forest_1`, `desert_2..3`, `desert_mountain_0..1`, `desert_quicksand_0`, `desert_void_0`) + 3 biome-aware resource sprites (`resource_date_palm`, `resource_spice`, `resource_camel` mapped under unified `fruit` / `crop` / `animal` IDs).
- [x] ***Polytopia*-style map generator:** Rebuilt [MapGenerator.gd](src/sim/MapGenerator.gd) with map-size-scaled smooth noise, random water archetypes (`archipelago`, `continents`, `lakes`), contiguous Forest & Desert regions with smooth meadow/oasis transition belts, biome-matched coastlines & starting rings, and puddle cleanup.

## 8. Desert Biome Expansion Plan *(New Section)*

### 8.1 Desert Terrain & Tile Variants
- [x] **Sand Dunes (`desert_0..3`)** — Expand beyond the existing `desert_0..1` with wind-rippled ochre dunes, cracked salt-flat patches, tiny bleached bones, and sparse scrub tufts so deserts read organically like `field_0..5`.
- [x] **Palm Oasis / Scrub Grove (`desert_forest_0..1`)** — Desert equivalent of `forest`: oasis palm grove (`desert_forest_0`) and dense dry acacia scrub (`desert_forest_1`) (grants `1.5× DEF` cover, slows movement unless Fleet).
- [x] **Sandstone Mesa / Desert Mountain (`desert_mountain_0..1`)** — Layered red-ochre and tan carved sandstone spires/buttes with wind-eroded ledges (requires Climbing; `+1 Vision`, `1.5× DEF`).
- [x] **Quicksand (`desert_quicksand_0`)** — Unique desert hazard tile: darker rippling wet-sand swirl with sunken debris. Stops movement immediately and **slows/traps** units standing on it; pushing a unit into Quicksand deals `1` sink dmg (or erases/drowns wounded or stunned units!).
- [x] **Oasis Shore / Salt Coast (`desert_beach_0..3`)** — 4-direction pale sandy coastline transitioning cleanly into azure water matching `water_0.png` and `beach_0..3.png`.
- [x] **Mirage Chasm / Sinkhole (`desert_void_0`)** — Bottomless swirling sand-spiral sinkhole (desert equivalent of `void` chasm; erases pushed non-flying units).

### 8.2 Desert Natural Resources *(unified IDs: `fruit` / `crop` / `animal`)*
- [x] **Dates / Cactus Figs (`resource_date_palm`, ID: `fruit`)** — Equivalent of `fruit`: bright clusters of golden-amber dates and prickly-pear cactus figs (`+1 Pop` harvest).
- [x] **Spice Patch / Saffron (`resource_spice`, ID: `crop`)** — Equivalent of `crop`: vibrant crimson-and-gold saffron tufts (unlocks **Farm** on `desert`).
- [x] **Desert Oryx / Dromedary (`resource_camel`, ID: `animal`)** — Equivalent of `animal`: standing sandy-cream wild dromedary camel (`+1 Pop` harvest).
> *Note:* Reuse existing `resource_ore` and `resource_fish` sprites for desert mountains and water.

### 8.3 Desert City Sprites (`L1–L5` + Walled `L3–L5` + Burning Siege)
- [x] **L1 — Nomad Outpost:** Low mudbrick adobe huts, striped linen awnings, clay water amphoras, and a small central well.
- [x] **L2 — Caravan Town:** Taller plastered sandstone houses, flat rooftop terraces, woven shade canopies, spice market stalls, and a small minaret-style watch lantern.
- [x] **L3 — Oasis Citadel (Unwalled & Walled):** Domed sandstone keep with brass finials, arched courtyard, palm garden, and (when walled) crenelated mudbrick ramparts with sloped corner bastions.
- [x] **L4 — Sun Palace (Unwalled & Walled):** Multi-tiered gilded dome palace, turquoise-tiled spires, twin courtyard obelisks, aqueduct arches, and (when walled) reinforced sandstone curtain walls with brass-bound gatehouse.
- [x] **L5 — Grand Sultanate Capital (Unwalled & Walled):** Massive stepped ziggurat-citadel crowned by a glowing golden sun-dome, cobalt/turquoise tiled towers, hanging silk banners, and colossal arched ramparts.
- [x] **Burning Siege Sheets:** 4-frame animated burning overlays (dirt/sand cliff stripped) for all 8 desert city variants matching `_siege_layer`, triggered strictly when claiming villages on sand (`desert`) tiles.

### 8.4 Desert Biome Caveats & Mechanics
- [ ] **Heat Exposure (No Oasis/Shade):** Starting a turn on open `desert` outside your own city borders after moving twice in a row (or standing next to fire) could deal `1` Heat fatigue—OR keep it gentler: **Fire spreads faster** across dry scrub/oil moats and leaves scorched **Dry Sand** behind.
- [ ] **Oasis Healing Bonus:** Oasis/Palm Grove tiles heal `+1` extra HP when recovering (rewarding fighting over scarce green tiles).
- [ ] **Sandstorm Weather Turn:** Occasional wind-direction telegraph or gust that reduces ranged vision by `1` on open dunes (except **Keen Eye** on mesas).
- [ ] **Easier Oil Moats / Harder Farms:** `oil_moat` costs `-1★` to build in deserts (abundant tar/pitch), while `farm` requires `sunwheat` or adjacent oasis/water tiles.

### 8.5 New Desert Enemies (Fantasy Monsters)
- [ ] **Dune Scorpion** *(fast skirmisher)* — Armored sandy-amber giant scorpion with glowing venom stinger and oversized pincers. *Attack — Venom Snap:* melee `2 dmg` + **Push 1** straight back (straight-line telegraph like Dire Boar).
- [ ] **Sand Djinn / Dust Devil** *(elemental caster)* — Swirling turquoise-and-gold torso of living sand wearing brass bracers and a hovering turbaned silhouette. *Attack — Gale Vortex:* pulls target `1 tile` inward or pushes orthogonals outward (interruptible by smoke/freeze).
- [ ] **Sunscarab / Scarab Bombard** *(artillery beetle)* — Glossy obsidian-and-gold giant scarab carrying glowing ember resin on its back. *Attack — Solar Lob:* lobbed arc dealing `2 dmg` + ignites target tile.
- [ ] **Mummy Sentinel** *(heavy guard, guards Sunken Barracks / Tombs)* — Wrapped ancient linen warrior with gilded jackal mask, cracked bronze khopesh, and glowing emerald eyes. *Attack — Tomb Cleave:* `radial_slam` adjacent ring (`2 dmg` + Push 1).
- [ ] **Basilisk / Sand Wyrm** *(boss monster)* — Colossal armored sandstone wyrm bursting upward with brass-spined ridge plates and molten amber throat. *Attack — Dune Breath:* `directional_line` fire/sand blast (`3 dmg` + ignites).

### 8.6 New Desert Tribe — *Sunblade Sultanate* (Same Attacks & Stats, Desert Visuals)
- [x] **Warrior** — Sun-bronze lamellar chestplate, cream keffiyeh wrap, curved scimitar, and round brass-rimmed leather shield.
- [x] **Scout** — Lightweight hooded sand-cloak runner, desert scarf across face, twin curved daggers, brass spyglass strap.
- [x] **Rider** — Turbaned lancer mounted on an armored **war camel / desert steed** with flowing faction-colored saddlecloth and tasseled lance.
- [x] **Archer** — Draped desert nomad hood, recurve horn bow, woven quiver wrapped in silk sashes, leather arm guards.
- [x] **Defender** — Heavy golden-bronze scale armor, tall kite-shaped brass-inlaid shield, plumed steel nasal helm.
- [x] **Swordsman** — Ornate faction-trimmed turban helm, sweeping broad scimitar / shamshir, layered teal/gold silk sash over mail.
- [x] **Mortar** — Ornate brass-banded bronze siege bombard resting on a cedar sand-sled carriage, manned by a turbaned engineer holding a glowing match.
- [x] **Mystic** — Flowing hooded robes with geometric gold trim, glowing turquoise sun-disk staff, floating desert incense censer.
- [x] **Titan** — Colossal carved sandstone & gilded-bronze **Anubis/Solar Colossus** with glowing sun-crest eyes, cracked granite fists, and flowing royal banners on its shoulders.

---

## Verification After Major Changes
- Run Godot import pass: `--headless --path . --import`
- Run simulation tests: `--headless --path . -s "res://tests/test_runner.gd"` (target: 127/127 passing)
- Run scene smoke test: `--headless --path . "res://tests/TestScenes.tscn"` (target: 0 failures)
