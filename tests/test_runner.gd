extends SceneTree

var passed: int = 0
var failed: int = 0


func _init() -> void:
	print("=== PolyBreach Headless Simulation Test Suite ===")
	GameData.ensure_loaded()
	_test_data_loaded()
	_test_polytopia_combat_math()
	_test_bump_drown_void_ice()
	_test_relic_abilities_and_preview()
	_test_economy_tech_and_relic_drop()
	_test_turn6_worked_scenario()
	_test_move_before_attack()
	_test_auto_capture_on_next_turn()
	_test_desert_resources()
	_test_map_gen_and_ai_soak()
	print("=================================================")
	print("Results: %d passed, %d failed" % [passed, failed])
	quit(0 if failed == 0 else 1)


func assert_true(cond: bool, msg: String) -> void:
	if cond:
		passed += 1
	else:
		failed += 1
		push_error("FAIL: " + msg)
		print("FAIL: " + msg)


func assert_eq(a: Variant, b: Variant, msg: String) -> void:
	if a == b:
		passed += 1
	else:
		failed += 1
		var err := "FAIL: %s (expected %s, got %s)" % [msg, str(b), str(a)]
		push_error(err)
		print(err)


func _make_basic_state(w: int = 8, h: int = 8) -> GameState:
	var s := GameState.new()
	s.fog_enabled = false
	s.init_grid(w, h)
	var t0 := TribeSim.new()
	t0.id = 0
	t0.stars = 20
	t0.techs.assign(["climbing", "hunting", "archery", "mining", "forestry", "mathematics", "roads"])
	t0.init_fog(w * h, true)
	var t1 := TribeSim.new()
	t1.id = 1
	t1.stars = 20
	t1.faction_color = "red"
	t1.init_fog(w * h, true)
	s.tribes.append(t0)
	s.tribes.append(t1)
	return s


func _test_data_loaded() -> void:
	assert_eq(GameData.units.size(), 9, "9 playable units (8 classes + Titan)")
	assert_eq(GameData.relics.size(), 7, "7 core Relics")
	assert_eq(GameData.techs.size(), 25, "5 branches x 5 techs = 25 techs")
	assert_eq(GameData.mobs.size(), 6, "6 neutral map mobs")
	assert_eq(GameData.ruins.size(), 6, "6 ruin types")


func _test_polytopia_combat_math() -> void:
	var s := _make_basic_state()
	# Full-HP Warrior (ATK 2, DEF 2) vs Full-HP Warrior (ATK 2, DEF 2) on Open Field (1.0x)
	# aF = 2, dF = 2 => Damage = round(0.5 * 2 * 4.5) = round(4.5) = 5; Retaliation = 5
	var w1 := s.add_unit(UnitSim.create_playable(0, 0, "warrior", Vector2i(2, 2)))
	var w2 := s.add_unit(UnitSim.create_playable(0, 1, "warrior", Vector2i(3, 2)))
	var res := CombatMath.compute_standard_clash(s, w1, w2)
	assert_eq(res["damage"], 5, "Full-HP Warrior vs Warrior deals 5 dmg")
	assert_eq(res["retaliation"], 5, "Full-HP Warrior vs Warrior retaliates 5 dmg")

	# City Wall (4.0x DEF) drastically reduces damage
	var c := CitySim.new()
	c.owner_tribe_id = 1
	c.pos = Vector2i(3, 2)
	c.has_wall = true
	s.add_city(c)
	var res_wall := CombatMath.compute_standard_clash(s, w1, w2)
	assert_true(int(res_wall["damage"]) < int(res["damage"]), "City Wall x4 reduces clash damage")


func _test_bump_drown_void_ice() -> void:
	var s := _make_basic_state()
	var ev: Array[SimEvent] = []
	s.get_tile(Vector2i(4, 2)).terrain = "mountain"
	s.get_tile(Vector2i(1, 2)).terrain = "water"
	s.get_tile(Vector2i(2, 5)).terrain = "ice"
	s.get_tile(Vector2i(6, 2)).terrain = "void"

	var pusher := s.add_unit(UnitSim.create_playable(0, 0, "warrior", Vector2i(2, 2)))
	var mob := s.add_unit(UnitSim.create_mob(0, "dire_boar", Vector2i(3, 2)))
	# Push mob east into Mountain (4, 2) -> stays at (3, 2), takes 1 Bump dmg (10 -> 9)
	DisplacementResolver.push_unit(s, mob, Vector2i(1, 0), 1, pusher, ev)
	assert_eq(mob.pos, Vector2i(3, 2), "Mountain stops push")
	assert_eq(mob.hp, 9, "Mountain bump deals 1 dmg")

	# Push another mob west into Water (1, 2) -> instant drown!
	var mob2 := s.add_unit(UnitSim.create_mob(0, "flame_imp", Vector2i(2, 2)))
	mob2.pos = Vector2i(2, 3)
	s.get_tile(Vector2i(1, 3)).terrain = "water"
	DisplacementResolver.push_unit(s, mob2, Vector2i(-1, 0), 1, pusher, ev)
	assert_true(not mob2.alive, "Flame Imp drowns in water without exploding")

	# Ice -> Cracked Ice -> Water shatter drowns occupant
	var mob3 := s.add_unit(UnitSim.create_mob(0, "goblin_sapper", Vector2i(2, 5)))
	DisplacementResolver.impact_ice(s, Vector2i(2, 5), 0, ev)
	assert_eq(s.get_tile(Vector2i(2, 5)).terrain, "cracked_ice", "1st impact cracks ice")
	assert_true(mob3.alive, "Mob survives cracked ice")
	DisplacementResolver.impact_ice(s, Vector2i(2, 5), 0, ev)
	assert_eq(s.get_tile(Vector2i(2, 5)).terrain, "water", "2nd impact shatters ice into water")
	assert_true(not mob3.alive, "Mob drowns when ice shatters beneath it")

	# Void erases standard mob
	var mob4 := s.add_unit(UnitSim.create_mob(0, "chain_wraith", Vector2i(5, 2)))
	DisplacementResolver.push_unit(s, mob4, Vector2i(1, 0), 1, pusher, ev)
	assert_true(not mob4.alive, "Void chasm erases standard mob")


func _test_relic_abilities_and_preview() -> void:
	var s := _make_basic_state()
	var mystic := s.add_unit(UnitSim.create_playable(0, 0, "mystic", Vector2i(2, 3)))
	mystic.is_awakened = true
	mystic.relic_id = "void_singularity"
	var m1 := s.add_unit(UnitSim.create_mob(0, "dire_boar", Vector2i(4, 2)))
	var m2 := s.add_unit(UnitSim.create_mob(0, "dire_boar", Vector2i(4, 4)))
	# Preview Void Singularity on (4, 3): m1 moves to (4, 3), then m2 tries to pull into (4, 3) and BUMPS m1!
	var prev := PreviewEngine.preview_ability(s, mystic.id, Vector2i(4, 3))
	assert_true(prev["valid"], "Void Singularity preview is valid")
	assert_eq(m1.pos, Vector2i(4, 2), "Preview did not mutate real GameState")
	assert_true((prev["bumps"] as Array).size() == 1, "Preview detected exact Bump collision from Void Pull")

	var ev: Array[SimEvent] = []
	AbilityResolver.execute_ability(s, mystic, Vector2i(4, 3), ev)
	assert_eq(m1.pos, Vector2i(4, 3), "m1 pulled to center")
	assert_eq(m2.pos, Vector2i(4, 4), "m2 bumped into m1 and stopped")
	assert_eq(m1.hp, 9, "m1 took 1 Bump dmg")
	assert_eq(m2.hp, 9, "m2 took 1 Bump dmg")
	assert_eq(mystic.ability_cooldown, 3, "Void Singularity enters 3-turn cooldown after cast")
	TurnManager.start_tribe_turn(s, 0, ev)
	assert_eq(mystic.ability_cooldown, 2, "Void Singularity cooldown decrements to 2 on next turn")
	assert_true(not mystic.can_use_ability(), "Void Singularity cannot be cast back-to-back")
	TurnManager.start_tribe_turn(s, 0, ev)
	assert_eq(mystic.ability_cooldown, 1, "Void Singularity cooldown decrements to 1")
	assert_true(not mystic.can_use_ability(), "Void Singularity still recharging")
	TurnManager.start_tribe_turn(s, 0, ev)
	assert_eq(mystic.ability_cooldown, 0, "Void Singularity cooldown reaches 0")
	assert_true(mystic.can_use_ability(), "Void Singularity ready again after cooldown")

	# Judgment Crest & Judgment Drop: ranged sky strike (can target enemies, caster stays put, no self-push)
	for aid_kind: String in ["judgment_crest", "judgment_drop"]:
		var sj := _make_basic_state()
		var ju := sj.add_unit(UnitSim.create_playable(0, 0, "swordsman" if aid_kind == "judgment_drop" else "warrior", Vector2i(3, 3)))
		ju.is_awakened = true
		ju.relic_id = "" if aid_kind == "judgment_drop" else "judgment_crest"
		var j_center := sj.add_unit(UnitSim.create_mob(0, "dire_boar", Vector2i(4, 3)))
		var j_side := sj.add_unit(UnitSim.create_mob(0, "dire_boar", Vector2i(5, 3)))
		var j_hp := j_center.hp
		var j_ev: Array[SimEvent] = []
		assert_true(AbilityResolver.get_valid_targets(sj, ju).has(Vector2i(4, 3)), "%s can target occupied enemy tile" % aid_kind)
		assert_true(AbilityResolver.execute_ability(sj, ju, Vector2i(4, 3), j_ev), "%s executed at range 1" % aid_kind)
		assert_eq(ju.pos, Vector2i(3, 3), "%s caster stays on own tile (no jump, no self-push)" % aid_kind)
		assert_eq(j_center.hp, j_hp - 2, "%s deals 2 flat dmg at center" % aid_kind)
		assert_eq(j_side.pos, Vector2i(6, 3), "%s pushes adjacent enemy outward" % aid_kind)


func _test_economy_tech_and_relic_drop() -> void:
	var s := _make_basic_state()
	var c1 := CitySim.new()
	c1.owner_tribe_id = 0
	c1.pos = Vector2i(1, 1)
	c1.level = 1
	c1.is_capital = true
	s.add_city(c1)
	var c2 := CitySim.new()
	c2.owner_tribe_id = 0
	c2.pos = Vector2i(4, 1)
	c2.level = 1
	s.add_city(c2)

	# 2 cities => Tier 2 tech cost = (2 * 2) + 4 = 8
	assert_eq(EconomySystem.get_tech_cost(s, 0, "riding"), 6, "Tier 1 with 2 cities = 6 Stars")
	assert_eq(EconomySystem.get_tech_cost(s, 0, "strategy"), 8, "Tier 2 with 2 cities = 8 Stars")
	# Philosophy -33% discount (ceil(8 * 0.67) = 6)
	s.get_tribe(0).techs.append("philosophy")
	assert_eq(EconomySystem.get_tech_cost(s, 0, "strategy"), 6, "Philosophy reduces 8 Stars -> 6 Stars")

	# Drop-on-death Relic rule
	var ev: Array[SimEvent] = []
	var hero := s.add_unit(UnitSim.create_playable(0, 0, "warrior", Vector2i(3, 4)))
	hero.is_awakened = true
	hero.relic_id = "frost_sigil"
	DisplacementResolver.kill_unit(s, hero, 1, ev, false, null)
	assert_eq(s.get_tile(Vector2i(3, 4)).dropped_relic, "frost_sigil", "Dead Awakened unit drops Relic on tile")

	# Melee kill auto-advance moves onto dropped Relic, but must hold 1 turn to claim it
	var killer := s.add_unit(UnitSim.create_playable(0, 0, "swordsman", Vector2i(5, 5)))
	var victim := s.add_unit(UnitSim.create_playable(0, 1, "scout", Vector2i(6, 5)))
	victim.hp = 1
	victim.is_awakened = true
	victim.relic_id = "ember_torch"
	assert_true(TurnManager.standard_attack(s, killer.id, victim.pos, ev), "Swordsman kills enemy carrying Relic")
	assert_eq(killer.pos, Vector2i(6, 5), "Swordsman auto-advanced onto defeated enemy tile")
	assert_true(not killer.is_awakened and killer.relic_id == "", "Relic is NOT claimed immediately on kill-advance")
	assert_eq(s.get_tile(Vector2i(6, 5)).dropped_relic, "ember_torch", "Tile keeps dropped Relic until next turn")
	s.turn = 2
	TurnManager.start_tribe_turn(s, 0, ev)
	assert_true(killer.is_awakened and killer.relic_id == "ember_torch", "Swordsman claimed dropped Relic after holding 1 turn")
	assert_eq(s.get_tile(Vector2i(6, 5)).dropped_relic, "", "Tile no longer holds the claimed Relic")


func _test_turn6_worked_scenario() -> void:
	var s := ScenarioFactory.create_turn6_showcase()
	var ev: Array[SimEvent] = []

	var cap := s.get_city_at(Vector2i(2, 3))
	var mortar := s.get_unit_at(Vector2i(2, 4))
	var archer := s.get_unit_at(Vector2i(4, 5))
	var warrior := s.get_unit_at(Vector2i(2, 6))
	var beetle_a := s.get_unit_at(Vector2i(5, 3))
	var beetle_b := s.get_unit_at(Vector2i(5, 5))
	var sawmill_hp_before := s.get_tile(Vector2i(4, 3)).building_hp

	# Step 2: Economy — Build Mine (5 Stars) on Ore Mountain (2, 2) -> Capital reaches Level 3 -> Pick City Wall!
	assert_true(EconomySystem.construct_building(s, 0, Vector2i(2, 2), "mine", ev), "Built Mine on Ore Mountain")
	assert_eq(cap.level, 3, "Capital leveled up to Level 3")
	assert_true(EconomySystem.apply_city_level_choice(s, cap.id, "a", ev), "Selected City Wall at Level 3")
	assert_true(cap.has_wall, "Capital now has City Wall")

	# Step 3: Mortar fires Shock Shell at empty tile (5, 4) between Beetle A & Beetle B
	var prev := PreviewEngine.preview_ability(s, mortar.id, Vector2i(5, 4))
	assert_true(prev["valid"], "Shock Shell preview valid")
	assert_true((prev["telegraph_changes"] as Array).size() >= 2, "Preview detects both Beetles' shifted telegraphs")
	assert_true(AbilityResolver.execute_ability(s, mortar, Vector2i(5, 4), ev), "Mortar fired Shock Shell")
	assert_eq(beetle_a.pos, Vector2i(5, 2), "Beetle A pushed north away from Sawmill")
	assert_eq(beetle_b.pos, Vector2i(5, 6), "Beetle B pushed south into Forest")

	# Step 4: Archer fires Ember Arrow at Beetle B inside Forest (5, 6)
	assert_true(AbilityResolver.execute_ability(s, archer, Vector2i(5, 6), ev), "Archer fired Ember Arrow")
	assert_eq(beetle_b.hp, 5, "Beetle B took 1 flat fire dmg (6 -> 5)")
	assert_eq(s.get_tile(Vector2i(5, 6)).terrain, "burning_forest", "Forest ignited into Burning Forest")
	assert_eq(CombatMath.get_terrain_defense_bonus(s, beetle_b), 1.0, "Burning Forest strips 1.5x cover down to 1.0x")

	# Step 5: Warrior moves onto Ancient Armory (3, 6) — held until start of next turn
	var mv := TurnManager.move_unit(s, warrior.id, Vector2i(3, 6), ev)
	assert_true(mv["ok"], "Warrior moved onto Ancient Armory")
	assert_true(not TurnManager.claim_ruin_or_capture(s, warrior.id, ev), "Ancient Armory cannot be claimed immediately")
	assert_true(not warrior.is_awakened and not s.get_tile(Vector2i(3, 6)).ruin_claimed, "Ruin stays unclaimed until next turn")

	# Step 6: End Turn Telegraph Execution + Start of Turn 7 (claims Armory & ticks fire)
	TurnManager.execute_telegraphs(s, ev)
	assert_eq(s.get_tile(Vector2i(4, 3)).building_hp, sawmill_hp_before, "Sawmill survived untouched because Beetle A was shifted!")

	s.turn += 1
	TurnManager.start_tribe_turn(s, 0, ev)
	assert_true(warrior.is_awakened and warrior.relic_id == "kinetic_gauntlet", "Warrior ascended with Kinetic Gauntlet after holding 1 turn")
	assert_eq(beetle_b.hp, 4, "Burning Forest ticked 1 Fire dmg onto Beetle B (5 -> 4)")


func _test_move_before_attack() -> void:
	var s := _make_basic_state()
	var ev: Array[SimEvent] = []
	var w := s.add_unit(UnitSim.create_playable(0, 0, "warrior", Vector2i(2, 2)))
	var enemy := s.add_unit(UnitSim.create_playable(0, 1, "defender", Vector2i(3, 2)))

	# Attacking first prevents moving afterwards
	assert_true(TurnManager.standard_attack(s, w.id, enemy.pos, ev), "Warrior can attack before moving")
	assert_true(not w.moved_this_turn, "Warrior has not moved yet")
	assert_true(not w.can_move(), "Warrior cannot move after attacking")
	assert_eq(MovementResolver.get_reachable_tiles(s, w).size(), 0, "No reachable tiles after attacking")
	assert_true(not TurnManager.move_unit(s, w.id, Vector2i(1, 2), ev)["ok"], "move_unit rejects move after attacking")

	# Rider without Skirmisher's Sigil cannot move after attacking
	var r := s.add_unit(UnitSim.create_playable(0, 0, "rider", Vector2i(2, 4)))
	var enemy2 := s.add_unit(UnitSim.create_playable(0, 1, "defender", Vector2i(3, 4)))
	assert_true(TurnManager.move_unit(s, r.id, Vector2i(2, 5), ev)["ok"], "Rider can move first")
	assert_true(r.can_standard_attack(), "Rider with Dash can still attack after moving")
	r.pos = Vector2i(2, 4)
	assert_true(TurnManager.standard_attack(s, r.id, enemy2.pos, ev), "Rider attacks after moving")
	assert_true(not r.can_move(), "Rider cannot move after attacking")

	# Skirmisher's Sigil passive relic grants 1 post-attack move (Attack -> Move AND Move -> Attack -> Move)
	var sk := s.add_unit(UnitSim.create_playable(0, 0, "warrior", Vector2i(5, 2)))
	sk.is_awakened = true
	sk.relic_id = "skirmishers_sigil"
	var enemy3 := s.add_unit(UnitSim.create_playable(0, 1, "defender", Vector2i(6, 2)))
	assert_true(not sk.can_use_ability(), "Skirmisher's Sigil is passive (not an active ability)")
	assert_true(TurnManager.standard_attack(s, sk.id, enemy3.pos, ev), "Skirmisher attacks before moving")
	assert_true(sk.can_move(), "Skirmisher's Sigil allows moving after attacking")
	assert_true(TurnManager.move_unit(s, sk.id, Vector2i(4, 2), ev)["ok"], "Skirmisher moves after attacking")
	assert_true(not sk.can_move(), "Skirmisher cannot move a second time after using post-attack move")

	var sk2 := s.add_unit(UnitSim.create_playable(0, 0, "rider", Vector2i(5, 5)))
	sk2.is_awakened = true
	sk2.relic_id = "skirmishers_sigil"
	var enemy4 := s.add_unit(UnitSim.create_playable(0, 1, "defender", Vector2i(6, 5)))
	assert_true(TurnManager.move_unit(s, sk2.id, Vector2i(5, 4), ev)["ok"], "Skirmisher Rider moves first")
	sk2.pos = Vector2i(5, 5)
	assert_true(TurnManager.standard_attack(s, sk2.id, enemy4.pos, ev), "Skirmisher Rider attacks after moving")
	assert_true(sk2.can_move(), "Skirmisher Rider can escape after Move -> Attack")
	assert_true(TurnManager.move_unit(s, sk2.id, Vector2i(4, 5), ev)["ok"], "Skirmisher Rider escapes 1x")
	assert_true(not sk2.can_move(), "Skirmisher Rider escape is consumed")


func _test_auto_capture_on_next_turn() -> void:
	var s := _make_basic_state()
	var ev: Array[SimEvent] = []
	# 1. Neutral village auto-captures at start of holder's next turn without manual click
	s.get_tile(Vector2i(2, 2)).is_village = true
	var u := s.add_unit(UnitSim.create_playable(0, 0, "warrior", Vector2i(2, 2)))
	assert_true(not TurnManager.claim_ruin_or_capture(s, u.id, ev), "Village capture no longer manual click")
	assert_true(s.get_tile(Vector2i(2, 2)).is_village, "Village stays unclaimed during current turn")
	s.turn = 2
	TurnManager.start_tribe_turn(s, 0, ev)
	assert_true(not s.get_tile(Vector2i(2, 2)).is_village, "Village converted on next turn start")
	var founded := s.get_city_at(Vector2i(2, 2))
	assert_true(founded != null and founded.owner_tribe_id == 0, "Founded city belongs to holder")
	assert_true(founded != null and not founded.is_desert, "Field village does NOT become a desert city")
	assert_true(founded != null and not founded.name.begins_with("Outpost"), "Claimed village gets a random name (got: %s)" % founded.name)

	# 1b. Sand-tile village auto-captures as a desert city (and clone preserves is_desert + unique name)
	var sand_t := s.get_tile(Vector2i(4, 2))
	sand_t.terrain = "desert"
	sand_t.is_village = true
	var u_sand := s.add_unit(UnitSim.create_playable(0, 0, "warrior", Vector2i(4, 2)))
	s.turn = 2
	TurnManager.start_tribe_turn(s, 0, ev)
	var desert_city := s.get_city_at(Vector2i(4, 2))
	assert_true(desert_city != null and desert_city.is_desert, "Sand-tile village becomes a desert city")
	assert_true(desert_city.clone().is_desert, "CitySim.clone() preserves is_desert")
	assert_true(desert_city.name != founded.name and not desert_city.name.begins_with("Outpost"), "Desert village gets unique desert name (got: %s)" % desert_city.name)
	assert_true(u_sand != null, "Sand-tile capturer exists")

	# 2. Leaving or dying on a Ruin/Relic before next turn prevents claiming
	var vault_t := s.get_tile(Vector2i(6, 2))
	vault_t.ruin = "forgotten_vault"
	vault_t.ruin_claimed = false
	var stars_before := s.get_tribe(0).stars
	var runner := s.add_unit(UnitSim.create_playable(0, 0, "warrior", Vector2i(6, 2)))
	runner.pos = Vector2i(6, 3) # Left the ruin before turn start
	s.turn = 3
	TurnManager.start_tribe_turn(s, 0, ev)
	assert_true(not vault_t.ruin_claimed, "Leaving a Ruin before next turn prevents claiming it")
	runner.pos = Vector2i(6, 2)
	runner.alive = false # Died on the ruin before next turn
	s.turn = 4
	TurnManager.start_tribe_turn(s, 0, ev)
	assert_true(not vault_t.ruin_claimed, "Dying on a Ruin before next turn prevents claiming it")
	var survivor := s.add_unit(UnitSim.create_playable(0, 0, "warrior", Vector2i(6, 2)))
	s.turn = 5
	TurnManager.start_tribe_turn(s, 0, ev)
	assert_true(vault_t.ruin_claimed and s.get_tribe(0).stars > stars_before, "Surviving on a Ruin until next turn claims its reward")
	assert_true(survivor != null, "Ruin survivor exists")

	# 1c. Enemy capturing a claimed village preserves its permanent name!
	var orig_name := founded.name
	var enemy_cap := s.add_unit(UnitSim.create_playable(0, 1, "warrior", Vector2i(2, 2)))
	s.turn = 3
	TurnManager.start_tribe_turn(s, 1, ev)
	assert_eq(founded.owner_tribe_id, 1, "Enemy captured claimed village")
	assert_eq(founded.name, orig_name, "City keeps its permanent name after enemy capture")
	enemy_cap.alive = false

	# 2. Enemy city auto-captures if attacker survives until next turn
	var ec := CitySim.new()
	ec.name = "Enemy Keep"
	ec.owner_tribe_id = 1
	ec.pos = Vector2i(5, 5)
	ec.level = 2
	s.add_city(ec)
	var u2 := s.add_unit(UnitSim.create_playable(0, 0, "warrior", Vector2i(5, 5)))
	assert_eq(ec.owner_tribe_id, 1, "Enemy city stays enemy during current turn")
	s.turn = 3
	TurnManager.start_tribe_turn(s, 0, ev)
	assert_eq(ec.owner_tribe_id, 0, "Enemy city auto-captured on surviving next turn")

	# 3. Killed unit before next turn does NOT capture
	var ec2 := CitySim.new()
	ec2.name = "Safe Keep"
	ec2.owner_tribe_id = 1
	ec2.pos = Vector2i(6, 6)
	ec2.level = 2
	s.add_city(ec2)
	var u3 := s.add_unit(UnitSim.create_playable(0, 0, "warrior", Vector2i(6, 6)))
	u3.alive = false
	s.turn = 4
	TurnManager.start_tribe_turn(s, 0, ev)
	assert_eq(ec2.owner_tribe_id, 1, "Dead unit does not capture enemy city")


func _test_desert_resources() -> void:
	var s := _make_basic_state()
	var ev: Array[SimEvent] = []
	var tr := s.get_tribe(0)
	tr.stars = 30
	tr.techs.assign(["organization", "hunting", "farming", "mining"])
	var city := CitySim.new()
	city.name = "Oasis"
	city.owner_tribe_id = 0
	city.pos = Vector2i(3, 3)
	city.level = 1
	city.is_capital = true
	s.add_city(city)

	# 1. Unified resource IDs map to desert sprites on desert tiles
	var td := s.get_tile(Vector2i(3, 2))
	td.terrain = "desert"
	td.resource = "fruit"
	assert_eq(td.get_resource_sprite_key(), "date_palm", "Desert fruit uses date_palm sprite")
	assert_true(EconomySystem.can_harvest(s, 0, td.pos), "Can harvest desert fruit with Organization")
	assert_true(EconomySystem.harvest_resource(s, 0, td.pos, ev), "Harvested desert fruit")
	assert_eq(td.resource, "", "desert fruit cleared after harvest")

	# 2. Unified animal ID maps to camel sprite on desert tiles
	var tc := s.get_tile(Vector2i(4, 3))
	tc.terrain = "desert"
	tc.resource = "animal"
	assert_eq(tc.get_resource_sprite_key(), "camel", "Desert animal uses camel sprite")
	assert_true(EconomySystem.can_harvest(s, 0, tc.pos), "Can harvest desert animal with Hunting")
	assert_true(EconomySystem.harvest_resource(s, 0, tc.pos, ev), "Harvested desert animal")
	assert_eq(tc.resource, "", "desert animal cleared after harvest")

	# 3. Unified crop ID maps to spice sprite on desert tiles & enables Farm (blocks firebreak trench)
	var ts := s.get_tile(Vector2i(2, 3))
	ts.terrain = "desert"
	ts.resource = "crop"
	assert_eq(ts.get_resource_sprite_key(), "spice", "Desert crop uses spice sprite")
	assert_true(EconomySystem.can_build(s, 0, ts.pos, "farm", false), "Can build Farm on desert crop")
	assert_true(EconomySystem.construct_building(s, 0, ts.pos, "farm", ev), "Built Farm on desert crop")
	assert_eq(ts.building, "farm", "Farm placed on desert crop")
	assert_eq(ts.resource, "", "desert crop consumed by Farm")

	# 4. Field fruit stays fruit sprite
	var tf := s.get_tile(Vector2i(1, 1))
	tf.terrain = "field"
	tf.resource = "fruit"
	assert_eq(tf.get_resource_sprite_key(), "fruit", "Field fruit keeps fruit sprite")

	# 5. Mine builds on desert_mountain with ore
	var tm := s.get_tile(Vector2i(3, 4))
	tm.terrain = "desert_mountain"
	tm.resource = "ore"
	assert_true(EconomySystem.can_build(s, 0, tm.pos, "mine", false), "Can build Mine on desert_mountain ore")
	assert_true(EconomySystem.construct_building(s, 0, tm.pos, "mine", ev), "Built Mine on desert_mountain ore")
	assert_eq(tm.building, "mine", "Mine placed on desert_mountain")


func _test_map_gen_and_ai_soak() -> void:
	var s := MapGenerator.generate_match(14, "domination", 4242, false, 2)
	assert_eq(s.tribes.size(), 2, "MapGenerator created 2 tribes")
	assert_eq(s.cities.size(), 2, "MapGenerator placed 2 starting capitals")
	for cap in s.cities:
		assert_true(not cap.is_desert, "Forest/field starting capitals remain non-desert")
	# Player choosing Sunblade Sultanate ("amber") spawns on a desert homeland with desert capital
	var sd := MapGenerator.generate_match(18, "domination", 4242, false, 3, "amber")
	assert_eq(sd.get_tribe(0).faction_color, "amber", "Chosen amber faction assigned to Tribe 0")
	assert_eq(sd.get_tribe(0).name, "Sunblade Sultanate", "Amber tribe named Sunblade Sultanate")
	assert_eq(sd.get_tribe(0).get_unit_folder(), "sunblade_sultanate", "Desert units use sunblade_sultanate folder")
	assert_true(sd.get_tribe(0).has_tech("riding"), "Sunblade Sultanate starts with riding tech")
	assert_eq(sd.get_tribe(1).get_unit_folder(), "azure_vanguard", "Blue units use azure_vanguard folder")
	assert_true(sd.get_tribe(1).has_tech("organization"), "Azure Vanguard starts with organization tech")
	var sun_cap := sd.get_tribe_cities(0)[0]
	assert_true(sun_cap.is_desert, "Sunblade Sultanate capital spawns as desert city")
	assert_eq(sd.get_tile(sun_cap.pos).terrain, "desert", "Sunblade Sultanate capital sits on desert tile")
	var sun_types: Array[String] = []
	for su in sd.get_tribe_units(0):
		sun_types.append(su.unit_type)
	assert_true(sun_types.has("rider") and sun_types.has("scout"), "Sunblade Sultanate starts with Rider and Scout")
	var blue_cap := sd.get_tribe_cities(1)[0]
	assert_true(not blue_cap.is_desert, "Non-desert rival capital stays non-desert")
	assert_eq(sd.get_tile(blue_cap.pos).terrain, "field", "Non-desert rival capital sits on field tile")
	var blue_types: Array[String] = []
	for bu in sd.get_tribe_units(1):
		blue_types.append(bu.unit_type)
	assert_true(blue_types.has("warrior") and blue_types.has("scout"), "Azure Vanguard starts with Warrior and Scout")
	var blue_fruits := 0
	for dy in range(-1, 2):
		for dx in range(-1, 2):
			var ft := sd.get_tile(blue_cap.pos + Vector2i(dx, dy))
			if ft != null and ft.resource == "fruit":
				blue_fruits += 1
	assert_true(blue_fruits >= 2, "Azure Vanguard capital ring guarantees at least 2 fruits for Level 2 (%d)" % blue_fruits)
	assert_true(s.get_neutral_mobs().size() >= 4, "MapGenerator spawned neutral mobs")
	var s_nomob := MapGenerator.generate_match(14, "domination", 4242, false, 2, "blue", false)
	assert_true(not s_nomob.monsters_enabled, "No-monsters flag stored on GameState")
	assert_eq(s_nomob.get_neutral_mobs().size(), 0, "MapGenerator spawned 0 mobs when monsters_enabled is false")
	assert_eq(s_nomob.cities.size(), 2, "No-monsters match still places starting capitals")
	var ruin_count := 0
	for rt in s_nomob.tiles:
		if rt.ruin != "":
			ruin_count += 1
	assert_true(ruin_count >= 4, "No-monsters match still places ruins (%d)" % ruin_count)
	var armory_small := 0
	for rt in s.tiles:
		if rt.ruin == "ancient_armory":
			armory_small += 1
	assert_eq(armory_small, 1, "14x14 map spawns only 1 Ancient Armory relic ruin")
	var armory_large := 0
	for rt in sd.tiles:
		if rt.ruin == "ancient_armory":
			armory_large += 1
	assert_eq(armory_large, 2, "18x18 map spawns only 2 Ancient Armory relic ruins")
	var bad_fish := 0
	var bad_beach := 0
	var water_tiles := 0
	for t in s.tiles:
		if t.resource == "fish" and t.terrain != "water":
			bad_fish += 1
		if t.terrain == "water":
			water_tiles += 1
		if t.terrain in ["beach", "desert_beach"]:
			bad_beach += 1
	assert_eq(bad_fish, 0, "No fish resources placed on non-water tiles")
	assert_eq(bad_beach, 0, "No beach or desert_beach tiles generated on map")
	assert_true(water_tiles >= 18, "MapGenerator creates substantial navigable water (%d tiles)" % water_tiles)
	var ev: Array[SimEvent] = []
	for t in range(1, 25):
		s.turn = t
		for tid in range(s.tribes.size()):
			TurnManager.start_tribe_turn(s, tid, ev)
			TribeAI.run_tribe_turn(s, tid, ev)
		TurnManager.execute_telegraphs(s, ev)
		MobAI.run_mob_phase(s, ev)
		if TurnManager.check_victory(s, ev) >= 0:
			break
	assert_true(s.tribes[0].score > 0 or s.tribes[1].score > 0, "25-turn AI vs AI soak test ran cleanly with active progression")
	assert_true(ev.size() > 20, "AI soak generated rich simulation events (%d)" % ev.size())

	# Burning forest damages only its own tile, does not spread to adjacent forests, and collapses to ash
	var fs := _make_basic_state(5, 5)
	var f_mid := fs.get_tile(Vector2i(2, 2))
	var f_adj := fs.get_tile(Vector2i(3, 2))
	f_mid.terrain = "burning_forest"
	f_mid.burn_turns = 1
	f_adj.terrain = "forest"
	var u_burn := fs.add_unit(UnitSim.create_playable(0, 0, "warrior", Vector2i(2, 2)))
	var u_safe := fs.add_unit(UnitSim.create_playable(0, 0, "warrior", Vector2i(3, 2)))
	var f_ev: Array[SimEvent] = []
	HazardSystem.process_turn_start_hazards(fs, f_ev)
	assert_eq(f_mid.terrain, "ash", "Burning forest collapses to ash after burning out")
	assert_eq(f_adj.terrain, "forest", "Burning forest does not spread to adjacent forest")
	assert_eq(u_burn.hp, u_burn.max_hp - 1, "Unit standing on burning forest takes 1 fire dmg")
	assert_eq(u_safe.hp, u_safe.max_hp, "Unit on adjacent forest takes no spread damage")
	assert_true(GameData.get_building_def("stone_causeway").is_empty(), "stone_causeway removed")
	assert_true(GameData.get_building_def("oil_moat").is_empty(), "oil_moat removed")
	assert_true(GameData.get_building_def("firebreak_trench").is_empty(), "firebreak_trench removed")

