class_name CombatMath
extends RefCounted


static func round_half_up(v: float) -> int:
	return int(floor(v + 0.5))


static func get_terrain_defense_bonus(state: GameState, defender: UnitSim) -> float:
	var tile := state.get_tile(defender.pos)
	if tile == null:
		return 1.0
	var tr := state.get_tribe(defender.tribe_id)
	var city := state.get_city_at(defender.pos)

	# City defense (requires Fortify keyword)
	if city != null and city.owner_tribe_id == defender.tribe_id and defender.has_keyword("fortify"):
		if city.has_wall:
			return 4.0
		return 1.5

	# Burning Forest strips cover to 1.0
	if tile.terrain == "burning_forest" or tile.terrain == "ash":
		return 1.0

	if tile.terrain in ["forest", "desert_forest"]:
		if defender.is_mob or (tr != null and (tr.has_tech("hunting") or tr.has_tech("archery"))):
			return 1.5
	elif tile.terrain in ["mountain", "desert_mountain"]:
		if defender.is_mob or (tr != null and tr.has_tech("climbing")):
			return 1.5
	elif tile.terrain == "water":
		if tr != null and tr.has_tech("aquatism"):
			return 1.5

	return 1.0


static func compute_standard_clash(state: GameState, attacker: UnitSim, defender: UnitSim) -> Dictionary:
	var atk_stat: float = float(attacker.atk)
	# Veteran passives
	if attacker.is_veteran and attacker.veteran_trait == "momentum" and attacker.moved_distance >= 2:
		atk_stat += 1.0
	var def_tile := state.get_tile(defender.pos)
	if attacker.is_veteran and attacker.veteran_trait == "executioner" and def_tile != null:
		if def_tile.is_burning() or def_tile.terrain == "cracked_ice":
			atk_stat += 1.0

	var aF: float = atk_stat * (float(attacker.hp) / float(maxi(attacker.max_hp, 1)))
	var terrain_bonus: float = get_terrain_defense_bonus(state, defender)
	var dF: float = float(defender.def) * (float(defender.hp) / float(maxi(defender.max_hp, 1))) * terrain_bonus

	var dmg := 0
	var retal := 0
	if aF + dF > 0.0:
		dmg = maxi(0, round_half_up((aF / (aF + dF)) * atk_stat * 4.5))
		retal = maxi(0, round_half_up((dF / (aF + dF)) * float(defender.def) * 4.5))

	# Armor reduces damage by 1 flat per stack
	var final_dmg := maxi(0, dmg - defender.armor)

	# Retaliation only if defender survives, DEF > 0, not frozen/stunned, and attacker within defender range
	var dist := absi(attacker.pos.x - defender.pos.x) + absi(attacker.pos.y - defender.pos.y)
	var can_retal := (defender.hp - final_dmg > 0) and defender.def > 0 and not defender.frozen and not defender.stunned and dist <= defender.attack_range
	var final_retal := maxi(0, retal - attacker.armor) if can_retal else 0

	return {
		"damage": final_dmg,
		"retaliation": final_retal,
		"terrain_bonus": terrain_bonus,
		"kills_defender": (defender.hp - final_dmg) <= 0,
		"kills_attacker": (attacker.hp - final_retal) <= 0,
	}


static func get_bump_damage(state: GameState, source_unit: UnitSim, victim: UnitSim) -> int:
	var dmg := 1
	if source_unit != null:
		if source_unit.is_veteran and source_unit.veteran_trait == "sturdy":
			dmg += 1
		# Adjacent friendly Forge grants +1 Bump dmg
		for dir: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var t := state.get_tile(source_unit.pos + dir)
			if t != null and t.building == "forge" and t.building_owner == source_unit.tribe_id:
				dmg += 1
				break
	if victim != null and not victim.is_mob:
		var v_tribe := state.get_tribe(victim.tribe_id)
		if v_tribe != null and v_tribe.has_tech("smithery"):
			dmg = maxi(0, dmg - 1)
	return dmg
