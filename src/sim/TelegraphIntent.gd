class_name TelegraphIntent
extends RefCounted

var priority: int = 1
var kind: String = "directional_melee" # directional_melee, directional_ignite, directional_line, lobbed_offset, radial_slam, pull_beam
var direction: Vector2i = Vector2i.ZERO
var offset: Vector2i = Vector2i.ZERO
var damage: int = 2
var push: int = 0
var pull: int = 0
var line_len: int = 1
var cancelled: bool = false
var label: String = ""


func clone() -> TelegraphIntent:
	var c := TelegraphIntent.new()
	c.priority = priority
	c.kind = kind
	c.direction = direction
	c.offset = offset
	c.damage = damage
	c.push = push
	c.pull = pull
	c.line_len = line_len
	c.cancelled = cancelled
	c.label = label
	return c


func get_target_cells(origin: Vector2i, w: int, h: int) -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	match kind:
		"directional_melee", "directional_ignite":
			var t := origin + direction
			if _in_bounds(t, w, h):
				cells.append(t)
		"directional_line":
			for step in range(1, line_len + 1):
				var t := origin + direction * step
				if _in_bounds(t, w, h):
					cells.append(t)
		"lobbed_offset":
			var t := origin + offset
			if _in_bounds(t, w, h):
				cells.append(t)
		"radial_slam":
			for dir: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				var t: Vector2i = origin + dir
				if _in_bounds(t, w, h):
					cells.append(t)
		"pull_beam":
			for step in range(1, 3):
				var t := origin + direction * step
				if _in_bounds(t, w, h):
					cells.append(t)
	return cells


func _in_bounds(p: Vector2i, w: int, h: int) -> bool:
	return p.x >= 0 and p.y >= 0 and p.x < w and p.y < h
