class_name MobAI
extends RefCounted

## Phase 4: Neutral Mob movement & deterministic next-turn Telegraph locking.

static func run_mob_phase(state: GameState, events: Array[SimEvent]) -> void:
	var mobs := state.get_neutral_mobs()
	for mob in mobs:
		run_mob_unit_step(state, mob.id, events)
	plan_mob_telegraphs(state, events)


static func run_mob_unit_step(state: GameState, mob_id: int, events: Array[SimEvent]) -> bool:
	var mob := state.get_unit_by_id(mob_id)
	if mob == null or not mob.alive or not mob.is_mob:
		return false
	if mob.frozen:
		# Skip this turn's move/telegraph and thaw for next round
		mob.frozen = false
		events.append(SimEvent.make("UNFREEZE", mob.pos, mob.pos, 0, "frost", "Thawed", mob.id))
		return true
	if mob.stunned:
		mob.stunned = false
		return false

	mob.moved_this_turn = false
	mob.acted_this_turn = false
	mob.telegraph = null

	# Find nearest player unit or player building within aggro radius (5 tiles)
	var target_pos := _find_best_aggro_target(state, mob, 5)
	if target_pos == Vector2i(-1, -1):
		return false

	# Move closer if not yet in ideal telegraph range
	var cur_dist := absi(target_pos.x - mob.pos.x) + absi(target_pos.y - mob.pos.y)
	var desired_rng := mob.attack_range
	if cur_dist > desired_rng:
		var best_step := _choose_step_toward(state, mob, target_pos)
		if best_step != mob.pos:
			var old := mob.pos
			mob.face_toward(best_step - old)
			mob.pos = best_step
			mob.moved_this_turn = true
			events.append(SimEvent.make("MOVE", old, best_step, 1, "mob_move", "", mob.id))
			return true
	return false


static func plan_mob_telegraphs(state: GameState, events: Array[SimEvent]) -> void:
	var priority := 1
	for mob in state.get_neutral_mobs():
		if not mob.alive or mob.frozen or mob.stunned:
			continue
		if mob.telegraph != null:
			mob.telegraph.priority = priority
			priority += 1
			continue

		var target_pos := _find_best_aggro_target(state, mob, mob.attack_range + 1)
		if target_pos == Vector2i(-1, -1):
			continue
		var tg := _build_telegraph_for(state, mob, target_pos, priority)
		if tg != null:
			mob.face_toward(target_pos - mob.pos)
			mob.telegraph = tg
			priority += 1
			events.append(SimEvent.make("TELEGRAPH_LOCK", mob.pos, target_pos, tg.damage, tg.kind, tg.label, mob.id))


static func _find_best_aggro_target(state: GameState, mob: UnitSim, max_dist: int) -> Vector2i:
	var best := Vector2i(-1, -1)
	var best_score := 9999
	for u in state.units:
		if not u.alive or u.is_mob:
			continue
		var d := absi(u.pos.x - mob.pos.x) + absi(u.pos.y - mob.pos.y)
		if d <= max_dist and d < best_score:
			best_score = d
			best = u.pos

	# Also consider player buildings within aggro range (clamped bounding box instead of full map!)
	var y0 := maxi(0, mob.pos.y - max_dist)
	var y1 := mini(state.height - 1, mob.pos.y + max_dist)
	var x0 := maxi(0, mob.pos.x - max_dist)
	var x1 := mini(state.width - 1, mob.pos.x + max_dist)
	var w := state.width
	for y in range(y0, y1 + 1):
		var row_off := y * w
		for x in range(x0, x1 + 1):
			var t := state.tiles[row_off + x]
			if t.building != "" and t.building_owner >= 0:
				var d := absi(x - mob.pos.x) + absi(y - mob.pos.y)
				if d <= max_dist and d + 1 < best_score:
					best_score = d + 1
					best = t.pos
	return best


static func _choose_step_toward(state: GameState, mob: UnitSim, goal: Vector2i) -> Vector2i:
	var reachable := MovementResolver.get_reachable_tiles(state, mob)
	var best := mob.pos
	var best_d := absi(goal.x - mob.pos.x) + absi(goal.y - mob.pos.y)
	for p in reachable:
		var t := state.get_tile(p)
		if t.terrain in ["water", "void"] or t.is_burning():
			continue
		var d := absi(goal.x - p.x) + absi(goal.y - p.y)
		if d < best_d:
			best_d = d
			best = p
	return best


static func _build_telegraph_for(state: GameState, mob: UnitSim, target_pos: Vector2i, priority: int) -> TelegraphIntent:
	var mdef := GameData.get_mob_def(mob.unit_type)
	var kind := str(mdef.get("telegraph_kind", "directional_melee"))
	var diff := target_pos - mob.pos
	var dist := absi(diff.x) + absi(diff.y)

	var cardinal := Vector2i.ZERO
	if absi(diff.x) >= absi(diff.y):
		cardinal = Vector2i(signi(diff.x), 0)
	else:
		cardinal = Vector2i(0, signi(diff.y))

	var tg := TelegraphIntent.new()
	tg.priority = priority
	tg.kind = kind
	tg.damage = int(mdef.get("telegraph_damage", 2))
	tg.push = int(mdef.get("telegraph_push", 0))
	tg.pull = int(mdef.get("telegraph_pull", 0))
	tg.line_len = int(mdef.get("telegraph_line_len", 1))

	match kind:
		"directional_melee", "directional_ignite":
			if dist != 1:
				return null
			tg.direction = diff
			tg.label = "Tusk Charge" if kind == "directional_melee" else "Firebrand"
		"directional_line":
			if dist > tg.line_len or (diff.x != 0 and diff.y != 0):
				if dist <= 3 and cardinal != Vector2i.ZERO:
					tg.direction = cardinal
				else:
					return null
			else:
				tg.direction = cardinal
			tg.label = "Dragon Breath"
		"lobbed_offset":
			if dist < 1 or dist > 2:
				return null
			tg.offset = diff
			tg.label = "Powder Keg"
		"radial_slam":
			if dist > 1:
				return null
			tg.label = "Club Quake"
		"pull_beam":
			if dist > 2 or cardinal == Vector2i.ZERO:
				return null
			tg.direction = cardinal
			tg.label = "Spectral Hook"
		_:
			return null

	return tg
