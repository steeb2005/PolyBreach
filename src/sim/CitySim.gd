class_name CitySim
extends RefCounted

var id: int = -1
var name: String = "Capital"
var owner_tribe_id: int = -1
var pos: Vector2i = Vector2i.ZERO
var level: int = 1
var population: int = 0
var is_capital: bool = false
var has_wall: bool = false
var has_workshop: bool = false
var park_count: int = 0
var border_radius: int = 1
var connected_to_capital: bool = false
var is_desert: bool = false
var pending_level_ups: Array[int] = [] # Levels awaiting binary fork choice


func clone() -> CitySim:
	var c := CitySim.new()
	c.id = id
	c.name = name
	c.owner_tribe_id = owner_tribe_id
	c.pos = pos
	c.level = level
	c.population = population
	c.is_capital = is_capital
	c.has_wall = has_wall
	c.has_workshop = has_workshop
	c.park_count = park_count
	c.border_radius = border_radius
	c.connected_to_capital = connected_to_capital
	c.is_desert = is_desert
	if not pending_level_ups.is_empty():
		c.pending_level_ups = pending_level_ups.duplicate()
	return c


func pop_needed_for_next_level() -> int:
	return level + 1


func add_population(amount: int) -> Array[int]:
	population += amount
	var leveled: Array[int] = []
	while population >= pop_needed_for_next_level():
		population -= pop_needed_for_next_level()
		level += 1
		leveled.append(level)
		pending_level_ups.append(level)
	return leveled
