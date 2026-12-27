class_name IsoGrid
extends RefCounted

const TILE_W: float = 72.0
const TILE_H: float = 36.0
const TILE_D: float = 20.0
const TILE_PAD: float = 40.0


static func grid_to_sprite_origin(cell: Vector2i) -> Vector2:
	return Vector2(
		(float(cell.x) - float(cell.y)) * (TILE_W * 0.5),
		(float(cell.x) + float(cell.y)) * (TILE_H * 0.5)
	)


static func grid_to_diamond_center(cell: Vector2i) -> Vector2:
	var o := grid_to_sprite_origin(cell)
	return Vector2(o.x + TILE_W * 0.5, o.y + TILE_PAD + TILE_H * 0.5)


static func grid_to_unit_foot(cell: Vector2i) -> Vector2:
	var o := grid_to_sprite_origin(cell)
	return Vector2(o.x + TILE_W * 0.5, o.y + TILE_PAD + TILE_H * 0.5 + 6.0)


static func world_to_grid(world_pos: Vector2) -> Vector2i:
	var wx: float = world_pos.x - TILE_W * 0.5
	var wy: float = world_pos.y - TILE_PAD
	var gx: float = (wx / (TILE_W * 0.5) + wy / (TILE_H * 0.5)) * 0.5
	var gy: float = (wy / (TILE_H * 0.5) - wx / (TILE_W * 0.5)) * 0.5
	return Vector2i(floori(gx), floori(gy))


static func diamond_polygon(cell: Vector2i, inset: float = 0.0) -> PackedVector2Array:
	var c := grid_to_diamond_center(cell)
	var hw := TILE_W * 0.5 - inset
	var hh := TILE_H * 0.5 - inset * 0.5
	return PackedVector2Array([
		Vector2(c.x, c.y - hh),
		Vector2(c.x + hw, c.y),
		Vector2(c.x, c.y + hh),
		Vector2(c.x - hw, c.y),
	])
