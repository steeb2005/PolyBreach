class_name TileDataSim
extends RefCounted

var pos: Vector2i = Vector2i.ZERO
var terrain: String = "field" # field, forest, burning_forest, ash, mountain, desert, beach, water, ice, cracked_ice, void
var variant: int = 0
var burn_turns: int = 0
var smoke_turns: int = 0
var resource: String = "" # fruit, animal, fish, crop, ore
var building: String = ""
var building_owner: int = -1
var building_hp: int = 0
var building_max_hp: int = 0
var has_road: bool = false
var has_causeway: bool = false
var ruin: String = ""
var ruin_claimed: bool = false
var dropped_relic: String = ""
var owner_city_id: int = -1
var is_village: bool = false
var overwatch_used: bool = false


func clone() -> TileDataSim:
	var t := TileDataSim.new()
	t.pos = pos
	t.terrain = terrain
	t.variant = variant
	t.burn_turns = burn_turns
	t.smoke_turns = smoke_turns
	t.resource = resource
	t.building = building
	t.building_owner = building_owner
	t.building_hp = building_hp
	t.building_max_hp = building_max_hp
	t.has_road = has_road
	t.has_causeway = has_causeway
	t.ruin = ruin
	t.ruin_claimed = ruin_claimed
	t.dropped_relic = dropped_relic
	t.owner_city_id = owner_city_id
	t.is_village = is_village
	t.overwatch_used = overwatch_used
	return t


func is_desert_terrain() -> bool:
	return terrain in ["desert", "desert_forest", "desert_mountain", "desert_beach", "desert_quicksand", "desert_void"]


func get_resource_sprite_key() -> String:
	if resource == "":
		return ""
	if is_desert_terrain():
		match resource:
			"fruit": return "date_palm"
			"crop": return "spice"
			"animal": return "camel"
	return resource


func is_burning() -> bool:
	return terrain == "burning_forest" or burn_turns > 0


func has_smoke() -> bool:
	return smoke_turns > 0


func is_solid_bumper(city_has_wall: bool = false) -> bool:
	if terrain == "mountain":
		return true
	if city_has_wall:
		return true
	if building != "":
		var bdef := GameData.get_building_def(building)
		if bdef.get("solid_bumper", false):
			return true
	return false
