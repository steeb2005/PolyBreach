class_name GameState
extends RefCounted

var width: int = 14
var height: int = 14
var turn: int = 1
var active_tribe_id: int = 0
var mode: String = "domination" # domination, glory, perfection, turn6_demo
var max_turns: int = 30 # Used in perfection mode
var victory_tribe_id: int = -1
var victory_reason: String = ""
var rng_seed: int = 1337
var rng_step: int = 0
var next_unit_id: int = 1
var next_city_id: int = 1
var fog_enabled: bool = true
var monsters_enabled: bool = true

var tiles: Array[TileDataSim] = []
var units: Array[UnitSim] = []
var cities: Array[CitySim] = []
var tribes: Array[TribeSim] = []
var _city_by_id: Dictionary = {}
var _city_by_pos: Dictionary = {}


func init_grid(w: int, h: int) -> void:
	width = w
	height = h
	tiles.clear()
	tiles.resize(w * h)
	for y in range(h):
		for x in range(w):
			var t := TileDataSim.new()
			t.pos = Vector2i(x, y)
			t.terrain = "field"
			t.variant = (x * 7 + y * 13) % 3
			tiles[y * w + x] = t


func clone() -> GameState:
	var s := GameState.new()
	s.width = width
	s.height = height
	s.turn = turn
	s.active_tribe_id = active_tribe_id
	s.mode = mode
	s.max_turns = max_turns
	s.victory_tribe_id = victory_tribe_id
	s.victory_reason = victory_reason
	s.rng_seed = rng_seed
	s.rng_step = rng_step
	s.next_unit_id = next_unit_id
	s.next_city_id = next_city_id
	s.fog_enabled = fog_enabled
	s.monsters_enabled = monsters_enabled

	var n_tiles := tiles.size()
	s.tiles.resize(n_tiles)
	for i in range(n_tiles):
		s.tiles[i] = tiles[i].clone()
	for u in units:
		if u.alive:
			s.units.append(u.clone())
	for c in cities:
		var cc := c.clone()
		s.cities.append(cc)
		s._city_by_id[cc.id] = cc
		s._city_by_pos[cc.pos] = cc
	for tr in tribes:
		s.tribes.append(tr.clone())
	return s


func prune_dead_units() -> void:
	var alive_only: Array[UnitSim] = []
	for u in units:
		if u.alive:
			alive_only.append(u)
	if alive_only.size() < units.size():
		units = alive_only


func next_rand_int(max_exclusive: int) -> int:
	if max_exclusive <= 1:
		return 0
	var rng := RandomNumberGenerator.new()
	rng.seed = int(rng_seed * 1103515245 + rng_step * 12345 + 997)
	rng_step += 1
	return rng.randi() % max_exclusive


func in_bounds(pos: Vector2i) -> bool:
	return pos.x >= 0 and pos.y >= 0 and pos.x < width and pos.y < height


func get_tile(pos: Vector2i) -> TileDataSim:
	if not in_bounds(pos):
		return null
	return tiles[pos.y * width + pos.x]


func get_unit_by_id(uid: int) -> UnitSim:
	for u in units:
		if u.id == uid and u.alive:
			return u
	return null


func get_unit_at(pos: Vector2i) -> UnitSim:
	for u in units:
		if u.alive and u.pos == pos:
			return u
	return null


func get_city_by_id(cid: int) -> CitySim:
	var cached: CitySim = _city_by_id.get(cid, null)
	if cached != null:
		return cached
	for c in cities:
		if c.id == cid:
			_city_by_id[cid] = c
			return c
	return null


func get_city_at(pos: Vector2i) -> CitySim:
	var cached: CitySim = _city_by_pos.get(pos, null)
	if cached != null and cached.pos == pos:
		return cached
	for c in cities:
		if c.pos == pos:
			_city_by_pos[pos] = c
			return c
	return null


func get_tribe(tid: int) -> TribeSim:
	if tid >= 0 and tid < tribes.size():
		var direct := tribes[tid]
		if direct.id == tid:
			return direct
	for tr in tribes:
		if tr.id == tid:
			return tr
	return null


func get_tribe_cities(tid: int) -> Array[CitySim]:
	var out: Array[CitySim] = []
	for c in cities:
		if c.owner_tribe_id == tid:
			out.append(c)
	return out


func get_tribe_units(tid: int) -> Array[UnitSim]:
	var out: Array[UnitSim] = []
	for u in units:
		if u.alive and u.tribe_id == tid:
			out.append(u)
	return out


func get_neutral_mobs() -> Array[UnitSim]:
	var out: Array[UnitSim] = []
	for u in units:
		if u.alive and u.is_mob:
			out.append(u)
	return out


func get_tribe_awakened_count(tid: int) -> int:
	var n := 0
	for u in units:
		if u.alive and u.tribe_id == tid and u.is_awakened:
			n += 1
	return n


func get_city_unit_count(cid: int) -> int:
	var n := 0
	for u in units:
		if u.alive and u.home_city_id == cid:
			n += 1
	return n


func get_effective_vision(u: UnitSim) -> int:
	if u == null:
		return 1
	var t := get_tile(u.pos)
	if t != null and t.terrain in ["mountain", "desert_mountain"]:
		return maxi(u.vision + 1, 2)
	return u.vision


func add_unit(u: UnitSim) -> UnitSim:
	if u.id <= 0:
		u.id = next_unit_id
		next_unit_id += 1
	units.append(u)
	if u.tribe_id >= 0:
		reveal_fog(u.tribe_id, u.pos, get_effective_vision(u))
	return u


func add_city(c: CitySim) -> CitySim:
	if c.id <= 0:
		c.id = next_city_id
		next_city_id += 1
	cities.append(c)
	_city_by_id[c.id] = c
	_city_by_pos[c.pos] = c
	claim_city_borders(c)
	if c.owner_tribe_id >= 0:
		reveal_fog(c.owner_tribe_id, c.pos, c.border_radius + 1)
	return c


func claim_city_borders(c: CitySim) -> void:
	for dy in range(-c.border_radius, c.border_radius + 1):
		for dx in range(-c.border_radius, c.border_radius + 1):
			var p := c.pos + Vector2i(dx, dy)
			var tile := get_tile(p)
			if tile != null and (tile.owner_city_id == -1 or tile.owner_city_id == c.id):
				tile.owner_city_id = c.id


func reveal_fog(tribe_id: int, center: Vector2i, radius: int) -> int:
	var tr := get_tribe(tribe_id)
	if tr == null or tr.fog.size() != width * height:
		return 0
	var newly_revealed := 0
	for dy in range(-radius, radius + 1):
		for dx in range(-radius, radius + 1):
			var p := center + Vector2i(dx, dy)
			if in_bounds(p):
				var idx := p.y * width + p.x
				if tr.fog[idx] == 0:
					tr.fog[idx] = 1
					newly_revealed += 1
	return newly_revealed


func is_tile_revealed(tribe_id: int, pos: Vector2i) -> bool:
	if not fog_enabled:
		return true
	var tr := get_tribe(tribe_id)
	if tr == null or not in_bounds(pos):
		return true
	if tr.fog.size() != width * height:
		return true
	return tr.fog[pos.y * width + pos.x] == 1


func get_tile_owner_tribe(pos: Vector2i) -> int:
	var t := get_tile(pos)
	if t == null or t.owner_city_id == -1:
		return -1
	var c := get_city_by_id(t.owner_city_id)
	return c.owner_tribe_id if c != null else -1


func find_nearest_dry_tile(origin: Vector2i) -> Vector2i:
	var best := Vector2i(-1, -1)
	var best_d := 999999
	for y in range(height):
		for x in range(width):
			var p := Vector2i(x, y)
			var t := get_tile(p)
			if t.terrain != "water" and t.terrain != "void" and t.dropped_relic == "":
				var d := absi(x - origin.x) + absi(y - origin.y)
				if d < best_d:
					best_d = d
					best = p
	return best
