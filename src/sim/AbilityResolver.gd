class_name AbilityResolver
extends RefCounted


static func get_ability_range_tiles(state: GameState, unit: UnitSim) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	if unit == null or not unit.can_use_ability():
		return out
	var aid := unit.get_active_ability_id()
	var adef := GameData.get_ability_def(aid)
	var rmin := int(adef.get("range_min", 1))
	var rmax := int(adef.get("range_max", 2))
	if unit.is_veteran and unit.veteran_trait == "keen_eye":
		var ut := state.get_tile(unit.pos)
		if ut != null and ut.terrain == "mountain":
			rmax += 1
	var ortho_only := aid in ["ram_punch", "kinetic_gauntlet", "joust_skewer", "shield_brace"] or (aid == "void_pull" and not unit.has_upgrade("void_all4"))
	var y0 := maxi(0, unit.pos.y - rmax)
	var y1 := mini(state.height - 1, unit.pos.y + rmax)
	var x0 := maxi(0, unit.pos.x - rmax)
	var x1 := mini(state.width - 1, unit.pos.x + rmax)
	for y in range(y0, y1 + 1):
		for x in range(x0, x1 + 1):
			var p := Vector2i(x, y)
			var dist := absi(p.x - unit.pos.x) + absi(p.y - unit.pos.y)
			if dist < rmin or dist > rmax:
				continue
			if ortho_only and (p.x != unit.pos.x and p.y != unit.pos.y):
				continue
			if not state.is_tile_revealed(unit.tribe_id, p):
				continue
			out.append(p)
	return out


static func get_valid_targets(state: GameState, unit: UnitSim) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	if unit == null or not unit.can_use_ability():
		return out
	var aid := unit.get_active_ability_id()
	var adef := GameData.get_ability_def(aid)
	var rmin := int(adef.get("range_min", 1))
	var rmax := int(adef.get("range_max", 2))

	# Archer Keen Eye on mountain extends Ember Arrow too
	if unit.is_veteran and unit.veteran_trait == "keen_eye":
		var ut := state.get_tile(unit.pos)
		if ut != null and ut.terrain == "mountain":
			rmax += 1

	var y0 := maxi(0, unit.pos.y - rmax)
	var y1 := mini(state.height - 1, unit.pos.y + rmax)
	var x0 := maxi(0, unit.pos.x - rmax)
	var x1 := mini(state.width - 1, unit.pos.x + rmax)
	for y in range(y0, y1 + 1):
		for x in range(x0, x1 + 1):
			var p := Vector2i(x, y)
			var dist := absi(p.x - unit.pos.x) + absi(p.y - unit.pos.y)
			if dist < rmin or dist > rmax:
				continue
			if not state.is_tile_revealed(unit.tribe_id, p):
				continue
			if _is_target_valid_for(state, unit, aid, p):
				out.append(p)
	return out


static func _is_target_valid_for(state: GameState, unit: UnitSim, aid: String, p: Vector2i) -> bool:
	var tile := state.get_tile(p)
	if tile == null:
		return false
	var occ := state.get_unit_at(p)
	match aid:
		"ram_punch", "kinetic_gauntlet", "joust_skewer":
			# Orthogonal adjacent melee/push
			var d := p - unit.pos
			if d.x != 0 and d.y != 0:
				return false
			return occ != null and occ.tribe_id != unit.tribe_id
		"shield_brace":
			var d := p - unit.pos
			if d.x != 0 and d.y != 0:
				return false
			return occ != null
		"smoke_dash":
			# Must land on an unoccupied passable tile
			if occ != null:
				return false
			if tile.terrain in ["water", "void", "mountain"]:
				return false
			return true
		"shock_shell", "void_singularity", "judgment_crest", "judgment_drop":
			# Can target any tile in range (including enemy-occupied or empty tiles!)
			return true
		"ember_torch", "ember_arrow":
			# Any unit or ignitable terrain (Forest, Ice, Cracked Ice, Oil Moat)
			return occ != null or tile.terrain in ["forest", "ice", "cracked_ice"] or tile.building == "oil_moat"
		"storm_conduit":
			return occ != null and occ.tribe_id != unit.tribe_id
		"frost_sigil":
			return occ != null or tile.terrain == "water"
		"void_pull":
			if unit.has_upgrade("void_all4"):
				return true
			var d := p - unit.pos
			if d.x != 0 and d.y != 0:
				return false
			return occ != null and occ.tribe_id != unit.tribe_id
	return true


static func execute_ability(state: GameState, unit: UnitSim, target_pos: Vector2i, events: Array[SimEvent]) -> bool:
	if unit == null or not unit.can_use_ability():
		return false
	var aid := unit.get_active_ability_id()
	if not get_valid_targets(state, unit).has(target_pos):
		return false

	var bonus := unit.special_dmg_bonus
	var diff := target_pos - unit.pos
	var dir := Vector2i(signi(diff.x), signi(diff.y))
	if dir.x != 0 and dir.y != 0:
		dir = Vector2i(signi(diff.x), 0) if absi(diff.x) >= absi(diff.y) else Vector2i(0, signi(diff.y))

	unit.face_toward(diff)

	match aid:
		"ram_punch", "kinetic_gauntlet":
			var dmg := 1 + bonus + (1 if unit.has_upgrade("ram_dmg") else 0) + (2 if unit.has_upgrade("titan_dmg") else 0)
			var push_d := 2 if (unit.has_upgrade("ram_push2") or unit.has_upgrade("titan_push2")) else 1
			var vfx_tag := "kinetic_gauntlet" if aid == "kinetic_gauntlet" else "kinetic"
			var vfx_lbl := "Kinetic Gauntlet!" if aid == "kinetic_gauntlet" else "Ram Punch!"
			events.append(SimEvent.make("VFX", unit.pos, target_pos, dmg, vfx_tag, vfx_lbl, unit.id))
			var occ := state.get_unit_at(target_pos)
			if occ != null:
				DisplacementResolver.apply_flat_damage(state, occ, dmg, unit.tribe_id, events, false, false, unit)
				if occ.alive:
					DisplacementResolver.push_unit(state, occ, dir, push_d, unit, events)

		"smoke_dash":
			var old_pos := unit.pos
			var smoke_dur := 2 if unit.has_upgrade("smoke_2t") else 1
			unit.pos = target_pos
			events.append(SimEvent.make("MOVE", old_pos, target_pos, 0, "smoke", "Smoke Dash!", unit.id))
			_place_smoke(state, target_pos, smoke_dur, unit, events)
			if unit.has_upgrade("smoke_gust"):
				for od: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
					var adj := state.get_unit_at(target_pos + od)
					if adj != null and adj.tribe_id != unit.tribe_id:
						DisplacementResolver.push_unit(state, adj, od, 1, unit, events)
			state.reveal_fog(unit.tribe_id, unit.pos, state.get_effective_vision(unit))

		"joust_skewer":
			var dmg := 1 + bonus + (1 if unit.has_upgrade("joust_dmg") else 0)
			var old_pos := unit.pos
			events.append(SimEvent.make("VFX", old_pos, target_pos, dmg, "kinetic", "Joust Skewer!"))
			var occ := state.get_unit_at(target_pos)
			if occ != null:
				DisplacementResolver.apply_flat_damage(state, occ, dmg, unit.tribe_id, events, false, false, unit)
				if occ.alive:
					# Push sideways perpendicular if possible, else straight back
					var side := Vector2i(-dir.y, dir.x)
					if not state.in_bounds(occ.pos + side):
						side = dir
					DisplacementResolver.push_unit(state, occ, side, 1, unit, events)
			if unit.has_upgrade("joust_smoke"):
				_place_smoke(state, old_pos, 1, unit, events)

		"ember_arrow", "ember_torch":
			var dmg := 1 + bonus
			var targets: Array[Vector2i] = [target_pos]
			if unit.has_upgrade("ember_line2") and dir != Vector2i.ZERO:
				var next_t := target_pos + dir
				if state.in_bounds(next_t):
					targets.append(next_t)
			if aid == "ember_torch":
				for tp in targets:
					events.append(SimEvent.make("VFX", unit.pos, tp, dmg, "ember_torch", "Ember!" if tp == target_pos else "", unit.id))
			else:
				events.append(SimEvent.make("VFX", unit.pos, target_pos, dmg, "fire", "Ember!", unit.id))
			for tp in targets:
				var occ := state.get_unit_at(tp)
				if occ != null and occ.alive:
					DisplacementResolver.apply_flat_damage(state, occ, dmg, unit.tribe_id, events, true, false, unit)
				DisplacementResolver.ignite_tile(state, tp, events, unit.tribe_id)
				if unit.has_upgrade("ember_push") and occ != null and occ.alive:
					DisplacementResolver.push_unit(state, occ, dir, 1, unit, events)

		"shield_brace":
			var occ := state.get_unit_at(target_pos)
			if occ != null:
				if occ.tribe_id == unit.tribe_id:
					# Swap positions cleanly!
					var u_pos := unit.pos
					unit.pos = occ.pos
					occ.pos = u_pos
					events.append(SimEvent.make("MOVE", u_pos, unit.pos, 0, "swap", "Swapped!", unit.id))
					events.append(SimEvent.make("MOVE", unit.pos, occ.pos, 0, "swap", "", occ.id))
					if unit.has_upgrade("brace_armor"):
						occ.armor += 1
						events.append(SimEvent.make("BUFF", occ.pos, occ.pos, 1, "armor", "+1 Armor", occ.id))
				else:
					var dmg := (2 if unit.has_upgrade("brace_dmg2") else 1) + bonus
					events.append(SimEvent.make("VFX", unit.pos, target_pos, dmg, "kinetic", "Shield Bash!"))
					DisplacementResolver.apply_flat_damage(state, occ, dmg, unit.tribe_id, events, false, false, unit)
					if occ.alive:
						DisplacementResolver.push_unit(state, occ, dir, 1, unit, events)

		"judgment_drop":
			var dmg := 2 + bonus + (1 if unit.has_upgrade("drop_dmg") else 0)
			events.append(SimEvent.make("VFX", unit.pos, target_pos, dmg, "judgment_crest", "Judgment Drop!", unit.id))
			var center_u := state.get_unit_at(target_pos)
			if center_u != null and center_u.alive:
				DisplacementResolver.apply_flat_damage(state, center_u, dmg, unit.tribe_id, events, false, false, unit)
			if unit.has_upgrade("drop_crater"):
				DisplacementResolver.impact_ice(state, target_pos, unit.tribe_id, events)
				var tt := state.get_tile(target_pos)
				if tt != null and tt.is_burning():
					tt.burn_turns = 0
					if tt.terrain == "burning_forest":
						tt.terrain = "ash"
			else:
				DisplacementResolver.impact_ice(state, target_pos, unit.tribe_id, events)
			for od: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				var np: Vector2i = target_pos + od
				var adj := state.get_unit_at(np)
				if adj != null and adj.alive and adj.id != unit.id:
					DisplacementResolver.push_unit(state, adj, od, 1, unit, events)

		"shock_shell":
			var dmg := 1 + bonus + (2 if unit.has_upgrade("shell_dmg2") else 0)
			events.append(SimEvent.make("VFX", unit.pos, target_pos, dmg, "kinetic", "Shock Shell!", unit.id))
			var center_u := state.get_unit_at(target_pos)
			if center_u != null and center_u.alive:
				DisplacementResolver.apply_flat_damage(state, center_u, dmg, unit.tribe_id, events, false, false, unit)
			DisplacementResolver.impact_ice(state, target_pos, unit.tribe_id, events)
			if unit.has_upgrade("shell_ignite"):
				DisplacementResolver.ignite_tile(state, target_pos, events, unit.tribe_id)
			# Push all 4 orthogonal neighbors outward 1 tile
			for od: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				var adj := state.get_unit_at(target_pos + od)
				if adj != null and adj.alive and adj.id != unit.id:
					DisplacementResolver.push_unit(state, adj, od, 1, unit, events)

		"judgment_crest":
			var dmg := 2 + bonus
			events.append(SimEvent.make("VFX", unit.pos, target_pos, dmg, "judgment_crest", "Judgment Crest!", unit.id))
			var center_u := state.get_unit_at(target_pos)
			if center_u != null and center_u.alive:
				DisplacementResolver.apply_flat_damage(state, center_u, dmg, unit.tribe_id, events, false, false, unit)
			DisplacementResolver.impact_ice(state, target_pos, unit.tribe_id, events)
			for od: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				var adj := state.get_unit_at(target_pos + od)
				if adj != null and adj.alive and adj.id != unit.id:
					DisplacementResolver.push_unit(state, adj, od, 1, unit, events)

		"storm_conduit":
			var dmg := 2 + bonus
			var occ := state.get_unit_at(target_pos)
			events.append(SimEvent.make("VFX", unit.pos, target_pos, dmg, "storm_primary", "Chain Lightning!", unit.id, occ.id if occ != null else -1))
			if occ != null and occ.alive:
				var hit_ids: Array[int] = [occ.id]
				_storm_hit(state, occ, dmg, unit, events)
				# Jump 1 dmg to up to 2 connected adjacent/wet foes
				var frontier: Array[Vector2i] = [occ.pos]
				var jumped := 0
				while frontier.size() > 0 and jumped < 2:
					var cur := frontier.pop_front() as Vector2i
					for od: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
						var np: Vector2i = cur + od
						var adj := state.get_unit_at(np)
						if adj != null and adj.alive and adj.tribe_id != unit.tribe_id and not hit_ids.has(adj.id):
							hit_ids.append(adj.id)
							jumped += 1
							events.append(SimEvent.make("VFX", cur, np, 1, "storm_chain", "Arc!", unit.id, adj.id))
							_storm_hit(state, adj, 1, unit, events)
							frontier.append(np)
							if jumped >= 2:
								break

		"void_singularity":
			events.append(SimEvent.make("VFX", unit.pos, target_pos, 0, "void_singularity", "Void Singularity!", unit.id))
			# Pull all 4 orthogonal neighbors 1 tile inward toward target_pos (clockwise from North)
			for od: Vector2i in [Vector2i(0, -1), Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0)]:
				var adj := state.get_unit_at(target_pos + od)
				if adj != null and adj.alive:
					DisplacementResolver.push_unit(state, adj, -od, 1, unit, events)

		"void_pull":
			events.append(SimEvent.make("VFX", unit.pos, target_pos, 0, "void", "Void Pull!"))
			if unit.has_upgrade("void_all4"):
				for od: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
					var adj := state.get_unit_at(target_pos + od)
					if adj != null and adj.alive:
						DisplacementResolver.push_unit(state, adj, -od, 1, unit, events)
						if unit.has_upgrade("void_stun") and adj.alive:
							adj.stunned = true
							DisplacementResolver.cancel_telegraph(state, adj, unit, events, "Stunned!")
			else:
				var occ := state.get_unit_at(target_pos)
				if occ != null and occ.alive:
					DisplacementResolver.push_unit(state, occ, -dir, 1, unit, events)
					if unit.has_upgrade("void_stun") and occ.alive:
						occ.stunned = true
						DisplacementResolver.cancel_telegraph(state, occ, unit, events, "Stunned!")

		"frost_sigil":
			var occ_pre := state.get_unit_at(target_pos)
			events.append(SimEvent.make("VFX", unit.pos, target_pos, 0, "frost_sigil", "Frost Sigil!", unit.id, occ_pre.id if occ_pre != null else -1))
			var tt := state.get_tile(target_pos)
			if tt != null and tt.terrain == "water":
				tt.terrain = "ice"
				events.append(SimEvent.make("FREEZE", target_pos, target_pos, 0, "ice", "Water Frozen!"))
			var occ := state.get_unit_at(target_pos)
			if occ != null and occ.alive:
				occ.frozen = true
				events.append(SimEvent.make("FREEZE", target_pos, target_pos, 0, "frost", "Frozen!", unit.id, occ.id))
				DisplacementResolver.cancel_telegraph(state, occ, unit, events, "Frozen!")

	unit.acted_this_turn = true
	unit.ability_used_this_turn = true
	unit.ability_cooldown = unit.get_ability_cooldown_turns()
	if unit.alive and unit.has_skirmisher_escape() and not unit.escape_used:
		events.append(SimEvent.make("VFX", unit.pos, unit.pos, 0, "skirmisher_ready", "Hit & Run!", unit.id))
	return true


static func _storm_hit(state: GameState, victim: UnitSim, dmg: int, caster: UnitSim, events: Array[SimEvent]) -> void:
	var t := state.get_tile(victim.pos)
	var is_wet := t != null and t.terrain in ["water", "ice", "cracked_ice"]
	DisplacementResolver.apply_flat_damage(state, victim, dmg, caster.tribe_id, events, false, false, caster)
	if victim.alive and is_wet:
		DisplacementResolver.cancel_telegraph(state, victim, caster, events, "Shocked!")


static func _place_smoke(state: GameState, pos: Vector2i, turns: int, caster: UnitSim, events: Array[SimEvent]) -> void:
	var t := state.get_tile(pos)
	if t == null:
		return
	t.smoke_turns = maxi(t.smoke_turns, turns)
	if t.is_burning():
		t.burn_turns = 0
		if t.terrain == "burning_forest":
			t.terrain = "ash"
		events.append(SimEvent.make("EXTINGUISH", pos, pos, 0, "smoke", "Smothered!"))
	events.append(SimEvent.make("SMOKE", pos, pos, turns, "smoke", "Smoke!"))
	# Smoke also cancels telegraphs on adjacent tiles if smoke_dash? GDD: unit standing inside smoke cancels telegraph
	var occ := state.get_unit_at(pos)
	if occ != null and occ.alive and occ.id != caster.id:
		DisplacementResolver.cancel_telegraph(state, occ, caster, events, "Smoked!")
