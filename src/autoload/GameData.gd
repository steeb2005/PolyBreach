class_name GameData
extends RefCounted

static var units: Dictionary = {}
static var relics: Dictionary = {}
static var signature_abilities: Dictionary = {}
static var tech_branches: Array = []
static var techs: Dictionary = {}
static var buildings: Dictionary = {}
static var mobs: Dictionary = {}
static var ruins: Dictionary = {}
static var is_loaded: bool = false


static func ensure_loaded() -> void:
	if is_loaded:
		return
	var u_data := _load_json("res://data/units.json")
	units = u_data.get("units", {})

	var r_data := _load_json("res://data/relics.json")
	relics = r_data.get("relics", {})
	signature_abilities = r_data.get("signature_abilities", {})

	var t_data := _load_json("res://data/techs.json")
	tech_branches = t_data.get("branches", [])
	techs = t_data.get("techs", {})

	var b_data := _load_json("res://data/buildings.json")
	buildings = b_data.get("buildings", {})

	var m_data := _load_json("res://data/mobs.json")
	mobs = m_data.get("mobs", {})

	var ru_data := _load_json("res://data/ruins.json")
	ruins = ru_data.get("ruins", {})

	is_loaded = true


static func _load_json(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		push_error("GameData: Missing JSON file: " + path)
		return {}
	var text := FileAccess.get_file_as_string(path)
	var parsed: Variant = JSON.parse_string(text)
	if typeof(parsed) != TYPE_DICTIONARY:
		push_error("GameData: Failed to parse JSON: " + path)
		return {}
	return parsed as Dictionary


static func get_unit_def(unit_id: String) -> Dictionary:
	ensure_loaded()
	return units.get(unit_id, {})


static func get_mob_def(mob_id: String) -> Dictionary:
	ensure_loaded()
	return mobs.get(mob_id, {})


static func get_ability_def(ability_id: String) -> Dictionary:
	ensure_loaded()
	if relics.has(ability_id):
		return relics[ability_id]
	if signature_abilities.has(ability_id):
		return signature_abilities[ability_id]
	return {}


static func get_relic_def(relic_id: String) -> Dictionary:
	ensure_loaded()
	return relics.get(relic_id, {})


static func get_tech_def(tech_id: String) -> Dictionary:
	ensure_loaded()
	return techs.get(tech_id, {})


static func get_building_def(building_id: String) -> Dictionary:
	ensure_loaded()
	return buildings.get(building_id, {})


static func get_ruin_def(ruin_id: String) -> Dictionary:
	ensure_loaded()
	return ruins.get(ruin_id, {})


static func get_all_relic_ids() -> Array[String]:
	ensure_loaded()
	var out: Array[String] = []
	for k in relics.keys():
		out.append(str(k))
	out.sort()
	return out
