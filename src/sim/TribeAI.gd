class_name TribeAI
extends RefCounted

## Capable Rival 4X Tribe AI: handles City level-ups, harvesting, building, tech research,
## unit training, Ruin/Village claiming, Relic abilities, and Polytopia clashes.

static func run_tribe_turn(state: GameState, tribe_id: int, events: Array[SimEvent]) -> void:
	var tr := state.get_tribe(tribe_id)
	if tr == null or tr.eliminated:
		return
	run_tribe_economy(state, tribe_id, events)
	for u in state.get_tribe_units(tribe_id):
		if u.alive:
			run_tribe_unit_step(state, tribe_id, u.id, events)


static func run_tribe_economy(state: GameState, tribe_id: int, events: Array[SimEvent]) -> void:
	var tr := state.get_tribe(tribe_id)
	if tr == null or tr.eliminated:
		return

	# 1. Resolve any pending city level-up choices
	for c in state.get_tribe_cities(tribe_id):
		while not c.pending_level_ups.is_empty():
			var lv := c.pending_level_ups[0]
			var pick := "a" if lv in [2, 3] else "b" # Workshop, City Wall, Relic Slot, Titan!
			EconomySystem.apply_city_level_choice(state, c.id, pick, events)

	# 2. Research affordable high-value techs
	var tech_priority := ["hunting", "organization", "climbing", "riding", "archery", "mining", "forestry", "strategy", "farming", "roads", "smithery", "mathematics", "philosophy"]
	for tid in tech_priority:
		if EconomySystem.can_research_tech(state, tribe_id, tid):
			EconomySystem.research_tech(state, tribe_id, tid, events)
			break

	# 3. Harvest resources & construct economy buildings inside own borders
	for y in range(state.height):
		for x in range(state.width):
			var p := Vector2i(x, y)
			if state.get_tile_owner_tribe(p) != tribe_id:
				continue
			if EconomySystem.can_harvest(state, tribe_id, p):
				EconomySystem.harvest_resource(state, tribe_id, p, events)
			for b_id in ["lumber_hut", "mine", "farm", "sawmill", "forge"]:
				if EconomySystem.can_build(state, tribe_id, p, b_id):
					EconomySystem.construct_building(state, tribe_id, p, b_id, events)
					break

	# Handle any new city level-ups triggered by harvesting/building
	for c in state.get_tribe_cities(tribe_id):
		while not c.pending_level_ups.is_empty():
			var lv := c.pending_level_ups[0]
			var pick := "a" if lv in [2, 3] else "b"
			EconomySystem.apply_city_level_choice(state, c.id, pick, events)

	# 4. Train units in empty cities
	var train_pref := ["swordsman", "archer", "rider", "defender", "warrior"]
	for c in state.get_tribe_cities(tribe_id):
		if state.get_unit_at(c.pos) == null and state.get_city_unit_count(c.id) < c.level:
			for ut in train_pref:
				if EconomySystem.can_train_unit(state, c.id, ut):
					EconomySystem.train_unit(state, c.id, ut, events)
					break


static func run_tribe_unit_step(state: GameState, tribe_id: int, unit_id: int, events: Array[SimEvent]) -> void:
	var u := state.get_unit_by_id(unit_id)
	if u == null or not u.alive or u.tribe_id != tribe_id:
		return

	# Hold position if waiting to auto-capture a Village/City or auto-claim a Ruin/Relic next turn
	var cur_tile := state.get_tile(u.pos)
	var cur_city := state.get_city_at(u.pos)
	var holding_site := (cur_city != null and cur_city.owner_tribe_id != tribe_id) or (cur_tile != null and (
		(cur_tile.is_village and cur_city == null)
		or (cur_tile.ruin != "" and not cur_tile.ruin_claimed)
		or (cur_tile.dropped_relic != "" and (cur_tile.ruin == "" or cur_tile.ruin_claimed))
	))

	# Try moving toward high-value objective (enemy city, village, ruin, relic, or enemy unit)
	if not holding_site and u.can_move():
		var goal := _find_strategic_goal(state, u)
		if goal != Vector2i(-1, -1):
			var reachable := MovementResolver.get_reachable_tiles(state, u)
			var best_p := u.pos
			var best_d := absi(goal.x - u.pos.x) + absi(goal.y - u.pos.y)
			for rp in reachable:
				var rt := state.get_tile(rp)
				if rt.is_burning():
					continue
				var d := absi(goal.x - rp.x) + absi(goal.y - rp.y)
				if d < best_d:
					best_d = d
					best_p = rp
			if best_p != u.pos:
				TurnManager.move_unit(state, u.id, best_p, events)
				if not u.alive:
					return

	# Use Relic/Awakened ability if a strong target is available
	# Pre-filter candidate tiles to those touching at least one hostile unit so we don't clone
	# GameState 25x on empty desert/field tiles!
	if u.can_use_ability():
		var atargets := AbilityResolver.get_valid_targets(state, u)
		var hostiles: Array[Vector2i] = []
		for other in state.units:
			if other.alive and other.tribe_id != tribe_id:
				hostiles.append(other.pos)
		if not hostiles.is_empty():
			var aid := u.get_active_ability_id()
			var aoe_rad := 1 if aid in ["shock_shell", "void_singularity", "judgment_crest", "judgment_drop", "smoke_dash", "void_pull", "storm_conduit"] else 0
			var scored_targets: Array[Dictionary] = []
			for tp in atargets:
				var hits := 0
				for hp: Vector2i in hostiles:
					var d := absi(tp.x - hp.x) + absi(tp.y - hp.y)
					if d == 0:
						hits += 2
					elif d <= aoe_rad:
						hits += 1
				if hits > 0:
					scored_targets.append({ "pos": tp, "hits": hits })
			scored_targets.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a["hits"]) > int(b["hits"]))
			var best_t := Vector2i(-1, -1)
			var best_val := 0
			var cap := mini(scored_targets.size(), 4)
			for i in range(cap):
				var tp: Vector2i = scored_targets[i]["pos"]
				var prev := PreviewEngine.preview_ability(state, u.id, tp)
				if not prev.get("valid", false):
					continue
				var val := (prev["damages"] as Array).size() * 2 + (prev["deaths"] as Array).size() * 6 + (prev["bumps"] as Array).size() * 3
				if val > best_val:
					best_val = val
					best_t = tp
			if best_t != Vector2i(-1, -1):
				AbilityResolver.execute_ability(state, u, best_t, events)
				return

	# Otherwise execute best standard attack
	if u.can_standard_attack():
		var targets := MovementResolver.get_standard_attack_targets(state, u)
		var best_atk := Vector2i(-1, -1)
		var best_score := -999
		for tp in targets:
			var target_u := state.get_unit_at(tp)
			if target_u == null:
				continue
			var clash := CombatMath.compute_standard_clash(state, u, target_u)
			var sc := int(clash["damage"]) * 3 - int(clash["retaliation"]) * 2 + (10 if clash["kills_defender"] else 0)
			if sc > best_score:
				best_score = sc
				best_atk = tp
		if best_atk != Vector2i(-1, -1) and best_score >= 0:
			TurnManager.standard_attack(state, u.id, best_atk, events)
			return

	# Heal if wounded and didn't move
	if u.hp < u.max_hp / 2:
		TurnManager.recover_or_heal_unit(state, u.id, events)


static func _find_strategic_goal(state: GameState, u: UnitSim) -> Vector2i:
	var best := Vector2i(-1, -1)
	var best_score := 9999.0

	# Check enemy cities directly O(C) instead of calling get_city_at() on every tile!
	for city in state.cities:
		if city.owner_tribe_id != u.tribe_id:
			var d := float(absi(city.pos.x - u.pos.x) + absi(city.pos.y - u.pos.y))
			if d - 2.0 < best_score:
				best_score = d - 2.0
				best = city.pos

	# Check neutral villages, unclaimed ruins, dropped relics
	for t in state.tiles:
		if t.is_village:
			var d := float(absi(t.pos.x - u.pos.x) + absi(t.pos.y - u.pos.y))
			if d - 1.5 < best_score:
				best_score = d - 1.5
				best = t.pos
		elif (t.ruin != "" and not t.ruin_claimed) or t.dropped_relic != "":
			var d := float(absi(t.pos.x - u.pos.x) + absi(t.pos.y - u.pos.y))
			if d - 1.0 < best_score:
				best_score = d - 1.0
				best = t.pos

	# Check hostile units
	for other in state.units:
		if not other.alive or other.tribe_id == u.tribe_id:
			continue
		var d := float(absi(other.pos.x - u.pos.x) + absi(other.pos.y - u.pos.y))
		if d < best_score:
			best_score = d
			best = other.pos
	return best
