class_name MapGenerator
extends RefCounted

const TRIBE_CONFIGS := [
	{ "name": "Azure Vanguard", "color": "blue", "capital": "Aurelia", "biome": "forest", "starting_tech": "organization" },
	{ "name": "Crimson Pact", "color": "red", "capital": "Cinderkeep", "biome": "forest", "starting_tech": "hunting" },
	{ "name": "Sunblade Sultanate", "color": "amber", "capital": "Sunspire", "biome": "desert", "starting_tech": "riding" },
	{ "name": "Verdant Tide", "color": "teal", "capital": "Tidehaven", "biome": "forest", "starting_tech": "hunting" },
]

const ORTHO_DIRS: Array[Vector2i] = [Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0), Vector2i(0, -1)]


static func generate_match(grid_size: int = 14, mode: String = "domination", seed_val: int = 1337, hotseat: bool = false, num_tribes: int = 2, player_color: String = "blue", monsters_enabled: bool = true) -> GameState:
	GameData.ensure_loaded()
	var s := GameState.new()
	s.mode = mode
	s.rng_seed = seed_val
	s.turn = 1
	s.fog_enabled = (mode != "turn6_demo")
	s.monsters_enabled = monsters_enabled
	s.init_grid(grid_size, grid_size)

	var rng := RandomNumberGenerator.new()
	rng.seed = seed_val
	var count := grid_size * grid_size

	# 1. Create Tribes (Tribe 0 = chosen player faction, remaining slots filled by other houses)
	var tribe_count := 1 if mode == "perfection" else clampi(num_tribes, 2, 4)
	var ordered_cfgs: Array[Dictionary] = []
	for cfg: Dictionary in TRIBE_CONFIGS:
		if str(cfg["color"]) == player_color:
			ordered_cfgs.append(cfg)
			break
	for cfg: Dictionary in TRIBE_CONFIGS:
		if str(cfg["color"]) != player_color and ordered_cfgs.size() < tribe_count:
			ordered_cfgs.append(cfg)
	while ordered_cfgs.size() < tribe_count:
		ordered_cfgs.append(TRIBE_CONFIGS[ordered_cfgs.size() % TRIBE_CONFIGS.size()])

	for i in range(tribe_count):
		var cfg: Dictionary = ordered_cfgs[i]
		var tr := TribeSim.new()
		tr.id = i
		tr.name = cfg["name"]
		tr.faction_color = cfg["color"]
		tr.is_ai = false if i == 0 else (false if (hotseat and i == 1) else true)
		tr.stars = 5
		tr.techs.assign([str(cfg.get("starting_tech", "hunting"))])
		tr.awakening_cap = 2
		tr.init_fog(count, false)
		s.tribes.append(tr)

	# 2. Pick a Polytopia-style map archetype scaled by seed
	var arch_roll := rng.randf()
	var archetype := "continents"
	if arch_roll < 0.36:
		archetype = "archipelago"
	elif arch_roll < 0.74:
		archetype = "continents"
	else:
		archetype = "lakes"

	# 3. Pick randomized well-spaced spawn anchors first so continents/islands frame them naturally
	var spawn_anchors := _pick_spawn_anchors(grid_size, tribe_count, rng)

	# 4. Compute smooth size-scaled elevation & contiguous biome fields
	var elev_seed := rng.randi()
	var biome_seed := rng.randi()
	var detail_seed := rng.randi()
	var angle := rng.randf() * TAU
	var grad_dir := Vector2(cos(angle), sin(angle))

	var is_water := PackedByteArray()
	is_water.resize(count)
	var biome_field := PackedFloat32Array()
	biome_field.resize(count)

	# Feature wavelengths scale directly with map size (bigger maps -> bigger oceans, forests, deserts!)
	var elev_scale := maxf(4.2, float(grid_size) * (0.28 if archetype == "archipelago" else 0.36))
	var biome_scale := maxf(6.5, float(grid_size) * 0.44)
	var detail_scale := maxf(2.8, float(grid_size) * 0.16)
	var half := float(grid_size - 1) * 0.5

	# Precompute extra decorative islands in archipelago/continents modes
	var extra_islands: Array[Dictionary] = []
	var extra_island_count := maxi(1, int(round(float(grid_size) / 8.0)))
	if archetype == "archipelago":
		extra_island_count += 1
	for _ei in range(extra_island_count):
		var ix := rng.randf_range(2.0, float(grid_size) - 3.0)
		var iy := rng.randf_range(2.0, float(grid_size) - 3.0)
		var ir := maxf(1.8, float(grid_size) * rng.randf_range(0.11, 0.17))
		extra_islands.append({ "pos": Vector2(ix, iy), "rad": ir })

	# Continent/island radius per tribe anchor scales with grid_size so channels stay 2-4+ tiles wide!
	var arch_fac := 0.24 if grid_size <= 16 else 0.21
	var home_radius := float(grid_size) * (arch_fac if archetype == "archipelago" else (0.28 if archetype == "continents" else 0.35))
	var home_radius_sq := maxf(5.0, home_radius) * maxf(5.0, home_radius)

	# Pick a water strait angle for "continents" mode so oceans actually divide landmasses cleanly
	var strait_dir := Vector2(cos(angle + PI * 0.5), sin(angle + PI * 0.5))
	var strait_half_w := maxf(1.15, float(grid_size) * 0.085)

	for y in range(grid_size):
		for x in range(grid_size):
			var idx := y * grid_size + x
			var pf := Vector2(float(x), float(y))
			var centered := pf - Vector2(half, half)
			var norm_r := centered.length() / maxf(1.0, half * 1.12)

			# Low-frequency smooth elevation FBM in [0..1]
			var n := _fbm(float(x), float(y), elev_scale, elev_seed)
			var e := 0.0

			if archetype == "archipelago":
				# Island domes around spawn anchors + smaller neutral islands, separated by open sea
				var dome := 0.0
				for anc in spawn_anchors:
					var d2 := pf.distance_squared_to(Vector2(float(anc.x), float(anc.y)))
					dome = maxf(dome, exp(-d2 / (home_radius_sq * 0.85)))
				for ei in extra_islands:
					var er: float = ei["rad"]
					var d2 := pf.distance_squared_to(ei["pos"])
					dome = maxf(dome, 0.86 * exp(-d2 / (er * er * 1.05)))
				e = dome * 0.72 + (n - 0.5) * 0.55
				if norm_r > 0.82:
					e -= (norm_r - 0.82) * 0.9
				is_water[idx] = 1 if e < 0.33 else 0
			elif archetype == "continents":
				# Large continents split by a genuine navigable strait/channel + coastal bays
				var dome := 0.0
				for anc in spawn_anchors:
					var d2 := pf.distance_squared_to(Vector2(float(anc.x), float(anc.y)))
					dome = maxf(dome, exp(-d2 / (home_radius_sq * 1.15)))
				for ei in extra_islands:
					var er: float = ei["rad"]
					var d2 := pf.distance_squared_to(ei["pos"])
					dome = maxf(dome, 0.78 * exp(-d2 / (er * er * 1.1)))
				e = 0.24 + dome * 0.54 + (n - 0.5) * 0.50
				# Gently carve a curved strait between opposite halves
				var warp := (_value_noise(float(x), float(y), elev_scale * 0.7, detail_seed) - 0.5) * float(grid_size) * 0.20
				var dist_strait := absf(centered.dot(strait_dir) + warp)
				if dist_strait < strait_half_w:
					e -= (1.0 - dist_strait / strait_half_w) * 0.48
				if norm_r > 0.86:
					e -= (norm_r - 0.86) * 1.05
				is_water[idx] = 1 if e < 0.40 else 0
			else:
				# Lakes / Inland Sea: broad ring landmass surrounding a big navigable central sea
				var sea_r := centered.length() / maxf(1.0, half)
				e = 0.52 + (n - 0.5) * 0.48
				if sea_r < 0.40:
					e -= (0.40 - sea_r) * 1.15
				elif norm_r > 0.88:
					e -= (norm_r - 0.88) * 1.1
				is_water[idx] = 1 if e < 0.37 else 0

			# Outer rim ocean accent (gives maps clean Polytopia island silhouette)
			var edge_dist := mini(mini(x, y), mini(grid_size - 1 - x, grid_size - 1 - y))
			if edge_dist == 0 and n < 0.62:
				is_water[idx] = 1

			# Smooth low-frequency biome value: <0.43 Forest, 0.43..0.57 Transition, >0.57 Desert
			var bn := _fbm(float(x), float(y), biome_scale, biome_seed)
			var grad := clampf(centered.dot(grad_dir) / maxf(1.0, half * 1.6), -0.5, 0.5) * 0.36
			var bv := clampf(bn * 0.78 + 0.11 + grad, 0.0, 1.0)
			# Pull biome smoothly around each tribe's spawn so every faction inhabits its homeland!
			var biome_rad := maxf(3.2, float(grid_size) * 0.28)
			var biome_rad_sq := biome_rad * biome_rad
			var best_w := 0.0
			var best_target := bv
			for ti in range(tribe_count):
				var anc := spawn_anchors[ti]
				var d2 := pf.distance_squared_to(Vector2(float(anc.x), float(anc.y)))
				var w := exp(-d2 / biome_rad_sq)
				if w > best_w:
					best_w = w
					best_target = 0.84 if str(ordered_cfgs[ti].get("biome", "forest")) == "desert" else 0.16
			biome_field[idx] = clampf(lerpf(bv, best_target, clampf(best_w * 0.92, 0.0, 0.92)), 0.0, 1.0)

	# Keep spawn anchor tiles themselves solid land before smoothing
	for anc in spawn_anchors:
		for dy in range(-1, 2):
			for dx in range(-1, 2):
				var p := anc + Vector2i(dx, dy)
				if s.in_bounds(p):
					is_water[p.y * grid_size + p.x] = 0

	# 5. Eliminate 1-tile puddles and awkward isolated specks (2 cellular passes)
	for _pass in range(2):
		var next_w := is_water.duplicate()
		for y in range(grid_size):
			for x in range(grid_size):
				var idx := y * grid_size + x
				var wn := 0
				for d: Vector2i in ORTHO_DIRS:
					var nx := x + d.x
					var ny := y + d.y
					if nx < 0 or nx >= grid_size or ny < 0 or ny >= grid_size:
						wn += 1 # map edge counts as sea boundary
					elif is_water[ny * grid_size + nx] == 1:
						wn += 1
				if is_water[idx] == 1 and wn <= 1:
					next_w[idx] = 0 # fill tiny 1-tile inland puddle
		is_water = next_w

	# 6. Paint base terrains from contiguous biome regions + detail noise (NO random desert speckles in forest!)
	for y in range(grid_size):
		for x in range(grid_size):
			var idx := y * grid_size + x
			var t := s.get_tile(Vector2i(x, y))
			var bv := biome_field[idx]
			var dn := _value_noise(float(x), float(y), detail_scale, detail_seed)
			var r := rng.randf()

			if is_water[idx] == 1:
				t.terrain = "water"
				# Polar ice floes only near far top/bottom borders when surrounded by sea
				var pole_dist := mini(y, grid_size - 1 - y)
				if pole_dist <= 1 and dn > 0.66 and r < 0.45:
					t.terrain = "ice"
				continue

			# Land tile: check strict contiguous biome band
			if bv < 0.41:
				# PURE FOREST BIOME (zero desert tiles!)
				if dn > 0.72 and r < 0.55:
					t.terrain = "mountain"
				elif dn > 0.48 or r < 0.34:
					t.terrain = "forest"
				elif r < 0.018 and dn < 0.25:
					t.terrain = "void"
				else:
					t.terrain = "field"
			elif bv > 0.59:
				# PURE DESERT BIOME (zero green meadow/pine tiles!)
				if dn > 0.73 and r < 0.55:
					t.terrain = "desert_mountain"
				elif dn > 0.57 and r < 0.48:
					t.terrain = "desert_forest" # palm oasis / scrub grove
				elif r < 0.032 and dn < 0.30:
					t.terrain = "desert_quicksand"
				elif r < 0.016 and dn < 0.24:
					t.terrain = "desert_void"
				else:
					t.terrain = "desert"
			else:
				# SMOOTH POLYTOPIA-STYLE TRANSITION BELT (0.41..0.59)
				var u := (bv - 0.41) / 0.18 # 0 = forest edge, 1 = desert edge
				if u < 0.38:
					t.terrain = "forest" if r < 0.24 else "field"
				elif u < 0.68:
					# Soft meadow/acacia belt blending green -> ochre naturally
					if r < 0.20:
						t.terrain = "desert_forest"
					elif r < 0.32:
						t.terrain = "desert"
					else:
						t.terrain = "field"
				else:
					if r < 0.20:
						t.terrain = "desert_forest"
					elif r < 0.78:
						t.terrain = "desert"
					else:
						t.terrain = "field"

			# Populate natural resources (unified IDs; desert visuals auto-swap via TileDataSim!)
			_populate_tile_resource(t, rng)

	# 7. Guarantee every capital sits safely on solid land with faction-matched homeland biome & resources
	for i in range(tribe_count):
		var anchor := spawn_anchors[i]
		var cfg: Dictionary = ordered_cfgs[i]
		var is_desert_start := str(cfg.get("biome", "forest")) == "desert"
		var start_tech := str(cfg.get("starting_tech", "hunting"))
		_clear_safe_starting_ring(s, anchor, rng, is_desert_start, start_tech)

		var cap := CitySim.new()
		cap.name = cfg["capital"]
		cap.owner_tribe_id = i
		cap.pos = anchor
		cap.level = 1
		cap.is_capital = true
		cap.is_desert = is_desert_start
		s.add_city(cap)

		var start_unit_type := "rider" if (is_desert_start or start_tech == "riding") else "warrior"
		var w := UnitSim.create_playable(0, i, start_unit_type, anchor, cap.id)
		s.add_unit(w)
		var scout_pos := anchor + (Vector2i(1, 0) if anchor.x < grid_size / 2 else Vector2i(-1, 0))
		if s.in_bounds(scout_pos) and s.get_unit_at(scout_pos) == null:
			var sc := UnitSim.create_playable(0, i, "scout", scout_pos, -1)
			s.add_unit(sc)

	# 8. Populate fish richly along coasts (so Ports & Fishing feel immediately rewarding!)
	for y in range(grid_size):
		for x in range(grid_size):
			var p := Vector2i(x, y)
			var t := s.get_tile(p)
			if t.terrain != "water" or t.resource != "":
				continue
			var coastal := false
			for d: Vector2i in ORTHO_DIRS:
				var nt := s.get_tile(p + d)
				if nt != null and nt.terrain != "water" and nt.terrain != "ice":
					coastal = true
					break
			if rng.randf() < (0.36 if coastal else 0.14):
				t.resource = "fish"

	# 10. Place Neutral Villages (scaled by map size, including outer islands!)
	var village_target := maxi(4, int(round(float(grid_size) * 0.42)))
	var placed_villages: Array[Vector2i] = []
	for _attempt in range(280):
		if placed_villages.size() >= village_target:
			break
		var p := Vector2i(rng.randi_range(2, grid_size - 3), rng.randi_range(2, grid_size - 3))
		if _too_close_to_cities(s, p, 3) or _too_close_to_list(placed_villages, p, 3):
			continue
		var t := s.get_tile(p)
		if t.terrain in ["water", "ice", "void", "desert_void", "mountain", "desert_mountain"]:
			continue
		t.terrain = "desert" if biome_field[p.y * grid_size + p.x] >= 0.50 else "field"
		t.resource = ""
		t.is_village = true
		placed_villages.append(p)

	# 11. Place Ruins & Guarding Neutral Mobs (fewer Ancient Armories so Relics stay rare & impactful)
	var ruin_pool := ["ancient_armory", "forgotten_vault", "scholars_obelisk", "elemental_brazier", "abandoned_foundry", "watchmans_spire", "forgotten_vault"]
	if grid_size >= 18:
		ruin_pool.append("ancient_armory")
	var relic_ids := GameData.get_all_relic_ids()
	var relic_idx := 0
	var placed_ruins: Array[Vector2i] = []

	for ruin_type in ruin_pool:
		for _attempt in range(120):
			var p := Vector2i(rng.randi_range(1, grid_size - 2), rng.randi_range(1, grid_size - 2))
			if _too_close_to_cities(s, p, 3) or _too_close_to_list(placed_ruins, p, 2):
				continue
			var t := s.get_tile(p)
			if t.is_village or t.ruin != "" or t.terrain in ["water", "ice", "void", "desert_void", "mountain", "desert_mountain"]:
				continue
			t.ruin = ruin_type
			t.resource = ""
			if ruin_type == "ancient_armory":
				t.dropped_relic = relic_ids[relic_idx % relic_ids.size()]
				relic_idx += 1
			placed_ruins.append(p)

			if monsters_enabled:
				var rdef := GameData.get_ruin_def(ruin_type)
				var guard_type := str(rdef.get("guard", ""))
				if guard_type != "" and s.get_unit_at(p) == null:
					s.add_unit(UnitSim.create_mob(0, guard_type, p))
			break

	# 12. Extra roaming fantasy monsters (skipped when monsters are turned off)
	if monsters_enabled:
		var extra_mobs := ["dire_boar", "goblin_sapper", "flame_imp", "chain_wraith"]
		if grid_size >= 16:
			extra_mobs.append("cinder_dragon")
		if grid_size >= 24:
			extra_mobs.append_array(["stone_troll", "dire_boar", "goblin_sapper"])
		for mid in extra_mobs:
			for _attempt in range(100):
				var p := Vector2i(rng.randi_range(2, grid_size - 3), rng.randi_range(2, grid_size - 3))
				if _too_close_to_cities(s, p, 4) or s.get_unit_at(p) != null:
					continue
				var t := s.get_tile(p)
				if t.terrain in ["water", "ice", "void", "desert_void", "mountain", "desert_mountain"]:
					continue
				s.add_unit(UnitSim.create_mob(0, mid, p))
				break

		# Initialize first-turn telegraphs for nearby mobs
		var dummy_ev: Array[SimEvent] = []
		MobAI.plan_mob_telegraphs(s, dummy_ev)

	return s


static func _populate_tile_resource(t: TileDataSim, rng: RandomNumberGenerator) -> void:
	match t.terrain:
		"field":
			var rr := rng.randf()
			if rr < 0.14:
				t.resource = "fruit"
			elif rr < 0.25:
				t.resource = "crop"
			elif rr < 0.34:
				t.resource = "animal"
		"forest":
			if rng.randf() < 0.28:
				t.resource = "animal"
		"desert":
			var dr := rng.randf()
			if dr < 0.14:
				t.resource = "fruit" # renders as dates/cactus figs on desert!
			elif dr < 0.25:
				t.resource = "crop"  # renders as saffron spice patch on desert!
			elif dr < 0.34:
				t.resource = "animal" # renders as dromedary camel on desert!
		"desert_forest":
			var dfr := rng.randf()
			if dfr < 0.22:
				t.resource = "fruit"
			elif dfr < 0.40:
				t.resource = "animal"
		"mountain", "desert_mountain":
			if rng.randf() < 0.38:
				t.resource = "ore"


static func _hash2(ix: int, iy: int, seed_val: int) -> float:
	var n: int = ix * 374761393 + iy * 668265263 + seed_val * 1442695041
	n = (n ^ (n >> 13)) * 1274126177
	n = n ^ (n >> 16)
	return float(n & 0x7fffffff) / 2147483647.0


static func _value_noise(x: float, y: float, scale: float, seed_val: int) -> float:
	var sx := x / maxf(0.001, scale)
	var sy := y / maxf(0.001, scale)
	var ix := int(floor(sx))
	var iy := int(floor(sy))
	var fx := sx - float(ix)
	var fy := sy - float(iy)
	# Smoothstep easing for soft, organic coastlines & biome transitions
	var ux := fx * fx * (3.0 - 2.0 * fx)
	var uy := fy * fy * (3.0 - 2.0 * fy)
	var a := _hash2(ix, iy, seed_val)
	var b := _hash2(ix + 1, iy, seed_val)
	var c := _hash2(ix, iy + 1, seed_val)
	var d := _hash2(ix + 1, iy + 1, seed_val)
	return lerpf(lerpf(a, b, ux), lerpf(c, d, ux), uy)


static func _fbm(x: float, y: float, scale: float, seed_val: int) -> float:
	var n1 := _value_noise(x, y, scale, seed_val)
	var n2 := _value_noise(x, y, scale * 0.48, seed_val + 97)
	return n1 * 0.68 + n2 * 0.32


static func _pick_spawn_anchors(grid_size: int, tribe_count: int, rng: RandomNumberGenerator) -> Array[Vector2i]:
	var lo := 2
	var hi := grid_size - 3
	var min_dist: int = maxi(6, int(round(float(grid_size) * (0.65 if tribe_count <= 2 else 0.56))))
	var max_dist: int = maxi(min_dist + 4, int(round(float(grid_size) * 1.15)))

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


static func _clear_safe_starting_ring(s: GameState, center: Vector2i, rng: RandomNumberGenerator, is_desert: bool = false, starting_tech: String = "") -> void:
	var ct := s.get_tile(center)
	ct.terrain = "desert" if is_desert else "field"
	ct.resource = ""
	var guaranteed := [
		{ "offset": Vector2i(1, 0), "terrain": "desert" if is_desert else "field", "res": "fruit" },
		{ "offset": Vector2i(0, 1), "terrain": "desert_forest" if is_desert else "forest", "res": "animal" },
		{ "offset": Vector2i(-1, 0), "terrain": "desert" if is_desert else "field", "res": "crop" },
		{ "offset": Vector2i(0, -1), "terrain": "desert_mountain" if is_desert else "mountain", "res": "ore" },
	]
	if starting_tech == "organization":
		# Guarantee a 2nd harvestable fruit inside the capital ring so Level 2 (2 Pop) is immediately reachable!
		guaranteed.append({ "offset": Vector2i(1, 1), "terrain": "desert" if is_desert else "field", "res": "fruit" })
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
			if t != null and t.terrain in ["void", "desert_void", "desert_quicksand", "water", "ice"]:
				if is_desert:
					t.terrain = "desert" if rng.randf() < 0.72 else "desert_forest"
				else:
					t.terrain = "field" if rng.randf() < 0.72 else "forest"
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
