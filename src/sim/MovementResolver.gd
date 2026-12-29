class_name MovementResolver
extends RefCounted


static func get_reachable_tiles(state: GameState, unit: UnitSim) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	if unit == null or not unit.can_move():
		return out
	var max_mp: float = float(unit.move_range)
	var tr := state.get_tribe(unit.tribe_id)
	var best_cost := { unit.pos: 0.0 }
	var queue: Array[Vector2i] = [unit.pos]

	while queue.size() > 0:
		var cur := queue.pop_front() as Vector2i
		var cur_cost: float = best_cost[cur]
		for dir: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var np: Vector2i = cur + dir
			if not state.in_bounds(np):
				continue
			var tile := state.get_tile(np)
			if not can_unit_enter_tile(state, unit, tile, tr):
				continue
			var occ := state.get_unit_at(np)
			if occ != null and occ.alive:
				continue

			var step_cost := _tile_move_cost(unit, tile, tr, max_mp)
			var next_cost := cur_cost + step_cost
			if next_cost <= max_mp + 0.001:
				if not best_cost.has(np) or next_cost < best_cost[np]:
					best_cost[np] = next_cost
					if np != unit.pos and not out.has(np):
						out.append(np)
					# Enemy zone of control halts further movement unless flying
					if not _adjacent_to_hostile(state, np, unit.tribe_id):
						queue.append(np)
	return out


static func can_unit_enter_tile(state: GameState, unit: UnitSim, tile: TileDataSim, tr: TribeSim) -> bool:
	if tile == null:
		return false
	if tile.terrain in ["void", "desert_void"]:
		return unit.has_keyword("flying")
	if tile.terrain in ["mountain", "desert_mountain"]:
		return unit.is_mob or (tr != null and tr.has_tech("climbing"))
	if tile.terrain == "water" and not tile.has_causeway:
		return unit.has_keyword("flying") or (tr != null and (tr.has_tech("sailing") or tr.has_tech("fishing") and tile.building in ["port", "war_harbor"]))
	return true


static func _tile_move_cost(unit: UnitSim, tile: TileDataSim, tr: TribeSim, max_mp: float) -> float:
	if tile.has_road or tile.has_causeway:
		return 0.5
	if tile.terrain in ["forest", "desert_forest"]:
		if unit.is_veteran and unit.veteran_trait == "fleet":
			return 1.0
		return maxf(1.0, max_mp) # Stops movement in Forest/Oasis unless Fleet
	if tile.terrain in ["mountain", "desert_mountain", "desert_quicksand"]:
		return maxf(1.0, max_mp)
	if tile.building == "firebreak_trench" and tile.building_owner != unit.tribe_id:
		return maxf(1.0, max_mp)
	return 1.0


static func _adjacent_to_hostile(state: GameState, pos: Vector2i, my_tribe: int) -> bool:
	for dir: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
		var adj := state.get_unit_at(pos + dir)
		if adj != null and adj.alive and adj.tribe_id != my_tribe:
			return true
	return false


static func get_standard_attack_range_tiles(state: GameState, unit: UnitSim) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	if unit == null or not unit.can_standard_attack():
		return out
	var rng := unit.attack_range
	if unit.is_veteran and unit.veteran_trait == "keen_eye":
		var t := state.get_tile(unit.pos)
		if t != null and t.terrain in ["mountain", "desert_mountain"]:
			rng += 1
	for y in range(state.height):
		for x in range(state.width):
			var p := Vector2i(x, y)
			var dist := absi(p.x - unit.pos.x) + absi(p.y - unit.pos.y)
			if dist >= 1 and dist <= rng and state.is_tile_revealed(unit.tribe_id, p):
				out.append(p)
	return out


static func get_standard_attack_targets(state: GameState, unit: UnitSim) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	if unit == null or not unit.can_standard_attack():
		return out
	var rng := unit.attack_range
	if unit.is_veteran and unit.veteran_trait == "keen_eye":
		var t := state.get_tile(unit.pos)
		if t != null and t.terrain in ["mountain", "desert_mountain"]:
			rng += 1
	for other in state.units:
		if not other.alive or other.tribe_id == unit.tribe_id:
			continue
		var dist := absi(other.pos.x - unit.pos.x) + absi(other.pos.y - unit.pos.y)
		if dist >= 1 and dist <= rng and state.is_tile_revealed(unit.tribe_id, other.pos):
			out.append(other.pos)
	return out
