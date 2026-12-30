class_name DisplacementResolver
extends RefCounted


static func apply_flat_damage(state: GameState, target: UnitSim, amount: int, source_tribe: int, events: Array[SimEvent], is_fire: bool = false, is_hazard: bool = false, source_unit: UnitSim = null) -> int:
	if target == null or not target.alive:
		return 0
	if is_fire and target.fireproof:
		events.append(SimEvent.make("IMMUNE", target.pos, target.pos, 0, "fireproof", "Fireproof!", -1, target.id))
		return 0

	var dmg := amount
	if target.frozen and dmg > 0:
		# Shattering freeze absorbs 1 dmg? GDD: "1 dmg to shatter" -> breaks freeze and deals damage
		target.frozen = false
		events.append(SimEvent.make("UNFREEZE", target.pos, target.pos, 0, "frost", "Shattered!", -1, target.id))

	if target.armor > 0 and dmg > 0:
		var blocked := mini(target.armor, dmg)
		target.armor -= blocked
		dmg -= blocked

	if dmg <= 0:
		return 0

	target.hp = maxi(0, target.hp - dmg)
	var tag := "fire" if is_fire else ("hazard" if is_hazard else "flat")
	events.append(SimEvent.make("DAMAGE", target.pos, target.pos, dmg, tag, "-%d" % dmg, source_unit.id if source_unit != null else -1, target.id))

	if target.hp <= 0:
		kill_unit(state, target, source_tribe, events, false, source_unit)
	return dmg


static func kill_unit(state: GameState, victim: UnitSim, killer_tribe: int, events: Array[SimEvent], drowned: bool = false, killer_unit: UnitSim = null) -> void:
	if victim == null or not victim.alive:
		return
	victim.alive = false
	var death_pos := victim.pos
	events.append(SimEvent.make("UNIT_DIE", death_pos, death_pos, 0, "drown" if drowned else "kill", "%s defeated" % victim.unit_type.capitalize(), killer_unit.id if killer_unit != null else -1, victim.id))

	# Score & Veteran kill attribution
	if killer_tribe >= 0:
		var tr := state.get_tribe(killer_tribe)
		if tr != null:
			if victim.is_mob:
				var mdef := GameData.get_mob_def(victim.unit_type)
				tr.mobs_killed += 1
				tr.score += int(mdef.get("score_value", 150))
			else:
				tr.score += 120
			if drowned:
				tr.hazards_triggered += 1
				tr.score += 75

	if killer_unit != null and killer_unit.alive and not killer_unit.is_mob:
		killer_unit.kills += 1
		if killer_unit.check_veteran_promotion():
			events.append(SimEvent.make("VETERAN_UP", killer_unit.pos, killer_unit.pos, 5, "veteran", "VETERAN! +5 HP", killer_unit.id))

	# Drop-on-Death Relic Rule
	if victim.relic_id != "":
		var drop_pos := death_pos
		var dt := state.get_tile(drop_pos)
		if drowned or dt == null or dt.terrain == "water" or dt.terrain == "void" or dt.dropped_relic != "":
			drop_pos = state.find_nearest_dry_tile(death_pos)
		if state.in_bounds(drop_pos):
			var target_tile := state.get_tile(drop_pos)
			target_tile.dropped_relic = victim.relic_id
			events.append(SimEvent.make("RELIC_DROP", death_pos, drop_pos, 0, victim.relic_id, "Dropped Relic!", victim.id))

	# Flame Imp explodes in fire on death unless drowned
	if not drowned and victim.has_keyword("explode_fire_on_death"):
		events.append(SimEvent.make("VFX", death_pos, death_pos, 0, "fire_burst", "Imp Blast!"))
		ignite_tile(state, death_pos, events, killer_tribe)
		for dir: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var np: Vector2i = death_pos + dir
			if state.in_bounds(np):
				ignite_tile(state, np, events, killer_tribe)
				var adj := state.get_unit_at(np)
				if adj != null and adj.alive:
					apply_flat_damage(state, adj, 1, killer_tribe, events, true, true, null)


static func ignite_tile(state: GameState, pos: Vector2i, events: Array[SimEvent], source_tribe: int = -1) -> void:
	var t := state.get_tile(pos)
	if t == null:
		return
	if t.terrain == "water" or t.terrain == "void" or t.terrain == "mountain" or t.terrain == "ash":
		return
	if t.has_smoke():
		# Smoke smothers fire
		return
	if t.building != "":
		var bdef := GameData.get_building_def(t.building)
		if bdef.get("fireproof", false):
			return

	if t.terrain == "forest":
		t.terrain = "burning_forest"
		t.burn_turns = 2
		events.append(SimEvent.make("IGNITE", pos, pos, 2, "fire", "Forest Ignited!"))
		if source_tribe >= 0:
			var tr := state.get_tribe(source_tribe)
			if tr != null:
				tr.hazards_triggered += 1
				tr.score += 30
	elif t.terrain == "burning_forest":
		t.burn_turns = 2
	elif t.terrain == "ice":
		t.terrain = "cracked_ice"
		events.append(SimEvent.make("ICE_CRACK", pos, pos, 0, "ice", "Ice Cracked!"))
	elif t.terrain == "cracked_ice":
		shatter_ice(state, pos, source_tribe, events)
	elif t.terrain == "field" or t.terrain == "desert":
		t.burn_turns = 1
		events.append(SimEvent.make("IGNITE", pos, pos, 1, "fire", "Tile Scorched!"))


static func shatter_ice(state: GameState, pos: Vector2i, source_tribe: int, events: Array[SimEvent]) -> void:
	var t := state.get_tile(pos)
	if t == null or t.has_causeway:
		return
	t.terrain = "water"
	t.burn_turns = 0
	events.append(SimEvent.make("ICE_SHATTER", pos, pos, 0, "water", "Ice Shattered!"))
	var occupant := state.get_unit_at(pos)
	if occupant != null and occupant.alive:
		_handle_water_entry(state, occupant, source_tribe, events, null)


static func impact_ice(state: GameState, pos: Vector2i, source_tribe: int, events: Array[SimEvent]) -> void:
	var t := state.get_tile(pos)
	if t == null or t.has_causeway:
		return
	if t.terrain == "ice":
		t.terrain = "cracked_ice"
		events.append(SimEvent.make("ICE_CRACK", pos, pos, 0, "ice", "Ice Cracked!"))
	elif t.terrain == "cracked_ice":
		shatter_ice(state, pos, source_tribe, events)


static func push_unit(state: GameState, target: UnitSim, dir: Vector2i, dist: int, source_unit: UnitSim, events: Array[SimEvent]) -> bool:
	if target == null or not target.alive or dir == Vector2i.ZERO or dist <= 0:
		return false
	if target.is_push_immune(dist):
		events.append(SimEvent.make("IMMUNE", target.pos, target.pos, 0, "anchor", "Anchor!", source_unit.id if source_unit != null else -1, target.id))
		return false

	var source_tribe := source_unit.tribe_id if source_unit != null else -1
	var moved_any := false
	var start_pos := target.pos

	for _step in range(dist):
		if not target.alive:
			break
		var next_pos := target.pos + dir
		if not state.in_bounds(next_pos):
			# Map edge acts as hard bumper
			var bdmg := CombatMath.get_bump_damage(state, source_unit, target)
			events.append(SimEvent.make("BUMP", target.pos, next_pos, bdmg, "wall", "Bump! -%d" % bdmg, source_unit.id if source_unit != null else -1, target.id))
			apply_flat_damage(state, target, bdmg, source_tribe, events, false, true, source_unit)
			break

		var next_tile := state.get_tile(next_pos)
		var city := state.get_city_at(next_pos)
		var blocker := state.get_unit_at(next_pos)

		# Collision with another unit
		if blocker != null and blocker.alive:
			var bdmg_target := CombatMath.get_bump_damage(state, source_unit, target)
			var bdmg_blocker := CombatMath.get_bump_damage(state, source_unit, blocker)
			events.append(SimEvent.make("BUMP", target.pos, next_pos, bdmg_target, "unit", "Bump!", source_unit.id if source_unit != null else -1, blocker.id))
			apply_flat_damage(state, target, bdmg_target, source_tribe, events, false, true, source_unit)
			apply_flat_damage(state, blocker, bdmg_blocker, source_tribe, events, false, true, source_unit)
			break

		# Collision with hard bumper (Mountain, City Wall, Solid Building)
		var wall_block := city != null and city.has_wall and city.owner_tribe_id != target.tribe_id
		if next_tile.is_solid_bumper(wall_block):
			var bdmg := CombatMath.get_bump_damage(state, source_unit, target)
			events.append(SimEvent.make("BUMP", target.pos, next_pos, bdmg, "mountain", "Bump! -%d" % bdmg, source_unit.id if source_unit != null else -1, target.id))
			apply_flat_damage(state, target, bdmg, source_tribe, events, false, true, source_unit)
			if next_tile.building != "" and next_tile.building_hp > 0:
				var b_def := GameData.get_building_def(next_tile.building)
				var protect_friendly := source_unit != null and source_unit.is_veteran and source_unit.veteran_trait == "dialed_in" and next_tile.building_owner == source_unit.tribe_id
				if not protect_friendly and b_def.get("solid_bumper", false):
					damage_building(state, next_pos, 1, events)
			break

		# Valid step movement
		var prev_pos := target.pos
		target.pos = next_pos
		moved_any = true
		events.append(SimEvent.make("PUSH", prev_pos, next_pos, 1, "push", "", source_unit.id if source_unit != null else -1, target.id))

		if target.telegraph != null and not target.telegraph.cancelled:
			events.append(SimEvent.make("TELEGRAPH_SHIFT", prev_pos, next_pos, 0, "telegraph", "Aim Shifted!", target.id))

		# Check tile entry hazards
		if next_tile.terrain == "water" and not next_tile.has_causeway:
			_handle_water_entry(state, target, source_tribe, events, source_unit)
			break
		elif next_tile.terrain in ["void", "desert_void"]:
			_handle_void_entry(state, target, source_tribe, events, source_unit)
			break
		elif next_tile.terrain == "desert_quicksand" and not target.has_keyword("flying"):
			apply_flat_damage(state, target, 1, source_tribe, events, false, true, source_unit)
		elif next_tile.is_burning():
			apply_flat_damage(state, target, 1, source_tribe, events, true, true, source_unit)

		if next_tile.building == "firebreak_trench":
			target.escape_used = true
			apply_flat_damage(state, target, 1, source_tribe, events, false, true, source_unit)
		elif next_tile.building == "oil_moat":
			target.oil_soaked = true
			if next_tile.is_burning() or (source_unit != null and source_unit.get_active_ability_id() in ["ember_torch", "ember_arrow"]):
				apply_flat_damage(state, target, 2, source_tribe, events, true, true, source_unit)

		if next_tile.has_smoke() and target.telegraph != null and not target.telegraph.cancelled:
			cancel_telegraph(state, target, source_unit, events, "Smoked!")

		# Check Overwatch Towers within range 2
		trigger_overwatch_towers(state, target, events)

	if moved_any and target.alive and target.pos != start_pos and target.tribe_id >= 0:
		var land_tile := state.get_tile(target.pos)
		target.village_entered_turn = state.turn if (land_tile != null and land_tile.is_village and state.get_city_at(target.pos) == null) else -1
		state.reveal_fog(target.tribe_id, target.pos, state.get_effective_vision(target))
	return moved_any


static func _handle_water_entry(state: GameState, target: UnitSim, source_tribe: int, events: Array[SimEvent], source_unit: UnitSim) -> void:
	target.oil_soaked = false
	var tr := state.get_tribe(target.tribe_id)
	var can_swim := tr != null and (tr.has_tech("sailing") or tr.has_tech("aquatism"))
	if target.has_keyword("flying") or can_swim:
		return
	if target.is_heavy():
		target.move_range = mini(target.move_range, 1)
		events.append(SimEvent.make("DROWN", target.pos, target.pos, 4, "water", "Plunge -4!", -1, target.id))
		apply_flat_damage(state, target, 4, source_tribe, events, false, true, source_unit)
	else:
		events.append(SimEvent.make("DROWN", target.pos, target.pos, target.hp, "water", "Drowned!", -1, target.id))
		kill_unit(state, target, source_tribe, events, true, source_unit)


static func _handle_void_entry(state: GameState, target: UnitSim, source_tribe: int, events: Array[SimEvent], source_unit: UnitSim) -> void:
	if target.has_keyword("flying"):
		return
	if target.is_heavy():
		events.append(SimEvent.make("VOID_KILL", target.pos, target.pos, 5, "void", "Void -5!", -1, target.id))
		apply_flat_damage(state, target, 5, source_tribe, events, false, true, source_unit)
		if target.alive:
			var safe := state.find_nearest_dry_tile(target.pos)
			if state.in_bounds(safe) and state.get_unit_at(safe) == null:
				var old := target.pos
				target.pos = safe
				events.append(SimEvent.make("MOVE", old, safe, 0, "void", "Teleported!", target.id))
	else:
		events.append(SimEvent.make("VOID_KILL", target.pos, target.pos, target.hp, "void", "Erased!", -1, target.id))
		kill_unit(state, target, source_tribe, events, true, source_unit)


static func cancel_telegraph(state: GameState, victim: UnitSim, caster: UnitSim, events: Array[SimEvent], reason: String = "Cancelled!") -> void:
	if victim.telegraph == null or victim.telegraph.cancelled:
		return
	victim.telegraph.cancelled = true
	events.append(SimEvent.make("TELEGRAPH_CANCEL", victim.pos, victim.pos, 0, "cancel", reason, caster.id if caster != null else -1, victim.id))
	# Mystic Siphon veteran trait
	if caster != null and caster.alive and caster.is_veteran and caster.veteran_trait == "siphon":
		var healed := mini(2, caster.max_hp - caster.hp)
		if healed > 0:
			caster.hp += healed
			events.append(SimEvent.make("HEAL", caster.pos, caster.pos, healed, "siphon", "+%d HP" % healed, caster.id))


static func damage_building(state: GameState, pos: Vector2i, dmg: int, events: Array[SimEvent]) -> void:
	var t := state.get_tile(pos)
	if t == null or t.building == "":
		return
	t.building_hp = maxi(0, t.building_hp - dmg)
	if t.building_owner >= 0:
		var tr := state.get_tribe(t.building_owner)
		if tr != null:
			tr.buildings_damaged += 1
	events.append(SimEvent.make("BUILDING_DMG", pos, pos, dmg, t.building, "Building Hit -%d" % dmg))
	if t.building_hp <= 0:
		t.building = ""
		t.building_owner = -1


static func trigger_overwatch_towers(state: GameState, moving_unit: UnitSim, events: Array[SimEvent]) -> void:
	if moving_unit == null or not moving_unit.alive:
		return
	var y0 := maxi(0, moving_unit.pos.y - 2)
	var y1 := mini(state.height - 1, moving_unit.pos.y + 2)
	var x0 := maxi(0, moving_unit.pos.x - 2)
	var x1 := mini(state.width - 1, moving_unit.pos.x + 2)
	for y in range(y0, y1 + 1):
		for x in range(x0, x1 + 1):
			var dist := absi(x - moving_unit.pos.x) + absi(y - moving_unit.pos.y)
			if dist > 2:
				continue
			var p := Vector2i(x, y)
			var t := state.tiles[y * state.width + x]
			if t.building == "overwatch_tower" and not t.overwatch_used and t.building_owner != moving_unit.tribe_id:
				t.overwatch_used = true
				events.append(SimEvent.make("VFX", p, moving_unit.pos, 1, "overwatch", "Overwatch!"))
				apply_flat_damage(state, moving_unit, 1, t.building_owner, events, false, false, null)
				if not moving_unit.alive:
					return
