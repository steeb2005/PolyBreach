class_name TribeSim
extends RefCounted

const UNIT_FOLDER_MAP := {
	"blue": "azure_vanguard",
	"red": "red",
	"amber": "sunblade_sultanate",
	"teal": "teal",
}

var id: int = 0
var name: String = "Azure Vanguard"
var faction_color: String = "blue" # blue, red, amber, teal
var is_ai: bool = false
var stars: int = 5
var techs: Array[String] = []
var awakening_cap: int = 2
var score: int = 0
var eliminated: bool = false
var buildings_damaged: int = 0
var mobs_killed: int = 0
var hazards_triggered: int = 0
var ruins_claimed: int = 0
var fog: PackedByteArray = PackedByteArray() # 0 = hidden, 1 = revealed


func clone() -> TribeSim:
	var t := TribeSim.new()
	t.id = id
	t.name = name
	t.faction_color = faction_color
	t.is_ai = is_ai
	t.stars = stars
	t.techs = techs.duplicate()
	t.awakening_cap = awakening_cap
	t.score = score
	t.eliminated = eliminated
	t.buildings_damaged = buildings_damaged
	t.mobs_killed = mobs_killed
	t.hazards_triggered = hazards_triggered
	t.ruins_claimed = ruins_claimed
	t.fog = fog.duplicate()
	return t


static func get_unit_folder_for_color(color: String) -> String:
	return str(UNIT_FOLDER_MAP.get(color, color))


func get_unit_folder() -> String:
	return get_unit_folder_for_color(faction_color)


func has_tech(tech_id: String) -> bool:
	if tech_id == "":
		return true
	return techs.has(tech_id)


func init_fog(size: int, revealed_all: bool = false) -> void:
	fog.resize(size)
	var v: int = 1 if revealed_all else 0
	for i in range(size):
		fog[i] = v
