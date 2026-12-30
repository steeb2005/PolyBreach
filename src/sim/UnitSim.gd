class_name UnitSim
extends RefCounted

var id: int = -1
var tribe_id: int = -1 # -1 = neutral mob
var unit_type: String = "warrior"
var is_mob: bool = false
var pos: Vector2i = Vector2i.ZERO

var hp: int = 10
var max_hp: int = 10
var atk: int = 2
var def: int = 2
var move_range: int = 1
var attack_range: int = 1
var vision: int = 1
var keywords: Array[String] = []

var kills: int = 0
var ruins_or_captures: int = 0
var is_veteran: bool = false
var veteran_trait: String = ""

var is_awakened: bool = false
var relic_id: String = "" # Empty if using signature ability; or one of the 6 relics
var signature_ability: String = ""
var upgrades: Array[String] = [] # Purchased upgrade IDs
var special_dmg_bonus: int = 0
var fireproof: bool = false
var armor: int = 0

var moved_this_turn: bool = false
var acted_this_turn: bool = false
var ability_used_this_turn: bool = false
var ability_cooldown: int = 0 # Turns remaining before active Relic/ability can be cast again
var escape_used: bool = false
var moved_distance: int = 0
var village_entered_turn: int = -1

var stunned: bool = false
var frozen: bool = false
var oil_soaked: bool = false
var facing_back: bool = false
var facing_dir: int = 1 # 0=SW (Front-Left), 1=SE (Front-Right), 2=NW (Back-Left), 3=NE (Back-Right)
var home_city_id: int = -1
var alive: bool = true

var telegraph: TelegraphIntent = null


func clone() -> UnitSim:
	var u := UnitSim.new()
	u.id = id
	u.tribe_id = tribe_id
	u.unit_type = unit_type
	u.is_mob = is_mob
	u.pos = pos
	u.hp = hp
	u.max_hp = max_hp
	u.atk = atk
	u.def = def
	u.move_range = move_range
	u.attack_range = attack_range
	u.vision = vision
	u.keywords = keywords
	u.kills = kills
	u.ruins_or_captures = ruins_or_captures
	u.is_veteran = is_veteran
	u.veteran_trait = veteran_trait
	u.is_awakened = is_awakened
	u.relic_id = relic_id
	u.signature_ability = signature_ability
	if not upgrades.is_empty():
		u.upgrades = upgrades.duplicate()
	u.special_dmg_bonus = special_dmg_bonus
	u.fireproof = fireproof
	u.armor = armor
	u.moved_this_turn = moved_this_turn
	u.acted_this_turn = acted_this_turn
	u.ability_used_this_turn = ability_used_this_turn
	u.ability_cooldown = ability_cooldown
	u.escape_used = escape_used
	u.moved_distance = moved_distance
	u.village_entered_turn = village_entered_turn
	u.stunned = stunned
	u.frozen = frozen
	u.oil_soaked = oil_soaked
	u.facing_back = facing_back
	u.facing_dir = facing_dir
	u.home_city_id = home_city_id
	u.alive = alive
	u.telegraph = telegraph.clone() if telegraph != null else null
	return u


func has_keyword(kw: String) -> bool:
	return keywords.has(kw)


func has_upgrade(up_id: String) -> bool:
	return upgrades.has(up_id)


func face_toward(delta: Vector2i) -> void:
	if delta == Vector2i.ZERO:
		return
	var sx := delta.x - delta.y
	var sy := delta.x + delta.y
	facing_back = sy < 0
	if sy >= 0:
		facing_dir = 1 if sx >= 0 else 0
	else:
		facing_dir = 3 if sx >= 0 else 2


func get_active_ability_id() -> String:
	if not is_awakened:
		return ""
	if relic_id != "":
		return relic_id
	return signature_ability


func is_push_immune(push_dist: int = 1) -> bool:
	if is_veteran and veteran_trait == "anchor":
		return true
	if has_keyword("push_immune_1") and push_dist <= 1:
		return true
	return false


func is_heavy() -> bool:
	return has_keyword("heavy")


func has_skirmisher_escape() -> bool:
	return is_awakened and relic_id == "skirmishers_sigil"


func can_move() -> bool:
	if not alive or frozen or stunned:
		return false
	if not acted_this_turn:
		return not moved_this_turn
	return has_skirmisher_escape() and not escape_used


func can_standard_attack() -> bool:
	if not alive or frozen or stunned or acted_this_turn:
		return false
	if atk <= 0:
		return false
	if moved_this_turn and not has_keyword("dash"):
		return false
	return true


func get_ability_cooldown_turns() -> int:
	var aid := get_active_ability_id()
	if aid == "":
		return 0
	var adef := GameData.get_ability_def(aid)
	return maxi(0, int(adef.get("cooldown", 1)))


func can_use_ability() -> bool:
	if not alive or frozen or stunned or acted_this_turn or ability_used_this_turn or ability_cooldown > 0:
		return false
	var aid := get_active_ability_id()
	if aid == "":
		return false
	var adef := GameData.get_ability_def(aid)
	return not bool(adef.get("passive", false))


func check_veteran_promotion() -> bool:
	if is_mob or is_veteran:
		return false
	if kills >= 3 or (kills >= 2 and ruins_or_captures >= 1):
		promote_veteran()
		return true
	return false


func promote_veteran() -> void:
	if is_veteran:
		return
	is_veteran = true
	max_hp += 5
	hp = mini(max_hp, hp + 5)


static func create_playable(p_id: int, p_tribe_id: int, p_unit_type: String, p_pos: Vector2i, p_home_city_id: int = -1) -> UnitSim:
	var udef := GameData.get_unit_def(p_unit_type)
	var u := UnitSim.new()
	u.id = p_id
	u.tribe_id = p_tribe_id
	u.unit_type = p_unit_type
	u.is_mob = false
	u.pos = p_pos
	u.max_hp = int(udef.get("max_hp", 10))
	u.hp = u.max_hp
	u.atk = int(udef.get("atk", 2))
	u.def = int(udef.get("def", 1))
	u.move_range = int(udef.get("move", 1))
	u.attack_range = int(udef.get("range", 1))
	u.vision = int(udef.get("vision", 1))
	for kw in udef.get("keywords", []):
		u.keywords.append(str(kw))
	u.veteran_trait = str(udef.get("veteran_trait", ""))
	u.signature_ability = str(udef.get("signature_ability", ""))
	u.home_city_id = p_home_city_id
	if p_unit_type == "titan":
		u.is_awakened = true
	return u


static func create_mob(p_id: int, p_mob_type: String, p_pos: Vector2i) -> UnitSim:
	var mdef := GameData.get_mob_def(p_mob_type)
	var u := UnitSim.new()
	u.id = p_id
	u.tribe_id = -1
	u.unit_type = p_mob_type
	u.is_mob = true
	u.pos = p_pos
	u.max_hp = int(mdef.get("max_hp", 10))
	u.hp = u.max_hp
	u.atk = int(mdef.get("atk", 2))
	u.def = int(mdef.get("def", 1))
	u.move_range = int(mdef.get("move", 1))
	u.attack_range = int(mdef.get("range", 1))
	u.vision = 2
	for kw in mdef.get("keywords", []):
		u.keywords.append(str(kw))
	if u.has_keyword("fireproof"):
		u.fireproof = true
	return u
