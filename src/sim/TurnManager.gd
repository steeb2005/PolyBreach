class_name TurnManager
extends RefCounted

const FOREST_CITY_NAMES: Array[String] = [
	"Alderford", "Briarwick", "Oakhold", "Thornvale", "Millbrook",
	"Highwatch", "Redmire", "Stonegate", "Ashford", "Mossglen",
	"Ravenwood", "Ironford", "Greenfall", "Westmarch", "Deepwell",
	"Willowby", "Pinecrest", "Larkspur", "Bramble", "Goldfield",
	"Hearth", "Crowhurst", "Dunmore", "Elderglen", "Frostwick",
	"Hartwell", "Kingsley", "Oakhaven", "Windmere", "Foxglove",
]

const DESERT_CITY_NAMES: Array[String] = [
	"Qadir", "Al-Safa", "Sandspring", "Sunspire", "Mirage",
	"Kharun", "Zafirah", "Dunehaven", "Oasira", "Saffron",
	"Golddune", "Tamarisk", "Kadesh", "Palmyrah", "Dar-Sun",
	"Amberwell", "Shalimar", "Basra", "Sirocco", "El-Noor",
	"Arakis", "Dakhla", "Luxoria", "Petrah", "Rihana",
	"Sahira", "Solara", "Tassili", "Wadi-Zin", "Zahara",
]


static func _pick_random_village_name(state: GameState, is_desert: bool) -> String:
	var pool: Array[String] = DESERT_CITY_NAMES if is_desert else FOREST_CITY_NAMES
	var used: Dictionary = {}
	for c in state.cities:
		used[c.name] = true
	var available: Array[String] = []
	for nm in pool:
		if not used.has(nm):
			available.append(nm)
	if not available.is_empty():
		return available[state.next_rand_int(available.size())]
	return "%s %d" % [pool[state.next_rand_int(pool.size())], state.next_city_id]


static func start_tribe_turn(state: GameState, tribe_id: int, events: Array[SimEvent]) -> void:
	state.active_tribe_id = tribe_id
	var tr := state.get_tribe(tribe_id)
	if tr == null or tr.eliminated:
		return

	# Phase 1: Auto-capture held neutral Villages & enemy Cities (if capturing unit survived!)
	_auto_capture_held_sites(state, tribe_id, events)

	# Hazard Tick & dead-unit cleanup (runs once per round when Tribe 0 begins)
	if tribe_id == 0 and state.turn > 1:
		state.prune_dead_units()
		HazardSystem.process_turn_start_hazards(state, events)

	# Collect Stars
	var income := EconomySystem.calculate_tribe_income(state, tribe_id)
	tr.stars += income
	events.append(SimEvent.make("UPKEEP", Vector2i(-1, -1), Vector2i(-1, -1), income, "stars", "+%d Stars" % income))

	# Reset unit turn flags, heal adjacent to Reliquary
	for u in state.get_tribe_units(tribe_id):
		u.moved_this_turn = false
		u.acted_this_turn = false
		u.ability_used_this_turn = false
		if u.ability_cooldown > 0:
			u.ability_cooldown -= 1
		u.escape_used = false
		u.moved_distance = 0
		u.stunned = false
		# Reliquary passive heal (+4 HP)
		for dir: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1), Vector2i.ZERO]:
			var nt := state.get_tile(u.pos + dir)
			if nt != null and nt.building in ["reliquary", "grand_shrine"] and nt.building_owner == tribe_id:
				if u.hp < u.max_hp:
					var h := mini(4, u.max_hp - u.hp)
					u.hp += h
					events.append(SimEvent.make("HEAL", u.pos, u.pos, h, "reliquary", "+%d HP" % h, u.id))
				break


static func move_unit(state: GameState, unit_id: int, target_pos: Vector2i, events: Array[SimEvent]) -> Dictionary:
	var u := state.get_unit_by_id(unit_id)
	if u == null or not u.can_move():
		return { "ok": false, "discovered": false }
	var reachable := MovementResolver.get_reachable_tiles(state, u)
	if not reachable.has(target_pos):
		return { "ok": false, "discovered": false }

	var old_pos := u.pos
	var dist := absi(target_pos.x - old_pos.x) + absi(target_pos.y - old_pos.y)
	u.face_toward(target_pos - old_pos)
	u.pos = target_pos
	u.moved_distance += dist
	var is_skirmisher_move := false
	if u.acted_this_turn and u.has_skirmisher_escape():
		u.escape_used = true
		is_skirmisher_move = true
	else:
		u.moved_this_turn = true

	events.append(SimEvent.make("MOVE", old_pos, target_pos, dist, "skirmisher_dash" if is_skirmisher_move else "move", "", u.id))
	var newly_revealed := state.reveal_fog(u.tribe_id, u.pos, state.get_effective_vision(u))
	var discovered := newly_revealed > 0

	var tile := state.get_tile(target_pos)
	u.village_entered_turn = state.turn if (tile.is_village and state.get_city_at(target_pos) == null) else -1
	# Entry hazard: Burning tile or Quicksand deals 1 dmg
	if tile.is_burning():
		DisplacementResolver.apply_flat_damage(state, u, 1, -1, events, true, true, null)
		discovered = true
	elif tile.terrain == "desert_quicksand" and not u.has_keyword("flying"):
		DisplacementResolver.apply_flat_damage(state, u, 1, -1, events, false, true, null)
		discovered = true

	if not u.alive:
		return { "ok": true, "discovered": true }

	# Dropped Relic pickup on step (only if not sealed inside an unclaimed Ruin)
	if tile.dropped_relic != "" and (tile.ruin == "" or tile.ruin_claimed):
		if _pickup_relic(state, u, tile, events):
			discovered = true

	# Overwatch tower check
	var pre_hp := u.hp
	DisplacementResolver.trigger_overwatch_towers(state, u, events)
	if u.hp < pre_hp:
		discovered = true

	return { "ok": true, "discovered": discovered }


static func _pickup_relic(state: GameState, u: UnitSim, tile: TileDataSim, events: Array[SimEvent]) -> bool:
	var tr := state.get_tribe(u.tribe_id)
	if tr == null:
		return false
	var new_relic := tile.dropped_relic
	if not u.is_awakened and state.get_tribe_awakened_count(tr.id) >= tr.awakening_cap:
		events.append(SimEvent.make("INFO", u.pos, u.pos, 0, "cap", "Awakening Cap Full!"))
		return false
	var prev_relic := u.relic_id
	u.is_awakened = true
	u.relic_id = new_relic
	tile.dropped_relic = prev_relic # Swap drops previous relic cleanly onto tile
	tr.score += 150
	var rdef := GameData.get_relic_def(new_relic)
	events.append(SimEvent.make("RELIC_PICKUP", u.pos, u.pos, 0, new_relic, "Equipped %s!" % rdef.get("name", new_relic), u.id))
	return true


static func standard_attack(state: GameState, attacker_id: int, target_pos: Vector2i, events: Array[SimEvent]) -> bool:
	var atk_u := state.get_unit_by_id(attacker_id)
	if atk_u == null or not atk_u.can_standard_attack():
		return false
	if not MovementResolver.get_standard_attack_targets(state, atk_u).has(target_pos):
		return false
	var def_u := state.get_unit_at(target_pos)
	if def_u == null or not def_u.alive:
		return false

	atk_u.face_toward(target_pos - atk_u.pos)
	var res := CombatMath.compute_standard_clash(state, atk_u, def_u)
	var dmg := int(res["damage"])
	var retal := int(res["retaliation"])

	var vfx_tag := "arrow" if atk_u.unit_type == "archer" else ("cannonball" if atk_u.unit_type == "mortar" else "slash")
	events.append(SimEvent.make("VFX", atk_u.pos, target_pos, dmg, vfx_tag, "", atk_u.id, def_u.id))
	if def_u.frozen and dmg > 0:
		def_u.frozen = false
		events.append(SimEvent.make("UNFREEZE", def_u.pos, def_u.pos, 0, "frost", "Shattered!", -1, def_u.id))
	if def_u.armor > 0 and dmg > 0:
		def_u.armor = maxi(0, def_u.armor - 1)

	def_u.hp = maxi(0, def_u.hp - dmg)
	events.append(SimEvent.make("DAMAGE", target_pos, target_pos, dmg, "clash", "-%d" % dmg, atk_u.id, def_u.id))

	if def_u.hp <= 0:
		DisplacementResolver.kill_unit(state, def_u, atk_u.tribe_id, events, false, atk_u)
		# Melee advances onto cleared safe tile
		if atk_u.attack_range == 1 and atk_u.alive:
			var t := state.get_tile(target_pos)
			if t != null and MovementResolver.can_unit_enter_tile(state, atk_u, t, state.get_tribe(atk_u.tribe_id)) and state.get_unit_at(target_pos) == null:
				var old := atk_u.pos
				atk_u.pos = target_pos
				atk_u.village_entered_turn = state.turn if (t.is_village and state.get_city_at(target_pos) == null) else -1
				events.append(SimEvent.make("MOVE", old, target_pos, 1, "advance", "", atk_u.id))
				state.reveal_fog(atk_u.tribe_id, atk_u.pos, state.get_effective_vision(atk_u))
				if t.dropped_relic != "" and (t.ruin == "" or t.ruin_claimed):
					_pickup_relic(state, atk_u, t, events)
	elif retal > 0:
		if atk_u.armor > 0:
			atk_u.armor = maxi(0, atk_u.armor - 1)
		atk_u.hp = maxi(0, atk_u.hp - retal)
		events.append(SimEvent.make("DAMAGE", atk_u.pos, atk_u.pos, retal, "retal", "-%d" % retal, def_u.id, atk_u.id))
		if atk_u.hp <= 0:
			DisplacementResolver.kill_unit(state, atk_u, def_u.tribe_id, events, false, def_u)

	atk_u.acted_this_turn = true
	if atk_u.alive and atk_u.has_skirmisher_escape() and not atk_u.escape_used:
		events.append(SimEvent.make("VFX", atk_u.pos, atk_u.pos, 0, "skirmisher_ready", "Hit & Run!", atk_u.id))
	return true


static func _auto_capture_held_sites(state: GameState, tribe_id: int, events: Array[SimEvent]) -> void:
	var tr := state.get_tribe(tribe_id)
	if tr == null or tr.eliminated:
		return
	for u in state.get_tribe_units(tribe_id):
		if not u.alive:
			continue
		var tile := state.get_tile(u.pos)
		if tile == null:
			continue
		var city := state.get_city_at(u.pos)
		if tile.is_village and city == null:
			tile.is_village = false
			var new_city := CitySim.new()
			new_city.is_desert = tile.terrain == "desert"
			new_city.name = _pick_random_village_name(state, new_city.is_desert)
			new_city.owner_tribe_id = tr.id
			new_city.pos = u.pos
			new_city.level = 1
			state.add_city(new_city)
			tr.score += 200
			u.ruins_or_captures += 1
			u.check_veteran_promotion()
			EconomySystem.update_trade_connections(state, tr.id, events)
			events.append(SimEvent.make("CAPTURE", u.pos, u.pos, 0, "village", "Founded %s!" % new_city.name, u.id))
		elif city != null and city.owner_tribe_id != tr.id:
			var old_owner := city.owner_tribe_id
			city.owner_tribe_id = tr.id
			city.connected_to_capital = false
			tr.score += 350
			u.ruins_or_captures += 1
			u.check_veteran_promotion()
			EconomySystem.update_trade_connections(state, tr.id, events)
			events.append(SimEvent.make("CAPTURE", u.pos, u.pos, 0, "city", "Captured %s!" % city.name, u.id))
			_check_victory(state, events)
			if old_owner >= 0 and state.get_tribe_cities(old_owner).is_empty():
				var old_tr := state.get_tribe(old_owner)
				if old_tr != null:
					old_tr.eliminated = true


static func claim_ruin_or_capture(state: GameState, unit_id: int, events: Array[SimEvent]) -> bool:
	var u := state.get_unit_by_id(unit_id)
	if u == null or u.acted_this_turn or u.frozen or u.stunned:
		return false
	var tr := state.get_tribe(u.tribe_id)
	var tile := state.get_tile(u.pos)
	if tr == null or tile == null:
		return false

	# Neutral Villages & enemy Cities auto-capture at the start of the holder's next turn.
	# Claim Ruin remains manual (1 action).
	if tile.ruin != "" and not tile.ruin_claimed:
		var ruin_id := tile.ruin
		tile.ruin_claimed = true
		tr.ruins_claimed += 1
		tr.score += 150
		u.ruins_or_captures += 1
		u.acted_this_turn = true

		match ruin_id:
			"ancient_armory":
				var all_relics := GameData.get_all_relic_ids()
				var chosen := tile.dropped_relic if tile.dropped_relic != "" else all_relics[state.next_rand_int(all_relics.size())]
				tile.dropped_relic = ""
				if not u.is_awakened and state.get_tribe_awakened_count(tr.id) >= tr.awakening_cap:
					tile.dropped_relic = chosen
					events.append(SimEvent.make("RUIN_CLAIM", u.pos, u.pos, 0, chosen, "Armory dropped Relic (Cap Full)", u.id))
				else:
					var old_r := u.relic_id
					u.is_awakened = true
					u.relic_id = chosen
					if old_r != "":
						tile.dropped_relic = old_r
					var rdef := GameData.get_relic_def(chosen)
					events.append(SimEvent.make("RUIN_CLAIM", u.pos, u.pos, 0, chosen, "Claimed %s!" % rdef.get("name", chosen), u.id))
			"elemental_brazier":
				u.fireproof = true
				u.is_awakened = true
				var udef := GameData.get_unit_def(u.unit_type)
				var ups: Dictionary = udef.get("upgrades", {})
				if ups.has("a"):
					var uid_a := str(ups["a"].get("id", ""))
					if not u.has_upgrade(uid_a):
						u.upgrades.append(uid_a)
				events.append(SimEvent.make("RUIN_CLAIM", u.pos, u.pos, 0, "brazier", "Fireproof + Free Upgrade!", u.id))
			"forgotten_vault":
				var bonus := 12 if tile.owner_city_id == -1 else 10
				tr.stars += bonus
				events.append(SimEvent.make("RUIN_CLAIM", u.pos, u.pos, bonus, "stars", "Vault: +%d Stars!" % bonus, u.id))
			"scholars_obelisk":
				var granted := _grant_lowest_free_tech(state, tr.id)
				events.append(SimEvent.make("RUIN_CLAIM", u.pos, u.pos, 0, granted, "Free Tech: %s!" % granted.capitalize(), u.id))
			"abandoned_foundry":
				u.promote_veteran()
				u.special_dmg_bonus += 1
				events.append(SimEvent.make("RUIN_CLAIM", u.pos, u.pos, 1, "foundry", "Veteran +1 Special Dmg!", u.id))
			"watchmans_spire":
				state.reveal_fog(tr.id, u.pos, 6)
				# Reveal every unvisited Ancient Armory
				for y in range(state.height):
					for x in range(state.width):
						var rt := state.get_tile(Vector2i(x, y))
						if rt.ruin == "ancient_armory" and not rt.ruin_claimed:
							state.reveal_fog(tr.id, rt.pos, 1)
				events.append(SimEvent.make("RUIN_CLAIM", u.pos, u.pos, 0, "spire", "Map & Armories Revealed!", u.id))

		if u.check_veteran_promotion():
			events.append(SimEvent.make("VETERAN_UP", u.pos, u.pos, 5, "veteran", "VETERAN! +5 HP", u.id))
		return true

	return false


static func _grant_lowest_free_tech(state: GameState, tribe_id: int) -> String:
	var tr := state.get_tribe(tribe_id)
	for tier in [1, 2, 3]:
		for tid in GameData.techs.keys():
			var tdef: Dictionary = GameData.techs[tid]
			if int(tdef.get("tier", 1)) == tier and not tr.has_tech(tid):
				var pre := str(tdef.get("prereq", ""))
				if pre == "" or tr.has_tech(pre):
					tr.techs.append(tid)
					tr.score += tier * 100
					return str(tdef.get("name", tid))
	tr.stars += 8
	return "+8 Stars"


static func recover_or_heal_unit(state: GameState, unit_id: int, events: Array[SimEvent]) -> bool:
	var u := state.get_unit_by_id(unit_id)
	if u == null or u.acted_this_turn or u.moved_this_turn or u.frozen or u.stunned:
		return false
	if u.has_keyword("heal_others"):
		# Mystic heals adjacent allies +4
		var healed_any := false
		for dir: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var adj := state.get_unit_at(u.pos + dir)
			if adj != null and adj.alive and adj.tribe_id == u.tribe_id and adj.hp < adj.max_hp:
				var h := mini(4, adj.max_hp - adj.hp)
				adj.hp += h
				healed_any = true
				events.append(SimEvent.make("HEAL", adj.pos, adj.pos, h, "heal", "+%d HP" % h, adj.id))
		if healed_any:
			u.acted_this_turn = true
			return true
	if u.hp >= u.max_hp:
		return false
	var in_own := state.get_tile_owner_tribe(u.pos) == u.tribe_id
	var amount := 4 if in_own else 2
	var actual := mini(amount, u.max_hp - u.hp)
	u.hp += actual
	u.acted_this_turn = true
	events.append(SimEvent.make("HEAL", u.pos, u.pos, actual, "recover", "+%d HP" % actual, u.id))
	return true


static func get_telegraph_actors(state: GameState) -> Array[UnitSim]:
	var actors: Array[UnitSim] = []
	for u in state.units:
		if u.alive and u.telegraph != null:
			actors.append(u)
	actors.sort_custom(func(a: UnitSim, b: UnitSim) -> bool: return a.telegraph.priority < b.telegraph.priority)
	return actors


static func execute_telegraphs(state: GameState, events: Array[SimEvent]) -> void:
	for u in get_telegraph_actors(state):
		execute_single_telegraph(state, u.id, events)


static func execute_single_telegraph(state: GameState, actor_id: int, events: Array[SimEvent]) -> bool:
	var u := state.get_unit_by_id(actor_id)
	if u == null or not u.alive or u.telegraph == null:
		return false
	var tg := u.telegraph
	var t := state.get_tile(u.pos)
	if tg.cancelled or u.frozen or u.stunned or (t != null and t.has_smoke()):
		events.append(SimEvent.make("TELEGRAPH_CANCEL", u.pos, u.pos, 0, "cancel", "Blocked!", u.id))
		u.telegraph = null
		return true

	var cells := tg.get_target_cells(u.pos, state.width, state.height)
	events.append(SimEvent.make("TELEGRAPH_FIRE", u.pos, cells[0] if cells.size() > 0 else u.pos, tg.damage, tg.kind, tg.label, u.id))

	match tg.kind:
		"directional_melee":
			for cp in cells:
				var victim := state.get_unit_at(cp)
				if victim != null and victim.alive:
					DisplacementResolver.apply_flat_damage(state, victim, tg.damage, u.tribe_id, events, false, false, u)
					if victim.alive and tg.push > 0:
						DisplacementResolver.push_unit(state, victim, tg.direction, tg.push, u, events)
				else:
					var ct := state.get_tile(cp)
					if ct != null and ct.building != "":
						DisplacementResolver.damage_building(state, cp, 1, events)

		"directional_ignite":
			for cp in cells:
				var victim := state.get_unit_at(cp)
				if victim != null and victim.alive:
					DisplacementResolver.apply_flat_damage(state, victim, tg.damage, u.tribe_id, events, true, false, u)
				DisplacementResolver.ignite_tile(state, cp, events, u.tribe_id)

		"directional_line":
			for cp in cells:
				var victim := state.get_unit_at(cp)
				if victim != null and victim.alive:
					DisplacementResolver.apply_flat_damage(state, victim, tg.damage, u.tribe_id, events, true, false, u)
				DisplacementResolver.ignite_tile(state, cp, events, u.tribe_id)

		"lobbed_offset":
			for cp in cells:
				var victim := state.get_unit_at(cp)
				if victim != null and victim.alive:
					DisplacementResolver.apply_flat_damage(state, victim, tg.damage, u.tribe_id, events, false, false, u)
				else:
					var ct := state.get_tile(cp)
					if ct != null and ct.building != "":
						DisplacementResolver.damage_building(state, cp, 1, events)
				# Knockback orthogonal neighbors away from impact
				for od: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
					var adj := state.get_unit_at(cp + od)
					if adj != null and adj.alive:
						DisplacementResolver.push_unit(state, adj, od, 1, u, events)

		"radial_slam":
			for cp in cells:
				var dir := cp - u.pos
				var victim := state.get_unit_at(cp)
				if victim != null and victim.alive:
					DisplacementResolver.apply_flat_damage(state, victim, tg.damage, u.tribe_id, events, false, false, u)
					if victim.alive and tg.push > 0:
						DisplacementResolver.push_unit(state, victim, dir, tg.push, u, events)
				else:
					var ct := state.get_tile(cp)
					if ct != null and ct.building != "":
						DisplacementResolver.damage_building(state, cp, 1, events)

		"pull_beam":
			for cp in cells:
				var victim := state.get_unit_at(cp)
				if victim != null and victim.alive:
					DisplacementResolver.apply_flat_damage(state, victim, tg.damage, u.tribe_id, events, false, false, u)
					if victim.alive and tg.pull > 0:
						DisplacementResolver.push_unit(state, victim, -tg.direction, tg.pull, u, events)
					break

	u.telegraph = null
	return true


static func check_victory(state: GameState, events: Array[SimEvent]) -> int:
	return _check_victory(state, events)


static func _check_victory(state: GameState, events: Array[SimEvent]) -> int:
	if state.victory_tribe_id >= 0:
		return state.victory_tribe_id

	if state.mode == "glory":
		for tr in state.tribes:
			if not tr.eliminated and tr.score >= 10000:
				state.victory_tribe_id = tr.id
				state.victory_reason = "%s reached 10,000 Glory!" % tr.name
				events.append(SimEvent.make("VICTORY", Vector2i(-1, -1), Vector2i(-1, -1), tr.score, "glory", state.victory_reason))
				return tr.id

	elif state.mode == "perfection":
		if state.turn > state.max_turns:
			var best_tr: TribeSim = state.tribes[0]
			for tr in state.tribes:
				var bonus := 1.25 if tr.buildings_damaged == 0 else 1.0
				tr.score = int(round(float(tr.score) * bonus))
				if tr.score > best_tr.score:
					best_tr = tr
			state.victory_tribe_id = best_tr.id
			state.victory_reason = "Perfection Complete (%d Turns) — Score: %d" % [state.max_turns, best_tr.score]
			events.append(SimEvent.make("VICTORY", Vector2i(-1, -1), Vector2i(-1, -1), best_tr.score, "perfection", state.victory_reason))
			return best_tr.id

	elif state.mode == "domination" and state.tribes.size() > 1:
		var tribes_with_capitals: Array[int] = []
		for c in state.cities:
			if c.is_capital and c.owner_tribe_id >= 0 and not tribes_with_capitals.has(c.owner_tribe_id):
				tribes_with_capitals.append(c.owner_tribe_id)
		if tribes_with_capitals.size() == 1:
			var winner := state.get_tribe(tribes_with_capitals[0])
			state.victory_tribe_id = winner.id
			state.victory_reason = "%s achieved Domination (all Capitals captured)!" % winner.name
			events.append(SimEvent.make("VICTORY", Vector2i(-1, -1), Vector2i(-1, -1), winner.score, "domination", state.victory_reason))
			return winner.id

	return -1
