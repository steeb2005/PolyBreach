class_name ScenarioFactory
extends RefCounted

## Builds the exact canonical GDD Section 10 Worked Turn 6 Showcase Scenario!
## Used both as an automated headless acceptance test and as a playable Showcase Demo mode.

static func create_turn6_showcase() -> GameState:
	GameData.ensure_loaded()
	var s := GameState.new()
	s.mode = "turn6_demo"
	s.fog_enabled = false
	s.turn = 6
	s.rng_seed = 606
	s.init_grid(10, 10)

	# Tribe 0: Player
	var p0 := TribeSim.new()
	p0.id = 0
	p0.name = "Azure Vanguard"
	p0.faction_color = "blue"
	p0.is_ai = false
	p0.stars = 8 # Post-upkeep Turn 6 stars
	p0.techs.assign(["climbing", "mining", "hunting", "archery", "forestry", "mathematics"])
	p0.awakening_cap = 4
	p0.init_fog(100, true)
	s.tribes.append(p0)

	# Paint scenic diorama layout around the puzzle
	# Mountains on north-west ridge; Mountain at (5, 1) sits behind open (5, 2) so Beetle A can shift off Sawmill
	for p in [Vector2i(1, 1), Vector2i(2, 1), Vector2i(3, 1), Vector2i(5, 1), Vector2i(6, 1)]:
		s.get_tile(p).terrain = "mountain"
	# Ore Mountain right beside Capital (2, 3) -> (2, 2)
	s.get_tile(Vector2i(2, 2)).terrain = "mountain"
	s.get_tile(Vector2i(2, 2)).resource = "ore"

	# Forests behind Beetle B and spreading toward an enemy camp
	for p in [Vector2i(5, 6), Vector2i(6, 6), Vector2i(5, 7), Vector2i(6, 7), Vector2i(3, 7)]:
		s.get_tile(p).terrain = "forest"

	# Coastal water on far right for extra push-drown fun
	for y in range(10):
		s.get_tile(Vector2i(9, y)).terrain = "water"
	s.get_tile(Vector2i(8, 2)).terrain = "ice"
	s.get_tile(Vector2i(7, 8)).terrain = "void"

	# Capital at (2, 3), Level 2 with Pop = 1 (needs 3 Pop to reach Level 3; building Mine adds +2 Pop -> Level 3!)
	var cap := CitySim.new()
	cap.name = "Aurelia"
	cap.owner_tribe_id = 0
	cap.pos = Vector2i(2, 3)
	cap.level = 2
	cap.population = 1
	cap.is_capital = true
	cap.border_radius = 2
	s.add_city(cap)

	# Second Village/City at (2, 7)
	var v2 := CitySim.new()
	v2.name = "Timberhold"
	v2.owner_tribe_id = 0
	v2.pos = Vector2i(2, 7)
	v2.level = 2
	v2.population = 0
	s.add_city(v2)

	# Player's Sawmill at (4, 3)
	var sm_tile := s.get_tile(Vector2i(4, 3))
	sm_tile.building = "sawmill"
	sm_tile.building_owner = 0
	sm_tile.building_hp = 3
	sm_tile.building_max_hp = 3

	# Unguarded Ancient Armory Ruin at (3, 6) holding Kinetic Gauntlet
	var ruin_t := s.get_tile(Vector2i(3, 6))
	ruin_t.ruin = "ancient_armory"
	ruin_t.dropped_relic = "kinetic_gauntlet"

	# --- Playable Units ---
	# Awakened Mortar at (2, 4) -> range 3 reaches empty tile (5, 4) between Beetle A (5, 3) & Beetle B (5, 5)!
	var mortar := UnitSim.create_playable(0, 0, "mortar", Vector2i(2, 4), cap.id)
	mortar.is_awakened = true
	s.add_unit(mortar)

	# Awakened Archer at (4, 5) -> range 2 reaches Beetle B at (5, 5) and Forest (5, 6)!
	var archer := UnitSim.create_playable(0, 0, "archer", Vector2i(4, 5), cap.id)
	archer.is_awakened = true
	s.add_unit(archer)

	# Base Warrior at (3, 5 -> put at 2, 6) beside Ancient Armory (3, 6)
	var warrior := UnitSim.create_playable(0, 0, "warrior", Vector2i(2, 6), v2.id)
	s.add_unit(warrior)

	# Bonus Awakened Mystic with Void Singularity at (6, 4) to play with coastal/combo chains
	var mystic := UnitSim.create_playable(0, 0, "mystic", Vector2i(6, 3), cap.id)
	mystic.is_awakened = true
	mystic.relic_id = "void_singularity"
	s.add_unit(mystic)

	# --- Neutral Fantasy Monsters with Telegraphs ---
	# Dire Boar A at (5, 3), 8 HP, aiming Tusk Charge west into Sawmill (4, 3)!
	var boar_a := UnitSim.create_mob(0, "dire_boar", Vector2i(5, 3))
	boar_a.hp = 8
	var tg_a := TelegraphIntent.new()
	tg_a.priority = 1
	tg_a.kind = "directional_melee"
	tg_a.direction = Vector2i(-1, 0) # Aiming straight at Sawmill (4, 3)
	tg_a.damage = 2
	tg_a.push = 1
	tg_a.label = "Tusk Charge"
	boar_a.telegraph = tg_a
	s.add_unit(boar_a)

	# Dire Boar B at (5, 5), 6 HP, Forest directly behind at (5, 6)!
	var boar_b := UnitSim.create_mob(0, "dire_boar", Vector2i(5, 5))
	boar_b.hp = 6
	var tg_b := TelegraphIntent.new()
	tg_b.priority = 2
	tg_b.kind = "directional_melee"
	tg_b.direction = Vector2i(-1, 0)
	tg_b.damage = 2
	tg_b.push = 1
	tg_b.label = "Tusk Charge"
	boar_b.telegraph = tg_b
	s.add_unit(boar_b)

	# Bonus Flame Imp near coast (7, 4) telegraphing west for extra tactical play
	var imp := UnitSim.create_mob(0, "flame_imp", Vector2i(7, 4))
	var tg_w := TelegraphIntent.new()
	tg_w.priority = 3
	tg_w.kind = "directional_ignite"
	tg_w.direction = Vector2i(-1, 0)
	tg_w.damage = 1
	tg_w.label = "Firebrand"
	imp.telegraph = tg_w
	s.add_unit(imp)

	return s


## TEMP DEBUG: Full Art Gallery Map showing every tile (in 2x2 patches), resource,
## all 31 structures, all 6 relics, all 9 playable units, and all 6 fantasy monsters.
static func create_debug_gallery() -> GameState:
	GameData.ensure_loaded()
	var s := GameState.new()
	s.mode = "debug_gallery"
	s.fog_enabled = true
	s.turn = 1
	s.rng_seed = 999
	s.init_grid(14, 25)

	# Player tribe (all techs unlocked, plenty of Stars for inspecting/testing)
	var p0 := TribeSim.new()
	p0.id = 0
	p0.name = "Gallery (Blue)"
	p0.faction_color = "blue"
	p0.is_ai = false
	p0.stars = 999
	p0.awakening_cap = 12
	var all_techs: Array[String] = []
	for tid in GameData.techs.keys():
		all_techs.append(str(tid))
	p0.techs.assign(all_techs)
	p0.init_fog(14 * 25, true) # Reveal everything except the 2x2 Fog sample patch
	s.tribes.append(p0)

	# Extra tribes solely for faction-color unit preview
	var extra_factions := [
		{ "name": "Crimson", "color": "red" },
		{ "name": "Sunblade", "color": "amber" },
		{ "name": "Verdant", "color": "teal" },
	]
	for idx in range(extra_factions.size()):
		var tr := TribeSim.new()
		tr.id = idx + 1
		tr.name = extra_factions[idx]["name"]
		tr.faction_color = extra_factions[idx]["color"]
		tr.is_ai = true
		tr.init_fog(14 * 25, true)
		s.tribes.append(tr)

	# Helper to paint a 2x2 terrain patch with cycling variants
	var paint_2x2 := func(x0: int, y0: int, terrain_id: String, burn: int = 0, smoke: int = 0) -> void:
		var v := 0
		for dy in range(2):
			for dx in range(2):
				var t := s.get_tile(Vector2i(x0 + dx, y0 + dy))
				if t != null:
					t.terrain = terrain_id
					t.variant = v
					t.burn_turns = burn
					t.smoke_turns = smoke
					v += 1

	# === ZONE A: ALL TERRAINS & HAZARDS IN 2x2 PATCHES (Rows 0..3) ===
	paint_2x2.call(0, 0, "field")
	paint_2x2.call(2, 0, "forest")
	paint_2x2.call(4, 0, "burning_forest", 99, 0)
	paint_2x2.call(6, 0, "ash")
	paint_2x2.call(8, 0, "mountain")
	paint_2x2.call(10, 0, "desert")
	# 2x2 Fog of War showcase at (12..13, 0..1)
	for dy in range(2):
		for dx in range(2):
			p0.fog[(0 + dy) * s.width + (12 + dx)] = 0

	paint_2x2.call(2, 2, "water")
	paint_2x2.call(4, 2, "ice")
	paint_2x2.call(6, 2, "cracked_ice")
	paint_2x2.call(8, 2, "void")
	paint_2x2.call(10, 2, "field", 0, 99) # 2x2 Smoke Cloud patch

	# All 5 Natural Resources (showing Animal on BOTH Field and Forest tiles!)
	var res_spots := [
		{ "pos": Vector2i(12, 2), "terrain": "field", "res": "fruit" },
		{ "pos": Vector2i(13, 2), "terrain": "field", "res": "crop" },
		{ "pos": Vector2i(12, 3), "terrain": "forest", "res": "animal" },
		{ "pos": Vector2i(13, 3), "terrain": "mountain", "res": "ore" },
		{ "pos": Vector2i(12, 4), "terrain": "water", "res": "fish" },
		{ "pos": Vector2i(13, 4), "terrain": "field", "res": "animal" },
	]
	for rs in res_spots:
		var rt := s.get_tile(rs["pos"])
		rt.terrain = rs["terrain"]
		rt.resource = rs["res"]

	# === ZONE B: ALL 31 STRUCTURES (Rows 5..8) ===
	# Row 5: Neutral Village + Cities L1..L5 + Walled Cities
	s.get_tile(Vector2i(0, 5)).is_village = true
	var city_specs := [
		{ "pos": Vector2i(2, 5), "name": "City L1", "lv": 1, "wall": false },
		{ "pos": Vector2i(4, 5), "name": "City L2", "lv": 2, "wall": false },
		{ "pos": Vector2i(6, 5), "name": "City L3", "lv": 3, "wall": false },
		{ "pos": Vector2i(8, 5), "name": "Wall L3", "lv": 3, "wall": true },
		{ "pos": Vector2i(10, 5), "name": "Wall L4", "lv": 4, "wall": true },
		{ "pos": Vector2i(12, 5), "name": "Citadel L5", "lv": 5, "wall": true },
	]
	for cs in city_specs:
		var c := CitySim.new()
		c.name = cs["name"]
		c.owner_tribe_id = 0
		c.pos = cs["pos"]
		c.level = cs["lv"]
		c.has_wall = cs["wall"]
		c.border_radius = 0
		if cs["lv"] == 5:
			c.is_capital = true
		s.add_city(c)

	# Row 7: 14 Core & Upgraded Tile Buildings
	var row7_buildings := [
		["lumber_hut", "forest"], ["sawmill", "field"], ["farm", "field"], ["windmill", "field"],
		["mine", "mountain"], ["forge", "field"], ["port", "water"], ["war_harbor", "water"],
		["market", "field"], ["grand_exchange", "field"], ["watchpost", "field"],
		["overwatch_tower", "field"], ["reliquary", "field"], ["grand_shrine", "field"],
	]
	for x in range(row7_buildings.size()):
		var bt := s.get_tile(Vector2i(x, 7))
		bt.terrain = row7_buildings[x][1]
		bt.building = row7_buildings[x][0]
		bt.building_owner = 0
		bt.building_hp = 3
		bt.building_max_hp = 3

	# Row 8: Roads, Causeway, Trenches & All 6 Ruins
	s.get_tile(Vector2i(0, 8)).has_road = true
	var cw_t := s.get_tile(Vector2i(1, 8))
	cw_t.terrain = "water"
	cw_t.has_causeway = true
	for pair in [[2, "firebreak_trench"], [3, "oil_moat"]]:
		var ht := s.get_tile(Vector2i(pair[0], 8))
		ht.building = pair[1]
		ht.building_owner = 0
		ht.building_hp = 2
		ht.building_max_hp = 2

	var ruin_ids := ["ancient_armory", "elemental_brazier", "forgotten_vault", "scholars_obelisk", "abandoned_foundry", "watchmans_spire"]
	for i in range(ruin_ids.size()):
		s.get_tile(Vector2i(5 + i, 8)).ruin = ruin_ids[i]

	# Row 9: All 6 Dropped Relic Pickup Tokens
	var relic_ids := ["ember_torch", "kinetic_gauntlet", "storm_conduit", "void_singularity", "judgment_crest", "frost_sigil"]
	for i in range(relic_ids.size()):
		s.get_tile(Vector2i(i, 9)).dropped_relic = relic_ids[i]

	# === ZONE C: ALL 9 PLAYABLE UNITS + FACTION RECOLORS + ALL 6 FANTASY MONSTERS ===
	# Row 11: All 9 Playable Units (Blue, Awakened)
	var unit_types := ["warrior", "scout", "rider", "archer", "defender", "swordsman", "mortar", "mystic", "titan"]
	for i in range(unit_types.size()):
		var u := UnitSim.create_playable(0, 0, unit_types[i], Vector2i(i, 11))
		u.is_awakened = true
		u.facing_dir = 0 if i % 2 == 0 else 1
		s.add_unit(u)

	# Row 11 Cols 10..13: Faction Color Samples (Red, Amber, Teal)
	var faction_samples := [
		[1, "warrior", Vector2i(10, 11)],
		[1, "swordsman", Vector2i(11, 11)],
		[2, "archer", Vector2i(12, 11)],
		[3, "mystic", Vector2i(13, 11)],
	]
	for fs in faction_samples:
		var fu := UnitSim.create_playable(0, fs[0], fs[1], fs[2])
		fu.facing_dir = 0
		s.add_unit(fu)

	# Row 13: All 6 Fantasy Monsters with Active Telegraphs!
	var mob_specs := [
		{ "id": "dire_boar", "x": 1, "kind": "directional_melee", "dir": Vector2i(0, -1), "off": Vector2i.ZERO, "dmg": 2, "push": 1, "lbl": "Tusk Charge" },
		{ "id": "flame_imp", "x": 3, "kind": "directional_ignite", "dir": Vector2i(0, -1), "off": Vector2i.ZERO, "dmg": 1, "push": 0, "lbl": "Firebrand" },
		{ "id": "goblin_sapper", "x": 5, "kind": "lobbed_offset", "dir": Vector2i.ZERO, "off": Vector2i(0, -1), "dmg": 2, "push": 1, "lbl": "Powder Keg" },
		{ "id": "stone_troll", "x": 7, "kind": "radial_slam", "dir": Vector2i.ZERO, "off": Vector2i.ZERO, "dmg": 2, "push": 1, "lbl": "Club Quake" },
		{ "id": "chain_wraith", "x": 9, "kind": "pull_beam", "dir": Vector2i(0, -1), "off": Vector2i.ZERO, "dmg": 1, "push": 0, "lbl": "Spectral Hook" },
		{ "id": "cinder_dragon", "x": 11, "kind": "directional_line", "dir": Vector2i(0, -1), "off": Vector2i.ZERO, "dmg": 3, "push": 0, "lbl": "Dragon Breath" },
	]
	for i in range(mob_specs.size()):
		var ms: Dictionary = mob_specs[i]
		var m := UnitSim.create_mob(0, ms["id"], Vector2i(ms["x"], 13))
		var tg := TelegraphIntent.new()
		tg.priority = i + 1
		tg.kind = ms["kind"]
		tg.direction = ms["dir"]
		tg.offset = ms["off"]
		tg.damage = ms["dmg"]
		tg.push = ms["push"]
		tg.pull = 1 if ms["kind"] == "pull_beam" else 0
		tg.line_len = 3 if ms["kind"] == "directional_line" else 1
		tg.label = ms["lbl"]
		m.telegraph = tg
		s.add_unit(m)

	# === ZONE D: SEAMLESS FOREST <-> DESERT BIOME MERGE SHOWCASE (Rows 15..20) ===
	# Organic wavy ecological transition: lush pine forest -> field/scrub acacias ->
	# palm oasis -> rippled dunes, sandstone mesas, quicksand, sinkhole & coast!
	var merge_rows := [
		["forest",   "forest",   "mountain", "forest",        "field",         "desert_mountain", "desert_mountain", "desert",          "desert",           "desert",          "desert",           "desert_mountain", "desert",           "desert"],
		["forest",   "field",    "forest",   "forest",        "desert_forest", "desert_forest",   "desert",          "desert_mountain", "desert",           "desert_quicksand","desert",           "desert",          "desert_void",      "desert"],
		["field",    "forest",   "field",    "desert_forest", "field",         "desert",          "desert_forest",   "desert",          "desert",           "desert",          "desert_forest",    "desert",          "desert",           "desert"],
		["forest",   "field",    "forest",   "field",         "desert",        "desert_forest",   "desert",          "desert_quicksand","desert",           "desert",          "desert",           "desert",          "desert",           "desert"],
		["field",    "field",    "field",    "field",         "desert",        "desert",          "desert",          "desert",          "desert",           "desert",          "water",            "water",           "water",            "water"],
		["water",    "water",    "field",    "water",         "water",         "water",           "desert",          "desert",          "water",            "water",           "water",            "water",           "water",            "water"],
	]
	var merge_variants := [
		[0, 1, 0, 2, 0, 0, 1, 0, 3, 1, 2, 0, 3, 0],
		[1, 0, 0, 1, 1, 0, 3, 1, 0, 0, 3, 2, 0, 1],
		[0, 2, 0, 1, 0, 2, 0, 3, 1, 3, 0, 3, 0, 3],
		[2, 0, 1, 0, 3, 1, 0, 0, 2, 3, 0, 0, 0, 1],
		[0, 0, 0, 0, 0, 0, 3, 1, 0, 0, 0, 0, 0, 0],
		[0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0],
	]
	for ry in range(merge_rows.size()):
		for rx in range(merge_rows[ry].size()):
			var mt := s.get_tile(Vector2i(rx, 15 + ry))
			if mt != null:
				mt.terrain = merge_rows[ry][rx]
				mt.variant = merge_variants[ry][rx]

	# Desert natural resource showcase on Zone D (same IDs, biome-aware sprites!)
	var desert_res_spots := [
		{ "pos": Vector2i(11, 15), "res": "ore" },
		{ "pos": Vector2i(8, 16), "res": "fruit" },
		{ "pos": Vector2i(7, 17), "res": "crop" },
		{ "pos": Vector2i(9, 17), "res": "animal" },
		{ "pos": Vector2i(10, 17), "res": "fruit" },
	]
	for drs in desert_res_spots:
		var drt := s.get_tile(drs["pos"])
		if drt != null:
			drt.resource = drs["res"]

	# === ZONE E: DESERT CITIES & BURNING SIEGE SHOWCASE (Rows 21..24) ===
	for ry in range(21, 25):
		for rx in range(14):
			var dt := s.get_tile(Vector2i(rx, ry))
			if dt != null:
				dt.terrain = "desert"
				dt.variant = (rx * 3 + ry * 5) % 4

	# Row 22: Sand Village + Desert Cities L1..L5 + Desert Walled L3
	s.get_tile(Vector2i(0, 22)).is_village = true
	var desert_city_specs := [
		{ "pos": Vector2i(2, 22),  "name": "Desert L1",  "lv": 1, "wall": false },
		{ "pos": Vector2i(4, 22),  "name": "Desert L2",  "lv": 2, "wall": false },
		{ "pos": Vector2i(6, 22),  "name": "Desert L3",  "lv": 3, "wall": false },
		{ "pos": Vector2i(8, 22),  "name": "Desert L4",  "lv": 4, "wall": false },
		{ "pos": Vector2i(10, 22), "name": "Desert L5",  "lv": 5, "wall": false },
		{ "pos": Vector2i(12, 22), "name": "D-Wall L3",  "lv": 3, "wall": true },
		{ "pos": Vector2i(0, 24),  "name": "D-Wall L4",  "lv": 4, "wall": true },
		{ "pos": Vector2i(2, 24),  "name": "D-Wall L5",  "lv": 5, "wall": true },
	]
	for dcs in desert_city_specs:
		var dc := CitySim.new()
		dc.name = dcs["name"]
		dc.owner_tribe_id = 0
		dc.pos = dcs["pos"]
		dc.level = dcs["lv"]
		dc.has_wall = dcs["wall"]
		dc.is_desert = true
		dc.border_radius = 0
		s.add_city(dc)

	# Row 24 (Cols 5..13): Live Burning Desert Siege Showcase (6 Hz animated sheets)
	s.get_tile(Vector2i(5, 24)).is_village = true
	var u_burn_v := UnitSim.create_playable(0, 0, "warrior", Vector2i(5, 24))
	u_burn_v.facing_dir = 0
	s.add_unit(u_burn_v)

	var burn_desert_specs := [
		{ "pos": Vector2i(7, 24),  "name": "Siege D-L2",    "lv": 2, "wall": false },
		{ "pos": Vector2i(9, 24),  "name": "Siege D-Wall3", "lv": 3, "wall": true },
		{ "pos": Vector2i(11, 24), "name": "Siege D-Wall4", "lv": 4, "wall": true },
		{ "pos": Vector2i(13, 24), "name": "Siege D-Wall5", "lv": 5, "wall": true },
	]
	for bds in burn_desert_specs:
		var bc := CitySim.new()
		bc.name = bds["name"]
		bc.owner_tribe_id = 1
		bc.pos = bds["pos"]
		bc.level = bds["lv"]
		bc.has_wall = bds["wall"]
		bc.is_desert = true
		bc.border_radius = 0
		s.add_city(bc)
		var bu := UnitSim.create_playable(0, 0, "warrior", bds["pos"])
		bu.facing_dir = 0
		s.add_unit(bu)

	# Keep the 2x2 Fog showcase tiles unrevealed even after cities/units were placed
	for dy in range(2):
		for dx in range(2):
			p0.fog[(0 + dy) * s.width + (12 + dx)] = 0

	return s
