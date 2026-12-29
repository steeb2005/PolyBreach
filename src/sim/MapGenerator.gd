class_name MapGenerator
extends RefCounted

const TRIBE_CONFIGS := [
	{ "name": "Azure Vanguard", "color": "blue", "capital": "Aurelia" },
	{ "name": "Crimson Pact", "color": "red", "capital": "Cinderkeep" },
	{ "name": "Gilded Order", "color": "amber", "capital": "Sunspire" },
	{ "name": "Verdant Tide", "color": "teal", "capital": "Tidehaven" },
]


static func generate_match(grid_size: int = 14, mode: String = "domination", seed_val: int = 1337, hotseat: bool = false, num_tribes: int = 2) -> GameState:
	GameData.ensure_loaded()
	var s := GameState.new()
	s.mode = mode
	s.rng_seed = seed_val
	s.turn = 1
	s.fog_enabled = (mode != "turn6_demo")
	s.init_grid(grid_size, grid_size)

	var rng := RandomNumberGenerator.new()
	rng.seed = seed_val

	# 1. Create Tribes
	var tribe_count := 1 if mode == "perfection" else clampi(num_tribes, 2, 4)
	for i in range(tribe_count):
		var cfg: Dictionary = TRIBE_CONFIGS[i]
		var tr := TribeSim.new()
		tr.id = i
		tr.name = cfg["name"]
		tr.faction_color = cfg["color"]
		tr.is_ai = false if i == 0 else (false if (hotseat and i == 1) else true)
		tr.stars = 5
		tr.techs.assign(["hunting"] if i % 2 == 0 else ["organization"])
		tr.awakening_cap = 2
		tr.init_fog(grid_size * grid_size, false)
		s.tribes.append(tr)

	# 2. Sculpt Terrain with deterministic noise clusters
	for y in range(grid_size):
		for x in range(grid_size):
			var t := s.get_tile(Vector2i(x, y))
			var edge_dist := mini(mini(x, y), mini(grid_size - 1 - x, grid_size - 1 - y))
			var r := rng.randf()

			if edge_dist == 0 and r < 0.55:
				t.terrain = "water"
			elif edge_dist == 1 and r < 0.25:
				t.terrain = "beach"
			else:
				var biome_roll := rng.randf()
				if biome_roll < 0.27:
					t.terrain = "forest"
				elif biome_roll < 0.39:
					t.terrain = "mountain"
				elif biome_roll < 0.48:
					t.terrain = "desert"
				elif biome_roll < 0.53:
					t.terrain = "water"
				elif biome_roll < 0.57:
					t.terrain = "ice"
				elif biome_roll < 0.59:
					t.terrain = "void"
				else:
					t.terrain = "field"

			# Populate natural resources (animals can spawn on both Field and Forest tiles!)
			if t.terrain == "field":
				var rr := rng.randf()
				if rr < 0.14:
					t.resource = "fruit"
				elif rr < 0.25:
					t.resource = "crop"
				elif rr < 0.34:
					t.resource = "animal"
			elif t.terrain == "forest" and rng.randf() < 0.28:
				t.resource = "animal"
			elif t.terrain == "mountain" and rng.randf() < 0.38:
				t.resource = "ore"
			elif t.terrain == "water" and rng.randf() < 0.25:
				t.resource = "fish"

	# 3. Place Tribe Capitals at randomized, reasonably-spaced positions & ensure rich starting rings
	var spawn_anchors := _pick_spawn_anchors(grid_size, tribe_count, rng)

	for i in range(tribe_count):
		var anchor := spawn_anchors[i]
		_clear_safe_starting_ring(s, anchor, rng)
		var cap := CitySim.new()
		cap.name = TRIBE_CONFIGS[i]["capital"]
		cap.owner_tribe_id = i
		cap.pos = anchor
		cap.level = 1
		cap.is_capital = true
		s.add_city(cap)

		# Starting Warrior on Capital + Scout nearby
		var w := UnitSim.create_playable(0, i, "warrior", anchor, cap.id)
		s.add_unit(w)
		var scout_pos := anchor + (Vector2i(1, 0) if anchor.x < grid_size / 2 else Vector2i(-1, 0))
		if s.in_bounds(scout_pos) and s.get_unit_at(scout_pos) == null:
			var sc := UnitSim.create_playable(0, i, "scout", scout_pos, -1)
			s.add_unit(sc)

	# Ensure every beach tile orthogonally borders a real water tile (never stranded inland)
	var ortho_dirs: Array[Vector2i] = [Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0), Vector2i(0, -1)]
	for t in s.tiles:
		if t.terrain != "beach":
			continue
		var has_water := false
		for dir: Vector2i in ortho_dirs:
			var nt := s.get_tile(t.pos + dir)
			if nt != null and nt.terrain == "water":
				has_water = true
				break
		if not has_water:
			t.terrain = "field"

	# 4. Place Neutral Villages (4 to 7 depending on size)
	var village_target := maxi(4, grid_size / 3)
	var placed_villages: Array[Vector2i] = []
	for _attempt in range(180):
		if placed_villages.size() >= village_target:
			break
		var p := Vector2i(rng.randi_range(2, grid_size - 3), rng.randi_range(2, grid_size - 3))
		if _too_close_to_cities(s, p, 3) or _too_close_to_list(placed_villages, p, 3):
			continue
		var t := s.get_tile(p)
		if t.terrain in ["water", "void", "mountain"]:
			continue
		t.terrain = "field"
		t.resource = ""
		t.is_village = true
		placed_villages.append(p)

	# 5. Place Ruins & Guarding Neutral Mobs
	var ruin_pool := ["ancient_armory", "ancient_armory", "ancient_armory", "forgotten_vault", "scholars_obelisk", "elemental_brazier", "abandoned_foundry", "watchmans_spire"]
	var relic_ids := GameData.get_all_relic_ids()
	var relic_idx := 0
	var placed_ruins: Array[Vector2i] = []

	for ruin_type in ruin_pool:
		for _attempt in range(100):
			var p := Vector2i(rng.randi_range(1, grid_size - 2), rng.randi_range(1, grid_size - 2))
			if _too_close_to_cities(s, p, 3) or _too_close_to_list(placed_ruins, p, 2):
				continue
			var t := s.get_tile(p)
			if t.is_village or t.ruin != "" or t.terrain in ["water", "void", "mountain"]:
				continue
			t.ruin = ruin_type
			t.resource = ""
			if ruin_type == "ancient_armory":
				t.dropped_relic = relic_ids[relic_idx % relic_ids.size()]
				relic_idx += 1
			placed_ruins.append(p)

			# Spawn guard mob on or beside ruin
			var rdef := GameData.get_ruin_def(ruin_type)
			var guard_type := str(rdef.get("guard", ""))
			if guard_type != "" and s.get_unit_at(p) == null:
				var guard := UnitSim.create_mob(0, guard_type, p)
				s.add_unit(guard)
			break

	# 6. Extra roaming fantasy monsters (Dire Boar, Goblin Sapper, Flame Imp, Chain Wraith, and central Cinder Dragon on larger maps)
	var extra_mobs := ["dire_boar", "goblin_sapper", "flame_imp", "chain_wraith"]
	if grid_size >= 16:
		extra_mobs.append("cinder_dragon")
	for mid in extra_mobs:
		for _attempt in range(80):
			var p := Vector2i(rng.randi_range(3, grid_size - 4), rng.randi_range(3, grid_size - 4))
			if _too_close_to_cities(s, p, 4) or s.get_unit_at(p) != null:
				continue
			var t := s.get_tile(p)
			if t.terrain in ["water", "void", "mountain"]:
				continue
			s.add_unit(UnitSim.create_mob(0, mid, p))
			break

	# Initialize first-turn telegraphs for nearby mobs
	var dummy_ev: Array[SimEvent] = []
	MobAI.plan_mob_telegraphs(s, dummy_ev)

	return s


static func _pick_spawn_anchors(grid_size: int, tribe_count: int, rng: RandomNumberGenerator) -> Array[Vector2i]:
	var lo := 2
	var hi := grid_size - 3
	var min_dist: int = maxi(6, int(round(float(grid_size) * (0.65 if tribe_count <= 2 else 0.56))))
	var max_dist: int = maxi(min_dist + 4, int(round(float(grid_size) * 1.15)))

	# Try full randomized placement with relaxed min_dist passes if a tight map needs extra room
	for relax in range(3):
		var cur_min := maxi(5, min_dist - relax)
		for _trial in range(80):
			var chosen: Array[Vector2i] = []
			chosen.append(Vector2i(rng.randi_range(lo, hi), rng.randi_range(lo, hi)))
			var ok_all := true
			for _t in range(1, tribe_count):
				var found := false
				for _attempt in range(120):
					var cand := Vector2i(rng.randi_range(lo, hi), rng.randi_range(lo, hi))
					var valid := true
					for prev in chosen:
						var d := absi(cand.x - prev.x) + absi(cand.y - prev.y)
						if d < cur_min:
							valid = false
							break
						if tribe_count == 2 and relax == 0 and d > max_dist:
							valid = false
							break
					if valid:
						chosen.append(cand)
						found = true
						break
				if not found:
					ok_all = false
					break
			if ok_all and chosen.size() == tribe_count:
				return chosen

	# Fallback: shuffled corner anchors so the player still spawns on a random side
	var corners: Array[Vector2i] = [
		Vector2i(lo, lo),
		Vector2i(hi, hi),
		Vector2i(hi, lo),
		Vector2i(lo, hi),
	]
	for i in range(corners.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var tmp := corners[i]
		corners[i] = corners[j]
		corners[j] = tmp
	return corners


static func _clear_safe_starting_ring(s: GameState, center: Vector2i, rng: RandomNumberGenerator) -> void:
	var ct := s.get_tile(center)
	ct.terrain = "field"
	ct.resource = ""
	var guaranteed := [
		{ "offset": Vector2i(1, 0), "terrain": "field", "res": "fruit" },
		{ "offset": Vector2i(0, 1), "terrain": "forest", "res": "animal" },
		{ "offset": Vector2i(-1, 0), "terrain": "field", "res": "crop" },
		{ "offset": Vector2i(0, -1), "terrain": "mountain", "res": "ore" },
	]
	for g in guaranteed:
		var p: Vector2i = center + g["offset"]
		var t := s.get_tile(p)
		if t != null:
			t.terrain = g["terrain"]
			t.resource = g["res"]
	for dy in range(-1, 2):
		for dx in range(-1, 2):
			var p := center + Vector2i(dx, dy)
			var t := s.get_tile(p)
			if t != null and t.terrain in ["void", "water"]:
				t.terrain = "field" if rng.randf() < 0.7 else "forest"
				t.resource = ""


static func _too_close_to_cities(s: GameState, p: Vector2i, min_dist: int) -> bool:
	for c in s.cities:
		if absi(c.pos.x - p.x) + absi(c.pos.y - p.y) < min_dist:
			return true
	return false


static func _too_close_to_list(pts: Array[Vector2i], p: Vector2i, min_dist: int) -> bool:
	for o in pts:
		if absi(o.x - p.x) + absi(o.y - p.y) < min_dist:
			return true
	return false
