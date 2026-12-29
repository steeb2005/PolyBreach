class_name EconomySystem
extends RefCounted


static func calculate_tribe_income(state: GameState, tribe_id: int) -> int:
	var total := 0
	var cities := state.get_tribe_cities(tribe_id)
	for c in cities:
		var occ := state.get_unit_at(c.pos)
		var occupied_by_enemy := occ != null and occ.alive and occ.tribe_id != tribe_id
		var ct := state.get_tile(c.pos)
		var burning := ct != null and ct.is_burning()
		if occupied_by_enemy or burning:
			continue
		total += c.level
		if c.is_capital:
			total += 1
		if c.has_workshop:
			total += 1
		total += c.park_count
		if c.connected_to_capital and not c.is_capital:
			total += 1

	# Markets & Grand Exchanges
	for y in range(state.height):
		for x in range(state.width):
			var p := Vector2i(x, y)
			var t := state.get_tile(p)
			if t.building_owner == tribe_id and t.building in ["market", "grand_exchange"]:
				var rad := 2 if t.building == "grand_exchange" else 1
				total += _count_market_boosters(state, p, rad, tribe_id)
	return total


static func _count_market_boosters(state: GameState, center: Vector2i, radius: int, tribe_id: int) -> int:
	var bonus := 0
	for dy in range(-radius, radius + 1):
		for dx in range(-radius, radius + 1):
			if dx == 0 and dy == 0:
				continue
			if absi(dx) + absi(dy) > radius:
				continue
			var nt := state.get_tile(center + Vector2i(dx, dy))
			if nt != null and nt.building_owner == tribe_id and nt.building in ["sawmill", "windmill", "forge"]:
				bonus += 1
	return bonus


static func get_tech_cost(state: GameState, tribe_id: int, tech_id: String) -> int:
	var tr := state.get_tribe(tribe_id)
	var tdef := GameData.get_tech_def(tech_id)
	if tr == null or tdef.is_empty():
		return 999
	var tier := int(tdef.get("tier", 1))
	var city_count := maxi(1, state.get_tribe_cities(tribe_id).size())
	var base_cost := (tier * city_count) + 4
	if tr.has_tech("philosophy"):
		return int(ceil(float(base_cost) * 0.67))
	return base_cost


static func can_research_tech(state: GameState, tribe_id: int, tech_id: String) -> bool:
	var tr := state.get_tribe(tribe_id)
	var tdef := GameData.get_tech_def(tech_id)
	if tr == null or tdef.is_empty():
		return false
	if tr.has_tech(tech_id):
		return false
	var prereq := str(tdef.get("prereq", ""))
	if prereq != "" and not tr.has_tech(prereq):
		return false
	return tr.stars >= get_tech_cost(state, tribe_id, tech_id)


static func research_tech(state: GameState, tribe_id: int, tech_id: String, events: Array[SimEvent]) -> bool:
	if not can_research_tech(state, tribe_id, tech_id):
		return false
	var tr := state.get_tribe(tribe_id)
	var cost := get_tech_cost(state, tribe_id, tech_id)
	tr.stars -= cost
	tr.techs.append(tech_id)
	var tdef := GameData.get_tech_def(tech_id)
	tr.score += int(tdef.get("tier", 1)) * 100
	events.append(SimEvent.make("TECH_UNLOCK", Vector2i(-1, -1), Vector2i(-1, -1), cost, tech_id, "Unlocked %s!" % tdef.get("name", tech_id)))
	return true


static func get_harvest_cost(resource: String) -> int:
	match resource:
		"fruit", "animal", "fish":
			return 2
	return 99


static func get_harvest_tech(resource: String) -> String:
	match resource:
		"fruit": return "organization"
		"animal": return "hunting"
		"fish": return "fishing"
	return ""


static func building_has_resource_req(bdef: Dictionary) -> bool:
	if str(bdef.get("requires_resource", "")) != "":
		return true
	var req_list: Array = bdef.get("requires_resources", [])
	return not req_list.is_empty()


static func building_matches_resource(bdef: Dictionary, resource: String) -> bool:
	var single := str(bdef.get("requires_resource", ""))
	if single != "":
		return resource == single
	var req_list: Array = bdef.get("requires_resources", [])
	if not req_list.is_empty():
		return req_list.has(resource)
	return true


static func can_harvest(state: GameState, tribe_id: int, pos: Vector2i) -> bool:
	var t := state.get_tile(pos)
	var tr := state.get_tribe(tribe_id)
	if t == null or tr == null or t.resource == "":
		return false
	if state.get_tile_owner_tribe(pos) != tribe_id:
		return false
	if not (t.resource in ["fruit", "animal", "fish"]):
		return false
	var req_tech := get_harvest_tech(t.resource)
	if not tr.has_tech(req_tech):
		return false
	return tr.stars >= get_harvest_cost(t.resource)


static func harvest_resource(state: GameState, tribe_id: int, pos: Vector2i, events: Array[SimEvent]) -> bool:
	if not can_harvest(state, tribe_id, pos):
		return false
	var t := state.get_tile(pos)
	var tr := state.get_tribe(tribe_id)
	var cost := get_harvest_cost(t.resource)
	var res_name := t.resource
	tr.stars -= cost
	t.resource = ""
	var city := state.get_city_by_id(t.owner_city_id)
	if city != null:
		var levels := city.add_population(1)
		tr.score += 35
		events.append(SimEvent.make("HARVEST", pos, pos, 1, res_name, "+1 Pop"))
		for lv in levels:
			tr.score += lv * 100
			events.append(SimEvent.make("CITY_LEVEL", city.pos, city.pos, lv, "city", "%s reached Level %d!" % [city.name, lv]))
	return true


static func get_building_cost(state: GameState, pos: Vector2i, building_id: String) -> int:
	var bdef := GameData.get_building_def(building_id)
	if bdef.is_empty():
		return 999
	var cost := int(bdef.get("cost", 5))
	var t := state.get_tile(pos)
	if t != null and t.terrain == "ash" and building_id != "firebreak_trench":
		cost += 1 # Ash penalty (+1 Star)
	return cost


static func can_build(state: GameState, tribe_id: int, pos: Vector2i, building_id: String, check_cost: bool = true) -> bool:
	var t := state.get_tile(pos)
	var tr := state.get_tribe(tribe_id)
	var bdef := GameData.get_building_def(building_id)
	if t == null or tr == null or bdef.is_empty():
		return false
	if state.get_tile_owner_tribe(pos) != tribe_id and building_id != "road":
		return false
	if state.get_city_at(pos) != null:
		return false
	var req_tech := str(bdef.get("tech", ""))
	if req_tech != "" and not tr.has_tech(req_tech):
		return false

	# Check upgrade vs fresh build
	if t.building != "":
		var cur_def := GameData.get_building_def(t.building)
		if str(cur_def.get("upgrades_to", "")) != building_id:
			return false
	else:
		if building_id in ["road", "stone_causeway"]:
			if building_id == "road" and t.has_road:
				return false
			if building_id == "stone_causeway" and t.has_causeway:
				return false
		var allowed: Array = bdef.get("terrains", [])
		if not allowed.has(t.terrain):
			return false
		if not building_matches_resource(bdef, t.resource):
			return false
		if building_id in ["firebreak_trench", "oil_moat"] and t.resource == "crop":
			return false

	if check_cost:
		return tr.stars >= get_building_cost(state, pos, building_id)
	return true


static func construct_building(state: GameState, tribe_id: int, pos: Vector2i, building_id: String, events: Array[SimEvent]) -> bool:
	if not can_build(state, tribe_id, pos, building_id):
		return false
	var t := state.get_tile(pos)
	var tr := state.get_tribe(tribe_id)
	var bdef := GameData.get_building_def(building_id)
	var cost := get_building_cost(state, pos, building_id)
	tr.stars -= cost

	if building_id == "road":
		t.has_road = true
		update_trade_connections(state, tribe_id, events)
		events.append(SimEvent.make("BUILD", pos, pos, cost, building_id, "Built Road"))
		return true
	elif building_id == "stone_causeway":
		t.has_road = true
		t.has_causeway = true
		update_trade_connections(state, tribe_id, events)
		events.append(SimEvent.make("BUILD", pos, pos, cost, building_id, "Stone Causeway"))
		return true

	t.building = building_id
	t.building_owner = tribe_id
	t.building_max_hp = 3 if bdef.get("solid_bumper", false) else 2
	t.building_hp = t.building_max_hp
	if building_has_resource_req(bdef):
		t.resource = ""

	if building_id == "grand_shrine":
		tr.awakening_cap += 1
	if building_id in ["watchpost", "overwatch_tower"]:
		state.reveal_fog(tribe_id, pos, 2)
	if building_id in ["port", "war_harbor"]:
		update_trade_connections(state, tribe_id, events)

	# Population gain + adjacency bonus
	var pop_gain := int(bdef.get("pop", 0))
	var adj_b := str(bdef.get("adj_bonus_building", ""))
	if adj_b != "":
		var per_adj := int(bdef.get("adj_pop", 1))
		for dir: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var nt := state.get_tile(pos + dir)
			if nt != null and nt.building == adj_b:
				pop_gain += per_adj

	tr.score += 50
	events.append(SimEvent.make("BUILD", pos, pos, pop_gain, building_id, "Built %s" % bdef.get("name", building_id)))

	var city := state.get_city_by_id(t.owner_city_id)
	if city != null and pop_gain > 0:
		var levels := city.add_population(pop_gain)
		for lv in levels:
			tr.score += lv * 100
			events.append(SimEvent.make("CITY_LEVEL", city.pos, city.pos, lv, "city", "%s reached Level %d!" % [city.name, lv]))
	return true


static func apply_city_level_choice(state: GameState, city_id: int, option: String, events: Array[SimEvent]) -> bool:
	var city := state.get_city_by_id(city_id)
	if city == null or city.pending_level_ups.is_empty():
		return false
	var lv := city.pending_level_ups.pop_front() as int
	var tr := state.get_tribe(city.owner_tribe_id)
	if tr == null:
		return false

	match lv:
		2:
			if option == "a":
				city.has_workshop = true
				events.append(SimEvent.make("CITY_CHOICE", city.pos, city.pos, 1, "workshop", "Workshop (+1 Star/t)"))
			else:
				# Explorer reveals wide fog + gives 4 contact stars
				state.reveal_fog(tr.id, city.pos, 4)
				tr.stars += 4
				events.append(SimEvent.make("CITY_CHOICE", city.pos, city.pos, 4, "explorer", "Explorer (+4 Stars & Vision)"))
		3:
			if option == "a":
				city.has_wall = true
				events.append(SimEvent.make("CITY_CHOICE", city.pos, city.pos, 4, "city_wall", "City Wall Built!"))
			else:
				tr.stars += 5
				events.append(SimEvent.make("CITY_CHOICE", city.pos, city.pos, 5, "stars", "+5 Stars"))
		4:
			if option == "a":
				city.border_radius = 2
				state.claim_city_borders(city)
				state.reveal_fog(tr.id, city.pos, 3)
				events.append(SimEvent.make("CITY_CHOICE", city.pos, city.pos, 0, "border", "Border Growth!"))
			else:
				tr.awakening_cap += 1
				events.append(SimEvent.make("CITY_CHOICE", city.pos, city.pos, 1, "relic_slot", "+1 Awakening Cap!"))
		_:
			if option == "a":
				city.park_count += 1
				tr.score += 250
				events.append(SimEvent.make("CITY_CHOICE", city.pos, city.pos, 250, "park", "Park (+250 Score, +1 Star/t)"))
			else:
				# Spawn Titan on city (shove existing occupant aside if needed)
				var existing := state.get_unit_at(city.pos)
				if existing != null:
					for dir: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
						var np: Vector2i = city.pos + dir
						var nt := state.get_tile(np)
						if nt != null and nt.terrain not in ["water", "void", "mountain"] and state.get_unit_at(np) == null:
							existing.pos = np
							break
				if state.get_unit_at(city.pos) == null:
					var titan := UnitSim.create_playable(0, tr.id, "titan", city.pos, -1)
					state.add_unit(titan)
					events.append(SimEvent.make("SPAWN", city.pos, city.pos, 0, "titan", "TITAN Awakened!", titan.id))
	return true


static func can_train_unit(state: GameState, city_id: int, unit_type: String) -> bool:
	var city := state.get_city_by_id(city_id)
	if city == null:
		return false
	var tr := state.get_tribe(city.owner_tribe_id)
	var udef := GameData.get_unit_def(unit_type)
	if tr == null or udef.is_empty() or unit_type == "titan":
		return false
	if state.get_unit_at(city.pos) != null:
		return false
	if state.get_city_unit_count(city.id) >= city.level:
		return false
	var req_tech := str(udef.get("tech", ""))
	if req_tech != "" and not tr.has_tech(req_tech):
		return false
	return tr.stars >= int(udef.get("cost", 2))


static func train_unit(state: GameState, city_id: int, unit_type: String, events: Array[SimEvent]) -> UnitSim:
	if not can_train_unit(state, city_id, unit_type):
		return null
	var city := state.get_city_by_id(city_id)
	var tr := state.get_tribe(city.owner_tribe_id)
	var udef := GameData.get_unit_def(unit_type)
	tr.stars -= int(udef.get("cost", 2))
	var u := UnitSim.create_playable(0, tr.id, unit_type, city.pos, city.id)
	u.moved_this_turn = true
	u.acted_this_turn = true
	state.add_unit(u)
	events.append(SimEvent.make("SPAWN", city.pos, city.pos, 0, unit_type, "Trained %s" % udef.get("name", unit_type), u.id))
	return u


static func get_upgrade_cost(state: GameState, unit: UnitSim, branch: String) -> int:
	var udef := GameData.get_unit_def(unit.unit_type)
	var ups: Dictionary = udef.get("upgrades", {})
	if not ups.has(branch):
		return 999
	var cost := int(ups[branch].get("cost", 6))
	var tr := state.get_tribe(unit.tribe_id)
	if tr != null and tr.has_tech("trade"):
		cost = maxi(1, cost - 2)
	# Nearby Grand Exchange gives -2 Star discount
	for dy in range(-2, 3):
		for dx in range(-2, 3):
			var nt := state.get_tile(unit.pos + Vector2i(dx, dy))
			if nt != null and nt.building == "grand_exchange" and nt.building_owner == unit.tribe_id:
				cost = maxi(1, cost - 2)
				return cost
	return cost


static func buy_unit_upgrade(state: GameState, unit_id: int, branch: String, events: Array[SimEvent]) -> bool:
	var u := state.get_unit_by_id(unit_id)
	if u == null or not u.is_awakened:
		return false
	var tr := state.get_tribe(u.tribe_id)
	var udef := GameData.get_unit_def(u.unit_type)
	var ups: Dictionary = udef.get("upgrades", {})
	if tr == null or not ups.has(branch):
		return false
	var up_id := str(ups[branch].get("id", ""))
	if u.has_upgrade(up_id):
		return false
	var cost := get_upgrade_cost(state, u, branch)
	if tr.stars < cost:
		return false
	tr.stars -= cost
	u.upgrades.append(up_id)
	tr.score += 100
	events.append(SimEvent.make("UPGRADE", u.pos, u.pos, cost, up_id, "Upgraded: %s" % ups[branch].get("name", up_id), u.id))
	return true


static func awaken_unit_at_reliquary(state: GameState, unit_id: int, events: Array[SimEvent]) -> bool:
	var u := state.get_unit_by_id(unit_id)
	if u == null or u.is_awakened:
		return false
	var tr := state.get_tribe(u.tribe_id)
	if tr == null or state.get_tribe_awakened_count(tr.id) >= tr.awakening_cap:
		return false
	# Must be adjacent to Reliquary or Grand Shrine
	var near_shrine := false
	for dir: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1), Vector2i.ZERO]:
		var t := state.get_tile(u.pos + dir)
		if t != null and t.building in ["reliquary", "grand_shrine"] and t.building_owner == tr.id:
			near_shrine = true
			break
	if not near_shrine or tr.stars < 6:
		return false
	tr.stars -= 6
	u.is_awakened = true
	tr.score += 200
	events.append(SimEvent.make("AWAKEN", u.pos, u.pos, 0, u.signature_ability, "Awakened Specialist!", u.id))
	return true


static func clear_forest(state: GameState, tribe_id: int, pos: Vector2i, events: Array[SimEvent]) -> bool:
	var t := state.get_tile(pos)
	var tr := state.get_tribe(tribe_id)
	if t == null or tr == null or t.terrain != "forest" or t.building != "":
		return false
	if state.get_tile_owner_tribe(pos) != tribe_id or not tr.has_tech("forestry"):
		return false
	t.terrain = "field"
	tr.stars += 2
	events.append(SimEvent.make("TERRAFORM", pos, pos, 2, "clear_forest", "Cleared Forest (+2 Stars)"))
	return true


static func grow_forest(state: GameState, tribe_id: int, pos: Vector2i, events: Array[SimEvent]) -> bool:
	var t := state.get_tile(pos)
	var tr := state.get_tribe(tribe_id)
	if t == null or tr == null or t.terrain not in ["field", "ash"] or t.building != "":
		return false
	if state.get_tile_owner_tribe(pos) != tribe_id or not tr.has_tech("spiritualism") or tr.stars < 4:
		return false
	tr.stars -= 4
	t.terrain = "forest"
	events.append(SimEvent.make("TERRAFORM", pos, pos, 4, "grow_forest", "Grew Forest"))
	return true


static func update_trade_connections(state: GameState, tribe_id: int, events: Array[SimEvent]) -> void:
	var cities := state.get_tribe_cities(tribe_id)
	var capital: CitySim = null
	for c in cities:
		if c.is_capital:
			capital = c
			break
	if capital == null:
		return

	# BFS from capital across Roads, Causeways, Ports, and owned Cities
	var visited := { capital.pos: true }
	var queue: Array[Vector2i] = [capital.pos]
	while queue.size() > 0:
		var cur := queue.pop_front() as Vector2i
		for dir: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var np: Vector2i = cur + dir
			if not state.in_bounds(np) or visited.has(np):
				continue
			var nt := state.get_tile(np)
			var nc := state.get_city_at(np)
			var linkable := nt.has_road or nt.has_causeway or nt.building in ["port", "war_harbor"] or (nc != null and nc.owner_tribe_id == tribe_id)
			if linkable:
				visited[np] = true
				queue.append(np)

	for c in cities:
		if c.is_capital:
			c.connected_to_capital = true
			continue
		var now_connected := visited.has(c.pos)
		if now_connected and not c.connected_to_capital:
			c.connected_to_capital = true
			c.add_population(1)
			capital.add_population(1)
			events.append(SimEvent.make("TRADE_LINK", c.pos, capital.pos, 1, "trade", "%s Linked (+1 Star/t)!" % c.name))
		else:
			c.connected_to_capital = now_connected
